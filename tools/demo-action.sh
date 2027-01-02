#!/system/bin/sh
# Answers of a phone that does not exist, in place of action.sh. Only used to
# take the pictures in docs/preview: no reading or setting of the real phone.
export PATH=/system/bin
set -A waves 0 1 2 3 3 4 4 3 2 2 1 0 0 1 1 2 3 4 4 4 3 2 1 1
now() { read -r up rest < /proc/uptime; tick=${up%.*}${up#*.}; }
at() { tick=$1; wave=${waves[$((tick/200%24))]}; }
now; at "$tick"
# Counters since boot, total and idle, that give each core a gently moving load.
core() { local idle=$((tick*$2/100-wave*7)); echo "$1 $((tick-idle)) 0 0 $idle 0 0 0 0 0 0"; }
live() {
    printf '%s\n' 'Detik: 41200' 'Persen: 72' "Suhu: 34$wave" 'CPU0: schedutil 1450000 2000000' 'CPU6: schedutil 1800000 2200000' \
        'MemTotal: 7877584' "MemAvailable: $((3650000-wave*30000))" 'SwapTotal: 8388604' 'SwapFree: 6480000'
    core cpu 69; core cpu0 58; core cpu1 66; core cpu2 71; core cpu3 62; core cpu4 77; core cpu5 73; core cpu6 48; core cpu7 57
    printf '%s\n' "GPU: $((390000+wave*52000))" "GED: $((28+wave*4))" "SoC: 4${wave}600" 'Online: 0' 'Jeda: 0' "Arus: -$((498+wave*21))000" 'Tegangan: 4012000' "Papan: 38${wave}00"
}
M() { echo "M|$1|$2|$3|$4|$5|$6|$7|$8|$9|${10}|${11}|${12}|${13}|${14}|${15}|${16}|${17}|${18}|${19}|0"; }
match1() {
    M 1798377000 com.mobile.legends Performa 21 114 120 8 46 39 0 8 0 2 9 78 12 71 9 812
    echo 'P|112,86,38 116,108,39 118,112,40 117,110,41 119,114,41 116,98,42 118,113,42 117,111,43 112,79,43 118,112,43 119,115,44 117,108,44 118,113,44 115,96,45 118,112,45 117,111,45 119,114,45 116,102,45 118,112,46 117,110,46 114,90,46 118,113,46 117,112,46 118,111,46'
    echo 'H|30|1260|30-60:4 480-510:3 1080-1110:5'; echo 'S|2|3|1|6|'; echo 'D|80|wifi|86|74|0|640|open|on|38|74|250'
}
matches() {
    match1
    M 1798295400 com.dts.freefireth Performa 14 89 90 2 43 38 0 1 0 0 3 81 4 48 1 640
    echo 'P|88,70,37 90,88,38 90,89,39 90,88,40 89,82,41 90,89,42 90,88,42 90,89,43 90,88,43 90,87,43'; echo 'H|30|840|30-60:4'; echo 'S|1|2|0|1|'; echo 'D|100|wifi|64|57|0|560|open|on|35|65|160'
    M 1798286700 com.mobile.legends Performa 18 98 120 41 47 40 4 78 0 3 11 52 38 92 61 988
    echo 'P|110,80,38 104,72,40 98,66,42 95,60,43 97,64,44 101,70,45 94,58,45 96,61,46 99,68,46 95,59,47 97,63,47 98,66,47'; echo 'H|30|1080|30-60:9 510-540:12 900-930:17'; echo 'S|6|9|3|20|'; echo 'D|100|wifi|91|80|0|700|open|on|37|72|210'
    M 1798206000 com.mobile.legends Performa 16 100 120 38 46 39 3 66 0 2 14 55 31 91 57 984
    echo 'P|108,84,37 103,75,39 99,68,41 97,63,42 100,69,43 102,72,44 98,65,45 99,67,45 101,70,46 98,66,46'; echo 'H|30|960|30-60:7 600-630:14'; echo 'S|5|8|2|16|'; echo 'D|100|wifi|78|68|0|690|open|on|39|80|190'
    M 1798121700 com.tencent.ig Seimbang 27 58 60 5 44 38 0 3 0 1 12 49 9 66 4 700
    echo 'P|57,44,37 59,56,39 60,58,40 59,55,41 60,58,42 58,50,43 60,58,43 59,57,44 60,58,44 59,56,44'; echo 'H|30|1620|30-60:9'; echo 'S|1|4|1|3|'; echo 'D|100|data|95|79|0|610|open|on|46|88|320'
}
# One line per answer, the way action.sh sends it.
section() { printf '@@%s 0 %s\n' "$1" "$(answer "$1" | tr '\n' '\037')"; }
answer() {
    case "$1" in
        live) live ;;
        status)
            printf '%s\n' 'RS4 XOS Compatibility Pack • v3.4' 'NFC: layanan tersedia' 'TranCharge: terhubung • 3 mode' 'Batas pengisian: 90%' 'GVoice: 4 model terpasang' 'Ringankan kernel: Aktif' 'Pengaman boot: aktif, boot terakhir lancar' \
                'Mesin gaming: Siaga: menunggu game' 'Bypass: Siaga: menunggu game' 'Charger: Tidak terhubung' 'Suhu papan: 38.4 °C' 'Suhu baterai: 34.2 °C' 'RAM tersedia: 3560 MB' 'Sakelar bypass: Nyala' 'Jeda pengisian: Tidak aktif' 'Kapasitas: 4900' 'Baterai: 72% • -520 mA'; match1 ;;
        gaming)
            printf '%s\n' 'GVoice: 4 model terpasang' 'Mesin gaming: Siaga: menunggu game' 'Bypass: Siaga: menunggu game' 'Panas: open' 'Bersih: on' 'Otomatis: on' 'Suara: fast' 'Mode: Performa' 'Transisi: performance → schedutil' 'Latar: 6 aplikasi • RAM tersedia 2900 → 3480 MB' 'Termal: thermal.conf'; matches ;;
        hud) printf '%s\n' on=1 running=0 size=100 alpha=80 items=cpu,gpu,chip,ping lock=1 swipes=3 warn=1 ;;
        control)
            echo 'Respons sentuhan: auto'
            printf '%s\n' 'Animasi: 0.5' 'Hemat: off' 'Senyap: off' 'Pindai: off' 'Bypass: on' 'DNS: adguard' 'Layar: 120' 'Gelap: on' 'Warna: 112' 'Swap: 100' 'Penjadwal pilihan: mq-deadline kyber bfq none' 'Penjadwal: mq-deadline' 'Wi-Fi main: on' 'Senyap main: off' 'Data main: off' 'Kunci panel: on' 'Anti salah sentuh: off' 'Overlay: on' ;;
        widget) printf '%s\n' 'Widget: 1' 'Latar widget: glass' ;;
        logs) printf '%s\n' '1798639946000|I|RS4MLFocus|Siaga: menunggu game' '1798639947000|I|APK|Permintaan: open.home' ;;
        games) printf '%s\n' 'Layar asli: 720x1612' 'Game: com.mobile.legends 80 1' 'Game: com.dts.freefireth 100 1' 'Game: com.tencent.ig 100 1' \
            'Driver RS4: ok' 'Renderer: com.mobile.legends default gles' 'Renderer: com.dts.freefireth native gles' 'Renderer: com.tencent.ig default unknown' ;;
        profile)
            printf '%s\n' 'Harian: schedutil' 'Pilihan0: sugov_ext schedutil reflex conservative powersave performance' 'CPU0: schedutil' 'Pilihan6: sugov_ext schedutil reflex conservative powersave performance' 'CPU6: schedutil' \
                'Kernel: on' 'Kernel ket: Aktif. Pelacak RAM bawaan pabrik sudah dimatikan' 'Mesin: on' 'Mesin ket: Aktif. Kode Android siap pakai dibaca dari penyimpanan' 'Aplikasi: on' 'Aplikasi ket: Menunggu HP dicas dan layarnya mati' ;;
        monitor) live; printf '%s\n' 'FPSGO: 1' 'ZRAM: 1908000000 520000000' 'Simpan: 236000000 118000000' "Bangun: $up now at $((${up%.*}/3))000000000 nsecs" 'Layar: 120,00 Hz' ;;
    esac
}
case "$1" in
    # The same way as action.sh: a reader in the background, and a file for the page.
    serve) shift; setsid sh "$0" served "$@" </dev/null >/dev/null 2>&1 & ;;
    served)
        cd "${0%/*}" && mkdir -p webroot/live && rm -f webroot/live/* && exec > "webroot/live/$2.$3" || exit 1
        shift 3; sh "$0" "$@"; echo "@@end 0 " ;;
    page)
        case "$2" in
            home) end=$tick; at $((end-200)); section live; section control; section status; at "$end"; section live ;;
            gaming) section gaming; section hud; section control; section games ;;
            control) section control; section profile ;;
            look) section widget ;;
            logs) section logs ;;
            # The last two minutes at once, so that the graph is full.
            monitor) end=$tick; step=60; while [ "$step" -ge 0 ]; do at $((end-step*200)); section monitor; step=$((step-1)); done ;;
        esac ;;
    stream)
        count=0
        while [ "$count" -lt 20 ]; do sleep "$3"; now; at "$tick"; case "$2" in home) section live ;; *) section monitor ;; esac; count=$((count+1)); done ;;
    *) echo "Contoh" ;;
esac
