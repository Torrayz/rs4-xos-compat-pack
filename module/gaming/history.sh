# Session accounting and on-disk format. Readers: webroot/ui/history.js
# and widget.sh (M/P/D only). Keep old rows readable; see docs/TEKNIS.md.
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
