#!/system/bin/sh
# Prepare compiled code for apps that are in use but still run from bytecode.
# Play Store does this for most apps when it installs them. Some updates are
# missed, and Android's own daily job waits for a charging phone nobody touches.
# Only Android's compiler is asked; no app, account or setting is changed.
# Usage: appcode.sh auto | now [package...] | on | off | status
ac_set=/data/adb/rs4-compat-settings
ac_bat=/sys/class/power_supply/battery
ac_online=/sys/class/power_supply/charger/online
ac_light=/sys/class/leds/lcd-backlight/brightness
ac_game=/dev/rs4-ml-focus/game
ac_prof=/data/misc/profiles
ac_run=/dev/rs4-appcode
ac_most=15

ac_wanted() {
    local pref=on
    if [ -s "$ac_set/appcode" ]; then read -r pref < "$ac_set/appcode"; fi
    [ "$pref" != off ]
}
ac_save() {
    mkdir -p "$ac_set" && echo "$2" > "$ac_set/$1.new" && mv -f "$ac_set/$1.new" "$ac_set/$1" && return 0
    rm -f "$ac_set/$1.new"
    return 1
}
# Charging, screen off, no game, and not nearly empty.
ac_rest() {
    [ "$(<"$ac_online")" = 1 ] && [ "$(<"$ac_light")" = 0 ] &&
        [ ! -s "$ac_game" ] && [ "$(<"$ac_bat/capacity")" -ge 20 ]
}
ac_cool() { [ "$(<"$ac_bat/temp")" -lt 420 ]; }
# "package path" of every app whose main file has no compiled code. The path
# of an installed app changes with each update, so it also names the version.
ac_list() {
    cmd package art dump </dev/null 2>/dev/null | awk '
        /^\[[A-Za-z0-9_.]+\]$/ {name=substr($0, 2, length($0)-2); path=""; next}
        /^ *path: / && name != "" && path == "" {path=$2; next}
        /\[primary-abi\]/ && name != "" && path != "" {
            if (/status=verify/) print name, path
            name=""
        }'
}
# Most used first. Without a usage record there is nothing to choose from.
ac_pending() {
    local name path file size
    ac_list | while read -r name path; do
        size=0
        for file in "$ac_prof/cur/0/$name/primary.prof" "$ac_prof/ref/$name/primary.prof"; do
            [ ! -s "$file" ] || size=$((size+$(stat -c %s "$file")))
        done
        [ "$size" -ge 1500 ] || continue
        grep -Fqx "$name $path" "$ac_set/appcode.done" 2>/dev/null || echo "$size $name $path"
    done | sort -rn
}
ac_compile() {
    case "$(cmd package compile -m speed-profile -f -p PRIORITY_BACKGROUND "$1" </dev/null 2>/dev/null)" in
        *Success*) ;;
        *) return 1 ;;
    esac
    # Android also answers "Success" when it chose not to compile, for example
    # for debuggable apps such as Termux. Count only code that is really there.
    case "$(cmd package art dump "$1" </dev/null 2>/dev/null | grep -m1 -F '[primary-abi]')" in
        *status=verify*|'') return 1 ;;
    esac
}
# $1: auto stops as soon as the phone is picked up. $2: optional package list.
# Leaves "ready" and, when nothing is left over, "finished" set.
ac_work() {
    local size name path tried=0
    ready=0 finished=0
    ac_pending > "$ac_run/list" || return 1
    while read -r size name path; do
        case " ${2:-$name} " in *" $name "*) ;; *) continue ;; esac
        [ "$1" != auto ] || ac_rest || return 0
        ac_cool && [ "$tried" -lt "$ac_most" ] || return 0
        tried=$((tried+1))
        if ac_compile "$name"; then ready=$((ready+1)); fi
        # Once per version, also when it failed: never retry every day.
        echo "$name $path" >> "$ac_set/appcode.done"
        sleep 1
    done < "$ac_run/list"
    finished=1
}
ac_status() {
    local last=
    if ac_wanted; then echo "Aplikasi: on"; else echo "Aplikasi: off"; fi
    if [ -s "$ac_set/appcode.last" ]; then read -r last < "$ac_set/appcode.last"; fi
    if ! ac_wanted; then echo "Aplikasi ket: Mati. Aplikasi disiapkan hanya oleh Play Store"
    elif [ -n "$last" ]; then echo "Aplikasi ket: Terakhir $last"
    else echo "Aplikasi ket: Menunggu HP dicas dan layarnya mati"; fi
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = appcode.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) . "${0%/*}/journal.sh" ;; *) . ./journal.sh ;; esac
mode=${1:-}
case "$mode" in
    status) ac_status; exit 0 ;;
    on|off)
        ac_save appcode "$mode" || { echo "Pilihan tidak tersimpan."; exit 1; }
        if [ "$mode" = on ]; then echo "Berjalan sekali sehari saat dicas dan layar mati"; else echo "Penyiapan otomatis dimatikan"; fi
        exit 0 ;;
    auto|now) ;;
    *) exit 2 ;;
esac
mkdir -p "$ac_run" "$ac_set" && : >> "$ac_run/lock" || exit 1
exec <"$ac_run/lock"
flock -n 0 || exit 0
if [ "$mode" = auto ]; then
    ac_wanted && ac_rest && ac_cool || exit 0
    # Finished within the last 20 hours: nothing to do today.
    if [ -s "$ac_run/finished" ]; then
        read -r then < "$ac_run/finished"
        read -r up rest < /proc/uptime
        [ $((${up%%.*}-then)) -ge 72000 ] || exit 0
    fi
else
    shift
fi
# Released by itself after 15 minutes, whatever happens to this process.
echo "rs4-appcode 900000000000" > /sys/power/wake_lock
trap 'echo rs4-appcode > /sys/power/wake_unlock; rm -f "$ac_run/list"' EXIT
trap 'exit 1' HUP INT TERM
if [ "$mode" = auto ]; then ac_work auto; else ac_work now "$*"; fi
if [ "$finished" = 1 ] && [ "$mode" = auto ]; then
    read -r up rest < /proc/uptime
    echo "${up%%.*}" > "$ac_run/finished"
fi
if [ "$ready" -gt 0 ]; then
    ac_save appcode.last "$(date '+%d/%m %H:%M') • $ready aplikasi disiapkan"
    rs_log I RS4AppCode "$mode: $ready aplikasi disiapkan"
fi
echo "$ready aplikasi disiapkan"
