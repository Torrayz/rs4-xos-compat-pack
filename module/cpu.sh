#!/system/bin/sh
# Sourced by focus.sh and its lock-based recovery guard. Keep journals in RAM.
cpu_root=/sys/devices/system/cpu/cpufreq
cpu_run=/dev/rs4-ml-focus
cpu_state=idle
health_after=0

cpu_stamp() { TZ=UTC stat -c '%i:%y' "$1"; }

cpu_supported() {
    local base=$cpu_root/$1
    [ "$(<"$base/scaling_driver")" = mtk-cpufreq-hw ] || return 1
    case " $(<"$base/scaling_available_governors") " in
        *' performance '*) ;;
        *) return 1 ;;
    esac
    # Switching governors can discard custom tunables. Leave those alone.
    case "$2" in
        sugov_ext)
            [ "$(<"$base/sugov_ext/up_rate_limit_us")" = 1000 ] &&
                [ "$(<"$base/sugov_ext/down_rate_limit_us")" = 1000 ] ;;
        schedutil) [ "$(<"$base/schedutil/rate_limit_us")" = 1000 ] ;;
        *) return 1 ;;
    esac
}

cpu_restore() {
    local policy record node original stamp changed=0 little big
    for policy in policy6 policy0; do
        record=$cpu_run/$policy
        [ -s "$record" ] || continue
        changed=1
        read -r original stamp < "$record" || continue
        case "$original" in schedutil|sugov_ext) ;; *) continue ;; esac
        node=$cpu_root/$policy/scaling_governor
        # A later write of 'performance' by someone else also changes mtime.
        if [ "$(<"$node")" = performance ] && [ "$(cpu_stamp "$node")" = "$stamp" ]; then
            printf '%s\n' "$original" > "$node" || continue
            [ "$(<"$node")" = "$original" ] || continue
        fi
        rm -f "$record"
    done
    if [ "$changed" = 1 ]; then
        little=$(<"$cpu_root/policy0/scaling_governor")
        big=$(<"$cpu_root/policy6/scaling_governor")
        [ "$little" = "$big" ] || little="$little / $big"
        echo "performance → $little" > "$cpu_run/last_cpu"
    fi
    cpu_state=idle
    health_after=0
}

# The kernel and XOS manage temperature and current limits. The module
# requires the stock services, an active HAL and no forced thermal status.
protections_active() {
    [ "$(</proc/mtk_batoc_throttling/battery_oc_protect_stop)" = 0 ] &&
        [ "$(getprop init.svc.thermald)" = running ] &&
        [ "$(getprop init.svc.thermal_core)" = running ] || return 1
    dumpsys -t 1 thermalservice </dev/null | awk '
        /^IsStatusOverride: false/ { native=1 }
        /^HAL Ready: true/ { ready=1 }
        END { exit !(native && ready) }'
}

cpu_switch() {
    local node=$cpu_root/$1/scaling_governor stamp
    [ "$(<"$node")" = "$2" ] || return 1
    printf 'performance\n' > "$node" || return 1
    if ! stamp=$(cpu_stamp "$node") ||
        ! printf '%s %s\n' "$2" "$stamp" > "$cpu_run/$1"; then
        [ "$(<"$node")" != performance ] || printf '%s\n' "$2" > "$node"
        return 1
    fi
    [ "$(<"$node")" = performance ]
}

cpu_start() {
    local little big
    [ ! -s "$cpu_run/policy0" ] && [ ! -s "$cpu_run/policy6" ] || return 1
    little=$(<"$cpu_root/policy0/scaling_governor")
    big=$(<"$cpu_root/policy6/scaling_governor")
    cpu_supported policy0 "$little" && cpu_supported policy6 "$big" || return 1
    enabled && foreground "$active" || return 1
    # The child inherits the worker's lock on fd 0. If the worker dies in
    # this window the guard cannot restore before journaling is complete.
    # Lock fd 1 only during handoff; fd 0 still belongs to the crash guard.
    (flock -n 1 && cpu_switch policy6 "$big" && cpu_switch policy0 "$little") \
        >> "$cpu_run/control.lock" || return 1
    cpu_state=max
    echo "performance saat merender" > "$cpu_run/last_cpu"
    rs_log S RS4MLFocus "CPU: $little / $big → performance, mengikuti batas kernel"
}

cpu_update() {
    [ "$cpu_state" != external ] || return
    if ! kill -0 "$guard" 2>/dev/null; then
        cpu_restore
        cpu_state=external
        rs_log E RS4MLFocus "CPU: pengaman tidak terdeteksi. Pengaturan performa dihentikan."
        return
    fi
    if [ "$SECONDS" -ge "$health_after" ]; then
        if ! protections_active; then
            if [ "$cpu_state" != system ]; then
                cpu_restore
                cpu_state=system
                rs_log W RS4MLFocus "CPU: tetap dinamis, proteksi bawaan tidak terverifikasi"
            fi
        elif [ "$cpu_state" = system ]; then
            cpu_state=idle
        fi
        health_after=$((SECONDS+30))
        foreground "$active" || { restore; return; }
    fi
    case "$cpu_state" in
        system) return ;;
        max)
            [ "$(<"$cpu_root/policy6/scaling_governor")" = performance ] &&
                [ "$(<"$cpu_root/policy0/scaling_governor")" = performance ] && return
            cpu_restore
            cpu_state=external
            return ;;
    esac
    if ! cpu_start; then
        cpu_restore
        cpu_state=external
        rs_log I RS4MLFocus "CPU: peralihan ke performance tidak terkonfirmasi. Mengikuti governor sistem."
    fi
}
