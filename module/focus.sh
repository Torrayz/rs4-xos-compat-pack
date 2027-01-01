#!/system/bin/sh
# The game worker. It notices any game that comes to the front, follows XArena's
# mode while the game draws, and puts everything back when it leaves. No game is
# special here: a game installed tomorrow is treated like the ones known today.
export PATH=/system/bin
umask 077
dir=${0%/*}
run=/dev/rs4-ml-focus
light=/sys/class/leds/lcd-backlight/brightness
fpsgo=/sys/kernel/fpsgo/common/render_info
proc=/proc
groups=/sys/fs/cgroup/apps
auto_pref=/data/adb/rs4-compat-settings/auto
active=
panel=
read_after=0
listener=
apps=
want=
label=
title=
listed=0
auto=on
sure=1
forget=0
not_games=
main=
choreo=
helpers=
best=0
busy_next=0
wanted=stock
touch=
touch_us=
retryAt=0
retryCount=0
. "$dir/journal.sh" || exit 1
. "$dir/cpu.sh" || exit 1
. "$dir/turbo.sh" || exit 1
. "$dir/play.sh" || exit 1

enabled() {
    [ -f "$dir/module.prop" ] && [ ! -e "$dir/disable" ] && [ ! -e "$dir/remove" ]
}
note() {
    echo "$*" > "$run/status"
    rs_log I RS4MLFocus "$*"
}
# $1 still is the process we took for the game: a pid can be used again.
is_game() {
    [ -n "$apps" ] && [ -d "$apps/pid_$1" ] && IFS= read -r -d '' process < "$proc/$1/cmdline" &&
        [ "$process" = "$want" ]
}
foreground() {
    is_game "$1" && [ "$(<"$proc/$1/cpuset")" = /top-app ] &&
        [ "$(<"$light")" -gt 0 ]
}

# The player looks at the notification panel. XOS takes the game out of the top
# group for that long, but it is still the app on top and comes straight back.
peeking() {
    is_game "$1" && [ "$(<"$proc/$1/cpuset")" = /foreground ] && [ "$(<"$light")" -gt 0 ] &&
        [ "$(cmd activity get-uid-state "${apps##*_}" </dev/null)" = '2 (TOP)' ]
}

# Read only the named process's threads. Strip comm first (it can contain
# spaces). Original stat fields 14,15,19,22,41: CPU ticks, nice, birth, policy.
thread() {
    row=$(<"$proc/$1/task/$2/stat") || return 1
    name=${row#*\(}
    name=${name%\)*}
    set -- ${row##*\) }
    [ "$#" -ge 39 ] && [ "${39}" = 0 ] || return 1
    ticks=$(( ${12} + ${13} ))
    ni=${17}
    birth=${20}
}
release_threads() {
    local pid tid born before after owner process actual pending=
    count=0
    profile=stock
    if [ -s "$run/owned" ]; then
        while read -r pid tid born before after owner process; do
            # New records carry their own identity, even after game has gone.
            owner=${owner:-${apps##*_}} process=${process:-$want}
            [ -n "$owner" ] && [ -n "$process" ] && [ -d "$groups/uid_$owner/pid_$pid" ] &&
                [ -d "$proc/$pid/task/$tid" ] || continue
            if IFS= read -r -d '' actual < "$proc/$pid/cmdline" && thread "$pid" "$tid"; then
                [ "$actual" = "$process" ] && [ "$birth" = "$born" ] && [ "$ni" = "$after" ] || continue
                renice -n "$((before - after))" -p "$tid"
                if thread "$pid" "$tid"; then
                    [ "$birth" = "$born" ] && [ "$ni" = "$after" ] || continue
                elif [ ! -d "$proc/$pid/task/$tid" ]; then continue; fi
            fi
            pending="${pending}$pid $tid $born $before $after $owner $process
"
        done < "$run/owned"
        if [ -n "$pending" ]; then
            printf '%s' "$pending" > "$run/owned.new" && mv -f "$run/owned.new" "$run/owned"
            [ -e "$run/priority_retry" ] || rs_event W Gaming "Prioritas thread belum pulih. Catatan disimpan untuk dicoba lagi."
            : > "$run/priority_retry"
            return 1
        fi
        if [ -e "$run/priority_retry" ]; then
            rm -f "$run/priority_retry"
            rs_event I Gaming "Tidak ada lagi prioritas thread yang perlu dipulihkan."
        fi
        : > "$run/owned"
    fi
    return 0
}
restore() {
    cpu_restore
    turbo_stop
    release_threads
    play_end
    if [ -n "$active" ]; then session_pause; fi
    rm -f "$run/game" "$run/busy" "$run/pulse"
    retryCount=0 retryAt=$((SECONDS+5))
    # The overlay may just have asked for the panel lock while it was closed.
    shade_lock off
    active=
    panel=
    wanted=stock
    touch=
    touch_us=
    read_after=0
    apps=
    want=
    note "Siaga: menunggu game"
}
boost() {
    thread "$game" "$1" && [ "$ni" -gt "$2" ] && [ "$ni" -le 0 ] || return
    # Only adjust the app's UI looper at its observed Android foreground nice.
    # Never promote it from the background or touch system_server input threads.
    [ "$1" != "$game" ] || [ "$ni" = -10 ] || return
    # Journal before changing anything. Android toybox renice takes a delta.
    echo "$game $1 $birth $ni $2 ${apps##*_} $want" >> "$run/owned" || return
    renice -n "$(($2 - ni))" -p "$1" || { rs_event W Gaming "Prioritas thread $1 ditolak"; return; }
    thread "$game" "$1" && [ "$ni" = "$2" ] && count=$((count+1))
}

# Which threads carry this game? FPSGO names the one that hands over frames. The
# others go by the names engines give them: Unity, Unreal, Godot, Cocos, SDL.
# A game of any other make is judged by who actually works, see busy_look.
roles() {
    local task unity=0
    main= choreo= helpers= best=0
    for task in "$proc/$game"/task/*; do
        case "$(<"$task/comm")" in
            UnityMain|GameThread|MainThread-UE*|SDLThread|GodotMain*)
                # Several can carry the name. Only the busy one runs the game.
                thread "$game" "${task##*/}" || continue
                [ -z "$main" ] || [ "$ticks" -gt "$best" ] || continue
                main=${task##*/}
                best=$ticks
                [ "$name" != UnityMain ] || unity=1 ;;
            UnityChoreograp*) choreo=${task##*/} ;;
            'RenderThread '*|RHIThread*|GLThread*|VkThread*) helpers="$helpers ${task##*/}" ;;
        esac
    done
    rm -f "$run/busy"
    busy_next=0
    # Unity: the main loop, the choreographer and FPSGO's thread are the chain.
    if [ "$unity" = 1 ]; then helpers=; elif [ -z "$main$helpers" ]; then busy_look; busy_next=$((SECONDS+5)); fi
    return 0
}
# An unknown engine: the CPU time of two looks shows its three busiest threads,
# if they use at least a seventh of a core. Looked at again every minute, since
# a lobby and a match can keep different threads busy.
busy_look() {
    local task list=
    for task in "$proc/$game"/task/*; do
        thread "$game" "${task##*/}" && [ "$ni" -le 0 ] && echo "${task##*/} $ticks"
    done > "$run/busy.new"
    if [ -s "$run/busy" ]; then
        list=$(awk -v span=$((SECONDS-busy_at)) '
            FNR==NR {was[$1]=$2; next}
            ($1 in was) && $2-was[$1]>=span*15 {print $2-was[$1], $1}' "$run/busy" "$run/busy.new" | sort -rn | head -n 3 | sed 's/.* //')
        list=$(echo $list)
        if [ "$list" != "$helpers" ]; then release_threads; helpers=$list; fi
    fi
    mv -f "$run/busy.new" "$run/busy"
    busy_at=$SECONDS
    return 0
}
set_profile() {
    [ "$profile" != "$1" ] || [ -e "$run/priority_retry" ] || return
    release_threads || return
    [ "$1" != stock ] && foreground "$game" || return
    [ -z "$main" ] || boost "$main" -6
    boost "$current_render" -6
    for task in $helpers; do boost "$task" -6; done
    case "$1" in
        fast)  [ -z "$choreo" ] || boost "$choreo" -10; boost "$game" -12 ;;
        quick) [ -z "$choreo" ] || boost "$choreo" -8; boost "$game" -11 ;;
        unity) [ -z "$choreo" ] || boost "$choreo" -4 ;;
    esac
    profile=$1
}

# Only the input end of the game's own chain and the existing CPU wake request.
# Auto keeps the original two XArena profiles. Neither request changes panel Hz.
touch_profile() {
    local target
    session_controls "$selected" "$touch"
    case "$selected:$touch" in
        eco:*|off:*) wanted=stock touch_us= ;;
        *:light|balanced:auto) wanted=unity touch_us=1050 ;;
        *:quick) wanted=quick touch_us=350 ;;
        *:max|performance:auto) wanted=fast touch_us=150 ;;
    esac
    set_profile "$wanted"
    target=${touch_us:+$touch_us µs}
    rs_event I Sentuhan "$title: $touch · $selected · target bangun CPU ${target:-bawaan}"
}

# XArena keeps the mode of the active game in Secure. The value outlives a game,
# so it also is the choice for a game that XArena does not know. A game that is
# listed in XArena follows it completely, also when XArena is switched off.
read_panel() {
    selected=off
    local value
    if [ "$listed" = 1 ]; then
        value=$(cmd settings --user 0 get global transsion_game_mode </dev/null) || return 0
        [ "$value" = 1 ] || return 0
    fi
    value=$(cmd settings --user 0 get secure transsion_game_function_mode </dev/null) || return 0
    case "$value" in
        0) selected=eco ;;
        1) selected=balanced ;;
        # This panel offers three modes. Its code also knows 3 (extreme).
        2|3) selected=performance ;;
    esac
}
sync_panel() {
    # Read only the small local preference on a render tick. No extra Binder
    # calls, watcher or timer when the WebUI changes the touch profile.
    touch_pref
    if [ "$SECONDS" -ge "$read_after" ]; then
        read_panel
        # Changes wake the main loop at once; this only covers a missed event.
        read_after=$((SECONDS+20))
        [ "$selected" != off ] || read_after=$((SECONDS+5))
        foreground "$active" || { restore; return; }
        if [ "$selected" != "$panel" ] && [ "$selected" != performance ]; then cpu_restore; fi
        if [ "$selected" != "$panel" ] || [ "$pref" != "$touch" ]; then
            touch=$pref
            touch_profile
        fi
        if [ "$selected" != "$panel" ]; then
            panel=$selected
            case "$panel" in
                off) label="tidak aktif atau tidak terbaca" ;;
                eco) label="Hemat Daya" ;;
                balanced) label="Seimbang" ;;
                performance) label="Performa" ;;
            esac
            echo "$label" > "$run/last_mode"
            turbo_stop stay
            tb_state=active
            tb_health=0
            tb_xos_due=0 tb_clear=-1 st_next=0 tb_good=0
            vc_until=$((SECONDS+65))
            note "$title: mode $label. Prioritas dinaikkan: $count thread."
        fi
        voice_sync "$selected"
        if [ "$selected" = performance ] && [ "$tb_state" = active ]; then panel_cores on; else panel_cores off; fi
        play_watch
    elif [ "$pref" != "$touch" ]; then
        touch=$pref
        selected=$panel
        touch_profile
    fi
    if [ "$1" = render ]; then
        if [ "$busy_next" -gt 0 ] && [ "$SECONDS" -ge "$busy_next" ]; then busy_look; busy_next=$((SECONDS+60)); fi
        # Released because the game changed its threads: raise the new ones.
        if [ "$profile" != "$wanted" ] || [ -e "$run/priority_retry" ]; then set_profile "$wanted"; fi
    fi
    # turbo_update checks both limiters before asking for either CPU or GPU.
    case "$panel:$1" in
        performance:render) turbo_update relaxed "$touch_us" ;;
        balanced:render) turbo_update lite "$touch_us" ;;
        *) pause_boost ;;
    esac
}
pause_boost() {
    # A different app may have changed the XOS limit during the pause.
    tb_xos_due=0 tb_clear=-1 st_next=0 tb_good=0
    [ "$cpu_state" != max ] || cpu_restore
    latency_release
    gpu_floor off
}
# The surface this game draws with OpenGL ES or Vulkan, else its Android view.
# Keep the current one while it lives, because some games draw several.
renderer() {
    local view=
    render=
    while read -r candidate tname tgid type api rest; do
        # Type 0, API 1: a normal app surface, not video or the camera.
        [ "$tgid" = "$game" ] && [ "$type" = 0 ] && [ "$api" = 1 ] || continue
        case "$candidate" in ''|*[!0-9]*) continue ;; esac
        case "$rest" in *'(1,'*) [ -n "$view" ] || view=$candidate; continue ;; esac
        if [ "$candidate" = "$current_render" ]; then render=$candidate; return 0; fi
        [ -n "$render" ] || render=$candidate
    done < "$fpsgo"
    [ -n "$render" ] || render=$view
    [ -n "$render" ]
}
# Is this package a game? Listed in XArena, or declared as one by its maker.
# Android is asked once per app. Only a clear no is remembered, until settings
# change or a quarter of an hour has passed: an app that is just being updated
# gets no answer at all, and must not be taken for something else ever after.
known_game() {
    auto=on
    if [ -s "$auto_pref" ]; then read -r auto < "$auto_pref"; fi
    listed=0
    sure=1
    if [ "$(cmd settings --user 0 get global "game_space_$1" </dev/null)" = 1 ]; then listed=1; return 0; fi
    [ "$auto" = on ] || return 1
    case "$(cmd game list-modes "$1" </dev/null 2>&1)" in
        *'available game modes'*) return 0 ;;
        *'not of game type'*) return 1 ;;
    esac
    sure=0
    return 1
}
# The kernel's FPSGO list names every app surface being drawn, so looking for a
# game costs a few file reads. Android is only asked about apps not seen before.
find_game() {
    local app oid key val more
    [ "$(<"$light")" -gt 0 ] || return
    delay=5
    if [ "$SECONDS" -ge "$forget" ]; then not_games=; forget=$((SECONDS+900)); fi
    while read -r candidate tname tgid type api rest; do
        [ "$type" = 0 ] && [ "$api" = 1 ] || continue
        case "$tgid" in ''|*[!0-9]*) continue ;; esac
        [ "$(<"$proc/$tgid/cpuset")" = /top-app ] || continue
        want=
        IFS= read -r -d '' want < "$proc/$tgid/cmdline"
        app=${want%%:*}
        case "$app" in ''|*[!a-zA-Z0-9_.]*) continue ;; *.*) ;; *) continue ;; esac
        case " $not_games " in *" $app "*) continue ;; esac
        oid=
        while read -r key val more; do
            if [ "$key" = Uid: ]; then oid=$val; break; fi
        done < "$proc/$tgid/status"
        case "$oid" in 1[0-9][0-9][0-9][0-9]) ;; *) continue ;; esac
        if ! known_game "$app"; then
            [ "$sure" = 0 ] || not_games="$not_games $app"
            continue
        fi
        apps=$groups/uid_$oid
        game=$tgid
        current_render=
        foreground "$game" && renderer &&
            [ "$(cmd activity get-uid-state "$oid" </dev/null)" = '2 (TOP)' ] || break
        delay=1
        roles
        # A main loop that has hardly run yet is still starting: wait for it.
        [ -z "$main" ] || [ "$best" -ge 40 ] || break
        title=$app
        active=$game
        current_render=$render
        read_after=0
        pulse
        echo "$oid $app $game $want" > "$run/game"
        turbo_begin
        sync_panel render
        # sync_panel ends the session itself when the game has just left.
        [ -z "$active" ] || play_begin "$game" "$title"
        return
    done < "$fpsgo"
    apps=
    want=
}
pulse() {
    local up rest
    read -r up rest < "$proc/uptime" && echo "$active ${up%%.*}" > "$run/pulse"
}
check() {
    delay=15
    if [ -n "$active" ]; then
        if foreground "$active"; then
            pulse
            delay=1
            if ! renderer; then
                sync_panel paused
                return
            fi
            if [ "$render" != "$current_render" ] || { [ -n "$main" ] && [ ! -d "$proc/$active/task/$main" ]; }; then
                # The same game with a new surface, after a video or a loading
                # screen for example. Follow it, the session goes on.
                release_threads
                current_render=$render
                roles
            fi
            sync_panel render
            return
        fi
        if peeking "$active"; then
            pulse
            # Nothing to hurry for meanwhile. The overlay and the lock stay.
            delay=1
            pause_boost
            return
        fi
        restore
    fi
    # A restore that was not confirmed keeps its journal. Try again here.
    [ ! -s "$tb_run/thermal" ] || thermal_restore
    if [ "$SECONDS" -ge "$retryAt" ] && [ "$retryCount" -lt 3 ]; then
        retryCount=$((retryCount+1))
        retryAt=$((SECONDS+retryCount*15))
        [ ! -s "$run/owned" ] || release_threads
        if [ -e "$pl_run/retry" ]; then play_restore; fi
        if [ -e "$run/gpu" ] || [ -e "$run/vm" ] || [ -e "$run/bg" ] || [ -e "$run/panel" ]; then turbo_stop; fi
        if [ -s "$run/policy0" ] || [ -s "$run/policy6" ]; then cpu_restore; fi
    fi
    find_game
}
finish() {
    restore
    [ -z "$listener" ] || kill "$listener" 2>/dev/null
    rm -f "$run/pid"
}
# Separate open file description: the guard can only enter after the main
# process and its in-flight priority/governor commands have released the lock.
if [ "$1" = --guard ]; then
    flock 0 || exit 1
    cpu_restore
    thermal_restore
    gpu_floor off
    frames_stop
    memory_reserve off
    background_cores off
    panel_cores off
    voice_restore
    play_end
    # The journal belongs to the game named here.
    if [ -s "$run/owned" ]; then
        if [ -s "$run/game" ]; then read -r uid app game want < "$run/game"; apps=$groups/uid_$uid; fi
        release_threads
    fi
    [ ! -s "$run/game" ] || rs_event W Gaming "Pekerja terhenti saat main. Pengaman menjalankan pemulihan."
    rm -f "$run/game" "$run/pulse"
    shade_lock off
    exit 0
fi
enabled && [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] && [ -r "$fpsgo" ] &&
    [ -r "$light" ] || exit 0
mkdir -p "$run" || exit 1
: >> "$run/lock" || exit 1
# Android mksh sets close-on-exec on descriptors >=3. Pass stdin to flock.
exec <"$run/lock"
flock -n 0 || exit 0
exec 2>/dev/null
while [ "$(getprop sys.boot_completed)" != 1 ]; do
    enabled || exit 0
    sleep 5
done
turbo_init
# Housekeeping stays off the two big cores that the game needs. Children,
# such as every Android command below, inherit both settings.
taskset -p 0f "$$" >/dev/null 2>&1
# toybox renice adds to the current value, which differs per launcher.
set -- $(<"/proc/$$/stat")
renice -n $((5-(${19}))) -p "$$" >/dev/null 2>&1
trap finish EXIT
trap 'exit 0' INT HUP TERM
echo "$$" > "$run/pid"
restore
/system/bin/sh "$dir/focus.sh" --guard <"$run/lock" >/dev/null &
guard=$!
# XArena writes global on game transitions and secure on mode changes. Watch names
# only; the timeout covers missed events. Use a separate fd because mksh
# drops its coprocess handle on a timed-out read.
pipe=$run/events
rm -f "$pipe"
mkfifo "$pipe" || exit 1
inotifyd - /data/system/users/0:wm "$dir:ndm" </dev/null >"$pipe" &
listener=$!
exec 3<"$pipe"
rm -f "$pipe"
while enabled; do
    check
    untilTime=$((SECONDS+delay))
    while [ "$SECONDS" -lt "$untilTime" ]; do
        left=$((untilTime-SECONDS))
        [ "$left" -gt 0 ] && read -u3 -r -t "$left" event folder file || break
        case "$file" in
            settings_global.xml) read_after=0; tb_xos_due=0; not_games=; break ;;
            settings_secure.xml) read_after=0; break ;;
            disable|remove) break ;;
        esac
    done
    kill -0 "$listener" 2>/dev/null || { rs_event E Gaming "Pemantau mode berhenti"; exit 1; }
done
