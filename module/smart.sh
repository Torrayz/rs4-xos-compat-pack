#!/system/bin/sh
# On demand or a weekly idle health check. Use allowlisted counters, never raw
# battery histories. No subscription identifiers leave this process.
export PATH=/system/bin
umask 077
dir=${0%/*}

signal_report() {
    dumpsys -t 3 telephony.registry </dev/null 2>/dev/null | awk '
        /^ *Phone Id=[01]$/ {split($0,x,"="); p=x[2]+1; print "Slot" p ": 1"}
        p && /^ *mServiceState=/ {
            if (match($0,/mVoiceRegState=[0-3]/)) print "Suara" p ": " substr($0,RSTART+RLENGTH-1,1)
            n=split($0,r,"NetworkRegistrationInfo\\{")
            for (i=1;i<=n;i++) if (r[i]~/domain=PS transportType=WWAN/ &&
                match(r[i],/accessNetworkTechnology=[A-Z0-9_]+/)) {
                split(substr(r[i],RSTART,RLENGTH),x,"="); print "Radio" p ": " x[2]
            }
        }
        p && /^ *mSignalStrength=/ && match($0,/rsrp=-[0-9]+/) {
            v=substr($0,RSTART+5,RLENGTH-5)+0
            if (v>=-140 && v<=-44) print "Sinyal" p ": " v
        }
        /^ *mActiveDataSubId=/ {exit}'
    dumpsys -t 4 activity service com.android.phone/.TelephonyDebugService </dev/null 2>/dev/null | awk '
        /^ *mPhoneId=[01]$/ {split($1,x,"="); p=x[2]+1}
        p && /^ *mImsRegistered=(false|true)$/ {reg[p]=($0~/=true/)?1:0}
        p && /^ *mMmTelCapabilities=/ {voice[p]=($0~/Voice: true/)?1:0}
        p && /^ *isEnhanced4gLteModeSettingEnabledByUser = (true|false)/ {opt[p]=($0~/= true/)?1:0}
        END {for(i=1;i<=2;i++) {
            if(i in reg && i in voice) print "IMS" i ": " (reg[i] && voice[i] ? 1 : 0)
            if(i in opt) print "VoLTE" i ": " opt[i]
        }}'
    local slot modes
    for slot in 0 1; do
        modes=$(cmd phone get-allowed-network-types-for-users -s "$slot" </dev/null 2>/dev/null) || continue
        case "$modes" in
            LTE|'LTE|LTE_CA') echo "Kunci$((slot+1)): 1" ;;
            *GSM*|*UMTS*) echo "Kunci$((slot+1)): 0" ;;
        esac
    done
    getprop gsm.sim.state | awk -F, '{for(i=1;i<=NF && i<=2;i++) if($i~/^(ABSENT|LOADED|READY|NOT_READY|PIN_REQUIRED|PUK_REQUIRED)$/) print "Kartu" i ": " $i}'
    # Resolve subscription IDs to slot numbers inside awk; never print an ID,
    # phone number, SSID or the full Android network description.
    {
        dumpsys -t 2 isub </dev/null 2>/dev/null | grep -E '^ *(Logical SIM slot [01]: subId=|defaultDataSubId=)[0-9]+$'
        dumpsys -t 2 connectivity </dev/null 2>/dev/null | grep -E 'Active default network:|NetworkAgentInfo.*Transports:'
    } | awk '
        /Logical SIM slot/ {split($5,x,"="); slot[x[2]]=$4+1}
        /defaultDataSubId=/ {split($1,x,"="); subid=x[2]}
        /Active default network:/ {active=$NF}
        /NetworkAgentInfo/ && match($0,/network\{[0-9]+\}/) {
            id=substr($0,RSTART+8,RLENGTH-9)
            if ($0~/Transports: WIFI/) path[id]="wifi"
            else if ($0~/Transports: VPN/) path[id]="vpn"
            else if ($0~/Transports: CELLULAR/ && match($0,/SubscriptionIds: \{[0-9]+\}/)) {
                sid=substr($0,RSTART,RLENGTH); gsub(/[^0-9]/,"",sid)
                if (!(sid in slot)) next
                n=slot[sid]
                if ($0~/[ :&]INTERNET[& ]/) path[id]="sim" n
                else if ($0~/[ :&]IMS[& ]/ && $0~/[ :&]NOT_METERED[& ]/) ims[n]=1
            }
        }
        END {
            if (subid in slot) print "Pilihan data: " slot[subid]
            if (active in path) print "Internet: " path[active]
            for (n in ims) print "Jalur IMS" n ": 1"
        }'
}

rest_report() {
    # Android supplies two clocks over the very same screen-off intervals on
    # battery. Their difference is suspend, not the lifetime since reboot.
    dumpsys -t 5 batterystats --charged </dev/null 2>/dev/null | awk '
        function seconds(x,    total,t,k,seen) {
            while (match(x,/[0-9]+(ms|[dhms])/)) {
                t=substr(x,RSTART,RLENGTH); x=substr(x,RSTART+RLENGTH)
                k=(t~/ms$/ ? 0.001 : t~/d$/ ? 86400 : t~/h$/ ? 3600 : t~/m$/ ? 60 : 1)
                total+=k*(t+0); seen=1
            }
            return seen ? int(total) : -1
        }
        /^  Time on battery screen off:/ && /realtime,.*uptime/ {
            split($0,times,"realtime,"); off=seconds(times[1]); awake=seconds(times[2])
            if(off>=0 && awake>=0 && awake<=off) {
                print "Layar mati: " off
                print "Tidur: " off-awake
            }
        }
        /Amount discharged while screen off:/ && $NF~/^[0-9]+$/ {print "Susut: " $NF}
        /^  Screen off discharge:/ && $NF=="mAh" && $(NF-1)~/^[0-9.]+$/ {print "Konsumsi: " $(NF-1)}
        /^  Start clock time:/ && $4~/^[0-9-]+:[0-9:]+$/ {print "Sejak: " substr($4,9,2) "/" substr($4,6,2) " · " substr($4,12,5)}'
}

# ---- Smart Health Check

# Reads one small file into $hr_val. Missing or unreadable files are empty,
# never treated as normal.
h_read() {
    hr_val=
    [ -r "$1" ] && IFS= read -r hr_val < "$1" 2>/dev/null || hr_val=
}
h_num() {
    case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac
    return 0
}
h_signed() {
    local rest
    case "${1:-}" in
        ''|-) return 1 ;;
        -*) rest=${1#-}; case "$rest" in ''|*[!0-9]*) return 1 ;; esac ;;
        *) case "$1" in *[!0-9]*) return 1 ;; esac ;;
    esac
    return 0
}
h_dur() {
    local s=${1:-0} d h m
    d=$((s/86400)); h=$((s%86400/3600)); m=$((s%3600/60))
    if [ "$d" -gt 0 ]; then printf '%d hari %d jam' "$d" "$h"
    elif [ "$h" -gt 0 ]; then printf '%d jam %d mnt' "$h" "$m"
    else printf '%d mnt' "$m"; fi
}
h_dec1() { printf '%d,%d' $(( ${1:-0} / 10 )) $(( ${1:-0} % 10 )); }
# $1 in KiB; keeps the multiplication small enough for 32-bit shell math.
h_gib() {
    local t=$(( ${1:-0} * 10 / 1048576 ))
    printf '%d,%d GiB' $((t/10)) $((t%10))
}
# mm_stat reports bytes. Even a healthy 3 GiB zram exceeds signed mksh math.
h_mib() { awk -v n="$1" 'BEGIN {printf "%.0f MiB",int(n/1048576)}'; }
h_volt() {
    local v=$(( (${1:-0} + 5000) / 10000 ))
    printf '%d,%02d V' $((v/100)) $((v%100))
}
h_tempm() {
    local t=$(( (${1:-0} + 50) / 100 ))
    printf '%d,%d °C' $((t/10)) $((t%10))
}
h_decstr() {
    local x=${1:-?}
    case "$x" in *.*) x="${x%%.*},${x#*.}" ;; esac
    printf '%s' "$x"
}
h_delta() {
    if [ "${1:-0}" -ge 0 ]; then printf '+%d' "$1"; else printf '%d' "$1"; fi
}
h_add() {
    if [ -z "$hacc" ]; then hacc=$1; else hacc="$hacc · $1"; fi
}
h_epoch() {
    case "$1" in *[!0-9]*) return 1 ;; 1?????????|2?????????) return 0 ;; *) return 1 ;; esac
}
# Reject partial writes, wrong source and corrupt headers before using the
# timestamp for either display or scheduling. All comparisons are 10 digits.
h_valid() {
    local line= seen=0 fields= end=
    h_stamp=
    [ -f "$1" ] && [ ! -L "$1" ] || return 1
    while IFS= read -r line; do
        seen=$((seen+1))
        [ -z "$end" ] && [ "$seen" -le 32 ] && [ "${#line}" -le 2048 ] || return 1
        case "$line" in
            '# epoch='*) [ -z "$h_stamp" ] || return 1; h_stamp=${line#*=} ;;
            '# end='*) end=${line#*=} ;;
            '# '*) [ -z "$fields" ] || return 1 ;;
            "Sumber: $2"|'Terakhir: '?*|'Status: perhatian'|'Status: baik'|'Status: data terbatas'|\
            'Baterai: '?*|'Pengisian: '?*|'RAM: '?*|'Tren: '?*|'Sensor: '?*|'Penyimpanan: '?*|'Saran: '?*)
                fields="$fields ${line%%:*}" ;;
            *) return 1 ;;
        esac
    done < "$1"
    [ "$fields" = ' Terakhir Sumber Status Baterai Pengisian RAM Tren Sensor Penyimpanan Saran' ] &&
        h_epoch "$h_stamp" && [ "$end" = "$h_stamp" ] && [ "$h_stamp" = "${3:-$h_stamp}" ]
}
h_scan() {
    local f= base=
    h_count=0 h_latest= h_current= h_future= h_newest= h_oldest=
    for f in "$hdir"/[0-9]*.txt; do
        base=${f##*/}; base=${base%.txt}
        h_epoch "$base" && h_valid "$f" Otomatis "$base" || continue
        if [[ "$base" > "$now" ]]; then h_future=1; continue; fi
        h_count=$((h_count+1))
        [ -n "$h_oldest" ] || h_oldest=$f
        h_latest=$f h_newest=$base
    done
    h_current=$h_latest
    if h_valid "$hdir/manual.txt" Manual && [[ "$h_stamp" < "$now" || "$h_stamp" = "$now" ]] &&
        [[ "$h_stamp" > "$h_newest" || "$h_stamp" = "$h_newest" ]]; then h_current=$hdir/manual.txt; fi
}
# Reads "# key=value" metadata from a stored summary into $h_mval.
h_metaval() {
    local line=
    h_mval=
    [ -r "$1" ] || return 1
    while IFS= read -r line; do
        case "$line" in "# $2="*) h_mval=${line#*=}; break ;; esac
    done < "$1"
}
# Reads a "Key: value" field from a stored summary into $h_fval.
h_fileval() {
    local line=
    h_fval=
    [ -r "$1" ] || return 1
    while IFS= read -r line; do
        case "$line" in "$2: "*) h_fval=${line#"$2: "}; break ;; esac
    done < "$1"
}
h_print() {
    local line=
    while IFS= read -r line; do
        case "$line" in
            '#'*) continue ;;
            'Status: '*) printf '%s\n' "$line"; printf 'Laporan: %s\n' "$2" ;;
            *) printf '%s\n' "$line" ;;
        esac
    done < "$1"
}

health_run() {
    local mode=${1:-report} store="${rs4_root:-}/data/adb/rs4-compat-settings/health"
    case "$mode" in
        report) health_check report ;;
        manual|auto)
            mkdir -p "$store" && [ ! -L "$store" ] || return 1
            health_check "$mode" 0<>"$store/.lock" ;;
        *) return 2 ;;
    esac
}
h_idle() {
    local zone
    [ ! -s "$hgame" ] && [ ! -e "$hdir/../boot.try" ] || return 1
    h_read "$hgate"; [ "$hr_val" = 0 ] || return 1
    [ "$(cmd settings --user 0 get global transsion_game_mode </dev/null 2>/dev/null)" = 0 ] || return 1
    [ "$mode" = auto ] || return 0
    h_read "$hlight"; [ "$hr_val" = 0 ] || return 1
    h_read "$honline"; [ "$hr_val" = 1 ] || return 1
    h_read "$hbat/health"; [ "$hr_val" = Good ] || return 1
    h_read "$hbat/temp"
    h_num "$hr_val" && [ "${#hr_val}" -le 3 ] && [ "$hr_val" -gt 0 ] && [ "$hr_val" -lt 400 ] || return 1
    if [ -z "$hboard" ]; then
        for zone in "$hthermal"/thermal_zone*; do
            h_read "$zone/type"
            if [ "$hr_val" = ap_ntc ]; then hboard=$zone/temp; break; fi
        done
    fi
    h_read "$hboard"
    h_num "$hr_val" && [ "${#hr_val}" -le 5 ] && [ "$hr_val" -gt 0 ] && [ "$hr_val" -lt 40000 ]
}
h_wear() {
    local digits=${1#0[xX]}
    unum=
    if [ "$digits" != "$1" ]; then
        case "$digits" in ''|*[!0-9A-Fa-f]*|?????????*) return ;; esac
        unum=$((16#$digits))
    elif h_num "$1" && [ "${#1}" -le 2 ]; then unum=$1; fi
}
health_check() {
    local mode=${1:-report} root=${rs4_root:-}
    local hdir="$root/data/adb/rs4-compat-settings/health"
    local hbat="$root/sys/class/power_supply/battery"
    local hchg="$root/sys/devices/platform/charger"
    local honline="$root/sys/class/power_supply/charger/online"
    local hlight="$root/sys/class/leds/lcd-backlight/brightness"
    local hgate="$hchg/tran_aichg_disable_charger"
    local hgame="$root/dev/rs4-ml-focus/game"
    local hrun="$root/dev/rs4-xarena-bypass"
    local hthermal="$root/sys/class/thermal" hboard=
    local hsys="$root/sys" hproc="$root/proc"
    local now= source= prev= prev_boot= prev_oom= prev_compact= prev_date= prev_status= prev_source=
    local prev_cycles= prev_temp= prev_full= prev_memavail= prev_memtotal= prev_psi60= prev_zused=
    local h_count= h_latest= h_current= h_future= h_newest= h_stamp= h_oldest= hacc= h_mval= h_fval= hr_val=
    local BATT= CHARGE= RAM= TREND= SENSOR= STORE= SARAN= STATUS= issues= limited= issue_text= part= tr= delta=
    local tmpf= saved=

    now=$(date +%s 2>/dev/null)
    h_num "$now" || now=0
    if [ -n "${rs4_now:-}" ] && h_num "$rs4_now"; then now=$rs4_now; fi
    h_epoch "$now" || { echo "Jam sistem belum siap."; return 1; }

    if [ "$mode" = report ]; then
        h_scan
        [ -z "$h_current" ] || h_print "$h_current" "$h_count"
        return 0
    fi
    flock -n 0 || { echo "Pemeriksaan kesehatan lain masih berjalan."; return 1; }
    if [ "$mode" = auto ]; then
        h_idle || return 0
        h_scan
        [ -z "$h_future" ] || return 0
        [ -z "$h_newest" ] || awk -v a="$now" -v b="$h_newest" 'BEGIN{exit (a-b<604800)}' || return 0
        # An NTP jump on the same boot must not create another weekly check.
        local lastUp= up= rest=
        if [ -s "$hrun/weekly.up" ] && read -r lastUp < "$hrun/weekly.up" &&
           read -r up rest < "$hproc/uptime" && h_num "$lastUp" && h_num "${up%%.*}"; then
            [ $((${up%%.*}-lastUp)) -ge 604800 ] || return 0
        fi
        source=Otomatis
    else
        if [ -s "$hgame" ]; then
            echo "Pemeriksaan kesehatan ditunda: game masih aktif."
            return 1
        fi
        h_idle || { echo "Pemeriksaan kesehatan ditunda: bypass, game, boot atau status driver belum aman."; return 1; }
        source=Manual
        h_scan
    fi

    prev=$h_latest
    if [ -n "$prev" ]; then
        h_metaval "$prev" boot; prev_boot=$h_mval
        h_metaval "$prev" oom; prev_oom=$h_mval
        h_metaval "$prev" compact; prev_compact=$h_mval
        h_metaval "$prev" cycles; prev_cycles=$h_mval
        h_metaval "$prev" temp; prev_temp=$h_mval
        h_metaval "$prev" full; prev_full=$h_mval
        h_metaval "$prev" memavail; prev_memavail=$h_mval
        h_metaval "$prev" memtotal; prev_memtotal=$h_mval
        h_metaval "$prev" psi60; prev_psi60=$h_mval
        h_metaval "$prev" zused; prev_zused=$h_mval
        h_fileval "$prev" Terakhir; prev_date=$h_fval
        h_fileval "$prev" Sumber; prev_source=$h_fval
    fi

    # ---- Battery
    local bfull= bdesign= bcycle= btemp= bcap= bhealth= bvolt= bstatus= bcur=
    local b_limited=0 b_issue=0 b_issue_text= cf_mah= cd_mah= diff= factor= trusted_full=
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

    # ---- Charging
    local online= gate= vbus= cmode= cspeed= ctherm= ccap= cwarn= crecov=
    local c_limited=0 c_issue=0 c_issue_text= ma=
    h_read "$honline"; online=$hr_val
    h_read "$hgate"; gate=$hr_val
    h_read "$hchg/ADC_Charger_Voltage"; vbus=$hr_val
    h_read "$hchg/Charging_mode"; cmode=$hr_val
    h_read "$hchg/chgspeed_ctl"; cspeed=$hr_val
    h_read "$hchg/Thermal_throttle"; ctherm=$hr_val
    h_read "$hchg/adapter_capacity"; ccap=$hr_val
    cwarn= crecov=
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

    # ---- RAM & memory pressure
    local memtotal= memavail= oom= compact= zorig= zcomp= zused= uptime= btime= up_rest=
    local psi_seen=0 psi_s60= psi_s300= psi_f60= psi_issue=0 psi_line= psi_kind= psi_rest= psi_w=
    local a10= a60= a300= r_limited=0 r_issue=0 r_issue_text= pct= uptime_sec=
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
                    a10= a60= a300=
                    for psi_w in $psi_rest; do
                        case "$psi_w" in
                            avg10=*) a10=${psi_w#avg10=} ;;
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
        uptime_sec=$uptime
        h_add "sejak boot $(h_dur "$uptime_sec")"
    else
        r_limited=1; h_add "lama boot tidak tersedia"
    fi
    RAM=$hacc

    # ---- Trend, separated by boot session
    hacc=
    if [ -z "$prev" ]; then
        if h_num "$uptime"; then
            h_add "Ringkasan pertama; penghitung memori dihitung sejak boot $(h_dur "$uptime")"
        else
            h_add "Ringkasan pertama; sesi boot belum terbaca"
        fi
    else
        if [ -n "$prev_date" ]; then part=$prev_date
        else part=${prev##*/}; part=${part%.txt}; fi
        if [ -n "$btime" ] && [ -n "$prev_boot" ] && [ "$btime" = "$prev_boot" ] &&
           h_num "$oom" && h_num "$prev_oom" && h_num "$compact" && h_num "$prev_compact"; then
            delta=$(awk -v a="$oom" -v b="$prev_oom" -v c="$compact" -v d="$prev_compact" 'BEGIN{
                if(a+0<b+0 || c+0<d+0) print "penghitung turun, selisih belum pasti"
                else printf "OOM +%.0f, compaction gagal +%.0f",a-b,c-d
            }')
            tr="Sejak ringkasan sebelumnya ($part, boot sama): $delta"
            if [ "$source" = Otomatis ] && [ "$prev_source" = Otomatis ]; then
                if h_num "$memavail" && h_num "$prev_memavail" && [ "$memtotal" = "$prev_memtotal" ] && h_num "$memtotal" && [ "$memtotal" -gt 0 ]; then
                    delta=$(( (memavail - prev_memavail) / 1024 ))
                    tr="$tr; RAM tersedia $(h_delta "$delta") MiB"
                fi
                if [ -n "$prev_psi60" ] && [ -n "$psi_s60" ]; then
                    tr="$tr; PSI avg60 $(h_decstr "$prev_psi60")%→$(h_decstr "$psi_s60")%"
                fi
                if h_num "$prev_zused" && h_num "$zused"; then
                    delta=$(awk -v a="$zused" -v b="$prev_zused" 'BEGIN{print int((a-b)/1048576)}')
                    tr="$tr; ZRAM terpakai $(h_delta "$delta") MiB"
                fi
            else
                tr="$tr; RAM/PSI/ZRAM hanya dibandingkan antarcek otomatis"
            fi
            h_add "$tr"
        else
            h_add "Sesi reboot baru atau penanda boot berbeda dari ringkasan sebelumnya ($part); penghitung OOM/compaction tidak dibandingkan langsung"
        fi
        if h_num "$bcycle" && h_num "$prev_cycles" && [ "$prev_cycles" -gt 0 ] && [ "$bcycle" -ge "$prev_cycles" ]; then
            h_add "siklus $prev_cycles→$bcycle"
        fi
        if [ "$source" = Otomatis ] && h_num "$prev_temp" && [ "${#prev_temp}" -le 3 ]; then
            h_add "suhu baterai $(h_dec1 "$prev_temp")→$(h_dec1 "$btemp") °C"
        fi
        if h_num "$prev_full" && h_num "$trusted_full"; then h_add "kapasitas penuh $prev_full→$trusted_full mAh"; fi
        h_fileval "$prev" Status; prev_status=$h_fval
        [ -z "$prev_status" ] || h_add "status sebelumnya ${prev_status}"
    fi
    TREND=$hacc

    # ---- Hardware sensors
    local s_valid=0 s_invalid=0 s_missing=0 s_limited=0 s_issue=0 s_issue_text=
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

    # ---- Storage wear indicators (UFS)
    local ufs= uval= uname= unum= u_seen=0 u_limited=0 u_issue=0 u_issue_text= uf= wear_a= wear_b=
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
            if [ "$uname" = a ]; then unum=$wear_a; else unum=$wear_b; fi
            [ -n "$unum" ] || continue
            h_metaval "$prev" "wear_$uname"
            case "$h_mval" in [1-9]|10|11) ;; *) continue ;; esac
            if [ "$unum" -lt "$h_mval" ]; then
                u_limited=1
                TREND="$TREND · tingkat UFS $uname turun, perlu verifikasi"
            else TREND="$TREND · tingkat UFS $uname $h_mval→$unum"; fi
        done
    fi

    # ---- Status and advice
    issues=0; issue_text=
    [ "$b_issue" = 0 ] || issues=$((issues+1))
    [ "$c_issue" = 0 ] || issues=$((issues+1))
    [ "$r_issue" = 0 ] || issues=$((issues+1))
    [ "$s_issue" = 0 ] || issues=$((issues+1))
    [ "$u_issue" = 0 ] || issues=$((issues+1))
    for part in "$b_issue_text" "$c_issue_text" "$r_issue_text" "$s_issue_text" "$u_issue_text"; do
        [ -z "$part" ] || issue_text="${issue_text:+$issue_text, }$part"
    done
    limited=0
    [ "$b_limited" = 0 ] || limited=$((limited+1))
    [ "$c_limited" = 0 ] || limited=$((limited+1))
    [ "$r_limited" = 0 ] || limited=$((limited+1))
    [ "$s_limited" = 0 ] || limited=$((limited+1))
    [ "$u_limited" = 0 ] || limited=$((limited+1))
    if [ "$issues" -gt 0 ]; then STATUS=perhatian
    elif [ "$limited" -gt 0 ]; then STATUS='data terbatas'
    else STATUS=baik; fi

    hacc=
    if [ "$issues" -gt 0 ]; then h_add "Perlu dipantau: ${issue_text}"; fi
    if [ "$r_issue" = 1 ]; then h_add "Periksa aplikasi tersibuk; tekanan memori tidak membuktikan kerusakan RAM"; fi
    if [ "$u_issue" = 1 ]; then h_add "Perbarui cadangan data penting dan pantau indikator penyimpanan"; fi
    if [ "$limited" -gt 0 ]; then h_add "Sebagian data tidak tersedia atau belum terverifikasi; nilai yang hilang tidak dianggap normal"; fi
    if [ "$issues" -eq 0 ] && [ "$limited" -eq 0 ]; then
        h_add "Tidak ada tindakan; pemeriksaan berikutnya menunggu HP dingin, dicas, layar mati, dan tidak main"
    fi
    h_add "Pemeriksaan hanya membaca data dan tidak mengubah setelan"
    SARAN=$hacc

    local nowfmt=
    nowfmt=$(date '+%d/%m %H:%M' 2>/dev/null) || nowfmt=-
    local target=$hdir/manual.txt
    [ "$mode" != auto ] || target=$hdir/$now.txt
    saved=0
    if [ -d "$hdir" ] || mkdir -p "$hdir" 2>/dev/null; then
        tmpf="$hdir/.$now.$$"
        {
            printf '# boot=%s\n' "${btime:-?}"
            printf '# oom=%s\n' "${oom:-?}"
            printf '# compact=%s\n' "${compact:-?}"
            printf '# cycles=%s\n' "${bcycle:-?}"
            printf '# temp=%s\n' "${btemp:-?}"
            printf '# full=%s\n' "${trusted_full:-?}"
            printf '# wear_a=%s\n' "${wear_a:-?}"
            printf '# wear_b=%s\n' "${wear_b:-?}"
            printf '# memavail=%s\n' "${memavail:-?}"
            printf '# memtotal=%s\n' "${memtotal:-?}"
            printf '# psi60=%s\n' "${psi_s60:-}"
            printf '# zused=%s\n' "${zused:-?}"
            printf '# epoch=%s\n' "$now"
            printf 'Terakhir: %s\n' "$nowfmt"
            printf 'Sumber: %s\n' "$source"
            printf 'Status: %s\n' "$STATUS"
            printf 'Baterai: %s\n' "$BATT"
            printf 'Pengisian: %s\n' "$CHARGE"
            printf 'RAM: %s\n' "$RAM"
            printf 'Tren: %s\n' "$TREND"
            printf 'Sensor: %s\n' "$SENSOR"
            printf 'Penyimpanan: %s\n' "$STORE"
            printf 'Saran: %s\n' "$SARAN"
            printf '# end=%s\n' "$now"
        } > "$tmpf" 2>/dev/null &&
        h_valid "$tmpf" "$source" "$now" && h_idle && [ ! -d "$target" ] &&
        mv -f "$tmpf" "$target" 2>/dev/null && saved=1
        rm -f "$tmpf" 2>/dev/null
    fi
    if [ "$saved" != 1 ]; then
        echo "Laporan kesehatan tidak dapat disimpan."
        return 1
    fi
    if [ "$mode" = auto ]; then
        echo "$now" > "$hdir/.weekly" && mv -f "$hdir/.weekly" "$hdir/weekly"
        if h_num "$uptime" && [ -d "$hrun" ]; then
            echo "$uptime" > "$hrun/weekly.up.new" && mv -f "$hrun/weekly.up.new" "$hrun/weekly.up"
        fi
        h_scan
        while [ "$h_count" -gt 12 ]; do
            rm -f "$h_oldest" || return 1
            h_scan
        done
    fi
    h_print "$target" "$h_count"
    return 0
}

case "$1" in
    signal) signal_report ;;
    rest) rest_report ;;
    coach) exec /system/bin/sh "$dir/monitor.sh" gaming ;;
    health)
        # Fixture paths and clocks are only for unprivileged shell tests.
        if [ -n "${rs4_root:-}${rs4_now:-}" ] && [ "$(id -u)" = 0 ]; then exit 2; fi
        health_run "${2:-report}" ;;
    *) exit 2 ;;
esac
