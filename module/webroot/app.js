'use strict';
const el = id => document.getElementById(id);
const all = (selector, root = document) => [...root.querySelectorAll(selector)];
const pages = { home: 'Beranda', gaming: 'Gaming', control: 'Kontrol', monitor: 'Monitor', look: 'Tema' };
const order = Object.keys(pages);
const still = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
const sheets = ['details', 'ask', 'tune', 'logs', 'doctor'].map(el);
const [dialog, asking, tune, logs, doctor] = sheets;

// ---- texts and tables

const reports = { worker: 'Mesin gaming', bypass: 'Bypass charging', usage: 'Statistik baterai', memory: 'RAM modul', voice: 'Pengubah suara', battery: 'Batas pengisian' };
const governors = {
  kernel: 'Bawaan sistem', sugov_ext: 'Bawaan MediaTek', schedutil: 'Seimbang harian', schedhorizon: 'Khusus kernel',
  reflex: 'Khusus kernel', conservative: 'Naik bertahap', powersave: 'Paling hemat', performance: 'Selalu kencang',
};
const governorHints = {
  kernel: 'Kembali ke governor awal tiap cluster. Saat boot berikutnya, kernel yang memilih.',
  sugov_ext: 'Dinamis dengan respons naik dan turun terpisah. Di game, mode Performa bisa mengambil alih.',
  schedutil: 'Frekuensi mengikuti beban CPU. Di game, mode Performa bisa mengambil alih.',
  performance: 'Meminta frekuensi tertinggi juga di luar game. Lebih panas dan boros.',
  powersave: 'Meminta frekuensi terendah. Aplikasi dan game bisa melambat.',
  conservative: 'Menaikkan frekuensi bertahap. Di game, modul hanya mengatur prioritas thread.',
};
// Names of control.sh and the field that carries each one's state.
const controls = {
  refresh: 'Layar', color: 'Warna', anim: 'Animasi', dns: 'DNS', swap: 'Swap', io: 'Penjadwal', dark: 'Gelap', saver: 'Hemat',
  quiet: 'Senyap', scan: 'Pindai', bypass: 'Bypass', overlay: 'Overlay', fastwifi: 'Wi-Fi main', silent: 'Senyap main',
  firstdata: 'Data main', lock: 'Kunci panel', grip: 'Anti salah sentuh', touch: 'Respons sentuhan', reserve: 'Hemat otomatis',
};
const touchLevels = {
  auto: [0, 'Ikut XArena, sama seperti sebelumnya.'],
  light: [2, 'Prioritas ringan seperti Seimbang. Target bangun CPU 1.050 µs.'],
  quick: [3, 'Prioritas input lebih tinggi. Target bangun CPU 350 µs.'],
  max: [4, 'Seperti Performa. Target bangun CPU 150 µs, bisa lebih boros.'],
};
const presets = {
  save: { saver: 'on', refresh: '60', anim: '1' },
  even: { saver: 'off', refresh: '10000', anim: '1' },
  fast: { saver: 'off', refresh: '120', anim: '0.5' },
};
// Switch id: field, then the command for on and for off. The last word is the state.
const switches = {
  'auto-games': ['Otomatis', ['auto', 'on'], ['auto', 'off']], heat: ['Panas', ['thermal', 'open'], ['thermal', 'stock']],
  mlbb: ['XOS MLBB', ['mlbb', 'on'], ['mlbb', 'off']],
  clean: ['Bersih', ['clean', 'on'], ['clean', 'off']], 'voice-fast': ['Suara', ['delay', 'fast'], ['delay', 'stock']],
  tracker: ['Kernel', ['kernel', 'on'], ['kernel', 'off']], engine: ['Mesin', ['engine', 'on'], ['engine', 'off']],
  apps: ['Aplikasi', ['apps', 'on'], ['apps', 'off']],
};
// Relative levels from 0 to 4 for the explanation card, not measurements.
const xarena = {
  'Hemat Daya': ['Semua mengikuti governor harian dan bawaan XOS.', 1, 1, 1, 1],
  Seimbang: ['CPU tetap dinamis dan batas panas versi lite.', 2, 3, 2, 2],
  Performa: ['Mengutamakan game dan membatasi aplikasi latar ke 2 inti kecil. Saat XOS membatasi karena panas, RS4 melepas dorongan CPU dan GPU.', 4, 4, 4, 4],
};
// Order of the counters in a history record, with what to do about each.
const causes = [
  ['Batas kernel', 'Batas CPU atau GPU tercatat bersamaan. Kurangi kecerahan atau grafik bila HP panas.'],
  ['GPU bekerja penuh', 'Adegannya terlalu berat untuk target FPS ini. Turunkan grafik, atau kecilkan resolusi game di halaman Gaming.'],
  ['Beban panel XArena', 'Panel memakai sedikitnya setengah inti CPU. Periksa aktivitas panel di Log diagnostik.'],
  ['CPU penuh', 'Banyak proses bekerja bersamaan. Tutup unduhan, perekam layar atau aplikasi lain.'],
  ['Lainnya', 'Penyebab belum diketahui. Lobi, loading, batas FPS dari game atau jaringan bisa berpengaruh.'],
];
// Reasons for single late frames, in the order of the S record.
const hitchCauses = [
  ['Menunggu RAM', 'Sistem mengosongkan RAM saat game memintanya. Mulai v2.0 modul menyiapkan cadangan RAM lebih besar selama main.'],
  ['Menunggu penyimpanan', 'Game memuat data baru, misalnya skin atau efek yang pertama kali muncul. Biasanya hilang setelah beberapa menit.'],
  ['Aplikasi latar', 'Ada aplikasi lain yang memakai CPU saat kamu main.'],
  ['Lainnya', 'Belum ada petunjuk yang cukup. Loading, lobi atau efek baru bisa ikut terhitung.'],
];
const titles = {
  'com.mobile.legends': 'Mobile Legends', 'com.dts.freefireth': 'Free Fire', 'com.dts.freefiremax': 'Free Fire MAX', 'com.tencent.ig': 'PUBG Mobile',
  'com.miHoYo.GenshinImpact': 'Genshin Impact', 'com.activision.callofduty.shooter': 'Call of Duty Mobile', 'com.garena.game.codm': 'Call of Duty Mobile',
  'com.riotgames.league.wildrift': 'Wild Rift', 'com.roblox.client': 'Roblox', 'com.mojang.minecraftpe': 'Minecraft', 'com.levelinfinite.sgameGlobal': 'Honor of Kings',
  android: 'Sistem Android', 'com.android.systemui': 'Tampilan sistem', 'com.google.android.gms': 'Layanan Google Play', 'com.termux': 'Termux',
};
const hudViews = {
  edge: 'Hanya angka FPS, menempel di sisi kiri atau kanan. Ketuk untuk panel lengkap, tarik ke dalam untuk mini.',
  mini: 'FPS dan info pilihanmu. Geser ke mana saja, atau dorong ke tepi untuk menyembunyikan.',
  full: 'Lima halaman: FPS, Kondisi, Alat, Tampil dan Mini. Ketuk ikon atau geser untuk pindah, ketuk di luar untuk menutup.',
};
const hudCells = { cpu: ['42%', 'CPU'], gpu: ['71%', 'GPU'], chip: ['62°', 'CHIP'], board: ['45°', 'PAPAN'], batt: ['56%', 'BAT 38°'], ram: ['3,2G', 'BEBAS'], power: ['2,1W', 'PAKAI'], hz: ['120', 'TARGET'], ping: ['38', 'PING'] };
const news = [
  'Ketuk tanda tanya di dekat judul untuk penjelasan dan saran offline.',
  'Beranda → RS4 Doctor: periksa suhu, ruang tersedia dan layanan modul.',
  'Beranda memberi tahu jika baterai terus turun saat dicas di luar jeda pengisian.',
  'SIM: lihat registrasi suara 4G dan kemungkinan panggilan gagal saat 4G dikunci.',
  'Tidur: hitung waktu istirahat dan pemakaian baterai saat layar mati.',
  'Game: cari pola suhu, FPS dan ping dari pertandingan sebelumnya.',
  'Gaming: dorongan CPU dan GPU mengikuti batas XOS. Riwayat membedakan batas layar, batas kernel dan target FPS.',
  'Kontrol → Otomasi: hemat pada 15% dan tema malam khusus RS4.',
];
// What two sessions can be compared by, and how each value reads.
const traits = {
  scale: ['Resolusi', v => v === 100 ? 'asli' : `${v}%`], heat: ['Batas panas', v => v === 'open' ? 'longgar' : 'bawaan'],
  mode: ['Mode', v => v], clean: ['Aplikasi latar', v => v === 'on' ? 'ditutup' : 'dibiarkan'],
};
// Palette: name, first hue, second hue, strength x100, tint of the greys x1000.
const palettes = {
  sunset: ['Senja', 18, 62, 17, 22], aurora: ['Aurora', 278, 330, 17, 22], ocean: ['Samudra', 245, 192, 14, 24], onyx: ['Onyx', 85, 62, 9, 4],
  samurai: ['Samurai', 25, 85, 19, 9], neon: ['Neon', 330, 200, 20, 24], emerald: ['Zamrud', 164, 130, 14, 20], sakura: ['Sakura', 358, 315, 13, 16],
  lava: ['Lava', 38, 14, 19, 18], ice: ['Es', 222, 258, 8, 16], grape: ['Anggur', 305, 352, 17, 24], matcha: ['Matcha', 130, 104, 11, 14],
  galaxy: ['Galaksi', 292, 236, 18, 30], coffee: ['Kopi', 62, 38, 6, 12], silver: ['Perak', 262, 262, 1.2, 4], free: ['Bebas', 200, 300, 16, 20],
};

// ---- small helpers

const node = (tag, text, name) => {
  const item = document.createElement(tag);
  if (text !== undefined) item.textContent = text;
  if (name) item.className = name;
  return item;
};
const drawn = (parent, tag, attrs, text) => {
  const item = document.createElementNS('http://www.w3.org/2000/svg', tag);
  for (const [key, value] of Object.entries(attrs)) item.setAttribute(key, String(value));
  if (text !== undefined) item.textContent = text;
  parent?.append(item);
  return item;
};
const keep = {
  get(key, other) { try { return localStorage.getItem('rs4.' + key) ?? other; } catch { return other; } },
  set(key, value) { try { localStorage.setItem('rs4.' + key, value); } catch {} },
};
// The manager can fail before a command reaches the module. Keep the operation
// and location here, not the command output, URLs or exception payloads.
let webLog = keep.get('diagnostic', '').split('\n').filter(Boolean).slice(-24);
function webIssue(message) {
  const last = webLog.at(-1);
  if (last?.endsWith('|' + message) && Date.now() - Number(last.split('|')[0]) < 60000) return;
  webLog = [...webLog.slice(-23), `${Date.now()}|E|WebUI|${message}`];
  keep.set('diagnostic', webLog.join('\n'));
}
window.addEventListener('error', event => webIssue(`Kesalahan skrip di baris ${event.lineno || '?'}, kolom ${event.colno || '?'}`));
window.addEventListener('unhandledrejection', () => webIssue('Permintaan WebUI gagal tanpa penanganan'));
const unit = (number, suffix, digits = 0) => Number.isFinite(number) ? `${number.toFixed(digits).replace('.', ',')}${suffix}` : '—';
const span = seconds => seconds >= 3600 ? `${Math.floor(seconds / 3600)} jam ${Math.floor(seconds % 3600 / 60)} mnt` : seconds >= 60 ? `${Math.floor(seconds / 60)} mnt` : `${Math.floor(seconds)} dtk`;
const minutes = seconds => seconds >= 60 ? `${Math.floor(seconds / 60)} mnt ${seconds % 60} dtk` : `${seconds} dtk`;
const when = id => new Date(id * 1000).toLocaleString('id-ID', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
// The name under the icon, asked from the manager once per app.
const labels = new Map();
function label(name) {
  if (!labels.has(name)) {
    let text = '';
    try { text = JSON.parse(window.ksu.getPackagesInfo(JSON.stringify([name])))[0].appLabel || ''; } catch {}
    labels.set(name, text === name ? '' : text);
  }
  return labels.get(name);
}
// Removed or unknown apps: the most telling part of the package name.
const gameName = name => {
  if (titles[name] || !name.includes('.')) return titles[name] || name;
  if (label(name)) return label(name);
  const parts = name.split('.').slice(1).filter(p => !/^(android|mobile|game|games|global|gp|app|apps|com|free|google|play|id)$/i.test(p));
  const word = parts.at(-1) || name.split('.').at(-2) || name;
  return word.charAt(0).toUpperCase() + word.slice(1);
};
function parse(output) {
  const fields = new Map();
  for (const line of output.split('\n')) {
    const pos = line.indexOf(': ');
    if (pos > 0) fields.set(line.slice(0, pos), line.slice(pos + 2));
  }
  return fields;
}
const numberIn = (fields, key) => {
  const value = parseFloat((fields.get(key) ?? '').replace(',', '.'));
  return Number.isFinite(value) ? value : NaN;
};

let toastTimer;
function toast(message, error = false) {
  clearTimeout(toastTimer);
  const box = el('toast');
  box.hidden = true;
  box.textContent = message;
  box.dataset.error = String(error);
  void box.offsetWidth;
  box.hidden = false;
  toastTimer = setTimeout(() => { box.hidden = true; }, error ? 5000 : 3000);
}

// Count to a new value. Skips the animation when it would not be seen.
const shown = new Map();
function tween(id, target, format) {
  const item = el(id);
  const from = shown.get(id);
  cancelAnimationFrame(item.frame);
  if (!Number.isFinite(target)) {
    shown.delete(id);
    item.textContent = '—';
    return;
  }
  shown.set(id, target);
  if (still || from === target || document.hidden) {
    item.textContent = format(target);
    return;
  }
  const begin = performance.now();
  const start = from ?? 0;
  const step = now => {
    const t = Math.min(1, Math.max(0, (now - begin) / 550));
    item.textContent = format(t === 1 ? target : start + (target - start) * (1 - (1 - t) ** 3));
    if (t < 1) item.frame = requestAnimationFrame(step);
  };
  item.frame = requestAnimationFrame(step);
}

// Mark one button of a group and slide the highlight under it.
function choose(group, value) {
  const buttons = [...group.children];
  const at = buttons.findIndex(b => b.dataset.value === value);
  buttons.forEach((b, i) => b.setAttribute('aria-pressed', String(i === at)));
  group.style.setProperty('--of', String(buttons.length || 1));
  if (at >= 0) group.style.setProperty('--at', String(at));
  group.style.setProperty('--shown', at < 0 ? '0' : '1');
}
const onChoice = (group, action) => { group.onclick = event => { const b = event.target.closest('button'); if (b && !b.disabled) action(b.dataset.value, b); }; };

// ---- the module

// exec() of the manager freezes the page until the command has ended. spawn()
// only costs the start of a root shell, then hands over line after line.
let seq = 0;
// Commands that have not ended yet, and what the readers of this page go by.
let running = 0, asked = 0;
const visit = 'v' + Date.now().toString(36);
function spawn(words, line, done) {
  const { ksu } = window;
  if (!ksu?.spawn && !ksu?.exec) return done(1, 'Buka halaman ini dari WebUI modul di ReSukiSU.');
  // Plain words only, so nothing can end or extend the command. The scripts
  // check every name and value again against their own lists.
  if (!words.every(w => /^[a-zA-Z0-9][\w.,-]*$/.test(w))) return done(1, 'Pilihan tidak dikenal.');
  const command = `/system/bin/sh /data/adb/modules/rs4_compat_pack/action.sh ${words.join(' ')}`;
  const name = `rs4_${Date.now()}_${seq++}`;
  const errors = [];
  const end = (code, error) => {
    if (!window[name]) return;
    delete window[name];
    running--;
    done(Number(code), error || errors.join('\n'));
  };
  running++;
  try {
    if (ksu.spawn) {
      window[name] = {
        stdout: { emit: (_, text) => line(text) }, stderr: { emit: (_, text) => errors.push(text) },
        emit: (type, value) => { if (type === 'exit') end(value); },
      };
      ksu.spawn(command, '[]', '{}', name);
    } else {
      window[name] = (code, out, error) => { out.split('\n').forEach(line); end(code, error); };
      ksu.exec(command, '{}', name);
    }
  } catch (error) {
    end(1, error.message);
  }
}
const lost = 'Respons belum diterima. Perbarui untuk mencoba lagi.';
function run(...words) {
  return new Promise((resolve, reject) => {
    const lines = [];
    const action = words[0] === 'set' ? `set ${words[1]}` : words[0];
    const wait = words[0] === 'voice' ? 320000 : words[1] === 'cache' ? 120000 : words[0] === 'do' ? 40000 : 15000;
    const limit = setTimeout(() => { webIssue(`${action}: waktu tunggu habis`); reject(new Error(lost)); }, wait);
    spawn(words, text => lines.push(text), (code, error) => {
      clearTimeout(limit);
      const text = lines.join('\n').trim();
      if (code === 0) resolve(text);
      else {
        webIssue(`${action}: perintah gagal (kode ${code})`);
        reject(new Error(text || error || 'Gagal membaca perangkat.'));
      }
    });
  });
}
// Answers of a page or a stream, one line each: "@@name code text". The lines of
// the text itself are joined with \x1f, see action.sh. The manager writes everything
// a command says into the page that asked, also when it is already gone, and then it
// crashes. So the command only starts a reader and is over at once. What that one
// finds is fetched from a file next to this page. Where that is not possible, the
// command does the talking after all.
let talking = 0, direct = false;
function listen(words, part, done) {
  const turn = ++asked;
  let over = false, seen = 0, misses = 0, limit = Date.now() + 25000;
  const end = (code, error) => {
    if (over) return;
    over = true;
    talking--;
    done(code, error);
  };
  // True at the end of everything.
  const take = line => {
    const answer = /^@@([a-z]+) (\d+) ([^]*)$/.exec(line);
    if (answer?.[1] === 'end') end(Number(answer[2]), Number(answer[2]) ? lost : '');
    else if (answer) part(answer[1], Number(answer[2]), answer[3].replaceAll('\x1f', '\n').trim());
    return over;
  };
  const plain = () => spawn([...words, visit, String(turn)], take, end);
  talking++;
  if (direct || !window.ksu?.spawn) return plain();
  spawn(['serve', visit, String(turn), ...words], () => {}, (code, error) => { if (code) end(code, error); });
  const look = async () => {
    let text = '';
    try {
      const file = await fetch(`live/${visit}.${turn}`, { cache: 'no-store' });
      if (file.ok) text = await file.text();
    } catch { misses++; }
    // Somebody else is asking by now, or nobody any more.
    if (turn !== asked) end(3);
    if (over) return;
    const lines = text.split('\n').slice(seen, -1);
    if (lines.length) limit = Date.now() + 25000;
    seen += lines.length;
    if (lines.some(take)) return;
    if (misses > 3 && !seen) {
      direct = true;
      return plain();
    }
    if (Date.now() > limit) return end(1, lost);
    setTimeout(look, words[0] !== 'page' ? 600 : ['signal', 'rest', 'doctor', 'coach', 'health'].includes(words[1]) ? 80 : 10);
  };
  look();
}
// Tells the reader to stop. exec() without a callback waits for its command, which is
// right just this once.
function hush() {
  if (!talking || !window.ksu?.spawn) return;
  try { window.ksu.exec(`/system/bin/sh /data/adb/modules/rs4_compat_pack/action.sh quiet ${visit} ${asked}`); } catch {}
  asked++;
}
// Better than being closed is to leave when everything has come to its end. Android
// gives Back to the page, but only to one that was touched and has somewhere to go.
let guarded = false;
function guard() {
  if (guarded || !window.ksu?.exit) return;
  guarded = true;
  window.history.pushState({ rs4: 1 }, '');
}
for (const type of ['click', 'touchend']) document.addEventListener(type, guard, { capture: true, passive: true });
window.addEventListener('popstate', () => {
  guarded = false;
  const open = sheets.find(s => s.open);
  if (open) open.close();
  else quit();
});
function quit() {
  document.body.dataset.leaving = '';
  // A switch that was just turned ends within a moment. What takes longer goes on by itself.
  let tries = 50;
  const look = () => {
    if (running && tries-- > 0) setTimeout(look, 30);
    else window.ksu.exit();
  };
  // The page stands still while it tells the reader to stop. Let it fade first.
  setTimeout(() => { leave(); look(); }, 60);
  // Still here after all? Then be of use again.
  setTimeout(() => { delete document.body.dataset.leaving; }, 3000);
}

// ---- theme

const theme = { mode: keep.get('mode', 'auto'), palette: keep.get('palette', 'aurora'), scene: keep.get('scene', 'aurora'), free: keep.get('free', '200,300,16').split(',').map(Number) };
if (!Object.hasOwn(palettes, theme.palette)) theme.palette = 'aurora';
if (theme.free.length !== 3 || !theme.free.every(Number.isFinite)) theme.free = [200, 300, 16];
const tones = name => name === 'free' ? [...theme.free, palettes.free[4]] : palettes[name].slice(1);

// OKLCH to sRGB, clipped: the overlay needs plain colours.
function hex(l, c, h) {
  const a = c * Math.cos(h * Math.PI / 180), b = c * Math.sin(h * Math.PI / 180);
  const [L, M, S] = [l + .3963377774 * a + .2158037573 * b, l - .1055613458 * a - .0638541728 * b, l - .0894841775 * a - 1.291485548 * b].map(v => v ** 3);
  return [4.0767416621 * L - 3.3077115913 * M + .2309699292 * S, -1.2684380046 * L + 2.6097574011 * M - .3413193965 * S, -.0041960863 * L - .7034186147 * M + 1.707614701 * S].map(v => {
    const part = Math.min(1, Math.max(0, v));
    return Math.round(255 * (part <= .0031308 ? 12.92 * part : 1.055 * part ** (1 / 2.4) - .055)).toString(16).padStart(2, '0');
  }).join('');
}
const hudColor = () => {
  const [h1, h2, c, n] = tones(theme.palette);
  return [hex(.8, c * .0076, h1), hex(.83, c * .0074, h2), hex(.175, n / 1000, h1)].join('-');
};
// The overlay wears the same colours. sent: what the phone says it has now.
let colorTimer, sent;
function sendColor() {
  const color = hudColor();
  clearTimeout(colorTimer);
  if (sent === undefined || sent === color) return;
  colorTimer = setTimeout(() => run('hud', 'set', 'color', color).then(() => { sent = color; }, () => {}), 700);
}
function paintTheme() {
  const root = document.documentElement;
  const [h1, h2, c, n] = tones(theme.palette);
  for (const [name, value] of [['--h1', h1], ['--h2', h2], ['--c', c / 100], ['--n', n / 1000]]) root.style.setProperty(name, String(value));
  const night = el('night').checked && (hour >= 19 || hour < 6);
  root.dataset.mode = night && theme.mode !== 'amoled' ? 'dark' : theme.mode;
  root.dataset.scene = theme.scene;
  root.dataset.palette = theme.palette;
  for (const b of el('palettes').children) b.setAttribute('aria-checked', String(b.dataset.value === theme.palette));
  el('free').hidden = theme.palette !== 'free';
  choose(el('mode'), theme.mode);
  choose(el('scene'), theme.scene);
  for (const key of ['mode', 'palette', 'scene']) keep.set(key, theme[key]);
  keep.set('free', theme.free.join());
  sendColor();
}
for (const [value, [name, h1, h2, c]] of Object.entries(palettes)) {
  const button = node('button'), swatch = node('i', undefined, value === 'free' ? 'any' : '');
  button.dataset.value = value;
  button.setAttribute('role', 'radio');
  for (const [key, v] of [['--h1', h1], ['--h2', h2], ['--c', c / 100]]) swatch.style.setProperty(key, String(v));
  button.append(swatch, name);
  el('palettes').append(button);
}
onChoice(el('palettes'), value => { theme.palette = value; paintTheme(); });
el('night').checked = keep.get('night') === 'on';
el('night').onchange = () => {
  keep.set('night', el('night').checked ? 'on' : 'off');
  paintTheme();
};
onChoice(el('mode'), value => {
  theme.mode = value;
  if (el('night').checked && (hour >= 19 || hour < 6) && ['auto', 'light'].includes(value)) {
    el('night').checked = false;
    keep.set('night', 'off');
    toast('Tema malam dimatikan mengikuti pilihanmu');
  }
  paintTheme();
});
onChoice(el('scene'), value => { theme.scene = value; paintTheme(); });
['hue1', 'hue2', 'power'].forEach((id, i) => {
  el(id).value = String(theme.free[i]);
  el(id).oninput = () => { theme.free[i] = Number(el(id).value); paintTheme(); };
});

// ---- controls shared by several pages

const state = new Map();
const pending = new Set();
let fresh = false;
function paintResponse(name) {
  const [level, hint] = touchLevels[state.get('touch')] || touchLevels.auto;
  el('touchHint').textContent = hint;
  el('modeTouch').value = name === 'Hemat Daya' ? 1 : level || xarena[name][3];
}
function paintControls() {
  for (const group of all('[data-control]')) {
    choose(group, state.get(group.dataset.control));
    for (const b of group.children) b.disabled = !fresh || pending.has(group.dataset.control);
  }
  for (const b of all('[data-toggle]')) {
    b.setAttribute('aria-pressed', String(state.get(b.dataset.toggle) === 'on'));
    b.disabled = !fresh || pending.has(b.dataset.toggle);
  }
  for (const box of [...all('[data-switch]'), el('hud-on')]) {
    const name = box.dataset.switch || 'overlay';
    box.checked = state.get(name) === 'on';
    box.disabled = !fresh || pending.has(name);
    // Not every phone has the part that this one needs.
    box.closest('.row').hidden = state.get(name) === 'none';
  }
  for (const b of el('presets').children) {
    b.setAttribute('aria-pressed', String(Object.entries(presets[b.dataset.preset]).every(([name, value]) => state.get(name) === value)));
    b.disabled = !fresh || pending.size > 0;
  }
  paintResponse(el('modeName').textContent);
}
function renderControls(output, cached) {
  const fields = parse(output);
  const list = (fields.get('Penjadwal pilihan') || '').split(' ').filter(Boolean);
  if (list.join() !== [...el('io').children].map(b => b.dataset.value).join()) {
    el('io').replaceChildren(...list.map(name => { const b = node('button', name); b.dataset.value = name; return b; }));
  }
  for (const [name, key] of Object.entries(controls)) if (fields.has(key) && !pending.has(name)) state.set(name, fields.get(key));
  for (const b of el('hudSwipes').children) b.disabled = Boolean(cached);
  if (!cached) {
    if (!fields.has(controls.touch) && !pending.has('touch')) state.delete('touch');
    fresh = true;
    sent = fields.get('Overlay warna') || '';
    sendColor();
  }
  paintControls();
  paintAdvice();
}
// Show the choice at once, and take it back if the phone refuses.
async function change(name, value, quiet = false) {
  if (pending.has(name) || state.get(name) === value) return true;
  const before = state.get(name);
  pending.add(name);
  state.set(name, value);
  paintControls();
  let good = true;
  try {
    const answer = await (name === 'overlay' ? run('hud', value) : run('set', name, value));
    if (!quiet) toast(answer);
  } catch (error) {
    good = false;
    state.set(name, before);
    toast(error.message, true);
  }
  pending.delete(name);
  paintControls();
  if (name === 'touch') paintAdvice();
  // Saving power moves the refresh rate as well.
  if (name === 'saver' && !quiet) await load();
  return good;
}
async function applyPreset(name) {
  let good = true;
  for (const [key, value] of Object.entries(presets[name])) good = await change(key, value, true) && good;
  if (good) toast(`Profil ${el('presets').querySelector(`[data-preset=${name}] b`).textContent} aktif`);
  await load();
}
for (const group of all('[data-control]')) onChoice(group, value => change(group.dataset.control, value));
for (const b of all('[data-toggle]')) b.onclick = () => change(b.dataset.toggle, state.get(b.dataset.toggle) === 'on' ? 'off' : 'on');
for (const box of all('[data-switch]')) box.onchange = () => change(box.dataset.switch, box.checked ? 'on' : 'off');
el('hud-on').onchange = () => change('overlay', el('hud-on').checked ? 'on' : 'off');
for (const b of el('presets').children) b.onclick = () => applyPreset(b.dataset.preset);

function paintSwitches(fields, cached) {
  for (const [id, [key, on]] of Object.entries(switches)) {
    if (!fields.has(key)) continue;
    el(id).checked = fields.get(key) === on[1];
    el(id).disabled = Boolean(cached);
  }
}
for (const [id, [, on, off]] of Object.entries(switches)) el(id).onchange = async () => {
  el(id).disabled = true;
  const turn = loads, checked = el(id).checked;
  if (id === 'heat' && (!adviceReady || !await confirmHeat(checked ? 'open' : 'stock') ||
      turn !== loads || checked !== el(id).checked || document.hidden || suspended)) {
    if (turn === loads) { el(id).checked = !checked; el(id).disabled = false; }
    return;
  }
  try {
    toast(await run(...(checked ? on : off)));
  } catch (error) {
    el(id).checked = !el(id).checked;
    toast(error.message, true);
  }
  el(id).disabled = false;
  await load();
};

// ---- sheets

let answer;
const confirmed = text => new Promise(resolve => {
  const [title, note] = text.split('|');
  el('askTitle').textContent = title;
  el('askText').textContent = note;
  answer = resolve;
  asking.showModal();
});
el('askYes').onclick = () => { answer(true); asking.close(); };
el('askNo').onclick = () => asking.close();
asking.onclose = () => answer(false);
const confirmHeat = value => confirmed(`${value === 'open' ? 'Longgarkan batas panas' : 'Pakai batas panas bawaan'}?|Profil MediaTek: ${traits.heat[1](choices.get('Panas'))} → ${traits.heat[1](value)}. Profil longgar bisa menambah panas. Kembalikan di Gaming → Longgarkan batas panas.`);
const confirmScale = (app, before, value) => confirmed(`Ubah resolusi game?|${gameName(app)}: ${before}% → ${value}%. Buka ulang game. Skala sebelumnya bisa dipilih lagi di Gaming.`);

async function task(button) {
  const { do: name, power: how, ask } = button.dataset;
  if (ask && !await confirmed(ask)) return;
  button.disabled = true;
  if (name) toast('Sedang dikerjakan…');
  try {
    toast(await run(name ? 'do' : 'power', name || how) || 'Dikirim ke sistem');
  } catch (error) {
    toast(error.message, true);
  }
  button.disabled = false;
}
for (const b of all('[data-do], [data-power]')) b.onclick = () => task(b);

const factRow = (label, value) => {
  const row = node('div', undefined, 'line');
  row.append(node('span', label), node('b', value));
  return row;
};
function openSheet(title, parts, raw) {
  el('title').textContent = title;
  el('summary').replaceChildren(...parts);
  el('raw').hidden = raw === undefined;
  el('raw').open = false;
  dialog.querySelector('pre').textContent = raw ?? '';
  dialog.showModal();
  dialog.scrollTop = 0;
}
async function report(name) {
  const button = el(name);
  button.disabled = true;
  if (name === 'voice') notice('Menyiapkan model suara…');
  try {
    const output = await run(name);
    if (name === 'battery') return;
    const parts = [];
    for (const line of output.split('\n')) {
      if (!line || /^(?:\d\d-\d\d |---|Active mode|  Mode ID|Status otomatis XOS)/.test(line)) continue;
      const pos = line.indexOf(': ');
      parts.push(pos < 0 || line.startsWith('Siaga:') || line.startsWith('Sejak ') ? node('p', line) : factRow(line.slice(0, pos), line.slice(pos + 2)));
    }
    openSheet(reports[name], parts, ['usage', 'memory'].includes(name) ? undefined : output);
  } catch (error) {
    toast(error.message, true);
  } finally {
    button.disabled = false;
    if (name === 'voice') notice();
  }
}
for (const name of Object.keys(reports)) el(name).onclick = () => report(name);
el('news').onclick = () => {
  const list = node('ul');
  list.append(...news.map(text => node('li', text)));
  openSheet('Yang baru di v3.5', [list]);
};

// ---- diagnostic sheet, requested once per open or refresh

const sources = {
  RS4MLFocus: 'Gaming', RS4XArenaBypass: 'Bypass', RS4Control: 'Kontrol', RS4TranCharge: 'TranCharge',
  XArenaGVoice: 'Pengubah suara', RS4Governor: 'Governor', RS4PageOwner: 'Kernel', RS4AppCode: 'Aplikasi',
  RS4BootImage: 'Kode Android', RS4BootGuard: 'Pengaman boot', APK: 'APK RS4',
};
const severity = { I: 'Info', S: 'Berhasil', W: 'Peringatan', E: 'Gagal' };
const logTone = { I: '', S: 'good', W: 'warm', E: 'hot' };
const logTime = new Intl.DateTimeFormat('id-ID', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' });
let events = [], filter = 'all', copyText = '', clearing = false;
function logNote(message, error = false) {
  el('logNote').dataset.error = String(error);
  el('logNote').textContent = message;
}
function paintLogs() {
  choose(el('logFilter'), filter);
  const rows = events.filter(row => filter === 'all' || (filter === 'issues' ? ['W', 'E'].includes(row.level) : (row.source === 'APK') === (filter === 'apk')));
  const list = el('logList'), lines = [];
  const counts = { I: 0, S: 0, W: 0, E: 0 };
  list.replaceChildren(...rows.map(({ at, level, source, text }) => {
    const item = node('article'), top = node('div', undefined, 'line');
    counts[level]++;
    item.dataset.level = logTone[level];
    const label = `${sources[source] || source} · ${severity[level]}`, time = logTime.format(at);
    top.append(node('b', label), node('time', time));
    item.append(top, node('p', text));
    // Keep sub-second order in a report without widening the phone layout.
    lines.push(`${time},${String(at % 1000).padStart(3, '0')}  ${label}  ${text}`);
    return item;
  }));
  list.scrollTop = 0;
  copyText = lines.join('\n');
  el('logCopy').disabled = !rows.length;
  el('logClear').disabled = !events.length || clearing;
  logNote(rows.length ? `${counts.I} info · ${counts.S} berhasil · ${counts.W} peringatan · ${counts.E} gagal` :
    filter === 'issues' ? 'Tidak ada masalah di catatan ini.' : 'Belum ada catatan untuk pilihan ini.');
}
function renderLogs(output) {
  events = [];
  for (const line of [...output.split('\n'), ...webLog]) {
    const row = /^(\d{13})\|([ISWE])\|([\w-]+)\|(.{1,300})$/.exec(line);
    if (row) events.push({ at: Number(row[1]), level: row[2], source: row[3], text: row[4] });
  }
  events.sort((a, b) => b.at - a.at);
  paintLogs();
}
el('logHome').onclick = el('logLook').onclick = () => {
  filter = 'all';
  logs.showModal();
  load();
};
logs.onclose = () => {
  events = [];
  copyText = '';
  el('logList').replaceChildren();
  load();
};
el('logRead').onclick = () => load();
onChoice(el('logFilter'), value => { filter = value; paintLogs(); });
el('logCopy').onclick = async () => {
  const text = `${document.querySelector('.about').textContent}\n${copyText}`;
  let ok = false;
  try { await window.navigator.clipboard.writeText(text); ok = true; } catch {
    // Some WebViews do not implement the clipboard API.
    const area = node('textarea');
    area.value = text;
    logs.append(area);
    try { area.select(); ok = document.execCommand('copy'); } catch {}
    area.remove();
  }
  logNote(ok ? 'Catatan yang tampil sudah disalin.' : 'Tekan lama teks catatan untuk menyalin.', !ok);
};
el('logClear').onclick = async () => {
  if (clearing || !await confirmed('Hapus semua log?|Seluruh catatan diagnostik modul dan APK RS4 akan dihapus, termasuk yang tidak tampil di filter. Riwayat match tetap ada.')) return;
  clearing = true;
  el('logRead').disabled = el('logClear').disabled = true;
  try {
    const answer = await run('logs', 'clear');
    webLog = [];
    keep.set('diagnostic', '');
    renderLogs('');
    logNote(answer);
  } catch (error) {
    logNote(error.message, true);
    el('logClear').disabled = false;
  } finally {
    clearing = false;
    el('logRead').disabled = false;
  }
};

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
  // At the pace of the last match on battery. The last two percent do not count.
  const pace = match?.facts?.drain, hours = pace > 100 ? number('Kapasitas') * (level - 2) / 100 / pace : NaN;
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

// ---- gaming

function parseHistory(output) {
  const list = [], ids = new Set();
  const natural = p => /^\d{1,9}$/.test(p);
  const pkg = p => /^[a-zA-Z][\w]*(?:\.[a-zA-Z][\w]*)+$/.test(p);
  let m, seen;
  for (const line of output.split('\n')) {
    // A damaged header still starts a new session. Never attach its records
    // to the preceding match, or let a duplicate overwrite a valid field.
    if (line.startsWith('M|')) {
      m = null;
      const part = line.split('|');
      if (![15, 21].includes(part.length) || !/^\d{1,10}$/.test(part[1]) || !part.slice(4).every(natural)) continue;
      const numbers = [part[1], ...part.slice(4)].map(Number);
      const [id, mins, fps, goal, low, board, batt] = numbers;
      const [worst, hitches, busy, full, mhz, floor] = numbers.slice(12);
      const app = part[2] === 'MLBB' ? 'com.mobile.legends' : part[2];
      if (!id || ids.has(id) || !pkg(app) || !mins || mins > 10080 || !fps || !goal || fps > 999 || goal > 999 ||
          low > 100 || board > 150 || batt > 100 || busy > 100 || full > 100 || floor > 100 || worst > 1000) continue;
      ids.add(id);
      seen = new Set();
      m = { id, app, name: gameName(app), mode: part[3], mins, fps, goal, low, board, batt, why: numbers.slice(7, 12), worst, hitches, busy, full, mhz, floor, points: [] };
      list.push(m);
      continue;
    }
    if (!m || !/^[TSDHPVFGA]\|/.test(line)) continue;
    const [kind, ...p] = line.split('|');
    if (seen.has(kind)) { m.invalid = true; continue; }
    seen.add(kind);
    if (kind === 'T' && p.length === 6 && p.every(natural)) {
      const [ticks, kernel, xos, unknown, drops, peak] = p.map(Number);
      if (ticks && kernel <= ticks && xos + unknown <= ticks && drops <= ticks && peak >= m.goal && peak <= 999)
        m.limits = { ticks, kernel, xos, unknown, drops, peak };
    } else if (kind === 'S' && p.length === 5 && p.slice(0, 4).every(natural)) {
      m.reasons = { counts: p.slice(0, 4).map(Number), app: pkg(p[4]) && p[4] !== m.app ? p[4] : '' };
    } else if (kind === 'A' && p.length === 3 && p[0] === '1' && p.every(natural) && m.reasons?.app &&
        +p[2] <= +p[1] && +p[1] <= m.reasons.counts[2] && m.reasons.counts[2] <= m.hitches) {
      m.reasons.hits = +p[1];
      m.reasons.overlap = +p[2];
    } else if (kind === 'D' && [11, 12, 13].includes(p.length)) {
      const [size, net, start, end, share, pace, heat, clean, mid, upper, count, profile, slot] = p;
      if (![size, start, end, share, pace, mid, upper, count].every(natural) ||
          Math.max(size, start, end, share) > 100 || +pace > 20000 || !['open', 'stock'].includes(heat) ||
          !['on', 'off'].includes(clean) || !['none', 'mixed', 'data', 'wifi'].includes(net)) continue;
      const valid = +count > 5 && +mid > 0 && +upper >= +mid && +upper <= 60000;
      m.facts = { scale: +size, profile: ['standard', 'custom', 'battery', 'performance'].includes(profile) ? profile : undefined,
        net, from: +start, to: +end, plugged: +share, drain: +pace, heat, clean, ping: valid ? +mid : 0, high: valid ? +upper : 0,
        count: valid ? +count : 0, slot: net === 'data' && /^[12]$/.test(slot) ? +slot : undefined };
    } else if (kind === 'H' && p.length === 3 && natural(p[0]) && natural(p[1])) {
      const from = +p[0], to = +p[1];
      const spans = p[2] ? p[2].split(' ').map(s => /^(\d{1,7})-(\d{1,7}):([1-9]\d{0,7})$/.exec(s)?.slice(1).map(Number)) : [];
      if (to > from && to < (m.mins + 1) * 60 && spans.every((s, i) => s && s[0] >= (i ? spans[i - 1][1] : from) && s[1] > s[0] && s[1] <= to) &&
          spans.reduce((n, s) => n + s[2], 0) === m.hitches) m.late = { from, to, spans };
    } else if (kind === 'P' && p.length === 1) {
      const points = p[0].split(' ');
      if (points.length <= 60 && points.every(s => /^\d{1,3},\d{1,3},\d{1,3}$/.test(s)))
        m.points = points.map(s => s.split(',').map(Number));
    } else if (kind === 'V' && p.length === 11 && p[0] === '1' && /^[01]$/.test(p[1]) &&
        ['auto', 'light', 'quick', 'max'].includes(p[2]) && ['game', 'unknown', 'mixed'].includes(p[3]) &&
        ['unknown', 'mixed', 'sim1', 'sim2', 'wifi'].includes(p[4]) && p.slice(5).every(natural)) {
      const [samples, plugged, drains, pauses, uncertain, kernelUnknown] = p.slice(5).map(Number);
      if (samples && plugged + drains <= samples && pauses <= plugged && uncertain <= 1) {
        m.mixed = p[1] === '1';
        m.context = { touch: p[2], scene: p[3], path: p[4], samples, plugged, drains, pauses, uncertain, kernelUnknown };
      }
    } else if (kind === 'F' && p.length === 5 && p[0] === '1' && p.every(natural)) {
      const [, covered, total, severe, slow] = p.map(Number);
      if (m.late && covered > 0 && covered <= m.late.to - m.late.from && total > 0 && severe <= m.hitches &&
          m.hitches <= total && slow <= total) m.frames = { covered, total, severe, slow };
    } else if (kind === 'G' && p.length === 7 && p[0] === '1' && p.every(natural)) {
      const [, total, count, low, fps, xos, both] = p.map(Number);
      if (count && count <= total && low <= count && fps > 0 && fps <= 999 && xos <= count && both <= Math.min(xos, low))
        m.peakSamples = { total, count, low, fps, xos, both };
    }
  }
  return list.sort((a, b) => b.id - a.id);
}
let wholeHistory = false;
function renderHistory(list) {
  if (!list.length) {
    el('history').replaceChildren(node('p', 'Belum ada catatan. Main minimal 1 menit, lalu keluar dari game.', 'empty'));
    return;
  }
  const rows = list.map(match => {
    const row = node('button', undefined, 'row'), text = node('span', `${match.name} · ${match.mode}`), graph = node('i', undefined, 'spark');
    text.append(node('em', `${when(match.id)} • ${match.mins} mnt • ${match.low}% di bawah target`));
    if (match.limits?.xos) text.append(node('em', 'XOS sempat meminta batas layar'));
    row.dataset.level = match.low >= 35 ? 'hot' : match.low >= 15 ? 'warm' : 'good';
    graph.append(spark(match.points));
    row.append(node('span', String(match.fps), 'badge'), text, graph);
    row.onclick = () => showMatch(match);
    return row;
  });
  // Four at first. The choice to see more lasts until the page is closed.
  if (!wholeHistory && rows.length > 5) {
    const more = node('button', `Lihat semua (${rows.length})`, 'row more');
    more.onclick = () => { wholeHistory = true; renderHistory(list); };
    rows.splice(4, rows.length, more);
  }
  el('history').replaceChildren(...rows);
}
// The longest covered stretch without a single frame of 50 ms or more.
function smoothest({ from, to, spans }) {
  let best = 0, last = from;
  for (const [start, end] of [...spans, [to, to]]) {
    best = Math.max(best, start - last);
    last = Math.max(last, end);
  }
  return best;
}
function chart(match) {
  const svg = drawn(null, 'svg', { viewBox: '0 0 320 150', class: 'chart', role: 'img', 'aria-label': `FPS rata-rata ${match.fps}, suhu papan tertinggi ${match.board} derajat` });
  const top = Math.max(match.goal, ...match.points.map(p => p[0]), 30);
  const x = i => 26 + (match.points.length > 1 ? i / (match.points.length - 1) : 0) * 266;
  const y = fps => 128 - Math.min(1, fps / top) * 116;
  if (match.late) {
    // Loading may run past the last FPS sample, so scale to whichever is later.
    const total = Math.max(match.late.to, match.mins * 60);
    for (const [start, end] of match.late.spans) {
      drawn(svg, 'rect', { class: 'hitch', x: (26 + start / total * 266).toFixed(1), y: 12, width: Math.max(2, (end - start) / total * 266).toFixed(1), height: 116 });
    }
  }
  const heat = c => 128 - Math.min(1, Math.max(0, (c - 30) / 30)) * 116;
  for (const part of [0, .5, 1]) {
    drawn(svg, 'line', { x1: 26, x2: 292, y1: y(top * part), y2: y(top * part), class: 'grid' });
    drawn(svg, 'text', { x: 21, y: y(top * part) + 3, 'text-anchor': 'end' }, String(Math.round(top * part)));
    drawn(svg, 'text', { x: 297, y: y(top * part) + 3 }, `${30 + 30 * part}°`);
  }
  for (const [name, value] of [['low', p => y(p[1])], ['hot', p => heat(p[2])], ['avg', p => y(p[0])]]) {
    drawn(svg, 'polyline', { class: name, points: match.points.map((p, i) => `${x(i).toFixed(1)},${value(p).toFixed(1)}`).join(' ') });
  }
  drawn(svg, 'text', { x: 26, y: 145 }, 'Mulai');
  drawn(svg, 'text', { x: 292, y: 145, 'text-anchor': 'end' }, `${match.mins} mnt`);
  return svg;
}
function limitShare(n, total) {
  if (!(total > 0) || n > total) return 'Tidak terbaca';
  if (n && n * 100 < total) return '<1%';
  return `${Math.round(n * 100 / total)}%`;
}
function showMatch(match) {
  if (dialog.open) return;
  const parts = [];
  if (match.points.length > 1) {
    const legend = node('p', undefined, 'legend');
    const marks = [['', 'FPS rata-rata'], ['faint', 'FPS terendah'], ['heat', 'Suhu papan']];
    if (match.late?.spans.length) marks.push(['hitch', 'Ada patah']);
    for (const [name, label] of marks) {
      const item = node('span');
      item.append(node('i', undefined, name), label);
      legend.append(item);
    }
    parts.push(chart(match), legend);
  }
  parts.push(factRow('FPS rata-rata', `${match.fps} dari ${match.goal}`), factRow('FPS <90% target', `${match.low}% sampel`),
    factRow('Papan / baterai tertinggi', `${match.board || '—'} / ${match.batt || '—'} °C`), factRow('Mode terakhir', match.mode));
  if (match.limits) {
    const { ticks, kernel, xos, unknown, drops, peak } = match.limits;
    parts.push(node('h3', 'Target dan batas panas'),
      factRow('Target tertinggi', `${peak} FPS`),
      factRow('Target ≥90 ke ≤60 FPS', `${drops} kali`),
      factRow('Batas CPU/GPU kernel', limitShare(kernel, ticks - (match.context?.kernelUnknown || 0))),
      factRow('Permintaan batas layar XOS', limitShare(xos, ticks - unknown)),
      node('small', 'Persentase dari sampel terbaca. XOS bisa meminta pembatasan meski FPS sesuai target. Target FPS bukan pengukuran Hz layar.' +
         (unknown ? ` Status XOS tidak terbaca pada ${unknown} sampel.` : ''), 'note'));
    const p = fpsCoverage(match) && match.peakSamples;
    if (p) parts.push(factRow(`Saat target ${peak} FPS`, `${p.fps} FPS · ${p.count}/${p.total} sampel`),
      factRow('FPS <90% saat target puncak', `${p.low} sampel · ${p.both} bersamaan dengan permintaan XOS`));
  }
  const facts = match.facts;
  if (facts) {
    parts.push(factRow(facts.profile ? 'Skala Android' : 'Skala lama · belum pasti', !facts.scale ? 'Belum diketahui' : facts.scale === 100 ? 'Asli' : `${facts.scale}%`));
    parts.push(factRow('Baterai', `${facts.from}% → ${facts.to}%${facts.drain > 0 ? ` · ${facts.drain} mA tanpa charger` : ` · charger ${facts.plugged}% sampel`}`));
    const net = networkLabels[observedPath(match)] || 'Jalur belum pasti';
    parts.push(factRow(net, facts.ping ? `RTT TCP P50/P90 ${facts.ping}/${facts.high} ms` : 'RTT tidak terukur'));
  }
  const score = matchScore(match);
  parts.push(factRow('Skor performa', score.score === null ? score.grade : `${score.score}/${score.weight} · ${score.grade}`),
    node('small', scoreDetail(score), 'note'));
  if (match.busy !== undefined) {
    parts.push(node('h3', 'Kelancaran dan GPU'));
    if (match.frames && match.frames.covered === match.late.to - match.late.from)
      parts.push(factRow('Rentang tanpa jeda ≥50 ms', minutes(smoothest(match.late))));
    if (match.worst > 0) parts.push(factRow('Patah 50 ms atau lebih', `${match.hitches} kali`), factRow('1% terendah', `${match.worst} FPS`));
    const pacing = framePacing(match);
    if (pacing?.hits) parts.push(factRow('Patah di awal · tengah · akhir', `${pacing.early} · ${pacing.middle} · ${pacing.end}`));
    parts.push(node('small', pacing ? `${pacing.verdict} ${pacing.note}` : 'Irama frame belum terukur.', 'note'));
    parts.push(factRow('Beban GPU rata-rata', `${match.busy}%`));
    if (match.full > 0) parts.push(factRow('Kecepatan GPU saat sibuk', `${match.mhz} dari 1003 MHz`));
    if (match.floor > 0) parts.push(factRow('GPU dijaga modul', `${match.floor}% waktu`));
  }
  const explain = (title, counts, labels, clear) => {
    parts.push(node('h3', title));
    const total = counts.reduce((a, b) => a + b, 0);
    const found = counts.map((count, i) => [count, i]).filter(([count]) => count > 0).sort((a, b) => b[0] - a[0]);
    if (!found.length) parts.push(node('p', clear));
    for (const [count, i] of found) {
      const share = Math.round(100 * count / total);
      const item = node('div', undefined, 'why'), gauge = node('div', undefined, 'gauge'), bar = node('i');
      bar.style.transform = `scaleX(${share / 100})`;
      gauge.append(bar);
      item.append(factRow(labels[i][0], `${share}%`), gauge, node('small', labels[i][1]));
      parts.push(item);
    }
  };
  if (match.reasons) {
    const labels = hitchCauses.map(c => [...c]);
    if (match.reasons.app) labels[2][1] = `Paling sibuk: ${match.reasons.app}${match.reasons.hits ? ` (${match.reasons.hits} jeda pada rentang terkait)` : ''}. Persen untuk seluruh kategori, bukan bukti penyebab.`;
    explain('Kondisi saat patah', match.reasons.counts, labels, 'Tidak ada konteks patah yang tercatat.');
  }
  explain('Saat FPS di bawah target', match.why, causes, 'Tidak ada sampel FPS rendah yang terkelompok.');
  openSheet(`${match.name} · ${when(match.id)}`, parts);
}

// ---- advice: what the last match says, and whether the last change helped

let matches = [], choices = new Map();
const scales = new Map(), activeProfiles = new Map();
const trait = (match, key) => key === 'mode' ? match.mode : match.facts[key];
const mean = (group, key) => group.reduce((sum, m) => sum + m[key] * m.mins, 0) / group.reduce((sum, m) => sum + m.mins, 0);
// Matches of this game before and after the newest change, all else being equal.
function compare(list) {
  const last = list[0];
  if (!last) return undefined;
  let found;
  for (const key of Object.keys(traits)) {
    const peers = list.filter(m => comparableSession(last, m, key));
    const other = peers.find(m => trait(m, key) !== trait(last, key));
    if (!other || found?.id > other.id) continue;
    const group = value => peers.filter(m => trait(m, key) === value);
    const [before, after] = [trait(other, key), trait(last, key)].map(value => ({ value, list: group(value) }));
    found = { id: other.id, key, before, after };
  }
  if (!found) return undefined;
  for (const side of [found.before, found.after]) Object.assign(side, { fps: Math.round(mean(side.list, 'fps')), low: Math.round(mean(side.list, 'low')) });
  const { before, after } = found;
  const gain = after.fps - before.fps, less = before.low - after.low;
  found.verdict = gain >= 0 && less >= 0 && (gain >= 4 || less >= 10) ? 1 :
    gain <= 0 && less <= 0 && (gain <= -4 || less <= -10) ? -1 : 0;
  found.sure = before.list.length > 1 && after.list.length > 1;
  return found;
}
// One step at a time, from the most likely cause of the last match.
function advise(match) {
  const tip = (level, title, text, action) => ({ level, title, text, action });
  if (!match) return tip('', 'Belum ada match', 'Main satu match, lalu buka lagi halaman ini.');
  if (match.mins < 3) return tip('', `${match.name} baru ${match.mins} menit`, 'Main minimal 3 menit supaya sarannya tepat.');
  const { facts, reasons, why } = match, scale = scales.get(match.app);
  // A legacy sample may describe a dormant custom mode, not the one used.
  const comparable = facts?.profile && activeProfiles.get(match.app) === facts.profile &&
    [60, 70, 80, 90, 100].includes(facts.scale) && [60, 70, 80, 90, 100].includes(scale);
  if (match.invalid || match.mixed) return tip('', 'Setelan atau data sesi berubah', 'Ulangi dengan satu setelan untuk membandingkan.');
  const ready = comparable && choices.get('Mode') === match.mode && choices.get('Pilihan XArena') === match.mode &&
    choices.get('Sesi aktif') === '0' &&
    !pending.has('touch') && state.get('touch') === match.context?.touch &&
    choices.get('Panas') === facts.heat && choices.get('Bersih') === facts.clean;
  // Something was changed since. The next match is the test.
  if (ready && facts.profile === 'custom' && scale !== facts.scale && comparableSession(match, match)) {
    return tip('good', `Resolusi ${scale === 100 ? 'asli' : scale + '%'} siap diuji`, `Buka ulang ${match.name} dan main satu match. Perbandingannya muncul di sini.`, ['Batalkan', ['scale', match.app, String(facts.scale)]]);
  }
  if (facts && choices.has('Panas') && choices.get('Panas') !== facts.heat) return tip('good', 'Batas panas sudah diganti', 'Main satu match lagi untuk melihat bedanya.');
  if (facts && choices.has('Bersih') && choices.get('Bersih') !== facts.clean) return tip('good', 'Penutup aplikasi latar sudah diganti', 'Main satu match lagi untuk melihat bedanya.');
  const plan = ready && adaptivePlan(match, matches, scales);
  if (plan) {
    const board = Number(choices.get('Papan')), batt = Number(choices.get('Suhu'));
    if (((plan.key === 'heat' && plan.value === 'open') || (plan.key === 'scale' && plan.value > scale)) &&
        !(board > 0 && board < 50000 && batt > 0 && batt < 430))
      return tip('', 'Periksa suhu dulu', 'Tunda menaikkan beban sampai suhu papan dan baterai terbaca dan HP lebih dingin.');
    const [, read] = traits[plan.key], best = read(plan.value), older = read(plan.current.value);
    const evidence = `Keyakinan ${plan.confidence}. Median skor ${Math.round(plan.best.score)} vs ${Math.round(plan.current.score)} dari ${plan.weight} poin (${plan.best.n} vs ${plan.current.n} match).`;
    if (plan.key === 'scale') return tip('good', `Resolusi ${best} terukur lebih stabil`, `${evidence} Main dengan setelan sekarang: ${older}. Coba ${best} lalu bandingkan lagi.`, [`Coba resolusi ${best}`, ['scale', match.app, String(plan.value)]]);
    if (plan.key === 'heat') return tip('good', `Batas panas ${best} terukur lebih stabil`, `${evidence} Setelan sekarang: ${older}.`, [plan.value === 'open' ? 'Longgarkan batas panas' : 'Pakai batas panas bawaan', ['thermal', plan.value]]);
    return tip('good', `Aplikasi latar ${best} terukur lebih stabil`, `${evidence} Main dengan setelan sekarang: ${older}.`, [plan.value === 'on' ? 'Tutup aplikasi latar saat main' : 'Biarkan aplikasi latar', ['clean', String(plan.value)]]);
  }
  if (match.limits?.drops)
    return tip('', 'Target FPS berubah', `Target turun dari ≥90 ke ≤60 FPS ${match.limits.drops} kali. Lobi dan pengaturan game juga bisa mengubah target. Penyebabnya belum pasti.`);
  if (match.limits?.xos) {
    const { xos, ticks, unknown } = match.limits;
    const scene = match.context?.scene === 'game' ? 'Adegan game teramati.' : 'Adegan campuran atau belum dipastikan.';
    return tip('', 'XOS sempat meminta batas layar', `${limitShare(xos, ticks - unknown)} sampel terbaca. ${scene} Ini belum membuktikan FPS game tertahan panas.`);
  }
  if (match.context && (!stableTarget(match) || !powerGroup(match) || match.context.scene === 'mixed'))
    return tip('', 'Kondisi sesi belum sebanding', 'Perlu sampel cukup dengan target dan kondisi charger yang tetap.');
  const repeated = reasons?.app && appPatterns(matches.filter(m => m.app === match.app)).apps.find(a => a.app === reasons.app);
  const noisy = repeated && tip('', 'Aktivitas latar berulang', `${gameName(repeated.app)} sibuk saat patah di ${repeated.matches} sesi. Ini belum membuktikan penyebab. Lihat RS4 Doctor → Game.`);
  const slow = facts?.ping > 0 && facts.high >= 150;
  if (match.low < 10) {
    if (noisy) return noisy;
    if (slow) return network(match, tip);
    const pacing = framePacing(match);
    if (!pacing?.adequate || matchScore(match).score === null)
      return tip('', 'Data kelancaran belum cukup', `Rata-rata ${match.fps} dari ${match.goal} FPS. Cek cakupan data di Riwayat match.`);
    if (pacing.perMin >= 3 || match.worst < match.goal * .5)
      return tip('warm', 'FPS dekat target, masih ada jeda', `${pacing.hits} jeda ≥50 ms. Lihat irama frame di Riwayat match.`);
    return tip('good', 'FPS dekat target', `Rata-rata ${match.fps} dari ${match.goal} FPS. Pertahankan setelan ini untuk pembandingan berikutnya.`);
  }
  const top = why.indexOf(Math.max(...why)), share = Math.round(100 * why[top] / (why.reduce((a, b) => a + b, 0) || 1));
  if (!share) return tip('', 'Data penurunan FPS belum cukup', 'Periksa riwayat sesi berikutnya.');
  if (top === 0) {
    return tip('hot', 'Batas kernel saat FPS turun', `${share}% sampel FPS rendah bertepatan dengan batas CPU/GPU. Kurangi beban atau kecerahan.${facts?.plugged ? ' Charger terhubung sebagian atau sepanjang sesi; pengaruhnya belum pasti.' : ''}`);
  }
  if (top === 1) {
    const next = { 100: 80, 90: 80, 80: 70, 70: 60 }[scale];
    // A first trial, never a claim that an unmeasured resolution wins.
    const gpuBound = m => m.low >= 10 && m.why[1] * 2 > m.why.reduce((a, b) => a + b, 0) && matchScore(m).score !== null;
    if (next && ready && facts.profile === 'custom' && scale === facts.scale && gpuBound(match) &&
        matches.some(m => m !== match && comparableSession(match, m) && gpuBound(m)) &&
        !matches.some(m => m.facts?.scale === next && comparableSession(match, m, 'scale')))
      return tip('warm', 'GPU bekerja penuh', `${share}% sampel FPS rendah bertepatan dengan GPU penuh. Polanya berulang. Skala ${next}% belum diuji pada kondisi ini.`, [`Coba resolusi ${next}%`, ['scale', match.app, String(next)]]);
    return tip('warm', 'GPU bekerja penuh', 'Turunkan kualitas grafik atau efek di dalam gamenya.');
  }
  if (noisy) return noisy;
  if (top === 3) {
    return tip('warm', 'CPU penuh', 'Beban CPU tinggi saat FPS rendah. Cek pola aplikasi latar di RS4 Doctor → Game.');
  }
  if (['Hemat Daya', 'Seimbang'].includes(match.mode)) return tip('', `Mode ${match.mode}`, 'Bandingkan dengan match lain sebelum mengaitkan penurunan FPS dengan mode XArena.');
  if (slow) return network(match, tip);
  return tip('', 'Penyebab belum pasti', 'Lobi, loading, jaringan atau batas FPS game juga bisa berpengaruh.');
}
function network({ facts }, tip) {
  const report = networkReport(matches);
  return tip('warm', 'Latensi TCP tinggi', `P50 ${facts.ping} ms, P90 ${facts.high} ms. ${report.summary} ${report.note}`);
}
function paintAdvice() {
  const { level, title, text, action } = advise(matches[0]), proof = compare(matches);
  el('advice').dataset.level = level;
  el('adviceTitle').textContent = title;
  el('adviceText').textContent = text;
  const button = el('adviceDo');
  button.hidden = !action;
  button.disabled = !fresh || !adviceReady;
  if (action) {
    button.textContent = action[0];
    button.onclick = async () => {
      const [kind, key, value] = action[1], turn = loads, id = matches[0].id;
      button.disabled = true;
      try {
        const consent = kind === 'thermal' ? confirmHeat(key) : kind === 'scale' ? confirmScale(key, scales.get(key), value) :
          kind === 'clean' && confirmed(`${action[0]}?|Pilihan penutupan aplikasi latar berlaku mulai sesi berikutnya. Bisa dikembalikan di Gaming.`);
        if (!await consent || !adviceReady || turn !== loads || suspended || document.hidden || page !== 'gaming') return;
        // Settings can also change outside the WebUI while the dialog is open.
        await load();
        const current = advise(matches[0]);
        if (turn + 1 !== loads || !adviceReady || document.hidden || suspended || page !== 'gaming' ||
            matches[0]?.id !== id || current.text !== text || current.action?.[1].join(' ') !== action[1].join(' ')) return;
        button.disabled = true;
        await say(...action[1]);
        await load();
      } finally { if (turn === loads) button.disabled = !fresh || !adviceReady; }
    };
  }
  el('proof').hidden = !proof;
  if (!proof) return;
  const { key, before, after, verdict, sure } = proof, [name, read] = traits[key];
  el('proofTitle').textContent = `${name}: ${read(before.value)} → ${read(after.value)}`;
  el('proofRows').replaceChildren(...[before, after].map(side => {
    const row = node('div', undefined, 'score-row'), gauge = node('div', undefined, 'gauge'), bar = node('i');
    bar.style.transform = `scaleX(${side.fps / Math.max(before.fps, after.fps, 1)})`;
    gauge.append(bar);
    row.append(node('span', `${read(side.value)} · ${side.list.length} match`), node('b', `${side.fps} FPS`), gauge);
    return row;
  }));
  const result = `Sampel FPS <90% target ${before.low}% → ${after.low}%.`;
  el('proofText').textContent = `${sure ? ['Hasil lebih rendah.', 'Belum terlihat bedanya.', 'Hasil lebih tinggi.'][verdict + 1] : 'Keyakinan rendah, sampel masih sedikit.'} ${result}`;
}

let modeSeen;
function showMode(name, animate = false) {
  const [text, cpu, heat, , cost] = xarena[name];
  choose(el('modeTabs'), name);
  el('modeName').textContent = name;
  el('modeText').textContent = text;
  el('modeUsed').hidden = name !== modeSeen;
  paintResponse(name);
  for (const [id, value] of [['modeCpu', cpu], ['modeHeat', heat], ['modeCost', cost]]) el(id).value = value;
  el('modeCard').classList.remove('changed');
  if (!animate) return;
  void el('modeCard').offsetWidth;
  el('modeCard').classList.add('changed');
}
onChoice(el('modeTabs'), value => showMode(value, true));
showMode('Performa');

function renderGaming(output, cached) {
  const fields = parse(output);
  matches = parseHistory(output);
  choices = fields;
  renderHistory(matches);
  paintAdvice();
  fill('gaming', fields);
  paintSwitches(fields, cached);
  const mlbb = fields.get('XOS MLBB') === 'on', route = fields.get('Peta MLBB');
  el('mlbbHint').textContent = route === 'mounted' ?
    (mlbb ? 'Profil disiapkan. Cek aturan yang dimuat XOS di Mesin gaming.' : 'Restart HP untuk kembali ke aturan game umum.') :
    !mlbb ? 'Di Performa, XOS meminta batas layar pada suhu papan 54 °C alih-alih 52 °C. Perlu restart HP.' :
    route === 'skipped' ? 'Profil dilewati saat boot. Periksa Log diagnostik.' : 'Tersimpan. Restart HP untuk memakai profil XOS 54 °C di Performa.';
  const mode = fields.get('Mode')?.replace('Ekstrem', 'Performa');
  if (Object.hasOwn(xarena, mode || '') && mode !== modeSeen) {
    modeSeen = mode;
    showMode(mode);
  }
  el('voice').hidden = fields.get('GVoice') !== 'belum terpasang';
  el('lastRelease').textContent = fields.get('Bypass lepas') || 'Belum pernah lepas sejak HP menyala';
  el('panelFix').textContent = fields.get('Panel') || 'Belum diperlukan sejak HP menyala';
  el('lastCpu').textContent = fields.get('Transisi') || 'Belum ada transisi tercatat';
  el('lastClean').textContent = fields.get('Latar') || 'Berjalan sekitar 10 detik setelah game mulai';
  el('policy').textContent = ({ 'thermal.conf': 'Bawaan sistem', 'thermal_policy_08.conf': 'Bawaan game', 'rs4_lite.conf': 'Lite', 'rs4_game.conf': 'Performa RS4' })[fields.get('Termal')] || fields.get('Termal') || '—';
}

function renderGames(output) {
  const list = [...output.matchAll(/^Game: ([\w.]+) (\d+) ([01])$/gm)];
  const profiles = new Map([...output.matchAll(/^Profil: ([\w.]+) (\w+) (\d+)$/gm)].map(([, app, mode, saved]) => [app, { mode, saved: Number(saved) }]));
  const fields = parse(output), size = (fields.get('Layar diubah') || fields.get('Layar asli') || '').replace('x', ' × ');
  // Proof on the spot that nothing stays behind: the size of the screen itself.
  el('screenSize').textContent = !size ? 'Hanya untuk game.' : fields.has('Layar diubah') ? `Layar HP sedang ${size}, diubah oleh aplikasi lain.` : `Hanya untuk game. Layar HP tetap ${size}.`;
  scales.clear();
  activeProfiles.clear();
  for (const [, name, scale, able] of list) if (able === '1' && profiles.get(name)?.saved > 0 &&
      (profiles.get(name).mode !== 'custom' || profiles.get(name).saved === Number(scale))) {
    scales.set(name, Number(scale));
    activeProfiles.set(name, profiles.get(name).mode);
  }
  paintAdvice();
  if (!list.length) {
    el('games').replaceChildren(node('p', 'Belum ada game yang dikenal. Buka gamenya sekali, lalu kembali ke sini.', 'empty'));
    return;
  }
  el('games').replaceChildren(...list.map(([, name, scale, able]) => {
    const box = node('div', undefined, 'game');
    if (able === '0') {
      box.append(factRow(gameName(name), 'Tidak didukung game ini'));
      return box;
    }
    const head = factRow(gameName(name), ''), group = node('div', undefined, 'seg');
    const profile = profiles.get(name);
    const modes = { standard: 'Standar', custom: 'Khusus', performance: 'Performa', battery: 'Hemat' };
    const info = node('p', '', 'caption');
    function describe(mode, saved) {
      const dormant = mode !== 'custom' && saved > 0 && saved < 100 ? ` · ${saved}% tersimpan di Khusus` : '';
      info.textContent = `Mode ${modes[mode] || 'belum diketahui'}${dormant}. Ukuran render belum diukur.`;
    }
    const show = value => { choose(group, value); head.lastChild.textContent = !Number(value) ? 'Belum terbaca' : value === '100' ? 'Asli' : `Skala ${value}%`; };
    group.append(...['100', '90', '80', '70', '60'].map(value => { const b = node('button', value === '100' ? 'Asli' : `${value}%`); b.dataset.value = value; return b; }));
    show(scale);
    onChoice(group, async value => {
      const before = [...group.children].find(b => b.getAttribute('aria-pressed') === 'true')?.dataset.value;
      if (value === before) return;
      const turn = loads;
      if (!adviceReady || !await confirmScale(name, before || scale, value) || turn !== loads || suspended || document.hidden) return;
      show(value);
      for (const b of group.children) b.disabled = true;
      try {
        toast(await run('scale', name, value));
        scales.set(name, Number(value));
        activeProfiles.set(name, 'custom');
        describe('custom', Number(value));
        paintAdvice();
      } catch (error) {
        show(before || scale);
        toast(error.message, true);
        if (/profil|terpilih/i.test(error.message)) info.textContent = error.message;
      }
      for (const b of group.children) b.disabled = false;
    });
    box.append(head, group);
    if (profile) {
      describe(profile.mode, profile.saved);
      box.append(info);
      if (!Number(scale) || !profile.saved) for (const b of group.children) b.disabled = true;
    }
    return box;
  }));
}

// ---- overlay

const hud = { size: '100', alpha: '80', rate: '1000', capture: '1', warn: '1', swipes: '3', items: ['cpu', 'gpu', 'chip'] };
let hudView = keep.get('view', 'mini');
if (!Object.hasOwn(hudViews, hudView)) hudView = 'mini';
function paintHud() {
  choose(el('hudView'), hudView);
  el('hudHint').textContent = hudViews[hudView];
  el('stage').dataset.view = hudView;
  el('stage').style.setProperty('--see', String(hud.alpha / 100));
  el('stage').style.setProperty('--big', String(hud.size / 100));
  el('hudCells').hidden = !hud.items.length;
  el('hudCells').replaceChildren(...hud.items.map(item => { const cell = node('i', hudCells[item][0]); cell.append(node('small', hudCells[item][1])); return cell; }));
  el('hudSize').value = hud.size;
  el('hudAlpha').value = hud.alpha;
  el('hudSizeText').textContent = `${hud.size}%`;
  el('hudAlphaText').textContent = `${hud.alpha}%`;
  for (const b of el('hudItems').children) b.setAttribute('aria-pressed', String(hud.items.includes(b.dataset.value)));
  choose(el('hudRate'), hud.rate);
  choose(el('hudSwipes'), hud.swipes);
  el('hudCapture').checked = hud.capture !== '0';
  el('hudWarn').checked = hud.warn !== '0';
}
function renderHud(output, cached) {
  for (const line of output.split('\n')) {
    const [key, value] = line.split('=');
    if (key === 'items') hud.items = value.split(',').filter(item => Object.hasOwn(hudCells, item)).slice(0, 4);
    else if (Object.hasOwn(hud, key) && /^\d+$/.test(value)) hud[key] = value;
    else if (key === 'on' && !pending.has('overlay')) state.set('overlay', value === '1' ? 'on' : 'off');
  }
  el('hudDemo').disabled = Boolean(cached);
  paintHud();
  paintControls();
}
const hudTimers = {};
function setHud(key, value) {
  hud[key] = value;
  paintHud();
  clearTimeout(hudTimers[key]);
  // Sliders send many values: write only where they stop.
  hudTimers[key] = setTimeout(() => run('hud', 'set', key, key === 'items' ? value.join() || 'none' : value).catch(error => toast(error.message, true)), 250);
}
el('hudSize').oninput = () => setHud('size', el('hudSize').value);
el('hudAlpha').oninput = () => setHud('alpha', el('hudAlpha').value);
el('hudCapture').onchange = () => setHud('capture', el('hudCapture').checked ? '1' : '0');
el('hudWarn').onchange = () => setHud('warn', el('hudWarn').checked ? '1' : '0');
onChoice(el('hudRate'), value => setHud('rate', value));
onChoice(el('hudSwipes'), value => setHud('swipes', value));
onChoice(el('hudItems'), value => {
  if (hud.items.includes(value)) setHud('items', hud.items.filter(item => item !== value));
  else if (hud.items.length < 4) setHud('items', [...hud.items, value]);
  else toast('Maksimal 4 info. Lepas satu dulu.', true);
});
onChoice(el('hudView'), value => { hudView = value; keep.set('view', value); paintHud(); });
const say = (...words) => run(...words).then(text => toast(text), error => toast(error.message, true));
el('hudDemo').onclick = () => say('hud', 'demo');
el('hudReset').onclick = () => say('hud', 'reset');
el('hudEdit').onclick = () => tune.showModal();

// ---- widget

const widgetKinds = {
  wide: 'Selebar layar. Baterai, suhu, RAM, match terakhir, dan empat tombol.',
  small: 'Dua kotak persegi. Lebarkan di beranda kalau ingin tombolnya juga.',
  slim: 'Satu baris saja: baterai, suhu, dan dua tombol.',
};
const widget = { kind: 'wide', look: 'glass', there: false };
function paintWidget() {
  choose(el('widgetKind'), widget.kind);
  choose(el('widgetLook'), widget.look);
  el('widgetHint').textContent = widgetKinds[widget.kind];
  el('shelf').dataset.kind = widget.kind;
  el('shelf').dataset.look = widget.look;
}
function renderWidget(output) {
  const fields = parse(output), count = Number(fields.get('Widget'));
  widget.there = Number.isFinite(count);
  if (fields.has('Latar widget')) widget.look = fields.get('Latar widget');
  el('widgetAdd').disabled = false;
  el('widgetAdd').textContent = count > 0 ? 'Tambah lagi' : 'Pasang di beranda';
  el('widgetDrop').disabled = !widget.there;
  paintWidget();
}
onChoice(el('widgetKind'), value => { widget.kind = value; paintWidget(); });
onChoice(el('widgetLook'), async value => {
  const before = widget.look;
  if (value === before) return;
  widget.look = value;
  paintWidget();
  // Without the app there is nothing to tell yet, but the choice is kept for it.
  try { toast(await run('widget', 'style', value)); } catch (error) { widget.look = before; paintWidget(); toast(error.message, true); }
});
el('widgetAdd').onclick = async () => {
  el('widgetAdd').disabled = true;
  if (!widget.there) toast('Memasang aplikasi RS4…');
  await say('widget', 'add', widget.kind);
  await load();
};
el('widgetDrop').onclick = async () => {
  if (!await confirmed('Hapus widget?|Semua widget RS4 hilang dari beranda dan aplikasinya dicopot. Bisa dipasang lagi kapan saja.')) return;
  el('widgetDrop').disabled = true;
  await say('widget', 'remove');
  await load();
};

// ---- processor and kernel

function renderProfile(output, cached) {
  const fields = parse(output);
  const small = (fields.get('Pilihan0') || '').split(/\s+/), big = (fields.get('Pilihan6') || '').split(/\s+/);
  if (small.length < 2 || big.length < 2) throw new Error('Profil CPU belum tersedia.');
  const saved = fields.get('Harian') || 'kernel';
  const names = Object.keys(governors).filter(g => g === 'kernel' || (small.includes(g) && big.includes(g)));
  el('daily').replaceChildren(...names.map(name => {
    const b = node('button', name === 'kernel' ? 'Ikuti kernel' : name);
    b.dataset.value = name;
    b.disabled = Boolean(cached);
    b.append(node('small', governors[name]));
    return b;
  }));
  choose(el('daily'), saved);
  el('dailyHint').textContent = governorHints[saved] || 'Governor khusus kernel ini. Di game, modul tetap mengatur prioritas thread.';
  for (const id of ['0', '6']) el('active' + id).textContent = (fields.get('CPU' + id) || '—').split(' ')[0];
  paintSwitches(fields, cached);
  el('kernelNote').textContent = fields.get('Kernel ket') || '—';
  el('engineNote').textContent = fields.get('Mesin ket') || '—';
  el('appsNote').textContent = fields.get('Aplikasi ket') || '—';
}
onChoice(el('daily'), async value => {
  choose(el('daily'), value);
  for (const b of el('daily').children) b.disabled = true;
  try {
    await run('governor', value);
    toast(value === 'kernel' ? 'Kembali mengikuti kernel' : `${value} aktif dan tersimpan`);
  } catch (error) {
    toast(error.message, true);
  }
  await load();
});

// ---- monitor

const track = [];
let series = keep.get('series', 'load');
const plots = {
  load: { lines: [['CPU', p => p.load], ['GPU', p => p.gpu]], unit: '%', range: () => [0, 100] },
  heat: { lines: [['Chip', p => p.soc], ['Papan', p => p.board], ['Baterai', p => p.batt]], unit: '°', range: v => [Math.floor(Math.min(...v, 30) / 5) * 5, Math.ceil(Math.max(...v, 50) / 5) * 5] },
  power: { lines: [['Daya', p => Math.abs(p.watts)]], unit: ' W', digits: 1, range: v => [0, Math.ceil(Math.max(...v, 3))] },
};
if (!Object.hasOwn(plots, series)) series = 'load';
function drawLive() {
  const plot = plots[series], svg = el('liveChart');
  choose(el('series'), series);
  svg.replaceChildren();
  const values = track.flatMap(p => plot.lines.map(([, get]) => get(p))).filter(Number.isFinite);
  const [low, high] = plot.range(values);
  const x = i => 30 + (60 - track.length + i) / 59 * 284, y = v => 116 - (Math.min(high, Math.max(low, v)) - low) / (high - low) * 104;
  for (const part of [0, .5, 1]) {
    const value = low + (high - low) * part;
    drawn(svg, 'line', { x1: 30, x2: 314, y1: y(value), y2: y(value), class: 'grid' });
    drawn(svg, 'text', { x: 25, y: y(value) + 3, 'text-anchor': 'end' }, String(Math.round(value * 10) / 10).replace('.', ','));
  }
  plot.lines.forEach(([, get], i) => {
    const points = track.map((p, at) => [x(at), get(p)]).filter(p => Number.isFinite(p[1])).map(p => `${p[0].toFixed(1)},${y(p[1]).toFixed(1)}`);
    if (points.length < 2) return;
    if (i === 0) drawn(svg, 'path', { class: 'area', d: `M${points.join('L')}V116H${points[0].split(',')[0]}Z` });
    drawn(svg, 'polyline', { class: `s${i + 1}`, points: points.join(' ') });
  });
  const last = track.at(-1);
  el('liveLegend').replaceChildren(...plot.lines.map(([name, get], i) => {
    const item = node('span');
    item.append(node('i', undefined, `s${i + 1}`), `${name} `, node('b', last ? unit(get(last), plot.unit, plot.digits) : '—'));
    return item;
  }));
}
onChoice(el('series'), value => { series = value; keep.set('series', value); drawLive(); });
el('cores').append(...Array.from({ length: 8 }, () => { const core = node('span'); core.append(node('i')); return core; }));
const bar = (id, part) => { el(id).style.transform = `scaleX(${Number.isFinite(part) ? Math.min(1, Math.max(0, part)) : 0})`; };

let sessionOpen = false;
function renderSession(saved, now) {
  const values = saved ? saved.split(/\s+/).map(Number) : [];
  const valid = point => point.length === 3 && point.every(Number.isInteger) && point[0] >= 0 && point[1] >= 0 && point[1] <= 100;
  const start = values.slice(0, 3);
  sessionOpen = valid(start) && values.length === 3;
  const end = sessionOpen ? now : values.slice(3);
  el('record').textContent = sessionOpen ? 'Selesai' : saved ? 'Mulai lagi' : 'Mulai';
  el('record').disabled = !valid(now);
  if (!saved) return;
  if (!valid(start) || !valid(end) || end[0] < start[0]) {
    el('sessionInfo').textContent = 'Data sesi belum lengkap. Segarkan Monitor.';
    return;
  }
  const delta = end[1] - start[1], temp = point => unit(point[2] / 10, ' °C', 1);
  el('sessionValue').textContent = `${start[1]}% → ${end[1]}% (${delta > 0 ? '+' : ''}${delta}%)`;
  el('sessionInfo').textContent = `${sessionOpen ? 'Berjalan' : 'Selesai'} · ${span(end[0] - start[0])} · ${temp(start)} → ${temp(end)}`;
}
function renderMonitor(output) {
  const now = sample(output), { fields, value, load, watts, current, voltage } = now;
  if (!fields.has('Persen')) throw new Error('Data monitor tidak tersedia.');
  track.push({ load: load[0], gpu: now.gpu, soc: now.soc, board: now.board, batt: now.batt, watts });
  if (track.length > 60) track.shift();
  drawLive();
  tween('watts', Math.abs(watts), v => unit(v, ' W', 2));
  el('direction').textContent = !Number.isFinite(watts) ? '—' : Math.abs(watts) < .05 ? 'Hampir nol' : watts > 0 ? 'Masuk ke baterai' : 'Keluar dari baterai';
  el('hz').textContent = (fields.get('Layar') || '—').replace(/[.,]00 Hz$/, ' Hz');
  el('fpsgo').textContent = ({ 0: 'FPSGO mati', 1: 'FPSGO aktif' })[fields.get('FPSGO')] || '—';
  [...el('cores').children].forEach((core, i) => { core.firstChild.style.transform = `scaleY(${Number.isFinite(load[i + 1]) ? Math.max(.03, load[i + 1] / 100) : 0})`; });
  for (const id of ['0', '6']) {
    const [gov, freq, max] = (fields.get('CPU' + id) || '').split(' ');
    el('gov' + id).textContent = gov || '—';
    el('mhz' + id).textContent = max > 0 ? `${unit(freq / 1e6, '', 1)} / ${unit(max / 1e6, ' GHz', 1)}` : '—';
  }
  el('gpu').textContent = unit(now.mhz, ' MHz');
  el('gpuLoad').textContent = `beban ${unit(now.gpu, '%')}`;
  // Bars run from 25 C to the point where this module or the chip steps back.
  for (const [id, degrees, warm, limit] of [['soc', now.soc, 70, 85], ['board', now.board, 50, 58], ['temp', now.batt, 43, 48]]) {
    tween(id, degrees, v => unit(v, ' °C', 1));
    bar(id + 'Bar', Number.isFinite(degrees) ? Math.max(.02, (degrees - 25) / (limit - 25)) : 0);
    el(id + 'Row').dataset.level = degrees >= limit - 1 ? 'hot' : degrees >= warm ? 'warm' : '';
  }
  el('ram').textContent = `${unit(now.total - now.free, '', 1)} / ${unit(now.total, ' GB', 1)}`;
  bar('ramBar', now.used / 100);
  const swap = value('SwapTotal') / 1048576, inside = swap - value('SwapFree') / 1048576, packed = Number((fields.get('ZRAM') || '').split(' ')[1]) / 1073741824;
  el('zram').textContent = `${unit(inside, '', 1)} / ${unit(swap, ' GB', 1)}`;
  bar('zramBar', inside / swap);
  el('zramNote').textContent = `Dimampatkan jadi ${unit(packed, ' GB', 2)} di RAM`;
  const [size, taken] = (fields.get('Simpan') || '').split(' ').map(n => Number(n) / 1048576);
  el('disk').textContent = `${unit(taken, '')} / ${unit(size, ' GB')}`;
  bar('diskBar', taken / size);
  const awake = /^([\d.]+) now at (\d+)/.exec(fields.get('Bangun') || '');
  el('uptime').textContent = awake ? span(Number(awake[1])) : '—';
  el('asleep').textContent = awake ? `${span(Math.max(0, awake[1] - awake[2] / 1e9))} (${Math.round(Math.max(0, 100 - awake[2] / 1e7 / awake[1]))}%)` : '—';
  el('volts').textContent = voltage > 0 ? unit(voltage / 1e6, ' V', 2) : '—';
  el('amps').textContent = (current > 0 ? '+' : '') + unit(current / 1000, ' mA');
  el('plug').textContent = ({ 0: 'Terlepas', 1: 'Terhubung' })[fields.get('Online')] || '—';
  el('pause').textContent = ({ 0: 'Tidak aktif', 1: current > 100000 ? 'Diminta, arus masih masuk' : 'Aktif' })[fields.get('Jeda')] || '—';
  renderSession(fields.get('Sesi'), [value('Detik'), value('Persen'), value('Suhu')]);
}
el('record').onclick = async () => {
  el('record').disabled = true;
  try { renderMonitor(await run(sessionOpen ? 'session-stop' : 'session-start')); } catch (error) { toast(error.message, true); }
};
el('busyRun').onclick = async () => {
  const button = el('busyRun');
  button.disabled = true;
  button.textContent = 'Mengukur…';
  try {
    const list = [...(await run('busy')).matchAll(/^Sibuk: ([\w.]+) ([\d.]+) ([01])$/gm)];
    const rows = list.map(([, name, share, able]) => {
      const row = node('div', undefined, 'app'), gauge = node('div', undefined, 'gauge'), line = node('i');
      line.style.transform = `scaleX(${Math.min(1, share / 100)})`;
      gauge.append(line);
      row.append(node('span', gameName(name)), node('b', unit(Number(share), '%')), gauge);
      row.title = name;
      if (able === '1') {
        const stop = node('button', 'Hentikan');
        stop.onclick = async () => {
          if (!await confirmed(`Hentikan ${gameName(name)}?|${name} berhenti sampai dibuka lagi. Notifikasinya juga berhenti.`)) return;
          stop.disabled = true;
          await say('stop', name);
        };
        row.append(stop);
      }
      return row;
    });
    el('busy').replaceChildren(...rows.length ? rows : [node('p', 'Semua aplikasi sedang tenang.', 'empty')], node('p', 'Persen dari satu inti CPU selama 2 detik.', 'caption'), button);
  } catch (error) {
    toast(error.message, true);
  }
  button.disabled = false;
  button.textContent = 'Periksa lagi';
};

// ---- loading: the last answers first, then fresh ones as they arrive

const renderers = { live: renderLive, status: renderStatus, control: renderControls, gaming: renderGaming, hud: renderHud, games: renderGames, profile: renderProfile, monitor: renderMonitor, widget: renderWidget, logs: renderLogs };
// What each page can show from memory while the phone is still answering.
const recalls = { home: ['control', 'status'], gaming: ['gaming', 'hud', 'control', 'games'], control: ['control', 'profile'], monitor: [], look: [], logs: [] };
let page = 'home', loads = 0, stream = 0, suspended = false;
if (['0', '2', '5', '15'].includes(keep.get('rate'))) el('auto').value = keep.get('rate');
function notice(text, error = false) {
  el('notice').hidden = !text;
  el('notice').textContent = text || '';
  el('notice').dataset.error = String(error);
}
const stamp = () => { el('updated').textContent = `Diperbarui ${new Date().toLocaleTimeString('id-ID')}`; };
let adviceReady = false;
function load() {
  if (doctor.open) return readDoctor();
  const at = logs.open ? 'logs' : page, turn = ++loads;
  adviceReady = false;
  el('adviceDo').disabled = true;
  stream++;
  if (document.hidden || suspended) return Promise.resolve();
  if (at === 'logs') {
    el('logRead').disabled = el('logClear').disabled = true;
    choose(el('logFilter'), filter);
    logNote('Membaca catatan RS4…');
  }
  let failed = '';
  const received = new Set();
  document.body.dataset.busy = '';
  return new Promise(resolve => {
    const finish = (code, error) => {
      clearTimeout(limit);
      if (code) failed ||= error || 'Gagal membaca perangkat.';
      if (turn === loads) {
        delete document.body.dataset.busy;
        el(at).dataset.ready = '';
        if (failed && code !== 3) webIssue(`Gagal membaca halaman ${pages[at] || 'Log diagnostik'}`);
        if (at === 'logs') {
          el('logRead').disabled = clearing;
          if (failed) { renderLogs(''); logNote(failed, true); }
        } else {
          notice(failed, true);
          if (at === 'gaming' && !failed && ['gaming', 'games', 'control'].every(k => received.has(k))) {
            adviceReady = true;
            paintAdvice();
          }
          if (!failed) { stamp(); follow(); }
        }
      }
      resolve();
    };
    const limit = setTimeout(() => finish(1, lost), 15000);
    listen(['page', at], (name, code, text) => {
      if (turn !== loads || (logs.open ? 'logs' : page) !== at || suspended) return;
      // The widget on the home screen was touched: show what is under the finger.
      if (name === 'go') return void select(text);
      try {
        if (code) throw new Error(text || 'Gagal membaca perangkat.');
        renderers[name](text);
        received.add(name);
        el(at).dataset.ready = '';
        if (recalls[at].includes(name)) keep.set('v31.' + name, text);
      } catch (error) {
        failed ||= error.message;
      }
    }, finish);
  });
}
// Live readings: one shell that keeps talking, instead of a new one every time.
function follow() {
  const at = page, mine = ++stream;
  const seconds = at === 'home' ? 3 : at === 'monitor' ? Number(el('auto').value) : 0;
  // Without spawn() a stream would freeze the page for as long as it runs.
  if (!seconds || document.hidden || suspended || !window.ksu?.spawn) return;
  listen(['stream', at, String(seconds)], (name, code, text) => {
    if (mine !== stream || document.hidden || code || sheets.some(s => s.open)) return;
    try { renderers[name](text); stamp(); } catch {}
  }, code => { if (code === 0 && mine === stream) follow(); });
}
const remembered = new Set();
function remind() {
  for (const name of recalls[page]) {
    const text = keep.get('v31.' + name);
    if (!text || remembered.has(name)) continue;
    remembered.add(name);
    try { renderers[name](text, true); el(page).dataset.ready = ''; } catch {}
  }
}

function select(next) {
  if (page === next || !Object.hasOwn(pages, next)) return;
  el(next).dataset.from = order.indexOf(next) > order.indexOf(page) ? 'right' : 'left';
  page = next;
  const nav = document.querySelector('nav');
  nav.dataset.page = next;
  el('pageName').textContent = pages[next];
  window.scrollTo?.(0, 0);
  for (const name of order) el(name).hidden = name !== next;
  for (const b of all('button', nav)) b.setAttribute('aria-pressed', String(b.dataset.page === next));
  el('refresh').hidden = next === 'look';
  el('updated').textContent = '';
  notice();
  remind();
  // Show the page first. Its slide runs on while the shell starts.
  requestAnimationFrame(() => setTimeout(() => { if (page === next) load(); }, 30));
}
for (const b of all('nav button')) b.onclick = () => select(b.dataset.page);
for (const b of all('[data-go]')) b.onclick = () => select(b.dataset.go);
el('refresh').onclick = () => load();
el('auto').onchange = () => { keep.set('rate', el('auto').value); follow(); };

// Sheets: tap outside, or pull down from the top, to close.
for (const sheet of sheets) {
  let y;
  sheet.onclick = event => {
    if (event.target === sheet && event.clientY < sheet.getBoundingClientRect().top) sheet.close();
  };
  sheet.addEventListener('touchstart', event => {
    const free = sheet.scrollTop <= 0 && event.touches.length === 1 && !event.target.closest?.('input[type=range], #logList');
    y = free ? event.touches[0].clientY : undefined;
  }, { passive: true });
  sheet.addEventListener('touchmove', event => {
    if (y === undefined) return;
    const pull = event.touches[0].clientY - y;
    if (pull <= 0 || sheet.scrollTop > 0) return;
    sheet.classList.add('dragging');
    sheet.style.translate = `0 ${pull}px`;
  }, { passive: true });
  const release = event => {
    if (y === undefined) return;
    const pull = event.changedTouches[0].clientY - y;
    y = undefined;
    const dragged = sheet.classList.contains('dragging');
    sheet.classList.remove('dragging');
    sheet.style.translate = '';
    if (dragged && event.type === 'touchend' && pull > 90) sheet.close();
  };
  sheet.addEventListener('touchend', release);
  sheet.addEventListener('touchcancel', release);
}

// Swipe between pages. Leave the screen edges to Android's back gesture and
// sliders to themselves.
let swipe;
const main = document.querySelector('main');
main.addEventListener('touchstart', event => {
  const touch = event.touches[0];
  const edge = touch.clientX < 28 || touch.clientX > window.innerWidth - 28;
  swipe = event.touches.length === 1 && !edge && !event.target.closest?.('input[type=range]') ? { x: touch.clientX, y: touch.clientY, at: Date.now() } : undefined;
}, { passive: true });
main.addEventListener('touchend', event => {
  if (!swipe) return;
  const { clientX, clientY } = event.changedTouches[0];
  const dx = clientX - swipe.x;
  const quick = Date.now() - swipe.at < 500;
  const flat = Math.abs(clientY - swipe.y) < Math.abs(dx) / 2;
  swipe = undefined;
  const next = order[order.indexOf(page) + (dx < 0 ? 1 : -1)];
  if (quick && flat && Math.abs(dx) > 70 && next) select(next);
}, { passive: true });

// Answers that are still on their way no longer count: load() asks again.
function leave() {
  stream++;
  loads++;
  hush();
}
document.addEventListener('visibilitychange', () => {
  document.body.toggleAttribute('data-still', document.hidden);
  if (document.hidden) leave();
  else load();
});
window.addEventListener('pagehide', () => { suspended = true; leave(); });
window.addEventListener('pageshow', () => {
  if (!suspended) return;
  suspended = false;
  load();
});

const hour = new Date().getHours();
installGuides();
installDoctor();
el('hello').textContent = `Selamat ${hour < 4 ? 'malam' : hour < 11 ? 'pagi' : hour < 15 ? 'siang' : hour < 18 ? 'sore' : 'malam'} · itel RS4`;
paintTheme();
paintHud();
paintWidget();
drawLive();
remind();
load();
