#!/system/bin/sh
# Android GraphicsEnvironment looks up the package in one CSV and takes
# the driver at the SAME index in the other. Never sort or edit them apart.
# Sourced for the Gaming page, an explicit edit, and uninstall only.
rd_pkey=angle_gl_driver_selection_pkgs
rd_vkey=angle_gl_driver_selection_values
rd_get() { cmd settings --user 0 get global "$1" </dev/null 2>/dev/null; }

rd_read() {
    local packages values data line value complete=
    # Reuse the Gaming page's XArena query. Keep only the relevant keys,
    # never the rest of Settings.Global. Commit rechecks both keys directly.
    rd_rows= rd_games= rd_packages=null rd_values=null rd_features= rd_force= rd_debug= rd_playing=
    data=$({ cmd settings --user 0 list global </dev/null 2>/dev/null && echo '@done'; } |
        sed -n '/^angle_/p; /^transsion_game_mode=/p; /^game_space_[a-zA-Z][a-zA-Z0-9_.]*=1$/p; /^@done$/p') || return 1
    while IFS= read -r line; do
        value=${line#*=}
        case "${line%%=*}" in
            "$rd_pkey") rd_packages=$value ;;
            "$rd_vkey") rd_values=$value ;;
            angle_gl_driver_all_angle) rd_force=$value ;;
            angle_egl_features) rd_features=$value ;;
            angle_debug_package) rd_debug=$value ;;
            transsion_game_mode) rd_playing=$value ;;
            game_space_*) line=${line#game_space_}; rd_games="$rd_games ${line%=1}" ;;
            @done) complete=1 ;;
        esac
    done <<EOF
$data
EOF
    [ -n "$complete" ] || return 1
    packages=$rd_packages values=$rd_values
    [ "$packages" != null ] || packages=
    [ "$values" != null ] || values=
    # Only these validated, space-separated pairs may be split by the shell.
    # A duplicate could hide a second choice behind the one Android uses.
    case "$packages$values" in *[!a-zA-Z0-9_.,]*) return 1 ;; esac
    rd_rows=$(awk -v p="$packages" -v v="$values" 'BEGIN {
        n=split(p,app,",")
        if (split(v,driver,",")!=n) exit 1
        for (i=1;i<=n;i++) {
            if (app[i]!~/^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)*$/ ||
                seen[app[i]]++ || driver[i]!~/^(native|angle|default)$/) exit 1
            print app[i] ":" driver[i]
        }
    }' </dev/null)
}

rd_lookup() {
    local row
    rd_current=absent
    for row in $rd_rows; do
        if [ "${row%:*}" = "$1" ]; then rd_current=${row#*:}; break; fi
    done
    rd_choice=$rd_current
    [ "$rd_choice" != absent ] || rd_choice=default
}

rd_angle() {
    # This build is 64-bit only and ships system ANGLE, not an ANGLE APK.
    [ "$(getprop ro.product.cpu.abilist)" = arm64-v8a ] &&
        [ "$(getprop ro.hardware.vulkan)" = mali ] &&
        [ -s /system/lib64/libEGL_angle.so ] && [ -s /system/lib64/libGLESv1_CM_angle.so ] &&
        [ -s /system/lib64/libGLESv2_angle.so ]
}

rd_policy() {
    rd_state=invalid
    rd_read || return 0
    rd_state=unknown
    if [ -s "$pl_run/game" ] || [ "$rd_playing" = 1 ]; then rd_state=busy; return 0; fi
    [ "$rd_playing" = 0 ] || return 0
    # angle_egl_features is a third, optional, positional list. Never shift it.
    case "$rd_features" in ''|null) ;; *) rd_state=features; return 0 ;; esac
    case "$rd_force" in ''|null|0) ;; *) rd_state=global; return 0 ;; esac
    case "$(getprop ro.hardware.egl)" in meow|mali) ;; *) return 0 ;; esac
    rd_state=native
    case "$rd_debug" in ''|null) if rd_angle; then rd_state=ok; fi ;; esac
}

# Evidence from the package's GPU statistics, not necessarily its most recent
# session. Creating a Vulkan device alone is not proof of presentation.
rd_observed() {
    dumpsys -t 2 gpu --gpustats </dev/null 2>/dev/null | awk '
        $1=="appPackageName" {app=$3; next}
        $3==1 && app~/^[a-zA-Z][a-zA-Z0-9_.]+$/ {
            if ($1=="angleInUse") angle[app]=1
            else if ($1=="createdGlesContext") gl[app]=1
            else if ($1=="createdVulkanSwapchain") vk[app]=1
            else next
            seen[app]=1
        }
        END {
            for (app in seen)
                print app ":" (angle[app] ? "angle" : gl[app] && vk[app] ? "mixed" : vk[app] ? "vulkan" : "gles")
        }'
}

rd_describe() {
    local row seen=unknown
    rd_lookup "$1"
    for row in $rd_stats; do
        if [ "${row%:*}" = "$1" ]; then seen=${row#*:}; break; fi
    done
    echo "Renderer: $1 $rd_choice $seen"
}

rd_plan() {
    local row name value
    rd_next_p= rd_next_v=
    for row in $rd_rows; do
        name=${row%:*} value=${row#*:}
        if [ "$name" = "$1" ]; then
            [ "$2" != absent ] || continue
            value=$2
        fi
        rd_next_p=${rd_next_p:+$rd_next_p,}$name
        rd_next_v=${rd_next_v:+$rd_next_v,}$value
    done
    if [ "$rd_current" = absent ] && [ "$2" != absent ]; then
        rd_next_p=${rd_next_p:+$rd_next_p,}$1
        rd_next_v=${rd_next_v:+$rd_next_v,}$2
    fi
    if [ -z "$rd_next_p" ]; then rd_next_p=null rd_next_v=null; fi
}

rd_put() {
    if [ "$2" = null ]; then cmd settings --user 0 delete global "$1"
    else cmd settings --user 0 put global "$1" "$2"; fi
} </dev/null >/dev/null 2>&1
rd_match() {
    local p v
    p=$(rd_get "$rd_pkey") && v=$(rd_get "$rd_vkey") && [ "$p" = "$1" ] && [ "$v" = "$2" ]
}
rd_rollback() {
    # Roll back only our exact result or the half-written pair. Another tool
    # might have edited Developer options since the original read.
    if [ "$rd_values" != "$rd_next_v" ] && rd_match "$rd_next_p" "$rd_next_v"; then
        rd_put "$rd_vkey" "$rd_values"
    fi
    if [ "$rd_packages" != "$rd_next_p" ] && rd_match "$rd_next_p" "$rd_values"; then
        rd_put "$rd_pkey" "$rd_packages"
    fi
    rd_match "$rd_packages" "$rd_values" || exit 2
}
rd_commit() (
    rd_match "$rd_packages" "$rd_values" || exit 2
    # Recheck the positional feature list directly before changing indices.
    if [ "$rd_packages" != "$rd_next_p" ]; then
        features=$(rd_get angle_egl_features) || exit 2
        case "$features" in ''|null) ;; *) exit 2 ;; esac
    fi
    if [ "$#" != 0 ] && [ -s "$pl_run/game" ]; then exit 3; fi
    trap 'rd_rollback' EXIT
    trap 'exit 1' HUP INT TERM
    if [ "$rd_packages" != "$rd_next_p" ]; then
        rd_put "$rd_pkey" "$rd_next_p" && rd_match "$rd_next_p" "$rd_values" || exit 1
    fi
    if [ "$#" != 0 ] && [ -s "$pl_run/game" ]; then exit 3; fi
    if [ "$rd_values" != "$rd_next_v" ]; then rd_put "$rd_vkey" "$rd_next_v" || exit 1; fi
    rd_match "$rd_next_p" "$rd_next_v" || exit 1
    # No record to save when restoring during uninstall.
    if [ "$#" != 0 ]; then ct_save "renderer.$1.pref" "$2 $3 ${EPOCHREALTIME%.*}" || exit 1; fi
    trap - EXIT HUP INT TERM
)

rd_change() {
    local old expected when original target=$2
    flock -n 0 || ct_fail "Renderer sedang disimpan. Coba lagi."
    rd_policy
    case "$rd_state:$2" in
        ok:*|native:native|native:default) ;;
        busy:*) ct_fail "Keluar dari game dulu." ;;
        native:angle) ct_fail "ANGLE sistem belum tersedia." ;;
        *) ct_fail "Periksa pilihan driver Android. Daftar renderer tidak dapat diubah." ;;
    esac
    rd_lookup "$1"
    [ "$rd_choice" = "$3" ] || ct_fail "Pilihan Android berubah. Perbarui halaman."
    [ "$rd_choice" != "$target" ] || { echo "Pilihan sudah sama"; return 0; }
    original=$rd_current
    if [ -s "$pl_set/renderer.$1.pref" ] && read -r old expected when < "$pl_set/renderer.$1.pref" &&
        [ "$expected" = "$rd_current" ]; then
        case "$old" in absent|default|native|angle) original=$old ;; esac
    fi
    # Remove a row added by us. Preserve a pre-existing row at its old index.
    if [ "$target" = default ] && [ "$original" = absent ]; then target=absent; fi
    rd_plan "$1" "$target"
    rd_commit "$1" "$original" "$target"
    case $? in
        0) rs_event S Kontrol "Renderer $1: $2 tersimpan di Android. Berlaku di proses baru."
           echo "Tersimpan. Tutup game sepenuhnya, lalu buka lagi." ;;
        2) ct_fail "Daftar driver berubah atau pemulihan belum terkonfirmasi. Periksa setelan Android." ;;
        3) ct_fail "Keluar dari game dulu." ;;
        *) ct_fail "Gagal menyimpan renderer. Setelan sebelumnya terverifikasi." ;;
    esac
}

# Uninstall runs before Android is ready. It passes only the owned rows to the
# existing delayed cleanup, not a snapshot of other apps' preferences.
rd_records() {
    local file name old expected when
    for file in "$1"/renderer.*.pref; do
        [ -s "$file" ] || continue
        name=${file##*/renderer.}
        name=${name%.pref}
        case "$name" in ''|*[!a-zA-Z0-9_.]*) continue ;; esac
        read -r old expected when < "$file" || continue
        case "$when" in ''|*[!0-9]*) continue ;; esac
        case "$old" in absent|default|native|angle) ;; *) continue ;; esac
        case "$expected" in default|native|angle) ;; *) continue ;; esac
        [ "$old" = "$expected" ] || echo "$name:$old:$expected"
    done
}
rd_restore() {
    local row app original expected
    for row in $1; do
        app=${row%%:*} expected=${row##*:} original=${row#*:}
        rd_read || return 1
        case "$rd_features" in ''|null) ;; *) return 1 ;; esac
        rd_lookup "$app"
        [ "$rd_current" = "$expected" ] || continue
        rd_plan "$app" "${original%:*}"
        rd_commit || return 1
    done
}
