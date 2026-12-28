#!/system/bin/sh
# Root, screen on: the real page in the real manager, closed at every kind of moment.
# The manager writes what a command still has to say into a page that is already
# gone, and crashes; so nothing may be left talking. Runs on a display nobody sees,
# as a module of its own that is removed again. Only readings, no setting is changed.
#   bash hud/build.sh test DIR && su -c 'sh tests/webui.sh DIR'
set -u
export PATH=/system/bin
dir=${1:?folder} here=${0%/*} id=rs4_uji_ui
[ "$(id -u)" = 0 ] && [ -s "$dir/hud-test.dex" ] || { echo "Perlu root dan hud-test.dex."; exit 1; }
[ ! -s /dev/rs4-ml-focus/game ] || { echo "Tutup gamenya dulu."; exit 1; }
M=/data/adb/modules/$id T=/dev/rs4-webui-test D=
rm -rf "$M" "$T"; mkdir -p "$M" "$T"; cp -a "$here"/../module/. "$M/"; : > "$M/skip_mount"; rm -f "$M"/*.rule "$M"/service.sh "$M"/post-fs-data.sh "$M"/boot-completed.sh "$M"/initrc/* 2>/dev/null
sed -i -e "s|^id=.*|id=$id|" -e 's|^name=.*|name=RS4 uji|' -e '/^updateJson/d' "$M/module.prop"
# Its own memory, and never the colour of the overlay.
sed -i -e "s|/data/adb/modules/rs4_compat_pack/|$M/|g" -e "s|'rs4.' + key|'rs4uji.' + key|g" -e "s|^function sendColor() {|&\n  return;|" "$M/webroot/app.js"
grep -q "^  return;" "$M/webroot/app.js" || { echo "sendColor berubah"; exit 1; }
find "$M" -type d -exec chmod 755 {} +; find "$M" -type f -exec chmod 644 {} +
end() { [ -z "$D" ] || { input -d "$D" keyevent 4; sleep 1; }; : > "$T/quit"; sleep 0.4; rm -rf "$M" "$T"; }
trap end EXIT; trap 'exit 1' HUP INT TERM
CLASSPATH=$dir/hud-test.dex app_process /system/bin --nice-name=rs4-screen local.rs4.hud.Screen 720 1612 320 "$T" </dev/null >/dev/null 2>&1 &
n=0; until [ -s "$T/id" ]; do n=$((n+1)); [ $n -lt 60 ] || exit 1; sleep 0.1; done; D=$(cat "$T/id")
app=$(pm list packages 2>/dev/null </dev/null | grep -E '^package:(com.resukisu.resukisu|me.weishu.kernelsu)$' | head -n 1); app=${app#package:}
[ -n "$app" ] || { echo "Manager tidak ditemukan."; exit 1; }
crashes() { logcat -d -b crash 2>/dev/null | grep -c "Process: $app"; }
talking() { ps -A -o ARGS 2>/dev/null | grep -cE "^(/system/bin/)?sh $M/action.sh (page|stream)"; }
begin() { am start --display "$D" -n "$app/.ui.webui.WebUIActivity" -d "kernelsu://webui/$id" --es id "$id" --es name RS4 >/dev/null 2>&1; sleep "$1"; }
page() { input -d "$D" tap "$1" 1526; sleep "$2"; }
# $1: what this moment is. Closes the page and waits longer than any reading takes.
close() {
    seen=$(talking) before=$(crashes); input -d "$D" keyevent 4; sleep 0.6; left=$(talking); sleep 6; after=$(crashes)
    echo "$1: berjalan $seen, tersisa $left, crash $((after-before))"
    [ "$after" = "$before" ] && [ "$left" = 0 ] || bad=1
}
bad=0
begin 5; close 'Beranda, pembacaan 3 detik'
# A reader that was only just started when the page goes has not left its name yet.
for wait in 0.05 0.2 0.4 0.6; do begin 3; page 227 $wait; close "Gaming, $wait detik setelah pindah dari Beranda"; done
begin 3; page 493 5; close 'Monitor, pembacaan 2 detik'
begin 3; page 493 1.6; page 360 0.3; close 'Kontrol, sedang memuat'
for wait in 0.8 1.2 1.6; do begin $wait; close "Beranda, $wait detik setelah dibuka, tanpa disentuh"; done
# Covered by another app and back again: it reads on.
begin 3; am start --display "$D" -a android.settings.SETTINGS >/dev/null 2>&1; sleep 2.5; gone=$(talking); input -d "$D" keyevent 4; sleep 4; back=$(talking)
echo "Tertutup aplikasi lain: berjalan $gone, tampil lagi: berjalan $back"; [ "$gone$back" = 01 ] || bad=1
close 'Setelah dibuka lagi'
[ "$bad" = 0 ] && echo "WebUI di manager OK" || { echo "GAGAL"; exit 1; }
