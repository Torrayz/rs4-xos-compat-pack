#!/system/bin/sh
# Runs once, when the ZIP is installed from the manager. Every check is made
# before anything is put in place: an unknown phone or ROM is turned away.
ui_print " "
ui_print "  RS4 XOS Compatibility Pack"
ui_print "  itel RS4 (itel-S666LN) • XOS 17 build 000470054"
ui_print " "
[ "$KSU" = true ] || abort "! Perlu ReSukiSU atau KernelSU. Tidak ada yang dipasang."
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ] ||
    abort "! Ini bukan itel RS4 ($(getprop ro.product.vendor.device)). Tidak ada yang dipasang."
[ "$(getprop ro.build.version.incremental)" = 000470054 ] ||
    abort "! ROM ini build $(getprop ro.build.version.incremental), paket ini hanya untuk 000470054. Tidak ada yang dipasang."
for id in rs4_ml_focus rs4_xarena_bypass rs4_xos_nfc rs4_charge_limit rs4_trancharge_fix xarena_gvoice_fix; do
    for base in /data/adb/modules /data/adb/modules_update; do
        [ ! -d "$base/$id" ] || [ -e "$base/$id/disable" ] || [ -e "$base/$id/remove" ] ||
            abort "! Modul terpisah $id masih aktif dan isinya sudah ada di paket ini. Matikan dulu supaya tidak rangkap."
    done
done
ui_print "- Mencocokkan ROM, driver dan isi paket"
(cd "$MODPATH" && /system/bin/sh ./check.sh) || abort "! Ada komponen yang berbeda dari yang diuji. Tidak ada yang dipasang."
set_perm_recursive "$MODPATH" 0 0 0755 0644
for f in "$MODPATH"/*.sh; do set_perm "$f" 0 0 0755; done
# A new version starts with a clean slate, see bootguard.sh.
rm -f /data/adb/rs4-compat-settings/boot.try /data/adb/rs4-compat-settings/boot.hold
KSU_MODULE=rs4_compat_pack /data/adb/ksud module config delete override.description </dev/null >/dev/null 2>&1
ui_print "- Siap. Restart HP, lalu buka kuncinya."
ui_print " "
ui_print "  DWYOR: pakai dengan risiko sendiri. Siapkan cadangan."
ui_print "  Kalau HP dua kali gagal menyala, paket ini mematikan"
ui_print "  dirinya sendiri. Cara manual: tekan volume bawah berkali-kali"
ui_print "  saat logo muncul (Safe Mode KernelSU)."
ui_print " "
