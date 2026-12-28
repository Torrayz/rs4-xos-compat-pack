#!/system/bin/sh
# Root, idle phone: start both workers of a staged pack for two seconds in a
# private copy of their runtime folder. The live workers keep running.
set -eu
stage=${1:?folder}
[ "$(id -u)" = 0 ] || exit 1
for f in focus bridge; do
    t=/dev/rs4-start-$f; rm -rf "$t"; mkdir "$t"; cp -a "$stage"/. "$t/"
    sed -i -e "s|^run=/dev/rs4-[a-z-]*|run=$t/run|" -e "s|^cpu_run=.*|cpu_run=$t/run|" -e "s|^tb_run=.*|tb_run=$t/run|" -e "s|^pl_run=.*|pl_run=$t/run|" "$t"/*.sh
    mkdir "$t/run"
    for n in 0 -10; do
        ( [ "$n" = 0 ] || renice -n "$n" -p "$$" >/dev/null; exec sh -x "$t/$f.sh" ) </dev/null >"$t/log" 2>&1 & p=$!
        sleep 3
        if [ -d "/proc/$p" ] && [ -s "$t/run/status" ]; then echo "$f mulai: nice=$(sed 's/.*) //' /proc/$p/stat | cut -d' ' -f17) $(cat "$t/run/status")"
        else echo "$f GAGAL"; tail -n 5 "$t/log"; ok=0; fi
        kill -TERM "$p" 2>/dev/null || :; sleep 1.2; rm -f "$t/run/status"
    done
    rm -rf "$t"
done
[ "${ok:-1}" = 1 ]
