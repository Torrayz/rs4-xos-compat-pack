#!/system/bin/sh
# Run unprivileged in Termux. The zygote's map and the property are fixtures.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-bootimage.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
sed "s|/proc/\$pid/maps|$tmp/maps|" module/bootimage.sh > "$tmp/lib.sh"
. "$tmp/lib.sh"
bi_pref=$tmp/set/bootimage
pidof() { [ -e "$tmp/maps" ] && echo 1; }
getprop() { cat "$tmp/prop" 2>/dev/null || :; }
setprop() { echo "$2" > "$tmp/prop"; echo x >> "$tmp/writes"; }
is() { [ "$1" = "$2" ] || { echo "Baris $3: '$1', harusnya '$2'"; exit 1; }; }
has() { case "$1" in *"$2"*) ;; *) echo "Baris $3: '$1' tanpa '$2'"; exit 1 ;; esac; }
if bi_source; then exit 1; fi; has "$(bi_status)" 'Belum bisa dibaca' 1
echo '72440000-73a44000 r-xp 0 00:01 1 /memfd:/system/framework/arm64/boot.oat (deleted)' > "$tmp/maps"
is "$(bi_source)" memory 2; bi_wanted; has "$(bi_status)" 'Mesin: on' 3; has "$(bi_status)" 'Restart berikutnya' 4
bi_set true; bi_set true; is "$(cat "$tmp/prop")" true 5; is "$(wc -l < "$tmp/writes")" 1 6
echo "72440000-73a44000 r-xp 0 fd:0a 1 $bi_data" > "$tmp/maps"
is "$(bi_source)" data 7; has "$(bi_status)" 'Aktif' 8
bi_save off; if bi_wanted; then exit 1; fi; has "$(bi_status)" 'setelah HP restart' 9; bi_save on; bi_wanted
echo '72440000-73a44000 r-xp 0 07:08 1 /system/framework/arm64/boot.oat' > "$tmp/maps"
is "$(bi_source)" system 10; has "$(bi_status)" 'Tidak diperlukan' 11
echo '7000-8000 r-xp 0 07:08 1 /system/lib64/libc.so' > "$tmp/maps"; if bi_source; then exit 1; fi
echo "Boot image OK"
