#!/system/bin/sh
# On demand: su -c '/system/bin/sh -s' < panel/check.sh
# Read existing observations only. Never open a panel or toggle charging.
set -u
export PATH=/system/bin
[ "$(id -u)" = 0 ] || { echo "Jalankan dari root dengan /system/bin/sh."; exit 1; }
hist=/data/adb/rs4-compat-history
pref=/data/adb/rs4-compat-settings
run=/dev/rs4-xarena-bypass
bat=/sys/class/power_supply/battery
pid=$(pidof com.transsion.smartpanel)
case "$pid" in ''|*[!0-9]*) echo "PID SmartPanel belum teridentifikasi."; exit 1 ;; esac
echo "SmartPanel · PID $pid"

# Vector rotates its log folder on reboot. Match both Android UID and PID;
# other modules and old processes are not evidence of a successful hook.
{
    for f in /data/adb/lspd/log/modules_*.log; do
        [ ! -r "$f" ] || grep -F 'RS4Panel 1.2:' "$f"
    done
} | awk -v pid="$pid" '
    {
        # Five-digit PIDs can be adjacent to the UID separator in Vector.
        sub(/^\[ +[^ ]+ +/, "")
        if ($0 !~ ("^1000: *" pid ":")) next
        if (/siap, menunggu permintaan sensor/) ready=1
        if (/pembaca pcb_temp tidak dimulai/) skipped=1
        if (/sensor dilewati/) mismatch=1
        if (/Lite: /) {
            sub(/^.*Lite: /, "")
            if (!seen[$0]++) print "Lite: " $0
        }
    }
    END {
        if (mismatch) print "Vector: filter sensor belum terpasang, cek log Vector."
        else if (skipped) print "Vector: permintaan terdeteksi, pembaca pcb_temp dicegah."
        else if (ready) print "Vector: add-on dimuat, belum ada bukti permintaan sensor."
        else print "Vector: pemuatan add-on belum terkonfirmasi pada PID ini."
    }'
awk '/^Pss:/ {printf "PSS proses SmartPanel: %.1f MiB\n", $2/1024}' "/proc/$pid/smaps_rollup"
if [ -s "$run/status" ]; then echo "RS4: $(<"$run/status")"; fi
echo "Kabel=$(</sys/class/power_supply/charger/online) gate=$(</sys/devices/platform/charger/tran_aichg_disable_charger) arus=$(<"$bat/current_now") µA suhu=$(<"$bat/temp") × 0,1 °C"
cmd settings --user 0 list global </dev/null | awk -F= '
    $1=="smart_panel_status" && $2~/^[0-9]+$/ {
        printf "Sakelar panel=%d sosial=%d video=%d\n",$2%2,int($2/256)%2,int($2/4096)%2
    }
    $1~/^(transsion_transfer_switch|transsion_game_mode|game_bypass_charging)$/ && $2~/^[01]$/ {print $0}'
if [ ! -s /dev/rs4-ml-focus/game ]; then
    # The regular handle belongs to TranssApp, not SmartPanelSceneControl.
    dumpsys -t 2 activity service com.transsion.systemserver/com.transsion.server.smartpanel.FloatingWindowService </dev/null |
        awk '/^[ \t]*(smartPanelOn|shouldShow|hasFloatingView|isShowing|panelShowing|isHide)=(true|false)$/ && !seen[$1]++ {printf "%s ",$1}
             END {print ""}'
fi

# Session times are active play time; a return from another app may have
# compressed the timeline. Don't infer switch states from trace timestamps.
for trace in "$hist"/log/[0-9]*; do
    id=${trace##*/}
    case "$id" in ''|*[!0-9]*) continue ;; esac
    [ -s "$trace" ] && [ -s "$hist/$id" ] || continue
    awk -v id="$id" '
        FNR==NR {
            split($0,a,"|")
            if (a[1]=="M" && a[2]==id && a[3]=="com.mobile.legends") {
                game=1; mode=a[4]; mins=a[5]; stalls=a[16]>0 ? a[17] : "?"
            }
            if (a[1]=="D") cable=a[6]
            next
        }
        !game || /^---/ {exit}
        NF>=10 && $1~/^[0-9]+$/ && $3>0 {
            n++; fps+=$2; goal+=$3; busy+=($6>=90)
            if ($8~/^[0-9]+$/) {sum+=$8; high+=($8>=80); samples++}
        }
        END {
            if (!n) exit
            printf "MLBB %s · %s · %s menit · kabel %s%% · %.1f/%.1f FPS · ≥50 ms: %s · GPU ≥90%%: %d/%d\n",id,mode,mins,cable,fps/n,goal/n,stalls,busy,n
            if (samples && sum>0) printf "  Panel rata-rata %.1f%% satu inti · ≥80%%: %d/%d sampel\n",sum/samples,high,samples
            else print "  Panel: nol atau belum terukur"
        }' "$hist/$id" "$trace"
done
echo "Jurnal terakhir (waktu Unix ms, lintas sesi):"
cat "$pref/events.old" "$pref/events" 2>/dev/null | awk -F'|' '
    $3=="RS4XArenaBypass" && $4~/SmartPanel:|gate=|sakelar bypass XArena OFF/ ||
    $3=="Thermal" && $4~/TranUSF:/ {print $1,$4}' | tail -n 12
