#!/system/bin/sh
# Sourced by focus.sh and its recovery guard. Two reversible game requests:
#  1. thermal_core profile, through the vendor's own thermal_intf client.
#     Profiles change the minimum TJ target, PCB control and SKIN warnings.
#     Max TJ target, charger cooler and critical kernel trips stay as shipped.
#  2. PM QoS wakeup latency. The kernel drops it when this process dies.
tb_run=/dev/rs4-ml-focus
tb_dir=/data/vendor/thermal
tb_client=/vendor/bin/thermal_intf
tb_open=rs4_game.conf
tb_lite=rs4_lite.conf
tb_vendor=thermal_policy_08.conf
tb_default=thermal.conf
tb_pref=/data/adb/rs4-compat-settings/thermal
tb_clean=/data/adb/rs4-compat-settings/clean
tb_voice=/data/adb/rs4-compat-settings/voice
tb_mem=/proc/meminfo
tb_proc=/proc
tb_lat=/dev/cpu_dma_latency
tb_bat=/sys/class/power_supply/battery/temp
tb_kernel=/sys/kernel/thermal
tb_gpu=/sys/kernel/ged/hal
tb_hist=/data/adb/rs4-compat-history
tb_vm=/proc/sys/vm/watermark_scale_factor
tb_groups=/sys/fs/cgroup/apps
tb_bg=/dev/cpuset/background/cpus
tb_sets=/dev/cpuset
tb_power=/sys/class/power_supply
tb_gate=/sys/devices/platform/charger/tran_aichg_disable_charger
gf_state=off
gf_calm=0
st_id=0
tb_frames=/sys/kernel/fpsgo/fstb/fpsgo_status
tb_board=
tb_ready=0
tb_hot=1
tb_fixes=0
tb_retry=0
tb_yield=0
tb_state=idle
tb_us=
tb_logged_us=
tb_latency_failed=0
tb_health=0
tb_usf_due=0
tb_mlbb=/dev/rs4-mlbb-xos
tb_sync_after=0
cl_next=0
cl_step=done
vc_until=0
st_name=
st_controls=
st_scale=100
st_paused=0

turbo_init() {
    local zone
    tb_ready=0
    sha256sum -c "$dir/turbo.sha256" >/dev/null 2>&1 || return 0
    for zone in /sys/class/thermal/thermal_zone*; do
        if [ "$(<"$zone/type")" = ap_ntc ]; then tb_board=$zone/temp; break; fi
    done
    [ -n "$tb_board" ] && [ -x "$tb_client" ] || return 0
    for zone in "$tb_open" "$tb_lite"; do
        ! cmp -s "$dir/$zone" "$tb_dir/$zone" || continue
        # thermal_core must never see a partial profile.
        cp "$dir/$zone" "$tb_dir/.$zone.new" &&
            chown root:system "$tb_dir/.$zone.new" && chmod 0644 "$tb_dir/.$zone.new" &&
            mv -f "$tb_dir/.$zone.new" "$tb_dir/$zone" || return 0
    done
    tb_ready=1
}

tb_current() { tp=$(<"$tb_dir/.current_tp"); }

tb_send() {
    local n=0
    "$tb_client" apply "$1" </dev/null >/dev/null 2>&1
    while [ "$n" -lt 20 ]; do
        tb_current
        [ "$tp" != "$1" ] || return 0
        n=$((n+1))
        sleep 0.05
    done
    return 1
}

# Journal: "profile before us" and "profile we asked for". Powerhal may apply
# its own profile when the game resumes; ask again, but do not fight forever.
thermal_want() {
    local base= mine=
    [ "$tb_ready" = 1 ] && [ "$tb_state" != external ] && [ "$tb_yield" = 0 ] || return 1
    tb_current
    if [ -s "$tb_run/thermal" ]; then
        read -r base mine < "$tb_run/thermal"
        [ "$tp" != "$1" ] || [ "$mine" != "$1" ] || return 0
        if [ "$tp" != "$mine" ]; then
            tb_fixes=$((tb_fixes+1))
            case "$tp" in
                thermal.conf|thermal_policy_0[0-9].conf)
                    # A single reset on resume is normal. A second writer
                    # immediately restoring a vendor policy gets to keep it.
                    if [ "$SECONDS" -lt "$tb_retry" ]; then
                        rm -f "$tb_run/thermal"
                        tb_yield=1
                        rs_event I Thermal "Profil vendor kembali dua kali dalam 30 detik. Mengikuti $tp sampai game ditinggalkan."
                        return 1
                    fi
                    tb_retry=$((SECONDS+30)) ;;
                *) tb_fixes=99 ;;
            esac
            if [ "$tb_fixes" -gt 20 ]; then
                rm -f "$tb_run/thermal"
                tb_state=external
                rs_log W RS4MLFocus "Thermal: dikelola pengatur lain, dilepas"
                return 1
            fi
        fi
    else
        case "$tp" in rs4_*) ;; "$1") return 0 ;; esac
        case "$tp" in
            thermal.conf|thermal_policy_0[0-9].conf) base=$tp ;;
            "$tb_open"|"$tb_lite") base=$tb_default ;;
            *) tb_state=external; return 1 ;;
        esac
    fi
    echo "$base $1" > "$tb_run/thermal" || return 1
    if ! tb_send "$1"; then
        thermal_restore stay || :
        tb_state=external
        rs_log W RS4MLFocus "Thermal: penerapan $1 tidak terkonfirmasi. Profil terbaca: ${tp:-tidak tersedia}."
        return 1
    fi
    rs_log S RS4MLFocus "Thermal: profil $1 terverifikasi"
}

# "stay" returns to the profile the game had. Leaving uses the system default,
# the same request powerhal makes when a listed game is no longer in front.
thermal_restore() {
    local base mine target=$tb_default
    [ -s "$tb_run/thermal" ] || return 0
    read -r base mine < "$tb_run/thermal"
    [ "${1:-}" != stay ] || target=$base
    case "$target" in thermal.conf|thermal_policy_0[0-9].conf) ;; *) target=$tb_default ;; esac
    tb_current
    # Someone else already changed it: that request is newer than ours.
    [ -n "$tp" ] || return 1
    if [ "$tp" = "$mine" ] || [ "$tp" = "$tb_open" ] || [ "$tp" = "$tb_lite" ]; then
        tb_send "$target" || return 1
        rs_log S RS4MLFocus "Thermal: kembali ke $target"
    fi
    rm -f "$tb_run/thermal"
}

# Heat level: 0 normal, 1 step back, 2 vendor limits. The arguments are the
# board (m°C) and battery (0.1 °C) points for level 1, then for level 2. Each
# level ends a few degrees lower. Unreadable sensors count as hot.
heat_check() {
    local old=$tb_hot
    board=$(<"$tb_board") || board=
    batt=$(<"$tb_bat") || batt=
    case "$board" in ''|*[!0-9]*|???????*) board=0 ;; esac
    case "$batt" in ''|*[!0-9]*|?????*) batt=0 ;; esac
    if [ "$board" -eq 0 ] || [ "$batt" -eq 0 ]; then
        [ "$old" = 2 ] || rs_event W Thermal "Sensor papan atau baterai tidak terbaca. Dorongan performa ditunda."
        tb_hot=2
        return
    elif [ "$board" -ge "$3" ] || [ "$batt" -ge "$4" ]; then
        tb_hot=2
    elif [ "$tb_hot" = 2 ] && { [ "$board" -ge $(($3-3000)) ] || [ "$batt" -ge $(($4-20)) ]; }; then
        :
    elif [ "$board" -ge "$1" ] || [ "$batt" -ge "$2" ]; then
        tb_hot=1
    elif [ "$tb_hot" -gt 0 ]; then
        if [ "$board" -ge $(($1-4000)) ] || [ "$batt" -ge $(($2-20)) ]; then tb_hot=1; else tb_hot=0; fi
    fi
    [ "$tb_hot" = "$old" ] || rs_log I RS4MLFocus "Thermal: papan $((board/1000)) °C, baterai $((batt/10)) °C, tingkat $tb_hot"
}

latency_set() {
    [ "$tb_us" != "$1" ] && [ "$tb_latency_failed" = 0 ] || return 0
    if [ -z "$tb_us" ]; then
        # Plain exec would terminate mksh on a failed open. Try once per game.
        if [ ! -w "$tb_lat" ] || ! command exec 4>"$tb_lat"; then
            tb_latency_failed=1
            rs_event W Sentuhan "PM QoS tidak tersedia. Hanya prioritas game yang diatur."
            return 0
        fi
    fi
    # Not 4 bytes long, or the kernel would parse it as a binary integer.
    if printf '0x%08x\n' "$1" >&4; then
        tb_us=$1
        # Rendering can pause repeatedly. Log one acceptance per new target.
        if [ "$tb_logged_us" != "$1" ]; then
            tb_logged_us=$1
            rs_event S Sentuhan "Permintaan waktu bangun CPU $1 µs diterima kernel (PM QoS)."
        fi
    else
        exec 4>&-
        tb_us= tb_latency_failed=1
        rs_event W Sentuhan "Permintaan PM QoS ditolak. Batas waktu bangun CPU dilepas."
    fi
}
latency_release() {
    [ -n "$tb_us" ] || return 0
    exec 4>&-
    tb_us=
}

session_controls() {
    if [ -n "$st_controls" ] && [ "$st_controls" != "$1:$2" ]; then st_mixed=1; fi
    st_controls="$1:$2"
}
turbo_begin() {
    tb_state=active
    tb_logged_us=
    tb_latency_failed=0
    tb_fixes=0 tb_retry=0 tb_yield=0
    tb_hot=0
    tb_health=0
    st_from=$SECONDS st_next=0
    gf_calm=0 sampled=0 s_fps=0 s_goal=0 s_ceiling=0 s_charging=0
    tb_xos=- tb_xos_due=0 tb_clear=-1 tb_good=0 tb_follow=0
    # A mapping being visible at boot is not evidence of the scene selected
    # in a match. Sample once after entering MLBB, sharing the edge rate limit.
    tb_probe=0 tb_verify=
    if [ "$title" = com.mobile.legends ] && [ -s "$tb_mlbb" ] && [ "$(<"$tb_mlbb")" = mounted ]; then
        tb_probe=$((SECONDS+5))
    fi
    # The first half minute is loading: start counting frames after that.
    fr_next=$((SECONDS+30))
    ld_total=0 ld_idle=0 ld_row=0 ld_up=0
    ld_panel=$(pidof com.transsion.smartpanel)
    case "$ld_panel" in *[!0-9]*) ld_panel= ;; esac
    # Another resolution needs a fresh start of the game: that is a new session.
    game_scale "$title" || scale=0
    if [ "$st_name" = "$title" ] && [ "$st_scale" = "$scale" ] && [ $((SECONDS-st_paused)) -le 180 ]; then
        [ "$st_profile" = "${gameMode:-unknown}" ] || st_mixed=1
        # play_begin resets the RTT summary, so a resumed segment cannot
        # represent the whole match.
        if [ -n "$st_route" ]; then st_route=mixed; fi
        return 0
    fi
    st_profile=${gameMode:-unknown}
    st_controls= st_mixed=0 st_scene=unknown st_route= st_heat=open st_clean=on
    if [ -s "$tb_pref" ]; then read -r st_heat < "$tb_pref"; fi
    if [ -s "$tb_clean" ]; then read -r st_clean < "$tb_clean"; fi
    if command -v route_sample >/dev/null 2>&1; then route_sample; fi
    st_scale=$scale
    st_level=$(<"$tb_power/battery/capacity")
    st_ma=0 st_drains=0 st_plugged=0 st_pauses=0 st_power_unknown=0 st_kernel_unknown=0
    st_dur=0 st_ticks=0 st_limited=0 st_board=0 st_batt=0 st_hot=0
    st_xos=0 st_unknown=0 st_drops=0 st_peak=0 st_prev=0
    tb_boost=ready tb_charge_after=0
    st_fps=0 st_target=0 st_count=0 st_low=0
    w_heat=0 w_gpu=0 w_panel=0 w_cpu=0 w_other=0
    st_id=$(date +%s)
    st_busy=0 st_samples=0 st_full=0 st_mhz=0 st_floor=0
    : > "$tb_run/trace"
    : > "$tb_run/frames"
    : > "$tb_run/ctx"
    cl_step=wait
}

free_mb() {
    local key size unit
    mb=0
    while read -r key size unit; do
        if [ "$key" = MemAvailable: ]; then mb=$((size/1024)); return; fi
    done < "$tb_mem"
}
# Apps on user 0 that are entirely unused: every process of the app's uid is
# cached (900 and up). A service, media, the previous screen, or a command
# still running inside a terminal app keeps the whole app.
idle_apps() {
    local pid uid name adj
    ps -A -o PID,UID | while read -r pid uid; do
        case "$uid" in 1[0-9][0-9][0-9][0-9]) ;; *) continue ;; esac
        read -r adj < "$tb_proc/$pid/oom_score_adj" || continue
        name=
        IFS= read -r -d '' name < "$tb_proc/$pid/cmdline"
        name=${name%%:*}
        # Plain commands count towards the uid but are not package names.
        case "$name" in *[!a-zA-Z0-9_.]*|'') name=- ;; *.*) ;; *) name=- ;; esac
        echo "$uid $adj $name"
    done 2>/dev/null | awk '
        !($1 in low) || $2<low[$1] {low[$1]=$2}
        $3!="-" {owner[$3]=$1}
        END {for (p in owner) if (low[owner[p]]>=900) print p}'
}
# Once per game start, after loading has settled. ActivityManager checks again
# that a process is in the background before closing it.
# Repeating this would just make apps restart, so wait ten minutes at least.
clean_apps() {
    local choice=on
    case "$cl_step" in
        wait)
            [ "$st_ticks" -ge 10 ] || return 0
            cl_step=done
            [ "$SECONDS" -ge "$cl_next" ] || return 0
            if [ -s "$tb_clean" ]; then read -r choice < "$tb_clean"; fi
            [ "$choice" = on ] || return 0
            cl_next=$((SECONDS+600))
            free_mb
            cl_before=$mb
            cl_count=0
            for cl_app in $(idle_apps); do
                cmd activity kill --user 0 "$cl_app" </dev/null >/dev/null 2>&1 && cl_count=$((cl_count+1))
            done
            [ "$cl_count" -gt 0 ] || return 0
            cl_at=$((st_ticks+3))
            cl_step=measure ;;
        measure)
            [ "$st_ticks" -ge "$cl_at" ] || return 0
            cl_step=done
            free_mb
            echo "$title • $cl_count aplikasi • RAM tersedia $cl_before → $mb MB" > "$tb_run/last_clean"
            rs_log I RS4MLFocus "Aplikasi latar menganggur ditutup: $cl_before → $mb MB" ;;
    esac
    return 0
}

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

# The global setting is a request, not a measurement of the panel. Reuse
# focus.sh's inotify wakeups, with a fallback and a fresh check on FPS drops.
xos_limit() { timeout 1 cmd settings --user 0 get global tran_high_temperature_limit_refresh_rate </dev/null; }
sync_limits() {
    local old=$tb_boost last=$tb_xos checked=0 on_target=0
    tb_capture=0
    if [ "$SECONDS" -ge "$tb_xos_due" ] || [ "$s_drop" != 0 ] ||
        { [ "$tb_clear" -ge 0 ] && [ $((SECONDS-tb_clear)) -ge 5 ]; }; then
        tb_xos=$(xos_limit) || tb_xos='?'
        checked=1
        tb_xos_due=$((SECONDS+5))
        case "$tb_xos" in
            0) tb_xos_due=$((SECONDS+20)) tb_follow=0 ;;
            1) if [ "$last" != 1 ]; then tb_capture=1 tb_follow=1; fi ;;
            *) tb_xos='?'
               [ "$last" = '?' ] || rs_event W Thermal "Batas layar XOS tidak terbaca. Dorongan ditunda, cek ulang dalam 5 detik." ;;
        esac
    fi
    case "$tb_xos" in
        1) st_xos=$((st_xos+1)) ;;
        '?') st_unknown=$((st_unknown+1)) ;;
    esac
    if [ "$s_drop" != 0 ]; then
        tb_capture=1
        rs_event I Thermal "Target FPSGO $s_drop → $s_goal, aktual $s_fps, dfps_ceiling=$s_ceiling · XOS=$tb_xos · papan $((board/1000)),$((board/100%10)) °C."
    elif [ "$tb_follow" = 1 ] && [ "$tb_xos" = 1 ] && [ "$tb_capture" = 0 ] && [ "$SECONDS" -ge "$tb_usf_due" ]; then
        # Focus can return without another RESUME callback. Check once
        # more if the same limit is still present after the transition.
        tb_capture=1 tb_follow=0
    fi

    # Cut our own requests immediately. A missing reading cannot clear a
    # known limit. Five clear seconds and a fresh 0 allow boosts again.
    if [ "$tb_xos" != 0 ] || [ "$tb_limited" != 0 ]; then
        tb_clear=-1 tb_boost=hold
    elif [ "$tb_boost" = hold ]; then
        if [ "$tb_clear" -lt 0 ]; then tb_clear=$SECONDS
        elif [ "$checked" = 1 ] && [ $((SECONDS-tb_clear)) -ge 5 ]; then tb_clear=-1 tb_boost=adapt; fi
    elif [ "$s_drop" != 0 ] && [ "$s_ceiling" -gt 0 ] && [ "$s_ceiling" -le 60 ]; then
        # A lower FPS target and ceiling can also be a menu, not heat.
        tb_boost=adapt
    fi
    if [ "$s_goal" -gt 0 ] && [ $((s_fps*100)) -ge $((s_goal*97)) ]; then on_target=1; fi
    if [ "$sampled" = 1 ]; then
        if [ "$1" = relaxed ] && [ "$tb_boost" = ready ] && [ "$s_charging" = 1 ] &&
            [ "$tb_hot" = 0 ] && [ "$SECONDS" -ge "$tb_charge_after" ] && [ "$on_target" = 1 ]; then
            tb_good=$((tb_good+1))
            if [ "$tb_good" -ge 3 ]; then tb_boost=charge; fi
        else tb_good=0; fi
    fi
    # No artificial FPS ceiling: while on target let the daily governor
    # scale up by itself. Re-enable help on the first shortfall.
    case "$tb_boost" in
        charge|adapt)
            if [ "$on_target" = 0 ] ||
                { [ "$tb_boost" = charge ] && [ "$s_charging" != 1 ]; }; then
                tb_boost=ready tb_charge_after=$((SECONDS+30))
            fi ;;
    esac
    if [ "$tb_boost" != "$old" ]; then
        case "$tb_boost" in
            hold) rs_event I Thermal "Dorongan ditunda · XOS=$tb_xos · kernel=$tb_limited · papan $((board/1000)),$((board/100%10)) °C · baterai $((batt/10)),$((batt%10)) °C." ;;
            charge) rs_event I Thermal "Sedang dicas, FPS dekat target. RS4 menunda dorongan CPU/GPU." ;;
            *) [ "$old" != hold ] || rs_event I Thermal "Batas XOS dan kernel reda. Dorongan tersedia sesuai kebutuhan game." ;;
        esac
    fi
    return 0
}

# Called once per second while the game renders. Never switch XArena modes
# or oscillate between thermal profiles in response to the display flag.
turbo_update() {
    if [ "$1" = relaxed ]; then heat_check 58000 480 61000 500; else heat_check 55000 460 58000 480; fi
    sampled=0
    session_tick "$1"
    # A Binder read may have overlapped a focus change.
    foreground "$active" || { restore; return 0; }
    if [ "$1" = relaxed ] && [ "$tb_state" = active ] && [ "$tb_hot" = 0 ] && [ "$tb_boost" = ready ]; then
        cpu_update || :
        [ -n "$active" ] || return 0
    elif [ "$cpu_state" = max ]; then
        cpu_restore
    fi
    if [ "$tb_state" = active ] && [ "$cpu_state" = system ]; then
        tb_state=external
        turbo_stop stay || :
        tb_health=$((SECONDS+15))
    elif [ "$SECONDS" -ge "$tb_health" ]; then
        tb_health=$((SECONDS+30))
        tb_choice=open
        if [ -s "$tb_pref" ]; then read -r tb_choice < "$tb_pref"; fi
        [ "$tb_choice" = "$st_heat" ] || st_mixed=1
        # In the performance state cpu_update has just made the same check.
        if [ "$tb_state" = external ]; then
            turbo_stop stay || :
        elif [ "$cpu_state" != max ] && ! protections_active; then
            tb_state=external
            turbo_stop stay || :
            rs_log W RS4MLFocus "Turbo dilepas: proteksi bawaan tidak terverifikasi"
        fi
    fi
    if [ "$SECONDS" -ge "$fr_next" ]; then
        if [ -e "$tb_run/frametime" ]; then frames_read; else frames_start; fr_next=$((SECONDS+30)); fi
    fi
    if [ "$tb_state" != active ] || [ "$tb_yield" = 1 ]; then st_mixed=1; fi
    [ "$tb_state" = active ] || return 0
    clean_apps
    latency_set "$2"
    if [ "$sampled" = 1 ]; then memory_reserve on; fi
    if [ "$1" = relaxed ]; then background_cores on; else background_cores off; fi
    if [ "$1" = relaxed ] && [ "$tb_hot" = 0 ] && [ "$tb_boost" = ready ] && [ "$tb_choice" = open ]; then
        [ "$sampled" = 0 ] || gpu_floor on
    else
        gpu_floor off
    fi
    if [ "$tb_choice" = stock ]; then
        thermal_restore stay || :
    elif [ "$tb_boost" = hold ]; then
        # Leave the current profile alone, including a PowerHAL takeover.
        # If our own sensors ask to step back, return control to the vendor.
        [ "$tb_hot" = 0 ] || thermal_restore stay || :
    elif [ "$tb_hot" = 2 ]; then
        thermal_want "$tb_vendor" || :
    elif [ "$1" = relaxed ] && [ "$tb_hot" = 0 ]; then
        thermal_want "$tb_open" || :
    elif [ "$1" = relaxed ] || [ "$tb_hot" = 0 ]; then
        thermal_want "$tb_lite" || :
    else
        thermal_want "$tb_vendor" || :
    fi
    if [ "$tb_state" = external ]; then
        turbo_stop stay || :
        if [ "$cpu_state" = max ]; then cpu_restore; fi
    fi
    if [ "$tb_probe" -gt 0 ] && [ "$SECONDS" -ge "$tb_probe" ]; then tb_capture=1; fi
    if [ "$tb_capture" = 1 ] && [ "$SECONDS" -ge "$tb_usf_due" ] && foreground "$active"; then
        usf_snapshot
    fi
    return 0
}

turbo_stop() {
    latency_release
    gpu_floor off || :
    memory_reserve off || :
    background_cores off || :
    panel_cores off || :
    [ "${1:-}" = stay ] || voice_restore
    thermal_restore "${1:-}"
}

# XArena's voice changer is an AI model that runs inside the game. XOS tells it
# "1,1,4,0": pieces of 240 ms, speech detection on, level 4, built-in model.
# Measured on this phone from microphone to output: 530 ms, against 420 ms with
# 160 ms pieces ("0,..."). Larger pieces do not load with this model at all.
# Speech detection stays on: without it the model uses a full core in silence.
# Codes 18/19 are setParameters/getParameters of this ROM's audio server. The
# read must return exactly the XOS value before anything is written.
vc_call() { timeout 3 service call media.audio_flinger "$1" i32 0 s16 "$2" </dev/null; }
voice_get() {
    local rest
    vc=
    rest=$(vc_call 19 TranGVoiceMode) || return 1
    # The reply is a hex dump with its text between quotes, one dot per zero.
    while :; do
        case "$rest" in *\'*\'*) ;; *) break ;; esac
        rest=${rest#*\'}
        vc=$vc${rest%%\'*}
        rest=${rest#*\'}
    done
    vc=${vc//[!0-9,]/}
}
# The game reads the value when it first opens the microphone. XArena sends its
# own at every game start, so look a few times in the first minute only.
voice_sync() {
    local choice=fast
    [ "$SECONDS" -lt "$vc_until" ] || return 0
    if [ -s "$tb_voice" ]; then read -r choice < "$tb_voice"; fi
    case "$1" in balanced|performance) ;; *) choice=stock ;; esac
    if [ "$choice" != fast ]; then voice_restore; return 0; fi
    voice_get && [ "$vc" = 1,1,4,0 ] || return 0
    echo fast > "$tb_run/voice" || return 0
    vc_call 18 TranGVoiceMode=0,1,4,0 >/dev/null
    rs_log I RS4MLFocus "Voice changer: potongan 160 ms"
}
voice_restore() {
    [ -s "$tb_run/voice" ] || return 0
    if voice_get && [ "$vc" = 0,1,4,0 ]; then vc_call 18 TranGVoiceMode=1,1,4,0 >/dev/null; fi
    rm -f "$tb_run/voice"
}

# Shares in percent since the previous sample, from kernel counters only.
load_sample() {
    local x user nice sys idle wait irq soft steal rest total row up
    c_load=0
    p_load=0
    read -r x user nice sys idle wait irq soft steal rest < "$tb_proc/stat" || return 0
    total=$((user+nice+sys+idle+wait+irq+soft+steal))
    idle=$((idle+wait))
    if [ "$ld_total" -gt 0 ] && [ "$total" -gt "$ld_total" ]; then
        c_load=$((100-100*(idle-ld_idle)/(total-ld_total)))
    fi
    ld_total=$total
    ld_idle=$idle
    [ -n "$ld_panel" ] && [ -r "$tb_proc/$ld_panel/stat" ] || return 0
    row=$(<"$tb_proc/$ld_panel/stat")
    set -- ${row##*\) }
    row=$((${12}+${13}))
    read -r up rest < "$tb_proc/uptime"
    up=${up%%.*}
    # 100 ticks per second: percent of one core for the XArena panel.
    if [ "$ld_up" -gt 0 ] && [ "$up" -gt "$ld_up" ]; then p_load=$(((row-ld_row)/(up-ld_up))); fi
    ld_row=$row
    ld_up=$up
    return 0
}
# One line every five seconds in RAM. The first matching cause wins: a heat
# limit, a GPU at 90% busy or more, the panel taking half a core,
# then a full CPU. The rest is the game itself, menus, loading or network.
# SurfaceFlinger keeps a histogram of the time between shown frames. Reading
# it every 30 seconds catches short hitches that a five-second FPS hides.
frames_start() {
    : > "$tb_run/frametime"
    fr_from=$((st_dur+SECONDS-st_from))
    dumpsys SurfaceFlinger --timestats -clear -enable </dev/null >/dev/null 2>&1
    # The first call only stores the counters to compare with.
    rm -f "$tb_run/ctx.state"
    context_read 0 1 ''
}
frames_read() {
    [ -e "$tb_run/frametime" ] || return 0
    if [ -n "$st_route" ]; then route_sample; fi
    local app=$title now=$((st_dur+SECONDS-st_from)) line
    fr_next=$((SECONDS+30))
    # An exit in the same second as the last dump has no measurable span.
    [ "$now" -gt "$fr_from" ] || return 0
    line=$(dumpsys SurfaceFlinger --timestats -dump -maxlayers 8 </dev/null 2>/dev/null | awk -v app="$app" -v span="@$fr_from-$now" '
        /^layerName = / {on=index($0, app)}
        on && /^totalFrames = / {n=$3}
        on && /^present2present histogram/ {if ((getline line)>0 && n>best) {best=n; keep=line}}
        END {if (best>0) print span, keep}')
    [ -z "$line" ] || echo "$line" >> "$tb_run/frames"
    context_read "$fr_from" "$now" "${line#* }"
    fr_from=$now
    dumpsys SurfaceFlinger --timestats -clear </dev/null >/dev/null 2>&1
}
frames_stop() {
    [ -e "$tb_run/frametime" ] || return 0
    dumpsys SurfaceFlinger --timestats -disable -clear </dev/null >/dev/null 2>&1
    rm -f "$tb_run/frametime"
}
# "1% low" FPS and the number of frames that took 50 ms or longer.
frames_sum() {
    [ -s "$tb_run/frames" ] || { echo "0 0"; return; }
    awk '
        # The first word is the time span of the reading.
        {for (i=2; i<=NF; i++) {split($i, a, "ms="); c[a[1]+0]+=a[2]; total+=a[2]}}
        END {
            for (ms in c) if (ms+0>=50) slow+=c[ms]
            left=total/100; low=0
            # From the slowest frames down, until one percent is covered.
            for (ms=1000; ms>0 && total>0; ms--) if (c[ms]>0) {left-=c[ms]; if (left<=0) {low=int(1000/ms+.5); break}}
            print low+0, slow+0
        }' "$tb_run/frames"
}
# Each reading that had hitches: start-end:count, after the covered range.
frames_spans() {
    awk -v extra="${1:-}" -v peak="$st_peak" '
        {
            split(substr($1, 2), t, "-"); n=0; frames=0
            if ($1 !~ /^@[0-9]+-[0-9]+$/ || t[2]+0<=t[1]+0 || t[1]+0<last+0) invalid=1
            for (i=2; i<=NF; i++) {
                if ($i !~ /^[0-9]+ms=[0-9]+$/) {invalid=1; continue}
                split($i, a, "ms="); ms=a[1]+0; frames+=a[2]
                if (ms>=50) n+=a[2]
                if (ms>=100) severe+=a[2]
                if (ms*peak>2000) slow+=a[2]
            }
            total+=frames
            if (frames>0) covered+=t[2]-t[1]
            if (NR==1) first=t[1]
            last=t[2]
            if (n>0) list=list " " t[1] "-" t[2] ":" n
        }
        END {
            if (NR) print "H|" first "|" last "|" substr(list, 2)
            if (extra && !invalid && total && covered && peak) print "F|1|" covered "|" total "|" severe+0 "|" slow+0
        }' "$tb_run/frames"
}
# Free RAM that the kernel keeps ready. This ROM uses 10 (about 11 MB), so a
# burst of new effects can find none and the game has to wait while memory is
# reclaimed. The vendor raises it to 200 (about 150 MB) for a few listed games
# only; use the same value for every game and put the old one back afterwards.
memory_reserve() {
    local now old=
    now=$(<"$tb_vm") || return 0
    if [ "$1" = on ]; then
        case "$now" in ''|*[!0-9]*) return 0 ;; esac
        [ "$now" -lt 200 ] || return 0
        # A lower value while our journal exists means the vendor reset it.
        [ -s "$tb_run/vm" ] || echo "$now" > "$tb_run/vm" || return 0
        echo 200 > "$tb_vm"
        return 0
    fi
    [ -s "$tb_run/vm" ] || return 0
    read -r old < "$tb_run/vm"
    case "$old" in ''|*[!0-9]*) old=10 ;; esac
    case "$now" in ''|*[!0-9]*) return 1 ;; esac
    if [ "$now" = 200 ]; then echo "$old" > "$tb_vm" && [ "$(<"$tb_vm")" = "$old" ] || return 1; fi
    rm -f "$tb_run/vm"
}
# Apps in the background may use four small cores. In Performance mode two are
# enough, which leaves the others to the game and to audio, calls, network and
# the system: those run in other groups and are not touched, like any app with
# a foreground service (music, navigation, a call).
background_cores() {
    local now old=
    now=$(<"$tb_bg") || return 0
    if [ "$1" = on ]; then
        [ "$now" != 0-1 ] || return 0
        case "$now" in 0-[2-7]) ;; *) return 0 ;; esac
        echo "$now" > "$tb_run/bg" || return 0
        echo 0-1 > "$tb_bg"
        return 0
    fi
    [ -s "$tb_run/bg" ] || return 0
    read -r old < "$tb_run/bg"
    case "$old" in 0-[2-7]) ;; *) old=0-3 ;; esac
    [ -n "$now" ] || return 1
    if [ "$now" = 0-1 ]; then echo "$old" > "$tb_bg" && [ "$(<"$tb_bg")" = "$old" ] || return 1; fi
    rm -f "$tb_run/bg"
}
# XArena's panel counts as a background app until it is on screen, so it would
# prepare its first frames on those two cores. Keep it in the foreground group
# while they are limited. Android sorts it itself on every open and close, so
# this is looked at again with each panel check.
is_panel() {
    local name=
    [ -n "$1" ] && IFS= read -r -d '' name < "$tb_proc/$1/cmdline" && [ "$name" = com.transsion.smartpanel ]
}
panel_cores() {
    local pid= adj
    if [ "$1" = on ]; then
        is_panel "$ld_panel" || { ld_up=0; ld_panel=$(pidof com.transsion.smartpanel); }
        case "$ld_panel" in ''|*[!0-9]*) ld_panel=; return 0 ;; esac
        [ "$(<"$tb_proc/$ld_panel/cpuset")" = /background ] || return 0
        echo "$ld_panel" > "$tb_run/panel" || return 0
        echo "$ld_panel" > "$tb_sets/foreground/cgroup.procs"
        return 0
    fi
    [ -s "$tb_run/panel" ] || return 0
    read -r pid < "$tb_run/panel"
    # Open right now, or already sorted by Android: nothing to undo.
    if is_panel "$pid"; then
        read -r adj < "$tb_proc/$pid/oom_score_adj" || return 1
        if [ "$adj" -ge 500 ] && [ "$(<"$tb_proc/$pid/cpuset")" = /foreground ]; then
            echo "$pid" > "$tb_sets/background/cgroup.procs" || return 1
        fi
    fi
    rm -f "$tb_run/panel"
    return 0
}
# What the phone was doing during the last reading, from kernel counters: time
# spent waiting for RAM and storage, reclaim stalls, pages read back in, and
# the busiest other app. All in one awk, because the totals exceed 32 bits.
context_read() {
    local state=$tb_run/ctx.state sec=$(($2-$1)) own=
    [ "$sec" -gt 0 ] || return 0
    [ -e "$state" ] || : > "$state"
    if [ -s "$tb_run/game" ]; then read -r own rest < "$tb_run/game"; fi
    # An app group can vanish while awk reads: then skip this one reading.
    if awk -v state="$state" -v sec="$sec" -v span="$1-$2" -v own="$own" -v hist="$3" '
        FILENAME==state {old[$1]=$2; seen=1; next}
        FILENAME ~ /pressure\/memory$/ {if ($1=="some") {split($NF, a, "="); new["mem"]=a[2]}; next}
        FILENAME ~ /pressure\/io$/ {if ($1=="some") {split($NF, a, "="); new["io"]=a[2]}; next}
        FILENAME ~ /vmstat$/ {if ($1 ~ /^allocstall/) new["stall"]+=$2; else if ($1=="pswpin") new["swap"]=$2; next}
        FILENAME ~ /cpu.stat$/ {if ($1=="usage_usec") {split(FILENAME, a, "uid_"); split(a[2], b, "/"); new["u" b[1]]+=$2}; next}
        {sub(/^.*\) /, ""); new["fault"]=$10}
        END {
            n=split(hist, h, " ")
            for (i=1; i<=n; i++) {split(h[i], a, "ms="); if (a[1]+0>=50) hits+=a[2]}
            for (k in new) {
                d=new[k]-old[k]
                if (!(k in old) || d<0) d=0
                if (k ~ /^u/) {if (substr(k, 2)!=own && d>top) {top=d; who=substr(k, 2)}}
                else diff[k]=d
                print k, sprintf("%.0f", new[k]) > (state ".new")
            }
            if (seen) printf "%s %d %.1f %.1f %d %d %d %s %.0f\n", span, hits, diff["mem"]/sec/10000, diff["io"]/sec/10000,
                diff["stall"], diff["swap"], diff["fault"], (who=="" ? "-" : who), top/sec/10000
        }' "$state" "$tb_proc/pressure/memory" "$tb_proc/pressure/io" "$tb_proc/vmstat" "$tb_proc/$game/stat" \
        "$tb_groups"/uid_*/cpu.stat 2>/dev/null >> "$tb_run/ctx"; then
        mv -f "$state.new" "$state"
    else
        rm -f "$state" "$state.new"
    fi
    return 0
}
# Hitches grouped by the most likely reason. Estimates: one percent of the time
# waiting for RAM, three for storage, or an app using a quarter of a core.
context_sum() {
    local line who name= best overlap
    [ -s "$tb_run/ctx" ] || return 0
    line=$(awk '
        FILENAME==ARGV[1] {
            if ($3>0 && $2*10<$3*9) low[++n]=$1
            next
        }
        $2>0 {
            if ($3>=1) ram+=$2
            else if ($4>=3) io+=$2
            else if ($8~/^[0-9]+$/ && $9>=25) {
                bg+=$2; app[$8]+=$2
                split($1, span, "-")
                while (k<n && low[k+1]+0<span[1]+0) k++
                if (k<n && low[k+1]+0<span[2]+0) overlap[$8]++
            }
            else game+=$2
        }
        END {
            for (u in app) {
                if (app[u]>best) {best=app[u]; who=u}
                else if (app[u]==best) who=""
            }
            print ram+0 "|" io+0 "|" bg+0 "|" game+0 "|" who "|" best+0 "|" overlap[who]+0
        }' "$tb_run/trace" "$tb_run/ctx")
    overlap=${line##*'|'}; line=${line%'|'*}
    best=${line##*'|'}; line=${line%'|'*}
    who=${line##*'|'}
    if [ -n "$who" ]; then
        name=$(cmd package list packages --uid "$who" </dev/null 2>/dev/null) || name=
        # Android 17 appends " uid:NNNNN" even without -U. Strip only that
        # exact suffix; multiple package lines cannot be attributed safely.
        name=${name%" uid:$who"}
        name=${name#package:}
        case "$name" in *[!a-zA-Z0-9_.]*) name= ;; esac
    fi
    echo "S|${line%'|'*}|$name"
    if [ -n "$name" ] && [ "${1:-}" = full ]; then echo "A|1|$best|$overlap"; fi
}
# A GPU that is fully busy at a low clock is normal: the governor picks the
# lowest speed that still reaches the target, and a floor then only adds heat
# (measured: 118.50 with, 118.52 FPS without). Ask for about 857 MHz (index 11
# of 0-37) only while frames are really late, and drop it once the target has
# been met for half a minute, when hot, paused, or on leaving.
gpu_floor() {
    local node=$tb_gpu/custom_boost_gpu_freq now
    now=$(<"$node") || return 0
    if [ "$1" != on ]; then
        [ "$gf_state" = on ] || [ -e "$tb_run/gpu" ] || return 0
        case "$now" in ''|*[!0-9]*) return 1 ;; esac
        if [ "$now" = 11 ]; then echo 37 > "$node" && [ "$(<"$node")" = 37 ] || return 1; fi
        rm -f "$tb_run/gpu"
        gf_state=off
        return 0
    fi
    if [ "$s_goal" -gt 0 ] && [ $((s_fps*100)) -ge $((s_goal*95)) ]; then gf_calm=$((gf_calm+1)); else gf_calm=0; fi
    if [ "$gf_state" = on ]; then
        st_floor=$((st_floor+1))
        if [ "$gf_calm" -ge 6 ]; then gpu_floor off; fi
    elif [ "$s_goal" -gt 0 ] && [ $((s_fps*10)) -lt $((s_goal*9)) ] && [ "${g_busy:-0}" -ge 92 ] &&
        [ "${g_khz:-0}" -gt 0 ] && [ "$g_khz" -lt 850000 ] && [ "$now" = 37 ] && [ "$(<"$tb_gpu/total_gpu_freq_level_count")" = 38 ]; then
        : > "$tb_run/gpu"
        echo 11 > "$node" && gf_state=on
        gf_calm=0
        rs_log I RS4MLFocus "FPS $s_fps dari $s_goal, GPU penuh di $((g_khz/1000)) MHz: batas bawah 857 MHz"
    fi
    # Powerhal rewrites this node on its own events; notice that we lost it.
    if [ "$gf_state" = on ] && [ "$(<"$node")" != 11 ]; then gf_state=off; rm -f "$tb_run/gpu"; fi
    return 0
}
# FPSGO puts dfps_ceiling after the thread table. Read both from the
# same snapshot, and never borrow a frame rate from another surface.
frame_sample() {
    local tid buf surface now goal rest ceiling
    s_fps=0 s_goal=0 s_ceiling=0
    while read -r tid buf surface now goal rest; do
        case "$tid" in
            dfps_ceiling:*)
                ceiling=${tid#*:}
                case "${ceiling:-$buf}" in ''|*[!0-9]*|????*) ;; *) s_ceiling=${ceiling:-$buf} ;; esac
                continue ;;
        esac
        [ "$tid" = "$current_render" ] && [ "$s_goal" = 0 ] || continue
        case "$now" in ''|*[!0-9]*|????*) continue ;; esac
        case "$goal" in ''|*[!0-9]*|????*) continue ;; esac
        [ "$now" -gt 0 ] && [ "$goal" -gt 0 ] || continue
        s_fps=$now s_goal=$goal
    done < "$tb_frames" || :
    [ "$s_goal" -gt 0 ] || return 0
    if [ "$st_prev" -ge 90 ] && [ "$s_goal" -le 60 ]; then
        s_drop=$st_prev st_drops=$((st_drops+1))
    fi
    st_prev=$s_goal
    [ "$s_goal" -le "$st_peak" ] || st_peak=$s_goal
}
session_tick() {
    local rest why amps cpuLimit gpuLimit power pause
    s_drop=0 tb_limited=0
    st_ticks=$((st_ticks+1))
    [ "$board" -le "$st_board" ] || st_board=$board
    [ "$batt" -le "$st_batt" ] || st_batt=$batt
    [ "$tb_hot" = 0 ] || st_hot=$((st_hot+1))
    cpuLimit=$(<"$tb_kernel/is_cpu_limit") || cpuLimit=
    gpuLimit=$(<"$tb_kernel/is_gpu_limit") || gpuLimit=
    if [ "$cpuLimit" = 1 ] || [ "$gpuLimit" = 1 ]; then
        st_limited=$((st_limited+1))
        tb_limited=1
    elif [ "$cpuLimit:$gpuLimit" != 0:0 ]; then
        st_kernel_unknown=$((st_kernel_unknown+1))
        tb_limited='?'
    fi
    if [ "$SECONDS" -lt "$st_next" ]; then sync_limits "$1"; return; fi
    st_next=$((SECONDS+5))
    sampled=1
    frame_sample
    load_sample
    g_busy=0
    g_khz=0
    read -r g_busy rest < "$tb_gpu/gpu_utilization"
    read -r rest g_khz < "$tb_gpu/current_freqency"
    st_busy=$((st_busy+${g_busy:-0}))
    st_samples=$((st_samples+1))
    # Microampere at the battery, negative while it is being used up.
    amps=$(<"$tb_power/battery/current_now")
    s_charging=0
    power=$(<"$tb_power/charger/online") || power=
    if [ "$power" = 1 ]; then
        st_plugged=$((st_plugged+1))
        pause=$(<"$tb_gate") || pause=
        case "$pause" in 0) ;; 1) st_pauses=$((st_pauses+1)) ;; *) st_power_unknown=1 ;; esac
        case "$amps" in ''|*[!0-9]*|??????????*) ;; *)
            if [ "$amps" -gt 100000 ] && [ "$pause" = 0 ]; then s_charging=1; fi ;;
        esac
    elif [ "$power" = 0 ]; then
        case "${amps#-}" in ''|*[!0-9]*|?????????*) ;; *)
            if [ "$amps" -lt 0 ]; then st_ma=$((st_ma-amps/1000)); st_drains=$((st_drains+1)); fi ;;
        esac
    else st_power_unknown=1; fi
    sync_limits "$1"
    if [ "${g_busy:-0}" -ge 90 ]; then st_full=$((st_full+1)); st_mhz=$((st_mhz+${g_khz:-0}/1000)); fi
    [ "$s_goal" -gt 0 ] || return 0
    st_fps=$((st_fps+s_fps))
    st_target=$((st_target+s_goal))
    st_count=$((st_count+1))
    why=-
    if [ $((s_fps*10)) -lt $((s_goal*9)) ]; then
        st_low=$((st_low+1))
        if [ "$tb_limited" = 1 ]; then why=h; w_heat=$((w_heat+1))
        elif [ "${g_busy:-0}" -ge 90 ]; then why=g; w_gpu=$((w_gpu+1))
        elif [ "$p_load" -ge 50 ]; then why=p; w_panel=$((w_panel+1))
        elif [ "$c_load" -ge 85 ]; then why=c; w_cpu=$((w_cpu+1))
        else why=o; w_other=$((w_other+1)); fi
    fi
    echo "$((st_dur+SECONDS-st_from)) $s_fps $s_goal $((board/1000)) $((batt/10)) ${g_busy:-0} $c_load $p_load $why $((${g_khz:-0}/1000)) $s_ceiling $tb_xos $tb_limited $tb_boost" >> "$tb_run/trace"
}
# The conditions of a session, so that two of them can be compared: resolution,
# network, battery level at both ends, share of the time on the charger, average
# drain in mA, the two choices that matter, then the ping seen by the overlay.
session_facts() {
    local heat=open clean=on p_mid=0 p_high=0 p_count=0 level rest
    level=$(<"$tb_power/battery/capacity")
    if [ -s "$tb_pref" ]; then read -r heat < "$tb_pref"; fi
    if [ -s "$tb_clean" ]; then read -r clean < "$tb_clean"; fi
    if [ -s "$tb_run/ping" ]; then read -r p_mid p_high p_count rest < "$tb_run/ping"; fi
    local path=unknown slot=
    if [ -n "$st_route" ]; then
        route_sample
        case "$p_count" in ''|*[!0-9]*) p_count=0 ;; esac
        if [ "$p_count" -gt 5 ]; then path=$(internet_path "$st_route" "$st_id") || path=; fi
        case "$path" in
            wifi) net=wifi ;;
            sim1|sim2) net=data slot=${path#sim} ;;
            mixed) net=mixed ;;
            *) net=none path=unknown ;;
        esac
    else net_now; fi
    [ "$heat:$clean" = "$st_heat:$st_clean" ] || st_mixed=1
    local line="D|$st_scale|$net|${st_level:-0}|${level:-0}|$((100*st_plugged/(st_samples>0?st_samples:1)))|$((st_drains>0?st_ma/st_drains:0))|$heat|$clean|$p_mid|$p_high|$p_count|$st_profile"
    echo "$line${slot:+|$slot}"
    if [ "${1:-}" = full ]; then
        echo "V|1|$st_mixed|${st_controls#*:}|$st_scene|$path|$st_samples|$st_plugged|$st_drains|$st_pauses|$st_power_unknown|$st_kernel_unknown"
    fi
}
# Written once when leaving the game: at most 60 points, thirty sessions kept.
history_save() {
    local file=$tb_hist/$st_id frames
    [ -s "$tb_run/trace" ] && [ "$st_count" -gt 0 ] && mkdir -p "$tb_hist" || return 0
    frames=$(frames_sum)
    {
        echo "M|$st_id|$title|$label|$((st_dur/60))|$((st_fps/st_count))|$((st_target/st_count))|$((100*st_low/st_count))|$((st_board/1000))|$((st_batt/10))|$w_heat|$w_gpu|$w_panel|$w_cpu|$w_other|${frames% *}|${frames#* }|$((st_busy/(st_samples>0?st_samples:1)))|$((100*st_full/(st_samples>0?st_samples:1)))|$((st_full>0?st_mhz/st_full:0))|$((100*st_floor/(st_samples>0?st_samples:1)))"
        awk -v want=60 -v peak="$st_peak" '
            {n++; fps[n]=$2; board[n]=$4
             if ($3==peak) {
                 kpeak++; fpeak+=$2
                 if ($12=="1") xpeak++
                 if ($2*10<$3*9) {lpeak++; if ($12=="1") xlow++}
             }}
            END {
                size=int((n+want-1)/want); if (size<1) size=1
                line="P|"
                for (i=1; i<=n; i+=size) {
                    sum=0; low=9999; hot=0; c=0
                    for (k=i; k<i+size && k<=n; k++) {
                        sum+=fps[k]; c++
                        if (fps[k]<low) low=fps[k]
                        if (board[k]>hot) hot=board[k]
                    }
                    line=line (i>1 ? " " : "") int(sum/c+.5) "," low "," hot
                }
                print line
                if(kpeak) print "G|1|" n "|" kpeak "|" lpeak+0 "|" int(fpeak/kpeak) "|" xpeak+0 "|" xlow+0
            }' "$tb_run/trace"
        frames_spans full
        context_sum full
        session_facts full
        echo "T|$st_ticks|$st_limited|$st_xos|$st_unknown|$st_drops|$st_peak"
    } > "$file.new" && mv -f "$file.new" "$file" || { rm -f "$file.new"; return 0; }
    # Names are epoch seconds, so the shell already lists them oldest first.
    set -- "$tb_hist"/[0-9]*
    while [ "$#" -gt 30 ]; do rm -f "$1"; shift; done
    # Full readings of the last five sessions, only for looking into a problem.
    if mkdir -p "$tb_hist/log"; then
        { cat "$tb_run/trace"; echo '--- frames'; cat "$tb_run/frames"; echo '--- context'; cat "$tb_run/ctx"; } > "$tb_hist/log/$st_id" 2>/dev/null
        set -- "$tb_hist"/log/[0-9]*
        while [ "$#" -gt 5 ]; do rm -f "$1"; shift; done
    fi
}
# Every exit saves a readable summary at once. Coming back to the same game
# within three minutes continues it, so a call or a chat does not split a match.
session_pause() {
    local mins text
    frames_read
    frames_stop
    st_name=$title
    st_dur=$((st_dur+SECONDS-st_from))
    st_paused=$SECONDS
    [ "$st_ticks" -ge 60 ] || return 0
    mins=$((st_dur/60))
    text="$title $label • $mins mnt"
    if [ "$st_count" -gt 0 ]; then
        text="$text • FPS rata-rata $((st_fps/st_count)), target rata-rata $((st_target/st_count)) • turun $((100*st_low/st_count))%"
    fi
    text="$text • papan maks. $((st_board/1000)) °C • baterai maks. $((st_batt/10)) °C • batas kernel $st_limited/$((st_ticks-st_kernel_unknown)) • XOS $st_xos/$((st_ticks-st_unknown))"
    echo "$text" > "$tb_run/last_session"
    history_save
    rs_log I RS4MLFocus "$text"
}
