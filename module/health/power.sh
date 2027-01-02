h_battery() {
    # ---- Battery
    local bfull= bdesign= bcap= bhealth= bvolt= bstatus=
    local cf_mah= cd_mah= diff= factor=
    h_read "$hbat/charge_full"; bfull=$hr_val
    h_read "$hbat/charge_full_design"; bdesign=$hr_val
    h_read "$hbat/cycle_count"; bcycle=$hr_val
    h_read "$hbat/temp"; btemp=$hr_val
    h_read "$hbat/capacity"; bcap=$hr_val
    h_read "$hbat/health"; bhealth=$hr_val
    h_read "$hbat/voltage_now"; bvolt=$hr_val
    h_read "$hbat/status"; bstatus=$hr_val
    h_read "$hbat/current_now"; bcur=$hr_val

    hacc=
    if h_num "$bcap" && [ "${#bcap}" -le 3 ] && [ "$bcap" -le 100 ]; then
        h_add "kapasitas ${bcap}%"
    else
        b_limited=1; h_add "kapasitas tidak tersedia"
    fi
    if h_num "$btemp" && [ "${#btemp}" -le 3 ] && [ "$btemp" -gt 0 ]; then
        h_add "suhu $(h_dec1 "$btemp") °C"
        if [ "$btemp" -ge 420 ]; then
            b_issue=1; b_issue_text="${b_issue_text:+$b_issue_text, }suhu baterai tinggi"
        fi
    else
        b_limited=1; h_add "suhu baterai tidak tersedia"
    fi
    if h_num "$bcycle" && [ "${#bcycle}" -le 5 ]; then
        if h_num "$prev_cycles" && [ "$bcycle" -lt "$prev_cycles" ]; then
            b_limited=1
            if [ "$bcycle" -eq 0 ]; then
                h_add "0 siklus (penghitung kembali ke nol dari ${prev_cycles}, belum terverifikasi)"
            else
                h_add "${bcycle} siklus (turun dari ${prev_cycles}, belum terverifikasi)"
            fi
        elif [ "$bcycle" -eq 0 ]; then
            b_limited=1; h_add "0 siklus (belum terverifikasi)"
        else
            h_add "${bcycle} siklus"
        fi
        if [ "$bcycle" -ge 600 ]; then
            b_issue=1; b_issue_text="${b_issue_text:+$b_issue_text, }siklus baterai tinggi"
        fi
    else
        b_limited=1; h_add "siklus tidak tersedia"
    fi
    if h_num "$bfull" && h_num "$bdesign" && [ "${#bfull}" -le 7 ] && [ "${#bdesign}" -le 7 ] &&
        [ "$bfull" -gt 0 ] && [ "$bdesign" -gt 0 ]; then
        cf_mah=$((bfull/1000)); cd_mah=$((bdesign/1000))
        diff=$((bfull-bdesign)); [ "$diff" -ge 0 ] || diff=$((-diff))
        if [ $((diff*100)) -gt $((bdesign*15)) ] || [ "$bdesign" -lt 3000000 ] || [ "$bdesign" -gt 6000000 ]; then
            b_limited=1
            if [ "$bfull" -gt "$bdesign" ]; then factor=$((bfull/bdesign)); else factor=$((bdesign/bfull)); fi
            [ "$factor" -ge 2 ] || factor=0
            if [ "$factor" -gt 0 ]; then
                h_add "kesehatan kapasitas belum terverifikasi (beda sekitar ${factor}×, kemungkinan satuan)"
            else
                h_add "kesehatan kapasitas belum terverifikasi (satuan atau selisih tidak lazim)"
            fi
        else
            h_add "kapasitas penuh ${cf_mah} mAh (${cd_mah} mAh desain)"
            trusted_full=$cf_mah
        fi
    else
        b_limited=1; h_add "kapasitas penuh dan desain belum terverifikasi (data tidak lengkap)"
    fi
    if h_num "$bvolt" && [ "${#bvolt}" -le 7 ]; then
        if [ "$bvolt" -ge 2000000 ] && [ "$bvolt" -le 4800000 ]; then
            h_add "tegangan $(h_volt "$bvolt")"
        else
            b_limited=1; h_add "tegangan baterai tidak lazim"
        fi
    else
        b_limited=1; h_add "tegangan baterai tidak tersedia"
    fi
    if [ -n "$bhealth" ]; then
        case "$bhealth" in *[!A-Za-z0-9_-]*) bhealth=lain ;; esac
        h_add "pelaporan kesehatan \"${bhealth}\" (bukan sisa kapasitas)"
        case "$bhealth" in
            Good) ;;
            Unknown) b_limited=1 ;;
            *) b_issue=1; b_issue_text="${b_issue_text:+$b_issue_text, }pelaporan kesehatan baterai ${bhealth}" ;;
        esac
    else
        b_limited=1; h_add "pelaporan kesehatan baterai tidak tersedia"
    fi
    if [ -n "$bstatus" ]; then
        case "$bstatus" in *[!A-Za-z]*) bstatus=lain ;; esac
        h_add "status ${bstatus}"
    fi
    BATT=$hacc
}

h_charging() {
    # ---- Charging
    local online= gate= vbus= cmode= cspeed= ctherm= ccap= cwarn= crecov=
    local ma=
    h_read "$honline"; online=$hr_val
    h_read "$hgate"; gate=$hr_val
    h_read "$hchg/ADC_Charger_Voltage"; vbus=$hr_val
    h_read "$hchg/Charging_mode"; cmode=$hr_val
    h_read "$hchg/chgspeed_ctl"; cspeed=$hr_val
    h_read "$hchg/Thermal_throttle"; ctherm=$hr_val
    h_read "$hchg/adapter_capacity"; ccap=$hr_val
    [ -s "$hrun/charge_warn" ] && IFS= read -r cwarn < "$hrun/charge_warn" 2>/dev/null || cwarn=
    [ -s "$hrun/charge_recover" ] && IFS= read -r crecov < "$hrun/charge_recover" 2>/dev/null || crecov=

    hacc=
    case "$online" in
        1)
            h_add "charger terhubung"
            if h_num "$ccap" && [ "$ccap" -gt 0 ]; then h_add "adaptor ${ccap} W"
            else c_limited=1; h_add "daya adaptor tidak tersedia"; fi
            if h_num "$vbus" && [ "${#vbus}" -le 5 ] && [ "$vbus" -ge 4200 ] && [ "$vbus" -le 22000 ]; then h_add "VBUS ${vbus} mV"
            else c_limited=1; h_add "VBUS tidak tersedia"; fi
            if [ -n "$cmode" ]; then
                case "$cmode" in *[!A-Za-z0-9._-]*) cmode=lain ;; esac
                h_add "mode ${cmode}"
            else
                c_limited=1; h_add "mode cas tidak tersedia"
            fi
            if [ -n "$cspeed" ]; then
                case "$cspeed" in *[!0-9:._-]*) cspeed=lain ;; esac
                h_add "kecepatan ${cspeed}"
            fi
            if h_num "$ctherm"; then
                if [ "$ctherm" -gt 0 ]; then h_add "pembatasan panas charger ${ctherm}"; else h_add "pembatasan panas charger tidak aktif"; fi
            else
                c_limited=1; h_add "status pembatasan panas tidak tersedia"
            fi
            if [ "$gate" = 1 ]; then h_add "jeda pengisian aktif"
            elif [ "$gate" = 0 ]; then h_add "jeda pengisian tidak aktif"
            else c_limited=1; h_add "status jeda tidak tersedia"; fi
            if h_signed "$bcur" && [ "${#bcur}" -le 9 ]; then
                ma=$((bcur/1000)); h_add "arus baterai ${ma} mA"
                if [ "$ma" -lt 0 ]; then h_add "arus sesaat, lihat tren daya"; fi
            else
                c_limited=1; h_add "arus baterai tidak tersedia"
            fi
            ;;
        0)
            h_add "charger tidak terhubung"
            if [ "$gate" = 1 ]; then h_add "jeda pengisian aktif"
            elif [ "$gate" = 0 ]; then h_add "jeda pengisian tidak aktif"; fi
            if h_signed "$bcur" && [ "${#bcur}" -le 9 ]; then ma=$((bcur/1000)); h_add "arus baterai ${ma} mA"
            else c_limited=1; h_add "arus baterai tidak tersedia"; fi
            ;;
        *)
            c_limited=1; h_add "status charger tidak tersedia"
            ;;
    esac
    if [ "$online" = 1 ] && [ "$gate" = 0 ] && [ -n "$cwarn" ]; then
        c_issue=1; c_issue_text="${c_issue_text:+$c_issue_text, }catatan daya turun saat dicas"
        h_add "catatan daya turun: ${cwarn}"
    fi
    if [ -n "$crecov" ]; then h_add "pemulihan cas terakhir: ${crecov}"; fi
    CHARGE=$hacc
}
