#!/system/bin/sh
# On demand or a weekly idle health check. Use allowlisted counters, never raw
# battery histories. No subscription identifiers leave this process.
export PATH=/system/bin
umask 077
case "$0" in */*) dir=${0%/*} ;; *) dir=. ;; esac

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

case "$1" in
    signal) signal_report ;;
    rest) rest_report ;;
    coach) exec /system/bin/sh "$dir/monitor.sh" gaming ;;
    health)
        # Fixture paths and clocks are only for unprivileged shell tests.
        if [ -n "${rs4_root:-}${rs4_now:-}" ] && [ "$(id -u)" = 0 ]; then exit 2; fi
        . "$dir/health/check.sh" || exit 1
        health_run "${2:-report}" ;;
    *) exit 2 ;;
esac
