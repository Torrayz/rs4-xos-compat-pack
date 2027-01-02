h_memory() {
    # ---- RAM & memory pressure
    local k= v= unit= rest= zorig= zcomp= up_rest=
    local psi_seen=0 psi_s300= psi_f60= psi_issue=0 psi_line= psi_kind= psi_rest= psi_w=
    local a60= a300= pct=
    if [ -r "$hproc/meminfo" ]; then
        while read -r k v unit rest; do
            case "$k" in
                MemTotal:) memtotal=$v ;;
                MemAvailable:) memavail=$v ;;
            esac
        done < "$hproc/meminfo"
    fi
    if [ -r "$hproc/vmstat" ]; then
        while read -r k v rest; do
            case "$k" in
                oom_kill) oom=$v ;;
                compact_fail) compact=$v ;;
            esac
        done < "$hproc/vmstat"
    fi
    if [ -r "$hproc/pressure/memory" ]; then
        while IFS= read -r psi_line; do
            case "$psi_line" in
                'some '*|'full '*)
                    psi_kind=${psi_line%% *}; psi_rest=${psi_line#* }
                    a60= a300=
                    for psi_w in $psi_rest; do
                        case "$psi_w" in
                            avg60=*) a60=${psi_w#avg60=} ;;
                            avg300=*) a300=${psi_w#avg300=} ;;
                        esac
                    done
                    if [ "$psi_kind" = some ]; then psi_s60=$a60; psi_s300=$a300; psi_seen=1
                    else psi_f60=$a60; fi
                    ;;
            esac
        done < "$hproc/pressure/memory"
    fi
    if [ -r "$hsys/block/zram0/mm_stat" ]; then
        read -r zorig zcomp zused up_rest < "$hsys/block/zram0/mm_stat" || :
    fi
    if [ -r "$hproc/uptime" ]; then
        read -r uptime up_rest < "$hproc/uptime" || :
        uptime=${uptime%%.*}
    fi
    if [ -r "$hproc/stat" ]; then
        while read -r k v rest; do
            [ "$k" = btime ] && { btime=$v; break; }
        done < "$hproc/stat"
    fi

    hacc=
    if h_num "$memtotal" && h_num "$memavail" && [ "${#memtotal}" -le 8 ] && [ "${#memavail}" -le 8 ] &&
        [ "$memtotal" -gt 0 ] && [ "$memtotal" -le 20000000 ] && [ "$memavail" -le "$memtotal" ]; then
        pct=$((memavail*100/memtotal))
        h_add "RAM tersedia $(h_gib "$memavail") dari $(h_gib "$memtotal") (${pct}%)"
        if [ "$pct" -lt 8 ]; then
            r_issue=1; r_issue_text="${r_issue_text:+$r_issue_text, }RAM tersedia di bawah 8%"
        fi
    else
        r_limited=1; h_add "RAM tersedia tidak terbaca"
    fi
    if [ "$psi_seen" = 1 ] && psi_issue=$(awk -v a="$psi_s60" -v b="$psi_s300" -v f="$psi_f60" '
        function valid(x) { return x ~ /^[0-9]+([.][0-9]+)?$/ && x+0 <= 100 }
        BEGIN { if(!valid(a)||!valid(b)||!valid(f)) exit 1; print (a+0>=10 || b+0>=5 || f+0>=1) ? 1 : 0 }'); then
        h_add "tekanan memori (PSI) avg60 $(h_decstr "${psi_s60:-0}")% / avg300 $(h_decstr "${psi_s300:-0}")%"
        if [ "$psi_issue" = 1 ]; then
            r_issue=1; r_issue_text="${r_issue_text:+$r_issue_text, }tekanan memori tinggi"
        fi
    else
        psi_s60= r_limited=1; h_add "tekanan memori (PSI) tidak tersedia"
    fi
    if h_num "$oom"; then
        h_add "OOM sejak boot ${oom}×"
        if [ "$oom" -gt 0 ]; then
            r_issue=1; r_issue_text="${r_issue_text:+$r_issue_text, }kejadian OOM ${oom}× sejak boot"
        fi
    else
        r_limited=1; h_add "penghitung OOM tidak tersedia"
    fi
    if h_num "$compact"; then
        h_add "compaction gagal ${compact}×"
    else
        r_limited=1; h_add "penghitung compaction tidak tersedia"
    fi
    if h_num "$zorig" && h_num "$zcomp" && h_num "$zused"; then
        h_add "ZRAM $(h_mib "$zorig") → $(h_mib "$zcomp") terkompresi ($(h_mib "$zused") di RAM)"
    else
        r_limited=1; h_add "ZRAM tidak tersedia"
    fi
    if h_num "$uptime"; then
        h_add "sejak boot $(h_dur "$uptime")"
    else
        r_limited=1; h_add "lama boot tidak tersedia"
    fi
    RAM=$hacc
}

h_sensors() {
    # ---- Hardware sensors
    local s_valid=0 s_invalid=0 s_missing=0
    local z= ztype= ztemp= soc= board=
    if [ -d "$hthermal" ]; then
        for z in "$hthermal"/thermal_zone*; do
            [ -d "$z" ] || continue
            h_read "$z/type"; ztype=$hr_val
            if [ ! -r "$z/temp" ]; then
                s_missing=$((s_missing+1)); continue
            fi
            h_read "$z/temp"; ztemp=$hr_val
            if h_signed "$ztemp" && [ "$ztemp" -gt 0 ] && [ "$ztemp" -lt 150000 ]; then
                s_valid=$((s_valid+1))
                case "$ztype" in
                    soc_max) [ -n "$soc" ] || soc=$ztemp ;;
                    ap_ntc) [ -n "$board" ] || board=$ztemp ;;
                esac
            else
                s_invalid=$((s_invalid+1))
            fi
        done
    fi
    hacc=
    if [ "$s_valid" -eq 0 ] && [ "$s_invalid" -eq 0 ] && [ "$s_missing" -eq 0 ]; then
        s_limited=1; h_add "tidak ada zona suhu terbaca"
    else
        h_add "zona suhu: ${s_valid} valid"
        if [ "$s_invalid" -gt 0 ] || [ "$s_missing" -gt 0 ]; then
            s_limited=1
            h_add "${s_invalid} nilai tidak valid, ${s_missing} tidak terbaca (diabaikan, bukan normal)"
        fi
        if [ -n "$soc" ] && h_num "$soc" && [ "$soc" -gt 0 ]; then
            h_add "SoC $(h_tempm "$soc")"
            if [ "$soc" -ge 80000 ]; then s_issue=1; s_issue_text="${s_issue_text:+$s_issue_text, }sensor SoC panas"; fi
        fi
        if [ -n "$board" ] && h_num "$board" && [ "$board" -gt 0 ]; then
            h_add "papan $(h_tempm "$board")"
            if [ "$board" -ge 50000 ]; then s_issue=1; s_issue_text="${s_issue_text:+$s_issue_text, }sensor papan panas"; fi
        fi
        [ -n "$soc" ] && [ -n "$board" ] || s_limited=1
    fi
    SENSOR=$hacc
}

h_wear() {
    local digits=${1#0[xX]}
    unum=
    if [ "$digits" != "$1" ]; then
        case "$digits" in ''|*[!0-9A-Fa-f]*|?????????*) return ;; esac
        unum=$((16#$digits))
    elif h_num "$1" && [ "${#1}" -le 2 ]; then unum=$1; fi
}

h_storage() {
    # ---- Storage wear indicators (UFS)
    local ufs= uval= uname= unum= u_seen=0 uf= previous=
    hacc=
    for ufs in "$hsys/devices/platform/soc"/*.ufshci; do
        [ -d "$ufs" ] || continue
        for uf in "$ufs/health_descriptor"/life_time_estimation_*; do
            [ -e "$uf" ] || continue
            h_read "$uf"; uval=$hr_val
            [ -n "$uval" ] || continue
            uname=${uf##*/}; uname=${uname#life_time_estimation_}
            h_add "UFS life_time_${uname} ${uval}"
            h_wear "$uval"
            if h_num "${unum:-}" && [ "$unum" -ge 1 ] && [ "$unum" -le 11 ]; then
                u_seen=1
                case "$uname" in a) wear_a=$unum ;; b) wear_b=$unum ;; esac
                if [ "$unum" -ge 9 ]; then
                    u_issue=1; u_issue_text="${u_issue_text:+$u_issue_text, }keausan UFS tinggi"
                fi
            else
                u_limited=1; h_add "nilai life_time_${uname} tidak lazim"
            fi
        done
        if [ -r "$ufs/attributes/wb_life_time_est" ]; then
            h_read "$ufs/attributes/wb_life_time_est"; uval=$hr_val
            if [ -n "$uval" ]; then
                h_add "write booster ${uval}"
                h_wear "$uval"
                if h_num "${unum:-}" && [ "$unum" -ge 1 ] && [ "$unum" -le 11 ]; then
                    if [ "$unum" -ge 9 ]; then
                        u_issue=1; u_issue_text="${u_issue_text:+$u_issue_text, }indikator keausan write booster tinggi"
                    fi
                else
                    u_limited=1; h_add "nilai write booster tidak lazim"
                fi
            else
                u_limited=1
            fi
        fi
    done
    if [ "$u_seen" = 0 ]; then
        u_limited=1
        if [ -z "$hacc" ]; then h_add "indikator keausan UFS tidak tersedia"; else h_add "indikator keausan UFS belum terbaca"; fi
    fi
    STORE=$hacc
    # UFS life time is a device wear band, not a percentage and not a
    # per-boot counter. Compare only like descriptors with valid readings.
    if [ -n "$prev" ]; then
        for uname in a b; do
            if [ "$uname" = a ]; then unum=$wear_a previous=$prev_wear_a
            else unum=$wear_b previous=$prev_wear_b; fi
            [ -n "$unum" ] || continue
            case "$previous" in [1-9]|10|11) ;; *) continue ;; esac
            if [ "$unum" -lt "$previous" ]; then
                u_limited=1
                TREND="$TREND · tingkat UFS $uname turun, perlu verifikasi"
            else TREND="$TREND · tingkat UFS $uname $previous→$unum"; fi
        done
    fi
}
