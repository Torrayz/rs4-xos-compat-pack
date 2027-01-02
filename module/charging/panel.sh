spinPid=
spinAt=
spinTicks=0
spinHigh=0
spinFixes=0
spinWarn=0
spinCheck=
spinBefore=0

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

panelAlive() {
    local app=
    IFS= read -r -d '' app < "$proc/$panel/cmdline"
    [ "$app" = com.transsion.smartpanel ]
}
