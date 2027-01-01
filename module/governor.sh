#!/system/bin/sh
# Set both policies once, from an explicit WebUI choice or after boot.
# The preference is persistent; the pre-selection pair belongs to this boot.
daily_config=/data/adb/rs4-compat-settings

valid_governor() {
    case "$1" in
        sugov_ext|schedutil|reflex|schedhorizon|conservative|powersave|performance) return 0 ;;
        *) return 1 ;;
    esac
}

available() {
    local base=$cpu_root/$1
    valid_governor "$2" && [ "$(<"$base/scaling_driver")" = mtk-cpufreq-hw ] || return 1
    case " $(<"$base/scaling_available_governors") " in
        *" $2 "*) return 0 ;;
        *) return 1 ;;
    esac
}

daily_idle() {
    [ ! -e disable ] && [ ! -e remove ] &&
        [ ! -s "$cpu_run/owned" ] && [ ! -s "$cpu_run/policy0" ] && [ ! -s "$cpu_run/policy6" ] &&
        [ "$(cmd settings --user 0 get global transsion_game_mode </dev/null)" = 0 ]
}

daily_write() {
    local node=$cpu_root/$1/scaling_governor
    [ "$(<"$node")" = "$2" ] || return 1
    [ "$2" != "$3" ] || return 0
    printf '%s\n' "$3" > "$node" || return 1
    [ "$(<"$node")" = "$3" ] || return 1
    case "$1" in
        policy0) stamp0=$(cpu_stamp "$node") ;;
        policy6) stamp6=$(cpu_stamp "$node") ;;
    esac
}

daily_undo() {
    local node=$cpu_root/$1/scaling_governor
    [ -n "$4" ] && [ "$(<"$node")" = "$3" ] && [ "$(cpu_stamp "$node")" = "$4" ] || return 0
    printf '%s\n' "$2" > "$node" && [ "$(<"$node")" = "$2" ]
}

daily_fail() {
    echo "$*" >&2
    rs_log E RS4Governor "$*"
    exit 1
}

daily_apply() {
    pref=$daily_config/governor
    baseline=$cpu_run/daily.base
    mkdir -p "$cpu_run" || daily_fail "Penyimpanan sementara tidak tersedia."
    : >> "$cpu_run/control.lock" || exit 1
    exec < "$cpu_run/control.lock"
    flock -n 0 || daily_fail "CPU sedang berganti profil. Coba lagi."
    saved=kernel
    if [ -s "$pref" ]; then read -r saved < "$pref" || exit 1; fi
    case "$1" in
        boot) [ "$saved" != kernel ] || exit 0; choice=$saved ;;
        set) choice=$2 ;;
        *) exit 2 ;;
    esac
    [ "$choice" = kernel ] || valid_governor "$choice" || daily_fail "Governor tidak dikenal."
    daily_idle || daily_fail "Keluar dari game dan tunggu mesin gaming siaga."
    old0=$(<"$cpu_root/policy0/scaling_governor")
    old6=$(<"$cpu_root/policy6/scaling_governor")
    goal0=$choice
    goal6=$choice
    if [ "$choice" = kernel ]; then
        # Do not replace changes made by another controller since our choice.
        goal0=$old0
        goal6=$old6
        if [ -s "$baseline" ] && valid_governor "$saved"; then
            read -r orig0 orig6 < "$baseline" || exit 1
            [ "$old0" != "$saved" ] || goal0=$orig0
            [ "$old6" != "$saved" ] || goal6=$orig6
        fi
    else
        protections_active || daily_fail "Proteksi termal dan baterai belum siap."
    fi
    available policy0 "$old0" && available policy6 "$old6" &&
        available policy0 "$goal0" && available policy6 "$goal6" ||
        daily_fail "Governor tidak didukung kedua cluster di kernel ini."
    if [ "$choice" != kernel ]; then
        if [ ! -s "$baseline" ] || [ "$saved" = kernel ]; then
            printf '%s %s\n' "$old0" "$old6" > "$baseline.new" &&
                mv -f "$baseline.new" "$baseline" || daily_fail "Gagal mencatat profil awal."
        fi
        if [ "$1" = set ]; then
            mkdir -p "$daily_config" && printf '%s\n' "$choice" > "$pref.new" ||
                daily_fail "Gagal menyiapkan pilihan harian."
        fi
    fi

    stamp0= stamp6=
    trap 'daily_undo policy6 "$old6" "$goal6" "$stamp6"
          daily_undo policy0 "$old0" "$goal0" "$stamp0"
          rm -f "$pref.new"' EXIT
    trap 'exit 1' INT TERM HUP
    daily_idle && daily_write policy0 "$old0" "$goal0" && daily_write policy6 "$old6" "$goal6" &&
        [ "$(<"$cpu_root/policy0/scaling_governor")" = "$goal0" ] &&
        [ "$(<"$cpu_root/policy6/scaling_governor")" = "$goal6" ] ||
        daily_fail "CPU belum berhasil berganti. Periksa kedua cluster."
    if [ "$choice" = kernel ]; then
        rm -f "$pref" || daily_fail "Gagal menghapus pilihan harian."
    elif [ "$1" = set ]; then
        mv -f "$pref.new" "$pref" || daily_fail "Pilihan harian tidak tersimpan."
    fi
    trap - EXIT INT TERM HUP
    if [ "$choice" = kernel ]; then rm -f "$baseline"; fi
    rs_log S RS4Governor "Profil $choice terverifikasi: CPU 0–5 $goal0, CPU 6–7 $goal6"
    echo "CPU 0–5: $goal0 • CPU 6–7: $goal6"
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = governor.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1 ;; esac
. ./journal.sh || exit 1
. ./cpu.sh || exit 1
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] &&
    [ "$(getprop ro.build.version.incremental)" = 000470054 ] || exit 1
if [ "$1" = boot ]; then
    # The property may be absent in late_start. Wait for creation first
    # and for a subsequent change only if this ROM explicitly publishes 0.
    waiter=/data/adb/ksu/bin/resetprop
    if [ -z "$(getprop sys.boot_completed)" ]; then
        "$waiter" -w --timeout 180 sys.boot_completed || :
    fi
    if [ "$(getprop sys.boot_completed)" = 0 ]; then
        "$waiter" -w --timeout 180 sys.boot_completed 0 || :
    fi
fi
[ "$(getprop sys.boot_completed)" = 1 ] || daily_fail "Tunggu boot selesai."
daily_apply "$@"
