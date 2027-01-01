#!/system/bin/sh
# Run unprivileged in Termux. Any game must be recognised and helped, not only the
# ones known today: Unity, Unreal, an engine nobody has heard of, plain Android.
# Processes, FPSGO, settings and renice are fixtures.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-games.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
code=$(sed -e '/^# Separate open file description/,$d' -e "s|^dir=.*|dir=$PWD/module|" module/focus.sh)
eval "$code"
run=$tmp/run light=$tmp/light fpsgo=$tmp/render proc=$tmp/proc groups=$tmp/groups auto_pref=$tmp/auto tb_run=$tmp/run
mkdir -p "$run" "$proc" "$groups"; echo 500 > "$light"; : > "$run/owned"; : > "$tmp/asked"; : > "$tmp/did"
pl_set=$tmp/set; mkdir "$pl_set"
pl_run=$run; echo '100.50 0' > "$proc/uptime"
rs_log() { :; }; rs_event() { :; }
for f in cpu_update cpu_restore turbo_update voice_sync panel_cores play_watch latency_release gpu_floor thermal_restore shade_lock; do eval "$f() { :; }"; done
turbo_begin() { echo "begin $title" >> "$tmp/did"; }; turbo_stop() { :; }; session_pause() { echo "pause" >> "$tmp/did"; }
play_begin() { echo "play $1 $2" >> "$tmp/did"; }; play_end() { :; }
turbo_update() { request="$1:$2"; }; latency_release() { request=; }
mode=2 xarena=1 listed_in='com.mobile.legends' declared='com.new.racer com.studio.puzzle com.odd.engine com.mobile.legends' state='2 (TOP)' silent=
cmd() {
    echo "$*" >> "$tmp/asked"
    case "$*" in
        *'get global transsion_game_mode') echo "$xarena" ;;
        *'get secure transsion_game_function_mode') echo "$mode" ;;
        *'get global game_space_'*) case " $listed_in " in *" ${6#game_space_} "*) echo 1 ;; *) echo null ;; esac ;;
        'game list-modes '*) [ -z "$silent" ] || return 0; case " $declared " in *" $3 "*) echo "$3 current mode: standard, available game modes: [standard,custom]" ;; *) echo "Package $3 is not of game type" ;; esac ;;
        'activity get-uid-state '*) echo "$state" ;;
    esac
}
# thread PID TID NAME NICE TICKS
thr() { mkdir -p "$proc/$1/task/$2"; echo "$3" > "$proc/$1/task/$2/comm"; echo "$2 ($3) S 1 1 0 0 0 0 0 0 0 0 $5 0 0 0 20 $4 9 0 77$2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0" > "$proc/$1/task/$2/stat"; }
app() { mkdir -p "$proc/$1/task" "$groups/uid_$3/pid_$1"; printf '%s\0' "$2" > "$proc/$1/cmdline"; echo /top-app > "$proc/$1/cpuset"; printf 'Name:\tx\nUid:\t%s\t%s\n' "$3" "$3" > "$proc/$1/status"; }
gone() { rm -rf "${proc:?}/$1" "$groups"/uid_*/pid_"$1"; }
# FPSGO: TID TGID HWUI per surface.
draw() { { printf '\n  PID  NAME  TGID  TYPE  API  BufferID    FRAME_L ... (HWUI,UX)\n'; while [ "$#" -gt 0 ]; do echo "$1 x $2 0 1 0x5 0 0 0 0 0 0 0 ($3,0)"; shift 3; done; } > "$fpsgo"; }
nice() { sed 's/.*) //' "$proc/$1/task/$2/stat" | cut -d' ' -f17; }
renice() { local f=$(ls -d "$proc"/*/task/"$4"/stat) v; v=$(( $(sed 's/.*) //' "$f" | cut -d' ' -f17) + $2 )); awk -v v="$v" '{n=index($0, ") "); head=substr($0, 1, n+1); split(substr($0, n+2), a, " "); a[17]=v; for (i=1; i in a; i++) head=head (i>1 ? " " : "") a[i]; print head}' "$f" > "$tmp/x" && cat "$tmp/x" > "$f"; }
bad() { echo "GAGAL baris $1: '$2', harusnya '$3'"; cat "$run/status" "$run/owned"; exit 1; }
is() { [ "$1" = "$2" ] || bad "$3" "$1" "$2"; }
fresh() { restore; not_games=; : > "$tmp/did"; : > "$tmp/asked"; }
restore

# 1. Unity, listed in XArena, Performance: the busy UnityMain and its chain.
app 80 com.mobile.legends 10301; thr 80 80 obile.legends -10 900; thr 80 81 UnityMain 0 5; thr 80 82 UnityMain 0 4000; thr 80 83 UnityChoreograp 0 300; thr 80 84 UnityGfxDeviceW -2 3000; thr 80 85 Job.Worker 0 5000; thr 80 86 background 10 9000
draw 84 80 0 80 80 1; fresh; check
is "$active" 80 1; is "$(cat "$run/game")" '10301 com.mobile.legends 80 com.mobile.legends' 2; is "$(tr '\n' '|' < "$tmp/did")" 'begin com.mobile.legends|play 80 com.mobile.legends|' 3
is "$(nice 80 80) $(nice 80 81) $(nice 80 82) $(nice 80 83) $(nice 80 84) $(nice 80 85) $(nice 80 86)" '-12 0 -6 -10 -6 0 10' 4; is "$(cat "$run/last_mode")" Performa 5
is "$request" relaxed:150 touch1
for invalid in null '' 4 -1 '2 x'; do
    mode=$invalid; read_after=0; check
    is "$panel:$request:$(nice 80 80)" off::-10 "mode $invalid"
done
mode=3; read_after=0; check; is "$panel:$request" performance:relaxed:150 extreme
mode=2
read_after=$((SECONDS+60))
for pair in light:1050 quick:350 max:150 auto:150; do
    echo "${pair%:*}" > "$pl_set/touch"; check; is "$request" "relaxed:${pair#*:}" "$pair"
done
# Switching only the input level in a match must not switch thermal profiles,
# change rendering priority or start a second session.
level() {
    echo "$1" > "$pl_set/touch"; read_after=0; check
    is "$(nice 80 80) $(nice 80 83) $(nice 80 "$current_render") $request" "$2" "$3"
}
level light '-10 -4 -6 relaxed:1050' touch2
level quick '-11 -8 -6 relaxed:350' touch3
mode=1; level max '-12 -10 -6 lite:150' touch4
mode=0; level max '-10 0 -2 ' touch5
mode=2 xarena=0; level quick '-10 0 -2 ' touch6
xarena=1; level invalid '-12 -10 -6 relaxed:150' touch7
is "$(grep -c begin "$tmp/did")" 1 touch8
rm "$pl_set/touch"
# Balanced from the panel, then power saving, then back.
mode=1; read_after=0; check; is "$(nice 80 80) $(nice 80 82) $(nice 80 83) $(nice 80 84)" '-10 -6 -4 -6' 6; mode=0; read_after=0; check; is "$(nice 80 80) $(nice 80 82) $(nice 80 83) $(nice 80 84)" '-10 0 0 -2' 7
# XArena switched off: a listed game follows that as well.
mode=2 xarena=0; read_after=0; check; is "$(nice 80 82) $(cat "$run/last_mode")" '0 tidak aktif atau tidak terbaca' 8; xarena=1; read_after=0; check; is "$(nice 80 82)" -6 9
# A new surface after a video: followed, and still the same session.
thr 80 90 UnityGfxDeviceW -2 10; rm -r "$proc/80/task/84"; draw 90 80 0; check 2>/dev/null; is "$active $(nice 80 90) $(nice 80 82) $(grep -c begin "$tmp/did")" '80 -6 -6 1' 10
# Nothing is drawn for a moment, then again: priorities stay with the game.
draw; check; is "$active" 80 11; draw 90 80 0; check; is "$(nice 80 90)" -6 12
# The notification panel over the game: the session waits, its priorities stay.
echo /foreground > "$proc/80/cpuset"; draw; check; is "$active $delay $(nice 80 90) $(grep -c pause "$tmp/did")" '80 1 -6 0' 12b; [ -s "$run/game" ] || bad 12c '' game
echo /top-app > "$proc/80/cpuset"; draw 90 80 0; check; is "$active $(grep -c begin "$tmp/did")" '80 1' 12d
# Screen off ends the session, restores all four roles, and forgets the override.
level quick '-11 -8 -6 relaxed:350' touch9
echo 0 > "$light"; check; is "${active}${touch_us}$(nice 80 80) $(nice 80 82) $(nice 80 83) $(nice 80 90)" '-10 0 0 -2' touch10
is "$(grep -c pause "$tmp/did")" 1 touch10b
echo 500 > "$light"; check; is "$request $(nice 80 80)" 'relaxed:350 -11' touch11; rm "$pl_set/touch"
# The same group without being on top means that another app has taken over.
echo /foreground > "$proc/80/cpuset"; state='3 (FGS)'; draw; check; is "$active|$(grep -c pause "$tmp/did")" '|2' 12e; state='2 (TOP)'; echo /top-app > "$proc/80/cpuset"; draw 90 80 0; check; is "$active" 80 12f
# In the background: everything is back the way it was.
echo /background > "$proc/80/cpuset"; draw; check; is "$active|$(nice 80 80) $(nice 80 82) $(nice 80 83) $(nice 80 90)" '|-10 0 0 -2' 13; [ ! -e "$run/game" ] || bad 14 game ''; is "$(tail -n 1 "$tmp/did")" pause 15; gone 80

# 2. Installed today, unknown to XArena, Unreal: it follows the last mode by itself.
app 200 com.new.racer 10501; thr 200 200 m.new.racer -10 500; thr 200 201 GameThread 0 2500; thr 200 202 'RenderThread 1' 0 2200; thr 200 203 RHIThread 0 1800; thr 200 204 TaskGraph 0 4000; thr 200 205 Thread-9 0 100
draw 205 200 0; fresh; check; is "$(cat "$run/game")" '10501 com.new.racer 200 com.new.racer' 20; is "$(nice 200 200) $(nice 200 201) $(nice 200 202) $(nice 200 203) $(nice 200 204) $(nice 200 205)" '-12 -6 -6 -6 0 -6' 21
# It is not in XArena, so XArena being off means nothing here.
xarena=0 mode=1; read_after=0; check; is "$(nice 200 201) $(nice 200 200) $(cat "$run/last_mode")" '-6 -10 Seimbang' 22; xarena=1; gone 200; draw; check; is "$active" '' 23

# 3. An engine without familiar names: the three busiest threads, once they are known.
mode=2; app 300 com.odd.engine:game 10502; thr 300 300 dd.engine:game -10 100; thr 300 301 mygame.loop 0 1000; thr 300 302 mygame.draw 0 1000; thr 300 303 mygame.audio 0 1000; thr 300 304 mygame.net 0 1000; thr 300 305 mygame.phys 0 1000; thr 300 306 downloader 10 1000
draw 302 300 0; fresh; check; is "$(cat "$run/game")" '10502 com.odd.engine 300 com.odd.engine:game' 30; is "$(nice 300 301) $(nice 300 302)" '0 -6' 31
work() { thr 300 301 mygame.loop "$(nice 300 301)" "$1"; thr 300 303 mygame.audio "$(nice 300 303)" "$2"; thr 300 304 mygame.net "$(nice 300 304)" "$3"; thr 300 305 mygame.phys "$(nice 300 305)" "$4"; thr 300 306 downloader 10 9999; busy_at=$((SECONDS-5)) busy_next=$SECONDS; [ "$SECONDS" -gt 0 ] || { SECONDS=100; busy_at=95 busy_next=100; }; check; }
# Four of them are busy, the least busy one is left out.
work 1450 1080 1100 1300; is "$(nice 300 301) $(nice 300 303) $(nice 300 304) $(nice 300 305) $(nice 300 306) $(nice 300 302)" '-6 0 -6 -6 10 -6' 32
# Another part of the game does the work now: the old choice is given back.
work 1460 1090 1500 1310; is "$(nice 300 301) $(nice 300 303) $(nice 300 304) $(nice 300 305)" '0 0 -6 0' 33; gone 300; draw; check

# 4. A small game drawn with Android's own views.
app 400 com.studio.puzzle 10503; thr 400 400 studio.puzzle -10 100; thr 400 401 RenderThread -4 50; draw 401 400 1; fresh; check; is "$active $(nice 400 400) $(nice 400 401)" '400 -12 -6' 40
# Once it draws with OpenGL as well, that surface counts.
thr 400 402 GLThread 0 700; draw 401 400 1 402 400 0; check; is "$current_render $(nice 400 402) $(grep -c begin "$tmp/did")" '402 -6 1' 41; gone 400; draw; check

# 5. Not a game: asked once, then left alone until settings change.
app 500 com.chat.app 10504; thr 500 500 com.chat.app -10 9; thr 500 501 RenderThread -10 9; draw 501 500 1; fresh; check; check; check; is "$active|$(grep -c 'game list-modes' "$tmp/asked")|$(nice 500 500)" '|1|-10' 50
# No answer, as while an app is being updated, is not a no: it is asked again.
declared_now=$declared; declared=; app 510 com.new.racer 10501; thr 510 510 m.new.racer -10 9; thr 510 511 GameThread 0 900; draw 511 510 0; fresh; silent=1; check; is "$active|$not_games" '|' 50b; silent=; declared=$declared_now; check; is "$active" 510 50c; gone 510; draw; check
# A clear no is forgotten after a while.
app 500 com.chat.app 10504; thr 500 501 RenderThread -10 9; draw 501 500 1; : > "$tmp/asked"; check; check; is "$(grep -c 'game list-modes com.chat.app' "$tmp/asked")" 1 50d; forget=$SECONDS; check; is "$(grep -c 'game list-modes com.chat.app' "$tmp/asked")" 2 50e
# Services of the system and other users are not even asked about.
app 501 com.android.systemui 10200; app 502 com.other.user 110301; app 503 'x y;reboot' 10505; draw 1 501 1 2 502 0 3 503 0; echo 10x > "$proc/501/status"; : > "$tmp/asked"; check; is "$(grep -c other "$tmp/asked")" 0 51; gone 500; gone 501; gone 502; gone 503
# Only games of XArena, when the user wants it that way.
echo off > "$auto_pref"; app 600 com.new.racer 10501; thr 600 600 m.new.racer -10 9; thr 600 601 GameThread 0 900; draw 601 600 0; fresh; check; is "$active" '' 52; listed_in='com.new.racer'; not_games=; check; is "$active" 600 53; rm "$auto_pref"; gone 600; draw; check; listed_in=com.mobile.legends

# 6. Still loading, screen off, or not in front: wait.
app 700 com.new.racer 10501; thr 700 700 m.new.racer -10 9; thr 700 701 GameThread 0 39; draw 701 700 0; fresh; check; is "$active $delay" ' 1' 60; thr 700 701 GameThread 0 40; check; is "$active" 700 61; restore
echo 0 > "$light"; check; is "$active" '' 62; echo 500 > "$light"; state='4 (FGS)'; check; is "$active" '' 63; state='2 (TOP)'; check; is "$active" 700 64
# The guard only has the journals: it gives the priorities back too.
( renice() { return 1; }; release_threads; [ -s "$run/owned" ] && [ -e "$run/priority_retry" ] ) || bad rejected '' journal
( apps= want=; release_threads ) || bad retry '' restored
is "$(nice 700 700) $(nice 700 701)" '-10 0' retry
profile=stock; set_profile fast
( release_threads ); is "$(nice 700 700) $(nice 700 701)" '-10 0' 65
# A pid that was used again belongs to somebody else.
: > "$run/owned"; profile=stock; set_profile fast; is "$(nice 700 701)" -6 66; printf 'com.somebody.else\0' > "$proc/700/cmdline"; release_threads; is "$(nice 700 701)" -6 67
echo "Semua game OK"
