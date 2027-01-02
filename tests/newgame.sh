#!/system/bin/sh
# Root, screen on, no game: a game that was installed a second ago, with an engine
# nobody knows, must get everything the known ones get. It plays on a display that
# nobody sees, together with a private copy of the worker and the overlay. The
# phone's own worker waits meanwhile, and the notification panel is not touched.
# Leave the phone alone for two minutes: whoever uses it takes the top place away
# from the game, and its session ends as it should.
#   bash tests/app.sh game DIR && bash hud/build.sh test DIR
#   su -c 'sh tests/newgame.sh /data/adb/modules/rs4_compat_pack DIR [PICTURE.png]'
set -u
export PATH=/system/bin
stage=${1:?folder} dir=${2:?folder} picture=${3:-} app=id.uji.gamebaru
[ "$(id -u)" = 0 ] && [ -s "$dir/game.apk" ] && [ -s "$dir/hud-test.dex" ] || { echo "Perlu root, game.apk dan hud-test.dex."; exit 1; }
[ ! -s /dev/rs4-ml-focus/game ] && [ "$(cat /sys/class/leds/lcd-backlight/brightness)" -gt 0 ] || { echo "Layar harus menyala dan tidak ada game."; exit 1; }
T=/dev/rs4-newgame; rm -rf "$T"; mkdir -p "$T/run" "$T/set" "$T/hist" "$T/vd"; cp -a "$stage"/. "$T/"
live=$(cat /dev/rs4-ml-focus/pid 2>/dev/null) w=
gov() { cat /sys/devices/system/cpu/cpufreq/policy0/scaling_governor /sys/devices/system/cpu/cpufreq/policy6/scaling_governor | tr '\n' ' '; }
heat() { cat /data/vendor/thermal/.current_tp; }
end() { am force-stop $app; [ -z "$w" ] || { kill "$w" 2>/dev/null; sleep 2; }; pm uninstall $app >/dev/null 2>&1; : > "$T/vd/quit"; [ -z "$live" ] || kill -CONT "$live"; sleep 0.4; rm -rf "$T"; }
trap end EXIT; trap 'exit 1' HUP INT TERM
pid=
bad() {
    echo "GAGAL $1: $2"; cat "$T/run/status"
    [ -z "$pid" ] || [ "$(cat "/proc/$pid/cpuset" 2>/dev/null)" = /top-app ] || echo "Game uji tidak lagi di depan. HP dipakai selama uji?"
    exit 1
}
ask() { local n=0; until eval "$2"; do n=$((n+1)); [ $n -lt "${3:-50}" ] || bad "$1" "$(eval "${4:-:}")"; sleep 0.2; done; }
before="$(gov)$(heat)"
CLASSPATH=$dir/hud-test.dex app_process /system/bin --nice-name=rs4-screen local.rs4.hud.Screen 1612 720 320 "$T/vd" </dev/null >/dev/null 2>&1 &
ask 'layar virtual' '[ -s "$T/vd/id" ]'; D=$(cat "$T/vd/id")
sed -i -e "s|^run=/dev/rs4-[a-z-]*|run=$T/run|" -e "s|^cpu_run=.*|cpu_run=$T/run|" -e "s|^tb_run=.*|tb_run=$T/run|" -e "s|^pl_run=.*|pl_run=$T/run|" -e "s|^pl_set=.*|pl_set=$T/set|" -e "s|^tb_hist=.*|tb_hist=$T/hist|" \
    -e "s|\"-Drs4.run=\$pl_run\"|\"-Drs4.run=\$pl_run\" -Drs4.display=$D|" -e "s|^shade_flag() .*|shade_flag() { echo \"\$1\" >> $T/shade; }|" -e "s|^shade_shown() {|shade_shown() { return 1; }; was_shown() {|" -e "s|cmd statusbar \"\$what\" |echo \"\$what\" >> $T/opened; : |" -e 's|^clean_apps() {|clean_apps() { :; }; was_clean() {|' "$T"/*.sh
# Performance in the private copy, whatever XArena is set to on this phone.
engine=$T/gaming/engine.sh
[ -f "$engine" ] || engine=$T/focus.sh
sed -i "s|cmd settings --user 0 get secure transsion_game_function_mode </dev/null|echo 2|" "$engine"
grep -q 'case "$(echo 2)" in' "$engine" || bad 'salinan uji' 'pembaca XArena berubah'
grep -q "rs4.display=$D" "$T/play.sh" && grep -q "$T/shade" "$T/play.sh" && grep -q "$T/opened" "$T/play.sh" && ! grep -qE 'cmd statusbar "|cmd statusbar expand' "$T/play.sh" || bad 'salinan uji' 'play.sh berubah'
: > "$T/shade"; [ -z "$live" ] || kill -STOP "$live"
sh "$T/focus.sh" </dev/null >/dev/null 2>&1 & w=$!
ask 'mesin gaming' 'grep -q menunggu "$T/run/status" 2>/dev/null'
pm install -r "$dir/game.apk" >/dev/null || bad pasang "$app"; echo "baru dipasang: $app, dikenal XArena: $(cmd settings get global game_space_$app </dev/null)"
logcat -c; from=$(date +%s); am start --display "$D" -n $app/.Main >/dev/null 2>&1
ask 'dikenali' '[ -s "$T/run/game" ]' 80 'echo "$(cmd activity get-uid-state $(stat -c %u /data/data/'$app')) $(cat /proc/$(pidof '$app')/cpuset)"'
read -r uid name pid rest < "$T/run/game"; [ "$name" = $app ] || bad nama "$name"; echo "dikenali setelah $(($(date +%s)-from)) detik: $(cat "$T/run/status")"
# The thread that hands over frames is known to the kernel. Its driver starts others
# with the same name, and XOS may have raised it further than we would.
of() { sed 's/.*) //' "/proc/$pid/task/$1/stat" | cut -d' ' -f17; }
nices() { for t in /proc/$pid/task/*; do c=$(cat "$t/comm" 2>/dev/null); case "$c" in zz.gambar) ;; zz.*) echo "$c=$(of "${t##*/}")" ;; esac; done | sort | tr '\n' ' '; r=$(awk -v p="$pid" '$3==p {print $1; exit}' /sys/kernel/fpsgo/common/render_info); [ -z "$r" ] || echo "gambar=$(of "$r")"; }
ask 'thread tersibuk' 'x=$(nices); case "$x" in "zz.fisika=-6 zz.logika=-6 zz.santai=0 gambar="*) [ "${x##*=}" -le -6 ] ;; *) false ;; esac' 70 nices; echo "prioritas: $(nices)"
echo "governor: $before-> $(gov)| batas panas: $(heat)"
[ "$(cat "$T/run/last_mode")" = Performa ] && [ "$(gov)" = 'performance performance ' ] && [ "$(heat)" = rs4_game.conf ] || bad 'mode Performa' "$(gov) $(heat)"
ask 'overlay' '[ "$(dumpsys SurfaceFlinger --list 2>/dev/null | grep -c "{RS4 HUD#")" = 1 ]'; ask 'kunci panel' '[ "$(cat "$T/shade")" = statusbar-expansion ]'
# Three swipes from the edge open the panel, and the game has felt every one.
for i in 1 2 3; do input -d "$D" swipe 700 3 700 420 130; sleep 0.2; done
ask 'tiga usapan' '[ "$(tr "\n" " " < "$T/shade")" = "statusbar-expansion none statusbar-expansion " ]' 40 'cat "$T/shade"'; [ "$(sort -u "$T/opened")" = expand-notifications ] || bad 'panel yang diminta' "$(cat "$T/opened")"
first=$(cat "$T/run/hud")
felt=$(logcat -d -s GameUji:I | sed -n 's/.*tekan=\([0-9]*\) .*lepas=\([0-9]*\) batal=\([0-9]*\).*/\1 \2 \3/p' | tail -n 1); [ "$felt" = '3 3 0' ] || bad 'sentuhan sampai ke game' "$felt"; echo "kunci panel: terbuka setelah 3 usapan, game tetap menerima ketiganya"
# Long enough for a record of the match, with the overlay's panel open meanwhile.
b=$(dumpsys -t 3 input 2>/dev/null | grep -E "name=RS4 HUD, id=.*displayId=$D," | sed -nE 's/.*frame=\[([0-9-]+),([0-9-]+)\]\[([0-9-]+),([0-9-]+)\].*/\1 \2 \3 \4/p' | tail -n 1); set -- $b
sleep 38; [ -z "$b" ] || input -d "$D" tap $((($1+$3)/2)) $((($2+$4)/2)); sleep 4; [ -z "$picture" ] || { echo "$picture" > "$T/vd/shot"; sleep 0.8; }
fps=$(sed -n 's/^\(.*\)$/\1/p' "$T/run/trace" | tail -n 1); sleep 25
[ "$(cat "$T/run/hud" 2>/dev/null)" = "$first" ] || { echo "HP dipakai selama uji, jadi sesinya terputus. Ulangi tanpa menyentuh HP."; exit 2; }
am force-stop $app; ask 'selesai' '[ ! -e "$T/run/game" ]'; sleep 1
[ "$(gov)$(heat)" = "$before" ] || bad 'dikembalikan' "$(gov)$(heat), harusnya $before"
[ "$(dumpsys SurfaceFlinger --list 2>/dev/null | grep -c 'RS4 HUD')" = 0 ] && [ "$(tail -n 1 "$T/shade")" = none ] && [ ! -e "$T/run/shade" ] || bad 'overlay dan kunci dilepas' "$(tail -n 1 "$T/shade") $(ls "$T/run" | grep -E 'shade|hud') $(dumpsys SurfaceFlinger --list 2>/dev/null | grep 'RS4 HUD')"
file=$(ls "$T"/hist/[0-9]* 2>/dev/null | head -n 1); [ -s "$file" ] || bad riwayat kosong; echo "contoh bacaan: $fps"; grep -E '^[MDS]\|' "$file"
# The worker is killed in the middle of a game, without a chance to clean up. Its
# guard has nothing but the journals, and must still put everything back.
: > "$T/shade"; am start --display "$D" -n $app/.Main >/dev/null 2>&1; ask 'dikenali lagi' '[ -s "$T/run/game" ]' 80; read -r uid name pid rest < "$T/run/game"
ask 'kunci lagi' '[ "$(cat "$T/shade")" = statusbar-expansion ]' 60; ask 'prioritas lagi' 'case "$(nices)" in "zz.fisika=-6 zz.logika=-6 "*) ;; *) false ;; esac' 70 nices; mid="$(gov)$(heat)"; [ "$mid" != "$before" ] || bad 'berubah lagi' "$mid"
kill -9 "$w"; w=
ask 'penjaga memulihkan' '[ "$(gov)$(heat)" = "$before" ] && [ "$(tail -n 1 "$T/shade")" = none ] && [ ! -e "$T/run/shade" ] && [ ! -e "$T/run/game" ] && [ "$(dumpsys SurfaceFlinger --list 2>/dev/null | grep -c "RS4 HUD")" = 0 ]' 60 'echo "$(gov)$(heat) $(cat "$T/shade" | tr "\n" " ")"'
case "$(nices)" in "zz.fisika=0 zz.logika=0 zz.santai=0 "*) ;; *) bad 'prioritas dipulihkan penjaga' "$(nices)" ;; esac
echo "mesin dimatikan paksa: $mid-> $(gov)| $(heat), prioritas $(nices)"
echo "Game baru OK"
