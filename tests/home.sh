#!/system/bin/sh
# Root. The real widget app and its real worker, touched for real, in a home screen
# of our own on a display nobody sees. What the buttons ask for is only written down:
#   bash widget/build.sh && bash tests/app.sh host DIR && bash hud/build.sh test DIR
#   su -c 'sh tests/home.sh /full/path/module DIR [PICTURE.png]'
set -u
export PATH=/system/bin
[ "$(id -u)" = 0 ] || exit 1
M=${1:?module} dir=${2:?folder} picture=${3:-}
T=/dev/rs4-home-test A=local.rs4.widget H=id.uji.host L=/data/adb/modules/rs4_compat_pack
rm -rf "$T"; mkdir -p "$T/vd" "$T/run" "$T/set" "$T/pack"; chmod 755 "$T"
[ -d "/data/user_de/0/$A" ] && was=1 || was=
D= worker=
end() {
    [ -z "$worker" ] || kill "$worker" 2>/dev/null
    : > "$T/vd/quit"; sleep 0.4
    cmd package uninstall --user 0 $H >/dev/null 2>&1
    # Leave the phone as it was: without the app, or with the worker that belongs to it.
    if [ -z "$was" ]; then cmd package uninstall --user 0 $A >/dev/null 2>&1
    elif [ -e $L/widget.sh ]; then setsid sh $L/widget.sh run </dev/null >/dev/null 2>&1 & fi
    rm -rf "$T"
}
trap end EXIT; trap 'exit 1' HUP INT TERM
bad() { echo "GAGAL $1: $2"; grep -v '^$' "$T/err" 2>/dev/null | tail -n 4; exit 1; }
# Those that the owner of the phone has on the real home screen count as well.
own=0; [ -z "$was" ] || own=$(cat /dev/rs4-widget/count 2>/dev/null || echo 0)
[ -z "$was" ] || { kill "$(cat /dev/rs4-widget/pid 2>/dev/null)" 2>/dev/null; sleep 0.5; }
put() { cmd package install -r --user 0 -S "$(stat -c %s "$1")" < "$1" 2>&1; }
cmd package uninstall --user 0 $H >/dev/null 2>&1
for f in "$M/widget.apk" "$dir/host.apk"; do case "$(put "$f")" in *Success*) ;; *) bad pasang "$f" ;; esac; done
appwidget grantbind --package $H --user 0
CLASSPATH=$dir/hud-test.dex app_process /system/bin --nice-name=rs4-screen local.rs4.hud.Screen 720 1612 320 "$T/vd" </dev/null >/dev/null 2>&1 &
i=0; until [ -s "$T/vd/id" ]; do i=$((i+1)); [ $i -lt 60 ] || bad layar 'tidak dibuat'; sleep 0.1; done; D=$(<"$T/vd/id")

for f in "$M"/*; do [ -d "$f" ] || cp "$f" "$T/pack/"; done
printf 'echo "$*" >> %s/said\n[ "$*" != "do clean" ] || { sleep 1; echo "5 ditutup • RAM +312 MB"; }\n' "$T" > "$T/pack/control.sh"
cat > "$T/worker.sh" <<EOW
. $M/widget.sh; dir=$T/pack; cd $M; . ./play.sh; wg_run=$T/run pl_set=$T/set wg_go=$T/go
rs_event() { :; }
wg_launcher() { launcher=$H; pid=\$(pidof $H); [ -n "\$pid" ]; }
# Android only calls the app on the real screen the top one.
wg_front() { [ -e $T/front ]; }
wg_open() { echo "buka \$1" >> $T/said; }
exec 2>$T/err; wg_worker
EOW
: > "$T/said"; : > "$T/front"
start() { sh "$T/worker.sh" </dev/null & worker=$!; sleep 0.5; [ "$(cat "$T/run/pid")" = "$worker" ] || bad "nomor proses" "$(cat "$T/run/pid")"; }
said() { tr '\n' '|' < "$T/said"; : > "$T/said"; }
# Reading it empties it, so keep it for the message.
heard() { words=$(said); [ "$words" = "$2" ] || bad "$1" "$words"; }
tap() { input -d "$D" tap "$1" "$2"; sleep "${3:-0.7}"; }
shot() { [ -z "$picture" ] || { sleep 0.3; echo "${picture%.png}$1.png" > "$T/vd/shot"; i=0; while [ -e "$T/vd/shot" ] && [ $i -lt 60 ]; do sleep 0.05; i=$((i+1)); done; }; }
count() { cat "$T/run/count" 2>/dev/null; }
cards() { am start --display "$D" -n $H/.Host --es cards "$1" >/dev/null 2>&1; sleep "${2:-2}"; }

# Four cards of three shapes. The app tells how many there are, and where they are
# is found in the list of views of the home screen.
cards 'wide,0,0,5,2;small,0,2,2,2;small,2,2,3,2;slim,0,4,5,1' 1; start
i=0; until [ "$(count)" = $((own+4)) ]; do i=$((i+1)); [ $i -lt 60 ] || bad jumlah "$(count)"; sleep 0.2; done
want='34,146,652,348;34,502,256,348;298,502,388,348;34,858,652,170'
i=0; places=; until [ "$places" = "$want" ]; do i=$((i+1)); [ $i -lt 50 ] || bad posisi "$places"; sleep 0.2; places=$(sed -n 's/.*<string name="at">\(.*\)<\/string>.*/\1/p' /data/data/$A/shared_prefs/board.xml 2>/dev/null); done
grep -q 'name="glass">[A-Za-z0-9+/=]\{100,\}<' /data/data/$A/shared_prefs/board.xml || bad kaca 'tidak diterima'
shot ''; said >/dev/null

# Each button where it is drawn, on the wide card first.
tap 365 418; heard overlay 'hud off|'; tap 451 418; heard kunci 'set lock off|'; tap 536 418; heard bypass 'set bypass on|'
tap 621 418 1; shot -tunggu; heard bersih 'do clean|'; sleep 1.2; shot -jawab; sleep 3.6
tap 180 320; tap 480 220; tap 480 320; heard halaman 'buka home|buka monitor|buka gaming|'
tap 620 562; tap 620 684; tap 620 800 2; heard 'tombol 3x2' 'hud off|set lock off|do clean|'; tap 140 700; heard 'kartu 2x2' 'buka home|'
tap 565 943; tap 645 943 2; heard 'tombol ramping' 'hud off|do clean|'

# Its icon in the app list. Nothing of the GPU may stay behind in this small process.
am start --display "$D" -n $A/.Open >/dev/null 2>&1; sleep 1.5; heard ikon 'buka home|'
cat "/proc/$(pidof $A)"/task/*/comm | grep -q RenderThread && bad ikon 'GPU ikut dinyalakan'
pss() { dumpsys meminfo $A </dev/null 2>/dev/null | sed -n 's/.*TOTAL PSS: *\([0-9]*\).*/\1/p'; }
busy=$(pss); cards 'wide,0,0,5,2;small,0,2,2,2;small,2,2,3,2;slim,0,4,5,1' 2.5; said >/dev/null

# Android stops the app all the time. The next touch works all the same.
kill -9 "$(pidof $A)"; sleep 0.6; tap 365 418 1.5; heard 'proses dimatikan' 'hud off|'; [ -n "$(pidof $A)" ] || bad 'proses dimatikan' 'tidak bangun'
# Away from the home screen: not a single message, and the app gives its memory back.
rm "$T/front"; sleep 6; said >/dev/null; logcat -c 2>/dev/null; sleep 12; n=$(logcat -d 2>/dev/null </dev/null | grep -c "Broadcasting: Intent.*$A/.Feed"); [ "$n" = 0 ] || bad 'di luar beranda' "$n kiriman"
# One widget less, then none: the worker knows, and stops for good until there is one.
: > "$T/front"; cards 'wide,0,0,5,2' 2.5; [ "$(count)" = $((own+1)) ] || bad 'satu tersisa' "$(count)"; cards '-' 2.5; [ "$(count)" = "$own" ] || bad 'semua dihapus' "$(count)"
[ "$own" != 0 ] || { logcat -c 2>/dev/null; sleep 8; n=$(logcat -d 2>/dev/null </dev/null | grep -c "Broadcasting: Intent.*$A/.Feed"); [ "$n" = 0 ] || bad 'tanpa widget' "$n kiriman"; }
cards 'wide,0,0,5,2' 2.5; [ "$(count)" = $((own+1)) ] || bad 'dipasang lagi' "$(count)"
# Nobody there: the note is taken back, and the card says so.
kill "$worker"; worker=; sleep 0.5; tap 365 418 3; [ -z "$(ls /data/data/$A/files)" ] || bad 'tanpa pekerja' "$(ls /data/data/$A/files)"; shot -sepi
echo "Widget di layar OK, RAM aplikasi (PSS) $busy KB dengan empat kartu, $(pss) KB dengan satu"
