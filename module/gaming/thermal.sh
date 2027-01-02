# Reversible thermal_core profile via the vendor client. Max TJ target,
# charger cooler and critical kernel trips stay as shipped.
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
