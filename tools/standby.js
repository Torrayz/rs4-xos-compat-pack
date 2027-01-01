// Offline, on demand: dumpsys batterystats -c --history | bun tools/standby.js
// Android checkin v9. Keep only classifications, never print raw history or UIDs.
import {createInterface} from 'node:readline';

function category(tag, transport) {
    if (/abort:/i.test(tag)) return 'abort';
    if (/DPMAIF_AP|CCIF_AP_DATA/.test(tag)) return 'modem';
    if (/mt6397-rtc/.test(tag)) return 'rtc';
    if (/XmppLifecycleWorker/.test(tag)) return 'message';
    if (/local\.rs4\.|rs4-appcode/.test(tag)) return 'rs4';
    // Ecn carries a transport number, not an app UID. Wi-Fi on (+W) and
    // using Wi-Fi as the default network (Ecn) are different things.
    if (tag === '"CONNECTED"' || tag === 'CONNECTED') {
        if (transport === '0') return 'cell';
        if (transport === '1') return 'wifi';
    }
    return 'other';
}

// The event timestamp is a delta, including time spent suspended. Wall-clock
// anchors are for the label only. Discard intervals crossing a discontinuity.
export async function* standby(lines) {
    const tags = new Map(), jobs = new Set();
    let wall, state = {}, off, episode;
    function reset() {
        wall = off = episode = undefined;
        state = {};
        jobs.clear();
    }
    function finishEpisode() {
        if (!episode) return;
        if (episode.reason === 'rtc') off.rtcAwake += episode.ms;
        else off[episode.message ? 'withJob' : 'withoutJob'].push(episode.ms);
        episode = undefined;
    }
    for await (const line of lines) {
        if (line.startsWith('9,hsp,')) {
            const entry = /^9,hsp,(\d+),(-?\d+),(.*)$/.exec(line);
            if (entry) tags.set(entry[1], category(entry[3], entry[2]));
            continue;
        }
        if (!line.startsWith('9,h,')) continue;
        // Tags can be inline instead of indexed, and contain commas.
        const fields = line.replace(/=([-\w]+):("(?:[^"\\]|\\.)*")/g,
            (_, id, tag) => '=' + id + ':@' + category(tag, id)).split(',');
        const [delta, marker, ...clock] = fields[2].split(':');
        if (!/^\d+$/.test(delta) || (marker === 'TIME' && !/^\d{13}$/.test(clock[0]))) {
            reset();
            continue;
        }
        const ms = Number(delta);
        if (marker && marker !== 'TIME') reset();
        if (wall !== undefined) wall += ms;
        if (off) {
            off.ms += ms;
            if (state.r) {
                off.awake += ms;
                if (jobs.size) off.message += ms;
                if (episode) {
                    episode.ms += ms;
                    if (ms && jobs.size) episode.message = true;
                }
            }
            if (state.di === 'full') off.doze += ms;
            if (state.W) off.wifiOn += ms;
            if (state.net === 'cell') off.cell += ms;
            if (state.net === 'wifi') off.wifi += ms;
            if (state.ps) off.saver += ms;
            if (state.Pcn === 'lte') off.lte += ms;
            if (state.Pss === '4') off.signal4 += ms;
        }
        if (marker) {
            if (/:TIME:\d{13}$/.test(fields[2])) {
                const time = Number(clock.at(-1));
                if (off && Math.abs(time - wall) > 1000) off = episode = undefined;
                wall = time;
            }
            continue;
        }
        const screenOn = fields.includes('+S');
        let screenOff = false, resume = false, reason;
        for (let i = 3; i < fields.length; i++) {
            const [key, value] = fields[i].split('=');
            if (key === '-S') screenOff = true;
            else if (/^[+-](r|BP|ch|W|ps)$/.test(key)) {
                if (key === '+r' && !state.r) resume = true;
                if (key === '-r') finishEpisode();
                state[key.slice(1)] = key[0] === '+';
            } else if (/^(Bl|Bt|Bp|Bs|Pcn|Pss|di)$/.test(key)) {
                state[key] = value;
            } else if (value && /^(wr|Ecn|[+-]?Ejb|\+Elw|\+w|\+Eal)$/.test(key)) {
                const tag = tags.get(value) ?? value.split(':@')[1];
                if (key === 'Ecn') state.net = tag;
                if (key.endsWith('Ejb') && tag === 'message') {
                    if (key === '-Ejb') jobs.delete(value);
                    else jobs.add(value);
                }
                if (!off || screenOn) continue;
                if (!tag) off.unresolved++;
                if (key === 'wr' && tag === 'abort') off.aborts++;
                if (key === 'wr' && tag && tag !== 'abort') {
                    off.reasons++;
                    if (tag === 'modem') off.modem++;
                    if (tag === 'rtc') off.rtc++;
                    reason = tag;
                }
                if (key === '+Elw') {
                    off.longLocks++;
                    if (tag === 'message') off.messageLocks++;
                }
                if (tag === 'rs4' && key.startsWith('+')) off.rs4++;
            }
        }
        if (state.BP || state.ch || state.Bp !== 'n' || state.Bs !== 'd') {
            // Never count just the unplugged tail of an interrupted session.
            off = episode = undefined;
        } else if (screenOff && wall && state.Bl !== undefined && state.r !== undefined) {
            episode = undefined;
            off = {start:wall, level:+state.Bl, temp:+state.Bt / 10, ms:0, awake:0, message:0,
                doze:0, wifiOn:0, cell:0, wifi:0, saver:0, lte:0, signal4:0, reasons:0, modem:0,
                rtc:0, rtcAwake:0, aborts:0, rs4:0, longLocks:0, messageLocks:0, unresolved:0,
                withJob:[], withoutJob:[]};
        } else if (off && screenOn) {
            finishEpisode();
            off.endLevel = +state.Bl;
            if (off.ms > 0 && off.level <= 100 && off.endLevel >= 0 && off.endLevel <= off.level) yield off;
            off = undefined;
        } else if (off && resume && (reason === 'modem' || reason === 'rtc')) {
            // Only associate a wake reason on the same record as +r. End at
            // -r or screen-on, whichever comes first. This is not CPU attribution.
            episode = {ms:0, message:false, reason};
        }
    }
}

function group(times) {
    if (!times.length) return '0/–';
    times.sort((a,b) => a-b);
    const mid = Math.floor(times.length/2);
    const median = times.length % 2 ? times[mid] : (times[mid-1]+times[mid])/2;
    return `${times.length}/${(median/1000).toFixed(1)}s`;
}

if (import.meta.main) {
    const lines = createInterface({input:process.stdin});
    let count = 0;
    for await (const s of standby(lines)) {
        if (s.ms < 3600000) continue;
        const pct = t => (100*t/s.ms).toFixed(1) + '%';
        const min = t => (t/60000).toFixed(1);
        const start = new Date(s.start).toLocaleString('id-ID', {timeZone:'Asia/Jakarta'});
        const rate = ((s.level-s.endLevel)*3600000/s.ms).toFixed(2);
        console.log(`${start} WIB · ${min(s.ms)} mnt · ${s.level}→${s.endLevel}% · ${rate} poin/jam · awal ${s.temp || '?'} °C`);
        console.log(`  Tidur ${pct(s.ms-s.awake)} · terjaga ${min(s.awake)} mnt · Doze penuh ${pct(s.doze)} · hemat ${pct(s.saver)}`);
        console.log(`  Jaringan utama: seluler ${pct(s.cell)}, Wi-Fi ${pct(s.wifi)}, lain/? ${pct(s.ms-s.cell-s.wifi)} · Wi-Fi menyala ${pct(s.wifiOn)}`);
        console.log(`  LTE ${pct(s.lte)} · sinyal tingkat 4 ${pct(s.signal4)} · alasan modem ${s.modem}/${s.reasons} · RTC ${s.rtc} (${min(s.rtcAwake)} mnt) · abort ${s.aborts}`);
        console.log(`  Koneksi pesan ∩ terjaga ${min(s.message)} mnt · kunci panjang pesan/total ${s.messageLocks}/${s.longLocks} · penanda RS4 ${s.rs4}`);
        console.log(`  Bangun bersama modem (jumlah/median): dengan pekerjaan ${group(s.withJob)}, tanpa ${group(s.withoutJob)}`);
        if (s.unresolved) console.log(`  Data tidak lengkap: ${s.unresolved} penanda tak dikenal.`);
        count++;
    }
    if (!count) console.log('Tidak ada sesi utuh ≥1 jam tanpa charger, atau riwayat tidak tersedia.');
}
