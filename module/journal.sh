#!/system/bin/sh
# Events, never samples. No logcat reader; only messages from our own code.
# Format: epoch milliseconds | severity | component | one line of text.
rs_dir=/data/adb/rs4-compat-settings
rs_app=/data/user_de/0/local.rs4.widget

rs_write() {
    local file=$rs_dir/events size=0 now text
    # Borrow stdin only inside this function. In particular the workers keep
    # their own locks and the PM QoS descriptor throughout a rotation.
    flock 0 || return 1
    if [ -s "$file" ]; then
        size=$(stat -c %s "$file") || return 1
        if [ "$size" -ge 16384 ]; then mv -f "$file" "$file.old" || return 1; fi
    fi
    now=${EPOCHREALTIME/./}
    text=${3:0:220}
    text=${text//[[:cntrl:]|]/ }
    print -r -- "${now:0:13}|$1|$2|$text" >> "$file"
}
rs_event() {
    # A full or unavailable data partition must never stop a worker or boot.
    [ -d "$rs_dir" ] || mkdir -m 700 -p "$rs_dir" || return 0
    rs_write "$@" 0<>"$rs_dir/events.lock" || :
} 2>/dev/null
rs_log() {
    log -t "$2" "$3" || :
    rs_event "$@"
}

# The APK has its own, private log. Request it only when opening or clearing
# the sheet. No root reads from an app-writable path, no background receiver.
rs_widget() {
    local result data
    [ -d "$rs_app" ] || return 0
    result=$(timeout 3 cmd activity broadcast --user 0 -f 0x10000020 -n local.rs4.widget/.Feed \
        -a "local.rs4.widget.$1" </dev/null 2>/dev/null) || return 1
    case "$result" in *'Broadcast completed: result=1, data="RS4:'*'"') ;; *) return 1 ;; esac
    data=${result#*'data="RS4:'}
    data=${data%\"}
    [ "$1" = LOG ] && [ -n "$data" ] || return 0
    print -r -- "$data" | tr ';' '\n' | grep -E '^[0-9]{13}\|[IWE]\|APK\|[^|[:cntrl:]]{1,180}$'
}
rs_clear() {
    flock 0 && rm -f "$rs_dir/events.old" "$rs_dir/events"
}
rs_journal() {
    case "$1" in
        read)
            # Bound the answer even if an old log was damaged.
            { cat "$rs_dir/events.old" "$rs_dir/events" 2>/dev/null; } | tail -n 140
            if ! rs_widget LOG; then
                local now=${EPOCHREALTIME/./}
                print -r -- "${now:0:13}|W|Widget|Log APK tidak terbaca. Periksa versi aplikasi RS4."
            fi ;;
        clear)
            rs_widget CLEAR || { echo "APK RS4 belum mengonfirmasi penghapusan."; return 1; }
            [ ! -d "$rs_dir" ] || rs_clear 0<>"$rs_dir/events.lock" || { echo "Log modul belum terhapus."; return 1; }
            echo "Log diagnostik dihapus" ;;
        *) return 2 ;;
    esac
}
