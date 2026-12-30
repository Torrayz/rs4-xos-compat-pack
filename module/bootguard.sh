#!/system/bin/sh
# Keeps this pack from ever holding a phone in a boot loop. Every start is noted
# first and crossed off once Android has been running steadily for a while. After
# two starts in a row that never got there, the pack switches itself off before
# it does anything, so the next start is a plain one.
# Usage: bootguard.sh early (0: go on, 1: stay out) | settled | status
bg_set=/data/adb/rs4-compat-settings
bg_dir=.
bg_ksud=/data/adb/ksud
bg_wait=/data/adb/ksu/bin/resetprop
bg_most=2
bg_steady=60

bg_count() {
    count=0
    if [ -s "$bg_set/boot.try" ]; then read -r count < "$bg_set/boot.try"; fi
    case "$count" in ''|*[!0-9]*|????*) count=0 ;; esac
}
# Shown by the manager in place of the description. Empty: the normal one.
bg_tell() {
    if [ -n "$1" ]; then KSU_MODULE=rs4_compat_pack "$bg_ksud" module config set override.description "$1"
    else KSU_MODULE=rs4_compat_pack "$bg_ksud" module config delete override.description; fi </dev/null >/dev/null 2>&1
}
bg_early() {
    mkdir -p "$bg_set" || return 0
    bg_count
    if [ "$count" -ge "$bg_most" ]; then
        : > "$bg_dir/disable"
        date '+%d/%m %H:%M' > "$bg_set/boot.hold"
        rm -f "$bg_set/boot.try"
        # The phone may go down again at any moment: onto the storage first.
        sync
        bg_tell "Dimatikan otomatis karena HP $bg_most kali gagal menyala. Kalau penyebabnya sudah jelas dan bukan modul ini, nyalakan lagi lalu restart."
        # The manager does this too when a module is switched off by hand.
        "$bg_ksud" initrc refresh </dev/null >/dev/null 2>&1
        rs_log E RS4BootGuard "Paket dimatikan setelah $count boot gagal"
        return 1
    fi
    echo "$((count+1))" > "$bg_set/boot.try.new" && mv -f "$bg_set/boot.try.new" "$bg_set/boot.try" && fsync "$bg_set/boot.try"
    # Switched on again by its owner: what was held back is history.
    if [ -e "$bg_set/boot.hold" ]; then
        rm -f "$bg_set/boot.hold"
        bg_tell ''
    fi
    return 0
}
# Android says that it has booted. Believe it when the system server is still
# the same process a minute later. A restart that somebody asks for within that
# minute is no failure either; it shows in this property just before it happens.
bg_settled() {
    local first now
    first=$(pidof system_server)
    "$bg_wait" -w --timeout "$bg_steady" sys.powerctl </dev/null >/dev/null 2>&1
    case "$(getprop sys.powerctl)" in
        '')
            now=$(pidof system_server)
            [ -n "$first" ] && [ "$first" = "$now" ] || { rs_log W RS4BootGuard "Sistem belum stabil, catatan boot dibiarkan"; return 1; } ;;
        *[Rr]escue*|*crash*|*watchdog*|*fail*|*fatal*|*panic*) return 1 ;;
    esac
    rm -f "$bg_set/boot.try"
    rs_event I Boot "Sistem stabil, catatan boot gagal direset"
    sync
}
bg_status() {
    bg_count
    if [ "$count" -gt 1 ]; then echo "Pengaman boot: siaga, $((count-1)) boot sebelumnya gagal"
    elif [ "$count" = 1 ]; then echo "Pengaman boot: memastikan sistem stabil"
    else echo "Pengaman boot: aktif, boot terakhir lancar"; fi
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = bootguard.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" || exit 0 ;; esac
. ./journal.sh
case "${1:-}" in
    early) bg_early ;;
    settled) bg_settled ;;
    status) bg_status ;;
    *) exit 2 ;;
esac
