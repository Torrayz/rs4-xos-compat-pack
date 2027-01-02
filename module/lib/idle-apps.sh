# Shared by the one-shot manual cleanup and the game's delayed cleanup.
tb_mem=/proc/meminfo
tb_proc=/proc

free_mb() {
    local key size unit
    mb=0
    while read -r key size unit; do
        if [ "$key" = MemAvailable: ]; then mb=$((size/1024)); return; fi
    done < "$tb_mem"
}
# Apps on user 0 that are entirely unused: every process of the app's uid is
# cached (900 and up). A service, media, the previous screen, or a command
# still running inside a terminal app keeps the whole app.
idle_apps() {
    local pid uid name adj
    ps -A -o PID,UID | while read -r pid uid; do
        case "$uid" in 1[0-9][0-9][0-9][0-9]) ;; *) continue ;; esac
        read -r adj < "$tb_proc/$pid/oom_score_adj" || continue
        name=
        IFS= read -r -d '' name < "$tb_proc/$pid/cmdline"
        name=${name%%:*}
        # Plain commands count towards the uid but are not package names.
        case "$name" in *[!a-zA-Z0-9_.]*|'') name=- ;; *.*) ;; *) name=- ;; esac
        echo "$uid $adj $name"
    done 2>/dev/null | awk '
        !($1 in low) || $2<low[$1] {low[$1]=$2}
        $3!="-" {owner[$3]=$1}
        END {for (p in owner) if (low[owner[p]]>=900) print p}'
}

# Count accepted requests, not confirmed process deaths. Each caller chooses
# when to remeasure RAM; only the manual action may sleep.
request_idle_cleanup() {
    local app
    cl_count=0 cl_refused=0
    for app in $(idle_apps); do
        if cmd activity kill --user 0 "$app" </dev/null >/dev/null 2>&1; then
            cl_count=$((cl_count+1))
        else
            cl_refused=$((cl_refused+1))
        fi
    done
}
