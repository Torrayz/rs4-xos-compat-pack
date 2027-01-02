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

h_previous() {
    # Read the newest validated weekly report once, keeping the first value
    # for each field. A manual report is never the baseline for a trend.
    local line= key= seen=
    prev=$h_latest
    [ -n "$prev" ] && [ -r "$prev" ] || return 0
    while IFS= read -r line; do
        key=${line%%=*}
        case "$seen" in *"|$key|"*) continue ;; esac
        case "$line" in
            '# boot='*) prev_boot=${line#*=} ;;
            '# oom='*) prev_oom=${line#*=} ;;
            '# compact='*) prev_compact=${line#*=} ;;
            '# cycles='*) prev_cycles=${line#*=} ;;
            '# temp='*) prev_temp=${line#*=} ;;
            '# full='*) prev_full=${line#*=} ;;
            '# memavail='*) prev_memavail=${line#*=} ;;
            '# memtotal='*) prev_memtotal=${line#*=} ;;
            '# psi60='*) prev_psi60=${line#*=} ;;
            '# zused='*) prev_zused=${line#*=} ;;
            '# wear_a='*) prev_wear_a=${line#*=} ;;
            '# wear_b='*) prev_wear_b=${line#*=} ;;
            'Terakhir: '*) prev_date=${line#*: }; continue ;;
            'Sumber: '*) prev_source=${line#*: }; continue ;;
            'Status: '*) prev_status=${line#*: }; break ;;
            *) continue ;;
        esac
        seen="$seen|$key|"
    done < "$prev"
}

h_save() {
    local nowfmt= saved=0 tmpf=
    nowfmt=$(date '+%d/%m %H:%M' 2>/dev/null) || nowfmt=-
    local target=$hdir/manual.txt
    [ "$mode" != auto ] || target=$hdir/$now.txt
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
