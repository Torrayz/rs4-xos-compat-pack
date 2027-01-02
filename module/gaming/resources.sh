# Reversible game requests: PM QoS, memory reserve, cpusets and GPU floor.
# The kernel drops PM QoS when the process holding the descriptor dies.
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
