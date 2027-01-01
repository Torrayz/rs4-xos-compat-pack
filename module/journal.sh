#!/system/bin/sh
# Events, never samples. No logcat reader; only messages from our own code.
# Format: epoch milliseconds | I (info), S (verified), W or E | source | text.
rs_dir=/data/adb/rs4-compat-settings
rs_app=/data/user_de/0/local.rs4.widget

# The main worker holds its singleton lock on stdin and publishes its PID.
# Check the whole command, not any occurrence of the script (e.g. --guard).
# Result in $found for both the diagnostics and the idle recovery check.
rs_worker_pid() {
    local shell= script= arg= extra= procRoot=${3:-/proc}
    found=
    [ -r "$1/pid" ] && IFS= read -r found < "$1/pid" || return 1
    case "$found" in ''|*[!0-9]*|0|1|????????*) return 1 ;; esac
    [ "$procRoot/$found/fd/0" -ef "$1/lock" ] || return 1
    {
        IFS= read -r -d '' shell && IFS= read -r -d '' script || return 1
        [ "$shell" = /system/bin/sh ] && [ "$script" = "$dir/$2" ] || return 1
        if [ "$2" = widget.sh ]; then IFS= read -r -d '' arg && [ "$arg" = run ] || return 1; fi
        ! IFS= read -r -d '' extra && [ -z "$extra" ]
    } < "$procRoot/$found/cmdline" 2>/dev/null
}

# Android's flock has no -w. Allow a concurrent rotation to finish, but never
# make a worker (especially the charging watchdog) wait for a stuck writer.
rs_lock() {
    flock -n 0 && return 0
    sleep 0.02
    flock -n 0 && return 0
    sleep 0.04
    flock -n 0
}
rs_write() {
    local file=$rs_dir/events size=0 now text
    # Borrow stdin only inside this function. In particular the workers keep
    # their own locks and the PM QoS descriptor throughout a rotation.
    rs_lock || return 1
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
    local now
    [ -d "$rs_dir" ] || mkdir -m 700 -p "$rs_dir" || return 0
    rs_write "$@" 0<>"$rs_dir/events.lock" && return 0
    # Don't try to log a logging failure through the same lock.
    now=${EPOCHREALTIME/./}
    printf '%s\n' "${now:0:13}" > "$rs_dir/events.missed" || :
} 2>/dev/null
rs_log() {
    local priority=i
    case "$1" in W) priority=w ;; E) priority=e ;; esac
    log -p "$priority" -t "$2" "$3" || :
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
    print -r -- "$data" | tr ';' '\n' | grep -E '^[0-9]{13}\|[ISWE]\|APK\|[^|[:cntrl:]]{1,180}$'
}
rs_clear() {
    rs_lock && rm -f "$rs_dir/events.old" "$rs_dir/events" "$rs_dir/events.missed"
}
rs_journal() {
    case "$1" in
        read)
            # Bound the answer even if an old log was damaged.
            { cat "$rs_dir/events.old" "$rs_dir/events" 2>/dev/null; } | tail -n 140
            if [ -s "$rs_dir/events.missed" ]; then
                local missed=
                read -r missed < "$rs_dir/events.missed"
                case "$missed" in ''|*[!0-9]*) ;; *)
                    printf '%s|W|Log|Ada catatan yang gagal disimpan. Log mungkin tidak lengkap.\n' "$missed" ;;
                esac
            fi
            if ! rs_widget LOG; then
                local now=${EPOCHREALTIME/./}
                print -r -- "${now:0:13}|W|Widget|Log APK tidak terbaca. Periksa versi aplikasi RS4."
            fi ;;
        clear)
            # Check before clearing the APK, without holding the lock during Binder.
            [ ! -d "$rs_dir" ] || rs_lock 0<>"$rs_dir/events.lock" || { echo "Log modul sedang terkunci atau tidak bisa diakses. Coba lagi."; return 1; }
            rs_widget CLEAR || { echo "APK RS4 belum mengonfirmasi penghapusan."; return 1; }
            [ ! -d "$rs_dir" ] || rs_clear 0<>"$rs_dir/events.lock" || { echo "Log modul belum terhapus."; return 1; }
            echo "Log diagnostik dihapus" ;;
        *) return 2 ;;
    esac
}
