restAfter=900
healthAfter=0
widgetRun=/dev/rs4-widget
widgetPref=$rs_dir/widget.sum
widgetDir=$rs_app
thermalZones=/sys/class/thermal
boardSensor=
healthDir=$rs_dir/health
bootPending=$rs_dir/boot.try
appPref=$rs_dir/appcode

# Cool enough for maintenance and automatic checks.
coolNow() {
    local t= z
    [ -r "$bat/temp" ] && IFS= read -r t < "$bat/temp" || return 1
    case "$t" in ''|*[!0-9]*|????*) return 1 ;; esac
    [ "$t" -gt 0 ] && [ "$t" -lt 400 ] || return 1
    if [ -z "$boardSensor" ]; then
        for z in "$thermalZones"/thermal_zone*; do
            if [ "$(<"$z/type")" = ap_ntc ]; then boardSensor=$z/temp; break; fi
        done
        [ -n "$boardSensor" ] || boardSensor=missing
    fi
    [ "$boardSensor" != missing ] && read -r t < "$boardSensor" || return 1
    case "$t" in ''|*[!0-9]*|??????*) return 1 ;; esac
    [ "$t" -gt 0 ] && [ "$t" -lt 40000 ]
}
# owner only identifies our own request. Another owner, an unreadable gate,
# a pending boot or a foreground transition must also veto background work.
idleSafe() {
    [ "$gm" = 0 ] && [ -z "$owner" ] && [ ! -s "$gameFile" ] &&
        [ "$(<"$light")" = 0 ] && [ "$(<"$gate")" = 0 ] &&
        [ ! -e "$bootPending" ] && enabled && coolNow &&
        [ "$(<"$bat/health")" = Good ]
}
# Once a day, while charging with the screen off, cool and with no game, let
# appcode.sh prepare apps that lost their compiled code. A separate process
# that ends by itself; it checks everything again, so this only decides when
# asking is worthwhile. A hot phone is skipped and checked again later.
restTask() {
    local t= now=
    [ "$SECONDS" -ge "$restAfter" ] && [ "$(<"$online")" = 1 ] && idleSafe || return 0
    [ ! -s "$appPref" ] || [ "$(<"$appPref")" != off ] || return 0
    [ -f "$dir/appcode.sh" ] || return 0
    restAfter=$((SECONDS+1800))
    IFS= read -r t < "$bat/temp" || t=0
    now=$(date '+%d/%m %H:%M') || now=-
    printf '%s\n' "$now · permintaan penyiapan (baterai $((t/10)),$((t%10)) °C, dicas, layar mati). Hasil di log aplikasi." > "$run/rest" 2>/dev/null
    /system/bin/sh "$dir/appcode.sh" auto </dev/null >/dev/null 2>&1 &
}
# The existing workers keep their own lock on stdin. A guard has a different
# argument list, and a reused PID need not have anything to do with RS4.
workerAlive() { local found; rs_worker_pid "$1" "$2" "$proc"; }
healNote() {
    local now=
    now=$(date '+%d/%m %H:%M') || now=-
    printf '%s\n' "$now · $1" > "$run/heal.new" && mv -f "$run/heal.new" "$run/heal"
    note "Pemulihan pekerja: $1" "$2"
}
# The bridge already owns a singleton flock. Store the budget in tmpfs so
# restarting the bridge does not reset it. Verify on the next idle wake.
healRecord() {
    printf '%s %s %s\n' "$count" "$due" "$1" > "$record.new" && mv -f "$record.new" "$record"
}
healWorker() {
    local folder=$1 script=$2 name=$3 record="$run/heal.$2" count=0 due=0 state=idle up rest
    [ -f "$dir/$script" ] || return 1
    if [ -e "$record" ]; then
        read -r count due state < "$record" || return 1
        case "$count" in [1-3]) ;; *) return 1 ;; esac
        case "$due" in ''|*[!0-9]*|??????????*) return 1 ;; esac
        case "$state" in pending|done) ;; *) return 1 ;; esac
    fi
    if [ "$state" != pending ] && workerAlive "$folder" "$script"; then return 1; fi
    read -r up rest < "$proc/uptime" || return 1
    up=${up%%.*}
    case "$up" in ''|*[!0-9]*|??????????*) return 1 ;; esac
    if [ "$state" = pending ]; then
        [ "$up" -ge $((due - (600 << (count-1)) + 15)) ] || return 1
        if workerAlive "$folder" "$script"; then
            healRecord done && healNote "$name berjalan kembali, PID dan identitas cocok ($count/3)." S
            return 1
        fi
        healRecord done || return 1
        if [ "$count" = 3 ]; then healNote "$name gagal terverifikasi (3/3). Periksa manual di Log diagnostik." E
        else healNote "$name belum terverifikasi ($count/3). Menunggu jeda berikutnya." W; fi
    fi
    [ "$count" -lt 3 ] && [ "$up" -ge "$due" ] || return 1
    # Do not spend a try on a still-held lock (including journal recovery).
    [ ! -e "$folder/lock" ] || flock -n 0 < "$folder/lock" || return 1
    [ "$(global transsion_game_mode)" = 0 ] && idleSafe || return 1
    case "$(<"$online")" in
        0) ;;
        1) readCurrent && [ "$amps" -ge -100000 ] && [ "$amps" -lt 1000000 ] || return 1 ;;
        *) return 1 ;;
    esac
    count=$((count+1))
    due=$((up + (600 << (count-1))))
    healRecord pending || return 1
    healNote "$name: percobaan $count/3, menunggu verifikasi." I
    idleSafe || return 1
    case "$script" in
        widget.sh) [ -s "$widgetPref" ] && [ -d "$widgetDir" ] || return 1
            /system/bin/sh "$dir/widget.sh" run </dev/null >/dev/null 2>&1 & ;;
        focus.sh) /system/bin/sh "$dir/focus.sh" </dev/null >/dev/null 2>&1 & ;;
    esac
    return 0
}
selfHeal() {
    local amps=
    idleSafe || return 0
    healWorker "$focusRun" focus.sh "Mesin gaming" && return 0
    [ -s "$widgetPref" ] && [ -d "$widgetDir" ] && healWorker "$widgetRun" widget.sh Widget || :
}
# Automatic weekly health summary. Only while charging with the screen off,
# cool, no game and no bypass request. The smart.sh side rechecks conditions
# and rate-limits persisted checks to once every seven days.
healthAuto() {
    local latest= now=
    [ "$SECONDS" -ge "$healthAfter" ] && [ "$(<"$online")" = 1 ] && idleSafe || return 0
    [ -f "$dir/smart.sh" ] || return 0
    healthAfter=$((SECONDS+1800))
    # Do not start smart.sh while a recent summary is still fresh; it checks
    # the same seven-day limit after reading the files, this only saves a fork.
    # Only smart.sh writes this hint, after committing a weekly summary.
    if [ -s "$healthDir/weekly" ] && read -r latest < "$healthDir/weekly"; then
        case "$latest" in *[!0-9]*) ;; 1?????????|20????????)
            now=${EPOCHREALTIME%%.*}
            if [ -s "$healthDir/$latest.txt" ] && [ "$now" -ge "$latest" ] &&
                [ $((now-latest)) -lt 604800 ]; then return 0; fi ;;
        esac
    fi
    /system/bin/sh "$dir/smart.sh" health auto </dev/null >/dev/null 2>&1 &
}
