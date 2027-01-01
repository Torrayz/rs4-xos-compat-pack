#!/system/bin/sh
set -u
umask 077
export PATH=/system/bin
dir=${0%/*}
live=/data/adb/modules/rs4_compat_pack
run=/dev/rs4-xarena-bypass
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
spinPid=
spinAt=
spinTicks=0
spinHigh=0
spinFixes=0
spinWarn=0
spinCheck=
spinBefore=0
gm=
sw=
settingsAfter=0
restAfter=900
focusRun=/dev/rs4-ml-focus
widgetRun=/dev/rs4-widget
widgetPref=/data/adb/rs4-compat-settings/widget.sum
healthDir=/data/adb/rs4-compat-settings/health
gameFile=/dev/rs4-ml-focus/game
groups=/sys/fs/cgroup/apps
reservePref=/data/adb/rs4-compat-settings/reserve
reserveAfter=0
chargeAt=0
chargeLevel=
chargeNext=0
chargeCount=0
chargeWarn=0
chargeFollow=0
dvchg=/sys/class/power_supply/primary_dvchg
state=
reported=
verifyAt=0
poll=30
healNext=0
healFocus=0
healWidget=0
healthAfter=0
crOnline=
crPrev=
crBefore=
crSample=0
crCheck=0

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
# SmartPanel's own bypass manager polls tran-auto-test/pcb_temp whenever its
# switch is on and a fast charger is connected. RS4 has no such sensor, and
# the failed read is repeated without any delay: one whole CPU core, for as
# long as the charger stays in. Its broadcast receiver reads the global switch
# itself. Never toggle it: no way to distinguish our OFF from a concurrent tap.
panelLoad() {
    local now rest row ticks
    load=0
    read -r now rest < "$proc/uptime" || return 1
    now=${now%%.*}
    if [ -z "$spinPid" ] || [ ! -r "$proc/$spinPid/stat" ]; then
        spinPid=$(pidof com.transsion.smartpanel)
        case "$spinPid" in ''|*[!0-9]*) spinPid=; return 1 ;; esac
        spinAt=
        spinHigh=0
    fi
    row=$(<"$proc/$spinPid/stat") || return 1
    set -- ${row##*\) }
    [ "$#" -ge 13 ] || return 1
    ticks=$((${12}+${13}))
    if [ -n "$spinAt" ] && [ "$ticks" -lt "$spinTicks" ]; then
        panelUnknown "penghitung CPU berubah"
        spinAt=; spinHigh=0
    fi
    if [ -z "$spinAt" ]; then spinAt=$now; spinTicks=$ticks; return 1; fi
    [ $((now-spinAt)) -ge 6 ] || return 1
    # 100 ticks per second: percent of one core.
    load=$(((ticks-spinTicks)/(now-spinAt)))
    spinAt=$now
    spinTicks=$ticks
}
panelNote() {
    echo "$(date +%H:%M) • $1" > "$run/panel_fix"
    note "SmartPanel: $1" "$2"
}
panelUnknown() {
    [ -n "$spinCheck" ] || return 0
    spinCheck=
    panelNote "hasil belum terukur ($1), awal $spinBefore% satu inti." W
}
panelCheck() {
    local rc=0 choice
    if [ -n "$spinCheck" ] && [ ! -r "$proc/$spinCheck/stat" ]; then panelUnknown "proses berhenti"; fi
    panelLoad || return 0
    # A successful broadcast alone says nothing about actual CPU use. Reuse
    # the next normal sample of the same process, without a timer or poller.
    if [ -n "$spinCheck" ]; then
        if [ "$spinPid" != "$spinCheck" ]; then panelUnknown "proses berganti"
        elif [ "$load" -lt 60 ]; then panelNote "beban turun $spinBefore% → $load% satu inti." S
        else panelNote "beban masih tinggi, $spinBefore% → $load% satu inti." W; fi
        spinCheck=
    fi
    if [ "$load" -lt 60 ]; then
        [ "$spinWarn" = 0 ] || panelNote "beban kembali $load% satu inti." S
        spinHigh=0; spinWarn=0; return 0
    fi
    spinHigh=$((spinHigh+1))
    [ "$spinHigh" -ge 2 ] && [ "$spinFixes" -lt 5 ] || return 0
    [ "$spinWarn" != 1 ] || [ "$sw" != 1 ] || return 0
    choice=$(global game_bypass_charging) || choice=
    case "$choice" in
        1)
            [ "$spinWarn" = 1 ] || panelNote "beban $load% satu inti. Jika berlanjut, matikan bypass di XArena saat tidak diperlukan." W
            spinWarn=1; return 0 ;;
        0) [ "$spinWarn" = 1 ] || return 0 ;;
        *) [ "$spinHigh" != 2 ] || panelNote "sakelar XArena tidak terbaca. Perbaikan dilewati." E; return 0 ;;
    esac
    spinHigh=0
    spinFixes=$((spinFixes+1))
    spinWarn=0
    timeout 2 cmd activity broadcast --user 0 -a ACTION_BYPASS_CHANGER -p com.transsion.smartpanel </dev/null >/dev/null 2>&1 || rc=$?
    if [ "$rc" != 0 ]; then
        panelNote "sinyal berhenti gagal (kode $rc)." E
        return 0
    fi
    spinBefore=$load
    spinCheck=$spinPid
    panelNote "beban $load% satu inti. Sinyal OFF dikirim. Menunggu hasil." W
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
panelAlive() {
    local app=
    IFS= read -r -d '' app < "$proc/$panel/cmdline"
    [ "$app" = com.transsion.smartpanel ]
}
# Cool enough for maintenance and automatic checks.
coolNow() {
    local t=
    [ -r "$bat/temp" ] && IFS= read -r t < "$bat/temp" || return 1
    case "$t" in ''|*[!0-9]*) return 1 ;; esac
    [ "$t" -gt 0 ] && [ "$t" -lt 400 ]
}
# Once a day, while charging with the screen off, cool and with no game, let
# appcode.sh prepare apps that lost their compiled code. A separate process
# that ends by itself; it checks everything again, so this only decides when
# asking is worthwhile. A hot phone is skipped and checked again later.
restTask() {
    local t= now=
    [ "$SECONDS" -ge "$restAfter" ] && [ "$(<"$online")" = 1 ] && [ "$(<"$light")" = 0 ] || return 0
    [ "$gm" = 0 ] && [ ! -s "$gameFile" ] && [ -z "$owner" ] || return 0
    coolNow || return 0
    [ -f "$dir/appcode.sh" ] || return 0
    restAfter=$((SECONDS+1800))
    IFS= read -r t < "$bat/temp" || t=0
    now=$(date '+%d/%m %H:%M') || now=-
    printf '%s\n' "$now · siapkan aplikasi otomatis (baterai $((t/10)),$((t%10)) °C, dicas, layar mati)" > "$run/rest" 2>/dev/null
    /system/bin/sh "$dir/appcode.sh" auto </dev/null >/dev/null 2>&1 &
}
# Self-healing for the existing workers. Only while idle outside a game, with
# at most three attempts per worker per boot and ten minutes between attempts.
workerAlive() {
    local id= part=
    [ -r "$1/pid" ] && IFS= read -r id < "$1/pid" || return 1
    case "$id" in ''|*[!0-9]*|0|1) return 1 ;; esac
    [ -r "$proc/$id/cmdline" ] || return 1
    while IFS= read -r -d '' part; do
        [ "$part" != "$dir/$2" ] || return 0
    done < "$proc/$id/cmdline"
    return 1
}
selfHeal() {
    local gateNow= name= script= count= now=
    [ "$(<"$light")" = 0 ] && [ "$gm" = 0 ] && [ ! -s "$gameFile" ] && [ -z "$owner" ] || return 0
    [ -r "$gate" ] && IFS= read -r gateNow < "$gate" || return 0
    [ "$gateNow" = 0 ] || return 0
    [ "$SECONDS" -ge "$healNext" ] || return 0
    if ! workerAlive "$focusRun" focus.sh && [ "$healFocus" -lt 3 ] && [ -f "$dir/focus.sh" ]; then
        healFocus=$((healFocus+1)); count=$healFocus; name="Mesin gaming"; script=focus.sh
    elif ! workerAlive "$widgetRun" widget.sh && [ "$healWidget" -lt 3 ] && [ -f "$dir/widget.sh" ] && [ -s "$widgetPref" ]; then
        healWidget=$((healWidget+1)); count=$healWidget; name="Widget"; script=widget.sh
    else
        return 0
    fi
    healNext=$((SECONDS+600))
    now=$(date '+%d/%m %H:%M') || now=-
    printf '%s\n' "$now · $name dimulai ulang (percobaan $count/3)" > "$run/heal" 2>/dev/null
    note "Pemulihan pekerja: $name dimulai ulang (percobaan $count/3)" W
    if [ "$script" = widget.sh ]; then
        /system/bin/sh "$dir/$script" run </dev/null >/dev/null 2>&1 &
    else
        /system/bin/sh "$dir/$script" </dev/null >/dev/null 2>&1 &
    fi
    return 0
}
# Automatic weekly health summary. Only while charging with the screen off,
# cool, no game and no bypass request. The smart.sh side rechecks conditions
# and rate-limits persisted checks to once every seven days.
healthAuto() {
    local f= base= latest= now= age=
    [ "$SECONDS" -ge "$healthAfter" ] && [ "$(<"$online")" = 1 ] && [ "$(<"$light")" = 0 ] || return 0
    [ "$gm" = 0 ] && [ ! -s "$gameFile" ] && [ -z "$owner" ] || return 0
    [ -r "$gate" ] && [ "$(<"$gate")" = 0 ] || return 0
    [ -f "$dir/smart.sh" ] || return 0
    coolNow || return 0
    healthAfter=$((SECONDS+1800))
    # Do not start smart.sh while a recent summary is still fresh; it checks
    # the same seven-day limit after reading the files, this only saves a fork.
    for f in "$healthDir"/[0-9]*.txt; do
        [ -f "$f" ] || continue
        base=${f##*/}; base=${base%.txt}
        case "$base" in ''|*[!0-9]*) continue ;; esac
        latest=$base
    done
    if [ -n "$latest" ]; then
        now=$(date +%s 2>/dev/null) || now=0
        case "$now" in ''|*[!0-9]*) now=0 ;; esac
        age=$((now-latest))
        [ "$age" -ge 604800 ] || return 0
    fi
    /system/bin/sh "$dir/smart.sh" health auto </dev/null >/dev/null 2>&1 &
}
# Charging recovery: keep the last settled reading while charging, save it
# when the cable is unplugged, and compare it with the reading after the cable
# returns. Reading only; nothing is switched or requested from the charger.
chargeSnap() {
    local bcur= bvolt= temp= vbus= adc= mode= speed= thermal= gateNow=
    [ -r "$bat/current_now" ] && IFS= read -r bcur < "$bat/current_now"
    [ -r "$bat/voltage_now" ] && IFS= read -r bvolt < "$bat/voltage_now"
    [ -r "$bat/temp" ] && IFS= read -r temp < "$bat/temp"
    [ -r "$chg/ADC_Charger_Voltage" ] && IFS= read -r vbus < "$chg/ADC_Charger_Voltage"
    [ -r "$chg/ADC_Charging_Current" ] && IFS= read -r adc < "$chg/ADC_Charging_Current"
    [ -r "$chg/Charging_mode" ] && IFS= read -r mode < "$chg/Charging_mode"
    [ -r "$chg/chgspeed_ctl" ] && IFS= read -r speed < "$chg/chgspeed_ctl"
    [ -r "$chg/Thermal_throttle" ] && IFS= read -r thermal < "$chg/Thermal_throttle"
    [ -r "$gate" ] && IFS= read -r gateNow < "$gate"
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s' "${bcur:-?}" "${bvolt:-?}" "${temp:-?}" "${vbus:-?}" "${adc:-?}" \
        "${mode:-?}" "${speed:-?}" "${thermal:-?}" "${gateNow:-?}"
}
chargeRecovery() {
    local now= report= on=
    [ -r "$online" ] && IFS= read -r on < "$online" || on=
    case "$on" in 0|1) ;; *) return 0 ;; esac
    if [ "$crOnline" = 1 ] && [ "$on" = 0 ]; then
        if [ -n "$crPrev" ] && [ -d "$run" ]; then
            printf '%s\n' "$crPrev" > "$run/charge_before.tmp" 2>/dev/null &&
                mv -f "$run/charge_before.tmp" "$run/charge_before" 2>/dev/null
        fi
        crCheck=0 crBefore=
    elif [ "$crOnline" = 0 ] && [ "$on" = 1 ] && [ -s "$run/charge_before" ]; then
        crCheck=$((SECONDS+30))
    fi
    crOnline=$on
    if [ "$crCheck" -gt 0 ] && [ "$SECONDS" -ge "$crCheck" ]; then
        [ -n "$crBefore" ] || { [ -s "$run/charge_before" ] && IFS= read -r crBefore < "$run/charge_before"; }
        if [ -n "$crBefore" ]; then
            now=$(date '+%d/%m %H:%M') || now=-
            report=$(printf '%s\n%s\n' "$crBefore" "$(chargeSnap)" | awk -F'|' '
                function ma(x) { return (x ~ /^-?[0-9]+$/) ? int(x/1000) " mA" : "?" }
                function millivolt(x) { return (x ~ /^-?[0-9]+$/) ? int(x/1000) " mV" : "?" }
                function raw(x, unit) { return (x ~ /^-?[0-9]+$/) ? x unit : "?" }
                function temp(x) { return (x ~ /^[0-9]+$/) ? int(x/10) "," (x%10) " °C" : "?" }
                function diff(prev, cur, div, unit, d) {
                    if (prev !~ /^-?[0-9]+$/ || cur !~ /^-?[0-9]+$/) return "?"
                    d = int((cur - prev) / div)
                    return (d >= 0 ? "+" : "") d unit
                }
                {
                    for (i = 1; i <= 9; i++) a[NR, i] = $i
                }
                END {
                    text = "Sambung ulang: baterai " ma(a[1,1]) "→" ma(a[2,1]) " (" diff(a[1,1], a[2,1], 1000, " mA") ") · " \
                        millivolt(a[1,2]) "→" millivolt(a[2,2]) " · suhu " temp(a[1,3]) "→" temp(a[2,3]) " · adaptor " \
                        raw(a[1,5], " mA") "→" raw(a[2,5], " mA") " / " raw(a[1,4], " mV") "→" raw(a[2,4], " mV") " · jeda " \
                        a[1,9] "→" a[2,9] " · mode " a[1,6] "→" a[2,6]
                    if (a[1,7] != a[2,7] || a[1,8] != a[2,8])
                        text = text " · speed " a[1,7] "→" a[2,7] " thermal " a[1,8] "→" a[2,8]
                    if (a[2,1] ~ /^-?[0-9]+$/ && a[1,1] ~ /^-?[0-9]+$/ && a[2,1] + 100000 < a[1,1])
                        text = text " · arus baterai lebih rendah"
                    if (a[2,5] ~ /^[0-9]+$/ && a[1,5] ~ /^[0-9]+$/ && a[2,5] + 200 < a[1,5])
                        text = text " · arus adaptor lebih rendah"
                    if (a[2,9] == 1 && a[1,9] == 0)
                        text = text " · jeda pengisian aktif"
                    printf "%s", text
                }')
            if [ -n "$report" ]; then
                printf '%s\n' "$now · $report" > "$run/charge_recover.tmp" 2>/dev/null &&
                    mv -f "$run/charge_recover.tmp" "$run/charge_recover" 2>/dev/null
            fi
        fi
        crBefore= crCheck=0
        rm -f "$run/charge_before"
    fi
    if [ "$on" = 1 ] && { [ "$crSample" -le 0 ] || [ "$SECONDS" -ge "$crSample" ]; }; then
        crPrev=$(chargeSnap)
        crSample=$((SECONDS+30))
    fi
}
# Piggyback on existing wakes. No charging writes, no inference from one
# negative sample, and no stale alert after a disconnect or an XOS pause.
chargeReset() {
    if [ "$chargeWarn" = 1 ]; then
        rm -f "$run/charge_warn"
        note "Pemeriksaan daya selesai: $1." "${2:-I}"
    fi
    chargeWarn=0 chargeLevel= chargeNext=0 chargeCount=0
}
# Compare a verified drop with the first return of positive battery
# current, even across a brief unplug. The divider reading is raw, not
# total adapter current. No extra polling or commands to the charger.
chargeTrace() {
    local volts mode speed thermal div temp
    volts=$(<"$chg/ADC_Charger_Voltage") || volts=
    mode=$(<"$chg/Charging_mode") || mode=
    speed=$(<"$chg/chgspeed_ctl") || speed=
    thermal=$(<"$chg/Thermal_throttle") || thermal=
    div=$(<"$dvchg/current_now") || div=
    temp=$(<"$bat/temp") || temp=
    case "$temp" in ''|*[!0-9]*|????*) temp='?' ;; *) temp="$((temp/10)),$((temp%10))" ;; esac
    rs_event I RS4TranCharge "$1 · baterai $((amps/1000)) mA · suhu $temp °C · VBUS ${volts:-?} mV · mode=${mode:-?} · speed=${speed:-?} · thermal=${thermal:-?} · dvchg(raw)=${div:-?} · gate=0"
}
chargeSample() {
    local level amps msg limit
    if [ -n "$owner" ] || [ "$(<"$gate")" != 0 ]; then chargeReset "jeda pengisian"; return; fi
    [ "$SECONDS" -ge "$chargeNext" ] || return 0
    level=$(<"$bat/capacity")
    case "$level" in [0-9]|[0-9][0-9]|100) ;; *) chargeReset "level tidak terbaca"; return ;; esac
    if ! readCurrent; then chargeReset "arus tidak terbaca"; return; fi
    if [ "$amps" -gt 100000 ]; then
        if [ "$chargeFollow" -gt "$SECONDS" ]; then chargeTrace "Arus kembali masuk"; fi
        chargeFollow=0
        chargeReset "arus kembali masuk $((amps/1000)) mA" S
    elif [ "$amps" -ge -100000 ]; then chargeReset "arus mendekati nol"
    else
        if [ -z "$chargeLevel" ] || [ "$level" -gt "$chargeLevel" ]; then
            chargeReset "level meningkat"; chargeLevel=$level chargeAt=$SECONDS
        fi
        chargeCount=$((chargeCount+1))
        if [ "$chargeWarn" = 0 ] && [ "$chargeCount" -ge 3 ] && [ $((SECONDS-chargeAt)) -ge 60 ] && [ "$level" -lt "$chargeLevel" ]; then
            # XOS can cycle around its chosen limit with the driver open.
            # Only consult settings on a potential warning, never every tick.
            if [ "$chargeLevel" -ge 80 ] && [ "$(cmd settings --user 0 get system tran_settings_custom_charging_protection </dev/null)" = 1 ]; then
                limit=$(cmd settings --user 0 get system tran_settings_custom_charging_protection_level </dev/null)
                case "$limit" in 8[05]|9[05]|100)
                    if [ "$level" -ge $((limit-1)) ]; then
                        chargeReset "di sekitar batas pengisian"
                        chargeNext=$((SECONDS+30))
                        return
                    fi ;;
                esac
            fi
            msg="$chargeLevel% → $level% dalam $((SECONDS-chargeAt)) detik, arus $((amps/1000)) mA"
            echo "$msg" > "$run/charge_warn"
            note "Charger terhubung, jeda mati. $msg. Periksa beban, suhu dan kabel." W
            chargeWarn=1
            chargeTrace "Baterai turun"
            chargeFollow=$((SECONDS+300))
        fi
    fi
    chargeNext=$((SECONDS+30))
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
    local amps
    poll=30
    # Also outside games: the panel can keep spinning while the phone charges.
    readSettings
    if [ "$(<"$online")" = 1 ]; then panelCheck; chargeSample
    else chargeReset "charger terputus"; panelUnknown "charger terputus"; spinAt=; spinHigh=0; spinFixes=0; spinWarn=0; fi
    chargeRecovery
    if ! gameOn; then
        if [ "$gm" = 0 ]; then
            status "Siaga: menunggu game"
            release "Sesi game selesai" && reported=
        else
            waitBypass "status game XArena tidak terbaca" W
        fi
        hold=0; reserveCheck; restTask; selfHeal; healthAuto; return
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

enabled || exit 0
. "$dir/journal.sh" || exit 1
mkdir -p "$run" || exit 1
: >> "$run/lock" || exit 1
exec <"$run/lock" 2>/dev/null
flock -n 0 || exit 0
while [ "$(getprop sys.boot_completed)" != 1 ] || [ "$(getprop sys.user.0.ce_available)" != true ]; do
    enabled || exit 0
    sleep 4
done
compatible || { note "Perangkat, ROM, driver atau SmartPanel tidak dikenali" W; exit 0; }
# Housekeeping stays off the two big cores that the game needs.
taskset -p 0f "$$" >/dev/null 2>&1
# toybox renice adds to the current value, which differs per launcher.
set -- $(<"/proc/$$/stat")
renice -n $((5-(${19}))) -p "$$" >/dev/null 2>&1
trap finish EXIT
trap 'exit 0' HUP INT TERM
rm -f "$run/charge_warn"
printf '%s\n' "$$" > "$run/pid"
# Android writes settings atomically. Watch file names only and ask the
# settings service for the relevant keys. A timeout covers missed events.
# mksh drops a coprocess pipe after a timed-out read; keep a separate fd.
pipe=$run/events
rm -f "$pipe"
mkfifo "$pipe" || exit 1
inotifyd - "$settingsDir:wm" "$dir:nmd" </dev/null >"$pipe" &
listener=$!
exec 3<"$pipe"
rm -f "$pipe"
note "Siaga: sakelar bypass XArena"
while enabled; do
    evaluate
    untilTime=$((SECONDS+poll))
    while [ "$SECONDS" -lt "$untilTime" ]; do
        waitTime=$((untilTime-SECONDS))
        [ "$waitTime" -gt 0 ] || break
        read -u3 -r -t "$waitTime" events directory file || break
        case "$file" in settings_global.xml) settingsAfter=0; break ;; disable|remove) break ;; esac
    done
    kill -0 "$listener" 2>/dev/null || { note "Pemantau bypass berhenti" E; exit 1; }
done
