#!/system/bin/sh
# The home screen widget. The app that draws it (widget/ in the repository) has no
# root rights: this worker sends it what only root can read, and does what its
# buttons ask for. The app asks with an empty file in its own folder, and only the
# names in wg_asked are understood.
#
# It sleeps until the home screen comes to the front. The kernel tells: Android
# writes every app that becomes the top one into the same small file. While a game
# is open or the screen is off, nothing at all runs here.
# Usage: widget.sh run | add wide|small|slim | style glass|solid | remove | status
wg_app=local.rs4.widget
wg_run=/dev/rs4-widget
wg_hist=/data/adb/rs4-compat-history
wg_box=/data/data/$wg_app/files
# There as long as the app is installed.
wg_there=/data/user_de/0/$wg_app
wg_top=/dev/cpuset/top-app/cgroup.procs
wg_light=/sys/class/leds/lcd-backlight/brightness
wg_chip=/sys/class/thermal/thermal_zone0/temp
wg_full=/sys/class/power_supply/battery/charge_full
wg_wall=/data/system/users/0/wallpaper
wg_global=/data/system/users/0/settings_global.xml
wg_go=/dev/rs4-live.go
wg_failed=0
# Hundredths of a second: how long the launcher gets for its own animation, how
# often to look while it stays in front, how often after half a minute of that, and
# how long an answer can be read.
wg_calm=45
wg_every=500
wg_slow=1500
wg_read=350
nl='
'

wg_alive() { [ -f "$dir/module.prop" ] && [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ] && [ -d "$wg_box" ]; }
wg_clock() {
    local rest
    read -r clock rest < "$pl_proc/uptime"
    clock=${clock%.*}${clock#*.}
}

# ---- which app is the home screen, and is it in front

# The answers are in $launcher and $pid. Asked again when its process is gone.
wg_launcher() {
    local who=
    if [ -n "$pid" ] && IFS= read -r -d '' who < "$pl_proc/$pid/cmdline" && [ "$who" = "$launcher" ]; then return 0; fi
    pid=
    launcher=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME </dev/null)
    launcher=${launcher##*"$nl"}
    launcher=${launcher%%/*}
    case "$launcher" in *.*) pid=$(pidof "$launcher"); pid=${pid%% *} ;; esac
    [ -n "$pid" ]
} 2>/dev/null
wg_front() {
    [ -n "$pid" ] && [ -d "$pl_proc/$pid" ] || wg_launcher || return 1
    [ "$(<"$pl_proc/$pid/cpuset")" = /top-app ] && [ "$(<"$wg_light")" -gt 0 ]
} 2>/dev/null

# ---- what the widget shows

# $chip: the only number here that never stands still. $now, which the app remembers:
# "overlay|lock|bypass|style|colours|full battery in mAh". Everything is a small file,
# except for the switch of XArena, see wg_bypass.
wg_now() {
    local full= overlay lock colors
    chip=
    { chip=$(<"$wg_chip"); full=$(<"$wg_full"); } 2>/dev/null
    case "$chip" in ''|*[!0-9]*) chip= ;; *) chip=$(((chip+500)/1000)) ;; esac
    case "$full" in ''|*[!0-9]*) full=0 ;; *) full=$((full/1000)) ;; esac
    hud_pref on 1; if [ "$pref" = 0 ]; then overlay=off; else overlay=on; fi
    hud_pref lock 1; if [ "$pref" = 0 ]; then lock=off; else lock=on; fi
    hud_pref color ''; colors=$pref
    pl_pref widget glass
    now="$overlay|$lock|$bypass|$pref|$colors|$full"
}
# Only asked when the file with the settings is as new as the last answer.
wg_bypass() {
    [ ! "$wg_run/asked" -nt "$wg_global" ] || return 0
    : > "$wg_run/asked"
    case "$(cmd settings --user 0 get global game_bypass_charging </dev/null 2>/dev/null)" in 1) bypass=on ;; *) bypass=off ;; esac
}
# The newest match: only M/P/D rows from gaming/history.sh.
wg_match() {
    local file last= row
    match= trace= facts=
    for file in "$wg_hist"/[0-9]*; do case "$file" in *[!0-9]) ;; *) last=$file ;; esac; done
    [ -s "$last" ] || return 0
    while IFS= read -r row; do
        case "$row" in 'M|'*) match=$row ;; 'P|'*) trace=$row ;; 'D|'*) facts=$row ;; esac
    done < "$last"
}
# Where our cards are on the screen, "x,y,w,h" each, from the launcher's own list of
# views. Pages of the home screen lie side by side; seen, each one is in the middle.
wg_places() {
    dumpsys -t 3 activity "$launcher" </dev/null 2>/dev/null | awk '
        /View Hierarchy:/ {views=1}
        views && /\{/ && match($0, /-?[0-9]+,-?[0-9]+--?[0-9]+,-?[0-9]+/) {
            text=substr($0, RSTART, RLENGTH)
            depth=match($0, /[^ ]/)
            sub(/,/, " ", text)
            if (!match(text, /[0-9]-/)) next
            split(substr(text, 1, RSTART) " " substr(text, RSTART+2), a, /[ ,]/)
            while (n && level[n]>=depth) n--
            up=n; n++
            level[n]=depth; name[n]=tolower($1); x[n]=a[1]; y[n]=a[2]; w=a[3]-a[1]; h=a[4]-a[2]
            if (!wide) wide=w
            if (up && name[up] ~ /workspace/) x[n]=(wide-w)/2
            if (/app:id\/rs4_card/) {
                sx=sy=0
                for (i=1; i<=n; i++) {sx+=x[i]; sy+=y[i]}
                list=list (list=="" ? "" : ";") int(sx) "," int(sy) "," w "," h
            }
        }
        END {print list}'
}
# The wallpaper, blurred and tiny. Only made anew after it was changed, otherwise this
# costs nothing. "none" for a live one, where the card stays plain.
wg_glass() {
    local size kind
    if [ ! -s "$pl_set/widget.glass" ] || [ "$wg_wall" -nt "$pl_set/widget.glass" ]; then
        glass=none
        kind=$(dumpsys -t 3 wallpaper </dev/null 2>/dev/null | grep -m1 'mWallpaperComponent=')
        case "$kind" in
            ''|*ImageWallpaper*)
                size=$(cmd window size </dev/null 2>/dev/null)
                size=${size##* }
                [ ! -s "$wg_wall" ] || glass=$(CLASSPATH=$dir/hud.dex app_process -Xmx96m /system/bin local.rs4.hud.Glass "$wg_wall" "${size%x*}" "${size#*x}" </dev/null 2>/dev/null) || glass=none ;;
        esac
        mkdir -p "$pl_set" && echo "$glass" > "$pl_set/widget.glass"
    elif [ -z "$glass" ]; then glass=$(<"$pl_set/widget.glass"); fi
}
# Did a card move? Rarely asked, because the launcher has to list all its views for it.
# The answer is in $places.
wg_look() {
    local at
    looked=$clock
    at=$(wg_places)
    [ -z "$at" ] || places=$at
}

# $1: an answer to show, may be empty, with a "!" in front when something failed. More
# words go along as they are. The app says how many widgets there are, plus one: 1 is
# none, and 0 means that it did not answer.
wg_send() {
    local text=$1 bad= out
    shift
    case "$text" in !*) text=${text#?} bad=1 ;; esac
    wg_now
    wg_match
    out=$(cmd activity broadcast --user 0 -f 0x10000020 -n "$wg_app/.Feed" ${chip:+--ei chip "$chip"} --es now "$now" --es match "$match" --es trace "$trace" --es facts "$facts" ${text:+--es say "$text"} ${bad:+--ez bad true} "$@" </dev/null 2>/dev/null)
    out=${out##*result=}
    count=${out%%[!0-9]*}
    case "$count" in
        ''|0)
            [ "$wg_failed" = 1 ] || rs_event W Widget "APK RS4 tidak menjawab pembaruan widget"
            wg_failed=1
            return 1 ;;
    esac
    if [ "$wg_failed" = 1 ]; then rs_event I Widget "APK RS4 kembali merespons"; wg_failed=0; fi
    echo "$((count-1))" > "$wg_run/count"
}

# ---- what its buttons ask for

wg_manager() {
    local one
    for one in com.resukisu.resukisu me.weishu.kernelsu; do
        case "$(cmd package path --user 0 "$one" </dev/null 2>/dev/null)" in package:*) echo "$one"; return 0 ;; esac
    done
    return 1
}
# The dashboard. Which page it should show is read by action.sh when it asks.
wg_open() {
    local result
    [ -n "$manager" ] || manager=$(wg_manager) || return 2
    wg_clock
    echo "$1 $((clock/100))" > "$wg_go"
    if result=$(cmd activity start --user 0 -n "$manager/.ui.webui.WebUIActivity" -d kernelsu://webui/rs4_compat_pack \
        --es id rs4_compat_pack --es name 'RS4 XOS Compatibility Pack' </dev/null 2>&1); then
        case "$result" in *Error*|*Exception*|*'not allowed'*) ;; *) return 0 ;; esac
    fi
    rm -f "$wg_go"
    manager=
    return 1
}
# Sets $fresh when the widget has to be told, and $say when there is an answer.
wg_asked() {
    local note name why
    for note in "$wg_box"/do.*; do
        name=${note##*/do.}
        [ "$name" != '*' ] || return 0
        # Taking the note away tells the app that somebody is there.
        rm -f "$note"
        # In front of it stands the time, so that the oldest comes first.
        name=${name#*.}
        case "$name" in
            hello) fresh=1 hello=1 ;;
            # A switch shows by itself that it worked. Only the opposite needs words.
            overlay.on|overlay.off) say=$(/system/bin/sh "$dir/control.sh" hud "${name#*.}") && say= || say=!$say; fresh=1 ;;
            lock.on|lock.off|bypass.on|bypass.off) say=$(/system/bin/sh "$dir/control.sh" set "${name%.*}" "${name#*.}") && say= || say=!$say; rm -f "$wg_run/asked"; wg_bypass; fresh=1 ;;
            clean) say=$(/system/bin/sh "$dir/control.sh" do clean) || say=!$say; fresh=1 ;;
            open.home|open.monitor|open.gaming)
                if wg_open "${name#*.}"; then rs_event I Widget "Permintaan dashboard diterima: ${name#*.}"
                else
                    why=$?
                    rs_event E Widget "Manager gagal membuka dashboard: ${name#*.} (kode $why)"
                    cmd activity broadcast --user 0 -f 0x10000020 -n "$wg_app/.Feed" -a "$wg_app.OPEN_FAILED" \
                        --es ticket "${note##*/}" --ei why "$why" </dev/null >/dev/null 2>&1
                fi ;;
        esac
    done
}

# ---- the worker

wg_loop() {
    local event due=0 home=0 seen=0 told=0 fresh=0 hello=0 say= glass= places= sent= looked=-60000
    while wg_alive; do
        wg_asked
        wg_clock
        if [ "$hello" = 1 ]; then
            # Added, resized or removed: everything again, and the place of the card a
            # moment later, when the launcher is done with it.
            hello=0 fresh=0 told=0 say= looked=-60000 sent=
            wg_launcher
            wg_bypass
            wg_send ''
            due=$((clock+150))
        elif [ "$fresh" = 1 ]; then
            fresh=0
            wg_send "$say"
            # Long enough to read the answer, then back to the usual picture.
            told=1 due=$((clock+wg_read))
            [ -n "$say" ] || told=0 due=$((clock+wg_every))
            say=
        elif [ "$count" = 1 ]; then
            # No widget on the home screen. The app says hello when that changes.
            due=0
        elif [ "$told" = 1 ]; then
            if [ "$clock" -ge "$due" ]; then
                told=0
                wg_send ''
                due=$((clock+wg_every))
            fi
        elif ! wg_front; then
            home=0 due=0
        elif [ "$home" = 0 ]; then
            # Just arrived. Let the launcher finish its animation first.
            wg_launcher
            home=1 seen=0 due=$((clock+wg_calm))
        elif [ "$clock" -ge "$due" ]; then
            wg_bypass
            # Whatever takes longer waits for the second time, except for a new card.
            if [ "$home" = 2 ] || [ -z "$sent" ]; then
                [ $((clock-looked)) -lt 60000 ] || wg_look
                wg_glass
            fi
            home=2
            if [ -n "$glass" ] && [ "$places $glass" != "$sent" ]; then
                sent="$places $glass"
                wg_send '' --es at "$places" --es glass "$glass"
            else
                wg_send ''
            fi
            wg_clock
            seen=$((seen+1))
            due=$((clock+wg_every))
            [ "$seen" -lt 7 ] || due=$((clock+wg_slow))
        fi
        wg_wait "$due"
        kill -0 "$listener" 2>/dev/null || { rs_event E Widget "Pemantau widget berhenti"; return 1; }
    done
}
# Until something happens, or it is that time. Zero: whenever something happens.
wg_wait() {
    local left=90000 part
    if [ "$1" != 0 ]; then
        wg_clock
        left=$(($1-clock))
        [ "$left" -gt 0 ] || return 0
    fi
    part=$((left%100))
    case "$part" in ?) part=0$part ;; esac
    read -u3 -r -t "$((left/100)).$part" event
    return 0
}

wg_worker() {
    local pid= launcher= now= chip= bypass=off match= trace= facts= count=0 manager= clock=0 listener= pipe=$wg_run/events tries=0
    mkdir -p "$wg_run" && : >> "$wg_run/lock" || return 1
    # Android mksh closes other descriptors for its children. Pass stdin to flock.
    exec <"$wg_run/lock"
    flock -n 0 || return 0
    exec 2>/dev/null
    # Small cores and a low priority, for everything that is started from here too.
    taskset -p 0f "$$" >/dev/null
    set -- $(<"/proc/$$/stat")
    renice -n $((5-(${19}))) -p "$$" >/dev/null
    trap 'rm -f "$wg_run/pid"; [ -z "$listener" ] || kill "$listener"' EXIT
    trap 'exit 0' INT HUP TERM
    # Another look was chosen: tell the widget everything again.
    trap 'hello=1' USR1
    echo "$$" > "$wg_run/pid"
    rm -f "$wg_run/asked"
    # The folder of the app can only be read after the phone was unlocked once.
    while [ "$(getprop sys.boot_completed)" != 1 ] || [ "$(getprop sys.user.0.ce_available)" != true ]; do
        [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ] || return 0
        sleep 5
    done
    # Removed from the launcher in the meantime: then this was the last start.
    [ -d "$wg_there" ] || { rm -f "$pl_set/widget.sum"; return 0; }
    wg_install >/dev/null || rs_event E Widget "Pembaruan APK RS4 gagal"
    while [ ! -d "$wg_box" ] && [ -d "$wg_there" ] && [ "$tries" -lt 10 ]; do
        # The app makes it when it starts for the first time.
        [ $((tries%5)) != 0 ] || wg_send ''
        tries=$((tries+1))
        sleep 1
    done
    wg_alive || return 0
    rm -f "$pipe"
    mkfifo "$pipe" || return 1
    inotifyd - "$wg_top:w" "$wg_box:n" "$dir:nd" </dev/null >"$pipe" &
    listener=$!
    exec 3<"$pipe"
    rm -f "$pipe"
    rs_event I Widget "Pekerja widget siap"
    wg_loop
}

# ---- for the WebUI

wg_fail() { rs_event E Widget "${1%%:*}"; echo "$*"; exit 1; }
# Its process is in $id.
wg_running() {
    local part
    id=
    { read -r id < "$wg_run/pid"; } 2>/dev/null
    case "$id" in ''|*[!0-9]*|0|1) return 1 ;; esac
    [ -r "$pl_proc/$id/cmdline" ] || return 1
    while IFS= read -r -d '' part; do case "$part" in */widget.sh) return 0 ;; esac; done < "$pl_proc/$id/cmdline"
    return 1
}
wg_put() {
    local size
    size=$(stat -c %s "$dir/widget.apk") || return 1
    cmd package install -r --user 0 -S "$size" < "$dir/widget.apk" 2>&1
}
# Puts the app of this version in place. "new": also when it was not there before.
wg_install() {
    local sum had= out
    [ -s "$dir/widget.apk" ] || return 1
    if [ ! -d "$wg_there" ] && [ "${1:-}" != new ]; then return 0; fi
    sum=$(sha256sum < "$dir/widget.apk")
    sum=${sum%% *}
    { had=$(<"$pl_set/widget.sum"); } 2>/dev/null
    [ ! -d "$wg_there" ] || [ "$had" != "$sum" ] || return 0
    out=$(wg_put)
    # Keep widget placements, permission choices and private logs on mismatch.
    # Never uninstall to work around a signature error or downgrade.
    case "$out" in *Success*) ;; *) echo "$out"; return 1 ;; esac
    mkdir -p "$pl_set" && echo "$sum" > "$pl_set/widget.sum"
    rs_event I Widget "APK RS4 terpasang"
    return 0
}
wg_start() {
    wg_running && return 0
    # On its own line: "or" would leave a shell behind that waits for it.
    setsid /system/bin/sh "$dir/widget.sh" run </dev/null >/dev/null 2>&1 &
}
wg_add() {
    local out
    case "$1" in wide|small|slim) ;; *) exit 2 ;; esac
    out=$(wg_install new) || wg_fail "Android menolak pemasangan: $out"
    wg_start
    cmd activity start --user 0 -n "$wg_app/.Open" --es pin "$1" </dev/null >/dev/null 2>&1 || wg_fail "Aplikasi widget belum bisa dibuka. Coba lagi."
    echo "Pilih Tambahkan di layar berikutnya"
}
wg_style() {
    case "$1" in glass|solid) ;; *) exit 2 ;; esac
    mkdir -p "$pl_set" && echo "$1" > "$pl_set/widget.new" && mv -f "$pl_set/widget.new" "$pl_set/widget" || wg_fail "Pilihan tidak tersimpan."
    # Not only at the next look: now.
    ! wg_running || kill -USR1 "$id"
    if [ "$1" = glass ]; then echo "Widget ikut wallpaper"; else echo "Widget berwarna pekat"; fi
}
wg_remove() {
    ! wg_running || kill "$id" 2>/dev/null
    [ ! -d "$wg_there" ] || cmd package uninstall --user 0 "$wg_app" </dev/null >/dev/null 2>&1 || wg_fail "Belum berhasil dihapus."
    rm -f "$pl_set/widget" "$pl_set/widget.sum" "$pl_set/widget.glass" "$wg_run/count"
    rs_event I Widget "APK RS4 dihapus"
    echo "Widget dan aplikasinya dihapus"
}
wg_status() {
    local many=0
    if [ ! -d "$wg_there" ]; then echo "Widget: belum"; return 0; fi
    { many=$(<"$wg_run/count"); } 2>/dev/null
    echo "Widget: ${many:-0}"
    pl_pref widget glass
    echo "Latar widget: $pref"
    if wg_running; then echo "Pekerja widget: berjalan"; else echo "Pekerja widget: berhenti"; fi
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = widget.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1 ;; esac
dir=$(pwd -P)
. ./journal.sh || exit 1
. ./play.sh || exit 1
case "${1:-}" in
    run) wg_worker ;;
    add) wg_add "${2:-}" ;;
    style) wg_style "${2:-}" ;;
    remove) wg_remove ;;
    status) wg_status ;;
    *) exit 2 ;;
esac
