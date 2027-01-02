# On this port the thermal engine may start at 0 despite a saved XArena
# choice. Notify the existing Secure observers; never write or toggle a mode.
mlbb_send() {
    local uid app pid name up rest result
    # The private receiver cannot see /proc/<game>. Check the live session
    # here and timestamp the request in elapsed milliseconds (/proc/uptime).
    read -r uid app pid name < "$tb_run/game" && [ "$app" = com.mobile.legends ] &&
        [ "$pid" = "$active" ] && enabled && foreground "$active" &&
        read -r up rest < "$tb_proc/uptime" || return 0
    result=$(timeout 4 cmd activity broadcast --user 0 -f 0x10000020 \
        -n local.rs4.widget/.GameModeSync -a local.rs4.widget.SYNC_MLBB \
        --ei mode "$1" --el sent "${up/./}0" </dev/null 2>/dev/null) || result=
    case "$result" in
        *'Broadcast completed: result=1, data="RS4:sent"')
            rs_event I Thermal "MLBB: APK RS4 mengirim notifikasi. Menunggu profil TranUSF." ;;
        *'Broadcast completed: result=0, data="RS4:skip"')
            rs_event I Thermal "MLBB: sesi atau mode berubah, tidak terbaca, atau permintaan kedaluwarsa." ;;
        *'Broadcast completed: result=0, data="RS4:error"')
            rs_event W Thermal "MLBB: permintaan baca ulang gagal. Periksa log APK RS4." ;;
        *) rs_event W Thermal "MLBB: belum ada konfirmasi dari APK RS4. Periksa versi aplikasi." ;;
    esac
}
mlbb_notify() {
    # A cold APK start must not block the thermal guard or foreground pulse.
    mlbb_send "$1" </dev/null >/dev/null 2>&1 &
}

# Only an entry probe can request a reread. One later snapshot checks the
# actual scene; thermal edges and the verification itself cannot trigger retries.
mlbb_sync() {
    local choice value
    [ "$title" = com.mobile.legends ] && [ "${listed:-0}" = 1 ] &&
        [ -s "$tb_mlbb" ] && [ "$(<"$tb_mlbb")" = mounted ] &&
        [ -s "$rs_dir/mlbb" ] && [ "$(<"$rs_dir/mlbb")" = on ] || return 0
    case "$panel" in performance) choice=2 ;; balanced) choice=1 ;; *) return 0 ;; esac
    if [ -n "$tb_verify" ]; then
        [ "$choice" = "$tb_verify" ] || return 0
        case "$choice:$1" in
            2:2:scene_game_performance_mode|1:1:scene_game)
                rs_event S Thermal "MLBB: mode $choice dan profil TranUSF sesuai pada pemeriksaan susulan." ;;
            *) rs_event W Thermal "MLBB: profil belum terkonfirmasi pada pemeriksaan susulan. Periksa mode XArena." ;;
        esac
        return 0
    fi
    [ "$1" = 0:scene_game ] && [ "$SECONDS" -ge "$tb_sync_after" ] &&
        [ "$tb_xos:$tb_limited:$tb_hot" = 0:0:0 ] && [ "$tb_boost" != hold ] &&
        [ "$tb_state" = active ] || return 0
    # Check both switches again after the Binder dump. In particular, a
    # missing value, XArena off or a switch to Eco must not request Performance.
    value=$(timeout 1 cmd settings --user 0 get global transsion_game_mode </dev/null) &&
        [ "$value" = 1 ] || return 0
    value=$(timeout 1 cmd settings --user 0 get secure transsion_game_function_mode </dev/null) &&
        [ "$value" = "$choice" ] && enabled && foreground "$active" || return 0
    tb_sync_after=$((SECONDS+180))
    if [ ! -d "$rs_app" ] || [ ! -s "$rs_dir/widget.sum" ]; then
        rs_event W Thermal "MLBB: XArena $choice, TranUSF 0. Baca ulang perlu APK RS4 1.2.3 atau lebih baru."
        return 0
    fi
    tb_verify=$choice tb_probe=$tb_usf_due
    rs_event I Thermal "MLBB: XArena $choice, TranUSF 0. Meminta baca ulang mode pengguna."
    mlbb_notify "$choice"
}

# Capture just the decision fields at an edge, not a continuous system log.
# Never store the name of another foreground app.
usf_snapshot() {
    local info decision context
    tb_usf_due=$((SECONDS+15))
    info=$({
        timeout 1 cmd display get-active-mode 0 </dev/null 2>/dev/null
        dumpsys -t 1 activity service com.transsion.usf/.UsfMainService -thermal thermal_engine state </dev/null 2>/dev/null
    } | awk -v game="$title" '
            BEGIN {hz=level=cpu=mode=multi=scene=fg="?"}
            /=== Thermal Engine State ===/ {started++}
            /=== End of Thermal Engine State ===/ {complete++}
            /Refresh Rate:/ && $(NF-1)~/^[0-9]+([,.][0-9]+)?$/ && $NF=="Hz" {hz=$(NF-1)}
            /Foreground package:/ && $NF ~ /^[a-zA-Z0-9_.:]+$/ && $NF!="null" {
                fg=($NF==game ? "game" : index($NF,game ":")==1 ? "proses game" : "lain")
            }
            /Current Scene:/ && $NF~/^(defaultScene|scene_[a-zA-Z0-9_]+)$/ {scene=$NF}
            /Last temperature level:/ && $NF~/^[0-9]+$/ {level=$NF}
            /Last CPU level:/ && $NF~/^[0-9]+$/ {cpu=$NF}
            /Last refresh rate:/ && $NF~/^[01]$/ {flag=$NF}
            /Current game mode:/ && $NF~/^[01]$/ {inGame=$NF}
            /Current game function mode:/ && $NF~/^[0-3]$/ {mode=$NF}
            /Is multi-window:/ && $NF~/^(true|false)$/ {multi=$NF}
            END {
                valid=started==1 && complete==1 && inGame=="1" && fg=="game" && multi=="false"
                if (valid && flag=="0") printf "%s:%s",mode,scene
                printf "|%s", (valid && flag=="1" && scene~/^scene_game(_performance_mode)?$/ ? "game" : "mixed")
                printf " Layar %s Hz · TranUSF: ",hz
                if (flag!="") printf "%s · depan=%s · level=%s · CPU=%s · refreshRate=%s · mode=%s · multi=%s",scene,fg,level,cpu,flag,mode,multi
                else printf "keputusan tidak terbaca"
            }')
    decision=${info%% *}
    context=${decision#*'|'}
    decision=${decision%%'|'*}
    info=${info#* }
    if [ "$tb_xos" = 1 ] && [ "$st_scene" != mixed ]; then
        if [ "$context" = game ]; then st_scene=game; else st_scene=mixed; fi
    fi
    rs_event I Thermal "${info:-Layar dan TranUSF tidak terbaca} · XOS=$tb_xos."
    if [ "$tb_probe" -gt 0 ] && [ "$SECONDS" -ge "$tb_probe" ]; then
        tb_probe=0
        mlbb_sync "$decision"
    fi
}
