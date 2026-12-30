#!/system/bin/sh
# This port replaced one boot class path jar (mediatek-ims-base.jar) without
# rebuilding the boot image. ART then rejects all of it: the zygote compiles a
# copy in RAM on every boot, and system_server runs without precompiled code.
# odrefresh does not notice, because it trusts /system. A non-default value of
# its own test switch makes it build and sign a matching set in /data once.
# Usage: bootimage.sh boot | on | off | status
bi_pref=/data/adb/rs4-compat-settings/bootimage
bi_prop=persist.device_config.runtime_native_boot.odrefresh_test_toggle
bi_data=/data/misc/apexdata/com.android.art/dalvik-cache/arm64/boot.oat

# Where the running zygote got its boot image from: data, memory or system.
bi_source() {
    local pid
    pid=$(pidof -s zygote64) || return 1
    case "$(grep -E 'boot\.oat' "/proc/$pid/maps")" in
        *"$bi_data"*) echo data ;;
        */memfd:*) echo memory ;;
        */system/framework/*) echo system ;;
        *) return 1 ;;
    esac
}

bi_wanted() {
    local pref=on
    if [ -s "$bi_pref" ]; then read -r pref < "$bi_pref"; fi
    [ "$pref" != off ]
}

bi_save() {
    mkdir -p "${bi_pref%/*}" && echo "$1" > "$bi_pref.new" && mv -f "$bi_pref.new" "$bi_pref" && return 0
    rm -f "$bi_pref.new"
    return 1
}

bi_set() { [ "$(getprop "$bi_prop")" = "$1" ] || setprop "$bi_prop" "$1"; [ "$(getprop "$bi_prop")" = "$1" ]; }

bi_status() {
    local src state=off
    src=$(bi_source) || src=
    if bi_wanted; then state=on; fi
    echo "Mesin: $state"
    case "$src:$state" in
        data:on) echo "Mesin ket: Aktif. Kode Android siap pakai dibaca dari penyimpanan" ;;
        data:off) echo "Mesin ket: Kembali ke bawaan port setelah HP restart" ;;
        memory:on) echo "Mesin ket: Disiapkan. Restart berikutnya lebih lama sekali saja" ;;
        memory:off) echo "Mesin ket: Mati. Android menyusun ulang kodenya di RAM tiap menyala" ;;
        system:*) echo "Mesin ket: Tidak diperlukan, bawaan ROM sudah cocok" ;;
        *) echo "Mesin ket: Belum bisa dibaca" ;;
    esac
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = bootimage.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) . "${0%/*}/journal.sh" ;; *) . ./journal.sh ;; esac
case "${1:-}" in
    status) bi_status ;;
    boot)
        # Only a boot image rebuilt in RAM proves the defect. Also restores the
        # switch if Android's rescue mode has reset its device_config flags.
        bi_wanted || exit 0
        case "$(bi_source)" in memory|data) ;; *) exit 0 ;; esac
        if [ "$(getprop "$bi_prop")" != true ]; then
            bi_set true && rs_log I RS4BootImage "Boot image akan dibangun pada boot berikutnya" || :
        fi ;;
    on)
        [ "$(bi_source)" != system ] || { echo "Bawaan ROM sudah cocok, tidak perlu diperbaiki."; exit 1; }
        bi_set true && bi_save on || { echo "Pilihan tidak tersimpan."; exit 1; }
        if [ "$(bi_source)" = data ]; then echo "Sudah aktif"; else echo "Restart HP. Kali ini lebih lama, sekali saja"; fi ;;
    off)
        bi_set false && bi_save off || { echo "Pilihan tidak tersimpan."; exit 1; }
        echo "Kembali ke bawaan port setelah HP restart" ;;
    *) exit 2 ;;
esac
