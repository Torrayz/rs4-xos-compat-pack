'use strict';

// Doctor owns the existing page reader while open. Switching tabs replaces a
// request; no diagnostic timer, retained history, or concurrent home stream.
let doctorTab = 'doctor';
function finding(level, name, note, lead = false) {
  const row = node('div', undefined, lead ? 'verdict' : 'check');
  row.dataset.level = level;
  const content = node('span');
  if (!lead) row.append(node('i'));
  content.append(node('b', name), node('em', note));
  row.append(content);
  return row;
}

function conditionReport(f) {
  const get = key => numberIn(f, key);
  const batt = get('Suhu') / 10, board = get('Papan') / 1000, chip = get('SoC') / 1000;
  const temp = Math.max(heatGrade(batt, 40, 43), heatGrade(board, 46, 50), heatGrade(chip, 75, 83));
  function heatGrade(t, warm, hot) { return !(t > 0) ? 1 : t >= hot ? 2 : t >= warm ? 1 : 0; }
  const rows = [];
  const add = (rank, title, note) => rows.push([rank, title, note]);
  const available = get('MemAvailable') / 1048576;
  const [total, used] = (f.get('Simpan') || '').split(' ').map(Number);
  const disk = (total - used) / 1048576;
  const charge = get('Online'), gate = get('Jeda'), ma = get('Arus') / 1000;
  const limit = /^(\d+)%$/.exec(f.get('Batas pengisian') || '')?.[1];
  const detail = `Baterai ${unit(batt, ' °C', 1)} · Papan ${unit(board, ' °C', 1)} · Chip ${unit(chip, ' °C')}`;
  const charging = charge === 1 && ma > 100;
  add(temp, ['Suhu terkendali', 'Periksa suhu', 'HP panas'][temp], detail +
    (!(batt > 0 && board > 0 && chip > 0) ? '. Sebagian sensor tidak terbaca.' :
      temp ? charging ? '. Pengisian ikut menghasilkan panas. Istirahatkan HP sambil mengisi.' :
        chip >= 75 ? '. Chip sedang panas. Turunkan beban game atau hentikan pekerjaan berat.' :
          '. Kurangi kecerahan dan biarkan bodi dingin.' : '. Ini pembacaan saat ini.'));
  if (charge === 0) add(0, 'Charger terlepas', `${unit(get('Persen'), '%')} tersisa · arus ${unit(ma, ' mA')}.`);
  else if (charge !== 1 || ![0, 1].includes(gate) || !Number.isFinite(ma)) add(1, 'Daya belum terbaca', 'Periksa lagi setelah charger tersambung stabil.');
  else if (!charging && get('Persen') >= Number(limit || 100)) add(0, 'Batas cas tercapai', 'Pengisian dapat berhenti di batas yang kamu pilih.');
  else if (gate === 1) add(charging ? 1 : 0, 'Jeda pengisian diminta', charging ? 'Arus masih masuk. Periksa lagi sebentar.' : 'Baterai bisa ikut memasok daya saat beban tinggi. Jeda tidak dihitung sebagai gangguan charger.');
  else if (charging) add(0, 'Baterai sedang diisi', `${unit(ma, ' mA')} masuk ke baterai setelah dipakai HP.`);
  else if (f.has('Daya turun') && ma < 0) add(2, 'Baterai turun saat dicas', `${f.get('Daya turun')}. Kurangi beban, periksa suhu lalu sambungkan ulang kabel. Ini belum membuktikan adaptor rusak.`);
  else add(1, 'Charger terhubung', `${unit(ma, ' mA')} di baterai. Satu sampel belum cukup untuk menilai pengisian.`);
  if (charge === 1 && gate === 0 && get('Persen') < Number(limit || 100)) {
    const speed = f.get('Mode cas'), volts = get('VBUS') / 1000, throttle = get('Termal cas');
    const head = speed ? `Mode cas · ${speed}` : 'Pengisian';
    const lead = volts > 0 ? `Tegangan adaptor ${unit(volts, ' V', 1)}. ` : '';
    add(throttle > 0 ? 1 : 0, head, lead + (throttle > 0 ? 'Driver melaporkan pembatasan panas. Kurangi beban sambil menunggu suhu turun.' :
      speed === 'Hiper' ? 'Hiper adalah pilihan tercepat. Arus nyata mengikuti suhu, beban dan kapasitas baterai.' :
      speed ? 'Untuk pilihan tercepat, ketuk Hiper di animasi pengisian XOS.' : 'Mode kecepatan belum terbaca.'));
  }
  if (f.has('Pemulihan cas')) {
    const recovery = f.get('Pemulihan cas');
    add(/arus baterai berbalik/i.test(recovery) ? 1 : 0, 'Pemulihan pengisian', recovery);
  }
  add(!(available >= .9) || !(disk >= 3) ? 1 : 0, 'Ruang tersedia',
    `RAM ${unit(available, ' GiB', 1)} · Penyimpanan ${unit(disk, ' GiB', 1)}.` +
    (disk < 3 ? ' Sisakan ruang untuk berkas sementara.' : available < .9 ? ' RAM sempit. Tutup aplikasi yang tidak digunakan.' : ''));
  const services = ['Mesin gaming', 'Bypass', 'TranCharge', 'NFC', 'GVoice'];
  const check = services.filter(k => !f.get(k) || /belum|gagal/i.test(f.get(k)));
  add(check.length ? 1 : 0, 'Layanan RS4', check.length ? `Cek ${check.join(', ')} di Layanan modul dan Log diagnostik.` : 'Lima layanan terdeteksi. Siaga di luar game itu normal.');
  const colors = ['good', 'warm', 'hot'], count = rows.filter(r => r[0]).length;
  rows.sort((a, b) => b[0] - a[0]);
  return [finding(colors[rows[0][0]], count ? `${count} hal perlu dilihat` : 'Kondisi baik', 'Hasil sesaat · ketuk panah untuk memeriksa ulang.', true),
    ...rows.map(([level, title, note]) => finding(colors[level], title, note))];
}

function signalReport(f) {
  const rows = [];
  let risk = 0;
  for (const n of [1, 2]) {
    const get = k => f.get(k + n);
    if (!get('Slot') && !get('Kartu')) continue;
    if (get('Kartu') === 'ABSENT') { rows.push(finding('', `SIM ${n}`, 'Tidak ada kartu.')); continue; }
    const ims = get('IMS'), locked = get('Kunci'), radio = get('Radio');
    const lte = radio === 'LTE' || radio === 'LTE_CA', power = Number(get('Sinyal'));
    const weak = lte && power < -110;
    const signal = lte && Number.isFinite(power) ? ` · ${power} dBm` : '';
    const title = `SIM ${n} · ${lte ? '4G' : radio || '—'}${signal}`;
    let note, level = '';
    if (['1', '2', '3'].includes(get('Suara'))) {
      level = 'hot'; note = 'Layanan suara belum terdaftar. Cek sinyal dan mode pesawat.';
    } else if (ims === '1') {
      level = weak ? 'warm' : 'good'; note = lte ? 'Layanan suara IMS terdaftar di jaringan 4G.' : 'Layanan suara IMS terdaftar.';
    } else if (ims === '0') {
      level = locked === '1' ? 'hot' : 'warm';
      note = get('VoLTE') === '0' ? 'VoLTE mati.' : 'Suara 4G belum terdaftar.';
      note += locked === '1' ? ' Terkunci 4G saja: panggilan bisa gagal. Pilih jaringan otomatis.' :
        locked === '0' ? ' Telepon dapat beralih ke 2G jika tersedia.' : ' Periksa pilihan jaringan otomatis.';
    } else {
      note = 'Status IMS belum terbaca. Coba lagi saat sinyal stabil.';
    }
    if (get('Jalur IMS') === '1') note += ' Android menandai jalur IMS terpisah sebagai tidak berkuota.';
    if (weak) note += ' Sinyal 4G lemah.';
    if (level === 'hot') risk++;
    rows.push(finding(level, title, note));
  }
  if (!rows.length) throw new Error('Data SIM belum tersedia.');
  const internet = { sim1: 'SIM 1', sim2: 'SIM 2', wifi: 'Wi-Fi', vpn: 'VPN' }[f.get('Internet')];
  if (internet || f.has('Pilihan data')) rows.unshift(finding('', `Internet utama · ${internet || 'belum terbaca'}`,
    (f.has('Pilihan data') ? `Pilihan data seluler: SIM ${f.get('Pilihan data')}. ` : '') +
    'Jalur IMS untuk layanan operator. Biaya pulsa hanya bisa dipastikan lewat operator.'));
  return [finding(risk ? 'hot' : '', risk ? 'Panggilan bisa terganggu' : 'Jalur panggilan', 'Ikon 4G menunjukkan jaringan data. Telepon lewat 4G juga memerlukan registrasi suara.', true), ...rows];
}

function sleepReport(f) {
  const off = numberIn(f, 'Layar mati'), sleep = numberIn(f, 'Tidur'), loss = numberIn(f, 'Susut');
  if (!(off > 0 && sleep >= 0 && sleep <= off)) throw new Error('Belum ada catatan layar mati dari Android.');
  const ratio = 100 * sleep / off, rate = loss * 3600 / off;
  return [
    finding('', `Tidur nyenyak ${unit(ratio, '%')}`, `${span(sleep)} dari ${span(off)} layar mati saat memakai baterai.`, true),
    finding('', 'Pemakaian layar mati', `${unit(loss, '%')} · ${unit(numberIn(f, 'Konsumsi'), ' mAh')}` +
      (off >= 3600 && Number.isFinite(rate) ? ` · rata-rata ${unit(rate, '% per jam', 1)}` : '')),
    finding('', f.has('Sejak') ? `Sejak ${f.get('Sejak')}` : 'Periode statistik Android',
      'Gabungan semua sesi layar mati, bukan hanya tadi malam. Musik, hotspot atau unduhan bisa membuat HP tetap terjaga.'),
    finding('', 'Untuk perbandingan', 'Gunakan Monitor → Sesi baterai sebelum tidur dan saat bangun. Hindari cas atau restart di antaranya.'),
  ];
}

// ---- Smart analysis. Pure functions over the small history the page already
// has: no timers, no extra reads, no settings written. Every score or forecast
// names its inputs and marks missing data instead of filling it in.

const smartGrades = [[85, 'Sangat baik'], [70, 'Baik'], [55, 'Cukup'], [0, 'Perlu perhatian']];
const clamp100 = v => Math.max(0, Math.min(100, v));
const median = values => {
  const sorted = [...values].sort((a, b) => a - b), i = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[i] : (sorted[i - 1] + sorted[i]) / 2;
};
// D holds a rounded-down percentage. Use the exact V counters: even one
// connected sample can make a session mixed while D still says 0%.
function powerMode(m) {
  const c = m?.context, f = m?.facts;
  if (!c || !f || m.invalid || c.uncertain || Math.floor(100 * c.plugged / c.samples) !== f.plugged ||
      (!c.drains && f.drain > 0)) return '';
  if (!c.plugged) return 'battery';
  if (c.plugged < c.samples || (c.pauses && c.pauses < c.plugged)) return 'mixed';
  return c.pauses ? 'pause' : 'plugged';
}
// A mixed session can describe its own performance. Even identical counts
// do not tell us when the charger was present, so never pool two of them.
function powerGroup(m) {
  const mode = powerMode(m);
  return mode === 'mixed' ? '' : mode;
}
function batteryPace(m, mode = powerMode(m)) {
  if (mode !== 'battery' || m.context.drains < .8 * m.context.samples) return 0;
  return m.facts.drain;
}
function mixedPowerInfo(m) {
  if (powerMode(m) !== 'mixed') return null;
  const { samples, plugged, pauses } = m.context;
  const title = plugged < samples ? 'Daya campuran' : 'Jeda pengisian berubah';
  const note = `Charger terhubung pada ${plugged} dari ${samples} sampel.` +
    (pauses ? ` Dari sampel terhubung, ${pauses} mencatat permintaan jeda pengisian.` : '') +
    (m.mixed ? ' Setelan game juga berubah.' : '');
  return { title, note };
}
function fpsCoverage(m) {
  const g = m.peakSamples;
  if (!g || !m.context || !m.limits || g.total < m.mins * 8 || g.total > m.context.samples ||
      m.context.samples > m.limits.ticks) return false;
  const low = m.why.reduce((a, b) => a + b, 0);
  return m.low === Math.floor(100 * low / g.total) && g.low <= low && low - g.low <= g.total - g.count &&
    g.xos <= m.limits.xos && (g.count !== g.total || (g.fps === m.fps && m.limits.peak === m.goal));
}
function stableTarget(m) {
  return fpsCoverage(m) && m.peakSamples.total === m.peakSamples.count && !m.limits.drops;
}

function matchScore(match) {
  const basis = [], missing = [];
  const incomplete = () => ({ score: null, grade: 'Data belum cukup', level: '', basis, missing });
  if (!match || match.invalid || !(match.mins >= 3) || !(match.goal > 0 && match.fps > 0 && match.low >= 0 && match.low <= 100)) {
    missing.push('durasi atau data FPS yang valid');
    return incomplete();
  }
  let sum = 0, weight = 0;
  const add = (value, w, note) => {
    const points = clamp100(value) * w;
    sum += points;
    weight += w;
    basis.push(`${note} (${unit(points / 100, '', 1)}/${w})`);
  };
  add(100 - match.low, 35, `FPS <90% target di ${match.low}% sampel`);
  add(100 * match.fps / match.goal, 10, `Rata-rata ${match.fps}/${match.goal} FPS`);
  const pacing = framePacing(match), lim = match.limits, c = match.context;
  if (match.worst > 0) add(100 * match.worst / match.goal, 15, `1% terendah ${match.worst} FPS`);
  else missing.push('1% terendah');
  if (pacing?.adequate) add(100 - pacing.perMin * 8, 15, `Patah ≥50 ms ${unit(pacing.perMin, '/mnt', 1)}`);
  else missing.push('cakupan histogram ≥70%');
  // A global XOS display request can be from a different scene. Never
  // subtract it from the score or use its denominator for kernel samples.
  const known = lim && lim.ticks - (c?.kernelUnknown ?? 0);
  if (known > 0 && known >= lim.kernel && known >= .8 * lim.ticks && match.board > 0 && match.batt > 0) {
    const share = lim.kernel / known;
    const warm = Math.max(0, (match.board - 46) / 12, (match.batt - 40) / 8);
    add(100 - 50 * (Math.min(1, warm) + share), 15,
      `Papan/baterai ${match.board}/${match.batt} °C, batas kernel ${limitShare(lim.kernel, known)} sampel terbaca`);
  } else missing.push('suhu atau batas kernel');
  if (!fpsCoverage(match)) missing.push('cakupan FPS');
  const power = powerMode(match);
  if (!power) missing.push('status charger atau jeda yang valid');
  else if (power === 'battery') {
    const drain = batteryPace(match, power);
    if (drain > 0) add(100 - Math.max(0, drain - 400) / 11, 10, `Arus baterai ${drain} mA`);
    else missing.push('konsumsi baterai');
  }
  if (missing.length) return incomplete();
  // Any charger use excludes the ten energy points. Only the grade is
  // relative to the available weight, never the displayed points.
  const score = Math.round(sum / 100), percent = Math.round(sum / weight);
  return {
    score, grade: smartGrades.find(([min]) => percent >= min)[1] + (weight < 100 ? ' · tanpa konsumsi' : ''),
    level: percent >= 70 ? 'good' : percent >= 55 ? 'warm' : 'hot', basis, missing, weight,
  };
}

function scoreDetail(score) {
  if (score.score === null) return `Data kurang: ${score.missing.join(', ')}.`;
  const note = score.weight === 90 ? 'Charger sempat terhubung, jadi konsumsi baterai tidak dinilai. ' : '';
  return `${note}Rincian poin (dibulatkan): ${score.basis.join('; ')}.`;
}
function framePacing(match) {
  const late = match?.late;
  if (!late || match.invalid || !(match.worst > 0) || !(late.to > late.from) || !Array.isArray(late.spans)) return null;
  const { from, to } = late, f = match.frames, hits = match.hitches;
  // M stores whole minutes rounded down. H can give a later endpoint.
  const covered = f?.covered, adequate = covered >= Math.max(match.mins * 60, to) * .7 && f.total >= covered * 5;
  const inner = (to - from) * 0.15, first = from + inner, last = to - inner;
  let early = 0, middle = 0, end = 0;
  for (const [start, finish, count] of late.spans) {
    const center = (start + finish) / 2;
    if (center < first) early += count; else if (center > last) end += count; else middle += count;
  }
  const perMin = covered ? hits * 60 / covered : null;
  const level = !adequate ? '' : !hits ? 'good' : perMin >= 3 ? 'hot' : 'warm';
  const verdict = !adequate ? 'Cakupan terbatas atau belum diketahui.' :
    !hits ? 'Tidak ada patah ≥50 ms pada bagian terukur.' : perMin >= 3 ? 'Jeda ≥50 ms sering muncul.' : 'Jeda ≥50 ms terdeteksi.';
  const note = (f ? `${f.total} frame dalam ${covered} dtk, ${f.severe} jeda ≥100 ms. ` +
    (stableTarget(match) ? `${f.slow} frame melebihi dua interval target. ` : '') : '') +
    'Sebaran berdasarkan tengah rentang histogram, bukan waktu tepat atau penanda lobi.';
  return { level, verdict, hits, covered, adequate, perMin, early, middle, end, note };
}

function thermalForecast(match, peers = []) {
  const skip = text => ({ available: false, level: '', text });
  if (match?.beforeRenderer) return skip('Renderer sudah diganti. Perlu sesi baru untuk memperkirakan suhu.');
  const points = match?.points || [], n = points.length;
  if (n < 9 || !(match.mins >= 8) || !points.every(([fps, low, board]) =>
    fps > 0 && low > 0 && low <= fps && board >= 15 && board <= 70))
    return skip('Perlu ≥8 menit dan 9 titik suhu papan serta FPS yang valid.');
  if (match.invalid || match.mixed || !stableTarget(match) || !powerGroup(match) || !(match.batt > 0) ||
      points.some(p => p[2] > match.board) ||
      match.context.scene === 'mixed' || (match.limits.xos && match.context.scene !== 'game'))
    return skip('Perkiraan ditahan: target, mode, daya atau adegan game berubah atau belum terverifikasi. Permintaan layar XOS saja tidak membuktikan FPS turun.');
  // P contains maxima per bucket, not instantaneous temperatures. Use three
  // recent blocks; reject abrupt jumps, noisy loads and reversals.
  const width = Math.max(3, Math.ceil(n / 6)), tail = points.slice(-3 * width);
  const trend = k => [0, 1, 2].map(i => median(tail.slice(i * width, (i + 1) * width).map(p => p[k])));
  const [start, mid, end] = trend(2), [first, , last] = trend(0);
  const step = match.mins * width / n, slope = (end - start) / (2 * step);
  if (tail.some((p, i) => p[0] < match.goal * .65 || (i && Math.abs(p[2] - tail[i - 1][2]) > 3)) ||
      Math.abs(slope) > 1 || Math.abs(start + end - 2 * mid) > 2 || (mid - start) * (end - mid) < 0)
    return skip('Suhu atau beban berubah terlalu cepat untuk membuat perkiraan.');
  const rising = slope >= .08 && end > mid, falling = first - last >= match.goal * .05;
  const horizon = Math.min(5, Math.max(1, Math.floor(step)));
  const projected = rising ? end + slope * horizon : null;
  if (projected > 60 || end >= 60) return skip('Papan panas. Pantau suhu saat ini sebelum melanjutkan permainan.');
  const risk = end >= 50 || match.batt >= 45 || (rising && (falling || projected >= 50));
  const repeated = peers.filter(m => m.id !== match.id && comparableSession(match, m) && m.why[0] > 0).length;
  const text = `Median puncak papan ${start} → ${mid} → ${end} °C, FPS ${first} → ${last}. ` +
    (rising ? `Jika beban bertahan, sekitar ${unit(projected, ' °C', 1)} setelah ${horizon} mnt. ` : '') +
    (risk ? 'Perlu pantau suhu.' : 'Belum terlihat risiko panas yang kuat.') +
    (match.why[0] ? ` Batas kernel bertepatan dengan ${match.why[0]} sampel FPS rendah.` : '') +
    (repeated ? ` Juga tercatat di ${repeated} sesi sebanding.` : '');
  return { available: true, level: risk ? 'warm' : '', projected, slope, text,
    note: 'Perkiraan dari akhir sesi, bukan suhu sekarang atau waktu pasti throttling.' };
}

function appPatterns(history) {
  const list = (history || []).filter(m => !m.invalid && !m.beforeRenderer && m.app === history[0].app && m.mins >= 3 && m.reasons).slice(0, 15);
  const map = new Map();
  let bgMatches = 0, totalBg = 0;
  for (const m of list) {
    const bg = m.reasons.counts[2] || 0;
    if (bg > 0) bgMatches++;
    totalBg += bg;
    const app = m.reasons.app;
    if (!app || bg <= 0 || !m.reasons.overlap || !m.hitches) continue;
    let item = map.get(app);
    if (!item) map.set(app, item = { app, matches: 0, hitches: 0, windows: 0, lowSum: 0 });
    item.matches++;
    // Old S totals can cover several UIDs. Only A identifies the leading
    // UID's share and only if that UID mapped to a single package.
    item.hitches += m.reasons.hits;
    item.windows += m.reasons.overlap;
    item.lowSum += m.low;
  }
  const apps = [...map.values()].filter(x => x.matches >= 2).map(x => ({ ...x, low: x.lowSum / x.matches }))
    .sort((a, b) => b.matches - a.matches || b.hitches - a.hitches);
  return { apps, scanned: list.length, bgMatches, totalBg, note: 'Korelasi per rentang pengukuran, bukan bukti penyebab.' };
}

const networkLabels = { wifi: 'Wi-Fi', sim1: 'SIM 1', sim2: 'SIM 2' };
function observedPath(m) {
  const path = m.context?.path, f = m.facts;
  return f && Object.hasOwn(networkLabels, path) && path === (f.net === 'data' ? `sim${f.slot}` : f.net) ? path : '';
}
function networkReport(history) {
  const groups = new Map(), seen = new Set();
  let skipped = 0;
  for (const m of history || []) {
    if (m.beforeRenderer || m.app !== history[0].app || seen.has(m.id)) continue;
    seen.add(m.id);
    const f = m.facts, key = observedPath(m);
    if (!key || m.invalid || m.mixed || m.mins < 3 || f.count < 20 || !f.ping) { skipped++; continue; }
    let g = groups.get(key);
    if (!g) groups.set(key, g = { key, label: networkLabels[key], pings: [], highs: [], spreads: [] });
    g.pings.push(f.ping);
    g.highs.push(f.high);
    g.spreads.push(f.high - f.ping);
  }
  const list = [...groups.values()].map(g => {
    const ping = median(g.pings), high = median(g.highs), spread = median(g.spreads);
    const level = ping >= 150 ? 'hot' : high >= 150 || ping >= 80 ? 'warm' : '';
    return { key: g.key, label: g.label, sessions: g.pings.length, ping, high, spread, level };
  });
  const ranked = list.filter(g => g.sessions >= 2);
  const leader = key => {
    const [a, b] = [...ranked].sort((a, b) => a[key] - b[key]);
    return b && b[key] - a[key] >= 10 ? a : null; // RTT buckets are 10 ms wide.
  };
  const bestPing = leader('ping'), steadiest = leader('spread');
  const summary = ranked.length < 2 ? 'Perlu dua jalur, masing-masing ≥2 sesi game yang sama dan ≥20 sampel per sesi.' :
    (bestPing ? `Median P50 terendah: ${bestPing.label}.` : 'P50 belum berbeda jelas.') + ' ' +
    (steadiest ? `Selisih P90−P50 terkecil: ${steadiest.label}.` : 'Sebaran belum berbeda jelas.');
  return { groups: list, bestPing, steadiest, skipped, summary,
    note: 'Estimasi RTT TCP, bukan ping server game. Jalur bisa berubah di sela sampel. Pemilihan jaringan tetap manual.' };
}

// Change one variable only. Never pool a target switch, a mixed charging
// window, an unknown profile or a different XArena / touch mode.
function comparableSession(a, b, key) {
  if (!a || !b || a.app !== b.app || a.goal !== b.goal || Math.min(a.mins, b.mins) * 2 < Math.max(a.mins, b.mins)) return false;
  for (const m of [a, b]) {
    if (m.invalid || m.mixed || m.beforeRenderer || !stableTarget(m) || !powerGroup(m) || m.mins < 3 ||
        !m.facts?.profile || ![60, 70, 80, 90, 100].includes(m.facts.scale) ||
        !['Hemat Daya', 'Seimbang', 'Performa', 'Ekstrem'].includes(m.mode) ||
        m.limits.unknown > .2 * m.limits.ticks || m.context.kernelUnknown + m.limits.kernel > m.limits.ticks ||
        m.context.scene === 'mixed' || (m.limits.xos > 0 && m.context.scene !== 'game')) return false;
  }
  return a.facts.profile === b.facts.profile && a.context.touch === b.context.touch && powerGroup(a) === powerGroup(b) &&
    Object.keys(traits).every(k => k === key || trait(a, k) === trait(b, k));
}
function adaptivePlan(match, list, scales) {
  if (!comparableSession(match, match) || scales?.get(match.app) !== match.facts.scale) return null;
  const currentScore = matchScore(match);
  if (currentScore.score === null) return null;
  const usable = (list || []).map(m => ({ m, result: matchScore(m) }))
    .filter(({ result }) => result.weight === currentScore.weight);
  if (usable.length < 4) return null;
  const options = [];
  for (const key of ['scale', 'heat', 'clean']) {
    if (key === 'scale' && match.facts.profile !== 'custom') continue;
    const groups = new Map();
    for (const { m, result } of usable) {
      if (!comparableSession(match, m, key)) continue;
      const value = m.facts[key];
      if (!groups.has(value)) groups.set(value, []);
      groups.get(value).push({ ...m, score: result.score });
    }
    if (groups.size < 2) continue;
    const stats = [...groups].map(([value, ms]) => ({
      value, list: ms, n: ms.length,
      score: median(ms.map(m => m.score)), low: median(ms.map(m => m.low)), fps: median(ms.map(m => m.fps)),
    })).filter(s => s.n >= 2);
    if (stats.length < 2) continue;
    stats.sort((a, b) => b.score - a.score || a.low - b.low);
    const best = stats[0], current = stats.find(s => s.value === match.facts[key]);
    if (!current || best === current || best.low > current.low || best.fps < current.fps || best.score - current.score < 6) continue;
    if (best.list.some(m => m.board >= 55 || m.batt >= 46) ||
        (key === 'heat' && best.value === 'open' && (match.board >= 50 || match.batt >= 43))) continue;
    const separation = Math.min(...best.list.map(m => m.score)) - Math.max(...current.list.map(m => m.score));
    if (separation <= 0) continue;
    const confidence = Math.min(best.n, current.n) >= 4 && separation >= 6 ? 'tinggi' : 'sedang';
    options.push({ key, value: best.value, best, current, confidence, weight: currentScore.weight,
      gain: Math.round(best.score - current.score), lowGain: Math.round(current.low - best.low) });
  }
  if (!options.length) return null;
  options.sort((a, b) => b.gain - a.gain || b.lowGain - a.lowGain);
  return options[0];
}

function healthReport(f) {
  const count = Number(f.get('Laporan') || 0);
  if (!f.has('Terakhir') || !f.has('Status'))
    return [
      finding('', 'Belum ada pemeriksaan kesehatan', 'Cek otomatis berjalan paling sering sekali per 7 hari saat HP siaga, dingin, dicas, layar mati, tanpa game atau bypass aktif. Maksimal 12 ringkasan mingguan tersimpan di HP.', true),
      finding('', 'Pemeriksaan manual', 'Tekan Periksa sekarang di luar game, saat jeda pengisian tidak aktif. Hasil manual disimpan terpisah.'),
    ];
  const status = {
    baik: ['good', 'Kondisi baik'], perhatian: ['warm', 'Ada yang perlu dipantau'],
    'data terbatas': ['', 'Data sebagian tidak tersedia'],
  }[f.get('Status')] || ['', 'Ringkasan kesehatan'];
  const rows = [finding(status[0], status[1], `${f.get('Terakhir')} · ${f.get('Sumber') || 'tidak diketahui'} · ${count} ringkasan mingguan. Cek manual hanya mengganti hasil manual terakhir.`, true)];
  for (const key of ['Baterai', 'Pengisian', 'RAM', 'Tren', 'Sensor', 'Penyimpanan', 'Saran'])
    if (f.has(key)) rows.push(finding(key === 'Saran' && f.get('Status') === 'perhatian' ? 'warm' : '', key, f.get(key)));
  return rows;
}

function gameReport(output) {
  const fields = parse(output);
  const history = parseHistory(output).filter(m => m.mins >= 3 && m.goal > 0);
  const last = history[0];
  if (!last) return [finding('', 'Belum ada match yang cukup panjang', 'Main minimal tiga menit, lalu periksa lagi.', true)];
  const peers = history.filter(m => m === last || comparableSession(last, m)).slice(0, 5);
  const heated = peers.filter(m => m.why[0] > 0 && m.why[0] === Math.max(...m.why)).length;
  const slow = peers.filter(m => m.facts?.ping > 0 && m.facts.high >= 150).length;
  const low = mean(peers, 'low');
  const rows = [
    finding('', last.name, `${peers.length} match terakhir dengan target rata-rata ${last.goal} FPS · rata-rata ${unit(mean(peers, 'fps'), ' FPS')}`, true),
    finding(low >= 20 ? 'warm' : 'good', `FPS <90% target di ${unit(low, '%')} sampel`, peers.length < 2 ? 'Belum ada pembanding yang sesuai.' : 'Rata-rata ditimbang menurut durasi tiap match. Lobi dan loading bisa ikut terhitung.'),
    finding(heated ? 'warm' : '', 'Panas saat main', `Puncak papan ${unit(Math.max(...peers.map(m => m.board)) || NaN, ' °C')} · baterai ${unit(Math.max(...peers.map(m => m.batt)) || NaN, ' °C')}. ${heated ? `Batas kernel paling sering tercatat saat FPS turun pada ${heated} match. Saran tindak lanjut ada di halaman Gaming.` : 'Batas CPU/GPU bukan petunjuk utama yang tercatat.'}`),
  ];
  if (last.limits) {
    const { ticks, xos, unknown, drops, peak } = last.limits;
    rows.push(finding('', 'Batas layar XOS · match terakhir',
      `Permintaan XOS: ${limitShare(xos, ticks - unknown)}. Target tertinggi ${peak} FPS. Turun dari ≥90 ke ≤60 FPS: ${drops} kali. Ini bukan pengukuran Hz layar atau bukti penurunan FPS.`));
    const p = fpsCoverage(last) && last.peakSamples;
    if (p) rows.push(finding('', `Saat target ${peak} FPS`, `${p.fps} FPS rata-rata (${p.count}/${p.total} sampel). FPS rendah: ${p.low}. Permintaan XOS aktif: ${p.xos}, bersamaan dengan FPS rendah: ${p.both}.`));
  }
  if (slow) rows.push(finding('warm', 'Latensi TCP tinggi', `P90 mencapai ≥150 ms di ${slow} match. Bandingkan jaringan di tempat yang sama.`));
  const diff = compare(history);
  if (diff) {
    const [key, format] = traits[diff.key];
    rows.push(finding('', `${key}: ${format(diff.before.value)} → ${format(diff.after.value)}`,
      `FPS rata-rata ${diff.before.fps} → ${diff.after.fps}. ${diff.sure ? 'Bandingkan juga adegan dan suhu.' : 'Sampel masih sedikit.'}`));
  }
  const score = matchScore(last);
  rows.push(finding(score.level, 'Skor performa match terakhir',
    `${score.score === null ? '' : `${score.score}/${score.weight} · `}${score.grade}. ${scoreDetail(score)}`));
  const mixed = mixedPowerInfo(last);
  if (mixed) rows.push(finding('', mixed.title, mixed.note));
  const forecast = thermalForecast(last, peers.filter(m => m.id !== last.id));
  rows.push(finding(forecast.level || '', 'Perkiraan suhu', forecast.available ? `${forecast.text} ${forecast.note}` : forecast.text));
  const pacing = framePacing(last);
  rows.push(finding(pacing?.level || '', 'Irama frame', pacing ?
    `${pacing.verdict} ${pacing.hits ? `${pacing.hits} patah${pacing.covered ? `, ${unit(pacing.perMin, ' per mnt', 1)}` : ''}; awal ${pacing.early}, tengah ${pacing.middle}, akhir ${pacing.end}. ` : ''}${pacing.note}` :
    'Data patah frame belum tersedia untuk match ini.'));
  const patterns = appPatterns(history);
  if (patterns.apps.length) {
    for (const app of patterns.apps.slice(0, 3))
      rows.push(finding(app.matches >= 2 ? 'warm' : '', `${gameName(app.app)} saat patah`,
        `Paling sibuk di ${app.matches} match. Ada ${app.windows} rentang dengan patah dan FPS rendah · rata-rata ${unit(app.low, '% sampel FPS rendah', 0)}. ${patterns.note}`));
  } else rows.push(finding('', 'Pola aplikasi latar', patterns.scanned ? 'Belum ada pola berulang yang bisa dikaitkan dengan satu aplikasi.' : 'Belum ada match dengan catatan patah aplikasi.'));
  const network = networkReport(history);
  for (const g of network.groups)
    rows.push(finding(g.level, `Jaringan ${g.label}`, `${g.sessions} sesi · median P50 ${unit(g.ping, ' ms')}, P90 ${unit(g.high, ' ms')}, selisih per sesi ${unit(g.spread, ' ms')}.`));
  rows.push(finding('', 'Perbandingan jaringan', `${network.summary} ${network.note}` +
    (network.skipped ? ` ${network.skipped} sesi dilewati karena jalur atau sampel belum pasti.` : '')));
  // Doctor only requests history. Check live support and settings in Gaming.
  const advice = mixed ? 'Sesi ini tidak dipakai untuk membandingkan setelan karena kondisi daya berubah.' :
    diff?.sure ? 'Ada dua setelan dengan pembanding. Buka Gaming untuk memeriksa dukungan perangkat, skor dan saran.' :
    'Keyakinan rendah. Perlu minimal dua match per setelan, target tetap, mode dan kondisi daya sebanding.';
  rows.push(finding('', 'Adaptive Game Optimizer', advice));
  if (fields.has('Pemeliharaan')) rows.push(finding('', 'Pemeliharaan terakhir', fields.get('Pemeliharaan')));
  if (fields.has('Pemulihan')) rows.push(finding('', 'Pemulihan pekerja', fields.get('Pemulihan')));
  if (fields.has('Pemulihan cas')) rows.push(finding('', 'Pemulihan pengisian', fields.get('Pemulihan cas')));
  return rows;
}

function readDoctor() {
  const tab = doctorTab, turn = ++loads, box = el('diagnosis');
  stream++;
  if (document.hidden || suspended) return;
  delete document.body.dataset.busy;
  choose(el('doctorTabs'), tab);
  doctor.scrollTop = 0;
  box.replaceChildren(node('p', 'Membaca data HP…', 'empty'));
  el('doctorRead').disabled = true;
  el('healthNow').hidden = tab !== 'health';
  el('healthNow').disabled = true;
  const parts = [];
  let failed = false;
  listen(['page', tab], (name, code, text) => {
    if (turn !== loads || !doctor.open || name === 'go') return;
    if (code) failed = true;
    else parts.push(text);
  }, code => {
    if (turn !== loads || !doctor.open || document.hidden || suspended) return;
    el('doctorRead').disabled = false;
    el('healthNow').disabled = tab !== 'health';
    try {
      if (code || failed || parts.length !== (tab === 'doctor' ? 2 : 1)) throw new Error('Data belum tersedia. Ketuk panah untuk mencoba lagi.');
      const output = parts.join('\n');
      const rows = tab === 'coach' ? gameReport(output) :
        ({ doctor: conditionReport, signal: signalReport, rest: sleepReport, health: healthReport })[tab](parse(output));
      box.replaceChildren(...rows);
    } catch (error) {
      box.replaceChildren(node('p', error.message, 'empty'));
      webIssue(`Pemeriksaan ${tab} belum berhasil`);
    }
  });
}

function installDoctor() {
  el('doctorOpen').onclick = () => {
    doctorTab = 'doctor';
    doctor.showModal();
    readDoctor();
  };
  doctor.onclose = () => {
    el('diagnosis').replaceChildren();
    load();
  };
  el('doctorRead').onclick = readDoctor;
  el('healthNow').onclick = async () => {
    el('healthNow').disabled = true;
    el('diagnosis').replaceChildren(node('p', 'Memeriksa HP saat siaga…', 'empty'));
    try { await run('health', 'manual'); } catch (error) { webIssue('Pemeriksaan kesehatan manual belum berhasil'); toast?.(error.message, true); }
    if (doctor.open && doctorTab === 'health') readDoctor();
  };
  onChoice(el('doctorTabs'), tab => { if (tab !== doctorTab) { doctorTab = tab; readDoctor(); } });
}
