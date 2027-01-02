#!/system/bin/sh
# Run unprivileged in Termux. Android's commands and the kernel nodes are fixtures.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-control.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
dir=$PWD/module
. ./module/journal.sh; . ./module/play.sh; . ./module/lib/idle-apps.sh; . ./module/lib/renderer.sh; . ./module/control.sh
pl_run=$tmp/run pl_set=$tmp/set pl_proc=$tmp/proc pl_net=$tmp/net ct_vm=$tmp/swap ct_io=$tmp/io ct_online=$tmp/online tb_mem=$tmp/mem
mkdir "$pl_run" "$tmp/db"; echo 100 > "$ct_vm"; echo '[mq-deadline] kyber none' > "$ct_io"; echo 0 > "$ct_online"; : > "$tmp/calls"
echo 'MemAvailable: 2048000 kB' > "$tb_mem"
rs_event() { echo "$*" >> "$tmp/events"; }; rs_log() { rs_event "$@"; }; sleep() { :; }; idle_apps() { echo com.idle.one; echo com.idle.two; }
mkdir -p "$tmp/net/wlan0" "$tmp/proc/net"; echo up > "$tmp/net/wlan0/operstate"; echo Iface > "$tmp/proc/net/route"
stubborn= reach=0
v() { cat "$tmp/db/$1" 2>/dev/null || echo null; }
cmd() {
    echo "$*" >> "$tmp/calls"
    case "$*" in
        'settings --user 0 get '*) v "$5.$6" ;;
        'settings --user 0 put '*) [ -n "$stubborn" ] || echo "$7" > "$tmp/db/$5.$6" ;;
        'settings --user 0 list global') for f in "$tmp"/db/global.*; do echo "${f##*global.}=$(cat "$f")"; done; echo 'game_space_com.game.one=1'; echo 'game_space_com.gone=1'; echo 'game_space_x;reboot=1' ;;
        'power set-mode '*) [ -n "$stubborn" ] || echo "$3" > "$tmp/db/global.low_power" ;;
        'notification set_dnd priority') echo 1 > "$tmp/db/global.zen_mode" ;;
        'notification set_dnd off') echo 0 > "$tmp/db/global.zen_mode" ;;
        'uimode night') echo "Night mode: $(v night)" ;;
        'uimode night '*) echo "$3" > "$tmp/db/night"; echo "Night mode: $3" ;;
        'wifi set-scan-always-available '*) case "$3" in enabled) echo 1 ;; *) echo 0 ;; esac > "$tmp/db/global.wifi_scan_always_enabled" ;;
        'wifi force-low-latency-mode '*) [ -z "$stubborn" ] ;;
        'activity kill '*) echo 'MemAvailable: 2560000 kB' > "$tb_mem" ;;
        'activity force-stop '*) ;;
        'package list packages --user 0') echo package:com.user.app; echo package:com.game.one; echo package:com.game.onetwo ;;
        'package path --user 0 com.game.one'|'package path --user 0 com.user.app') echo 'package:/data/app/x/base.apk' ;;
        'package path --user 0 com.android.phone') echo 'package:/system/priv-app/x.apk' ;;
        'game set --downscale '*)
            [ -z "$stubborn" ] || return 0
            local ratio=$4
            [ "$ratio" != disable ] || ratio=1.0
            echo "[Name:$5 Modes: {2=[Game Mode:2,Scaling:0.7,Use Angle:false], 4=[Game Mode:4,Scaling:$ratio,Use Angle:false]}]" > "$tmp/db/scale.$5"
            echo custom > "$tmp/db/mode.$5" ;;
        'game reset '*) rm -f "$tmp/db/scale.$3" ;;
        'game list-configs '*) if [ -e "$tmp/db/scale.$3" ]; then v "scale.$3"; else echo "$3 interventions: "; fi ;;
        'game list-modes com.game.'*) echo "$3 current mode: $(cat "$tmp/db/mode.$3" 2>/dev/null || echo standard), available game modes: [standard,custom]" ;;
        'game list-modes '*) echo "Package $3 is not of game type, to use the game mode commands, it must specify game category in the manifest" ;;
        'window size') echo 'Physical size: 720x1612'; [ ! -e "$tmp/db/override" ] || echo 'Override size: 540x1209' ;;
        'netpolicy get restrict-background') echo "Restrict background status: $(v data)" ;;
        'netpolicy set restrict-background '*) [ -n "$stubborn" ] || case "$4" in true) echo enabled ;; *) echo disabled ;; esac > "$tmp/db/data" ;;
        'statusbar send-disable-flag '*) echo "$3" > "$tmp/db/shade"; [ ! -e "$tmp/leaves" ] || . "$tmp/leaves" ;;
        'statusbar expand-'*) echo "$2" > "$tmp/db/shown" ;;
    esac
}
service() { echo "service $*" >> "$tmp/calls"; echo 'Result: Parcel(NULL)'; }
svc() { echo "svc $*" >> "$tmp/calls"; }
nc() { return "$reach"; }
bad() { echo "GAGAL baris $1: '$2', harusnya '$3'"; exit 1; }
is() { [ "$1" = "$2" ] || bad "$3" "$1" "$2"; }
has() { case "$1" in *"$2"*) ;; *) bad "$3" "$1" "$2" ;; esac; }
# ct_fail exits: run in a subshell and keep the code.
try() { out=$( ( "$@" ) 2>&1 ); code=$?; }
field() { ct_status | sed -n "s/^$1: //p"; }

# Unknown names, values and anything a shell could misread never reach Android.
for bad in 'refresh 75' 'refresh 60;id' 'color 101' 'color -1' 'anim 2' 'dark yes' 'saver 1' 'dns 1.1.1.1' 'swap 0' 'swap 200' 'io $(id)' 'io Bfq' 'foo on' ' '; do
    : > "$tmp/calls"; set -f; try ct_set ${bad:-x}; set +f
    [ "$code" != 0 ] && [ ! -s "$tmp/calls" ] || bad 1 "$bad: $code $(cat "$tmp/calls")" ditolak
done
# Each control answers only after reading its value back.
is "$(field 'Respons sentuhan')" auto touch1
is "$(field 'Hemat otomatis')" off reserve
try ct_set reserve on; is "$(field 'Hemat otomatis')" on reserve2
try ct_set reserve off; is "$(field 'Hemat otomatis')" off reserve3
for level in light quick max auto; do
    try ct_set touch "$level"; is "$code:$(field 'Respons sentuhan')" "0:$level" touch2
done
try ct_set touch 'max;id'; is "$code:$(cat "$pl_set/touch")" 1:auto touch3
echo rusak > "$pl_set/touch"; is "$(field 'Respons sentuhan')" auto touch4
rm "$pl_set/touch"; mkdir "$pl_set/touch.new"; try ct_set touch quick; is "$code" 1 touch5; rmdir "$pl_set/touch.new"
try ct_set refresh 120; is "$code$(v system.tran_refresh_mode)" 0120 2; is "$(field Layar)" 120 3
try ct_set anim 0.5; is "$code$(v global.animator_duration_scale)" 00.5 4; is "$(field Animasi)" 0.5 5; has "$out" '0,5x' 6
try ct_set dark on; is "$code$(field Gelap)" 0on 7; try ct_set dark off; is "$code$(field Gelap)" 0off 8
try ct_set scan off; is "$code$(field Pindai)" 0off 9; try ct_set scan on; is "$code$(field Pindai)" 0on 10
try ct_set bypass on; is "$code$(field Bypass)" 0on 11; try ct_set bypass off; is "$code$(field Bypass)" 0off 12
grep -q '^S .*Sakelar bypass XArena OFF' "$tmp/events" || bad switchlog '' OFF
: > "$tmp/events"; stubborn=1; try ct_set bypass on; stubborn=
is "$code$(field Bypass)" 1off switchrejected
grep -q '^E .*bypass: on.*berbeda' "$tmp/events" && ! grep -q '^S ' "$tmp/events" || bad result "$(cat "$tmp/events")" ditolak
(
    cmd() { return 9; }
    try ct_set bypass on; is "$code" 1 binder; has "$out" 'kode 9' binder
    df() { echo 'disk 0 1 100'; }
    try ct_do cache; is "$code" 1 cache; has "$out" 'kode 9' cache
    try ct_do clean; is "$code" 1 clean; has "$out" '2 permintaan ditolak' clean
) || exit 1
try ct_set saver on; is "$code$(field Hemat)" 0on 13; try ct_set saver off; is "$code$(field Hemat)" 0off 14
echo 1 > "$ct_online"; try ct_set saver on; is "$code" 1 15; has "$out" 'charger dicabut' 16; echo 0 > "$ct_online"
stubborn=1; try ct_set refresh 60; is "$code" 1 17; try ct_set saver on; is "$code" 1 18; try ct_set anim 1; is "$code" 1 19; stubborn=
# Kernel and SurfaceFlinger values are saved and set again at boot.
try ct_set swap 160; is "$code$(cat "$ct_vm")$(cat "$pl_set/swap")" 0160160 20
( echo() { case "$1" in kyber) builtin echo '[kyber] mq-deadline none' ;; *) builtin echo "$@" ;; esac; }; ct_set io kyber ) >/dev/null 2>&1; is "$?" 0 21; is "$(cat "$pl_set/io")" kyber 22; is "$(field Penjadwal)" kyber 23; is "$(field 'Penjadwal pilihan')" 'kyber mq-deadline none' 24
try ct_set io ssg; is "$code" 1 25; is "$(cat "$pl_set/io")" kyber 26
: > "$tmp/calls"; for c in '0 0.00' '100 1.00' '112 1.12' '140 1.40'; do ct_color ${c% *}; has "$(tail -n 1 "$tmp/calls")" "1022 f ${c#* }" 27; done
try ct_set color 125; is "$code$(cat "$pl_set/color")" 0125 28
echo 100 > "$ct_vm"; : > "$tmp/calls"; ct_boot; is "$(cat "$ct_vm")" 160 29; has "$(cat "$tmp/calls")" '1022 f 1.25' 30
# DNS: an unreachable server must leave the phone as it was.
try ct_set dns adguard; is "$code$(field DNS)" 0adguard 31; reach=1; try ct_set dns google; is "$code$(field DNS)" 1adguard 32; has "$out" 'Tidak ada yang diubah' 33
try ct_set dns off; is "$code$(field DNS)" 0off 34; try ct_set dns auto; is "$(field DNS)" auto 35; reach=0; try ct_set dns cloudflare; is "$(field DNS)" cloudflare 36
echo hostname > "$tmp/db/global.private_dns_mode"; echo dns.punyaku.id > "$tmp/db/global.private_dns_specifier"; is "$(field DNS)" lain 37

# Do not disturb belongs to whoever switched it on.
echo 0 > "$tmp/db/global.zen_mode"
quiet_set on; is "$(v global.zen_mode)" 1 40; [ -e "$pl_set/undo.quiet" ] || bad 41 '' jurnal; quiet_set off; is "$(v global.zen_mode)" 0 42; [ ! -e "$pl_set/undo.quiet" ] || bad 43 jurnal ''
echo 1 > "$tmp/db/global.zen_mode"; quiet_set on; quiet_set off; is "$(v global.zen_mode)" 1 44
echo 0 > "$tmp/db/global.zen_mode"; quiet_set on; echo 2 > "$tmp/db/global.zen_mode"; quiet_set off; is "$(v global.zen_mode)" 2 45
echo 0 > "$tmp/db/global.zen_mode"; quiet_set on; try ct_set quiet on; is "$code" 0 46; quiet_set off; is "$(v global.zen_mode)" 1 47; echo 0 > "$tmp/db/global.zen_mode"
# Mobile data for the game: Android's own Data Saver, never taken over from the user.
echo disabled > "$tmp/db/data"; data_first on; is "$(v data)" enabled 52; [ -e "$pl_set/undo.data" ] || bad 53 '' jurnal; data_first off; is "$(v data)" disabled 54; [ ! -e "$pl_set/undo.data" ] || bad 55 jurnal ''
echo enabled > "$tmp/db/data"; data_first on; [ ! -e "$pl_set/undo.data" ] || bad 56 jurnal ''; data_first off; is "$(v data)" enabled 57; echo disabled > "$tmp/db/data"
stubborn=1; data_first on && bad 58 '' gagal; [ ! -e "$pl_set/undo.data" ] || bad 59 jurnal ''; stubborn=
# The phone went down in the middle of a game. RAM is empty, storage is not.
data_first on; quiet_set on; rm -rf "$pl_run"; mkdir "$pl_run"; ( . ./module/play.sh; pl_run=$tmp/run pl_set=$tmp/set pl_proc=$tmp/proc; play_end ); is "$(v data) $(v global.zen_mode)" 'disabled 0' 59b
# Which network: Wi-Fi first, mobile data by its route, calls over LTE do not count.
nets() { net_now; echo "$net"; }; is "$(nets)" wifi 59c; echo down > "$pl_net/wlan0/operstate"; is "$(nets)" none 59d; echo 'ccmni2 0000000A 00000000' > "$pl_proc/net/route"; is "$(nets)" data 59e; echo up > "$pl_net/wlan0/operstate"
# Wi-Fi: one command per change, none without a journal.
: > "$tmp/calls"; wifi_fast off; wifi_fast on; wifi_fast on; is "$(wc -l < "$tmp/calls")" 1 48; wifi_fast off; wifi_fast off; is "$(wc -l < "$tmp/calls")" 2 49
stubborn=1; wifi_fast on && bad 50 '' gagal; [ ! -e "$pl_run/wifi" ] || bad 51 jurnal ''; stubborn=
wifi_fast on; quiet_set on; data_first on; : > "$pl_run/shade"
(
    cmd() {
        case "$*" in
            *'get global zen_mode') echo 1 ;;
            'netpolicy get restrict-background') echo enabled ;;
            *) return 8 ;;
        esac
    }
    play_end && bad retry '' refused
    play_end && bad retry '' refused
    for f in "$pl_run/wifi" "$pl_run/shade" "$pl_set/undo.quiet" "$pl_set/undo.data" "$pl_run/retry"; do [ -e "$f" ] || bad retry "$f" journal; done
) || exit 1
play_end || bad retry '' restored
is "$(v global.zen_mode) $(v data)" '0 disabled' retry
[ ! -e "$pl_run/retry" ] || bad retry '' resolved
rm -f "$tmp/db/shade"

# Overlay settings: only listed keys and values, one line per key.
try ct_hud on; is "$code" 0 60; try ct_hud set size 120; try ct_hud set size 90; try ct_hud set items cpu,power; try ct_hud set color 0a1b2c-ffffff-101010; try ct_hud set items none; is "$code" 0 61
is "$(sort "$pl_set/hud" | tr '\n' ' ')" 'color=0a1b2c-ffffff-101010 items=none on=1 size=90 ' 62; is "$(field 'Overlay warna')" 0a1b2c-ffffff-101010 63
for bad in 'size 20' 'size 1000' 'size x' 'alpha 5' 'rate 100' 'capture 2' 'lock 2' 'swipes 1' 'swipes 5' 'warn on' 'items cpu,rm' 'items ,' 'color 0a1b2c' 'color 0A1B2C-ffffff-101010' 'color ../../-ffffff-101010' 'on 5' 'x y'; do try ct_hud set $bad; [ "$code" != 0 ] || bad 64 "$bad" ditolak; done
is "$(wc -l < "$pl_set/hud")" 4 65
# The overlay itself: started once with its arguments, checked before it is killed.
taskset() { echo "$CLASSPATH $*" > "$tmp/started"; }
: > "$tmp/none"; dir=$tmp; hud_start game 80 MLBB && bad 66 '' 'tanpa dex'; echo dex > "$tmp/hud.dex"
hud_start game 80 MLBB; wait; has "$(cat "$tmp/started")" "$tmp/hud.dex 3f /system/bin/app_process" 67; has "$(cat "$tmp/started")" "-Drs4.run=$pl_run /system/bin --nice-name=rs4-hud local.rs4.hud.Hud game 80 $tmp $pl_set MLBB" 68
sleeper() { mkdir -p "$pl_proc/$1"; printf '%s\0' "$2" > "$pl_proc/$1/cmdline"; echo "$1" > "$pl_run/hud"; }
kill() { echo "$1" >> "$tmp/killed"; }; : > "$tmp/killed"
sleeper 4242 rs4-hud; hud_alive || bad 69 '' hidup; hud_hide; is "$(cat "$tmp/killed")" 4242 70; [ ! -e "$pl_run/hud" ] || bad 71 catatan ''
sleeper 4243 com.other.app; hud_hide; sleeper '1' rs4-hud; hud_hide; sleeper 'x;y' rs4-hud; hud_hide; is "$(cat "$tmp/killed")" 4242 72
# A whole game: defaults, then everything switched off, then the guard after a crash.
: > "$tmp/calls"; rm -f "$tmp/started" "$pl_set/wifi"; echo old > "$pl_run/ping"; play_begin 80 MLBB; wait; [ -s "$tmp/started" ] && [ -e "$pl_run/wifi" ] && [ ! -e "$pl_set/undo.quiet" ] && [ ! -e "$pl_set/undo.data" ] && [ ! -e "$pl_run/ping" ] || bad 73 '' bawaan
play_end; [ ! -e "$pl_run/wifi" ] && [ ! -e "$pl_run/hud" ] || bad 74 sisa ''; is "$(tail -n 1 "$tmp/calls")" 'wifi force-low-latency-mode disabled' 75
rm -f "$tmp/started"; try ct_hud off; is "$code" 0 76; try ct_set lock off; is "$code$(field 'Kunci panel')" 0off 76b; try ct_set fastwifi off; try ct_set silent on; : > "$tmp/calls"; play_begin 80 MLBB; wait; [ ! -e "$tmp/started" ] && [ ! -e "$pl_run/wifi" ] && [ -e "$pl_set/undo.quiet" ] || bad 77 '' 'hanya senyap'
is "$(field Overlay)$(field 'Wi-Fi main')$(field 'Senyap main')" offoffon 78; ( . ./module/play.sh; pl_run=$tmp/run pl_set=$tmp/set pl_proc=$tmp/proc; play_end ); is "$(v global.zen_mode)" 0 79
# A preference changed during a game follows at once.
echo '10301 com.game.one 80 x' > "$pl_run/game"; try ct_set fastwifi on; [ -e "$pl_run/wifi" ] || bad 80 '' langsung; try ct_set firstdata on; is "$code$(v data)" 0enabled 80b; try ct_set firstdata off; is "$(v data) $(field 'Data main')" 'disabled off' 80c; try ct_hud on; wait; has "$out" 'Overlay tampil' 81; try ct_hud demo; is "$code" 1 82; rm "$pl_run/game"; play_end

# The panel lock. It needs a game and somebody who counts the swipes.
sleeper 4242 rs4-hud; shade() { v shade; }; rm -f "$tmp/db/shade"
shade_lock on && bad 83 '' 'tanpa game'; is "$(shade)" null 84; echo '10301 com.game.one 80 x' > "$pl_run/game"
shade_lock on; is "$(shade)" statusbar-expansion 85; play_watch; is "$(shade)" statusbar-expansion 86; shade_lock off; is "$(shade)" none 87; [ ! -e "$pl_run/shade" ] || bad 88 jurnal ''
# The overlay died: the next look opens the panel again.
shade_lock on; rm "$pl_run/hud"; play_watch; is "$(shade)" none 89; sleeper 4242 rs4-hud
# The game ends while the lock is being asked for, at each of the two moments.
echo 'rm -f "$tmp/leaves" "$pl_run/shade"' > "$tmp/leaves"; shade_lock on && bad 90a '' 'permainan selesai'; is "$(shade)" none 90b
echo 'rm -f "$tmp/leaves" "$pl_run/game"' > "$tmp/leaves"; shade_lock on && bad 90c '' 'permainan selesai'; is "$(shade)" none 90d; [ ! -e "$pl_run/shade" ] || bad 90e jurnal ''
echo '10301 com.game.one 80 x' > "$pl_run/game"
# Opened on purpose: stays open until the user closes it, then locks again.
looks=0; dumpsys() { looks=$(($(cat "$tmp/looks" 2>/dev/null || echo 0)+1)); echo $looks > "$tmp/looks"; if [ $looks -le 3 ]; then echo '  mCurrentFocus=Window{1 u0 NotificationShade}'; else echo '  mCurrentFocus=Window{2 u0 com.game.one/x}'; fi; }
shade_lock on; : > "$tmp/calls"; shade_open right; is "$(v shown) $(shade) $(cat "$tmp/looks") $(grep -c 'statusbar expand' "$tmp/calls")" 'expand-settings statusbar-expansion 5 1' 90f; rm "$tmp/looks"
# The system ignored the first call: asked a second time, not more often.
echo 90 > "$tmp/looks"; : > "$tmp/calls"; shade_open left; is "$(shade) $(grep -c 'statusbar expand-notifications' "$tmp/calls")" 'statusbar-expansion 2' 90f2; rm "$tmp/looks"
# The game ended meanwhile: the panel stays free.
sleep() { rm -f "$pl_run/shade"; }; shade_open left; is "$(v shown) $(shade)" 'expand-notifications none' 90g; sleep() { :; }
# Switched off by hand in the middle of a game: with the overlay gone as well, nobody is left.
try ct_set lock on; is "$code" 0 90h; shade_lock on; try ct_hud off; [ -e "$pl_run/hud" ] || bad 90h '' 'overlay tetap menghitung'; try ct_set lock off; is "$(shade)" none 90i; [ ! -e "$pl_run/hud" ] || bad 90j overlay ''
rm "$pl_run/game"; try ct_hud on; try ct_set lock on; is "$(field 'Kunci panel') $(field Overlay)" 'on on' 90k; play_end; dumpsys() { :; }

# Alat: no session changes from a demo, a stale HUD or a mode without touch tuning.
try ct_play wifi on 80; is "$code" 1 hudDemo
echo '10301 com.game.one 80 x' > "$pl_run/game"; echo 'Hemat Daya' > "$pl_run/last_mode"
try ct_play wifi on 80; is "$code" 1 hudGone
sleeper 4242 rs4-hud
echo auto > "$pl_set/touch"
try ct_play touch max 80; is "$code $(cat "$pl_set/touch")" '1 auto' hudEco
echo Performa > "$pl_run/last_mode"
for bad in 'touch max 81' 'touch quick 0' 'touch quick' 'touch turbo 80' 'data on 81' 'wifi on 81'; do
    try ct_play $bad; is "$code $(cat "$pl_set/touch")" '1 auto' hudSession
done
is "$(ct_play | tr '\n' ' ')" 'touch=auto wifi=off net=wifi ' 90
has "$(ct_play touch quick 80)" touch=quick hudTouch
touch_pref; is "$pref" quick hudWorker
echo Seimbang > "$pl_run/last_mode"; has "$(ct_play touch max 80)" touch=max hudTouch2
is "$(ct_play wifi on 80 | tr '\n' ' ')" 'Wi-Fi latensi rendah aktif wifi=on net=wifi ' 91; ct_play wifi off 80 >/dev/null
echo down > "$pl_net/wlan0/operstate"
try ct_play wifi on 80; is "$code" 1 hudHandover; has "$out" net=data hudHandover
[ ! -e "$pl_run/wifi" ] || bad hudHandover wifi off
is "$(ct_play data on 80 | tail -n 2 | tr '\n' ' ')" 'net=data data=on ' 92b; has "$(ct_play data off 80)" data=off 92c
echo enabled > "$tmp/db/data"; has "$(ct_play)" data=system hudExternal; echo disabled > "$tmp/db/data"
rm "$pl_run/game" "$pl_run/last_mode" "$pl_run/hud"
# Changing HUD preferences does not query netpolicy, even on mobile data.
: > "$tmp/calls"
for pair in 'size 120' 'swipes 4' 'alpha 40' 'rate 2000' 'warn 0' 'capture 0' 'items none' 'items ping,gpu,batt,hz'; do
    set -- $pair; try ct_play "$1" "$2"; is "$code $(grep "^$1=" "$pl_set/hud")" "0 $1=$2" "hud/$1"
done
is "$(cat "$tmp/calls")" '' hudLocal
# A concurrent WebUI edit must not erase a live choice or report false success.
(
    flock -n 0 || exit 1
    try ct_play rate 1000; is "$code $(grep '^rate=' "$pl_set/hud")" '1 rate=2000' hudBusy
) < "$pl_set" || exit 1
try ct_hud set alpha 55; is "$code" 0 hudSlider
try ct_play alpha 55; is "$code" 2 hudPreset
is "$(grep '^alpha=' "$pl_set/hud")" alpha=55 hudKeepsSlider
ct_play size 100 >/dev/null
for bad in 'size 90' 'size' 'mode 2' 'bypass on' 'quiet on' 'clean now' reboot 'wifi x 80' 'grip 1' 'lock;id on' 'scale 90' 'alpha 1' 'rate 1' 'swipes 5' 'capture on' 'warn 2' 'items gpu,none' 'items cpu,cpu' 'items a,b' 'items ram,gpu,cpu,batt,ping'; do try ct_play $bad; [ "$code" != 0 ] || bad 93 "$bad" ditolak; done
is "$(grep '^items=' "$pl_set/hud")" items=ping,gpu,batt,hz hudRejected
ct_play lock off >/dev/null; hud_pref lock 1; is "$pref" 0 92d; ct_play lock on >/dev/null; echo up > "$pl_net/wlan0/operstate"
echo 'MemAvailable: 2048000 kB' > "$tb_mem"; is "$(ct_clean)" '2 ditutup • RAM +500 MB' 97
# Palms at the sides. The other screen of this phone has no such chip. The overlay
# writes the rotation and a note; whoever ends the game puts the chip back.
is "$(field 'Anti salah sentuh')" none 98a; try ct_set grip on; is "$code" 1 98b; echo 1 > "$pl_proc/tp_rotate"
is "$(field 'Anti salah sentuh')" off 98c; try ct_set grip on; is "$code $(field 'Anti salah sentuh') $(grep grip= "$pl_set/hud")" '0 on grip=1' 98d
try ct_hud off; try ct_set lock off; hud_wanted || bad 98e '' 'sentuhan butuh overlay'; has "$(ct_play grip off)" 'Sentuhan kembali seperti bawaan' 98f; hud_wanted && bad 98g '' 'tidak ada yang butuh'
try ct_hud on; try ct_set lock on; sleeper 4242 rs4-hud; grip_off; is "$(cat "$pl_proc/tp_rotate")" 1 98h; echo 1 > "$pl_run/grip"; play_watch; is "$(cat "$pl_proc/tp_rotate")" 1 98i
rm "$pl_run/hud"; play_watch; is "$(cat "$pl_proc/tp_rotate")" 0 98j; [ ! -e "$pl_run/grip" ] || bad 98k catatan ''; echo 3 > "$pl_proc/tp_rotate"; echo 1 > "$pl_run/grip"; play_end; is "$(cat "$pl_proc/tp_rotate")" 0 98l; rm "$pl_proc/tp_rotate"
# Games and their resolution. It belongs to one game: never to the screen, never to
# another app, and the uninstaller knows whom to put back.
all() { ct_games | grep -E '^Layar |^Game:' | tr '\n' '|'; }
is "$(all)" 'Layar asli: 720x1612|Game: com.game.one 100 1|' 100; try ct_scale com.game.one 80; is "$code$(cat "$pl_set/scaled")" 0com.game.one 101; is "$(all)" 'Layar asli: 720x1612|Game: com.game.one 80 1|' 102
try ct_scale com.game.one 70; is "$(cat "$pl_set/scaled")" com.game.one 102b; try ct_scale com.game.one 100; is "$(all)" 'Layar asli: 720x1612|Game: com.game.one 100 1|' 103; [ ! -s "$pl_set/scaled" ] || bad 103b "$(cat "$pl_set/scaled")" kosong
: > "$tmp/calls"; for app in com.user.app com.android.phone com.android.systemui; do try ct_scale $app 60; is "$code" 1 103c; has "$out" 'hanya untuk game' 103d; done; grep -qE 'game (set|reset)|window|density' "$tmp/calls" && bad 103e "$(cat "$tmp/calls")" 'tidak ada perubahan'
stubborn=1; try ct_scale com.game.one 90; is "$code" 1 103f; stubborn=; : > "$tmp/db/override"; has "$(all)" 'Layar diubah: 540x1209' 103g; rm "$tmp/db/override"
[ ! -s "$pl_set/scaled" ] || bad denied 'registered' ''
cmd game set --downscale 0.8 com.game.one
echo standard > "$tmp/db/mode.com.game.one"
has "$(ct_games)" 'Profil: com.game.one standard 80' stored
has "$(all)" 'Game: com.game.one 100 1' standard
(
    mode_scale '[Game Mode:4,Scaling:0.0,Use Angle:false]' 4 && is "$scale" 100 zero || exit 1
    mode_scale '[Game Mode:4,Scaling:0.75,Use Angle:false]' 4 && is "$scale" 75 half || exit 1
    if mode_scale '[Game Mode:4,Scaling:0.8bad,Use Angle:false]' 4; then bad malformed "$scale" rejected; fi
) || exit 1
echo performance > "$tmp/db/mode.com.game.one"; has "$(all)" 'Game: com.game.one 70 1' other
echo custom > "$tmp/db/mode.com.game.one"; try ct_scale com.game.one 60
is "$(cat "$pl_set/scale.com.game.one")" 'custom 80 60' previous
echo '' > "$tmp/db/scale.com.game.one"; try ct_scale com.game.one 100
is "$code" 1 unknown; is "$(cat "$pl_set/scaled")" com.game.one journal
for bad in 'com.game.one 85' 'com.game.one 50;id' '-x 80' 'nodots 80' 'a.b/c 80'; do : > "$tmp/calls"; try ct_scale $bad; [ "$code" != 0 ] && [ ! -s "$tmp/calls" ] || bad 104 "$bad" ditolak; done
# Stopping an app: the user's own ones, never this page's host.
try ct_stop com.user.app; is "$code" 0 110; for bad in com.android.phone com.resukisu.resukisu com.tidak.ada '--user'; do : > "$tmp/calls"; try ct_stop $bad; [ "$code" != 0 ] && ! grep -q force-stop "$tmp/calls" || bad 111 "$bad" ditolak; done
: > "$tmp/calls"; try ct_power restart; try ct_power recovery; try ct_power off; is "$(tr '\n' ' ' < "$tmp/calls")" 'svc power reboot svc power reboot recovery svc power shutdown ' 112; try ct_power 'recovery;id'; is "$code" 2 113
echo "Control OK"
