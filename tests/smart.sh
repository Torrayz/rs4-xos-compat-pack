#!/system/bin/sh
# Only fixtures. Never read phone identifiers or need root.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-smart.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
bad() { echo "Asisten gagal: $1"; exit 1; }
cmd() { return 1; }
getprop() { echo LOADED,LOADED; }
dumpsys() {
    case "$*" in
        *isub*) printf '%s\n' '  Logical SIM slot 0: subId=42' '  Logical SIM slot 1: subId=55' 'defaultDataSubId=55' ;;
        *connectivity*) printf '%s\n' 'Active default network: 126' \
            'NetworkAgentInfo network{125} Transports: CELLULAR Capabilities: IMS&NOT_METERED&MMTEL SubscriptionIds: {42}' \
            'NetworkAgentInfo network{126} Transports: CELLULAR Capabilities: SUPL&INTERNET&TRUSTED SubscriptionIds: {55}' ;;
        *batterystats*) echo '  Time on battery screen off: 1d 1h 2m 3s 100ms (45.1%) realtime, 2h 3s 100ms (4.0%) uptime'
            echo '  Screen off discharge: 259 mAh'; echo '    Amount discharged while screen off: 6' ;;
    esac
    echo 'private identifier'
}
( . ./module/smart.sh signal ) > "$tmp/net"
grep -qx 'Internet: sim2' "$tmp/net" && grep -qx 'Jalur IMS1: 1' "$tmp/net" || bad network
( . ./module/smart.sh rest ) > "$tmp/rest"
grep -qx 'Layar mati: 90123' "$tmp/rest" && grep -qx 'Tidur: 82920' "$tmp/rest" || bad sleep
grep -Eq 'private|subId|SubscriptionIds' "$tmp/net" "$tmp/rest" && bad data
# A child of gaming and a separate process must cost exactly the same.
for id in 20 21 22 23 24; do
    mkdir "$tmp/$id"
    echo 'Pss: 1024 kB' > "$tmp/$id/smaps_rollup"
done
ps() { printf '20 1\n21 20\n22 1\n23 %s\n24 23\n25 22\n' "$parent"; }
worker_pid() {
    case "$2" in focus.sh) found=20 ;; bridge.sh) found=22 ;; widget.sh) [ "$widget" = 1 ] || return 1; found=23 ;; esac
}
measure=$(sed -n '/^if \[ "\$1" = memory \]; then$/,/^fi$/p' module/action.sh | sed "s@/proc/@$tmp/@g")
set -- memory
widget=1
for parent in 20 1; do
    (eval "$measure") > "$tmp/pss"
    grep -q 'Total RAM (PSS): 5,00' "$tmp/pss" && grep -q 'Pekerja widget: 2,00' "$tmp/pss" &&
        grep -q 'Mesin gaming: 2,00' "$tmp/pss" || bad pss
done
widget=0
(eval "$measure") > "$tmp/pss"
grep -q 'Total RAM (PSS): 3,00' "$tmp/pss" && grep -q 'Pekerja widget: Tidak aktif' "$tmp/pss" || bad absent
echo "Asisten: jaringan, tidur dan RAM OK"
