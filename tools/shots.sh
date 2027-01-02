#!/system/bin/sh
# Root, screen on: takes the pictures of the WebUI for docs/preview. The page runs
# in the manager on a display nobody sees, with the answers of demo-action.sh and
# its own memory, so neither the phone nor the theme chosen by its owner matters.
#   bash hud/build.sh test DIR && su -c 'sh tools/shots.sh DIR OUT'
set -u
export PATH=/system/bin
dir=${1:?folder} out=${2:?folder} here=${0%/*}
[ "$(id -u)" = 0 ] && [ -s "$dir/hud-test.dex" ] || exit 1
M=/data/adb/modules/rs4_demo_ui T=/dev/rs4-shots
rm -rf "$M" "$T"; mkdir -p "$M/webroot" "$T"
cp -R "$here"/../module/webroot/. "$M/webroot/" || exit 1
cp "$here/demo-action.sh" "$M/action.sh"; : > "$M/skip_mount"
printf 'id=rs4_demo_ui\nname=RS4 contoh\nversion=v0\nversionCode=1\nauthor=contoh\ndescription=Folder sementara untuk gambar dokumentasi\n' > "$M/module.prop"
sed -i -e 's|/data/adb/modules/rs4_compat_pack/|/data/adb/modules/rs4_demo_ui/|' -e "s|'rs4.' + key|'rs4demo.' + key|g" -e "s|keep.get('mode', 'auto')|'dark'|" -e "s|keep.get('palette', 'aurora')|'${3:-aurora}'|" "$M/webroot/app.js"
chmod 755 "$M" "$M/action.sh"; chmod 644 "$M/module.prop"
find "$M/webroot" -type d -exec chmod 755 {} +
find "$M/webroot" -type f -exec chmod 644 {} +
# Leave the page first: the manager does not like its display or the module to vanish.
D=
end() { [ -z "$D" ] || { input -d "$D" keyevent 4; sleep 1; }; : > "$T/quit"; sleep 0.4; rm -rf "$M" "$T"; }
trap end EXIT; trap 'exit 1' HUP INT TERM
CLASSPATH=$dir/hud-test.dex app_process /system/bin --nice-name=rs4-screen local.rs4.hud.Screen 720 1612 320 "$T" </dev/null >/dev/null 2>&1 &
n=0; until [ -s "$T/id" ]; do n=$((n+1)); [ $n -lt 60 ] || exit 1; sleep 0.1; done; D=$(cat "$T/id")
app=$(pm list packages 2>/dev/null </dev/null | grep -E '^package:(com.resukisu.resukisu|me.weishu.kernelsu)$' | head -n 1); app=${app#package:}
[ -n "$app" ] || { echo "Manager tidak ditemukan."; exit 1; }
am start --display "$D" -n "$app/.ui.webui.WebUIActivity" -d kernelsu://webui/rs4_demo_ui --es id rs4_demo_ui --es name RS4 >/dev/null 2>&1; sleep 5
shot() { echo "$out/$1.png" > "$T/shot"; n=0; while [ -e "$T/shot" ] && [ $n -lt 60 ]; do n=$((n+1)); sleep 0.05; done; echo "$1"; }
page() { input -d "$D" tap "$1" 1526; sleep "${2:-2.4}"; }
# Slowly, so that nothing keeps rolling. The scroll bar needs a moment to fade.
scroll() { input -d "$D" swipe 360 1400 360 $((1400-$1)) 1500; sleep "${2:-0.4}"; }
shot beranda; page 227; shot gaming; scroll 1050; scroll 290 1.6; shot saran; scroll 1050; scroll 1050; scroll 200 1.6; shot otomatis
page 493 9; shot monitor; page 360; shot kontrol; page 627; shot tema; scroll 1050; scroll 60 1.6; shot tema-widget
