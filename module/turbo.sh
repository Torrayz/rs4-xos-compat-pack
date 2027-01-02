#!/system/bin/sh
# Session lifecycle and performance decisions, shared with the recovery guard.
# Load helpers once, before entering the render loop. No child shell per file.
. "$dir/lib/idle-apps.sh" || exit 1
. "$dir/gaming/thermal.sh" || exit 1
. "$dir/gaming/resources.sh" || exit 1
. "$dir/gaming/mlbb.sh" || exit 1
. "$dir/gaming/samples.sh" || exit 1
. "$dir/gaming/history.sh" || exit 1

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
st_renderer=
st_paused=0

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
    # Even a quick relaunch after a driver or resolution change starts a new
    # measurement. Only read RS4's marker here, never query the GPU in play.
    local renderer= record=${tb_pref%/*}/renderer.$title.pref
    if [ -s "$record" ]; then renderer=$(<"$record"); fi
    game_scale "$title" || scale=0
    if [ "$st_name" = "$title" ] && [ "$st_scale" = "$scale" ] && [ "$st_renderer" = "$renderer" ] &&
        [ $((SECONDS-st_paused)) -le 180 ]; then
        [ "$st_profile" = "${gameMode:-unknown}" ] || st_mixed=1
        # play_begin resets the RTT summary, so a resumed segment cannot
        # represent the whole match.
        if [ -n "$st_route" ]; then st_route=mixed; fi
        return 0
    fi
    st_profile=${gameMode:-unknown} st_renderer=$renderer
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
            request_idle_cleanup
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
