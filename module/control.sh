#!/system/bin/sh
# System controls for the WebUI and the overlay. Every value comes from a fixed
# list and is read back after it was written. What Android does not remember by
# itself is saved here and set again after a reboot.
# Usage: control.sh status | set NAME VALUE | games | scale PACKAGE PERCENT
#        play [mode|bypass|quiet|wifi|data|lock|clean VALUE] | hud [on|off|set KEY VALUE|demo|stop|reset]
#        shade on|off|open SIDE | do clean|cache|trim|prepare | stop PACKAGE | power HOW | boot
ct_vm=/proc/sys/vm/swappiness
ct_io=/sys/block/sdc/queue/scheduler
ct_online=/sys/class/power_supply/charger/online

ct_fail() { rs_event E Kontrol "$*"; echo "$*"; exit 1; }
ct_save() {
    mkdir -p "$pl_set" && printf '%s\n' "$2" > "$pl_set/$1.new" && mv -f "$pl_set/$1.new" "$pl_set/$1" && return 0
    rm -f "$pl_set/$1.new"
    return 1
}
ct_get() { cmd settings --user 0 get "$1" "$2" </dev/null 2>/dev/null; }
ct_put() {
    cmd settings --user 0 put "$1" "$2" "$3" </dev/null >/dev/null 2>&1
    [ "$(ct_get "$1" "$2")" = "$3" ]
}
ct_switch() { case "$1" in on|off) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac; }
# A plain package name, nothing a shell or an option parser could misread.
ct_name() { case "$1" in ''|[!a-zA-Z]*|*[!a-zA-Z0-9_.]*) return 1 ;; *.*) return 0 ;; esac; return 1; }

# ---- settings

# Saturation through SurfaceFlinger. The display hardware applies it, so the
# picture still reaches the screen without the GPU.
ct_color() {
    case "$1" in 0) set -- 0.00 ;; 1[0-9][0-9]) set -- "1.${1#1}" ;; *) return 1 ;; esac
    case "$(service call SurfaceFlinger 1022 f "$1" </dev/null 2>/dev/null)" in Result:*) return 0 ;; esac
    return 1
}
ct_swap() { echo "$1" > "$ct_vm" && [ "$(<"$ct_vm")" = "$1" ]; }
ct_sched() {
    case " $(<"$ct_io") " in *" $1 "*|*"[$1]"*) ;; *) return 1 ;; esac
    echo "$1" > "$ct_io"
    case "$(<"$ct_io")" in *"[$1]"*) return 0 ;; esac
    return 1
}
# "name host" for the choices that need a server.
ct_dns_host() {
    case "$1" in
        adguard) echo dns.adguard-dns.com ;;
        cloudflare) echo one.one.one.one ;;
        google) echo dns.google ;;
        *) return 1 ;;
    esac
}
ct_dns() {
    local host
    case "$1" in
        auto) ct_put global private_dns_mode opportunistic ;;
        off) ct_put global private_dns_mode off ;;
        *)
            host=$(ct_dns_host "$1") || return 1
            # A server that cannot be reached would cut off the whole phone.
            nc -w 4 -q 1 "$host" 853 </dev/null >/dev/null 2>&1 || ct_fail "Server DNS tidak terjangkau dari jaringan ini. Tidak ada yang diubah."
            ct_put global private_dns_specifier "$host" && ct_put global private_dns_mode hostname ;;
    esac
}

ct_set() {
    local key done=0
    case "$1" in
        refresh)
            case "$2" in 10000|60|90|120) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
            # XOS watches this value and moves the limits of the display itself.
            ct_put system tran_refresh_mode "$2" && done=1
            if [ "$2" = 10000 ]; then say="Refresh rate otomatis"; else say="Layar $2 Hz"; fi ;;
        color)
            case "$2" in 0|100|112|125|140) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
            if ct_color "$2" && ct_save color "$2"; then done=1; fi
            say="Warna layar diterapkan" ;;
        anim)
            case "$2" in 0|0.5|0.75|1) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
            done=1
            for key in window_animation_scale transition_animation_scale animator_duration_scale; do
                ct_put global "$key" "$2" || done=0
            done
            if [ "$2" = 0 ]; then say="Animasi dimatikan"; else say="Animasi ${2/./,}x"; fi ;;
        dark)
            ct_switch "$2"
            if [ "$2" = on ]; then key=yes; else key=no; fi
            case "$(cmd uimode night "$key" </dev/null 2>/dev/null)" in *": $key"*) done=1 ;; esac
            if [ "$2" = on ]; then say="Mode gelap menyala"; else say="Mode gelap mati"; fi ;;
        saver)
            ct_switch "$2"
            if [ "$2" = on ]; then key=1; else key=0; fi
            [ "$key$(<"$ct_online")" != 11 ] || ct_fail "Penghemat baterai baru bisa menyala setelah charger dicabut."
            cmd power set-mode "$key" </dev/null >/dev/null 2>&1
            [ "$(ct_get global low_power)" != "$key" ] || done=1
            if [ "$2" = on ]; then say="Penghemat baterai menyala"; else say="Penghemat baterai mati"; fi ;;
        quiet)
            ct_switch "$2"
            if [ "$2" = on ]; then key=priority; else key=off; fi
            cmd notification set_dnd "$key" </dev/null >/dev/null 2>&1
            # A choice made here is the user's own: the end of a game keeps it.
            rm -f "$pl_set/undo.quiet"
            case "$2$(ct_get global zen_mode)" in on[1-3]|off0) done=1 ;; esac
            if [ "$2" = on ]; then say="Jangan ganggu menyala"; else say="Jangan ganggu mati"; fi ;;
        scan)
            ct_switch "$2"
            if [ "$2" = on ]; then key=enabled; else key=disabled; fi
            cmd wifi set-scan-always-available "$key" </dev/null >/dev/null 2>&1
            case "$2$(ct_get global wifi_scan_always_enabled)" in on1|off0) done=1 ;; esac
            if [ "$2" = on ]; then say="Pemindaian latar menyala"; else say="Wi-Fi tidak lagi memindai saat dimatikan"; fi ;;
        bypass)
            ct_switch "$2"
            if [ "$2" = on ]; then key=1; else key=0; fi
            ct_put global game_bypass_charging "$key" && done=1
            if [ "$2" = on ]; then say="Bypass aktif saat main dan dicas"; else say="Bypass dimatikan"; fi ;;
        dns)
            case "$2" in auto|off|adguard|cloudflare|google) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
            ct_dns "$2" && done=1
            say="DNS pribadi diterapkan" ;;
        swap)
            case "$2" in 60|100|160) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
            if ct_swap "$2" && ct_save swap "$2"; then done=1; fi
            say="Pemakaian ZRAM diterapkan" ;;
        io)
            case "$2" in ''|*[!a-z0-9-]*) ct_fail "Pilihan tidak dikenal." ;; esac
            if ct_sched "$2" && ct_save io "$2"; then done=1; fi
            say="Penjadwal $2 aktif" ;;
        fastwifi|silent|firstdata)
            # Preferences for the next game; a running one follows at once.
            ct_switch "$2"
            case "$1" in fastwifi) key=wifi ;; silent) key=quiet ;; *) key=data ;; esac
            ct_save "$key" "$2" && done=1
            if [ -s "$pl_run/game" ]; then
                case "$key" in wifi) wifi_fast "$2" ;; quiet) quiet_set "$2" ;; *) data_first "$2" ;; esac
            fi
            if [ "$2" = on ]; then say="Berlaku otomatis tiap main"; else say="Tidak lagi diatur saat main"; fi ;;
        lock)
            ct_switch "$2"
            if [ "$2" = on ]; then key=1; else key=0; fi
            if ct_hud_save lock "$key"; then done=1; ct_hud_follow; fi
            if [ "$2" = on ]; then say="Panel notifikasi terkunci saat main"; else say="Panel notifikasi terbuka seperti biasa"; fi ;;
        touch)
            touch_choice "$2" || ct_fail "Pilihan tidak dikenal."
            if ct_save touch "$2"; then touch_pref; [ "$pref" != "$2" ] || done=1; fi
            say="Respons sentuhan disimpan untuk mode Seimbang dan Performa" ;;
        grip)
            ct_switch "$2"
            [ -e "$pl_proc/tp_rotate" ] || ct_fail "Layar HP ini tidak punya fitur itu."
            if [ "$2" = on ]; then key=1; else key=0; fi
            if ct_hud_save grip "$key"; then done=1; ct_hud_follow; fi
            if [ "$2" = on ]; then say="Telapak di sisi layar diabaikan"; else say="Sentuhan kembali seperti bawaan"; fi ;;
        *) ct_fail "Kontrol tidak dikenal." ;;
    esac
    [ "$done" = 1 ] || ct_fail "Belum berhasil diterapkan. Sistem menolak perubahan ini."
    rs_log I RS4Control "$1: $2"
    echo "$say"
}

ct_status() {
    local now
    cmd settings --user 0 list global </dev/null 2>/dev/null | awk -F= '
        {v[$1]=$2}
        function onoff(x) {return x+0 ? "on" : "off"}
        END {
            a=v["window_animation_scale"]; if (a=="" || a=="null") a=1
            print "Animasi: " (a+0)
            print "Hemat: " onoff(v["low_power"])
            print "Senyap: " onoff(v["zen_mode"])
            print "Pindai: " onoff(v["wifi_scan_always_enabled"])
            print "Bypass: " onoff(v["game_bypass_charging"])
            m=v["private_dns_mode"]; h=v["private_dns_specifier"]
            if (m=="off") d="off"
            else if (m!="hostname") d="auto"
            else if (h ~ /adguard/) d="adguard"
            else if (h ~ /one\.one\.one\.one|cloudflare/) d="cloudflare"
            else if (h=="dns.google") d="google"
            else d="lain"
            print "DNS: " d
        }'
    echo "Layar: $(ct_get system tran_refresh_mode)"
    case "$(cmd uimode night </dev/null 2>/dev/null)" in *yes*) echo "Gelap: on" ;; *) echo "Gelap: off" ;; esac
    pl_pref color 100; echo "Warna: $pref"
    echo "Swap: $(<"$ct_vm")"
    now=$(<"$ct_io")
    echo "Penjadwal pilihan: ${now//[\[\]]/}"
    now=${now#*\[}; echo "Penjadwal: ${now%%\]*}"
    pl_pref wifi on; echo "Wi-Fi main: $pref"
    pl_pref quiet off; echo "Senyap main: $pref"
    pl_pref data off; echo "Data main: $pref"
    touch_pref; echo "Respons sentuhan: $pref"
    hud_pref lock 1; if [ "$pref" = 0 ]; then echo "Kunci panel: off"; else echo "Kunci panel: on"; fi
    if [ ! -e "$pl_proc/tp_rotate" ]; then echo "Anti salah sentuh: none"
    else hud_pref grip 0; if [ "$pref" = 1 ]; then echo "Anti salah sentuh: on"; else echo "Anti salah sentuh: off"; fi; fi
    hud_pref on 1; if [ "$pref" = 0 ]; then echo "Overlay: off"; else echo "Overlay: on"; fi
    [ ! -s "$pl_set/hud" ] || sed -n 's/^color=/Overlay warna: /p' "$pl_set/hud"
    return 0
}

# ---- overlay

ct_hud_save() {
    mkdir -p "$pl_set" || return 1
    { [ ! -s "$pl_set/hud" ] || grep -v "^$1=" "$pl_set/hud"; echo "$1=$2"; } > "$pl_set/hud.new" &&
        mv -f "$pl_set/hud.new" "$pl_set/hud" && return 0
    rm -f "$pl_set/hud.new"
    return 1
}
# A running game follows at once. The overlay reads its settings by itself every
# second, so it only has to be started here, or closed when nobody needs it.
ct_hud_follow() {
    local uid name pid rest
    [ -s "$pl_run/game" ] || return 0
    if ! hud_wanted; then
        hud_hide
        shade_lock off
        grip_off
    elif ! hud_alive; then
        read -r uid name pid rest < "$pl_run/game"
        hud_start game "$pid" "$name"
    fi
}
ct_range() { case "$1" in ''|*[!0-9]*|????*) return 1 ;; esac; [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }
ct_hud_set() {
    local rest one
    case "$1" in
        size) ct_range "$2" 70 150 ;;
        alpha) ct_range "$2" 20 100 ;;
        rate) case "$2" in 1000|2000|3000) ;; *) false ;; esac ;;
        capture|lock|warn|grip) case "$2" in 0|1) ;; *) false ;; esac ;;
        swipes) case "$2" in 2|3|4) ;; *) false ;; esac ;;
        items)
            rest=$2,
            while [ -n "$rest" ]; do
                one=${rest%%,*}
                rest=${rest#*,}
                case "$one" in cpu|gpu|chip|board|batt|ram|power|hz|ping|none) ;; *) return 1 ;; esac
            done ;;
        color)
            case "$2" in ??????-??????-??????) ;; *) return 1 ;; esac
            case "$2" in *[!0-9a-f-]*) return 1 ;; esac ;;
        *) return 1 ;;
    esac || return 1
    ct_hud_save "$1" "$2"
}
ct_hud() {
    case "${1:-status}" in
        status)
            hud_pref on 1; echo "on=$pref"
            if hud_alive; then echo running=1; else echo running=0; fi
            [ ! -s "$pl_set/hud" ] || grep -v '^on=' "$pl_set/hud" ;;
        on|off)
            if [ "$1" = on ]; then one=1; else one=0; fi
            ct_hud_save on "$one" || ct_fail "Pilihan tidak tersimpan."
            ct_hud_follow
            rs_event I Kontrol "Overlay: $1"
            if [ "$1" = off ]; then echo "Overlay dimatikan"
            elif [ -s "$pl_run/game" ]; then echo "Overlay tampil"
            else echo "Overlay muncul saat game berikutnya dibuka"; fi ;;
        set) ct_hud_set "${2:-}" "${3:-}" || ct_fail "Setelan overlay tidak dikenal."; echo "Tersimpan" ;;
        demo)
            [ ! -s "$pl_run/game" ] || ct_fail "Overlay sudah tampil di dalam game."
            hud_start demo 30 "Uji coba" || ct_fail "Overlay tidak bisa dimulai."
            echo "Overlay tampil 30 detik. Geser, ketuk, atau dorong ke tepi" ;;
        stop) hud_hide; echo "Overlay ditutup" ;;
        reset)
            rm -f "$pl_set/hud.pos"
            echo "Posisi overlay kembali ke awal" ;;
        *) exit 2 ;;
    esac
}
# Called by the overlay's own buttons. The answer ends with the new state. What
# XArena offers in the game (mode, bypass, do not disturb, memory) is not here.
ct_play() {
    case "${1:-}" in
        '') ;;
        wifi)
            ct_switch "$2"
            wifi_fast "$2" || ct_fail "Belum berhasil."
            if [ "$2" = on ]; then echo "Wi-Fi latensi rendah aktif"; else echo "Wi-Fi kembali biasa"; fi ;;
        data)
            ct_switch "$2"
            data_first "$2" || ct_fail "Belum berhasil."
            if [ "$2" = on ]; then echo "Data seluler diutamakan untuk game"; else echo "Data kembali dibagi biasa"; fi ;;
        lock|grip) ct_set "$1" "$2" ;;
        size)
            case "$2" in 85|100|120) ;; *) exit 2 ;; esac
            ct_hud_save size "$2" || ct_fail "Belum berhasil." ;;
        *) exit 2 ;;
    esac
    if [ -e "$pl_run/wifi" ]; then echo wifi=on; else echo wifi=off; fi
    hud_pref lock 1; if [ "$pref" = 0 ]; then echo lock=off; else echo lock=on; fi
    net_now; echo "net=$net"
    [ "$net" != data ] || case "$(data_state)" in *enabled*) echo data=on ;; *) echo data=off ;; esac
}

# ---- tasks

ct_clean() {
    local app count=0 before
    free_mb
    before=$mb
    for app in $(idle_apps); do
        cmd activity kill --user 0 "$app" </dev/null >/dev/null 2>&1 && count=$((count+1))
    done
    [ "$count" -gt 0 ] || { echo "Tidak ada aplikasi menganggur"; return 0; }
    sleep 1
    free_mb
    if [ "$mb" -gt "$before" ]; then echo "$count ditutup • RAM +$((mb-before)) MB"; else echo "$count aplikasi ditutup"; fi
}
ct_do() {
    local before after
    case "$1" in clean|cache|trim|prepare) rs_event I Kontrol "Permintaan: $1" ;; esac
    case "$1" in
        clean) ct_clean ;;
        cache)
            before=$(df -k /data | awk 'END {print $4}')
            # Asks for more room than there is, so every app cache goes.
            cmd package trim-caches 999999999999999 </dev/null >/dev/null 2>&1
            after=$(df -k /data | awk 'END {print $4}')
            echo "$before $after" | awk '{d=($2-$1)/1024; if (d<1) print "Cache sudah bersih"; else if (d<1024) printf "%d MB dibebaskan\n", d; else {s=sprintf("%.1f GB dibebaskan", d/1024); sub(/\./, ",", s); print s}}' ;;
        trim)
            sm fstrim </dev/null >/dev/null 2>&1 || ct_fail "TRIM tidak bisa dimulai."
            echo "TRIM berjalan di latar" ;;
        prepare)
            setsid /system/bin/sh "$dir/appcode.sh" now </dev/null >/dev/null 2>&1 &
            echo "Aplikasi disiapkan di latar, bisa beberapa menit" ;;
        *) exit 2 ;;
    esac
}
# Only apps the user installed, never the manager that shows this page.
ct_stop() {
    ct_name "$1" || ct_fail "Nama aplikasi tidak dikenal."
    case "$1" in com.resukisu.*|me.weishu.kernelsu) ct_fail "Aplikasi ini dipakai untuk membuka halaman ini." ;; esac
    case "$(cmd package path --user 0 "$1" </dev/null 2>/dev/null)" in package:/data/app/*) ;; *) ct_fail "Aplikasi sistem tidak dihentikan." ;; esac
    cmd activity force-stop --user 0 "$1" </dev/null >/dev/null 2>&1 || ct_fail "Belum berhasil dihentikan."
    echo "Dihentikan sampai dibuka lagi"
}
ct_power() {
    case "$1" in
        restart) svc power reboot ;;
        recovery|bootloader) svc power reboot "$1" ;;
        off) svc power shutdown ;;
        ui)
            kill $(pidof com.android.systemui) 2>/dev/null || ct_fail "SystemUI tidak ditemukan."
            echo "Tampilan sistem dimuat ulang" ;;
        *) exit 2 ;;
    esac
}

# ---- resolution, Android's own game setting

# Only games. Android refuses this for any other app by itself, and keeps it per
# package: nothing here touches the screen, the launcher or an app next to it.
ct_is_game() { case "$(cmd game list-modes "$1" </dev/null 2>/dev/null)" in *'available game modes'*custom*) return 0 ;; esac; return 1; }
# Whom to put back to full resolution when the pack is removed, see uninstall.sh.
ct_scaled() {
    mkdir -p "$pl_set" || return 1
    { [ ! -s "$pl_set/scaled" ] || grep -Fxv "$1" "$pl_set/scaled"; [ "$2" = 100 ] || echo "$1"; } > "$pl_set/scaled.new"
    mv -f "$pl_set/scaled.new" "$pl_set/scaled"
}
# The size of the screen, then "package percent supported" for every installed
# game listed in XArena or played before. Percent is 100 without an override.
ct_games() {
    local app scale installed nl='
'
    installed=$nl$(cmd package list packages --user 0 </dev/null 2>/dev/null)$nl
    cmd window size </dev/null 2>/dev/null | sed -n 's/^Physical size: /Layar asli: /p; s/^Override size: /Layar diubah: /p'
    {
        cmd settings --user 0 list global </dev/null 2>/dev/null | sed -n 's/^game_space_\([a-zA-Z][a-zA-Z0-9_.]*\)=1$/\1/p'
        sed -n 's/^M|[0-9]*|\([a-zA-Z][a-zA-Z0-9_]*\.[a-zA-Z0-9_.]*\)|.*/\1/p' /data/adb/rs4-compat-history/[0-9]* 2>/dev/null
    } | sort -u | while read -r app; do
        case "$installed" in *"${nl}package:$app$nl"*) ;; *) continue ;; esac
        game_scale "$app"
        if ct_is_game "$app"; then echo "Game: $app $scale 1"; else echo "Game: $app $scale 0"; fi
    done
}
ct_scale() {
    local scale
    ct_name "$1" || ct_fail "Nama game tidak dikenal."
    case "$2" in 100|90|80|70|60) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
    ct_is_game "$1" || ct_fail "Resolusi hanya untuk game. Aplikasi biasa tidak diubah."
    if [ "$2" = 100 ]; then cmd game reset "$1" </dev/null >/dev/null 2>&1
    else ct_scaled "$1" "$2" && cmd game set --downscale "0.${2%0}" "$1" </dev/null >/dev/null 2>&1; fi
    game_scale "$1"
    [ "$scale" = "$2" ] || ct_fail "Android menolak setelan ini untuk game tersebut."
    rs_event I Kontrol "Resolusi $1: $scale%"
    if [ "$2" = 100 ]; then
        ct_scaled "$1" 100
        echo "Resolusi penuh. Buka ulang gamenya"
    else
        echo "Resolusi $2% untuk game ini saja. Buka ulang gamenya"
    fi
}

# Settings that live in the kernel or in SurfaceFlinger start over at boot.
ct_boot() {
    if [ -s "$pl_set/swap" ]; then pl_pref swap 100; ct_swap "$pref" || :; fi
    if [ -s "$pl_set/io" ]; then pl_pref io mq-deadline; ct_sched "$pref" || :; fi
    if [ -s "$pl_set/color" ]; then pl_pref color 100; ct_color "$pref" || :; fi
    return 0
}

# The unprivileged test harness sources these functions with fixture paths.
[ "${0##*/}" = control.sh ] || return 0
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1 ;; esac
dir=$(pwd -P)
. ./journal.sh || exit 1
. ./play.sh || exit 1
. ./turbo.sh || exit 1
mkdir -p "$pl_run" || exit 1
case "${1:-}" in
    status) ct_status ;;
    set) ct_set "${2:-}" "${3:-}" ;;
    hud) shift; ct_hud "$@" ;;
    play) shift; ct_play "$@" ;;
    shade)
        # Asked for by the overlay only, which counts the swipes.
        case "${2:-}:${3:-}" in
            on:|off:) shade_lock "$2" ;;
            open:left|open:right) shade_open "$3" ;;
            *) exit 2 ;;
        esac ;;
    do) ct_do "${2:-}" ;;
    stop) ct_stop "${2:-}" ;;
    power) ct_power "${2:-}" ;;
    games) ct_games ;;
    scale) ct_scale "${2:-}" "${3:-}" ;;
    boot)
        # Same wait as governor.sh: the property may be absent in late_start.
        waiter=/data/adb/ksu/bin/resetprop
        if [ -z "$(getprop sys.boot_completed)" ]; then "$waiter" -w --timeout 180 sys.boot_completed || :; fi
        if [ "$(getprop sys.boot_completed)" = 0 ]; then "$waiter" -w --timeout 180 sys.boot_completed 0 || :; fi
        [ "$(getprop sys.boot_completed)" = 1 ] || exit 1
        ct_boot ;;
    *) exit 2 ;;
esac
