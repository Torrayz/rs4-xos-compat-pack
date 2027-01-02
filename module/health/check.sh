# Health report reader, gates and orchestration. Only a new measurement
# needs the power and system collectors. All functions share one shell.
. "$dir/health/store.sh" || return 1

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

health_run() {
    local mode=${1:-report} hdir="${rs4_root:-}/data/adb/rs4-compat-settings/health"
    case "$mode" in
        report) health_check ;;
        manual|auto)
            mkdir -p "$hdir" && [ ! -L "$hdir" ] || return 1
            health_check 0<>"$hdir/.lock" ;;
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

health_check() {
    local root=${rs4_root:-}
    local hbat="$root/sys/class/power_supply/battery"
    local hchg="$root/sys/devices/platform/charger"
    local honline="$root/sys/class/power_supply/charger/online"
    local hlight="$root/sys/class/leds/lcd-backlight/brightness"
    local hgate="$hchg/tran_aichg_disable_charger"
    local hgame="$root/dev/rs4-ml-focus/game"
    local hrun="$root/dev/rs4-xarena-bypass"
    local hthermal="$root/sys/class/thermal" hboard=
    local hsys="$root/sys" hproc="$root/proc"
    local now= source= h_count= h_latest= h_current= h_future= h_newest= h_stamp= h_oldest= hr_val=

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

    . "$dir/health/power.sh" || return 1
    . "$dir/health/system.sh" || return 1
    # mksh locals are visible to callees. Only cross-section results belong
    # here; scratch variables stay inside the collector that owns them.
    local prev= prev_boot= prev_oom= prev_compact= prev_date= prev_status= prev_source=
    local prev_cycles= prev_temp= prev_full= prev_memavail= prev_memtotal= prev_psi60= prev_zused=
    local prev_wear_a= prev_wear_b= hacc=
    local bcur= btemp= bcycle= trusted_full= memtotal= memavail= oom= compact= zused= uptime= btime= psi_s60=
    local wear_a= wear_b= BATT= CHARGE= RAM= TREND= SENSOR= STORE= SARAN= STATUS=
    local b_limited=0 b_issue=0 b_issue_text= c_limited=0 c_issue=0 c_issue_text=
    local r_limited=0 r_issue=0 r_issue_text= s_limited=0 s_issue=0 s_issue_text=
    local u_limited=0 u_issue=0 u_issue_text=
    h_previous
    h_battery
    h_charging
    h_memory
    h_trend
    h_sensors
    h_storage
    h_status
    h_save
}

h_trend() {
    # ---- Trend, separated by boot session
    local part= tr= delta=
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
        [ -z "$prev_status" ] || h_add "status sebelumnya ${prev_status}"
    fi
    TREND=$hacc
}

h_status() {
    # All flags are local 0/1 decisions, never raw sensor readings.
    local issues=$((b_issue+c_issue+r_issue+s_issue+u_issue))
    local limited=$((b_limited+c_limited+r_limited+s_limited+u_limited))
    local part= issue_text=
    for part in "$b_issue_text" "$c_issue_text" "$r_issue_text" "$s_issue_text" "$u_issue_text"; do
        [ -z "$part" ] || issue_text="${issue_text:+$issue_text, }$part"
    done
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
}
