#!/system/bin/sh
set -eu
case "$0" in
    */*) cd "${0%/*}" ;;
esac
if [ "$(/system/bin/getprop sys.user.0.ce_available)" != true ]; then
    echo "Buka kunci HP dulu."
    exit 1
fi
exec /system/bin/sh "$(pwd -P)/voice.sh"
