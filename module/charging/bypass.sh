# Owns the driver request, recovery guard and evaluate(). The observers below
# share bridge.sh's existing wakeups and never start their own event loop.
settingsDir=/data/system/users/0
bat=/sys/class/power_supply/battery
chg=/sys/devices/platform/charger
gate=$chg/tran_aichg_disable_charger
online=/sys/class/power_supply/charger/online
light=/sys/class/leds/lcd-backlight/brightness
vendorSwitch=persist.sys.shelby.bypass_charging
owner=
listener=
panel=
uid=
hold=0
paused=
fails=0
drain=0
reason=
proc=/proc
gm=
sw=
settingsAfter=0
focusRun=/dev/rs4-ml-focus
gameFile=$focusRun/game
groups=/sys/fs/cgroup/apps
reservePref=$rs_dir/reserve
reserveAfter=0
state=
reported=
verifyAt=0
poll=30

. "$dir/charging/panel.sh" || exit 1
. "$dir/charging/recovery.sh" || exit 1
. "$dir/charging/idle.sh" || exit 1

note() { rs_log "${2:-I}" RS4XArenaBypass "$1"; }
# A persistent condition is one event, not a log entry every two seconds.
once() {
    [ "$reported" != "$1" ] || return 0
    reported=$1
    note "$@"
}
status() {
    [ "$state" != "$1" ] || return 0
    state=$1
    printf '%s\n' "$state" > "$run/status"
}
enabled() {
    [ -d "$dir" ] && [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ] &&
    [ ! -e "$live/disable" ] && [ ! -e "$live/remove" ]
}
compatible() {
    [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] &&
    [ "$(getprop ro.build.version.incremental)" = 000470054 ] &&
    [ "$(getprop ro.tr_game.bypass_charging.support)" = 1 ] &&
    [ "$(getprop ro.tr_battery.full_scene_bypass_charging.feature.support)" = 0 ] &&
    [ "$(getenforce)" = Enforcing ] &&
    [ ! -e "$chg/bypass_charger" ] && [ -w "$gate" ] &&
    [ "$(ls -Zd "$gate")" = "u:object_r:sysfs_aichg_file:s0 $gate" ] &&
    [ -r "$light" ] && [ -r "$settingsDir/settings_global.xml" ] &&
    [ "$(pm path com.transsion.smartpanel </dev/null)" = package:/tr_system/app/SmartPanel/SmartPanel.apk ] &&
    sha256sum -c "$dir/build.sha256" >/dev/null
}

# Other phone features share this node. Even another write of "1" changes
# its nanosecond mtime on this driver. Never release a pre-existing request.
stamp() { TZ=UTC stat -c '%y:%i' "$gate"; }
ours() {
    gateNow=$(<"$gate")
    case "$gateNow" in
        0) lost="jeda sudah lepas (gate=0)"; return 1 ;;
        1) ;;
        *) lost="status driver tidak terbaca"; return 1 ;;
    esac
    case "$(getprop "$vendorSwitch")" in
        0) ;;
        1) lost="kontrol XOS aktif (gate=1)"; return 1 ;;
        *) lost="kontrol XOS tidak terbaca (gate=1)"; return 1 ;;
    esac
    local current
    current=$(stamp)
    [ -n "$owner" ] && [ -n "$current" ] || { lost="pemilik jeda tidak terverifikasi (gate=1)"; return 1; }
    [ "$current" = "$owner" ] || { lost="waktu tulis driver berubah (gate=1)"; return 1; }
}
release() {
    local why=$1 level=${2:-S} token= after= choice
    [ -n "$owner" ] || return 0
    if [ "$1" != changed ] && ours; then
        if [ "$1" = watchdog ]; then
            # The guard is a subshell. Identify this particular request BEFORE
            # the driver changes, so the parent doesn't blame a second writer.
            why="Pengaman RS4: $2"
            level=W
            printf '%s\n' "$owner" > "$run/rescue"
        elif [ -n "$paused" ]; then
            why=$paused
            level=W
        fi
        if ! printf '0\n' > "$gate"; then
            [ "$1" != watchdog ] || : > "$run/rescue"
            once "$why. Gagal melepas bypass: driver menolak gate=0." E
            return 1
        fi
        after=$(<"$gate")
        if [ "$after" != 0 ]; then
            [ "$1" != watchdog ] || : > "$run/rescue"
            once "$why. Bypass belum terkonfirmasi lepas: gate=${after:-?}, seharusnya 0." E
            return 1
        fi
        if [ "$1" = watchdog ] || [ -n "$paused" ]; then recordRelease "$why"; fi
        note "$why. Jeda pengisian berhasil dilepas (gate=0)." "$level"
    elif [ "$1" = watchdog ]; then
        # The worker or the system already released it during the check.
        return 0
    else
        if [ "$gateNow" = 0 ] && [ -s "$run/rescue" ]; then read -r token < "$run/rescue"; fi
        if [ "$token" = "$owner" ]; then
            # The guard logs its own result, including when the worker died.
            if [ "$1" = changed ]; then hold=$((SECONDS+60)); fi
        elif [ "$1" = changed ]; then
            # The driver can change before settings_global.xml is committed.
            # Only on a lost request, check the actual switch, not its cache.
            choice=$(global game_bypass_charging) || choice=
            settingsAfter=0
            if [ "$choice" = 0 ]; then
                hold=0
                reported="Siaga: sakelar bypass XArena OFF"
                status "$reported"
                note "Sakelar bypass XArena OFF: $lost. RS4 tidak menulis ulang."
            else
                hold=$((SECONDS+60))
                recordRelease "$lost"
                if [ "$choice" = 1 ]; then why="sakelar XArena ON"; else why="sakelar XArena tidak terbaca"; fi
                note "Kontrol bypass berubah: $lost, $why. RS4 menunggu 60 detik." W
            fi
        else
            if [ "$level" = S ]; then
                if [ "$gateNow" = 0 ]; then level=I; else level=W; fi
            fi
            note "$why: $lost. RS4 tidak menulis ulang." "$level"
        fi
    fi
    owner=
    paused=
    verifyAt=0
    drain=0
}
heartbeat() {
    local now rest
    read -r now rest < "$proc/uptime" && printf '%s\n' "${now%%.*}" > "$run/heartbeat" && return 0
    once "Gagal memperbarui tanda hidup pekerja bypass." E
    return 1
}
# Runs only while this module owns a request. A killed or stalled worker
# must not leave charging paused. The subshell holds the original stamp.
guard() {
    local up rest last age why="timer pengaman terhenti"
    trap - EXIT INT TERM
    trap '' HUP
    while sleep 4; do
        ours || return
        enabled || { why="modul dinonaktifkan"; break; }
        kill -0 "$1" 2>/dev/null || { why="proses pekerja $1 tidak ditemukan"; break; }
        last=$(<"$run/heartbeat")
        # A concurrent printf truncates before writing. Retry only an empty
        # read; a genuinely stale heartbeat still trips at twelve seconds.
        if [ -z "$last" ]; then sleep 0.02; last=$(<"$run/heartbeat"); fi
        case "$last" in
            '') why="tanda hidup kosong setelah dibaca ulang"; break ;;
            *[!0-9]*) why="tanda hidup rusak"; break ;;
        esac
        read -r up rest < "$proc/uptime" || { why="waktu sistem tidak terbaca"; break; }
        age=$(( ${up%%.*} - last ))
        if [ "$age" -ge 12 ]; then why="tanda hidup terakhir $age detik lalu (batas 12 detik)"; break; fi
        if [ "$age" -lt 0 ]; then why="waktu tanda hidup tidak valid"; break; fi
    done
    release watchdog "$why"
}

# Don't pass the private flock file to Android Binder.
global() { cmd settings --user 0 get global "$1" </dev/null 2>/dev/null; }
# Settings only change with a write to their file, which wakes the main loop.
readSettings() {
    [ "$SECONDS" -ge "$settingsAfter" ] || return 0
    gm=$(global transsion_game_mode) || gm=
    sw=$(global game_bypass_charging) || sw=
    settingsAfter=$((SECONDS+30))
}
# The game marker is a hint, not a lease. Even if focus.sh stalls, verify the
# exact process and foreground group independently on every owned request.
gameOn() { [ "$gm" = 1 ] || [ -s "$gameFile" ]; }
gameTop() {
    local id name pid process actual= seen at up rest
    read -r id name pid process < "$gameFile" || return 1
    case "$id" in 1[0-9][0-9][0-9][0-9]) ;; *) return 1 ;; esac
    case "$name" in ''|*[!a-zA-Z0-9_.]*) return 1 ;; esac
    case "$pid" in ''|*[!0-9]*|0|1) return 1 ;; esac
    case "$process" in "$name"|"$name":*) ;; *) return 1 ;; esac
    [ "$uid" = "$id" ] && [ "$pkg" = "$name" ] && [ -d "$groups/uid_$id/pid_$pid" ] &&
        IFS= read -r -d '' actual < "$proc/$pid/cmdline" && [ "$actual" = "$process" ] || return 1
    case "$(<"$proc/$pid/cpuset")" in
        /top-app)
            if [ -s "${gameFile%/*}/pulse" ] && read -r seen at < "${gameFile%/*}/pulse" &&
                [ "$pid" = "$seen" ] && read -r up rest < "$proc/uptime"; then
                case "$at" in ''|*[!0-9]*) ;; *)
                    [ "${up%%.*}" -ge "$at" ] && [ $((${up%%.*}-at)) -le 6 ] && return 0 ;;
                esac
            fi
            topSlow ;;
        /foreground) topSlow ;; # notification shade, only while still TOP
        *) return 1 ;;
    esac
}
top() {
    [ -n "$uid" ] || return 1
    if [ -s "$gameFile" ]; then gameTop; return; fi
    [ "$gm" = 1 ] || return 1
    topSlow
}
topSlow() { [ -n "$uid" ] && [ "$(timeout 1 cmd activity get-uid-state "$uid" </dev/null 2>/dev/null)" = '2 (TOP)' ]; }
findGame() {
    if [ -s "$gameFile" ]; then
        read -r uid pkg rest < "$gameFile" && gameTop
        return
    fi
    # Only the focused package on user 0, and only a game enabled in XArena.
    pkg=$(dumpsys -t 2 activity activities </dev/null | awk '
        /mFocusedApp=ActivityRecord.* u0 / && !found {
            sub(/^.* u0 /, ""); sub(/\/.*/, ""); print; found=1
        }')
    case "$pkg" in ''|*[!a-zA-Z0-9_.]*) return 1 ;; esac
    [ "$(global "game_space_$pkg")" = 1 ] || return 1
    uid=$(cmd package list packages -U --user 0 "$pkg" </dev/null |
        awk -v name="package:$pkg" '$1==name {sub(/^uid:/,"",$2); print $2}')
    case "$uid" in ''|*[!0-9]*) uid=; return 1 ;; esac
    top
}
safeInput() {
    reason="charger terlepas"; [ "$(<"$online")" = 1 ] || return 1
    reason="layar mati"; [ "$(<"$light")" -gt 0 ] || return 1
    reason="kondisi baterai"; [ "$(<"$bat/health")" = Good ] || return 1
    reason="baterai di bawah 20%"; [ "$(<"$bat/capacity")" -ge 20 ] || return 1
    reason="suhu baterai di luar syarat 15 sampai <45 °C"; [ "$(<"$bat/temp")" -ge 150 ] && [ "$(<"$bat/temp")" -lt 450 ] || return 1
    reason="tegangan adaptor turun di bawah 4,2 V"; [ "$(<"$chg/ADC_Charger_Voltage")" -ge 4200 ] || return 1
    reason="adaptor di bawah 18 W"; [ "$(<"$chg/adapter_capacity")" -ge 18 ] || return 1
    reason=
}
readCurrent() {
    # mksh accepts an empty string as zero in a numeric test.
    amps=$(<"$bat/current_now") || return 1
    case "${amps#-}" in ''|*[!0-9]*|???????????*) return 1 ;; esac
}
# Why a running bypass ended, for the WebUI. Then try again after a pause:
# one short dip must not leave the battery charging for the whole match.
pauseFor() {
    hold=$((SECONDS+$1))
    paused="$2 • coba lagi dalam $1 detik"
}
recordRelease() {
    local time
    time=$(date '+%d/%m %H:%M')
    echo "${time#* } • $1" > "$run/last_release"
    echo "$time $1 arus=$(<"$bat/current_now") adaptor=$(<"$chg/adapter_capacity") gate=$(<"$gate")" >> "$run/releases"
}

waitBypass() {
    status "Siaga: $1"
    if [ -n "$owner" ]; then
        release "$1" "${2:-S}" && reported=$state
    else
        once "$state" "${2:-I}"
    fi
}
engageFailed() {
    fails=$((fails+1))
    hold=$((SECONDS+60*fails))
    note "Gagal meminta bypass: $1. Coba lagi dalam $((60*fails)) detik." E
}
engage() {
    local choice amps
    readCurrent || { waitBypass "arus baterai tidak terbaca" E; return; }
    [ "$(<"$bat/status")" = Charging ] && [ "$amps" -gt 100000 ] ||
        { waitBypass "menunggu arus pengisian di atas 100 mA"; return; }
    findGame || { waitBypass "game di depan belum terverifikasi"; return; }
    panel=$(pidof com.transsion.smartpanel)
    case "$panel" in ''|*[!0-9]*) waitBypass "proses SmartPanel tidak terverifikasi" W; return ;; esac
    # Recheck the switch after the package lookup. No persistent property,
    # thermal control, current limit or Android setting is written here.
    enabled || return
    safeInput || { waitBypass "$reason"; return; }
    [ -s "$gameFile" ] || [ "$(global transsion_game_mode)" = 1 ] || { waitBypass "sesi game tidak terkonfirmasi"; return; }
    choice=$(global game_bypass_charging) || choice=
    case "$choice" in
        1) ;;
        0) settingsAfter=0; waitBypass "sakelar bypass XArena OFF"; return ;;
        *) settingsAfter=0; waitBypass "sakelar bypass XArena tidak terbaca" E; return ;;
    esac
    case "$(getprop "$vendorSwitch")" in
        0) ;;
        1) waitBypass "kontrol XOS aktif"; return ;;
        *) waitBypass "kontrol XOS tidak terbaca" E; return ;;
    esac
    [ "$(<"$gate")" = 0 ] || { waitBypass "driver belum siap menerima jeda"; return; }
    top || { waitBypass "game tidak lagi terkonfirmasi di depan"; return; }
    heartbeat || return
    # SmartPanel uses 110 for bypass, 0 to leave. The RS4 driver translates
    # 110 into a pause (readback 1); 40/60/80/100 have other meanings.
    printf '110\n' > "$gate" || { engageFailed "driver menolak perintah"; return; }
    owner=$(stamp)
    if ! ours; then
        engageFailed "$lost"
        # Only roll back a request we can still prove belongs to this worker.
        if ours; then release "Pembatalan permintaan yang gagal diverifikasi" W; else owner=; fi
        return
    fi
    fails=0
    reported=
    : > "$run/rescue"
    verifyAt=$((SECONDS+6))
    guard "$$" </dev/null >/dev/null 2>&1 &
    status "Jeda pengisian aktif: $pkg"
    note "XArena ON: driver menerima jeda (gate=1). Menunggu pemeriksaan arus."
    poll=2
}

reserveCheck() {
    local level
    [ -s "$reservePref" ] && [ "$(<"$reservePref")" = on ] || return 0
    [ "$SECONDS" -ge "$reserveAfter" ] && [ "$gm" = 0 ] && [ ! -s "$gameFile" ] || return 0
    reserveAfter=$((SECONDS+30))
    level=$(<"$bat/capacity")
    case "$level" in [1-9]|1[0-5]) ;; [0-9][0-9]|100) [ ! -e "$run/reserve" ] || rm -f "$run/reserve"; return 0 ;; *) return 0 ;; esac
    [ ! -e "$run/reserve" ] && [ "$(<"$online")" = 0 ] || return 0
    case "$(global low_power)" in
        1) : > "$run/reserve"; return 0 ;;
        0) ;;
        *) return 0 ;;
    esac
    [ ! -s "$gameFile" ] && [ "$(global transsion_game_mode)" = 0 ] && [ "$(<"$online")" = 0 ] || return 0
    : > "$run/reserve" || return 0
    if cmd power set-mode 1 </dev/null >/dev/null 2>&1 && [ "$(global low_power)" = 1 ]; then
        note "Otomasi: penghemat baterai aktif pada $level%." S
    else note "Otomasi: penghemat pada $level% belum terkonfirmasi. Periksa Kontrol." W; fi
}
evaluate() {
    local amps on
    poll=30
    # Also outside games: the panel can keep spinning while the phone charges.
    readSettings
    on=$(<"$online") || on=
    if [ "$on" = 1 ]; then panelCheck; chargeSample
    else chargeReset "charger terputus"; panelUnknown "charger terputus"; spinAt=; spinHigh=0; spinFixes=0; spinWarn=0; fi
    chargeRecovery "$on"
    if ! gameOn; then
        if [ "$gm" = 0 ]; then
            status "Siaga: menunggu game"
            release "Sesi game selesai" && reported=
        else
            waitBypass "status game XArena tidak terbaca" W
        fi
        hold=0; chargePublish; reserveCheck; restTask; selfHeal; healthAuto; return
    fi
    poll=5
    if [ "$sw" != 1 ]; then
        if [ "$sw" = 0 ]; then waitBypass "sakelar bypass XArena OFF"
        else waitBypass "sakelar bypass XArena tidak terbaca" E; fi
        hold=0; return
    fi
    poll=2
    case "$(<"$online")" in
        1) ;;
        0) waitBypass "charger tidak terhubung"; hold=0; return ;;
        *) waitBypass "status charger tidak terbaca" E; hold=0; return ;;
    esac
    if ! safeInput; then
        if [ -n "$owner" ] && [ "$(<"$light")" -gt 0 ]; then pauseFor 30 "$reason"; fi
        waitBypass "$reason"; return
    fi
    [ "$SECONDS" -ge "$hold" ] || {
        status "Bypass dicoba lagi sebentar lagi"
        release "Menunggu percobaan berikutnya"; return
    }
    if [ -z "$owner" ]; then
        case "$(<"$gate")" in
            0) engage ;;
            1) waitBypass "jeda sudah aktif di luar RS4 (gate=1)" ;;
            *) waitBypass "status driver tidak terbaca" E ;;
        esac
        return
    fi
    if ! ours; then
        status "Bypass dicoba lagi sebentar lagi"
        release changed; return
    fi
    top || { waitBypass "game tidak lagi terkonfirmasi di depan"; return; }
    panelAlive || { waitBypass "proses SmartPanel tidak lagi aktif" W; return; }
    # gate=1 confirms the driver's request, not the battery current. Use the
    # existing sample after settling. Report a recovery once, not every tick.
    if ! readCurrent; then
        if [ "$verifyAt" != -1 ]; then note "Jeda belum terverifikasi: arus baterai tidak terbaca (gate=1)." E; fi
        verifyAt=-1
        amps=0
    elif [ "$verifyAt" != 0 ] && [ "$SECONDS" -ge "$verifyAt" ]; then
        if [ "$amps" -le 100000 ]; then
            note "Jeda terverifikasi: gate=1, arus baterai $((amps/1000)) mA." S
            verifyAt=0
        elif [ "$verifyAt" != -1 ]; then
            note "Jeda belum terverifikasi: gate=1 tetapi arus masih masuk $((amps/1000)) mA." W
            verifyAt=-1
        fi
    fi
    # The battery may help out in heavy scenes: that is normal and much cooler
    # than charging. Only give up when the adapter clearly is not feeding us.
    if [ "$amps" -lt -1000000 ]; then
        [ "$drain" -gt 0 ] || drain=$SECONDS
    else
        drain=0
    fi
    if [ "$drain" -gt 0 ] && [ $((SECONDS-drain)) -ge 30 ]; then
        pauseFor 120 "daya adaptor tidak cukup"; release "daya adaptor tidak cukup"; return
    fi
    heartbeat || exit 1
}
finish() {
    release "Layanan bypass berhenti"
    panelUnknown "layanan berhenti"
    [ -z "$listener" ] || kill "$listener" 2>/dev/null || :
    rm -f "$run/pid"
}
