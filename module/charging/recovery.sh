chargeAt=0
chargeLevel=
chargeNext=0
chargeCount=0
chargeWarn=0
chargeFollow=0
dvchg=/sys/class/power_supply/primary_dvchg
crOnline=
crBefore=
crLast=0
crAfter=0
crExpire=0
crUnplug=0
crFirst=
crSecond=
crWindow=
crReport=
crPair=
crTime=
crDirty=0

# No command substitutions around functions in this path: mksh would fork.
# Compare median battery current from three settled samples on each side.
# Voltage, level, temperature, mode and driver pause are end-of-window facts.
chargeWindow() {
    local amps= v= t= pct= pause= mode= speed= thermal= key a b c x
    readCurrent && read -r v < "$chg/ADC_Charger_Voltage" &&
        read -r t < "$bat/temp" && read -r pct < "$bat/capacity" &&
        read -r pause < "$gate" && read -r thermal < "$chg/Thermal_throttle" &&
        read -r mode < "$chg/Charging_mode" && read -r speed < "$chg/chgspeed_ctl" || return 1
    case "$v" in ''|*[!0-9]*|??????*) return 1 ;; esac
    case "$t" in ''|*[!0-9]*|????*) return 1 ;; esac
    case "$pct" in [0-9]|[0-9][0-9]|100) ;; *) return 1 ;; esac
    case "${amps#-}" in ?????????*) return 1 ;; esac
    case "$pause" in 0|1) ;; *) return 1 ;; esac
    case "$mode" in ''|*[!A-Za-z0-9_.-]*|?????????????????*) return 1 ;; esac
    case "$speed" in [0-9]:[1-3]) ;; *) return 1 ;; esac
    case "$thermal" in ''|*[!0-9]*|????*) return 1 ;; esac
    [ "$v" -ge 4200 ] && [ "$v" -le 22000 ] && [ "$t" -gt 0 ] && [ "$t" -lt 700 ] || return 1
    key="$pause $thermal $mode/$speed"
    if [ "${crSecond#* }" != "$key" ]; then crFirst= crSecond= crWindow=; fi
    c=$((amps/1000))
    if [ -n "$crFirst" ]; then
        a=${crFirst%% *} b=${crSecond%% *}
        if [ "$a" -gt "$b" ]; then x=$a; a=$b; b=$x; fi
        [ "$c" -ge "$b" ] || b=$c
        [ "$a" -le "$b" ] || b=$a
        crWindow="$b $v $t $pct $key"
    fi
    crFirst=$crSecond crSecond="$((amps/1000)) $key"
}
chargeCompare() {
    local b v t pct g heat mode reason limit=100
    set -- $crPair
    b=$1 v=$2 t=$3 pct=$4 g=$5 heat=$6 mode=$7
    shift 7
    # Read the actual XOS limit only for a pending high-level comparison
    # outside gameplay. Fall back to its lowest possible cap if unknown.
    if [ "$pct" -ge 79 ] || [ "$4" -ge 79 ]; then
        case "$(cmd settings --user 0 get system tran_settings_custom_charging_protection </dev/null)" in
            0) ;;
            1) limit=$(cmd settings --user 0 get system tran_settings_custom_charging_protection_level </dev/null)
               case "$limit" in 8[05]|9[05]|100) ;; *) limit=80 ;; esac ;;
            *) limit=80 ;;
        esac
    fi
    if [ "$g" != 0 ] || [ "$5" != 0 ]; then reason="jeda driver, arus tidak dinilai"
    elif [ "$heat" != 0 ] || [ "$6" != 0 ]; then reason="pembatasan suhu charger, arus tidak dinilai"
    elif [ "$pct" -ge $((limit-1)) ] || [ "$4" -ge $((limit-1)) ]; then reason="dekat batas cas, arus tidak dinilai"
    elif [ "$mode" != "$7" ] || [ "$t" -ge 420 ] || [ "$3" -ge 420 ]; then reason="mode berubah atau baterai panas, arus tidak dinilai"
    elif [ "$b" -le 100 ] && [ "$1" -gt 100 ]; then reason="arus kembali masuk ke baterai"
    elif [ "$b" -gt 100 ] && [ "$1" -lt -100 ]; then reason="arus baterai berbalik; periksa beban dan suhu"
    else reason="perbandingan sesaat, beban HP bisa berbeda"; fi
    crReport="Sambung ulang · median 3 sampel baterai $b→$1 mA · VBUS $v→$2 mV · $((t/10)),$((t%10))→$(($3/10)),$(($3%10)) °C · $pct→$4% · mode $mode→$7 · jeda $g→$5 · $reason"
    crPair=
}
chargeRecovery() {
    local on=$1 up rest
    if [ "$on" = "$crOnline" ] && { [ "$on" != 1 ] || [ "$SECONDS" -lt "$crAfter" ]; }; then return 0; fi
    read -r up rest < "$proc/uptime" || up=
    up=${up%%.*}
    case "$up" in ''|*[!0-9]*|??????????*) crOnline= crBefore= crPair= crReport= crDirty=1; return 0 ;; esac
    if [ "$on" != "$crOnline" ]; then
        if [ "$on" = 0 ] && [ "$crOnline" = 1 ] && [ $((up-crLast)) -le 60 ]; then
            crUnplug=$up crBefore=$crWindow
        elif [ "$on" != 1 ] || [ "$crOnline" != 0 ] || [ $((up-crUnplug)) -gt 180 ]; then
            crBefore=
        fi
        crOnline=$on crLast=$up crFirst= crSecond= crWindow= crAfter=$((SECONDS+30)) crExpire=$((up+180))
        if [ "$on" != 1 ]; then crPair= crReport= crDirty=1; fi
        return 0
    fi
    [ "$on" = 1 ] && [ $((up-crLast)) -ge 30 ] || return 0
    if [ $((up-crLast)) -gt 60 ]; then crBefore= crFirst= crSecond= crWindow=; fi
    if [ "$up" -gt "$crExpire" ]; then crBefore=; fi
    crLast=$up crAfter=$((SECONDS+30))
    if ! chargeWindow; then crBefore= crFirst= crSecond= crWindow=; return 0; fi
    if [ -n "$crBefore" ] && [ -n "$crWindow" ]; then
        crPair="$crBefore $crWindow" crBefore= crDirty=1 crTime=${EPOCHREALTIME%%.*}
    fi
}
chargePublish() {
    [ "$crDirty" = 1 ] || return 0
    if [ -n "$crPair" ]; then chargeCompare; fi
    if [ -n "$crReport" ]; then
        printf '%s\n' "$(date -d "@$crTime" '+%d/%m %H:%M') · $crReport" > "$run/charge_recover.tmp" &&
            mv -f "$run/charge_recover.tmp" "$run/charge_recover" || return 0
    else rm -f "$run/charge_recover"; fi
    crDirty=0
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
