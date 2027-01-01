#!/system/bin/sh
# No Android logs, installed packages or root files. The only APK answers here
# are test broadcasts in the same envelope as cmd activity broadcast.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-events.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export PATH=/system/bin
. ./module/journal.sh
rs_dir=$tmp/settings rs_app=$tmp/absent
fail() { echo "Log gagal: $*"; exit 1; }
timeout() {
    case "$*" in
        *local.rs4.widget/.Feed*local.rs4.widget.LOG)
            echo 'Broadcast completed: result=1, data="RS4:1798639946123|W|APK|Koneksi putus;abaikan;1798639946210|E|APK|Kesalahan;1798639946210|I|Boot|palsu;1798639946910|S|APK|Terverifikasi"' ;;
        *local.rs4.widget/.Feed*local.rs4.widget.CLEAR)
            echo 'Broadcast completed: result=1, data="RS4:"' ;;
        *) return 1 ;;
    esac
}
rs_event I Gaming $'Game | contoh\nbaris\037baru'
[ "$(rs_journal read | wc -l)" = 1 ] || fail "satu kejadian harus satu baris"
grep -Eq '^[0-9]{13}\|I\|Gaming\|Game   contoh baris baru$' "$rs_dir/events" || fail "format"
# Independent writers and the original stdin must survive rotation.
echo "sesi" > "$tmp/input"
dd if=/dev/zero bs=16384 count=1 2>/dev/null | tr '\000' x >> "$rs_dir/events"
echo >> "$rs_dir/events"
{
    rs_event I Gaming pertama &
    other=$!
    rs_event I Bypass kedua
    wait "$other"
    read -r word
} < "$tmp/input"
[ "$word" = sesi ] && [ -s "$rs_dir/events.old" ] && [ "$(wc -l < "$rs_dir/events")" = 2 ] || fail "rotasi"
# A different open description owns the lock. Bound the whole test as well:
# a regression to blocking flock must fail instead of hanging this suite.
(
    exec <"$rs_dir/events.lock"
    flock -n 0 || exit 1
    /system/bin/timeout 2 /system/bin/sh -eu -c '
        . ./module/journal.sh
        rs_dir=$1 rs_app=$2
        exec 7>"$rs_dir/qos"
        rs_event E Bypass "terkunci"
        printf lanjut >&7
        if rs_journal clear > "$rs_dir/answer"; then exit 1; fi
    ' test "$rs_dir" "$rs_app"
) || fail "pekerja tertahan atau hapus mengaku sukses"
[ "$(<"$rs_dir/qos")" = lanjut ] && grep -q terkunci "$rs_dir/answer" || fail "descriptor atau hasil kunci"
[ -s "$rs_dir/events.old" ] && [ "$(wc -l < "$rs_dir/events")" = 2 ] || fail "log berubah walau terkunci"
rs_event S Bypass pulih
rs_journal read > "$tmp/list"
grep -q '|S|Bypass|pulih' "$tmp/list" && grep -q '|W|Log|.*tidak lengkap' "$tmp/list" || fail "log setelah kunci lepas"
mkdir "$rs_app"
rs_journal read > "$tmp/list"
[ "$(grep -c '|APK|' "$tmp/list")" = 3 ] && ! grep -qE 'abaikan|palsu' "$tmp/list" || fail "sumber"
touch "$rs_dir/touch"
rs_journal clear >/dev/null
[ -e "$rs_dir/touch" ] && [ ! -e "$rs_dir/events" ] && [ ! -e "$rs_dir/events.old" ] && [ ! -e "$rs_dir/events.missed" ] || fail "hapus"
timeout() { return 1; }
rs_event W Boot uji
rs_journal read | grep -q '|W|Widget|' || fail "APK tidak menjawab"
if rs_journal clear >/dev/null; then fail "salah mengaku terhapus"; fi
[ -s "$rs_dir/events" ] || fail "catatan lama"
# Simulate a failed append (ENOSPC), then a real write denial. Neither must
# stop boot, erase the previous record or announce an unrecorded success.
( print() { return 1; }; rs_event S Boot penuh )
[ -s "$rs_dir/events.missed" ] && ! grep -q penuh "$rs_dir/events" || fail "ruang habis"
rm "$rs_dir/events.missed"
chmod 400 "$rs_dir/events"
rs_event S Boot ditolak
[ -s "$rs_dir/events.missed" ] && ! grep -q ditolak "$rs_dir/events" || fail "hak tulis ditolak"
rs_dir=$tmp/input
rs_event W Boot "Tidak bisa menulis"
echo "Log diagnostik OK"
