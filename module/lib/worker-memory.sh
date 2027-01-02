# Only on request: charge each shared page proportionally. An installed
# worker must match the exact command and lock verified by worker_pid.
# The caller supplies /proc; unprivileged tests use a fixture directory.
worker_memory() {
    local ml= bp= wg= found=
    if worker_pid /dev/rs4-ml-focus focus.sh; then ml=$found; fi
    if worker_pid /dev/rs4-xarena-bypass bridge.sh; then bp=$found; fi
    if worker_pid /dev/rs4-widget widget.sh; then wg=$found; fi
    ps -A -o PID,PPID | awk -v root="$1" -v ml="$ml" -v bp="$bp" -v wg="$wg" '
        function size(kb, s) {
            s=sprintf("%.2f MiB", kb / 1024)
            sub(/\./, ",", s)
            return s
        }
        $1 ~ /^[0-9]+$/ {parent[$1]=$2}
        END {
            for (id in parent) {
                p=id
                while (p>1 && p!=ml && p!=bp && p!=wg && p in parent) p=parent[p]
                if (p<=1 || (p!=ml && p!=bp && p!=wg)) continue
                file=root "/" id "/smaps_rollup"
                while ((getline line < file)>0) {
                    if (line !~ /^Pss:/) continue
                    split(line, fields)
                    total[p]+=fields[2]
                    count++
                    break
                }
                close(file)
            }
            if (!count) {print "Proses modul belum terdeteksi. Coba lagi."; exit 1}
            print "Total RAM (PSS): " size(total[ml]+total[bp]+total[wg])
            print "Mesin gaming: " (ml ? size(total[ml]) : "Tidak aktif")
            print "Bypass XArena: " (bp ? size(total[bp]) : "Tidak aktif")
            print "Pekerja widget: " (wg ? size(total[wg]) : "Tidak aktif")
            print "Proses terukur: " count
            print "PSS membagi RAM bersama secara proporsional. Angka ini hanya mencakup proses latar modul dan dapat berubah saat bermain."
        }'
}
