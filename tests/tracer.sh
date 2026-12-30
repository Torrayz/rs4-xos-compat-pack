#!/system/bin/sh
# Run unprivileged in Termux. Kernel nodes, insmod and properties are fixtures.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-pageowner.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/pageowner.sh
real=$po_kernel
po_set=$tmp/set po_module=$tmp/module po_cmdline=$tmp/cmdline po_version=$tmp/version po_boot=$tmp/boot po_ko=$tmp/x.ko
why='reboot,userrequested' works=1
getprop() { echo "$why"; }
rs_log() { :; }
sync() { [ -s "$po_set/pageowner.try" ] || { echo "Penanda belum ada saat sync"; exit 1; }; }
insmod() { [ "$works" = 1 ] || return 1; mkdir "$po_module"; echo loaded >> "$tmp/loads"; }
fresh() { echo "$1" > "$po_boot"; rm -rf "$po_module" "$tmp/loads"; : > "$tmp/loads"; }
is() { [ "$1" = "$2" ] || { echo "Baris $3: '$1', harusnya '$2'"; exit 1; }; }
has() { case "$1" in *"$2"*) ;; *) echo "Baris $3: '$1' tanpa '$2'"; exit 1 ;; esac; }
echo "$real" > "$po_version"; echo 'a=1 stack_depot_disable=on x page_owner=on pelt=8' > "$po_cmdline"

# First start: on by default, loads once and leaves its marker until settled.
fresh b1; po_judge; is "$(po_pref)" on 1; has "$(po_status)" 'Belum aktif' 2
po_load; po_loaded; is "$(<"$po_set/pageowner.try")" b1 3; has "$(po_status)" 'Kernel ket: Aktif' 4
po_load; is "$(wc -l < "$tmp/loads")" 1 5
# Same boot: a restarted service must not judge its own marker.
po_judge; is "$(po_pref)" on 6; [ -e "$po_set/pageowner.try" ]
# An ordinary restart within the minute is forgiven.
fresh b2; po_judge; is "$(po_pref)" on 7; [ ! -e "$po_set/pageowner.try" ]; po_load
# A crash is not: stay off until the owner switches it on again.
fresh b3; why=kernel_panic,oops; po_judge; is "$(po_pref)" off 8; is "$(<"$po_set/pageowner.hold")" kernel_panic,oops 9
has "$(po_status)" 'Ditahan' 10; has "$(po_status)" 'Kernel: off' 11
# Plain "reboot" is what a watchdog may report, so it counts as a crash too.
rm -f "$po_set/pageowner.hold"; po_save on; po_load; fresh b4; why=reboot; po_judge; is "$(po_pref)" off 12
# Settled: no marker, so a later crash is not blamed on the module.
rm -f "$po_set/pageowner.hold"; po_save on; po_load; rm -f "$po_set/pageowner.try"; fresh b5; why=kernel_panic; po_judge; is "$(po_pref)" on 13
# A failed load leaves no marker behind.
works=0; if po_load; then exit 1; fi; [ ! -e "$po_set/pageowner.try" ]; works=1
# Off keeps the running state until restart.
po_load; po_save off; has "$(po_status)" 'setelah HP restart' 14
# Any other kernel or boot line: never load.
fresh b6; po_save on
for bad in "${real%2026}2027" 'Linux version 5.10.272-Riza' ''; do echo "$bad" > "$po_version"; if po_load; then exit 1; fi; has "$(po_status)" 'belum diuji' 15; has "$(po_status)" 'Kernel: off' 16; done
echo "$real" > "$po_version"
for bad in 'stack_depot_disable=on page_owner=off' 'page_owner=on' 'xpage_owner=on stack_depot_disable=on' ''; do echo "$bad" > "$po_cmdline"; if po_load; then exit 1; fi; done
is "$(wc -l < "$tmp/loads")" 0 17
echo "Page owner OK"
