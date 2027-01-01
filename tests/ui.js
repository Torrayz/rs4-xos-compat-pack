// bun tests/ui.js, from the pack directory. Reads need root; every write is simulated.
import { Window } from 'happy-dom';
import { strict as assert } from 'node:assert';
import * as css from 'css-tree';

const dir = 'module/', ui = dir + 'webroot/';
const [html, style] = await Promise.all(['index.html', 'style.css'].map(f => Bun.file(ui + f).text()));
const code = (await Promise.all([...html.matchAll(/<script src="([\w.-]+)" defer>/g)].map(([, f]) => Bun.file(ui + f).text()))).join('\n');
const errors = [];
css.parse(style, { onParseError: e => errors.push(`${e.line}: ${e.message}`) });
assert.deepEqual(errors, []);

// ---- real answers of this phone, made independent of its present state
const su = (command, stdin) => {
  const r = Bun.spawnSync(['su', '-c', command], { stdin: stdin ?? 'ignore' });
  assert.equal(r.exitCode, 0, command + r.stderr);
  return r.stdout.toString().trim();
};
const real = {}, stage = su('mktemp -d /dev/rs4-ui-test.XXXXXXXX');
assert.match(stage, /^\/dev\/rs4-ui-test\.[a-zA-Z0-9]+$/);
try {
  su(`cp /data/adb/modules/rs4_compat_pack/*.sh /data/adb/modules/rs4_compat_pack/*.sha256 /data/adb/modules/rs4_compat_pack/module.prop /data/adb/modules/rs4_compat_pack/hud.dex ${stage}/`);
  for (const f of ['action', 'smart', 'monitor', 'pageowner', 'bootimage', 'bootguard', 'appcode', 'control', 'play', 'turbo', 'game-action', 'xos-game', 'widget', 'journal']) su(`cat > ${stage}/${f}.sh`, await Bun.file(`${dir}${f}.sh`).arrayBuffer());
  su(`sed -i 's|^pl_set=.*|pl_set=${stage}/set|' ${stage}/play.sh`);
  su(`sed -i 's|^live=.*|live=${stage}/live|' ${stage}/action.sh`);
  for (const [name, expected] of Object.entries({ gaming: ['gaming', 'hud', 'control', 'games'], doctor: ['status', 'monitor'] })) {
    const page = su(`sh ${stage}/action.sh page ${name}`);
    assert.deepEqual(page.split('\n').map(l => l.split(' ').slice(0, 2).join(' ')), expected.map(section => '@@' + section + ' 0'));
    assert(page.includes('\x1f'));
  }
  assert.match(su(`sh ${stage}/action.sh page health`), /^@@health 0/);
  for (const a of ['live', 'status', 'gaming', 'monitor', 'profile', 'control', 'games', 'worker', 'hud status', 'widget']) real[a] = su(`sh ${stage}/action.sh ${a}`);
} finally { su(`rm -r ${stage}`); }
const put = (text, fields) => {
  for (const [key, value] of Object.entries(fields)) {
    const line = new RegExp(`^${key}: .*$`, 'm');
    text = line.test(text) ? text.replace(line, `${key}: ${value}`) : `${text}\n${key}: ${value}`;
  }
  return text;
};
const history = ['M|1798038200|MLBB|Performa|36|97|113|43|52|42|0|60|100|10|15|54|37|88|33|720|12', 'P|120,110,42 90,90,48 80,30,52', 'H|30|2160|30-60:9 90-120:25 1980-2010:3', 'S|20|5|10|2|com.google.android.youtube', 'D|100|wifi|80|52|0|640|open|on|38|95|400',
  'M|1798041000|com.dts.freefiremax|Seimbang|5|59|60|0|44|38|0|0|0|0|0', 'P|60,58,41', 'M|rusak|x'].join('\n');
const plain = text => text.replace(/^[MPHSDTVFGA]\|.*\n?/gm, '').trim();
const base = {
  live: put(real.live, { Persen: 60, Suhu: 360, Arus: -500000, Tegangan: 4000000, Online: 0, Jeda: 0, SoC: 45000, Papan: 40000, GED: 71, GPU: 754000, MemTotal: 8000000, MemAvailable: 3200000 }),
  status: put(plain(real.status), { Baterai: '60% • -300 mA', 'Suhu baterai': '36.0 °C', 'Suhu papan': '40.0 °C', 'RAM tersedia': '3500 MB', 'Mesin gaming': 'Siaga: menunggu game', 'Pengaman boot': 'aktif, boot terakhir lancar', Kapasitas: 4900, Charger: 'Tidak terhubung', NFC: 'layanan tersedia', 'Batas pengisian': '90%' }) + '\n' + history,
  gaming: put(plain(real.gaming), { Mode: 'Performa', Termal: 'thermal.conf', Panas: 'open', 'XOS MLBB': 'off', 'Peta MLBB': 'none', Bersih: 'on', Otomatis: 'on', Suara: 'fast', GVoice: '4 model terpasang', 'Bypass lepas': '22:14 • tegangan adaptor turun', Panel: '22:09 • menghentikan beban 97% satu inti' }) + '\n' + history,
  control: put(real.control, { Layar: 10000, Warna: 100, Animasi: 1, DNS: 'auto', Swap: 100, Penjadwal: 'mq-deadline', 'Penjadwal pilihan': 'mq-deadline kyber none', Gelap: 'on', Hemat: 'off', Senyap: 'off', Pindai: 'on', Bypass: 'off', Overlay: 'on', 'Wi-Fi main': 'on', 'Senyap main': 'off', 'Data main': 'off', 'Kunci panel': 'on', 'Anti salah sentuh': 'off' }),
  profile: put(real.profile, { Harian: 'schedutil', Kernel: 'on', Mesin: 'on', Aplikasi: 'on' }).replace(/^(CPU[06]): .*/gm, '$1: schedutil'),
  monitor: put(real.monitor, { Persen: 60, Suhu: 440, Arus: -500000, Tegangan: 4000000, Papan: 57500, SoC: '', Detik: 5000, Layar: '120,00 Hz', Bangun: '7200.50 now at 5400000000000 nsecs' }).replace(/^Sesi: .*\n?/m, ''),
  games: 'Layar asli: 720x1612\nGame: com.mobile.legends 100 1\nGame: com.other.racer 100 0\nGame: com.new.zzz9 90 1', 'hud status': 'on=1\nrunning=0\nsize=110\nitems=cpu,gpu,chip\nlock=1\nswipes=3',
  memory: 'Total RAM (PSS): 4,63 MiB', widget: 'Widget: belum\nLatar widget: glass', busy: 'Sibuk: com.contoh.belanja 72.5 1\nSibuk: android 20.1 0',
  logs: '1798639946001|W|Sentuhan|Gagal menulis\n1798639946000|I|RS4MLFocus|Game dimulai\n1798639946002|E|APK|<b>Crash</b>\n1798639946082|S|RS4XArenaBypass|Jeda terverifikasi\nbaris rusak',
  health: 'Laporan: 2\nTerakhir: 01/01 03:00\nSumber: Otomatis\nStatus: perhatian\nBaterai: kapasitas 27% · suhu 40,0 °C · kapasitas penuh belum terverifikasi\nPengisian: charger terhubung · mode normal\nRAM: RAM tersedia 3,0 GiB dari 7,5 GiB (40%)\nTren: Ringkasan pertama\nSensor: 2 valid, 1 nilai tidak valid\nPenyimpanan: UFS life_time_a 0x02\nSaran: Sebagian data belum terverifikasi',
};
for (const [name, text] of Object.entries(real)) assert.match(text, /\S/, name);
base.control = put(base.control, { 'Respons sentuhan': 'auto' });
assert.match(real.monitor, /^cpu7 [\d ]+$/m); assert.match(real.monitor, /^Bangun: [\d.]+ now at \d+/m); assert.match(real.monitor, /^Simpan: \d+ \d+$/m);
assert.match(real.control, /^Penjadwal: \S+$/m); assert.match(real.widget, /^Widget: (belum|\d+)/); assert.match(real.control, /^Kunci panel: on$/m); assert.match(real.games, /^Game: [\w.]+ \d+ [01]$/m);
assert.match(real.games, /^Layar asli: \d+x\d+$/m); assert.match(real.status, /^Kapasitas: \d{4}$/m); assert.match(real.status, /^Pengaman boot: \S/m); assert.match(real.status, /^Mesin gaming: \S/m);

// ---- static checks
// tr of Android never returns when a process ends while its /proc file is read.
for (const f of [...new Bun.Glob('module/*.sh').scanSync('.'), ...new Bun.Glob('tools/*.sh').scanSync('.')]) assert(!/\btr\b[^|;\n]*<[^|;\n]*(\/proc\/|cmdline)/.test((await Bun.file(f).text()).replace(/^\s*#.*$/gm, '')), f + ': tr membaca /proc');
{
  const { document } = new Window(); document.write(html);
  const ids = [...document.querySelectorAll('[id]')].map(x => x.id);
  assert.deepEqual(ids.filter((x, i) => ids.indexOf(x) !== i), []);
  const used = [...code.matchAll(/\bel\('([\w-]+)'\)|\b(?:tween|ring|bar|fill)\('([\w-]+)'/g)].map(x => x[1] || x[2]);
  assert.deepEqual([...new Set(used)].filter(x => !ids.includes(x)), []);
  assert.deepEqual([...document.querySelectorAll('use')].map(x => x.getAttribute('href').slice(1)).filter(x => !ids.includes(x)), []);
  assert(!/ style=| on\w+=/.test(html) && /default-src 'none'/.test(html));
  assert.equal(/v(\d+\.\d+)/.exec(document.querySelector('.about').textContent)[1], /^version=v(\S+)$/m.exec(await Bun.file(dir + 'module.prop').text())[1]);
}

// The last round has a manager without spawn(): slower, but everything works.
for (const [reduced, plainExec] of [[true, false], [false, false], [true, true]]) {
  const data = { ...base }, calls = [], streams = [], timers = new Map(), frames = new Map();
  const hushed = [], files = new Map();
  let seq = 0, fail = false, clock = 1000, jump = '';
  const window = new Window({ width: 360, height: 800, settings: { disableJavaScriptFileLoading: true, disableCSSFileLoading: true, disableJavaScriptEvaluation: true } });
  const { document, localStorage } = window;
  document.write(html);
  const el = id => document.getElementById(id), text = id => el(id).textContent;
  window.matchMedia = () => ({ matches: reduced });
  localStorage.setItem('rs4.palette', 'sunset');
  const shown = { refresh: 'Layar', color: 'Warna', anim: 'Animasi', dns: 'DNS', swap: 'Swap', io: 'Penjadwal', dark: 'Gelap', saver: 'Hemat', quiet: 'Senyap', scan: 'Pindai', bypass: 'Bypass', fastwifi: 'Wi-Fi main', silent: 'Senyap main', firstdata: 'Data main', lock: 'Kunci panel', touch: 'Respons sentuhan' };
  // Every reading is 100 ticks later than the one before, 25 of them idle.
  const later = output => output.replace(/^(cpu\d*) +(\d+) (\d+) (\d+) (\d+)/gm, (_, core, a, b, c, d) => `${core} ${+a + 75} ${b} ${c} ${+d + 25}`);
  const read = name => { if (name === 'live' || name === 'monitor') data[name] = later(data[name]); return data[name === 'hud' ? 'hud status' : name]; };
  const section = name => `@@${name} 0 ${read(name).replaceAll('\n', '\x1f')}`;
  const layout = { home: ['live', 'control', 'status', 'live'], gaming: ['gaming', 'hud', 'control', 'games'], control: ['control', 'profile'], monitor: ['monitor', 'monitor'], look: ['widget'], logs: ['logs'] };
  Object.assign(layout, { doctor: ['status', 'monitor'], signal: ['signal'], rest: ['rest'], coach: ['gaming'], health: ['health'] });
  shown.reserve = 'Hemat otomatis';
  const answer = line => {
    const [a, b, c] = line.split(' ');
    if (a === 'page') { const first = jump ? `@@go 0 ${jump}\n` : ''; jump = ''; return [0, first + layout[b].map(section).join('\n')]; }
    if (data[line]) return [0, data[line]];
    if (fail) return [1, 'Gagal simpan'];
    if (line === 'logs clear') { data.logs = ''; return [0, 'Log dihapus']; }
    if (a === 'widget') { data.widget = b === 'add' ? put(data.widget, { Widget: (parseInt(/^Widget: (.*)$/m.exec(data.widget)[1], 10) || 0) + 1 }) : b === 'remove' ? put(data.widget, { Widget: 'belum' }) : put(data.widget, { 'Latar widget': c }); return [0, 'OK ' + line]; }
    if (a === 'scale') data.games = data.games.replace(new RegExp(`^Game: ${b} \\d+`, 'm'), `Game: ${b} ${c}`)
      .replace(new RegExp(`^Profil: ${b} custom \\d+`, 'm'), `Profil: ${b} custom ${c}`);
    if (a === 'set') data.control = put(data.control, { [shown[b]]: c });
    else if (a === 'hud' && /^(on|off)$/.test(b)) data.control = put(data.control, { Overlay: b });
    else if (a === 'governor') data.profile = put(data.profile, { Harian: b, CPU0: b, CPU6: b });
    else if (['kernel', 'engine', 'apps'].includes(a)) { const key = { kernel: 'Kernel', engine: 'Mesin', apps: 'Aplikasi' }[a]; data.profile = put(data.profile, { [key]: b, [key + ' ket']: 'uji ' + b }); }
    else if (['thermal', 'mlbb', 'clean', 'auto', 'delay'].includes(a)) data.gaming = put(data.gaming, { [{ thermal: 'Panas', mlbb: 'XOS MLBB', clean: 'Bersih', auto: 'Otomatis', delay: 'Suara' }[a]]: b });
    else if (a === 'session-start') return [0, put(data.monitor, { Sesi: '5000 60 440' })];
    else if (a === 'session-stop') return [0, put(data.monitor, { Sesi: '5000 60 440 8700 41 415' })];
    return [0, 'OK ' + line];
  };
  // The readers also say which page they belong to and how often it has asked. With spawn() they put their answers into a file.
  const command = full => { const line = full.split('action.sh ')[1].replace(/^((?:page|stream) .*) v[0-9a-z]+ \d+$/, '$1').replace(/^serve v[0-9a-z]+ \d+ /, ''); calls.push(line); return line; };
  window.ksu = plainExec ? { exec(full, _, name) { const [code, out] = answer(command(full)); window[name](code, out, ''); } } : { spawn(full, args, options, name) {
    assert.equal(args + options, '[]{}');
    const line = command(full), child = window[name], say = text => text.split('\n').forEach(l => child.stdout.emit('data', l));
    const served = /serve (v[0-9a-z]+) (\d+) /.exec(full);
    if (/^(page|stream) /.test(line)) {
      assert(served, full); files.clear(); const key = `live/${served[1]}.${served[2]}`, add = text => { if (files.has(key)) files.set(key, files.get(key) + text + '\n'); };
      files.set(key, ''); child.emit('exit', 0);
      if (line.startsWith('page ')) { add(answer(line)[1]); add('@@end 0 '); }
      else streams.push({ line, send: () => add(section(line.includes('home') ? 'live' : 'monitor')), end: code => add(`@@end ${code} `) });
      return;
    }
    const [code, out] = answer(line);
    say(out);
    child.emit('exit', code);
  }, exec(full) { hushed.push(full.split('action.sh ')[1]); } };
  // The manager knows installed apps by name. It refuses anything else.
  let asked = 0;
  window.ksu.getPackagesInfo = list => { asked++; const [name] = JSON.parse(list); return JSON.stringify([name === 'com.new.zzz9' ? { packageName: name, appLabel: 'Balap Liar 3D' } : { packageName: name, error: 'not found' }]); };
  const smart = await new Function('document', 'window', 'localStorage', 'setTimeout', 'clearTimeout', 'requestAnimationFrame', 'cancelAnimationFrame', 'performance', 'fetch',
    code + '\nreturn { parseHistory, matchScore, framePacing, adaptivePlan, thermalForecast, appPatterns, networkReport, gameReport };')(
    document, window, localStorage, (f, ms) => { timers.set(++seq, [ms, f]); return seq; }, i => timers.delete(i),
    f => { frames.set(++seq, f); return seq; }, i => frames.delete(i), { now: () => clock },
    async path => files.has(path) ? { ok: true, text: async () => files.get(path) } : { ok: false });

  const play = () => { for (let n = 0; n < 20 && frames.size; n++) { clock += 100; for (const [i, f] of [...frames]) { frames.delete(i); f(clock); } } };
  const due = ms => { for (const [i, [t, f]] of [...timers]) if (t === ms) { timers.delete(i); f(); } };
  const settle = async () => { for (let round = 0; round < 3; round++) { for (let i = 0; i < 40; i++) await Promise.resolve(); play(); due(30); due(80); } };
  const fire = async ms => { due(ms); await settle(); };
  const tick = async () => { streams.at(-1).send(); due(600); await settle(); };
  const following = line => plainExec || (assert.equal(streams.at(-1)?.line, line), true);
  const click = async (node, at = node) => { assert(node && !node.disabled, 'tombol'); const e = new window.Event('click', { bubbles: true }); Object.defineProperty(e, 'target', { value: at }); node.onclick(e); await settle(); };
  const press = id => click(el(id));
  const pick = (group, value) => { const g = typeof group === 'string' ? el(group) : group; const b = [...g.children].find(x => x.dataset.value === value); assert(b, value); return click(g, b); };
  const chosen = group => [...group.children].filter(b => b.getAttribute('aria-pressed') === 'true').map(b => b.dataset.value).join();
  const control = name => document.querySelector(`[data-control=${name}]`);
  const flip = async (id, on) => { assert(!el(id).disabled, id); el(id).checked = on; el(id).onchange(); await settle(); };
  const go = name => click(document.querySelector(`nav [data-page=${name}]`));
  await settle();

  // Dashboard
  const homeCalls = plainExec ? ['page home'] : ['page home', 'stream home 3'];
  assert.deepEqual(calls, homeCalls);
  assert.equal(text('level'), '60%'); assert.equal(text('flowText'), '2,0 W keluar · 500 mA'); assert.equal(text('homeBoard'), '40°'); assert.equal(text('nowGpu'), '71%'); assert.equal(text('nowRam'), '60%'); assert.equal(text('limit'), '90%');
  assert.equal(text('nowCpu'), '75%');
  // The stream moves the dashboard without a single new command, and is renewed when it ends.
  if (!plainExec) { const n = calls.length; data.live = put(data.live, { Persen: 61 }); await tick(); assert.equal(text('level'), '61%'); assert.equal(calls.length, n); streams.at(-1).end(0); due(600); await settle(); assert.equal(calls.at(-1), 'stream home 3'); assert.equal(streams.length, 2); streams.at(-1).end(3); assert.equal(streams.length, 2); data.live = put(data.live, { Persen: 60 }); await press('refresh'); }
  assert.equal(el('ringCpu').querySelector('.arc').style.strokeDashoffset, '18.75');
  assert.equal(text('matchName'), 'Free Fire MAX · Seimbang'); assert.equal(text('matchFps'), '59'); assert.equal(el('match').hidden, false);
  assert.equal(document.querySelector('#home [data-key="NFC"]').textContent, 'layanan tersedia');
  assert.equal(document.documentElement.style.getPropertyValue('--h1'), '18'); assert.equal(el('palettes').children.length, 16);

  // Ready to play: thresholds and the sheet with the reasons
  const ready = async change => { data.status = put(base.status, change); await press('refresh'); return `${text('readyTitle')} ${el('ready').dataset.level} ${text('readyText')}`; };
  assert.equal(await ready({}), 'Siap good Semua aman'); assert.equal(await ready({ Baterai: '29% • 0 mA' }), 'Bisa main warm 1 catatan'); assert.equal(await ready({ Baterai: '30% • 0 mA' }), 'Siap good Semua aman');
  // Time left at the pace of the last match on battery: 4900 mAh, 58 of 60 percent, 580 mA.
  data.status = base.status.replace(/M\|1798041000[^]*/, 'M|1798041000|com.dts.freefiremax|Seimbang|5|59|60|0|44|38|0|0|0|0|0|40|0|60|10|700|0\nD|100|wifi|80|75|0|580|open|on|0|0|0'); await press('refresh'); await press('ready'); assert.match(el('summary').textContent, /Baterai 60%Cukup sekitar 4 jam 50 mnt main/); el('details').close();
  assert.equal(await ready({ Baterai: '12% • 0 mA' }), 'Tunggu hot 1 catatan'); assert.equal(await ready({ 'Suhu baterai': '43.5 °C' }), 'Tunggu hot 1 catatan'); assert.equal(await ready({ 'RAM tersedia': '1200 MB' }), 'Bisa main warm 1 catatan'); assert.equal(await ready({ 'Mesin gaming': 'Belum berjalan' }), 'Tunggu hot 1 catatan');
  assert.equal(await ready({ Baterai: '12% • 0 mA', Charger: 'Terhubung', 'Sakelar bypass': 'Mati' }), 'Bisa main warm 1 catatan');
  await press('ready'); assert(el('details').open); assert.equal(el('summary').children.length, 5); el('details').close(); data.status = base.status;

  // Quick controls: shown at once, taken back when the phone refuses
  const quick = name => document.querySelector(`[data-toggle=${name}]`), state = name => quick(name).getAttribute('aria-pressed');
  assert.equal(state('overlay') + state('dark') + state('bypass'), 'truetruefalse');
  await click(quick('overlay')); assert.equal(calls.at(-1), 'hud off'); assert.equal(state('overlay'), 'false'); await click(quick('overlay')); assert.equal(calls.at(-1), 'hud on');
  await click(quick('bypass')); assert(calls.includes('set bypass on')); assert.equal(state('bypass'), 'true');
  fail = true; await click(quick('quiet')); assert.equal(state('quiet'), 'false'); assert.equal(text('toast'), 'Gagal simpan'); assert.equal(el('toast').dataset.error, 'true'); fail = false;
  await click(document.querySelector('#home [data-do=clean]')); assert(calls.includes('do clean')); assert.equal(text('toast'), 'OK do clean');

  // Swipes: pages, not the edges, not sliders
  const touch = (at, type, x, y) => { const e = new window.Event(type, { bubbles: true }); e.touches = type === 'touchend' ? [] : [{ clientX: x, clientY: y }]; e.changedTouches = [{ clientX: x, clientY: y }]; at.dispatchEvent(e); };
  const swipe = async (from, to, at = document.querySelector('main')) => { touch(at, 'touchstart', from, 400); touch(at, 'touchend', to, 410); await settle(); return document.querySelector('nav').dataset.page; };
  const before = streams.at(-1); assert.equal(await swipe(10, 200), 'home'); assert.equal(await swipe(300, 260), 'home'); assert.equal(await swipe(300, 120), 'gaming'); assert.equal(await swipe(300, 120, el('hue1')), 'gaming');

  // Gaming: nothing runs in the background, and the old stream no longer counts
  if (!plainExec) { data.live = put(data.live, { Persen: 7 }); before.send(); due(600); await settle(); assert.equal(text('level'), '60%'); before.end(3); data.live = put(data.live, { Persen: 60 }); assert.equal(calls.at(-1), 'page gaming'); }
  assert.equal(text('pageName'), 'Gaming'); assert.equal(text('policy'), 'Bawaan sistem'); assert.match(text('panelFix'), /97%/); assert.match(text('lastRelease'), /tegangan/); assert.equal(el('voice').hidden, true); assert.equal(el('modeUsed').hidden, false);
  const rows = () => [...el('history').children]; assert.equal(rows().length, 2); assert.match(rows()[0].textContent, /^59Free Fire MAX · Seimbang/); assert.equal(rows()[1].dataset.level, 'hot');
  await click(rows()[1]); const sheet = el('summary'); assert.equal(sheet.querySelectorAll('polyline').length, 3); assert(![...sheet.querySelectorAll('polyline')].some(x => /NaN/.test(x.getAttribute('points'))));
  assert.deepEqual([...sheet.querySelectorAll('.why b')].map(x => x.textContent), ['54%', '27%', '14%', '5%', '54%', '32%', '8%', '5%']); assert.match(sheet.textContent, /Data belum cukup.*37 kali.*1% terendah54 FPS.*Cakupan terbatas.*88%.*720 dari 1003 MHz.*12% waktu.*Paling sibuk: com.google.android.youtube/);
  { const r = [...sheet.querySelectorAll('rect.hitch')]; assert.equal(r.length, 3); assert.equal(r[0].getAttribute('x'), '29.7'); assert(r.every(x => +x.getAttribute('x') + +x.getAttribute('width') <= 292.1)); } el('details').close();
  await click(rows()[0]); assert(!/Kelancaran|selalu dekat dengan target/.test(sheet.textContent)); assert.equal(sheet.querySelectorAll('svg').length, 0); assert.match(sheet.textContent, /Data belum cukup.*Tidak ada sampel FPS rendah/); el('details').close();
  { const keep = data.gaming; data.gaming = plain(keep) + '\n' + Array.from({ length: 9 }, (_, i) => `M|${1798050000 + i}|MLBB|Performa|5|59|60|0|44|38|0|0|0|0|0`).join('\n'); await press('refresh'); assert.equal(rows().length, 5); assert.equal(rows()[4].textContent, 'Lihat semua (9)'); await click(rows()[4]); assert.equal(rows().length, 9); data.gaming = plain(keep); await press('refresh'); assert.match(text('history'), /Belum ada catatan/); data.gaming = keep; await press('refresh'); }
  await flip('clean', false); assert(calls.includes('clean off')); assert.equal(el('clean').checked, false); await flip('voice-fast', false); assert(calls.includes('delay stock')); await flip('auto-games', false); assert(calls.includes('auto off'));
  { const n = calls.length; await flip('heat', false); await press('askNo'); assert(el('heat').checked); assert.equal(calls.length, n); }
  fail = true; await flip('heat', false); await press('askYes'); assert.equal(el('heat').checked, true); assert.equal(el('toast').dataset.error, 'true'); fail = false;
  {
    const keep = data.gaming;
    assert.match(text('mlbbHint'), /54 °C.*52 °C/);
    fail = true; await flip('mlbb', true); assert.equal(el('mlbb').checked, false); fail = false;
    await flip('mlbb', true); assert(calls.includes('mlbb on')); assert.match(text('mlbbHint'), /Tersimpan.*Restart/);
    data.gaming = put(data.gaming, { 'Peta MLBB': 'skipped' }); await press('refresh'); assert.match(text('mlbbHint'), /dilewati/);
    data.gaming = put(data.gaming, { 'Peta MLBB': 'mounted' }); await press('refresh'); assert.match(text('mlbbHint'), /Mesin gaming/);
    await flip('mlbb', false); assert(calls.includes('mlbb off')); assert.match(text('mlbbHint'), /Restart.*kembali/);
    assert(el('heat').checked); data.gaming = keep; await press('refresh');
  }
  await flip('fastwifi', false); assert(calls.includes('set fastwifi off')); await flip('silent', true); assert(calls.includes('set silent on')); await flip('firstdata', true); assert(calls.includes('set firstdata on')); await flip('firstdata', false);
  // happy-dom clamps meter.value to 1 even with max=4. Inspect the rendered attribute.
  const response = () => el('modeTouch').getAttribute('value');
  assert.equal(chosen(control('touch')), 'auto');
  await pick(control('touch'), 'quick'); assert.equal(calls.at(-1), 'set touch quick'); assert.match(text('touchHint'), /350 µs/);
  await press('refresh'); assert.equal(chosen(control('touch')), 'quick'); assert.equal(response(), '3');
  fail = true; await pick(control('touch'), 'max'); assert.equal(chosen(control('touch')), 'quick'); fail = false;
  await pick('modeTabs', 'Hemat Daya'); assert.equal(response(), '1');
  await pick('modeTabs', 'Seimbang'); assert.equal(response(), '3');
  await pick(control('touch'), 'auto'); assert.equal(response(), '2');
  // Palms: a switch only where the chip can do it
  assert.equal(el('grip').checked, false); assert.equal(el('grip').closest('.row').hidden, false); await flip('grip', true); assert(calls.includes('set grip on')); { const keep = data.control; data.control = put(keep, { 'Anti salah sentuh': 'none' }); await press('refresh'); assert.equal(el('grip').closest('.row').hidden, true); data.control = keep; await press('refresh'); assert.equal(el('grip').closest('.row').hidden, false); }
  // The panel lock, and how many swipes open it
  assert.equal(el('lock').checked, true); assert.equal(chosen(el('hudSwipes')), '3'); await flip('lock', false); assert(calls.includes('set lock off')); await flip('lock', true); await pick('hudSwipes', '2'); await fire(250); assert.equal(calls.at(-1), 'hud set swipes 2'); await pick('hudSwipes', '3'); await fire(250);
  { const n = calls.length; await pick('modeTabs', 'Hemat Daya'); assert.equal(text('modeName'), 'Hemat Daya'); assert.equal(el('modeUsed').hidden, true); assert.equal(calls.length, n); }
  // Resolution: games only, with the real name of a new one and the untouched screen as proof
  assert.match(text('screenSize'), /^Hanya untuk game\. Layar HP tetap 720 × 1612\.$/); assert.match(el('games').children[2].textContent, /^Balap Liar 3DSkala 90%/); { const n = asked; await press('refresh'); assert.equal(asked, n); }
  { const [mlbb, racer] = el('games').children, group = mlbb.querySelector('.seg'); assert.match(racer.textContent, /^RacerTidak didukung/); assert.equal(chosen(group), '100');
    const n = calls.length;
    await pick(group, '80'); assert.match(text('askText'), /100% → 80%/); await press('askNo'); assert.equal(chosen(group), '100'); assert.equal(calls.length, n);
    await pick(group, '80'); await press('askYes'); assert.equal(calls.at(-1), 'scale com.mobile.legends 80'); assert.match(mlbb.textContent, /^Mobile LegendsSkala 80%/);
    fail = true; await pick(group, '60'); await press('askYes'); assert.equal(chosen(group), '80'); fail = false; }
  // Advice: one step for the likeliest cause, and proof when something was changed
  { const keep = data.gaming, games = data.games, done = data.control;
    const M = (id, fps, low, why, tail = '40|3|70|10|700|0', mode = 'Performa', mins = 12) => `M|${id}|com.mobile.legends|${mode}|${mins}|${fps}|120|${low}|46|40|${why}|${tail}`;
    const D = (scale, more = 'wifi|80|60|0|700|open|on|38|90|300') => `D|${scale}|${more}|custom`;
    const session = (id, fps, low, scale, mode = 'Performa', heat = 'open') => [
      M(id, fps, low, `0|${Math.ceil(144 * low / 100)}|0|0|0`, undefined, mode), `G|1|144|144|${Math.ceil(144 * low / 100)}|${fps}|0|0`,
      'H|30|720|30-60:1 600-630:2', 'F|1|690|77000|1|30', D(scale).replace('open', heat),
      'V|1|0|auto|unknown|wifi|144|0|144|0|0|0', 'T|720|0|0|0|0|120',
    ].join('\n');
    const see = async (lines, scale = 100, change = {}) => {
      data.gaming = put(plain(keep), { Panas: 'open', Bersih: 'on', Papan: 42500, Suhu: 375, 'Sesi aktif': 0, 'Pilihan XArena': 'Performa', ...change }) + '\n' + lines.join('\n');
      data.games = `Layar asli: 720x1612\nGame: com.mobile.legends ${scale} 1\nProfil: com.mobile.legends custom ${scale}`;
      await press('refresh');
      return [text('adviceTitle'), el('adviceDo').hidden ? '' : text('adviceDo'), el('advice').dataset.level, el('proof').hidden].join(' | ');
    };
    assert.equal(await see([]), 'Belum ada match |  |  | true'); assert.equal(await see([M(1, 90, 40, '0|9|0|0|0', undefined, undefined, 2), D(100)]), 'Mobile Legends baru 2 menit |  |  | true');
    for (const scale of [80, 100]) assert.equal(await see([M(1, 118, 3, '0|1|0|0|1'), D(scale)], scale), 'Data kelancaran belum cukup |  |  | true');
    const capped = [M(1, 59, 0, '0|0|0|0|0').replace('|120|', '|60|'), D(100)];
    assert.equal(await see([...capped, 'T|120|0|75|20|1|120']), 'Target FPS berubah |  |  | true');
    await click(rows()[0]); assert.match(sheet.textContent, /Target tertinggi120 FPS.*1 kali.*kernel0%.*XOS75%.*20 sampel/); el('details').close();
    assert.equal(await see([...capped, 'T|120|0|0|120|1|120']), 'Target FPS berubah |  |  | true');
    await click(rows()[0]); assert.match(sheet.textContent, /XOSTidak terbaca/); el('details').close();
    assert.equal(await see([...capped, 'T|120|0|10|120|1|120']), 'Data kelancaran belum cukup |  |  | true');
    // GPU: try a lower resolution, wait for the match, then compare like with like
    const heavy = [session(1, 96, 44, 100), session(2, 98, 40, 100)];
    await see(heavy.slice(0, 1)); assert(el('adviceDo').hidden);
    await see(heavy, 100, { 'Sesi aktif': 1 }); assert(el('adviceDo').hidden);
    await see(heavy, 100, { Mode: 'Seimbang' }); assert(el('adviceDo').hidden);
    await see(heavy, 100, { 'Pilihan XArena': '' }); assert(el('adviceDo').hidden);
    assert.equal(await see(heavy), 'GPU bekerja penuh | Coba resolusi 80% | warm | true');
    await press('adviceDo'); await press('askYes'); assert(calls.includes('scale com.mobile.legends 80')); assert.equal(text('adviceTitle'), 'Resolusi 80% siap diuji'); assert.equal(text('adviceDo'), 'Batalkan');
    assert.equal(await see([...heavy, session(3, 114, 9, 80)], 80), 'FPS dekat target, masih ada jeda |  | warm | false');
    assert.equal(text('proofTitle'), 'Resolusi: asli → 80%'); assert.match(text('proofRows'), /^asli · 2 match97 FPS80% · 1 match114 FPS$/); assert.match(text('proofText'), /Keyakinan rendah.*42% → 9%/);
    await see([...heavy, session(3, 97, 41, 80), session(4, 98, 42, 80)], 80); assert.equal(text('proofText'), 'Belum terlihat bedanya. Sampel FPS <90% target 42% → 42%.');
    await see([...heavy, session(3, 80, 66, 80)], 80); assert.match(text('proofText'), /^Keyakinan rendah/);
    // Another mode at the same time is no fair comparison
    await see([...heavy, session(3, 114, 9, 80, 'Seimbang')], 80); assert.equal(el('proof').hidden, true);
    await see([...heavy, session(3, 114, 9, 100, 'Seimbang')]); assert.equal(text('proofTitle'), 'Mode: Performa → Seimbang');
    data.control = put(done, { Bypass: 'off' });
    assert.equal(await see([M(1, 90, 40, '40|9|0|0|0'), D(100, 'wifi|50|70|90|0|open|on|38|90|300')]), 'Batas kernel saat FPS turun |  | hot | true');
    assert.equal(await see([M(1, 90, 40, '40|9|0|0|0'), D(100, 'wifi|80|60|0|700|stock|on|38|90|300')]), 'Batas panas sudah diganti |  | good | true');
    for (const [before, after, title] of [['stock', 'open', 'Longgarkan batas panas'], ['open', 'stock', 'Pakai batas panas bawaan']]) {
      const sample = (id, good) => session(id, good ? 119 : 94, good ? 1 : 45, 100, 'Performa', good ? after : before);
      await see([sample(4, false), sample(3, false), sample(2, true), sample(1, true)], 100, { Panas: before });
      assert.match(text('adviceText'), /Keyakinan sedang/); assert.equal(text('adviceDo'), title);
      const n = calls.length;
      await press('adviceDo'); assert.equal(text('askTitle'), `${title}?`); await press('askNo'); assert.equal(calls.length, n);
      await press('adviceDo'); await press('refresh'); await press('askYes');
      assert(!calls.slice(n).some(c => /^thermal /.test(c)), 'stale confirmation');
      if (after === 'open') {
        await press('adviceDo'); data.gaming = put(data.gaming, { Papan: 51000 }); await press('askYes');
        assert(el('adviceDo').hidden); assert.equal(text('adviceTitle'), 'Periksa suhu dulu');
        data.gaming = put(data.gaming, { Papan: 41000 }); await press('refresh');
      }
      await press('adviceDo'); await press('askYes'); assert.deepEqual(calls.slice(n).filter(c => !c.startsWith('page ')), ['thermal ' + after]);
    }
    assert.equal(await see([M(1, 90, 40, '0|9|0|30|0'), D(100, 'wifi|80|60|0|700|open|off|38|90|300')], 100, { Bersih: 'off' }), 'CPU penuh |  | warm | true');
    assert.equal(await see([M(1, 90, 40, '0|2|0|5|30'), 'S|1|0|9|2|com.google.android.youtube', D(100)]), 'Penyebab belum pasti |  |  | true');
    data.control = put(done, { 'Data main': 'off' });
    assert.equal(await see([M(1, 90, 40, '0|2|0|5|30'), D(100, 'data|80|60|0|700|open|on|60|240|300')]), 'Latensi TCP tinggi |  | warm | true');
    assert.equal(await see([M(1, 90, 40, '0|2|0|5|30', undefined, 'Hemat Daya'), D(100)]), 'Mode Hemat Daya |  |  | true');
    assert.equal(await see([M(1, 90, 40, '0|2|0|5|30'), D(100)]), 'Penyebab belum pasti |  |  | true');
    // Records of older versions have no conditions: advice, but no comparison
    await see([M(3, 114, 9, '0|6|0|0|2'), D(80).replace(/\|custom$/, '')]);
    data.games += '\nProfil: com.mobile.legends standard 80'; await press('refresh');
    assert.match(text('games'), /Mode Standar · 80% tersimpan di Khusus/);
    assert(!text('adviceTitle').includes('siap diuji'));
    assert.equal(await see(['M|1|MLBB|Performa|12|90|120|40|46|40|0|50|0|0|4|40|3|70|10|700|0']), 'GPU bekerja penuh |  | warm | true');
    await see([...heavy, M(3, 87, 5, '0|6|0|0|2').replace('|120|', '|90|'), D(80)], 80);
    assert(el('proof').hidden, 'target FPS berbeda');
    // Use the loaded WebUI functions directly as well as checking the DOM.
    const one = s => smart.parseHistory(s)[0], fresh = session(5, 118, 3, 100);
    const corrupt = one(`${fresh}\nM|broken\n${D(60)}\nT|30|5|0|0|0|90`);
    assert.equal(corrupt.facts.scale, 100); assert.equal(corrupt.limits.peak, 120);
    assert.equal(smart.matchScore(one('M|29|com.game.old|Seimbang|5|110|120|0|0|0|0|0|0|0|0')).score, null);
    assert.equal(smart.framePacing(one(M(9, 118, 0, '0|0|0|0|0', '0|0|0|0|0|0'))), null);
    assert.equal(smart.framePacing(one(fresh.replace('30-60:1', 'broken'))), null);
    const pace = smart.framePacing(one(fresh));
    assert.equal(pace.covered, 690); assert.equal(pace.early + pace.middle + pace.end, 3); assert.match(pace.note, /1 jeda ≥100 ms/);
    assert.equal(smart.matchScore(one(fresh.replace('F|1|690', 'F|1|120'))).score, null);
    assert.equal(smart.matchScore(one(fresh.replace('H|30|720', 'H|30|778').replace('F|1|690', 'F|1|510'))).score, null);
    assert.equal(smart.matchScore(one(fresh.replace('0|144|0|0|0', '0|24|0|0|0'))).score, null);
    assert.equal(smart.matchScore(one(fresh.replace('G|1|144|144|5', 'G|1|144|144|0'))).score, null);
    assert.equal(smart.matchScore(one(fresh.replace('144|0|0|0\nT', '144|0|0|650\nT'))).score, null);
    const partial = smart.matchScore(one(fresh.replace('T|720|0|0|0|0|120', 'T|600|40|0|600|0|120')));
    assert.match(partial.basis.join(), /kernel 7%/); assert(partial.score > 0 && partial.score <= 100);
    const plugged = s => s.replace('60|0|700', '60|100|0').replace('144|0|144|0|0|0', '144|144|0|0|0|0');
    assert.equal(smart.matchScore(one(plugged(fresh))).weight, 90);
    assert.match(smart.gameReport(plugged(fresh)).map(n => n.textContent).join(), /\/90 · .*tanpa konsumsi/);
    const options = [session(4, 93, 48, 100), session(3, 94, 45, 100), session(2, 118, 3, 80), session(1, 119, 2, 80)];
    const plan = (sessions, live = 100) => {
      const list = smart.parseHistory(sessions.join('\n'));
      return smart.adaptivePlan(list[0], list, live ? new Map([[list[0].app, live]]) : new Map());
    };
    assert.equal(plan(options).value, 80);
    await see(options); assert.equal(text('adviceDo'), 'Coba resolusi 80%');
    const start = calls.length;
    await press('adviceDo'); data.gaming = put(data.gaming, { 'Pilihan XArena': 'Seimbang' }); await press('askYes');
    assert(el('adviceDo').hidden);
    await see(options); await press('adviceDo'); data.control = put(data.control, { 'Respons sentuhan': 'quick' }); await press('askYes');
    assert(el('adviceDo').hidden);
    data.control = done;
    await see(options); data.games = data.games.replace('custom 100', 'custom 90'); await press('refresh'); assert(el('adviceDo').hidden);
    await see(options);
    await press('adviceDo'); data.games = data.games.replace('custom 100', 'standard 100'); await press('askYes');
    assert(!calls.slice(start).some(s => s.startsWith('scale '))); assert(el('adviceDo').hidden);
    data.games = data.games.replace('standard 100', 'custom 100').replace('100 1\n', '100 0\n');
    await press('refresh'); assert(el('adviceDo').hidden);
    const clean = options.map((s, i) => i > 1 ? s.replace('D|80|', 'D|100|').replace('open|on', 'open|off') : s);
    await see(clean); assert.equal(text('adviceDo'), 'Biarkan aplikasi latar');
    await press('adviceDo'); await press('askNo'); assert(!calls.slice(start).includes('clean off'));
    assert.equal(plan(options, 0), null); assert.equal(plan(options, 90), null);
    for (const change of [plugged, s => s.replace('Performa', 'Seimbang'), s => s.replace('auto', 'quick'),
      s => s.replace('open|on', 'stock|on'), s => s.replace('V|1|0', 'V|1|1'), s => s.replace('unknown|wifi', 'mixed|wifi'),
      s => s.replace('T|720|0|0|0|0|120', 'T|720|0|0|0|1|120'), s => s.replace('144|144|', '144|120|'),
      s => s.replace('custom', 'unknown'), s => s.replace('F|1|690', 'F|1|120')]) {
      assert.equal(plan(options.map((s, i) => i > 1 ? change(s) : s)), null, String(change));
    }
    const trend = fresh + '\nP|' + [43, 43, 44, 44, 44, 45, 45, 45, 46].map(t => `118,111,${t}`).join(' ');
    const forecast = smart.thermalForecast(one(trend));
    assert(forecast.available && forecast.projected > 45 && forecast.projected < 48);
    for (const sample of [fresh + '\nP|120,120,40 119,119,47 60,60,54', trend.replace('unknown|wifi', 'mixed|wifi'),
      trend.replace('111,46', '111,60'), trend.replace('144|144|', '144|95|')])
      assert.equal(smart.thermalForecast(one(sample)).available, false);
    const bg = (id, old) => one(session(id, 111, 8, 100).replace('|40|3|70|', '|40|30|70|').replace('30-60:1', '30-60:28') +
      '\nS|0|0|30|0|org.example.app' + (old ? '' : '\nA|1|29|1'));
    assert.equal(smart.appPatterns([bg(1)]).apps.length, 0);
    assert.equal(smart.appPatterns([bg(2), bg(1, true)]).apps.length, 0);
    assert.equal(smart.appPatterns([bg(2), bg(1)]).apps[0].hitches, 58);
    const cellular = id => session(id, 115, 3, 100).replace('|wifi|80', '|data|80').replace('38|90|300|custom', '65|75|300|custom|2').replace('unknown|wifi', 'unknown|sim2');
    const net = [fresh, session(4, 115, 4, 100), cellular(3), cellular(2)];
    const report = smart.networkReport(smart.parseHistory(net.join('\n')));
    assert.equal(report.bestPing.key, 'wifi'); assert.equal(report.steadiest.key, 'sim2');
    for (const bad of [cellular(2).replace('75|300', '75|0'), cellular(2).replace('sim2', 'mixed'), cellular(2).replace('sim2', 'sim1'), cellular(2).replace('75|300', '75|6')])
      assert.equal(smart.networkReport(smart.parseHistory([...net.slice(0, 3), bad].join('\n'))).bestPing, null);
    const details = smart.gameReport(net.join('\n')).map(n => n.textContent).join(' ');
    assert.match(details, /Skor performa match terakhir\d+\/100.*Irama frame.*P50 terendah: Wi-Fi.*terkecil: SIM 2/);
    assert(!/NaN|undefined|Infinity|tertinggi 90 ms/.test(details));
    data.gaming = keep; data.games = games; data.control = done; await press('refresh'); }

  // Overlay: preview, settings that are written where a slider stops, at most four readings
  assert.equal(el('stage').dataset.view, 'mini'); assert.equal(el('stage').style.getPropertyValue('--big'), '1.1'); assert.equal(el('hudCells').children.length, 3); await pick('hudView', 'edge'); assert.match(text('hudHint'), /^Hanya angka FPS/);
  await press('hudEdit'); assert(el('tune').open); { const n = calls.length; for (const v of ['90', '95', '100']) { el('hudSize').value = v; el('hudSize').oninput(); } assert.equal(calls.length, n); await fire(250); assert.deepEqual(calls.slice(n), ['hud set size 100']); }
  await pick('hudItems', 'power'); await fire(250); assert.equal(calls.at(-1), 'hud set items cpu,gpu,chip,power'); await pick('hudItems', 'ping'); assert.match(text('toast'), /Maksimal 4/); for (const v of ['cpu', 'gpu', 'chip', 'power']) await pick('hudItems', v); await fire(250); assert.equal(calls.at(-1), 'hud set items none'); assert.equal(el('hudCells').hidden, true);
  el('hudWarn').checked = false; el('hudWarn').onchange(); await fire(250); assert.equal(calls.at(-1), 'hud set warn 0'); el('hudCapture').checked = false; el('hudCapture').onchange(); await pick('hudRate', '2000'); await fire(250); assert(calls.includes('hud set capture 0') && calls.includes('hud set rate 2000')); await press('hudReset'); assert.equal(calls.at(-1), 'hud reset');
  touch(el('tune'), 'touchstart', 100, 300); touch(el('tune'), 'touchmove', 100, 430); touch(el('tune'), 'touchend', 100, 430); assert(!el('tune').open); await press('hudDemo'); assert.equal(calls.at(-1), 'hud demo');
  await flip('hud-on', false); assert(calls.includes('hud off')); await flip('hud-on', true);

  // Controls
  assert.equal(await swipe(300, 120), 'control'); assert.equal(chosen(control('refresh')), '10000'); assert.equal(chosen(control('io')), 'mq-deadline'); assert.equal(control('io').children.length, 3); assert.equal(control('refresh').style.getPropertyValue('--at'), '0');
  const preset = name => el('presets').querySelector(`[data-preset=${name}]`); assert.equal(preset('even').getAttribute('aria-pressed'), 'true');
  for (const [name, value] of [['refresh', '120'], ['color', '125'], ['anim', '0.75'], ['dns', 'adguard'], ['swap', '160'], ['io', 'kyber']]) { await pick(control(name), value); assert.equal(calls.at(-1), `set ${name} ${value}`); assert.equal(chosen(control(name)), value); }
  assert.equal(preset('even').getAttribute('aria-pressed'), 'false'); fail = true; await pick(control('refresh'), '60'); assert.equal(chosen(control('refresh')), '120'); fail = false;
  { const n = calls.length; await pick(control('refresh'), '120'); assert.equal(calls.length, n); }
  { const n = calls.length; await click(preset('save')); assert.deepEqual(calls.slice(n, n + 3), ['set saver on', 'set refresh 60', 'set anim 1']); assert.equal(preset('save').getAttribute('aria-pressed'), 'true'); assert.equal(text('toast'), 'Profil Irit aktif'); }
  await flip('scan', false); assert(calls.includes('set scan off'));
  assert.equal(el('daily').children.length, 8); assert.equal(chosen(el('daily')), 'schedutil'); await pick('daily', 'sugov_ext'); assert(calls.includes('governor sugov_ext')); assert.equal(text('active6'), 'sugov_ext'); fail = true; await pick('daily', 'powersave'); assert.equal(chosen(el('daily')), 'sugov_ext'); fail = false;
  assert.notEqual(text('engineNote'), '—'); await flip('tracker', false); assert.equal(text('kernelNote'), 'uji off'); fail = true; await flip('engine', false); assert.equal(el('engine').checked, true); fail = false; await flip('apps', false); assert.equal(text('appsNote'), 'uji off'); assert.equal(el('engine').checked, true);
  // Anything with consequences asks first
  { const cache = document.querySelector('[data-do=cache]'), restart = document.querySelector('[data-power=restart]'), n = calls.length;
    await click(cache); assert(el('ask').open); assert.match(text('askTitle'), /cache/); await press('askNo'); assert.equal(calls.length, n); await click(cache); await press('askYes'); assert.equal(calls.at(-1), 'do cache');
    await click(restart); assert.equal(calls.at(-1), 'do cache'); await press('askYes'); assert.equal(calls.at(-1), 'power restart'); assert([...document.querySelectorAll('[data-power]')].every(b => b.dataset.ask)); }

  // Monitor
  assert.equal(await swipe(300, 120), 'monitor'); assert.equal(text('watts'), '2,00 W'); assert.equal(text('direction'), 'Keluar dari baterai'); assert.equal(text('hz'), '120 Hz'); assert.equal(text('soc'), '—'); assert.equal(el('socBar').style.transform, 'scaleX(0)');
  assert.equal(el('boardRow').dataset.level, 'hot'); assert.equal(el('tempRow').dataset.level, 'warm'); assert.equal(el('tempBar').style.transform, `scaleX(${19 / 23})`); assert.equal(text('uptime'), '2 jam 0 mnt'); assert.equal(text('asleep'), '30 mnt (25%)');
  { assert(following('stream monitor 2')); await (plainExec ? press('refresh') : tick()); assert.equal(el('cores').lastChild.firstChild.style.transform, 'scaleY(0.75)'); assert.equal(el('liveChart').querySelectorAll('polyline').length, 2); assert.match(text('liveLegend'), /CPU 75%GPU \d+%/); }
  for (const [name, lines] of [['heat', 2], ['power', 1]]) { await pick('series', name); assert.equal(el('liveChart').querySelectorAll('polyline').length, lines); assert(!/NaN/.test(el('liveChart').innerHTML)); }
  if (!plainExec) { const n = calls.length; el('auto').value = '0'; el('auto').onchange(); assert.equal(calls.length, n); el('auto').value = '15'; el('auto').onchange(); assert.equal(calls.at(-1), 'stream monitor 15'); }
  await press('record'); assert.equal(calls.at(-1), 'session-start'); assert.equal(text('record'), 'Selesai'); await press('record'); assert.equal(calls.at(-1), 'session-stop'); assert.equal(text('sessionValue'), '60% → 41% (-19%)'); assert.match(text('sessionInfo'), /^Selesai · 1 jam 1 mnt · 44,0 °C → 41,5 °C/);
  await press('busyRun'); { const apps = [...document.querySelectorAll('.app')]; assert.equal(apps.length, 2); assert.match(apps[0].textContent, /^Belanja73%Hentikan/); assert.match(apps[1].textContent, /^Sistem Android20%$/); await click(apps[0].querySelector('button')); await press('askYes'); assert(calls.includes('stop com.contoh.belanja')); }

  // Themes: colours for the page and the overlay, kept for next time
  assert.equal(await swipe(300, 120), 'look'); assert.equal(await swipe(300, 120), 'look'); assert.equal(el('refresh').hidden, true); timers.clear(); await pick('palettes', 'ocean'); await pick('palettes', 'neon'); assert.equal(document.documentElement.dataset.palette, 'neon');
  { const n = calls.length; await fire(700); assert.equal(calls.length, n + 1); assert.match(calls.at(-1), /^hud set color [0-9a-f]{6}-[0-9a-f]{6}-[0-9a-f]{6}$/); }
  assert.equal(el('free').hidden, true); await pick('palettes', 'free'); assert.equal(el('free').hidden, false); el('hue1').value = '120'; el('hue1').oninput(); assert.equal(document.documentElement.style.getPropertyValue('--h1'), '120'); assert.equal(localStorage.getItem('rs4.free'), '120,300,16');
  await pick('mode', 'amoled'); await pick('scene', 'grid'); assert.equal(document.documentElement.dataset.mode + document.documentElement.dataset.scene, 'amoledgrid'); assert.equal(localStorage.getItem('rs4.palette'), 'free');
  // Widget: the picture follows every choice, the app only comes and goes when asked
  for (const mode of ['light', 'dark']) {
    await pick('mode', mode);
    assert.equal(document.documentElement.dataset.mode, mode);
    await click(document.querySelector('#look .guide'));
    assert.match(text('summary'), /Sistem mengikuti Android/);
    el('details').close();
  }
  assert(calls.includes('page look')); assert.equal(text('widgetAdd'), 'Pasang di beranda'); assert.equal(el('widgetDrop').disabled, true); assert.equal(el('shelf').dataset.kind, 'wide');
  { const n = calls.length; await pick('widgetKind', 'small'); assert.equal(el('shelf').dataset.kind, 'small'); assert.match(text('widgetHint'), /^Dua kotak/); assert.equal(calls.length, n); }
  await press('widgetAdd'); assert(calls.includes('widget add small')); assert.equal(calls.at(-1), 'page look'); assert.equal(text('widgetAdd'), 'Tambah lagi'); assert.equal(el('widgetDrop').disabled, false);
  await pick('widgetLook', 'solid'); assert.equal(calls.at(-1), 'widget style solid'); assert.equal(el('shelf').dataset.look, 'solid'); fail = true; await pick('widgetLook', 'glass'); assert.equal(el('shelf').dataset.look, 'solid'); fail = false;
  await press('widgetDrop'); assert(el('ask').open); await press('askNo'); assert.equal(calls.at(-1), 'widget style glass'); await press('widgetDrop'); await press('askYes'); assert(calls.includes('widget remove')); assert.equal(el('widgetDrop').disabled, true);
  // A finger on the widget opens the page it was on. Nonsense opens nothing.
  jump = 'monitor'; await go('home'); assert.equal(document.querySelector('nav').dataset.page, 'monitor'); assert(calls.slice(-2).includes('page monitor')); jump = 'zzz'; await go('home'); assert.equal(document.querySelector('nav').dataset.page, 'home'); assert.equal(text('level'), '60%'); await go('look');

  await press('memory'); assert.equal(text('title'), 'RAM modul'); assert.match(sheet.textContent, /4,63 MiB/); assert.equal(el('raw').hidden, true); el('details').close(); await press('news'); assert.match(sheet.textContent, /Gaming: .*batas XOS/); el('details').close();

  // Log reads only on request. A failed setting should appear even if the bridge itself failed.
  assert(!calls.includes('page logs'));
  await press('logLook'); assert(el('logs').open); assert.match(text('logList'), /set touch: perintah gagal/);
  assert.match(text('logList'), /Bypass · Berhasil.*Jeda terverifikasi.*Crash/);
  assert.match(text('logNote'), /1 berhasil · 1 peringatan/);
  assert.match(text('logList'), /<b>Crash<\/b>.*Gagal menulis.*Game dimulai/);
  assert(!el('logList').querySelector('p b')); assert(!text('logList').includes('baris rusak'));
  await pick('logFilter', 'issues'); assert(!text('logList').includes('Game dimulai')); assert.match(text('logList'), /Peringatan/);
  assert(!text('logList').includes('Jeda terverifikasi')); assert.match(text('logList'), /APK RS4 · Gagal/);
  await pick('logFilter', 'module'); assert(!text('logList').includes('Crash'));
  await pick('logFilter', 'apk'); assert.equal(el('logList').children.length, 1);
  let copied = '';
  Object.defineProperty(window.navigator, 'clipboard', { value: { writeText: async text => { copied = text; } } });
  await press('logCopy'); assert.match(copied, /,002  APK RS4 · Gagal.*Crash/); assert(!copied.includes('Game dimulai'));
  await press('logClear'); await press('askNo'); assert(!calls.includes('logs clear'));
  await press('logClear'); await press('askYes'); assert.equal(el('logList').children.length, 0);
  await press('logRead'); await pick('logFilter', 'all'); assert(el('logCopy').disabled); assert(el('logClear').disabled);
  el('logs').close(); await settle();

  // Every section gets an offline guide; no help tap issues a root command.
  {
    const count = calls.length;
    for (const title of document.querySelectorAll('.page > h2, .page .field > b, #tuneTitle, #logTitle, #doctorTitle')) {
      const guide = title.querySelector('.guide');
      assert(guide, title.textContent);
      await click(guide);
      assert.equal(text('title'), title.textContent.trim());
      assert(text('summary').length > 40);
      el('details').close();
    }
    assert.equal(calls.length, count);
    for (const tab of document.querySelectorAll('nav button')) {
      await go(tab.dataset.page);
      await press('pageHelp');
      assert.equal(text('title'), tab.textContent.trim());
      el('details').close();
    }
    await go('control');
    await flip('reserve', true); assert.equal(calls.at(-1), 'set reserve on');
    await flip('night', true); assert.equal(localStorage.getItem('rs4.night'), 'on');
    await flip('night', false);
    await go('home');
  }
  assert(!calls.some(x => /^page (signal|rest|doctor|coach|health)/.test(x)));
  data.status = put(base.status, { 'Daya turun': '60% → 59% dalam 60 detik', Charger: 'Terhubung', 'Jeda pengisian': 'Tidak aktif' });
  data.monitor = put(base.monitor, { Online: 1, Jeda: 0, Arus: -420000, Persen: 59, 'Mode cas': 'Hiper', VBUS: 9700, 'Termal cas': 0 });
  await press('doctorOpen');
  assert.match(text('diagnosis'), /Baterai turun saat dicas/);
  assert.match(text('diagnosis'), /HP panas/);
  assert.match(text('diagnosis'), /Mode cas · Hiper.*9,7 V/);
  data.monitor = put(data.monitor, { 'Termal cas': 1 });
  await press('doctorRead'); assert.match(text('diagnosis'), /Driver melaporkan pembatasan panas/);
  data.monitor = put(data.monitor, { Jeda: 1 });
  await press('doctorRead'); assert(!/turun saat dicas|Mode cas/.test(text('diagnosis')));
  data.monitor = put(data.monitor, { Jeda: 0, Persen: 90 });
  await press('doctorRead'); assert.match(text('diagnosis'), /Batas cas tercapai/);
  data.signal = 'Slot1: 1\nRadio1: LTE\nIMS1: 0\nKunci1: 1\nSlot2: 1\nRadio2: LTE\nIMS2: 1\nJalur IMS2: 1\nInternet: sim1\nPilihan data: 1';
  await pick('doctorTabs', 'signal');
  assert.match(text('diagnosis'), /Internet utama · SIM 1.*panggilan bisa gagal.*SIM 2.*terdaftar.*tidak berkuota/);
  data.signal = put(data.signal, { Kunci1: 0, Internet: 'sim2', 'Pilihan data': 2 });
  await press('doctorRead'); assert.match(text('diagnosis'), /Internet utama · SIM 2.*beralih ke 2G/);
  data.rest = 'Layar mati: 7200\nTidur: 5400\nSusut: 4\nKonsumsi: 194';
  await pick('doctorTabs', 'rest'); assert.match(text('diagnosis'), /75%.*2,0% per jam/);
  data.rest = 'Layar mati: 4\nTidur: 8';
  await press('doctorRead'); assert.match(text('diagnosis'), /Belum ada catatan/);
  await pick('doctorTabs', 'health');
  assert.match(text('diagnosis'), /Ada yang perlu dipantau.*2 ringkasan mingguan.*kapasitas 27%.*3,0 GiB.*2 valid.*life_time_a/);
  assert.equal(el('healthNow').hidden, false);
  await press('healthNow'); assert(calls.includes('health manual')); assert.match(text('diagnosis'), /Ada yang perlu dipantau/);
  data.health = 'Laporan: 0';
  await press('doctorRead'); assert.match(text('diagnosis'), /Belum ada pemeriksaan kesehatan/);
  data.health = base.health;
  data.gaming = `${base.gaming}\nM|1798050100|MLBB|Performa|5|59|60|0|47|38|0|0|0|0|0\nT|300|0|150|0|1|120`;
  await pick('doctorTabs', 'coach'); assert.equal(el('healthNow').hidden, true);
  assert.match(text('diagnosis'), /match terakhir.*FPS.*Panas saat main.*Batas layar XOS.*50%.*120 FPS/);
  data.gaming = base.gaming;
  data.monitor = base.monitor; data.status = base.status;
  el('doctor').close(); await settle(); assert(following('stream home 3'));
  // Every command is made of plain words, and an unreadable phone is reported
  assert(calls.every(c => /^[\w.,-]+( [\w.,-]+)*$/.test(c)), calls.find(c => !/^[\w.,-]+( [\w.,-]+)*$/.test(c)));
  data.live = 'Persen: ?'; await press('refresh'); assert.equal(el('notice').hidden, false); assert.match(text('notice'), /tidak tersedia/); data.live = base.live; await press('refresh'); assert.equal(el('notice').hidden, true);
  // Hidden: no more readings. Visible again: everything fresh.
  Object.defineProperty(document, 'hidden', { value: true, configurable: true }); document.dispatchEvent(new window.Event('visibilitychange')); { const n = calls.length; await fire(1500); if (!plainExec) { data.live = put(data.live, { Persen: 5 }); await tick(); assert.equal(text('level'), '60%'); data.live = put(data.live, { Persen: 60 }); } assert.equal(calls.length, n); }
  const resumed = calls.length;
  Object.defineProperty(document, 'hidden', { value: false, configurable: true }); document.dispatchEvent(new window.Event('visibilitychange')); await settle();
  assert.deepEqual(calls.slice(resumed), homeCalls);
  // Back: closes an open sheet, then the page, and that only after every reader has ended
  { let left = 0; const touched = () => document.dispatchEvent(new window.Event('click')), back = async () => { window.dispatchEvent(new window.Event('popstate')); await settle(); };
    touched(); assert.equal(window.history.length, 1); window.ksu.exit = () => { left++; }; touched(); touched(); assert.equal(window.history.length, 2);
    await press('ready'); assert(el('details').open); await back(); assert(!el('details').open); assert.equal(left, 0);
    touched(); const n = hushed.length; await back(); assert.equal(left, 0); assert.equal('leaving' in document.body.dataset, true); await fire(60);
    // No command of a reader is left by now: there is nothing to wait for.
    if (!plainExec) assert.match(hushed[n], /^quiet v[0-9a-z]+ \d+$/); assert.equal(left, 1); }
  console.log(`UI OK, reduced motion: ${reduced}, ${plainExec ? 'exec' : 'spawn'}, ${calls.length} perintah`);
  window.close();
}
