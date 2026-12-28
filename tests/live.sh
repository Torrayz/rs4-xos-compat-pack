#!/system/bin/sh
# Root, phone unlocked, no game running: the installed pack with a real game on the
# real screen for about a minute. The notification panel of XOS must stay shut,
# open after three swipes, lock again, and be free once the game is gone. On the
# lock screen XOS pauses the game when the panel opens, so that proves nothing.
#   bash tests/game/build.sh DIR && su -c 'sh tests/live.sh DIR [PICTURE.png]'
set -u
export PATH=/system/bin
dir=${1:?folder} picture=${2:-} app=id.uji.gamebaru ML=/dev/rs4-ml-focus
[ "$(id -u)" = 0 ] && [ -s "$dir/game.apk" ] && [ ! -s $ML/game ] && kill -0 "$(cat $ML/pid)" 2>/dev/null || { echo "Perlu root, game.apk, modul aktif, dan tidak ada game."; exit 1; }
case "$(dumpsys -t 3 window policy </dev/null 2>/dev/null | grep -m1 -iE 'showing=')" in *howing=true*) echo "Buka kunci HP dulu."; exit 1 ;; esac
[ "$(cat /sys/class/leds/lcd-backlight/brightness)" -gt 0 ] || { echo "Layar harus menyala."; exit 1; }
end() { am force-stop $app; pm uninstall $app >/dev/null 2>&1; cmd statusbar collapse </dev/null; }
trap end EXIT; trap 'exit 1' HUP INT TERM
bad() { echo "GAGAL $1: $2"; cat $ML/status; exit 1; }
ask() { local n=0; until eval "$2"; do n=$((n+1)); [ $n -lt "${3:-40}" ] || bad "$1" "$(eval "${4:-:}")"; sleep 0.2; done; }
front() { dumpsys -t 2 window </dev/null 2>/dev/null | grep -m1 mCurrentFocus | sed 's/.* u0 //; s/}$//'; }
# The record that the shell holds, which is ours. None at all means free.
flag() { f=$(dumpsys statusbar </dev/null 2>/dev/null | sed -n 's/.*what1=\(0x[0-9a-f]*\).*StatusBarShellCommandToken.*/\1/p' | head -n 1); echo "${f:-0x0}"; }
locked() { [ $(($(flag) & 0x10000)) != 0 ]; }
top() { input swipe "$1" 2 "$1" 480 150; sleep "${2:-0.25}"; }
pm install -r "$dir/game.apk" >/dev/null || bad pasang $app
am start -n $app/.Main >/dev/null 2>&1
ask 'dikenali' '[ -s $ML/game ]' 80 front; read -r uid name pid rest < $ML/game; [ "$name" = $app ] || bad nama "$name"
ask 'kunci terpasang' 'locked' 60 flag; [ "$(front)" = "$app/$app.Main" ] || bad 'game di depan' "$(front)"; echo "terkunci: $(cat $ML/status)"
top 500 1.2; [ "$(front)" = "$app/$app.Main" ] || bad 'satu usapan' "$(front)"
[ -z "$picture" ] || { top 500 0.6; screencap -p "$picture"; }
sleep 2.8; top 500 0.9; top 500 0.9; [ "$(front)" = "$app/$app.Main" ] || bad 'dua usapan' "$(front)"; echo "satu dan dua usapan: panel tetap tertutup"
# Quick and slow fingers. While the panel is open, the session and the overlay stay.
from=$(ls -la $ML/hud | tr -s ' ' | cut -d' ' -f7)
for speed in 100 200 350 600; do
    sleep 2.8; for i in 1 2 3; do input swipe 500 2 500 480 $speed; sleep 0.2; done
    ask "tiga usapan $speed ms" 'case "$(front)" in NotificationShade*|*StatusBar*) ;; *) false ;; esac' 15 'echo "$(front) $(flag)"'
    sleep 1.2; case "$(front)" in NotificationShade*|*StatusBar*) ;; *) bad "terbuka lalu tertutup sendiri, $speed ms" "$(front)" ;; esac; locked && bad "terkunci selagi terbuka, $speed ms" "$(flag)"
    seen="$(cat /proc/$pid/cpuset) $(cmd activity get-uid-state "$uid" </dev/null)"; [ -s $ML/game ] || bad "sesi berakhir, $speed ms" "$seen"
    cmd statusbar collapse </dev/null; t=$(date +%s%N); ask "terkunci lagi, $speed ms" 'locked' 60 'echo "$(flag) $seen"'; echo "tiga usapan $speed ms: terbuka, terkunci lagi $((($(date +%s%N)-t)/1000000)) ms setelah ditutup ($seen)"
    top 500 0.9; [ "$(front)" = "$app/$app.Main" ] || bad "setelah dikunci lagi, $speed ms" "$(front)"
done
[ "$(ls -la $ML/hud | tr -s ' ' | cut -d' ' -f7)" = "$from" ] || bad 'overlay yang sama' 'dimulai ulang'
sleep 2.8; top 1300; top 1300; top 1300; ask 'sisi kanan membuka' '[ "$(front)" != "$app/$app.Main" ]' 15 front; echo "tiga usapan di kanan: terbuka ($(front))"; cmd statusbar collapse </dev/null; ask 'terkunci lagi' 'locked' 60 flag
am force-stop $app; ask 'dilepas' '[ ! -e $ML/game ] && ! locked' 40 flag; echo "game ditutup: kunci dilepas ($(flag))"
echo "Kunci panel di layar asli OK"
