#!/system/bin/sh
# Switch off the vendor's page_owner tracer with a tiny kernel module. Nothing
# is flashed: every reboot starts from the factory state again.
# Usage: pageowner.sh boot | on | off | status
po_set=/data/adb/rs4-compat-settings
po_module=/sys/module/rs4_pageowner
po_cmdline=/proc/cmdline
po_version=/proc/version
po_boot=/proc/sys/kernel/random/boot_id
po_ko=./rs4_pageowner.ko
po_settle=60
# The only build the module was tested on.
po_kernel='Linux version 5.10.269-Aetherium4.5-Singularity++ (aetherium@kaminarich) (Neutron clang version 24.0.0git, Neutron LLD 24.0.0) #1 SMP PREEMPT Sat Sep 12 01:51:35 UTC 2026'

po_loaded() { [ -d "$po_module" ]; }

# Tested kernel, tracer on, and its results thrown away by the stack depot.
po_fit() {
    [ "$(<"$po_version")" = "$po_kernel" ] || return 1
    case " $(<"$po_cmdline") " in *' page_owner=on '*) ;; *) return 1 ;; esac
    case " $(<"$po_cmdline") " in *' stack_depot_disable=on '*) ;; *) return 1 ;; esac
}

po_pref() {
    local pref=on
    if [ -s "$po_set/pageowner" ]; then read -r pref < "$po_set/pageowner"; fi
    [ "$pref" = off ] || pref=on
    echo "$pref"
}

po_save() {
    mkdir -p "$po_set" && echo "$1" > "$po_set/pageowner.new" &&
        mv -f "$po_set/pageowner.new" "$po_set/pageowner" && return 0
    rm -f "$po_set/pageowner.new"
    return 1
}

# A marker left by another boot means the phone went down within a minute of
# loading. Only an ordinary restart is forgiven; anything else keeps it off.
po_judge() {
    local reason
    [ -e "$po_set/pageowner.try" ] || return 0
    [ "$(<"$po_set/pageowner.try")" != "$(<"$po_boot")" ] || return 0
    rm -f "$po_set/pageowner.try"
    reason=$(getprop sys.boot.reason)
    case "$reason" in *userrequested*|shutdown*|*ota*|*recovery*|*bootloader*) return 0 ;; esac
    echo "${reason:-tidak diketahui}" > "$po_set/pageowner.hold"
    po_save off
    rs_log W RS4PageOwner "Ditahan setelah restart: ${reason:-?}"
}

po_load() {
    if po_loaded; then return 0; fi
    po_fit || return 2
    mkdir -p "$po_set" && cat "$po_boot" > "$po_set/pageowner.try" && sync || return 1
    if insmod "$po_ko" && po_loaded; then
        rs_log I RS4PageOwner "Pelacak page_owner dimatikan"
        return 0
    fi
    rm -f "$po_set/pageowner.try"
    return 1
}

po_status() {
    local pref
    pref=$(po_pref)
    po_fit || pref=off
    echo "Kernel: $pref"
    if po_loaded; then
        if [ "$pref" = on ]; then echo "Kernel ket: Aktif. Pelacak RAM bawaan pabrik sudah dimatikan"
        else echo "Kernel ket: Kembali ke setelan pabrik setelah HP restart"; fi
    elif ! po_fit; then echo "Kernel ket: Tidak dipakai, kernel ini belum diuji"
    elif [ -e "$po_set/pageowner.hold" ]; then echo "Kernel ket: Ditahan karena HP pernah restart mendadak setelah fitur ini jalan"
    elif [ "$pref" = on ]; then echo "Kernel ket: Belum aktif. Matikan lalu nyalakan lagi, atau restart HP"
    else echo "Kernel ket: Mati. Kernel memakai setelan pabrik"; fi
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = pageowner.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1 ;; esac
. ./journal.sh
case "${1:-}" in
    status) po_status ;;
    boot)
        # Same wait as governor.sh: the property may be absent in late_start.
        waiter=/data/adb/ksu/bin/resetprop
        if [ -z "$(getprop sys.boot_completed)" ]; then "$waiter" -w --timeout 180 sys.boot_completed || :; fi
        if [ "$(getprop sys.boot_completed)" = 0 ]; then "$waiter" -w --timeout 180 sys.boot_completed 0 || :; fi
        [ "$(getprop sys.boot_completed)" = 1 ] || exit 1
        po_judge
        [ "$(po_pref)" = on ] || exit 0
        po_load || exit 1
        sleep "$po_settle"
        rm -f "$po_set/pageowner.try" ;;
    on)
        po_fit || { echo "Kernel ini belum diuji, jadi tidak dipasang."; exit 1; }
        rm -f "$po_set/pageowner.hold"
        po_load || { echo "Belum berhasil dimuat. Kernel tetap memakai setelan pabrik."; exit 1; }
        po_save on || { echo "Aktif sampai restart, tetapi pilihan tidak tersimpan."; exit 1; }
        setsid /system/bin/sh -c 'sleep "$1"; rm -f "$2"' sh "$po_settle" "$po_set/pageowner.try" </dev/null >/dev/null 2>&1 &
        echo "Kernel lebih ringan sekarang" ;;
    off)
        po_save off || { echo "Pilihan tidak tersimpan."; exit 1; }
        if po_loaded; then echo "Setelan pabrik kembali setelah HP restart"; else echo "Kernel memakai setelan pabrik"; fi ;;
    *) exit 2 ;;
esac
