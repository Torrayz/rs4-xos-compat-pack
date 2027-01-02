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
  'com.tencent.igfit': 'PUBGM FLASH',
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
  'Gaming → Renderer per game: pilih Bawaan, GLES Mali atau ANGLE untuk game OpenGL ES.',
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
