#!/system/bin/sh
set -u
umask 077
export PATH=/system/bin
dir=${0%/*}
live=/data/adb/modules/rs4_compat_pack
run=/dev/rs4-xarena-bypass
settingsDir=/data/system/users/0
bat=/sys/class/power_supply/battery
chg=/sys/devices/platform/charger
gate=$chg/tran_aichg_disable_charger
online=/sys/class/power_supply/charger/online
light=/sys/class/leds/lcd-backlight/brightness
vendorSwitch=persist.sys.shelby.bypass_charging
owner=
listener=
panel=
uid=
hold=0
paused=
fails=0
drain=0
reason=
proc=/proc
spinPid=
spinAt=
spinTicks=0
spinHigh=0
spinFixes=0
spinOff=0
gm=
sw=
settingsAfter=0
restAfter=900
gameFile=/dev/rs4-ml-focus/game
state=
poll=30

note() { rs_log "${2:-I}" RS4XArenaBypass "$1"; }
status() {
    [ "$state" != "$1" ] || return 0
    state=$1
    printf '%s\n' "$state" > "$run/status"
}
enabled() {
    [ -d "$dir" ] && [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ] &&
    [ ! -e "$live/disable" ] && [ ! -e "$live/remove" ]
}
compatible() {
    [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] &&
    [ "$(getprop ro.build.version.incremental)" = 000470054 ] &&
    [ "$(getprop ro.tr_game.bypass_charging.support)" = 1 ] &&
    [ "$(getprop ro.tr_battery.full_scene_bypass_charging.feature.support)" = 0 ] &&
    [ "$(getenforce)" = Enforcing ] &&
    [ ! -e "$chg/bypass_charger" ] && [ -w "$gate" ] &&
    [ "$(ls -Zd "$gate")" = "u:object_r:sysfs_aichg_file:s0 $gate" ] &&
    [ -r "$light" ] && [ -r "$settingsDir/settings_global.xml" ] &&
    [ "$(pm path com.transsion.smartpanel </dev/null)" = package:/tr_system/app/SmartPanel/SmartPanel.apk ] &&
    sha256sum -c "$dir/build.sha256" >/dev/null
}

# Other phone features share this node. Even another write of "1" changes
# its nanosecond mtime on this driver. Never release a pre-existing request.
stamp() { TZ=UTC stat -c '%y:%i' "$gate"; }
ours() {
    [ -n "$owner" ] && [ "$(<"$gate")" = 1 ] &&
    [ "$(getprop "$vendorSwitch")" = 0 ] && [ "$(stamp)" = "$owner" ]
}
release() {
    [ -n "$owner" ] || return 0
    if ours; then
        if ! printf '0\n' > "$gate" || [ "$(<"$gate")" != 0 ]; then
            note "Bypass belum lepas, mencoba lagi" W
            return 1
        fi
        if [ "$1" = watchdog ]; then note "Pengaman melepas bypass setelah pekerja berhenti merespons" W
        elif [ -n "$paused" ]; then note "OFF: $paused" W
        else note "OFF: $1"; fi
    else
        note "Bypass sudah diatur oleh pengontrol lain" W
    fi
    owner=
    paused=
    drain=0
}
heartbeat() {
    read -r now rest < /proc/uptime || return 1
    printf '%s\n' "${now%%.*}" > "$run/heartbeat"
}
# Runs only while this module owns a request. A killed or stalled worker
# must not leave charging paused. The subshell holds the original stamp.
guard() {
    trap - EXIT INT TERM
    trap '' HUP
    while sleep 4; do
        ours || return
        read -r up rest < /proc/uptime || break
        last=$(<"$run/heartbeat")
        enabled && kill -0 "$1" 2>/dev/null && [ -n "$last" ] &&
            [ $(( ${up%%.*} - last )) -lt 12 ] || break
    done
    release watchdog
}

# Don't pass the private flock file to Android Binder.
global() { cmd settings --user 0 get global "$1" </dev/null 2>/dev/null; }
# Settings only change with a write to their file, which wakes the main loop.
readSettings() {
    [ "$SECONDS" -ge "$settingsAfter" ] || return 0
    gm=$(global transsion_game_mode)
    sw=$(global game_bypass_charging)
    settingsAfter=$((SECONDS+30))
}
# The game worker follows the game once per second and publishes "uid package pid".
gameOn() { [ "$gm" = 1 ] || [ -s "$gameFile" ]; }
top() {
    local id rest
    [ -n "$uid" ] || return 1
    if [ -s "$gameFile" ]; then
        read -r id rest < "$gameFile"
        [ "$id" = "$uid" ]
        return
    fi
    topSlow
}
topSlow() { [ -n "$uid" ] && [ "$(cmd activity get-uid-state "$uid" </dev/null 2>/dev/null)" = '2 (TOP)' ]; }
findGame() {
    if [ -s "$gameFile" ]; then
        read -r uid pkg rest < "$gameFile"
        case "$uid" in ''|*[!0-9]*) uid= ;; *) return 0 ;; esac
    fi
    # Only the focused package on user 0, and only a game enabled in XArena.
    pkg=$(dumpsys -t 2 activity activities </dev/null | awk '
        /mFocusedApp=ActivityRecord.* u0 / && !found {
            sub(/^.* u0 /, ""); sub(/\/.*/, ""); print; found=1
        }')
    case "$pkg" in ''|*[!a-zA-Z0-9_.]*) return 1 ;; esac
    [ "$(global "game_space_$pkg")" = 1 ] || return 1
    uid=$(cmd package list packages -U --user 0 "$pkg" </dev/null |
        awk -v name="package:$pkg" '$1==name {sub(/^uid:/,"",$2); print $2}')
    case "$uid" in ''|*[!0-9]*) uid=; return 1 ;; esac
    top
}
safeInput() {
    reason="charger terlepas"; [ "$(<"$online")" = 1 ] || return 1
    reason="layar mati"; [ "$(<"$light")" -gt 0 ] || return 1
    reason="kondisi baterai"; [ "$(<"$bat/health")" = Good ] || return 1
    reason="baterai di bawah 20%"; [ "$(<"$bat/capacity")" -ge 20 ] || return 1
    reason="suhu baterai"; [ "$(<"$bat/temp")" -ge 150 ] && [ "$(<"$bat/temp")" -lt 450 ] || return 1
    reason="tegangan adaptor turun"; [ "$(<"$chg/ADC_Charger_Voltage")" -ge 4200 ] || return 1
    reason="adaptor di bawah 18 W"; [ "$(<"$chg/adapter_capacity")" -ge 18 ] || return 1
    reason=
}
# Why a running bypass ended, for the WebUI. Then try again after a pause:
# one short dip must not leave the battery charging for the whole match.
pauseFor() {
    hold=$((SECONDS+$1))
    paused="Bypass dijeda $1 detik: $2"
    echo "$(date +%H:%M) • $2" > "$run/last_release"
    echo "$(date +%d/%m\ %H:%M) $2 arus=$(<"$bat/current_now") adaptor=$(<"$chg/adapter_capacity") gate=$(<"$gate")" >> "$run/releases"
}
# SmartPanel's own bypass manager polls tran-auto-test/pcb_temp whenever its
# switch is on and a fast charger is connected. RS4 has no such sensor, and
# the failed read is repeated without any delay: one whole CPU core, for as
# long as the charger stays in. That manager cannot control this phone, so ask
# it to leave with the panel's own signal. Our bypass follows the setting only.
panelLoad() {
    local now rest row ticks
    load=0
    read -r now rest < "$proc/uptime" || return 1
    now=${now%%.*}
    if [ -z "$spinPid" ] || [ ! -r "$proc/$spinPid/stat" ]; then
        spinPid=$(pidof com.transsion.smartpanel)
        case "$spinPid" in ''|*[!0-9]*) spinPid=; return 1 ;; esac
        spinAt=
        spinHigh=0
    fi
    row=$(<"$proc/$spinPid/stat") || return 1
    set -- ${row##*\) }
    ticks=$((${12}+${13}))
    if [ -z "$spinAt" ]; then spinAt=$now; spinTicks=$ticks; return 1; fi
    [ $((now-spinAt)) -ge 6 ] || return 1
    # 100 ticks per second: percent of one core.
    load=$(((ticks-spinTicks)/(now-spinAt)))
    spinAt=$now
    spinTicks=$ticks
}
panelCheck() {
    panelLoad || return 0
    if [ "$load" -lt 60 ]; then spinHigh=0; return 0; fi
    spinHigh=$((spinHigh+1))
    [ "$spinHigh" -ge 2 ] && [ "$spinFixes" -lt 5 ] || return 0
    [ "$(global game_bypass_charging)" = 1 ] || return 0
    spinHigh=0
    spinFixes=$((spinFixes+1))
    # The receiver reads the switch, so it is off for about 0.1 s.
    spinOff=1
    cmd settings --user 0 put global game_bypass_charging 0 </dev/null >/dev/null 2>&1
    cmd activity broadcast --user 0 -a ACTION_BYPASS_CHANGER -p com.transsion.smartpanel </dev/null >/dev/null 2>&1
    cmd settings --user 0 put global game_bypass_charging 1 </dev/null >/dev/null 2>&1
    spinOff=0
    echo "$(date +%H:%M) • menghentikan beban $load% satu inti" > "$run/panel_fix"
    note "SmartPanel: menghentikan pembacaan sensor berulang di $load% satu inti" W
}
engage() {
    [ "$(<"$bat/status")" = Charging ] && [ "$(<"$bat/current_now")" -gt 100000 ] || return
    findGame || return
    panel=$(pidof com.transsion.smartpanel) || return
    case "$panel" in ''|*[!0-9]*) return ;; esac
    # Recheck the switch after the package lookup. No persistent property,
    # thermal control, current limit or Android setting is written here.
    enabled && safeInput && { [ -s "$gameFile" ] || [ "$(global transsion_game_mode)" = 1 ]; } &&
        [ "$(global game_bypass_charging)" = 1 ] &&
        [ "$(getprop "$vendorSwitch")" = 0 ] && [ "$(<"$gate")" = 0 ] || return
    heartbeat || return
    # SmartPanel uses 110 for bypass, 0 to leave. The RS4 driver translates
    # 110 into a pause (readback 1); 40/60/80/100 have other meanings.
    printf '110\n' > "$gate" || { fails=$((fails+1)); hold=$((SECONDS+60*fails)); note "Permintaan bypass ditolak" E; return; }
    owner=$(stamp)
    if ! ours; then
        fails=$((fails+1))
        hold=$((SECONDS+60*fails))
        release "request not confirmed"
        return
    fi
    fails=0
    guard "$$" </dev/null >/dev/null 2>&1 &
    status "Jeda pengisian aktif: $pkg"
    note "ON: game aktif, sakelar XArena menyala"
    poll=2
}
panelAlive() {
    local app=
    IFS= read -r -d '' app < "$proc/$panel/cmdline"
    [ "$app" = com.transsion.smartpanel ]
}
# Once a day, while charging with the screen off, let appcode.sh prepare apps
# that lost their compiled code. A separate process that ends by itself; it
# checks everything again, so this only decides when asking is worthwhile.
restTask() {
    [ "$SECONDS" -ge "$restAfter" ] && [ "$(<"$online")" = 1 ] && [ "$(<"$light")" = 0 ] || return 0
    restAfter=$((SECONDS+1800))
    /system/bin/sh "$dir/appcode.sh" auto </dev/null >/dev/null 2>&1 &
}
evaluate() {
    poll=30
    # Also outside games: the panel can keep spinning while the phone charges.
    if [ "$(<"$online")" = 1 ]; then panelCheck; else spinAt=; spinFixes=0; fi
    readSettings
    if ! gameOn; then
        status "Siaga: menunggu game"
        release "game exited"; hold=0; restTask; return
    fi
    poll=5
    if [ "$sw" != 1 ]; then
        status "Siaga: sakelar bypass XArena mati"
        release "switch off"; hold=0; return
    fi
    poll=2
    if [ "$(<"$online")" != 1 ]; then
        status "Siaga: charger tidak terhubung"
        release "unplugged"; hold=0; return
    fi
    if ! safeInput; then
        status "Siaga: $reason"
        if [ -n "$owner" ] && [ "$(<"$light")" -gt 0 ]; then pauseFor 30 "$reason"; fi
        release "$reason"; return
    fi
    [ "$SECONDS" -ge "$hold" ] || {
        status "Bypass dicoba lagi sebentar lagi"
        release "waiting to retry"; return
    }
    if [ -z "$owner" ]; then
        status "Menunggu game aktif dan pengisian normal"
        [ "$(<"$gate")" = 0 ] && engage
        return
    fi
    if ! ours; then
        pauseFor 60 "kontrol pengisian diubah sistem"; release "controller changed"; return
    fi
    if ! top || ! panelAlive; then
        release "game or panel no longer active"; return
    fi
    # The battery may help out in heavy scenes: that is normal and much cooler
    # than charging. Only give up when the adapter clearly is not feeding us.
    if [ "$(<"$bat/current_now")" -lt -1000000 ]; then
        [ "$drain" -gt 0 ] || drain=$SECONDS
    else
        drain=0
    fi
    if [ "$drain" -gt 0 ] && [ $((SECONDS-drain)) -ge 30 ]; then
        pauseFor 120 "daya adaptor tidak cukup"; release "insufficient adapter input"; return
    fi
    heartbeat || exit 1
}
finish() {
    [ "$spinOff" = 0 ] || cmd settings --user 0 put global game_bypass_charging 1 </dev/null >/dev/null 2>&1
    release "service stopped"
    [ -z "$listener" ] || kill "$listener" 2>/dev/null || :
    rm -f "$run/pid"
}

enabled || exit 0
. "$dir/journal.sh" || exit 1
mkdir -p "$run" || exit 1
: >> "$run/lock" || exit 1
exec <"$run/lock" 2>/dev/null
flock -n 0 || exit 0
while [ "$(getprop sys.boot_completed)" != 1 ] || [ "$(getprop sys.user.0.ce_available)" != true ]; do
    enabled || exit 0
    sleep 4
done
compatible || { note "Perangkat, ROM, driver atau SmartPanel tidak dikenali" W; exit 0; }
# Housekeeping stays off the two big cores that the game needs.
taskset -p 0f "$$" >/dev/null 2>&1
# toybox renice adds to the current value, which differs per launcher.
set -- $(<"/proc/$$/stat")
renice -n $((5-(${19}))) -p "$$" >/dev/null 2>&1
trap finish EXIT
trap 'exit 0' HUP INT TERM
printf '%s\n' "$$" > "$run/pid"
# Android writes settings atomically. Watch file names only and ask the
# settings service for the relevant keys. A timeout covers missed events.
# mksh drops a coprocess pipe after a timed-out read; keep a separate fd.
pipe=$run/events
rm -f "$pipe"
mkfifo "$pipe" || exit 1
inotifyd - "$settingsDir:wm" "$dir:nmd" </dev/null >"$pipe" &
listener=$!
exec 3<"$pipe"
rm -f "$pipe"
note "Siaga: sakelar bypass XArena"
while enabled; do
    evaluate
    untilTime=$((SECONDS+poll))
    while [ "$SECONDS" -lt "$untilTime" ]; do
        waitTime=$((untilTime-SECONDS))
        [ "$waitTime" -gt 0 ] || break
        read -u3 -r -t "$waitTime" events directory file || break
        case "$file" in settings_global.xml) settingsAfter=0; break ;; disable|remove) break ;; esac
    done
    kill -0 "$listener" 2>/dev/null || { note "Pemantau bypass berhenti" E; exit 1; }
done
