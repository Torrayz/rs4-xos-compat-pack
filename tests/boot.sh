#!/system/bin/sh
# Run unprivileged in Termux. Boots, ksud and the system server are fixtures: a
# phone that does not come up twice in a row must be free of the pack next time.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-boot.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/bootguard.sh
mkdir "$tmp/pack"; : > "$tmp/ksud.log"
printf '#!/system/bin/sh\necho "$KSU_MODULE $*" >> %s/ksud.log\n' "$tmp" > "$tmp/ksud"; printf '#!/system/bin/sh\nexit 2\n' > "$tmp/wait"; chmod 700 "$tmp/ksud" "$tmp/wait"
bg_set=$tmp/set bg_dir=$tmp/pack bg_ksud=$tmp/ksud bg_wait=$tmp/wait
rs_log() { :; }; rs_event() { :; }; fsync() { [ -s "$1" ]; }; sync() { echo sync >> "$tmp/sync"; }; power=; echo 900 > "$tmp/server"
getprop() { echo "$power"; }
# One number per question, the last one stays.
pidof() { local now next; read -r now next < "$tmp/server"; echo "$now"; [ -z "$next" ] || echo "$next" > "$tmp/server"; }
bad() { echo "GAGAL baris $1: '$2', harusnya '$3'"; exit 1; }
is() { [ "$1" = "$2" ] || bad "$3" "$1" "$2"; }
early() { bg_early; echo "$?"; }
tries() { cat "$bg_set/boot.try" 2>/dev/null || echo -; }

# A normal life: noted, then crossed off.
is "$(early) $(tries)" '0 1' 1; case "$(bg_status)" in *memastikan*) ;; *) bad 2 "$(bg_status)" memastikan ;; esac
bg_settled; is "$? $(tries)" '0 -' 3; case "$(bg_status)" in *lancar*) ;; *) bad 4 "$(bg_status)" lancar ;; esac
# One failure is forgiven, also by the next good start.
early >/dev/null; is "$(early) $(tries)" '0 2' 5; case "$(bg_status)" in *'1 boot sebelumnya gagal'*) ;; *) bad 6 "$(bg_status)" '1 gagal' ;; esac; bg_settled; is "$(tries)" - 7
# Two in a row: the third start stays out, before anything else is done.
early >/dev/null; early >/dev/null; [ ! -e "$bg_dir/disable" ] || bad 8 '' 'belum mati'; is "$(early) $(tries)" '1 -' 9
[ -e "$bg_dir/disable" ] && [ -s "$bg_set/boot.hold" ] && [ -s "$tmp/sync" ] || bad 10 '' dimatikan
grep -q '^rs4_compat_pack module config set override.description Dimatikan otomatis' "$tmp/ksud.log" && grep -q ' initrc refresh$' "$tmp/ksud.log" || bad 11 "$(cat "$tmp/ksud.log")" 'pesan di manager'
# Switched on again by its owner: a fresh start, and the message goes.
rm "$bg_dir/disable"; : > "$tmp/ksud.log"; is "$(early) $(tries)" '0 1' 12; [ ! -e "$bg_set/boot.hold" ] || bad 13 catatan ''; grep -q 'config delete override.description' "$tmp/ksud.log" || bad 14 '' 'pesan dihapus'
# "Booted", but the system server keeps falling over: still a failure.
echo '900 901' > "$tmp/server"; bg_settled && bad 15 stabil gagal; is "$(tries)" 1 16; echo > "$tmp/server"; bg_settled && bad 17 stabil gagal
# A restart that somebody asks for in the first minute is none.
echo 900 > "$tmp/server"; power=reboot,userrequested; bg_settled; is "$(tries)" - 18; early >/dev/null; power=reboot,; bg_settled; is "$(tries)" - 19
early >/dev/null; power=reboot,RescueParty; bg_settled && bad 20 stabil gagal; is "$(tries)" 1 21; power=
# Damaged notes count as none, and an unwritable folder never blocks a start.
for junk in x -1 '1;id' 99999 ''; do echo "$junk" > "$bg_set/boot.try"; is "$(early) $(tries)" '0 1' 22; done
bg_set=/proc/none; is "$(early 2>/dev/null)" 0 23
# The scripts of KernelSU ask the guard first and stop when it says so.
for s in post-fs-data service boot-completed; do sed -n '1,/bootguard/p' "module/$s.sh" | grep -q 'disable' || [ "$s" = service ] || bad 24 "$s" 'cek disable'; done
awk '/bootguard.sh" early \|\| exit 0/ {seen=NR} /activate.sh|resetprop|limit-init/ && !seen {exit 1}' module/post-fs-data.sh || bad 25 '' 'pengaman paling awal'
echo "Pengaman boot OK"
