#!/system/bin/sh
# Root, for development: puts a built ZIP in place of the running pack without a
# restart, with a way back at every step. What is only read at boot follows at
# the next one. The version before is kept in $B/before-NEW.
#   su -c 'sh tools/live-update.sh /full/path/RS4-XOS-Compatibility-Pack-v3.1.zip'
set -u
export PATH=/system/bin
zip=${1:?ZIP}
B=/data/adb/rs4-compat-v1 L=/data/adb/modules/rs4_compat_pack ML=/dev/rs4-ml-focus BP=/dev/rs4-xarena-bypass WG=/dev/rs4-widget
fail() { echo "BATAL: $*"; exit 1; }
[ "$(id -u)" = 0 ] && [ -s "$zip" ] || fail "perlu root dan ZIP"
idle() { [ ! -s $ML/game ] && [ "$(cmd settings --user 0 get global transsion_game_mode </dev/null)" = 0 ]; }
idle || fail "game atau XArena belum siaga"
[ "$(cat /sys/devices/platform/charger/tran_aichg_disable_charger)" = 0 ] || fail "ada jeda pengisian"
[ ! -e /data/adb/modules_update/rs4_compat_pack ] && [ -d $L ] && [ ! -e $L/remove ] && [ ! -e $L/disable ] || fail "ada perubahan modul tertunda"
old=$(sed -n 's/^version=v//p' $L/module.prop)
new=$(unzip -p "$zip" module.prop | sed -n 's/^version=v//p')
[ -n "$old" ] && [ -n "$new" ] || fail "versi tidak terbaca"
mkdir -p $B && rm -rf $B/next && mkdir $B/next && cd $B/next && unzip -q "$zip" || fail "ZIP"
chown -R 0:0 .; find . -type d -exec chmod 755 {} +; find . -type f -exec chmod 644 {} +; chmod 755 *.sh; chcon -R u:object_r:system_file:s0 .
sh ./check.sh || fail "tidak cocok dengan HP ini"
for f in sepolicy.rule post-fs-data.sh boot-completed.sh initrc/rs4-boot.rc contexts activate.sh; do cmp -s "$f" "$L/$f" || echo "catatan: $f berubah, berlaku setelah restart"; done
# Not with tr, which never returns when the process ends while it reads.
worker() { pid=$(cat "$1/pid" 2>/dev/null) && [ -r "/proc/$pid/cmdline" ] && { while IFS= read -r -d '' part; do [ "$part" != "$L/$2" ] || return 0; done < "/proc/$pid/cmdline"; } 2>/dev/null; return 1; }
free() { (exec <"$1/lock"; flock -n 0); }
stop() { worker $BP bridge.sh && kill -TERM "$pid"; worker $ML focus.sh && kill -TERM "$pid"; worker $WG widget.sh && kill -TERM "$pid"; n=0; until free $BP && free $ML && { [ ! -e $WG/lock ] || free $WG; }; do n=$((n+1)); [ $n -lt 75 ] || return 1; sleep 0.2; done; }
start() { setsid /system/bin/sh $L/service.sh games-only </dev/null >/dev/null 2>&1 & n=0; until worker $BP bridge.sh && worker $ML focus.sh; do n=$((n+1)); [ $n -lt 75 ] || return 1; sleep 0.2; done; }
back() { echo "Mengembalikan v$old"; stop; [ ! -d $B/prev ] || { rm -rf $L; mv $B/prev $L; }; start && echo "v$old berjalan lagi"; exit 1; }
# ZIP and ROM checks can take a while. Recheck before the handoff.
idle && [ "$(cat /sys/devices/platform/charger/tran_aichg_disable_charger)" = 0 ] || fail "game atau bypass baru aktif"
rm -rf $B/prev
stop || back
mv $L $B/prev && mv $B/next $L || back
start || back
if [ "$old" != "$new" ] && [ ! -e "$B/before-$new" ]; then mv $B/prev "$B/before-$new"; else rm -rf $B/prev; fi
cp "$zip" $B/ && chmod 600 $B/*.zip
sleep 1; echo "terpasang: v$old -> $(sed -n 's/^version=//p' $L/module.prop) | mesin gaming: $(cat $ML/status) | bypass: $(cat $BP/status)"
(cd $L && sha256sum -c files.sha256 >/dev/null) && echo "isi paket utuh: $(wc -l < $L/files.sha256) berkas"
