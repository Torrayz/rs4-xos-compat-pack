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
            echo 'Broadcast completed: result=1, data="RS4:1798639946123|W|APK|Koneksi putus;abaikan;1798639946210|E|APK|Kesalahan;1798639946210|I|Boot|palsu"' ;;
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
mkdir "$rs_app"
rs_journal read > "$tmp/list"
[ "$(grep -c '|APK|' "$tmp/list")" = 2 ] && ! grep -qE 'abaikan|palsu' "$tmp/list" || fail "sumber"
touch "$rs_dir/touch"
rs_journal clear >/dev/null
[ -e "$rs_dir/touch" ] && [ ! -e "$rs_dir/events" ] && [ ! -e "$rs_dir/events.old" ] || fail "hapus"
timeout() { return 1; }
rs_event W Boot uji
rs_journal read | grep -q '|W|Widget|' || fail "APK tidak menjawab"
if rs_journal clear >/dev/null; then fail "salah mengaku terhapus"; fi
[ -s "$rs_dir/events" ] || fail "catatan lama"
rs_dir=$tmp/input
rs_event W Boot "Tidak bisa menulis"
echo "Log diagnostik OK"
