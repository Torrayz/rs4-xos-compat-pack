#!/system/bin/sh
# KernelSU runs this once, after sys.boot_completed.
set -eu
export PATH=/system/bin
case "$0" in */*) cd "${0%/*}" ;; esac
[ ! -e disable ] && [ ! -e remove ] || exit 0
# On any ROM: this start has made it, once the system proves to be steady.
/system/bin/sh ./bootguard.sh settled </dev/null >/dev/null 2>&1 &
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.build.version.incremental)" = 000470054 ] || exit 0
exec /system/bin/sh ./bootimage.sh boot </dev/null >/dev/null 2>&1
