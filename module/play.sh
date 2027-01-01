#!/system/bin/sh
# Sourced by focus.sh, its recovery guard and control.sh: what comes and goes
# with a game besides CPU and heat. Each change leaves a journal, so whoever ends
# the session can undo it, also after a crash. What Android forgets at a reboot
# is noted in RAM. What it remembers is noted on storage ("undo.*"), so that a
# phone that goes down in the middle of a game puts it back at the next start.
pl_run=/dev/rs4-ml-focus
pl_set=/data/adb/rs4-compat-settings
pl_proc=/proc
pl_net=/sys/class/net

# $1: file name, $2: default. The answer is in $pref.
pl_pref() {
    pref=$2
    if [ -s "$pl_set/$1" ]; then read -r pref < "$pl_set/$1"; fi
}

# The controller and the worker must agree even after a damaged settings file.
touch_choice() { case "$1" in auto|light|quick|max) return 0 ;; *) return 1 ;; esac; }
touch_pref() {
    pl_pref touch auto
    touch_choice "$pref" || pref=auto
}

# Android's resolution setting for one game, in percent. The answer is in $scale.
# It belongs to that package only: the screen itself is never resized.
mode_scale() {
    local line=$1 mode=$2
    case "$line" in *"Game Mode:$mode,"*) line=${line#*"Game Mode:$mode,"}; line=${line%%\]*} ;; *) return 1 ;; esac
    case "$line" in
        *Scaling:1.0,*|*Scaling:-1.0,*|*Scaling:0.0,*) scale=100 ;;
        *Scaling:0.[0-9]*) line=${line#*Scaling:0.}; line=${line%%,*}
            case "$line" in [3-9]) scale=${line}0 ;; [3-8][05]|90) scale=$line ;; *) return 1 ;; esac ;;
        *) return 1 ;;
    esac
}
game_scale() {
    local line modes=${2:-} mode
    scale=0 gameMode=unknown stored=0
    [ -n "$modes" ] || modes=$(cmd game list-modes "$1" </dev/null 2>/dev/null) || return 1
    case "$modes" in
        *'current mode: standard,'*) mode=1 ;;
        *'current mode: performance,'*) mode=2 ;;
        *'current mode: battery,'*) mode=3 ;;
        *'current mode: custom,'*) mode=4 ;;
        *) return 1 ;;
    esac
    gameMode=${modes#*current mode: }
    gameMode=${gameMode%%,*}
    line=$(cmd game list-configs "$1" </dev/null 2>/dev/null) || return 1
    case "$line" in
        *'Game Mode:4,'*) mode_scale "$line" 4 && stored=$scale ;;
        *'Modes: {'*|*'interventions:'*|*'No intervention'*) stored=100 ;;
        *) return 1 ;;
    esac
    scale=0
    if [ "$mode" = 1 ]; then scale=100; else mode_scale "$line" "$mode"; fi
}
# Wi-Fi wins whenever it is connected. The answer is in $net: wifi, data, none.
net_now() {
    net=none
    if [ "$(<"$pl_net/wlan0/operstate")" = up ]; then net=wifi; return 0; fi
    # The interface for calls over LTE has no IPv4 route, unlike mobile data.
    case "$(<"$pl_proc/net/route")" in *ccmni*) net=data ;; esac
    return 0
} 2>/dev/null
# A route change disqualifies the whole RTT summary. Sample at the boundaries
# and existing histogram reads, using only kernel files. Never save addresses.
route_sample() {
    local iface= line= path=
    [ "$st_route" != mixed ] || return 0
    if [ -r "$pl_proc/net/route" ]; then
        while read -r iface line; do
            case "$iface" in
                wlan0|ccmni[0-9]|ccmni[0-9][0-9]) ;;
                tun*|ppp*|wg*) path=mixed; break ;;
                *) continue ;;
            esac
            if [ -n "$path" ] && [ "$path" != "$iface" ]; then path=mixed; break; fi
            path=$iface
        done < "$pl_proc/net/route"
    fi
    if [ -z "$path" ] || { [ -n "$st_route" ] && [ "$path" != "$st_route" ]; }; then st_route=mixed
    else st_route=$path; fi
}
# Once on exit: the active INTERNET network must match the observed interface.
# Map its subscription inside awk, never the user's preferred data subscription.
internet_path() {
    local start=
    case "$1" in wlan0|ccmni[0-9]|ccmni[0-9][0-9]) ;; *) echo mixed; return ;; esac
    start=$(date -u -d "@$2" '+%Y-%m-%dT%H:%M:%S' 2>/dev/null) || return 0
    {
        [ "$1" = wlan0 ] || dumpsys -t 1 isub </dev/null 2>/dev/null
        dumpsys -t 1 connectivity </dev/null 2>/dev/null
    } | awk -v iface="$1" -v start="$start" '
        $1=="Logical" && $2=="SIM" && $3=="slot" && $4~/^[01]:$/ && $5~/^subId=[0-9]+$/ {
            split($5,a,"="); slot[a[2]]=$4+1
        }
        /Active default network:/ && $NF~/^[0-9]+$/ {active=$NF}
        /NetworkAgentInfo/ && /Transports:/ && match($0,/network\{[0-9]+\}/) {
            id=substr($0,RSTART+8,RLENGTH-9)
            if ($0 !~ /[ :&]INTERNET[& ]/ || $0 !~ /[ :&]NOT_VPN[& ]/ || $0 !~ /[ :&]VALIDATED[& ]/ ||
                $0 ~ /Transports: [A-Z_|& ]*VPN/ || $0 !~ ("InterfaceName: " iface "[ ,}]")) next
            if (!match($0,/created=[0-9-]+T[0-9:]+/)) next
            if (substr($0,RSTART+8,19)>start) {path[id]="mixed";next}
            if (iface=="wlan0" && /Transports: WIFI/) path[id]="wifi"
            else if (iface!="wlan0" && /Transports: CELLULAR/ && match($0,/SubscriptionIds: \{[0-9]+\}/)) {
                sid=substr($0,RSTART,RLENGTH); gsub(/[^0-9]/,"",sid)
                if (sid in slot) path[id]="sim" slot[sid]
            }
        }
        END {if (active in path) print path[active]}'
}

# Android's own switch for games and calls: no Wi-Fi power saving, no scans.
# Measured on this phone against the router, see docs/TEKNIS.md.
wifi_fast() {
    if [ "$1" = on ]; then
        [ ! -e "$pl_run/wifi" ] || return 0
        : > "$pl_run/wifi" || return 1
        cmd wifi force-low-latency-mode enabled </dev/null >/dev/null 2>&1 && return 0
        rm -f "$pl_run/wifi"
        return 1
    fi
    [ -e "$pl_run/wifi" ] || return 0
    cmd wifi force-low-latency-mode disabled </dev/null >/dev/null 2>&1 || return 1
    rm -f "$pl_run/wifi"
}

# Android's Data Saver: on metered networks, apps in the background wait until
# the game is over. The game itself is in front and keeps its connection. Never
# taken over when the user already has it on.
data_state() { cmd netpolicy get restrict-background </dev/null 2>/dev/null; }
data_first() {
    if [ "$1" = on ]; then
        [ ! -e "$pl_set/undo.data" ] || return 0
        case "$(data_state)" in *disabled*) ;; *) return 0 ;; esac
        mkdir -p "$pl_set" && : > "$pl_set/undo.data" || return 1
        cmd netpolicy set restrict-background true </dev/null >/dev/null 2>&1
        case "$(data_state)" in *enabled*) return 0 ;; *disabled*) rm -f "$pl_set/undo.data" ;; esac
        return 1
    fi
    [ -e "$pl_set/undo.data" ] || return 0
    case "$(data_state)" in
        *disabled*) ;;
        *enabled*)
            cmd netpolicy set restrict-background false </dev/null >/dev/null 2>&1
            case "$(data_state)" in *disabled*) ;; *) return 1 ;; esac ;;
        *) return 1 ;;
    esac
    rm -f "$pl_set/undo.data"
}

# Do not disturb, only while nobody else has switched it on. Calls and alarms
# follow the user's own priority rules.
quiet_zen() { cmd settings --user 0 get global zen_mode </dev/null 2>/dev/null; }
quiet_set() {
    if [ "$1" = on ]; then
        [ ! -e "$pl_set/undo.quiet" ] && [ "$(quiet_zen)" = 0 ] || return 0
        mkdir -p "$pl_set" && : > "$pl_set/undo.quiet" || return 1
        cmd notification set_dnd priority </dev/null >/dev/null 2>&1 && return 0
        rm -f "$pl_set/undo.quiet"
        return 1
    fi
    [ -e "$pl_set/undo.quiet" ] || return 0
    # 1: still our priority mode. Anything else was chosen by the user since.
    case "$(quiet_zen)" in
        0|2|3) ;;
        1) cmd notification set_dnd off </dev/null >/dev/null 2>&1
            case "$(quiet_zen)" in 0|2|3) ;; *) return 1 ;; esac ;;
        *) return 1 ;;
    esac
    rm -f "$pl_set/undo.quiet"
}

# The notification panel stays shut while playing. The flag is Android's own:
# system_server keeps it for the shell and forgets it at every reboot. Only the
# overlay asks for it, once it is ready to count the swipes that open the panel.
shade_flag() { cmd statusbar send-disable-flag "$1" </dev/null >/dev/null 2>&1; }
shade_shown() {
    case "$(dumpsys -t 2 window </dev/null 2>/dev/null | grep -m1 mCurrentFocus)" in
        *NotificationShade*|*StatusBar*|*ControlCenter*|*QuickSettings*) return 0 ;;
    esac
    return 1
}
shade_lock() {
    if [ "$1" = on ]; then
        [ -s "$pl_run/game" ] || return 1
        [ ! -e "$pl_run/shade" ] || return 0
        : > "$pl_run/shade" || return 1
        # Both files must still be there afterwards. If not, the game ended in
        # the meantime, and whoever ended it may have unlocked before us.
        if shade_flag statusbar-expansion && [ -s "$pl_run/game" ] && [ -e "$pl_run/shade" ]; then return 0; fi
        if shade_flag none; then rm -f "$pl_run/shade"; else : > "$pl_run/shade"; fi
        return 1
    fi
    [ -e "$pl_run/shade" ] || return 0
    shade_flag none || return 1
    rm -f "$pl_run/shade"
}
# $1: left for notifications, right for the control centre. The lock would close
# an open panel, so it comes back only after the user has closed it.
shade_open() {
    local count=0 what=expand-notifications
    [ "$1" != right ] || what=expand-settings
    shade_flag none || return 1
    cmd statusbar "$what" </dev/null >/dev/null 2>&1
    # The way in when it matters: make sure of it, and ask once more if need be.
    sleep 0.6
    shade_shown || cmd statusbar "$what" </dev/null >/dev/null 2>&1
    while [ -e "$pl_run/shade" ] && [ "$count" -lt 300 ]; do
        sleep 1
        count=$((count+1))
        shade_shown || { sleep 0.4; shade_shown || break; }
    done
    [ -e "$pl_run/shade" ] && [ -s "$pl_run/game" ] || return 0
    shade_flag statusbar-expansion
    # The game ended in between: whoever ended it must have the last word.
    if [ ! -e "$pl_run/shade" ] || [ ! -s "$pl_run/game" ]; then
        shade_flag none || { : > "$pl_run/shade"; : > "$pl_run/retry"; return 1; }
    fi
    return 0
}

# Written by the overlay while the screen is turned, see hud/src/.../Grip.java. The
# chip knows three positions; 0 is upright, which is where it starts.
grip_off() {
    [ -e "$pl_run/grip" ] || return 0
    { echo 0 > "$pl_proc/tp_rotate"; } 2>/dev/null || return 1
    rm -f "$pl_run/grip"
}

# The overlay: one small process that exists only while a game is in front. It
# reads kernel counters and draws a layer of its own. The game is not touched.
# $1: key in its settings file, $2: default. The answer is in $pref.
hud_pref() {
    local key val
    pref=$2
    [ -s "$pl_set/hud" ] || return 0
    while IFS='=' read -r key val; do
        [ "$key" != "$1" ] || pref=$val
    done < "$pl_set/hud"
}
# Also needed, without showing anything, to count the swipes of the lock and to
# follow the rotation of the screen for the touch chip.
hud_wanted() {
    hud_pref on 1
    [ "$pref" = 0 ] || return 0
    hud_pref lock 1
    [ "$pref" = 0 ] || return 0
    hud_pref grip 0
    [ "$pref" = 1 ]
}
hud_alive() {
    local name=
    [ -s "$pl_run/hud" ] && read -r hud_pid < "$pl_run/hud" || return 1
    case "$hud_pid" in ''|*[!0-9]*|0|1) return 1 ;; esac
    [ -r "$pl_proc/$hud_pid/cmdline" ] && IFS= read -r -d '' name < "$pl_proc/$hud_pid/cmdline" || return 1
    # It starts as taskset, becomes app_process and then names itself.
    case "$name" in rs4-hud|*app_process*|*taskset*) return 0 ;; esac
    return 1
}
# $1: game or demo, $2: pid or seconds, $3: title or package.
hud_start() {
    [ -s "$dir/hud.dex" ] || return 1
    hud_hide
    # Small cores only. The two big ones belong to the game.
    CLASSPATH=$dir/hud.dex taskset 3f /system/bin/app_process -Xmx32m "-Drs4.run=$pl_run" /system/bin --nice-name=rs4-hud \
        local.rs4.hud.Hud "$1" "$2" "$dir" "$pl_set" "$3" </dev/null >/dev/null 2>&1 &
    echo "$!" > "$pl_run/hud"
}
hud_hide() {
    if hud_alive; then kill "$hud_pid" 2>/dev/null; fi
    rm -f "$pl_run/hud"
}

# $1: pid of the game, $2: its package.
play_begin() {
    rm -f "$pl_run/ping"
    if hud_wanted; then hud_start game "$1" "$2" || rs_event W Gaming "Overlay gagal dimulai"; fi
    pl_pref wifi on
    if [ "$pref" = on ]; then wifi_fast on || rs_event W Gaming "Mode Wi-Fi latensi rendah gagal"; fi
    pl_pref quiet off
    if [ "$pref" = on ]; then quiet_set on || rs_event W Gaming "Mode jangan ganggu gagal"; fi
    pl_pref data off
    if [ "$pref" = on ]; then data_first on || rs_event W Gaming "Prioritas data gagal"; fi
    return 0
}
# Every twenty seconds: a lock without anyone who counts would shut the user out.
play_watch() {
    [ -e "$pl_run/shade" ] || [ -e "$pl_run/grip" ] || return 0
    if ! hud_alive; then
        if shade_lock off && grip_off; then rs_event W Gaming "Overlay berhenti. Kunci panel dan anti salah sentuh dilepas."
        else rs_event E Gaming "Overlay berhenti. Pemulihan panel atau sentuhan belum tuntas."; fi
    fi
    return 0
}
play_end() {
    hud_hide
    play_restore
}
play_restore() {
    local failed=
    shade_lock off || failed="panel"
    grip_off || failed="$failed sentuhan"
    wifi_fast off || failed="$failed Wi-Fi"
    quiet_set off || failed="$failed senyap"
    data_first off || failed="$failed data"
    if [ -n "$failed" ]; then
        if [ ! -s "$pl_run/retry" ] || [ "$(<"$pl_run/retry")" != "$failed" ]; then
            echo "$failed" > "$pl_run/retry"
            rs_event W Gaming "Pemulihan belum tuntas: $failed. Catatan disimpan untuk dicoba lagi."
        fi
        return 1
    elif [ -e "$pl_run/retry" ]; then
        rm -f "$pl_run/retry"
        rs_event S Gaming "Pemulihan setelan game selesai."
    fi
    return 0
}
