'use strict';

// ---- dashboard

// Shares since the previous reading, whole CPU first. The first one has none.
let counters = [];
function cpuLoad(output) {
  const now = [];
  for (const [, core, rest] of output.matchAll(/^cpu(\d*) +([\d ]+)$/gm)) {
    const n = rest.split(/ +/).slice(0, 8).map(Number);
    now[core === '' ? 0 : Number(core) + 1] = [n.reduce((a, b) => a + b, 0), n[3] + n[4]];
  }
  const load = now.map(([total, idle], i) => {
    const old = counters[i];
    return old && total > old[0] ? Math.min(100, Math.max(0, 100 - 100 * (idle - old[1]) / (total - old[0]))) : NaN;
  });
  counters = now;
  return load;
}
const ring = (id, part, level = '') => {
  el(id).querySelector('.arc').style.strokeDashoffset = String(75 - 75 * Math.min(1, Math.max(0, part || 0)));
  el(id).dataset.level = level;
};
const heatLevel = (value, warm, hot) => value >= hot ? 'hot' : value >= warm ? 'warm' : 'good';
function sample(output) {
  const fields = parse(output), value = key => numberIn(fields, key);
  const current = value('Arus'), voltage = value('Tegangan');
  return {
    fields, value, load: cpuLoad(output), current, voltage,
    // The driver reports µA and µV at the battery, positive when charging.
    watts: voltage > 0 ? current * voltage / 1e12 : NaN,
    gpu: value('GED'), mhz: value('GPU') / 1000, soc: value('SoC') / 1000, board: value('Papan') > 0 ? value('Papan') / 1000 : NaN, batt: value('Suhu') / 10,
    used: 100 - 100 * value('MemAvailable') / value('MemTotal'), free: value('MemAvailable') / 1048576, total: value('MemTotal') / 1048576,
  };
}
function renderLive(output) {
  const now = sample(output);
  const level = now.value('Persen');
  if (!Number.isFinite(level)) throw new Error('Data baterai tidak tersedia.');
  const plugged = now.fields.get('Online') === '1', paused = now.fields.get('Jeda') === '1';
  tween('level', level, v => `${Math.round(v)}%`);
  el('liquid').style.translate = `0 ${100 - level * .9}%`;
  el('batteryCard').dataset.flow = now.watts > .05 ? 'in' : 'out';
  el('flow').textContent = !plugged ? 'Dipakai' : now.watts > .05 ? 'Mengisi' : paused ? 'Dijeda' : 'Tercolok';
  el('flowText').textContent = `${unit(Math.abs(now.watts), ' W', 1)} ${now.watts > 0 ? 'masuk' : 'keluar'} · ${unit(Math.abs(now.current) / 1000, ' mA')}`;
  tween('homeBoard', now.board, v => unit(v, '°'));
  el('homeBatt').textContent = `Baterai ${unit(now.batt, '°')}`;
  el('heatCard').dataset.level = heatLevel(Math.max(now.board || 0, (now.batt || 0) + 7), 46, 50);
  const cpu = now.load[0];
  if (Number.isFinite(cpu)) {
    tween('nowCpu', cpu, v => `${Math.round(v)}%`);
    ring('ringCpu', cpu / 100, cpu >= 95 ? 'warm' : '');
  }
  tween('nowGpu', now.gpu, v => `${Math.round(v)}%`);
  tween('nowRam', now.used, v => `${Math.round(v)}%`);
  tween('nowChip', now.soc, v => unit(v, '°'));
  el('nowCpuMore').textContent = unit(Number((now.fields.get('CPU6') || '').split(' ')[1]) / 1e6, ' GHz', 1);
  el('nowGpuMore').textContent = unit(now.mhz, ' MHz');
  el('nowRamMore').textContent = unit(now.free, ' GB', 1);
  ring('ringGpu', now.gpu / 100, now.gpu >= 95 ? 'warm' : '');
  ring('ringRam', now.used / 100, now.used >= 88 ? 'warm' : '');
  ring('ringChip', (now.soc - 25) / 60, now.soc >= 83 ? 'hot' : now.soc >= 75 ? 'warm' : '');
}

let checks = [];
// A plain check of readings at this moment. Levels: 0 fine, 1 note, 2 wait.
function renderReady(fields, match) {
  const number = key => numberIn(fields, key);
  const plugged = fields.get('Charger') === 'Terhubung';
  const level = parseInt(fields.get('Baterai'), 10);
  const battery = number('Suhu baterai'), board = number('Suhu papan'), ram = number('RAM tersedia');
  const engine = fields.get('Mesin gaming') || '';
  // A few unplugged samples in a mixed session cannot predict a whole match.
  // Keep the old D-only estimate for pre-Smart battery sessions.
  const legacy = match?.facts?.plugged === 0 && match.context === undefined && !match.invalid && !match.peakSamples && !match.frames;
  const pace = legacy ? match.facts.drain : batteryPace(match);
  const hours = pace > 100 ? number('Kapasitas') * (level - 2) / 100 / pace : NaN;
  const enough = Number.isFinite(hours) ? `Cukup sekitar ${span(Math.max(5, Math.round(hours * 6) * 10) * 60)} main` : 'Cukup untuk main';
  const grade = (value, note, wait) => !Number.isFinite(value) ? 1 : value >= wait ? 2 : value >= note ? 1 : 0;
  checks = [
    [plugged ? 0 : grade(100 - level, 71, 86), `Baterai ${Number.isFinite(level) ? level + '%' : 'tidak terbaca'}`, plugged ? 'Charger terhubung' : level > 29 ? enough : Number.isFinite(hours) ? `${enough}. Isi daya dulu supaya tidak putus di tengah match` : 'Isi daya dulu supaya tidak putus di tengah match'],
    [Math.max(grade(battery, 40, 43), grade(board, 46, 50)), `Suhu ${unit(battery, ' °C', 1)}`, battery >= 40 || board >= 46 ? 'Dinginkan sebentar, lepas casing kalau perlu' : 'Masih adem'],
    [grade(-ram, -1500, -900), `RAM ${unit(ram / 1024, ' GB', 1)}`, ram >= 1500 ? 'Lega' : 'Tutup beberapa aplikasi'],
    [engine.startsWith('Belum') || !engine ? 2 : 0, 'Mesin gaming', engine.startsWith('Belum') || !engine ? 'Belum berjalan. Reboot HP' : 'Aktif'],
  ];
  if (plugged) {
    const on = fields.get('Sakelar bypass') === 'Nyala';
    checks.push([on ? 0 : 1, 'Bypass charging', on ? 'Nyala' : 'Nyalakan supaya baterai tidak cepat panas']);
  }
  const worst = Math.max(...checks.map(c => c[0])), notes = checks.filter(c => c[0]).length;
  el('ready').dataset.level = ['good', 'warm', 'hot'][worst];
  el('readyTitle').textContent = ['Siap', 'Bisa main', 'Tunggu'][worst];
  el('readyText').textContent = notes ? `${notes} catatan` : 'Semua aman';
}
el('ready').onclick = () => openSheet('Cek siap main', checks.map(([level, name, note]) => {
  const row = node('div', undefined, 'check'), text = node('span', name);
  row.dataset.level = ['good', 'warm', 'hot'][level];
  text.append(node('em', note));
  row.append(node('i'), text);
  return row;
}));

function spark(points) {
  const svg = drawn(null, 'svg', { viewBox: '0 0 100 30', preserveAspectRatio: 'none', 'aria-hidden': 'true' });
  if (points.length < 2) return svg;
  const top = Math.max(...points.map(p => p[0]), 30);
  const line = points.map((p, i) => `${(i / (points.length - 1) * 100).toFixed(1)} ${(28 - p[0] / top * 25).toFixed(1)}`).join('L');
  drawn(svg, 'path', { class: 'area', d: `M${line}V30H0Z` });
  drawn(svg, 'path', { class: 'curve', d: `M${line}` });
  return svg;
}
let latest;
function renderMatch(match) {
  latest = match;
  el('match').hidden = !match;
  if (!match) return;
  el('matchName').textContent = `${match.name} · ${match.mode}`;
  el('matchTime').textContent = `${match.mins} mnt`;
  tween('matchFps', match.fps, v => String(Math.round(v)));
  el('matchGoal').textContent = `FPS rata-rata dari ${match.goal}`;
  el('matchSpark').replaceChildren(spark(match.points));
  el('matchBoard').textContent = unit(match.board || NaN, ' °C');
  el('matchBatt').textContent = unit(match.batt || NaN, ' °C');
  el('matchHeat').textContent = `${match.low}%`;
}
el('match').onclick = () => latest && showMatch(latest);

const fill = (view, fields) => { for (const item of all('[data-key]', el(view))) item.textContent = fields.get(item.dataset.key) || '—'; };
function renderStatus(output) {
  const fields = parse(output);
  if (!fields.has('Baterai')) throw new Error('Status modul tidak tersedia.');
  fill('home', fields);
  for (const item of el('services').children) item.toggleAttribute('data-off', /belum/i.test(item.querySelector('em').textContent));
  el('limit').textContent = /^\d+%/.exec(fields.get('Batas pengisian') || '')?.[0] || 'mati';
  const alert = fields.has('Daya turun') && fields.get('Charger') === 'Terhubung' && fields.get('Jeda pengisian') === 'Tidak aktif';
  el('doctorHint').textContent = alert ? 'Baterai turun saat dicas · Periksa' : 'Kondisi HP, SIM, tidur dan game';
  el('doctorHint').dataset.level = alert ? 'warm' : '';
  const [match] = parseHistory(output);
  renderReady(fields, match);
  renderMatch(match);
}
