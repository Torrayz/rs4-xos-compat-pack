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
    add(/turun|lebih rendah/i.test(recovery) ? 1 : 0, 'Pemulihan pengisian', recovery);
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
const weightedMean = (list, key) => {
  const total = list.reduce((sum, m) => sum + m.mins, 0);
  return total > 0 ? list.reduce((sum, m) => sum + m[key] * m.mins, 0) / total : 0;
};

function matchScore(match) {
  if (!match || !(match.mins > 0) || !(match.goal > 0))
    return { score: null, grade: 'Data belum cukup', level: '', basis: [], missing: ['Durasi atau target FPS belum terbaca.'] };
  const basis = [], missing = [];
  let sum = 0, weight = 0;
  const add = (value, w, note) => { sum += clamp100(value) * w; weight += w; basis.push(note); };
  const low = clamp100(Number(match.low) || 0), stable = 100 - low;
  add(stable, 45, `Waktu di bawah target ${Math.round(low)}% (bobot 45)`);
  if (Number.isFinite(match.worst) && match.worst > 0) {
    add(match.worst / match.goal * 100, 15, `1% terendah ${match.worst} dari ${match.goal} FPS (bobot 15)`);
  } else {
    add(stable, 15, '1% terendah belum ada; waktu di bawah target dipakai (bobot 15)');
    missing.push('1% terendah');
  }
  if (match.late && match.late.to > match.late.from && Array.isArray(match.late.spans)) {
    const hits = match.late.spans.reduce((a, s) => a + (s[2] || 0), 0);
    const perMin = hits / ((match.late.to - match.late.from) / 60);
    add(100 - perMin * 8, 15, `Patah ${hits} kali dalam ${Math.round((match.late.to - match.late.from) / 60)} mnt tercatat (bobot 15)`);
  } else if (Number.isFinite(match.hitches)) {
    add(100 - match.hitches / Math.max(1, match.mins) * 8, 15, `Patah ${match.hitches} kali (bobot 15)`);
  } else {
    add(stable, 15, 'Data patah frame belum ada; waktu di bawah target dipakai (bobot 15)');
    missing.push('patah frame');
  }
  const why = Array.isArray(match.why) ? match.why : [], totalWhy = why.reduce((a, b) => a + (b || 0), 0);
  const heatShare = totalWhy > 0 ? (why[0] || 0) / totalWhy : 0;
  let limit = 0;
  if (match.limits?.ticks > 0) {
    const known = Math.max(1, match.limits.ticks - (match.limits.unknown || 0));
    limit = Math.max(match.limits.kernel / known, match.limits.xos / known);
  }
  add(100 - heatShare * 60 - clamp100(limit) * 40, 15,
    `Tekanan panas ${Math.round(heatShare * 100)}% dari penurunan FPS${limit ? `, batas ${Math.round(limit * 100)}% sampel` : ''} (bobot 15)`);
  if (!(match.board > 0)) missing.push('suhu papan');
  if (match.facts && match.facts.drain > 0) {
    add(100 - Math.max(0, match.facts.drain - 400) / 11, 10, `Konsumsi ${match.facts.drain} mA saat memakai baterai (bobot 10)`);
  } else if (match.facts) {
    add(70, 10, `Konsumsi belum terukur jelas${match.facts.plugged ? ` (${match.facts.plugged}% waktu di charger)` : ''} (bobot 10)`);
    missing.push('konsumsi baterai');
  } else {
    missing.push('konsumsi baterai');
  }
  const score = Math.round(sum / (weight || 1));
  return {
    score, grade: smartGrades.find(([min]) => score >= min)[1], level: score >= 70 ? 'good' : score >= 55 ? 'warm' : 'hot',
    basis, missing: [...new Set(missing)],
  };
}

function framePacing(match) {
  if (!match) return null;
  const late = match.late && match.late.to > match.late.from && Array.isArray(match.late.spans) ? match.late : null;
  const hasWorst = Number.isFinite(match.worst) && match.worst > 0;
  if (!late && match.hitches === undefined && !hasWorst) return null;
  const covered = late ? late.to - late.from : Math.max(1, match.mins * 60);
  const hits = late ? late.spans.reduce((a, s) => a + (s[2] || 0), 0) : (match.hitches || 0);
  const from = late ? late.from : 0, to = late ? late.to : covered;
  const inner = (to - from) * 0.15, first = from + inner, last = to - inner;
  let early = 0, middle = 0, end = 0;
  if (late) {
    for (const [start, finish, count] of late.spans) {
      const center = (start + finish) / 2;
      if (center < first) early += count; else if (center > last) end += count; else middle += count;
    }
  } else middle = hits;
  const perMin = hits / Math.max(1 / 60, covered / 60);
  let level = 'good', verdict;
  if (!hits) verdict = 'Tidak ada patah 50 ms atau lebih yang tercatat.';
  else if (middle === 0) { level = 'warm'; verdict = 'Patah hanya di awal atau akhir, biasanya lobi atau loading.'; }
  else if (perMin >= 3) { level = 'hot'; verdict = 'Patah sering terjadi saat permainan berjalan.'; }
  else { level = 'warm'; verdict = 'Ada patah saat permainan berjalan, tetapi tidak sering.'; }
  return {
    level, verdict, hits, covered, perMin, early, middle, end, worst: hasWorst ? match.worst : null,
    note: 'Patah dihitung dari jeda frame 50 ms atau lebih; awal dan akhir cenderung lobi atau loading.',
  };
}

function thermalForecast(match, peers = []) {
  if (!match) return { available: false, level: '', text: 'Belum ada match.' };
  const points = (match.points || []).filter(p => p.length === 3 && p.every(Number.isFinite) && p[2] > 0);
  if (points.length < 3) return { available: false, level: '', text: 'Butuh minimal tiga titik suhu pada match ini untuk melihat tren.' };
  const n = points.length, total = Math.max(1, match.mins || n);
  const xs = points.map((_, i) => i / (n - 1) * total), ys = points.map(p => p[2]);
  const mx = xs.reduce((a, b) => a + b, 0) / n, my = ys.reduce((a, b) => a + b, 0) / n;
  let cov = 0, varx = 0;
  for (let i = 0; i < n; i++) { cov += (xs[i] - mx) * (ys[i] - my); varx += (xs[i] - mx) ** 2; }
  const slope = varx > 0 ? cov / varx : 0;
  // FPS per bucket from the same history. Only buckets with an FPS reading are used.
  const fpsPts = points.map((p, i) => [xs[i], p[0]]).filter(([, fps]) => fps > 0);
  let fpsSlope = null;
  if (fpsPts.length >= 3) {
    const fmx = fpsPts.reduce((a, p) => a + p[0], 0) / fpsPts.length;
    const fmy = fpsPts.reduce((a, p) => a + p[1], 0) / fpsPts.length;
    let fcov = 0, fvar = 0;
    for (const [x, fps] of fpsPts) { fcov += (x - fmx) * (fps - fmy); fvar += (x - fmx) ** 2; }
    if (fvar > 0) fpsSlope = fcov / fvar;
  }
  const peak = Math.max(...ys), end = ys[n - 1];
  const horizon = Math.min(15, Math.max(5, Math.round(total / 2)));
  const projected = Math.max(0, end + slope * horizon);
  const why = match.why || [], thermalLimited = (why[0] || 0) > 0 || (match.limits?.xos || 0) > 0 || (match.limits?.kernel || 0) > 0;
  const heatPeers = (peers || []).filter(m => m.mins >= 3 && (m.why?.[0] || 0) > 0).length;
  const fpsDrop = fpsSlope !== null && fpsSlope <= -0.25;
  let level = '', risk = 'rendah';
  if (slope >= 0.08) {
    level = thermalLimited || projected >= 50 || fpsDrop ? 'warm' : '';
    risk = thermalLimited ? 'perlu diwaspadai' : projected >= 50 || fpsDrop ? 'sedang' : 'rendah';
  } else if (slope <= -0.08) { level = 'good'; risk = 'rendah'; }
  else if (thermalLimited) { level = 'warm'; risk = 'sedang'; }
  const trend = slope >= 0.08 ? `naik sekitar ${unit(slope, ' °C/mnt', 1)}` :
    slope <= -0.08 ? `turun sekitar ${unit(-slope, ' °C/mnt', 1)}` : 'relatif stabil';
  const fpsText = fpsSlope === null ? '' :
    fpsSlope <= -0.25 ? ` FPS rata-rata cenderung turun ${unit(-fpsSlope, ' FPS/mnt', 1)} pada rentang yang sama.` :
    slope > 0.02 && fpsSlope >= 0.25 ? ` FPS rata-rata masih naik ${unit(fpsSlope, ' FPS/mnt', 1)} pada pengukuran ini.` : '';
  const text = `Papan ${unit(ys[0], ' °C', 0)} → ${unit(end, ' °C', 0)} (${trend}), puncak ${unit(peak, ' °C', 0)}. ` +
    (slope > 0.02 ? `Bila beban sama, sekitar ${horizon} mnt lagi bisa mencapai ${unit(projected, ' °C', 0)}. ` : '') +
    `Risiko penurunan performa karena panas: ${risk}.` + fpsText +
    (thermalLimited ? ' Batas panas sudah tercatat aktif pada match ini.' : '') +
    (heatPeers ? ` Dari ${heatPeers} match sebelumnya, panas ikut menurunkan FPS.` : '');
  return {
    available: true, level, slope, fpsSlope, peak, projected, risk, text,
    note: 'Perkiraan dari tren suhu dan FPS match ini, bukan ramalan sensor atau batas keamanan.',
  };
}

function appPatterns(history) {
  const list = (history || []).filter(m => m.reasons && Array.isArray(m.reasons.counts) && m.reasons.counts.length >= 4).slice(0, 15);
  const map = new Map();
  let bgMatches = 0, totalBg = 0;
  for (const m of list) {
    const bg = m.reasons.counts[2] || 0;
    if (bg > 0) bgMatches++;
    totalBg += bg;
    const app = m.reasons.app;
    if (!app || bg <= 0) continue;
    let item = map.get(app);
    if (!item) map.set(app, item = { app, matches: 0, hitches: 0, lowSum: 0, lowN: 0, last: m.id });
    item.matches++;
    item.hitches += bg;
    if (m.mins > 0) { item.lowSum += m.low; item.lowN++; }
  }
  const apps = [...map.values()].map(x => ({ ...x, low: x.lowN ? x.lowSum / x.lowN : NaN }))
    .sort((a, b) => b.matches - a.matches || b.hitches - a.hitches);
  return { apps, scanned: list.length, bgMatches, totalBg, note: 'Ini korelasi dari match yang tercatat, belum membuktikan aplikasi sebagai penyebab.' };
}

const networkLabels = { wifi: 'Wi-Fi', sim1: 'SIM 1', sim2: 'SIM 2' };
function networkReport(history) {
  const groups = new Map(), seen = new Set();
  let skipped = 0;
  for (const m of history || []) {
    const f = m.facts;
    if (!f || !f.net) continue;
    if (f.net === 'data' && !f.slot) { skipped++; continue; }
    const key = f.net === 'data' ? `sim${f.slot}` : f.net;
    if (!Object.hasOwn(networkLabels, key)) continue;
    const mark = `${key}:${m.id}`;
    if (seen.has(mark)) continue;
    seen.add(mark);
    let g = groups.get(key);
    if (!g) groups.set(key, g = { key, label: networkLabels[key], sessions: 0, pings: [], highs: [], spikes: 0 });
    g.sessions++;
    if (f.ping > 0) {
      g.pings.push(f.ping);
      const high = f.high || f.ping;
      g.highs.push(high);
      if (high >= 150) g.spikes++;
    }
  }
  const list = [...groups.values()].map(g => {
    const n = g.pings.length;
    const ping = n ? g.pings.reduce((a, b) => a + b, 0) / n : NaN;
    const high = n ? Math.max(...g.highs) : NaN;
    const spikeShare = n ? g.spikes / n : NaN;
    const level = !n ? '' : ping >= 150 || spikeShare >= .5 ? 'hot' : ping >= 80 || spikeShare >= .25 ? 'warm' : 'good';
    return { key: g.key, label: g.label, sessions: g.sessions, samples: n, ping, high, spikeShare, level };
  }).sort((a, b) => (a.samples ? a.ping : 9999) - (b.samples ? b.ping : 9999) ||
    (a.samples ? a.spikeShare : 1) - (b.samples ? b.spikeShare : 1));
  const ranked = list.filter(g => g.samples);
  const bestPing = ranked.length ? ranked.reduce((a, b) =>
    b.ping < a.ping || (b.ping === a.ping && b.spikeShare < a.spikeShare) ? b : a) : null;
  const steadiest = ranked.length ? ranked.reduce((a, b) =>
    b.spikeShare < a.spikeShare || (b.spikeShare === a.spikeShare && b.ping < a.ping) ? b : a) : null;
  return { groups: list, bestPing, steadiest, skipped, note: 'Dari ping overlay di sesi sebelumnya; pemilihan jaringan tetap manual.' };
}

function adaptivePlan(match, list, scales) {
  if (!match || !(match.mins >= 3) || !(match.goal > 0) || !match.facts?.profile || !(match.facts.scale > 0)) return null;
  const usable = (list || []).filter(m => m.app === match.app && m.goal === match.goal && m.mins >= 3 && m.facts?.profile && m.facts.scale > 0);
  if (usable.length < 4) return null;
  const options = [];
  for (const key of ['scale', 'heat', 'clean']) {
    const groups = new Map();
    for (const m of usable) {
      const value = key === 'scale' ? m.facts.scale : key === 'heat' ? m.facts.heat : m.facts.clean;
      if (value === undefined || value === null || value === '') continue;
      let group = groups.get(String(value));
      if (!group) groups.set(String(value), group = []);
      group.push(m);
    }
    if (groups.size < 2) continue;
    const stats = [...groups].map(([value, ms]) => ({
      value, list: ms, n: ms.length,
      score: ms.reduce((sum, m) => sum + (matchScore(m).score ?? 0) * m.mins, 0) / ms.reduce((sum, m) => sum + m.mins, 0),
      low: weightedMean(ms, 'low'),
    })).filter(s => s.n >= 2);
    if (stats.length < 2) continue;
    stats.sort((a, b) => b.score - a.score || a.low - b.low);
    const currentValue = key === 'scale' ? match.facts.scale : key === 'heat' ? match.facts.heat : match.facts.clean;
    const best = stats[0], current = stats.find(s => s.value === String(currentValue));
    if (!current || best.value === String(currentValue)) continue;
    if (best.score - current.score < 6 && current.low - best.low < 8) continue;
    if (key === 'scale' && (![60, 70, 80, 90, 100].includes(Number(best.value)) || !scales)) continue;
    if (key === 'heat' && !['open', 'stock'].includes(best.value)) continue;
    if (key === 'clean' && !['on', 'off'].includes(best.value)) continue;
    options.push({ key, value: key === 'scale' ? Number(best.value) : best.value, best, current, gain: Math.round(best.score - current.score), lowGain: Math.round(current.low - best.low) });
  }
  if (!options.length) return null;
  options.sort((a, b) => b.gain - a.gain || b.lowGain - a.lowGain);
  return options[0];
}

function healthReport(f) {
  const count = Number(f.get('Laporan') || 0);
  if (!(count > 0) || !f.has('Terakhir'))
    return [
      finding('', 'Belum ada pemeriksaan kesehatan', 'Cek otomatis berjalan paling sering sekali per 7 hari saat HP siaga, dingin, dicas, layar mati, tanpa game atau bypass aktif. Pemeriksaan disimpan lokal, maksimal 12 ringkasan.', true),
      finding('', 'Pemeriksaan manual', 'Tekan Periksa sekarang saat HP tidak sedang main. Data yang tidak tersedia ditandai, bukan dianggap normal.'),
    ];
  const status = {
    baik: ['good', 'Kondisi baik'], perhatian: ['warm', 'Ada yang perlu dipantau'],
    'data terbatas': ['', 'Data sebagian tidak tersedia'],
  }[f.get('Status')] || ['', 'Ringkasan kesehatan'];
  const rows = [finding(status[0], status[1], `${f.get('Terakhir')} · ${f.get('Sumber') || 'tidak diketahui'} · ${count} ringkasan tersimpan`, true)];
  for (const key of ['Baterai', 'Pengisian', 'RAM', 'Tren', 'Sensor', 'Penyimpanan', 'Saran'])
    if (f.has(key)) rows.push(finding(key === 'Saran' && f.get('Status') === 'perhatian' ? 'warm' : '', key, f.get(key)));
  return rows;
}

function gameReport(output) {
  const fields = parse(output);
  const history = parseHistory(output).filter(m => m.mins >= 3 && m.goal > 0);
  const last = history[0];
  if (!last) return [finding('', 'Belum ada match yang cukup panjang', 'Main minimal tiga menit, lalu periksa lagi.', true)];
  const peers = history.filter(m => m.app === last.app && m.goal === last.goal).slice(0, 5);
  const heated = peers.filter(m => m.why[0] > 0 && m.why[0] === Math.max(...m.why)).length;
  const slow = peers.filter(m => m.facts?.ping > 0 && m.facts.high >= 150).length;
  const low = mean(peers, 'low');
  const rows = [
    finding('', last.name, `${peers.length} match terakhir dengan target ${last.goal} FPS · rata-rata ${unit(mean(peers, 'fps'), ' FPS')}`, true),
    finding(low >= 20 ? 'warm' : 'good', `Di bawah target ${unit(low, '%')} dari waktu main`, peers.length < 2 ? 'Baru satu match. Main lagi sebelum membandingkan.' : 'Rata-rata ditimbang menurut durasi tiap match. Lobi dan loading bisa ikut terhitung.'),
    finding(heated ? 'warm' : '', 'Panas saat main', `Puncak papan ${unit(Math.max(...peers.map(m => m.board)), ' °C')} · baterai ${unit(Math.max(...peers.map(m => m.batt)), ' °C')}. ${heated ? `Batas kernel paling sering tercatat saat FPS turun pada ${heated} match. Saran tindak lanjut ada di halaman Gaming.` : 'Batas CPU/GPU bukan petunjuk utama yang tercatat.'}`),
  ];
  if (last.limits) {
    const { ticks, xos, unknown, drops, peak } = last.limits;
    rows.push(finding(xos ? 'warm' : '', 'Batas layar XOS · match terakhir',
      `Permintaan karena panas: ${limitShare(xos, ticks - unknown)}. Target tertinggi ${peak} FPS. Turun dari ≥90 ke ≤60 FPS: ${drops} kali. Ini bukan pengukuran Hz layar.`));
  }
  if (slow) rows.push(finding('warm', 'Lonjakan ping', `${slow} match mencapai 150 ms atau lebih. Bandingkan jaringan di tempat yang sama.`));
  const diff = compare(peers);
  if (diff) {
    const [key, format] = traits[diff.key];
    rows.push(finding('', `${key}: ${format(diff.before.value)} → ${format(diff.after.value)}`,
      `FPS rata-rata ${diff.before.fps} → ${diff.after.fps}. ${diff.sure ? 'Bandingkan juga adegan dan suhu.' : 'Sampel masih sedikit.'}`));
  }
  const score = matchScore(last);
  rows.push(finding(score.level, 'Skor performa match terakhir', score.score === null ? score.grade :
    `${score.score}/100 · ${score.grade}. Dasar: ${score.basis.join('; ')}.` +
    (score.missing.length ? ` Data kurang: ${score.missing.join(', ')}.` : '')));
  const forecast = thermalForecast(last, peers.filter(m => m.id !== last.id));
  rows.push(finding(forecast.level || '', 'Perkiraan suhu', forecast.available ? `${forecast.text} ${forecast.note}` : forecast.text));
  const pacing = framePacing(last);
  rows.push(finding(pacing?.level || '', 'Irama frame', pacing ?
    `${pacing.verdict} ${pacing.hits ? `${pacing.hits} patah, ${unit(pacing.perMin, ' per mnt', 1)}; awal ${pacing.early}, tengah ${pacing.middle}, akhir ${pacing.end}. ` : ''}${pacing.note}` :
    'Data patah frame belum tersedia untuk match ini.'));
  const patterns = appPatterns(history);
  if (patterns.apps.length) {
    for (const app of patterns.apps.slice(0, 3))
      rows.push(finding(app.matches >= 2 ? 'warm' : '', `${gameName(app.app)} saat patah`,
        `Paling sibuk di ${app.matches} match (${app.hitches} patah tercatat)${Number.isFinite(app.low) ? ` · rata-rata ${unit(app.low, '% di bawah target', 0)}` : ''}. ${patterns.note}`));
  } else rows.push(finding('', 'Pola aplikasi latar', patterns.scanned ? 'Tidak ada aplikasi latar yang tercatat sibuk saat patah.' : 'Belum ada match dengan catatan patah aplikasi.'));
  const network = networkReport(history);
  if (network.groups.length) {
    for (const g of network.groups)
      rows.push(finding(g.level, `Jaringan ${g.label}`,
        g.samples ? `${g.sessions} sesi · ${g.samples} sesi berping · rata-rata ${unit(g.ping, ' ms')} · ${unit(g.spikeShare * 100, '% sesi', 0)} ada lonjakan ≥150 ms (tertinggi ${unit(g.high, ' ms')}).` :
          `${g.sessions} sesi, sampel ping belum cukup (lebih dari 5 sampel).`));
    if (network.groups.length > 1 && network.bestPing) {
      const { bestPing, steadiest } = network;
      const summary = bestPing.key === steadiest.key
        ? `Ping rata-rata terendah dan lonjakan ≥150 ms paling jarang: ${bestPing.label}.`
        : `Ping rata-rata terendah: ${bestPing.label} (${unit(bestPing.ping, ' ms')}); lonjakan ≥150 ms paling jarang: ${steadiest.label} (${unit(steadiest.spikeShare * 100, '% sesi', 0)}).`;
      rows.push(finding('', 'Perbandingan jaringan', `${summary} ${network.note}`));
    } else if (network.groups.length === 1 && network.bestPing) {
      rows.push(finding('', 'Perbandingan jaringan', `Baru ada sesi ${network.bestPing.label}; bandingkan setelah memakai jaringan lain. ${network.note}`));
    }
    if (network.skipped)
      rows.push(finding('', 'Sesi data tanpa slot', `${network.skipped} sesi data seluler lama belum mencatat SIM 1 atau SIM 2 sehingga tidak ikut dibandingkan.`));
  } else rows.push(finding('', 'Perbandingan jaringan', network.skipped ?
    `Belum ada sesi Wi-Fi atau data SIM dengan sampel ping. ${network.skipped} sesi data tanpa slot tidak dibandingkan.` :
    'Belum ada sesi dengan kondisi jaringan tercatat.'));
  const plan = adaptivePlan(last, history, scales);
  if (plan) {
    const [name, read] = traits[plan.key];
    rows.push(finding('good', `Adaptive: ${name.toLowerCase()} terukur lebih stabil`,
      `${read(plan.value)}: skor ${Math.round(plan.best.score)} dari ${plan.best.n} match vs ${read(plan.current.value)}: skor ${Math.round(plan.current.score)} dari ${plan.current.n} match. Saran muncul di halaman Gaming dan tetap menunggu persetujuanmu.`));
  } else rows.push(finding('', 'Adaptive Game Optimizer', 'Belum ada dua setelan berbeda dengan minimal dua match masing-masing untuk dibandingkan.'));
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
