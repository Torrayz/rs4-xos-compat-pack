#!/system/bin/sh
# Run unprivileged in Termux. All cpufreq nodes and journals are fixtures.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-policy.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/cpu.sh
cpu_root=$tmp
cpu_run=$tmp/run
mkdir "$cpu_run"
for policy in policy0 policy6; do
    base=$cpu_root/$policy
    mkdir -p "$base/sugov_ext" "$base/schedutil"
    echo mtk-cpufreq-hw > "$base/scaling_driver"
    echo 'performance schedutil sugov_ext' > "$base/scaling_available_governors"
    echo 1000 > "$base/sugov_ext/up_rate_limit_us"
    echo 1000 > "$base/sugov_ext/down_rate_limit_us"
    echo 1000 > "$base/schedutil/rate_limit_us"
done
small=$cpu_root/policy0/scaling_governor
big=$cpu_root/policy6/scaling_governor
rs_log() { :; }
enabled() { :; }
foreground() { [ "$active" = game ]; }
protections_active() { [ "$healthy" = 1 ]; }
guard=$$
active=game
healthy=1
expect() {
    [ "$(<"$small")" = "$1" ] && [ "$(<"$big")" = "$2" ] ||
        { echo "Expected $1 / $2, got $(<"$small") / $(<"$big")"; exit 1; }
}

echo sugov_ext > "$small"
echo sugov_ext > "$big"
cpu_update
expect performance performance
healthy=0
health_after=0
cpu_update
expect sugov_ext sugov_ext
healthy=1
health_after=0
cpu_update
expect performance performance
cpu_restore
expect sugov_ext sugov_ext

# A fresh guard has only the per-policy journals to work from.
echo schedutil > "$big"
cpu_update
expect performance performance
( . ./module/cpu.sh; cpu_root=$tmp; cpu_run=$tmp/run; cpu_restore )
expect sugov_ext schedutil
cpu_restore

# Rewriting even the same value must cede ownership of just that policy.
cpu_update
expect performance performance
touch -t 202001010000 "$small"
cpu_restore
expect performance schedutil

# Never touch custom rates, an unknown policy or a game that has just left.
echo sugov_ext > "$small"
echo 2000 > "$cpu_root/policy0/sugov_ext/down_rate_limit_us"
cpu_update
expect sugov_ext schedutil
cpu_restore
echo 1000 > "$cpu_root/policy0/sugov_ext/down_rate_limit_us"
echo reflex > "$big"
cpu_update
expect sugov_ext reflex
cpu_restore
echo sugov_ext > "$big"
active=home
health_after=$((SECONDS+5))
cpu_update
expect sugov_ext sugov_ext

# Simulate a failed second write after the first policy already switched.
active=game
cpu_restore
chmod 0400 "$small"
cpu_update 2>"$tmp/denied"
expect sugov_ext sugov_ext
[ ! -e "$cpu_run/policy6" ] && [ ! -e "$cpu_run/policy0" ] || exit 1
echo 'CPU: restore, guard, protection, ownership, opt-out and partial failure OK'

# Settings use the same lock as a game handoff, and restore the pre-choice
# governors of this boot rather than assuming that both clusters were equal.
. ./module/governor.sh
daily_config=$tmp/settings
game_on=0
cmd() { echo "$game_on"; }
apply() { (daily_apply "$@") >"$tmp/result" 2>&1; }
reject() { if apply "$@"; then echo "Unexpected success: $*"; exit 1; fi; }
chmod 0600 "$small"
cpu_restore
echo schedutil > "$big"
apply set schedutil
expect schedutil schedutil
[ "$(<"$daily_config/governor")" = schedutil ]
apply set sugov_ext
expect sugov_ext sugov_ext
cpu_update
expect performance performance
reject set schedutil
cpu_restore
expect sugov_ext sugov_ext
apply set kernel
expect sugov_ext schedutil
[ ! -e "$daily_config/governor" ]
reject set 'schedutil;false'
reject set schedhorizon
game_on=1
reject set performance
game_on=0
healthy=0
reject set performance
healthy=1
expect sugov_ext schedutil
apply set schedutil
rm "$cpu_run/daily.base"
echo sugov_ext > "$small"
echo sugov_ext > "$big"
apply boot
expect schedutil schedutil
chmod 0400 "$big"
reject set sugov_ext
expect schedutil schedutil
[ "$(<"$daily_config/governor")" = schedutil ]
chmod 0600 "$big"
apply set kernel
expect sugov_ext sugov_ext
echo 'Daily: preferences, boot, reset, game interlock and failed second write OK'
