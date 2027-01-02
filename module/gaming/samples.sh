# Shares in percent since the previous sample, from kernel counters only.
load_sample() {
    local x user nice sys idle wait irq soft steal rest total row up
    c_load=0
    p_load=0
    read -r x user nice sys idle wait irq soft steal rest < "$tb_proc/stat" || return 0
    total=$((user+nice+sys+idle+wait+irq+soft+steal))
    idle=$((idle+wait))
    if [ "$ld_total" -gt 0 ] && [ "$total" -gt "$ld_total" ]; then
        c_load=$((100-100*(idle-ld_idle)/(total-ld_total)))
    fi
    ld_total=$total
    ld_idle=$idle
    [ -n "$ld_panel" ] && [ -r "$tb_proc/$ld_panel/stat" ] || return 0
    row=$(<"$tb_proc/$ld_panel/stat")
    set -- ${row##*\) }
    row=$((${12}+${13}))
    read -r up rest < "$tb_proc/uptime"
    up=${up%%.*}
    # 100 ticks per second: percent of one core for the XArena panel.
    if [ "$ld_up" -gt 0 ] && [ "$up" -gt "$ld_up" ]; then p_load=$(((row-ld_row)/(up-ld_up))); fi
    ld_row=$row
    ld_up=$up
    return 0
}
# One line every five seconds in RAM. The first matching cause wins: a heat
# limit, a GPU at 90% busy or more, the panel taking half a core,
# then a full CPU. The rest is the game itself, menus, loading or network.
# SurfaceFlinger keeps a histogram of the time between shown frames. Reading
# it every 30 seconds catches short hitches that a five-second FPS hides.
frames_start() {
    : > "$tb_run/frametime"
    fr_from=$((st_dur+SECONDS-st_from))
    dumpsys SurfaceFlinger --timestats -clear -enable </dev/null >/dev/null 2>&1
    # The first call only stores the counters to compare with.
    rm -f "$tb_run/ctx.state"
    context_read 0 1 ''
}
frames_read() {
    [ -e "$tb_run/frametime" ] || return 0
    if [ -n "$st_route" ]; then route_sample; fi
    local app=$title now=$((st_dur+SECONDS-st_from)) line
    fr_next=$((SECONDS+30))
    # An exit in the same second as the last dump has no measurable span.
    [ "$now" -gt "$fr_from" ] || return 0
    line=$(dumpsys SurfaceFlinger --timestats -dump -maxlayers 8 </dev/null 2>/dev/null | awk -v app="$app" -v span="@$fr_from-$now" '
        /^layerName = / {on=index($0, app)}
        on && /^totalFrames = / {n=$3}
        on && /^present2present histogram/ {if ((getline line)>0 && n>best) {best=n; keep=line}}
        END {if (best>0) print span, keep}')
    [ -z "$line" ] || echo "$line" >> "$tb_run/frames"
    context_read "$fr_from" "$now" "${line#* }"
    fr_from=$now
    dumpsys SurfaceFlinger --timestats -clear </dev/null >/dev/null 2>&1
}
frames_stop() {
    [ -e "$tb_run/frametime" ] || return 0
    dumpsys SurfaceFlinger --timestats -disable -clear </dev/null >/dev/null 2>&1
    rm -f "$tb_run/frametime"
}
# "1% low" FPS and the number of frames that took 50 ms or longer.
frames_sum() {
    [ -s "$tb_run/frames" ] || { echo "0 0"; return; }
    awk '
        # The first word is the time span of the reading.
        {for (i=2; i<=NF; i++) {split($i, a, "ms="); c[a[1]+0]+=a[2]; total+=a[2]}}
        END {
            for (ms in c) if (ms+0>=50) slow+=c[ms]
            left=total/100; low=0
            # From the slowest frames down, until one percent is covered.
            for (ms=1000; ms>0 && total>0; ms--) if (c[ms]>0) {left-=c[ms]; if (left<=0) {low=int(1000/ms+.5); break}}
            print low+0, slow+0
        }' "$tb_run/frames"
}
# Each reading that had hitches: start-end:count, after the covered range.
frames_spans() {
    awk -v extra="${1:-}" -v peak="$st_peak" '
        {
            split(substr($1, 2), t, "-"); n=0; frames=0
            if ($1 !~ /^@[0-9]+-[0-9]+$/ || t[2]+0<=t[1]+0 || t[1]+0<last+0) invalid=1
            for (i=2; i<=NF; i++) {
                if ($i !~ /^[0-9]+ms=[0-9]+$/) {invalid=1; continue}
                split($i, a, "ms="); ms=a[1]+0; frames+=a[2]
                if (ms>=50) n+=a[2]
                if (ms>=100) severe+=a[2]
                if (ms*peak>2000) slow+=a[2]
            }
            total+=frames
            if (frames>0) covered+=t[2]-t[1]
            if (NR==1) first=t[1]
            last=t[2]
            if (n>0) list=list " " t[1] "-" t[2] ":" n
        }
        END {
            if (NR) print "H|" first "|" last "|" substr(list, 2)
            if (extra && !invalid && total && covered && peak) print "F|1|" covered "|" total "|" severe+0 "|" slow+0
        }' "$tb_run/frames"
}

# What the phone was doing during the last reading, from kernel counters: time
# spent waiting for RAM and storage, reclaim stalls, pages read back in, and
# the busiest other app. All in one awk, because the totals exceed 32 bits.
context_read() {
    local state=$tb_run/ctx.state sec=$(($2-$1)) own=
    [ "$sec" -gt 0 ] || return 0
    [ -e "$state" ] || : > "$state"
    if [ -s "$tb_run/game" ]; then read -r own rest < "$tb_run/game"; fi
    # An app group can vanish while awk reads: then skip this one reading.
    if awk -v state="$state" -v sec="$sec" -v span="$1-$2" -v own="$own" -v hist="$3" '
        FILENAME==state {old[$1]=$2; seen=1; next}
        FILENAME ~ /pressure\/memory$/ {if ($1=="some") {split($NF, a, "="); new["mem"]=a[2]}; next}
        FILENAME ~ /pressure\/io$/ {if ($1=="some") {split($NF, a, "="); new["io"]=a[2]}; next}
        FILENAME ~ /vmstat$/ {if ($1 ~ /^allocstall/) new["stall"]+=$2; else if ($1=="pswpin") new["swap"]=$2; next}
        FILENAME ~ /cpu.stat$/ {if ($1=="usage_usec") {split(FILENAME, a, "uid_"); split(a[2], b, "/"); new["u" b[1]]+=$2}; next}
        {sub(/^.*\) /, ""); new["fault"]=$10}
        END {
            n=split(hist, h, " ")
            for (i=1; i<=n; i++) {split(h[i], a, "ms="); if (a[1]+0>=50) hits+=a[2]}
            for (k in new) {
                d=new[k]-old[k]
                if (!(k in old) || d<0) d=0
                if (k ~ /^u/) {if (substr(k, 2)!=own && d>top) {top=d; who=substr(k, 2)}}
                else diff[k]=d
                print k, sprintf("%.0f", new[k]) > (state ".new")
            }
            if (seen) printf "%s %d %.1f %.1f %d %d %d %s %.0f\n", span, hits, diff["mem"]/sec/10000, diff["io"]/sec/10000,
                diff["stall"], diff["swap"], diff["fault"], (who=="" ? "-" : who), top/sec/10000
        }' "$state" "$tb_proc/pressure/memory" "$tb_proc/pressure/io" "$tb_proc/vmstat" "$tb_proc/$game/stat" \
        "$tb_groups"/uid_*/cpu.stat 2>/dev/null >> "$tb_run/ctx"; then
        mv -f "$state.new" "$state"
    else
        rm -f "$state" "$state.new"
    fi
    return 0
}
# Hitches grouped by the most likely reason. Estimates: one percent of the time
# waiting for RAM, three for storage, or an app using a quarter of a core.
context_sum() {
    local line who name= best overlap
    [ -s "$tb_run/ctx" ] || return 0
    line=$(awk '
        FILENAME==ARGV[1] {
            if ($3>0 && $2*10<$3*9) low[++n]=$1
            next
        }
        $2>0 {
            if ($3>=1) ram+=$2
            else if ($4>=3) io+=$2
            else if ($8~/^[0-9]+$/ && $9>=25) {
                bg+=$2; app[$8]+=$2
                split($1, span, "-")
                while (k<n && low[k+1]+0<span[1]+0) k++
                if (k<n && low[k+1]+0<span[2]+0) overlap[$8]++
            }
            else game+=$2
        }
        END {
            for (u in app) {
                if (app[u]>best) {best=app[u]; who=u}
                else if (app[u]==best) who=""
            }
            print ram+0 "|" io+0 "|" bg+0 "|" game+0 "|" who "|" best+0 "|" overlap[who]+0
        }' "$tb_run/trace" "$tb_run/ctx")
    overlap=${line##*'|'}; line=${line%'|'*}
    best=${line##*'|'}; line=${line%'|'*}
    who=${line##*'|'}
    if [ -n "$who" ]; then
        name=$(cmd package list packages --uid "$who" </dev/null 2>/dev/null) || name=
        # Android 17 appends " uid:NNNNN" even without -U. Strip only that
        # exact suffix; multiple package lines cannot be attributed safely.
        name=${name%" uid:$who"}
        name=${name#package:}
        case "$name" in *[!a-zA-Z0-9_.]*) name= ;; esac
    fi
    echo "S|${line%'|'*}|$name"
    if [ -n "$name" ] && [ "${1:-}" = full ]; then echo "A|1|$best|$overlap"; fi
}

# FPSGO puts dfps_ceiling after the thread table. Read both from the
# same snapshot, and never borrow a frame rate from another surface.
frame_sample() {
    local tid buf surface now goal rest ceiling
    s_fps=0 s_goal=0 s_ceiling=0
    while read -r tid buf surface now goal rest; do
        case "$tid" in
            dfps_ceiling:*)
                ceiling=${tid#*:}
                case "${ceiling:-$buf}" in ''|*[!0-9]*|????*) ;; *) s_ceiling=${ceiling:-$buf} ;; esac
                continue ;;
        esac
        [ "$tid" = "$current_render" ] && [ "$s_goal" = 0 ] || continue
        case "$now" in ''|*[!0-9]*|????*) continue ;; esac
        case "$goal" in ''|*[!0-9]*|????*) continue ;; esac
        [ "$now" -gt 0 ] && [ "$goal" -gt 0 ] || continue
        s_fps=$now s_goal=$goal
    done < "$tb_frames" || :
    [ "$s_goal" -gt 0 ] || return 0
    if [ "$st_prev" -ge 90 ] && [ "$s_goal" -le 60 ]; then
        s_drop=$st_prev st_drops=$((st_drops+1))
    fi
    st_prev=$s_goal
    [ "$s_goal" -le "$st_peak" ] || st_peak=$s_goal
}
