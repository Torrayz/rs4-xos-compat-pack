#!/system/bin/sh
# Run unprivileged in Termux. The app, the launcher and Android are fixtures, and
# the clock only moves when the test says so.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-widget.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/play.sh; . ./module/widget.sh
rs_event() { echo "$*" >> "$tmp/events"; }
dir=$tmp/pack pl_set=$tmp/set pl_proc=$tmp/proc wg_run=$tmp/run wg_hist=$tmp/hist wg_box=$tmp/box wg_there=$tmp/there wg_light=$tmp/light wg_chip=$tmp/chip wg_full=$tmp/full wg_wall=$tmp/wall wg_go=$tmp/go wg_global=$tmp/global
mkdir "$dir" "$pl_set" "$pl_proc" "$wg_run" "$wg_hist" "$wg_box" "$tmp/proc/77"; : > "$dir/module.prop"; : > "$tmp/calls"
echo 1100 > "$wg_light"; echo 45600 > "$wg_chip"; echo 4900000 > "$wg_full"; echo '100.00 50.00' > "$pl_proc/uptime"
printf 'com.rumah.launcher\0' > "$pl_proc/77/cmdline"; echo /foreground > "$pl_proc/77/cpuset"
printf 'echo "$*" >> %s/calls\ncase "$*" in *"$(cat %s/refuse 2>/dev/null)"*) [ ! -s %s/refuse ] || { echo Ditolak; exit 1; } ;; esac\n[ "$*" != "do clean" ] || echo "5 ditutup • RAM +312 MB"\n' "$tmp" "$tmp" "$tmp" > "$dir/control.sh"
bad() { echo "GAGAL baris $1: '$2', harusnya '$3'"; exit 1; }
is() { [ "$1" = "$2" ] || bad "$3" "$1" "$2"; }
has() { case "$1" in *"$2"*) ;; *) bad "$3" "$1" "$2" ;; esac; }
calls() { tr '\n' '|' < "$tmp/calls"; : > "$tmp/calls"; }
answer=2 installs=Success bypassed=0
cmd() {
    case "$*" in
        'package resolve-activity '*) echo 'priority=0 match=0x108000'; echo com.rumah.launcher/.Home ;;
        'settings --user 0 get global game_bypass_charging') echo "$bypassed" ;;
        'activity broadcast '*) echo "$*" >> "$tmp/calls"; echo 'Broadcasting: Intent { }'; echo "Broadcast completed: result=$answer" ;;
        'package path --user 0 me.weishu.kernelsu') echo package:/data/app/x/base.apk ;;
        'package path '*) ;;
        'package install '*) echo "pasang" >> "$tmp/calls"; cat > /dev/null; if [ -e "$tmp/foreign" ]; then echo 'Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: x]'; else echo "$installs"; fi ;;
        'package uninstall '*) echo "copot" >> "$tmp/calls"; rm -f "$tmp/foreign" ;;
        'window size') echo 'Physical size: 720x1612' ;;
        *) echo "$*" >> "$tmp/calls" ;;
    esac
}
pidof() { [ "$1" != com.rumah.launcher ] || echo 77; }
app_process() { echo "kaca $4 $5 $6" >> "$tmp/calls"; echo R0xBU1M=; }
dumpsys() { case "$*" in *wallpaper*) echo "  mWallpaperComponent=ComponentInfo{$shown}" ;; *) cat "$tmp/views" ;; esac; }
shown=com.android.systemui/com.android.systemui.wallpapers.ImageWallpaper
pid= launcher= bypass=off match= trace= facts= count=0 manager= clock=0 now= glass= places= looked=0

# Which app is the home screen, and is it in front with the light on.
wg_launcher; is "$launcher $pid" 'com.rumah.launcher 77' 1; wg_front && bad 2 depan belakang; echo /top-app > "$pl_proc/77/cpuset"; wg_front || bad 3 belakang depan; echo 0 > "$wg_light"; wg_front && bad 4 'layar mati' ''; echo 1100 > "$wg_light"
wg_clock; is "$clock" 10000 5; echo '4321.07 1' > "$pl_proc/uptime"; wg_clock; is "$clock" 432107 6

# What it shows. Without a setting everything has its default, without a sensor it stays empty.
wg_now; is "$chip $now" '46 on|on|off|glass||4900' 10; printf 'on=0\nlock=0\ncolor=aabbcc-ddeeff-101010\n' > "$pl_set/hud"; echo solid > "$pl_set/widget"; rm "$wg_chip"; bypassed=1; : > "$wg_global"; wg_bypass; wg_now; is "$chip $now" ' off|off|on|solid|aabbcc-ddeeff-101010|4900' 11
echo -40000 > "$wg_chip"; wg_now; is "$chip" '' 12; out=$(wg_send ''; calls); case "$out" in *'--ei chip'*) bad 13 "$out" 'tanpa suhu' ;; esac; echo 45400 > "$wg_chip"; rm "$pl_set/hud" "$pl_set/widget"
bypassed=0; touch -d '2036-01-01 00:00:00' "$wg_global"; wg_bypass; is "$bypass" off 14
# The switch of XArena is only asked for after the settings have changed.
touch -d '2020-01-01 00:00:00' "$wg_global"; bypassed=1; wg_bypass; is "$bypass" off 15; touch -d '2036-01-01 00:00:00' "$wg_global"; wg_bypass; is "$bypass" on 16; bypassed=0; wg_bypass; is "$bypass" off 17; touch -d '2020-01-01 00:00:00' "$wg_global"
wg_match; is "$match$trace$facts" '' 20; mkdir "$wg_hist/log"; echo 'M|1|lama' > "$wg_hist/1798000000"; printf 'M|2|com.game.baru|Performa|9|80\nP|80,70,40 81,71,41\nH|30|60\nD|100|wifi|80|70|0|650\n' > "$wg_hist/1798000001"; echo 'M|3|sisa' > "$wg_hist/1798000002.new"
wg_match; is "$match" 'M|2|com.game.baru|Performa|9|80' 21; is "$trace" 'P|80,70,40 81,71,41' 22; is "$facts" 'D|100|wifi|80|70|0|650' 23

# Where the cards are: the second page lies next to the first, but is seen in the middle.
cat > "$tmp/views" <<'EOV'
          mView=android.widget.FrameLayout{fb21d8d V.E...... .......D 0,0-695,96}
    View Hierarchy:
      DecorView@b7f9890[Home]
        android.widget.LinearLayout{5300589 V.E...... ......ID 0,0-720,1612}
            com.x.TrWorkSpace{6249f0d V.ED..... .......D 0,0-720,1612 #7f0b095f app:id/workspace}
              com.x.TrCellLayout{8a7145 V.ED..... ......ID 30,142-690,1210}
                pa7{9d3709a V.E...... ......ID 0,0-660,1068}
                  com.x.Icon{9be87f1 VFE...CL. ......ID -24,-24-254,300 #7e}
                  ah1{41d63ca VFE....L. R.....ID 268,360-656,708 #71}
                    android.widget.FrameLayout{c1 V.E...... ......ID 0,0-388,348 #1020001 android:id/background}
                      android.widget.ImageView{f0a30b4 V.ED..... ......ID 0,0-388,348 #7f020001 app:id/rs4_card}
                      android.widget.FrameLayout{f0a30b5 V.ED..C.. ......ID 10,20-60,70 #7f020002 app:id/spot0}
              com.x.TrCellLayout{765767c V.ED..... .......D 780,142-1440,1210}
                pa7{9d3709b V.E...... ......ID 0,0-660,1068}
                  ah1{41d63cb VFE....L. R.....ID 4,4-656,352 #72}
                    android.widget.ImageView{f0a30b6 V.ED..... ......ID 0,0-652,348 #7f020001 app:id/rs4_card}
EOV
is "$(wg_places)" '298,502,388,348;34,146,652,348' 30

# The wallpaper: once, and again only after it was changed. A live one has none.
: > "$tmp/calls"; echo gambar > "$wg_wall"; wg_glass; is "$glass" R0xBU1M= 40; is "$(calls)" "kaca $wg_wall 720 1612|" 41; touch -d '2020-01-01 00:00:00' "$wg_wall"; glass=; wg_glass; is "$glass$(calls)" R0xBU1M= 42; glass=diingat; wg_glass; is "$glass$(calls)" diingat 42b
touch -d '2036-01-01 00:00:00' "$wg_wall"; shown=com.contoh.gerak/.Hidup; wg_glass; is "$glass$(calls)" none 43; rm "$wg_wall" "$pl_set/widget.glass"; shown=com.android.systemui.ImageWallpaper; wg_glass; is "$glass$(calls)" none 44; wg_glass; is "$(calls)" '' 45

# What is sent, and what the answer means.
wg_send 'Halo • dunia' --es at 1,2; is "$count$(cat "$wg_run/count")" 21 50; out=$(calls); has "$out" "-n $wg_app/.Feed --ei chip 45 --es now on|on|off|glass||4900 --es match M|2|com.game.baru|Performa|9|80" 51; has "$out" '--es say Halo • dunia --es at 1,2' 52; case "$out" in *bad*) bad 53 "$out" 'bukan kesalahan' ;; esac
wg_send '!Ditolak'; has "$(calls)" '--es say Ditolak --ez bad true' 54; answer=0; wg_send '' && bad 55 dijawab 'tanpa jawaban'; is "$count" 0 56; out=$(calls); case "$out" in *say*) bad 57 "$out" 'tanpa pesan' ;; esac; answer=2

# Notes of the app: a name from the list or nothing. Every one is taken away.
wg_send ''; has "$(cat "$tmp/events")" 'kembali merespons' 58
note() { fresh=0 hello=0 say=; : > "$tmp/calls"; for name in "$@"; do : > "$wg_box/do.$name"; done; wg_asked; is "$(ls "$wg_box")" '' "$1"; }
note 123.overlay.off; is "$fresh$say$(calls)" '1hud off|' 60; note 5.lock.on; is "$fresh$say$(calls)" '1set lock on|' 61; note 9.clean; is "$say" '5 ditutup • RAM +312 MB' 62; is "$(calls)" 'do clean|' 63; note 000000000200.lock.off 000000000100.lock.on; is "$(calls)" 'set lock on|set lock off|' 64b; note 7.hello; is "$fresh$hello$(calls)" 11 64
echo 'set bypass' > "$tmp/refuse"; bypassed=1; note 8.bypass.on; is "$fresh$say$bypass" '1!Ditolakon' 65; bypassed=0; rm "$tmp/refuse"
note '1.overlay.on;id' 1.lock '1.lock.on.off' '1.clean.cache' '1.power.off' '1.open.look' '1..' '1.set.lock.on' '3.bypass.maybe'; is "$fresh$hello$say$(calls)" 00 66
echo '900.50 1' > "$pl_proc/uptime"; note 4.open.gaming; is "$fresh$(cat "$wg_go")" '0gaming 900' 67; has "$(calls)" '-n me.weishu.kernelsu/.ui.webui.WebUIActivity -d kernelsu://webui/rs4_compat_pack' 68
(
    cmd() {
        case "$*" in
            'activity start '*) echo 'Error: Activity class does not exist.' ;;
            'activity broadcast '*) echo "$*" >> "$tmp/calls" ;;
        esac
    }
    note 005.open.home 006.open.home
    [ ! -e "$wg_go" ] || bad stale 'tersisa' ''
    has "$(cat "$tmp/calls")" 'OPEN_FAILED --es ticket do.005.open.home --ei why 1' refused
    has "$(cat "$tmp/calls")" 'OPEN_FAILED --es ticket do.006.open.home --ei why 2' missing
) || exit 1

# The loop. Every line of the story is one wait: what happens during it, then what
# was sent up to the end of the next round.
sent_log() { echo "$1${2:+ $2=$3}${4:+ $4}" >> "$tmp/story"; }
wg_send() { count=$answer; sent_log "kirim $clock ${1:--}" "${2:+at}" "${4:-}"; }
wg_bypass() { :; }; wg_glass() { glass=G; }; wg_look() { looked=$clock; places=P; echo "lihat $clock" >> "$tmp/story"; }
at() { clock=$1; echo "$(($1/100)).$(($1/10%10))$(($1%10)) 1" > "$pl_proc/uptime"; }
front() { echo "/$1" > "$pl_proc/77/cpuset"; }
tell() {
    # $1: name of the test, $2: expected, then one step per wait.
    local title=$1 want=$2; shift 2
    step=0; set -A steps -- "$@"; : > "$tmp/story"; mkdir -p "$wg_box"
    wg_loop; is "$(tr '\n' '|' < "$tmp/story")" "$want" "$title"
}
wg_wait() { waits=$1; [ "$step" -lt "${#steps[@]}" ] || { rm -rf "$wg_box"; return; }; eval "${steps[$step]}"; step=$((step+1)); }
listener=$$ count=0; front foreground; at 10000
tell 'tidur selama beranda tidak tampil' '' 'at 20000' '[ "$waits" = 0 ] || bad 70 "$waits" 0; at 900000' 'at 990000'
# The animation first, then the reading, then every five seconds.
tell 'tiba di beranda' 'lihat 20045|kirim 20045 - at=P|kirim 20545 -|' 'front top-app; at 20000' '[ "$waits" = 20045 ] || bad 71 "$waits" 20045; at 20020' 'at 20045' 'at 20300' 'at 20545' 'front foreground; at 21100' 'at 99000'
# Half a minute later there is no hurry any more.
front foreground; at 10000; tell 'lama di beranda' 'kirim 20045 -|kirim 20545 -|kirim 21045 -|kirim 21545 -|kirim 22045 -|kirim 22545 -|kirim 23045 -|kirim 24545 -|' 'looked=20000 sent=" G" glass=G; front top-app; at 20000' 'at 20045' 'at 20545' 'at 21045' 'at 21545' 'at 22045' 'at 22545' 'at 23045' '[ "$waits" = 24545 ] || bad 74 "$waits" 24545; at 24545'
# Coming back does not look for the card again at once, only when it is quiet and ten minutes later.
front foreground; at 10000; tell 'kembali lagi' 'lihat 20045|kirim 20045 - at=P|kirim 90045 -|lihat 90545|kirim 90545 -|' 'front top-app; at 20000' 'at 20045' 'front foreground; at 20500' 'front top-app; at 90000' 'at 90045' 'at 90545'
# A finger is answered at once, wherever the phone is by now, and the words go away again.
front foreground; tell 'tombol ditekan' 'kirim 30000 -|kirim 30100 5 ditutup • RAM +312 MB|kirim 30450 -|' ': > "$wg_box/do.1.lock.off"; at 30000' ': > "$wg_box/do.2.clean"; at 30100' 'at 30300' 'at 30450' 'at 40000'
# No widget on the home screen: nothing is sent until the app says that there is one.
answer=1; front top-app; at 20000; tell 'tidak ada widget' 'lihat 20045|kirim 20045 - at=P|kirim 90000 -|lihat 90150|kirim 90150 - at=P|' 'at 20045' 'at 20600' '[ "$waits" = 0 ] || bad 72 "$waits" 0; at 50000' 'answer=2; : > "$wg_box/do.1.hello"; at 90000' '[ "$waits" = 90150 ] || bad 72b "$waits" 90150; at 90150'
: > "$dir/disable"; tell 'modul dimatikan' '' 'bad 73 jalan berhenti'; rm "$dir/disable"

# The app itself: installed when asked, renewed when this pack brings another one.
unset -f wg_send; echo apk-satu > "$dir/widget.apk"; : > "$tmp/calls"; is "$(wg_install)$(calls)" '' 80; wg_install new; is "$(calls)" 'pasang|' 81; mkdir "$wg_there"; wg_install; is "$(calls)" '' 82; echo apk-dua > "$dir/widget.apk"; wg_install; is "$(calls)" 'pasang|' 83
echo apk-tiga > "$dir/widget.apk"; : > "$tmp/foreign"; wg_install >/dev/null && bad 84 berhasil gagal; is "$(calls)" 'pasang|' 84; rm "$tmp/foreign"; echo apk-empat > "$dir/widget.apk"; installs='Failure [INSTALL_FAILED_INSUFFICIENT_STORAGE]'; out=$(wg_install) && bad 85 berhasil gagal; has "$out" INSUFFICIENT 86; calls >/dev/null; wg_install >/dev/null; is "$(calls)" 'pasang|' 87
is "$(wg_status | tr '\n' '|')" 'Widget: 1|Latar widget: glass|Pekerja widget: berhenti|' 90; out=$(wg_style merah 2>&1); is "$?" 2 91; is "$(wg_style solid)$(cat "$pl_set/widget")" 'Widget berwarna pekatsolid' 92; out=$(wg_add besar); is "$?" 2 93
# A worker is known by its script, not by a number that somebody else may have by now.
echo 77 > "$wg_run/pid"; wg_running && bad 93b launcher 'bukan pekerja'; mkdir "$pl_proc/88"; printf 'sh\0/data/adb/modules/rs4_compat_pack/widget.sh\0run\0' > "$pl_proc/88/cmdline"; echo 88 > "$wg_run/pid"; wg_running || bad 93c '' berjalan; is "$id" 88 93d; has "$(wg_status)" 'Pekerja widget: berjalan' 93e; echo '$' > "$wg_run/pid"; wg_running && bad 93f '$' 'bukan nomor'; rm "$wg_run/pid"
: > "$tmp/calls"; is "$(wg_remove)" 'Widget dan aplikasinya dihapus' 94; is "$(calls)$(ls "$pl_set")" 'copot|' 95; rm -r "$wg_there"; is "$(wg_status)" 'Widget: belum' 96
echo "Widget OK"
