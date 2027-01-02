#!/system/bin/sh
# System controls for the WebUI and the overlay. Every value comes from a fixed
# list and is read back after it was written. What Android does not remember by
# itself is saved here and set again after a reboot.
# Usage: control.sh status | set NAME VALUE | games | scale PACKAGE PERCENT
#        renderer PACKAGE CHOICE PREVIOUS
#        play [KEY VALUE [GAME_PID]] | hud [on|off|set KEY VALUE|demo|stop|reset]
#        shade on|off|open SIDE | do clean|cache|trim|prepare | stop PACKAGE | power HOW | boot
ct_vm=/proc/sys/vm/swappiness
ct_io=/sys/block/sdc/queue/scheduler
ct_online=/sys/class/power_supply/charger/online

ct_fail() { rs_event E Kontrol "$*"; echo "$*"; exit 1; }
ct_save() {
    [ -d "$pl_set" ] || mkdir -p "$pl_set" || return 1
    # Lock the directory, not the inode replaced by mv. Only file I/O under
    # the lock; the WebUI, widget and HUD may submit different keys together.
    {
        rs_lock || return 1
        ct_lines "$@" > "$pl_set/$1.new" && mv -f "$pl_set/$1.new" "$pl_set/$1" && return 0
        rm -f "$pl_set/$1.new"
        return 1
    } < "$pl_set"
}
ct_lines() {
    local line
    if [ "$1" = hud ] && [ -s "$pl_set/hud" ]; then
        while IFS= read -r line; do
            [ "${line%%=*}" = "${2%%=*}" ] || print -r -- "$line" || return 1
        done < "$pl_set/hud" || return 1
    fi
    print -r -- "$2"
}
ct_get() { cmd settings --user 0 get "$1" "$2" </dev/null 2>/dev/null; }
ct_put() {
    local value rc=0
    cmd settings --user 0 put "$1" "$2" "$3" </dev/null >/dev/null 2>&1 || rc=$?
    value=$(ct_get "$1" "$2") || value=
    if [ "$rc" != 0 ]; then detail="Perintah Android gagal (kode $rc)."
    elif [ "$value" = "$3" ]; then return 0
    elif [ -z "$value" ] || [ "$value" = null ]; then detail="Nilai tidak terbaca setelah disimpan."
    else detail="Nilai yang dibaca kembali berbeda."; fi
    return 1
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
    local key done=0 detail="Perubahan belum terkonfirmasi." result=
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
        reserve)
            ct_switch "$2"
            ct_save reserve "$2" && done=1
            if [ "$2" = on ]; then say="Otomatis hemat di 15%"; else say="Hemat otomatis dimatikan"; fi ;;
        quiet)
            ct_switch "$2"
            if [ "$2" = on ]; then key=priority; else key=off; fi
            cmd notification set_dnd "$key" </dev/null >/dev/null 2>&1
            # A choice made here is the user's own: the end of a game keeps it.
            case "$2$(ct_get global zen_mode)" in on[1-3]|off0) done=1; rm -f "$pl_set/undo.quiet" ;; esac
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
            if [ "$2" = on ]; then say="Sakelar bypass XArena ON"; else say="Sakelar bypass XArena OFF"; fi
            result="$say (terbaca kembali)" ;;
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
            if [ "$done" = 1 ] && [ -s "$pl_run/game" ]; then
                case "$key" in wifi) wifi_fast "$2" ;; quiet) quiet_set "$2" ;; *) data_first "$2" ;; esac ||
                    ct_fail "$1: $2 tersimpan, tetapi gagal diterapkan ke sesi ini."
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
    [ "$done" = 1 ] || ct_fail "$1: $2 gagal. $detail"
    # A saved preference is not proof of a change to a running game.
    case "$1" in
        color|swap|io|fastwifi|silent|firstdata|lock|touch|grip) result="Pilihan $1: $2 tersimpan" ;;
    esac
    rs_log S RS4Control "${result:-$say}"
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
    pl_pref reserve off; echo "Hemat otomatis: $pref"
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
    ct_save hud "$1=$2"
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
    local rest one seen=,
    case "$1" in
        size) ct_range "$2" 70 150 ;;
        alpha) ct_range "$2" 20 100 ;;
        rate) case "$2" in 1000|2000|3000) ;; *) false ;; esac ;;
        capture|lock|warn|grip) case "$2" in 0|1) ;; *) false ;; esac ;;
        swipes) case "$2" in 2|3|4) ;; *) false ;; esac ;;
        items)
            case "$2" in ''|*,*,*,*,*|*,) return 1 ;; esac
            rest=$2,
            while [ -n "$rest" ]; do
                one=${rest%%,*}
                rest=${rest#*,}
                case "$one" in
                    cpu|gpu|chip|board|batt|ram|power|hz|ping) ;;
                    none) [ "$2" = none ] || return 1 ;;
                    *) return 1 ;;
                esac
                case "$seen" in *,"$one",*) return 1 ;; esac
                seen=$seen$one,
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
            rs_event S Kontrol "Pilihan overlay: $1 tersimpan"
            if [ "$1" = off ]; then echo "Overlay dimatikan"
            elif [ -s "$pl_run/game" ]; then echo "Overlay tampil"
            else echo "Overlay muncul saat game berikutnya dibuka"; fi ;;
        set) ct_hud_set "${2:-}" "${3:-}" || ct_fail "Setelan overlay tidak tersimpan."; rs_event S Kontrol "Overlay: $2 tersimpan"; echo "Tersimpan" ;;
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
# A tap may arrive just after leaving the game. Session controls are never
# available in the demo (PID 0), nor to an overlay left over from another game.
ct_playing() {
    local uid app pid title
    case "$1" in ''|0|1|*[!0-9]*) return 1 ;; esac
    [ -s "$pl_run/hud" ] && [ -s "$pl_run/game" ] && read -r uid app pid title < "$pl_run/game" && [ "$pid" = "$1" ]
}
ct_play_net() {
    local net
    if [ -e "$pl_run/wifi" ]; then echo wifi=on; else echo wifi=off; fi
    net_now; echo "net=$net"
    if [ "$net" = data ]; then
        case "$(data_state)" in
            *enabled*) if [ -e "$pl_set/undo.data" ]; then echo data=on; else echo data=system; fi ;;
            *disabled*) echo data=off ;;
            *) echo data=unknown ;;
        esac
    fi
}
# Only entering Alat and changing a network option need a network query.
# The other buttons read back local settings. XArena owns mode and bypass.
ct_play() {
    local mode net
    case "${1:-}" in
        wifi|data|touch) ct_playing "${3:-}" || ct_fail "Sesi game sudah berubah." ;;
    esac
    case "${1:-}" in
        '') touch_pref; echo "touch=$pref"; ct_play_net; return ;;
        touch)
            [ -s "$pl_run/last_mode" ] && IFS= read -r mode < "$pl_run/last_mode" || mode=
            case "$mode" in Seimbang|Performa) ;; *) ct_fail "Gunakan Seimbang atau Performa." ;; esac
            ct_set touch "$2"
            echo "touch=$2"
            return ;;
        wifi|data)
            ct_switch "$2"
            # A pinned Alat may still show Wi-Fi after a handover to mobile data.
            net_now
            if [ "$net" != "$1" ]; then ct_play_net; ct_fail "Koneksi sudah berganti."; fi
            if [ "$1" = wifi ]; then
                wifi_fast "$2" || ct_fail "Belum berhasil."
                if [ "$2" = on ]; then echo "Wi-Fi latensi rendah aktif"; else echo "Wi-Fi kembali biasa"; fi
            else
                data_first "$2" || ct_fail "Belum berhasil."
            fi ;;
        lock|grip) ct_set "$1" "$2"; return ;;
        size|swipes|alpha|rate|warn|capture|items)
            case "$1:${2:-}" in
                size:85|size:100|size:120|alpha:40|alpha:60|alpha:80|alpha:100) ;;
                size:*|alpha:*) exit 2 ;;
            esac
            ct_hud_set "$1" "${2:-}" || ct_fail "Setelan overlay tidak tersimpan."
            hud_pref "$1" ''
            [ "$pref" = "$2" ] || ct_fail "Setelan belum terbaca."
            return ;;
        *) exit 2 ;;
    esac
    if ! ct_playing "$3"; then
        # If cleanup ran during the Android call, release only our own change.
        if [ ! -s "$pl_run/game" ] || [ ! -s "$pl_run/hud" ]; then
            case "$1" in wifi) wifi_fast off ;; data) data_first off ;; esac || : > "$pl_run/retry"
        fi
        ct_fail "Sesi game sudah berubah."
    fi
    ct_play_net
}

# ---- tasks

ct_clean() {
    local cl_count cl_refused before
    free_mb
    before=$mb
    request_idle_cleanup
    if [ "$cl_count" = 0 ]; then
        [ "$cl_refused" = 0 ] || ct_fail "Tutup aplikasi latar: $cl_refused permintaan ditolak."
        rs_event I Kontrol "Tidak ada aplikasi menganggur"
        echo "Tidak ada aplikasi menganggur"; return 0
    fi
    sleep 1
    free_mb
    if [ "$cl_refused" = 0 ]; then rs_event I Kontrol "Tutup aplikasi latar: $cl_count permintaan diterima. RAM $before → $mb MB."
    else rs_event W Kontrol "Tutup aplikasi latar: $cl_count diterima, $cl_refused ditolak. RAM $before → $mb MB."; fi
    if [ "$mb" -gt "$before" ]; then echo "$cl_count ditutup • RAM +$((mb-before)) MB"; else echo "$cl_count aplikasi ditutup"; fi
}
ct_do() {
    local before after result
    case "$1" in
        clean) ct_clean ;;
        cache)
            before=$(df -k /data | awk 'END {print $4}')
            # Asks for more room than there is, so every app cache goes.
            cmd package trim-caches 999999999999999 </dev/null >/dev/null 2>&1 || ct_fail "Pembersihan cache gagal (kode $?)."
            after=$(df -k /data | awk 'END {print $4}')
            case "$before:$after" in :*|*:|*[!0-9:]*) ct_fail "Cache: perubahan ruang kosong tidak terukur." ;; esac
            result=$(echo "$before $after" | awk '{d=($2-$1)/1024; if (d<1) print "Ruang kosong tidak bertambah signifikan"; else if (d<1024) printf "%d MB dibebaskan\n", d; else {s=sprintf("%.1f GB dibebaskan", d/1024); sub(/\./, ",", s); print s}}')
            rs_event I Kontrol "Pembersihan cache selesai: $result"
            echo "$result" ;;
        trim)
            sm fstrim </dev/null >/dev/null 2>&1 || ct_fail "TRIM tidak bisa dimulai."
            rs_event I Kontrol "Permintaan TRIM diterima Android. Hasil akhir belum tersedia."
            echo "TRIM berjalan di latar" ;;
        prepare)
            rs_event I Kontrol "Penyiapan aplikasi diminta. Menunggu hasil Android."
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
    cmd activity force-stop --user 0 "$1" </dev/null >/dev/null 2>&1 || ct_fail "Perintah berhenti paksa gagal (kode $?)."
    rs_event I Kontrol "Permintaan berhenti paksa diterima Android"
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
ct_is_game() {
    modes=$(cmd game list-modes "$1" </dev/null 2>/dev/null) || return 1
    case "$modes" in *'available game modes'*custom*) return 0 ;; esac
    return 1
}
# Whom to put back to full resolution when the pack is removed, see uninstall.sh.
ct_scaled() {
    mkdir -p "$pl_set" || return 1
    { [ ! -s "$pl_set/scaled" ] || grep -Fxv "$1" "$pl_set/scaled"; [ "$2" = 100 ] || echo "$1"; } > "$pl_set/scaled.new"
    mv -f "$pl_set/scaled.new" "$pl_set/scaled"
}
# The size of the screen, then "package percent supported" for every installed
# game listed in XArena or played before. Percent is 100 without an override.
ct_games() {
    local app scale installed modes file rd_rows= rd_stats= nl='
'
    installed=$nl$(cmd package list packages --user 0 </dev/null 2>/dev/null)$nl
    cmd window size </dev/null 2>/dev/null | sed -n 's/^Physical size: /Layar asli: /p; s/^Override size: /Layar diubah: /p'
    rd_policy
    echo "Driver RS4: $rd_state"
    case "$rd_state" in ok|native|features|global) rd_stats=$(rd_observed) ;; esac
    {
        for app in $rd_games; do echo "$app"; done
        sed -n 's/^M|[0-9]*|\([a-zA-Z][a-zA-Z0-9_]*\.[a-zA-Z0-9_.]*\)|.*/\1/p' /data/adb/rs4-compat-history/[0-9]* 2>/dev/null
        for file in "$pl_set"/renderer.*.pref; do
            [ -s "$file" ] || continue
            file=${file%.pref}
            echo "${file##*/renderer.}"
        done
    } | sort -u | while read -r app; do
        case "$installed" in *"${nl}package:$app$nl"*) ;; *) continue ;; esac
        if ct_is_game "$app"; then
            game_scale "$app" "$modes" || scale=0
            echo "Game: $app $scale 1"
            echo "Profil: $app $gameMode $stored"
            [ "$rd_state" = invalid ] || rd_describe "$app"
        else echo "Game: $app 0 0"; fi
    done
}
ct_renderer() {
    local modes
    [ "$#" = 3 ] && ct_name "$1" || ct_fail "Nama game tidak dikenal."
    case "$2" in default|native|angle) ;; *) ct_fail "Renderer tidak dikenal." ;; esac
    case "$3" in default|native|angle) ;; *) ct_fail "Perbarui pilihan renderer." ;; esac
    [ ! -s "$pl_run/game" ] || ct_fail "Keluar dari game dulu."
    cmd package path --user 0 "$1" </dev/null 2>/dev/null | grep -q '^package:' || ct_fail "Game tidak terpasang."
    ct_is_game "$1" || ct_fail "Renderer hanya untuk game yang dikenali Android."
    mkdir -p "$pl_set" || ct_fail "Penyimpanan tidak tersedia."
    rd_change "$@" 0<>"$pl_set/renderer-lock"
}
ct_scale() {
    local scale modes old oldMode saved previous record expected
    ct_name "$1" || ct_fail "Nama game tidak dikenal."
    case "$2" in 100|90|80|70|60) ;; *) ct_fail "Pilihan tidak dikenal." ;; esac
    ct_is_game "$1" || ct_fail "Resolusi hanya untuk game. Aplikasi biasa tidak diubah."
    game_scale "$1" "$modes" && [ "$stored" != 0 ] || ct_fail "Profil game belum terbaca. Coba lagi."
    old=$stored oldMode=$gameMode record="scale.$1"
    if [ -s "$pl_set/$record" ]; then
        read -r previous saved expected < "$pl_set/$record"
        if [ "$gameMode" = custom ] && [ "$expected" = "$stored" ]; then old=$saved oldMode=$previous; fi
    fi
    if [ "$2" = 100 ]; then
        cmd game set --downscale disable "$1" </dev/null >/dev/null 2>&1 || ct_fail "Android menolak reset skala."
    else
        cmd game set --downscale "0.${2%0}" "$1" </dev/null >/dev/null 2>&1 || ct_fail "Android menolak skala game."
    fi
    game_scale "$1" || ct_fail "Profil setelah penyimpanan belum terkonfirmasi. Perbarui halaman."
    [ "$stored" = "$2" ] || ct_fail "Android tidak menyimpan skala yang diminta."
    [ "$scale" = "$2" ] || ct_fail "Tersimpan $2%, tetapi profil $gameMode terpilih. Periksa mode game Android."
    if [ "$2" = 100 ]; then
        ct_scaled "$1" 100 || ct_fail "Skala direset, catatan pemulihan gagal diperbarui."
        rm -f "$pl_set/$record"
        rs_event S Kontrol "Reset skala $1 terkonfirmasi. Ukuran render belum diukur."
        echo "Skala direset. Buka ulang gamenya"
    else
        [ "$gameMode" = custom ] || ct_fail "Skala disimpan, profil khusus belum terpilih."
        ct_save "$record" "$oldMode $old $2" && ct_scaled "$1" "$2" || ct_fail "Catatan pemulihan skala gagal disimpan."
        rs_event S Kontrol "Profil khusus $1 terpilih, skala $scale%. Ukuran render belum diukur."
        echo "Skala Android $2%. Buka ulang gamenya"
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
# Other controls (including HUD taps) need none of the game engine.
if [ "${1:-}" = do ] && [ "${2:-}" = clean ]; then
    . ./lib/idle-apps.sh || exit 1
fi
case "${1:-}" in
    games|renderer)
        . ./lib/renderer.sh || exit 1 ;;
esac
[ -d "$pl_run" ] || mkdir -p "$pl_run" || exit 1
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
    renderer) shift; ct_renderer "$@" ;;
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
