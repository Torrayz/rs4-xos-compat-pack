#!/system/bin/sh
# Root. The real overlay process with real touches, on a display nobody sees:
#   bash hud/build.sh test DIR && su -c 'sh tests/screen.sh DIR [PICTURE.png]'
# Settings, run folder and buttons are private. The phone's own state is not used.
set -u
[ "$(id -u)" = 0 ] || exit 1
dex=${1:?folder}/hud-test.dex picture=${2:-}
export PATH=/system/bin
T=/dev/rs4-screen-test; rm -rf "$T"; mkdir -p "$T/run" "$T/set" "$T/vd"
hud= vd=
end() { [ -z "$hud" ] || kill "$hud" 2>/dev/null; [ -z "$D" ] || am stack list >/dev/null 2>&1; : > "$T/vd/quit"; sleep 0.4; rm -rf "$T"; }
D=; trap end EXIT; trap 'exit 1' HUP INT TERM
bad() { echo "GAGAL $1: $2"; logcat -d -s RS4Hud:W -t 40 | tail -n 6; exit 1; }
CLASSPATH=$dex app_process /system/bin --nice-name=rs4-screen local.rs4.hud.Screen 1612 720 320 "$T/vd" </dev/null >/dev/null 2>&1 &
i=0; until [ -s "$T/vd/id" ]; do i=$((i+1)); [ $i -lt 60 ] || bad layar 'tidak dibuat'; sleep 0.1; done; D=$(<"$T/vd/id")
# Something below the overlay, as a game would be.
am start --display "$D" -a android.settings.SETTINGS >/dev/null 2>&1; sleep 2
printf '%s\n' '#!/system/bin/sh' "echo \"\$*\" >> $T/pressed" "[ \"\$2\" != size ] || echo size=\$3 > $T/set/hud" 'w=off; [ "$2$3" != wifion ] || { w=on; echo "Wi-Fi latensi rendah aktif"; }' '[ "$1" = play ] || exit 0' 'echo wifi=$w; echo touch=auto; echo net=wifi' > "$T/control.sh"; : > "$T/pressed"; echo Performa > "$T/run/last_mode"
echo "10301 com.mobile.legends $$ x" > "$T/run/game"; i=0; while [ $i -lt 20 ]; do echo "$((i*5+1)) $((110+i%9)) 120 45 38 70 40 0 - 754"; i=$((i+1)); done > "$T/run/trace"
start() { CLASSPATH=$dex app_process -Drs4.display="$D" -Drs4.run="$T/run" -Drs4.grip=/dev/null /system/bin --nice-name=rs4-hud local.rs4.hud.Hud game "$$" "$T" "$T/set" com.mobile.legends </dev/null >/dev/null 2>&1 & hud=$!; sleep 2.5; }
# "left top right bottom" of the small view or the panel, empty while hidden.
win() { dumpsys -t 3 input </dev/null 2>/dev/null | grep -E "name=RS4 HUD$1, id=.*displayId=$D," | grep -v NOT_VISIBLE | sed -nE 's/.*frame=\[([0-9-]+),([0-9-]+)\]\[([0-9-]+),([0-9-]+)\].*/\1 \2 \3 \4/p' | tail -n 1; }
look() { sleep 0.7; set -- $(win ''); L=${1:-} R=${3:-} X=$(( (${1:-0}+${3:-0})/2 )) Y=$(( (${2:-0}+${4:-0})/2 )) W=$(( ${3:-0}-${1:-0} )); set -- $(win ' panel'); P=${1:-} Q=${2:-} V=$(( ${3:-0}-${1:-0} )); }
drag() { input -d "$D" swipe "$X" "$Y" "$1" "$2" "$3"; look; }
tap() { input -d "$D" tap "$1" "$2"; look; }
# A place in the panel, in its own units of two pixels, and a swipe across it.
hit() { tap $((P+$1*2)) $((Q+$2*2)); }
flick() { input -d "$D" swipe $((P+$1*2)) $((Q+110*2)) $((P+$2*2)) $((Q+116*2)) 120; look; }
layers() { dumpsys SurfaceFlinger --list 2>/dev/null | grep -c "{RS4 HUD $1#"; }
# A swipe down from the top edge, X position first.
top() { input -d "$D" swipe "$1" 3 "$1" "${2:-420}" 130; sleep 0.15; }
said() { tr '\n' '|' < "$T/pressed"; }

start; [ "$(said)" = 'shade on|' ] && [ "$(layers edge)" = 1 ] || bad 'kunci panel dipasang' "$(said) $(layers edge)"
# The lock: a swipe or two only show what is missing, the third one opens.
: > "$T/pressed"; top 500; top 500; [ -z "$(said)" ] && [ "$(layers note)" = 1 ] || bad 'dua usapan' "$(said) $(layers note)"; top 520; sleep 0.5; [ "$(said)" = 'shade open left|' ] || bad 'usapan ketiga' "$(said)"
: > "$T/pressed"; top 1300; top 1300; top 1310; sleep 0.5; [ "$(said)" = 'shade open right|' ] || bad 'sisi kanan' "$(said)"
# Too far apart, too short, or not from the edge: nothing.
: > "$T/pressed"; top 500; top 500; sleep 2.8; top 500; top 500 40; input -d "$D" swipe 500 200 500 600 130; input -d "$D" tap 500 5; sleep 0.5; [ -z "$(said)" ] || bad 'usapan tidak sengaja' "$(said)"; sleep 2.5; [ "$(layers note)" = 0 ] || bad 'pesan tertinggal' "$(layers note)"
echo swipes=2 > "$T/set/hud"; sleep 1.3; top 500; top 500; sleep 0.5; [ "$(said)" = 'shade open left|' ] || bad 'dua kali saja' "$(said)"
printf 'lock=0\non=0\n' > "$T/set/hud"; : > "$T/pressed"; sleep 1.4; [ "$(said)" = 'shade off|' ] && [ "$(layers edge)" = 0 ] && [ -z "$(win '')" ] || bad 'kunci dan overlay dimatikan' "$(said) $(layers edge) $(win '')"
rm "$T/set/hud"; : > "$T/pressed"; sleep 1.6; [ "$(said)" = 'shade on|' ] && [ -n "$(win '')" ] || bad 'dinyalakan lagi' "$(said)"; : > "$T/pressed"

look; [ "$L" = 16 ] && [ "$W" -gt 200 ] || bad 'awal' "$L $W"
drag -40 "$Y" 300; [ "$L" = 0 ] && [ "$W" = 92 ] || bad 'dorong ke tepi' "$L $W"
drag 220 "$Y" 500; [ "$L" = 16 ] && [ "$W" -gt 200 ] || bad 'tarik keluar' "$L $W"
drag $((X+1100)) $((Y-60)) 900; [ "$R" = 1596 ] || bad 'geser ke kanan' "$R"
drag $((X-220)) "$Y" 50; [ "$L" = 16 ] || bad 'lempar ke seberang' "$L"
drag $((X-150)) "$Y" 50; [ "$L" = 0 ] && [ "$W" = 92 ] || bad 'lempar ke tepi' "$L $W"
drag 1598 $((Y+60)) 900; [ "$R" = 1612 ] && [ "$W" = 92 ] || bad 'bawa tepi ke seberang' "$R $W"
[ "$(cut -d' ' -f1-2 "$T/set/hud.pos")" = '0 1' ] || bad 'posisi tersimpan' "$(cat "$T/set/hud.pos")"
# The panel: opens, its buttons work, stays when pinned, closes outside.
tap "$X" "$Y"; [ -n "$P" ] || bad 'buka panel' tertutup; [ -z "$picture" ] || { sleep 1.2; echo "$picture" > "$T/vd/shot"; sleep 0.6; }
# The rail follows the screen edge, here the right one. Only Alat asks for state.
[ "$V" = 608 ] || bad 'lebar panel' "$V"; hit 120 57; [ -z "$(said)" ] || bad 'halaman FPS tanpa shell' "$(said)"
hit 276 98; hit 50 57; hit 120 94; hit 120 131; hit 176 168
[ "$(said)" = "play|play lock off|play wifi on $$|play grip on|play touch quick $$|" ] || bad 'tombol' "$(said)"
[ -z "$picture" ] || { echo "${picture%.png}-alat.png" > "$T/vd/shot"; sleep 0.6; }
: > "$T/pressed"; flick 70 200; hit 120 57; [ -z "$(said)" ] || bad 'geser ke Kondisi' "$(said)"; [ -z "$picture" ] || { echo "${picture%.png}-kondisi.png" > "$T/vd/shot"; sleep 0.6; }
flick 200 70; hit 120 57; [ "$(said)" = 'play|play swipes 2|' ] || bad 'geser ke Alat' "$(said)"
: > "$T/pressed"; flick 200 70; hit 100 94; hit 160 131; hit 60 168; hit 200 168
[ "$(said)" = 'play alpha 40|play rate 2000|play warn 0|play capture 0|' ] || bad 'Tampil' "$(said)"
hit 213 57; [ "$V" = 729 ] || bad 'ukuran besar' "$V"; rm "$T/set/hud"; sleep 1.2; look; [ "$V" = 608 ] || bad 'ukuran kembali' "$V"
: > "$T/pressed"; flick 200 70; hit 205 166; [ "$(said)" = 'play items cpu,gpu,chip,ping|' ] || bad 'Mini' "$(said)"
flick 200 70; [ -n "$P" ] || bad 'geser di halaman terakhir' tertutup
hit 177 21; tap 200 600; [ -n "$P" ] || bad 'pin' tertutup; hit 177 21; tap 200 600; [ -z "$P" ] && [ "$W" = 92 ] || bad 'ketuk di luar' terbuka
tap "$X" "$Y"; hit 233 21; [ -z "$P" ] || bad 'tombol tutup' terbuka
drag $((X-200)) "$Y" 500; tap "$X" "$Y"; hit 205 21; [ -z "$P" ] && [ "$W" = 92 ] || bad 'tombol sembunyi' "$W"
# Settings are followed while it runs, and the place survives a restart.
printf 'size=150\nitems=none\n' > "$T/set/hud"; sleep 1; look; [ "$W" = 138 ] || bad 'ukuran 150%' "$W"; rm "$T/set/hud"; sleep 1.2
kill "$hud"; sleep 0.5; look; [ -z "$L" ] || bad 'sisa layer' "$L"; start; look; [ "$R" = 1612 ] && [ "$W" = 92 ] || bad 'mulai lagi' "$R $W"
# Another game, or none: it leaves by itself.
echo '10301 com.mobile.legends 1 x' > "$T/run/game"; sleep 2; [ ! -d "/proc/$hud" ] || bad 'game lain' 'masih hidup'
echo "10301 com.mobile.legends $$ x" > "$T/run/game"; start; rm "$T/run/game"; sleep 2; [ ! -d "/proc/$hud" ] || bad 'game ditutup' 'masih hidup'
hud=; echo "Overlay di layar OK"
