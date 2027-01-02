// Read the candidate's scripts from a disposable directory. Never mix in a
// script from the installed version: it may have different dependencies.
import { strict as assert } from 'node:assert';

const scripts = [...new Bun.Glob('**/*.sh').scanSync('module')];
const archive = Bun.spawnSync(['/system/bin/tar', '-cf', '-', ...scripts, 'module.prop', 'hud.dex',
  ...new Bun.Glob('*.sha256').scanSync('module')], { cwd: 'module' });
assert.equal(archive.exitCode, 0, archive.stderr.toString());
const su = (command, stdin) => {
  const r = Bun.spawnSync(['su', '-c', command], { stdin: stdin ?? 'ignore' });
  assert.equal(r.exitCode, 0, command + r.stderr);
  return r.stdout.toString().trim();
};
const real = {}, stage = su('mktemp -d /dev/rs4-ui-test.XXXXXXXX');
assert.match(stage, /^\/dev\/rs4-ui-test\.[a-zA-Z0-9]+$/);
try {
  su(`/system/bin/tar -xf - -C ${stage}`, archive.stdout);
  su(`sed -i 's|^pl_set=.*|pl_set=${stage}/set|' ${stage}/play.sh`);
  su(`sed -i 's|^live=.*|live=${stage}/live|' ${stage}/action.sh`);
  for (const [name, expected] of Object.entries({ gaming: ['gaming', 'hud', 'control', 'games'], doctor: ['status', 'monitor'] })) {
    const page = su(`sh ${stage}/action.sh page ${name}`);
    assert.deepEqual(page.split('\n').map(l => l.split(' ').slice(0, 2).join(' ')), expected.map(section => '@@' + section + ' 0'));
    assert(page.includes('\x1f'));
  }
  assert.match(su(`sh ${stage}/action.sh page health`), /^@@health 0/);
  // The staged pack has no workers. It must not claim the installed one's PIDs.
  assert.match(su(`sh ${stage}/action.sh memory || test $? = 1`), /^Proses modul belum terdeteksi/);
  for (const a of ['live', 'status', 'gaming', 'monitor', 'profile', 'control', 'games', 'worker', 'hud status', 'widget']) real[a] = su(`sh ${stage}/action.sh ${a}`);
} finally { su(`rm -r ${stage}`); }

// Everything below is local test data. Only the simulated manager receives writes.
export const put = (text, fields) => {
  for (const [key, value] of Object.entries(fields)) {
    const line = new RegExp(`^${key}: .*$`, 'm');
    text = line.test(text) ? text.replace(line, `${key}: ${value}`) : `${text}\n${key}: ${value}`;
  }
  return text;
};
const history = ['M|1798038200|MLBB|Performa|36|97|113|43|52|42|0|60|100|10|15|54|37|88|33|720|12', 'P|120,110,42 90,90,48 80,30,52', 'H|30|2160|30-60:9 90-120:25 1980-2010:3', 'S|20|5|10|2|com.google.android.youtube', 'D|100|wifi|80|52|0|640|open|on|38|95|400',
  'M|1798041000|com.dts.freefiremax|Seimbang|5|59|60|0|44|38|0|0|0|0|0', 'P|60,58,41', 'M|rusak|x'].join('\n');
export const plain = text => text.replace(/^[MPHSDTVFGA]\|.*\n?/gm, '').trim();
export const base = {
  live: put(real.live, { Persen: 60, Suhu: 360, Arus: -500000, Tegangan: 4000000, Online: 0, Jeda: 0, SoC: 45000, Papan: 40000, GED: 71, GPU: 754000, MemTotal: 8000000, MemAvailable: 3200000 }),
  status: put(plain(real.status), { Baterai: '60% • -300 mA', 'Suhu baterai': '36.0 °C', 'Suhu papan': '40.0 °C', 'RAM tersedia': '3500 MB', 'Mesin gaming': 'Siaga: menunggu game', 'Pengaman boot': 'aktif, boot terakhir lancar', Kapasitas: 4900, Charger: 'Tidak terhubung', NFC: 'layanan tersedia', 'Batas pengisian': '90%' }) + '\n' + history,
  gaming: put(plain(real.gaming), { Mode: 'Performa', Termal: 'thermal.conf', Panas: 'open', 'XOS MLBB': 'off', 'Peta MLBB': 'none', Bersih: 'on', Otomatis: 'on', Suara: 'fast', GVoice: '4 model terpasang', 'Bypass lepas': '22:14 • tegangan adaptor turun', Panel: '22:09 • menghentikan beban 97% satu inti' }) + '\n' + history,
  control: put(real.control, { Layar: 10000, Warna: 100, Animasi: 1, DNS: 'auto', Swap: 100, Penjadwal: 'mq-deadline', 'Penjadwal pilihan': 'mq-deadline kyber none', Gelap: 'on', Hemat: 'off', Senyap: 'off', Pindai: 'on', Bypass: 'off', Overlay: 'on', 'Wi-Fi main': 'on', 'Senyap main': 'off', 'Data main': 'off', 'Kunci panel': 'on', 'Anti salah sentuh': 'off' }),
  profile: put(real.profile, { Harian: 'schedutil', Kernel: 'on', Mesin: 'on', Aplikasi: 'on' }).replace(/^(CPU[06]): .*/gm, '$1: schedutil'),
  monitor: put(real.monitor, { Persen: 60, Suhu: 440, Arus: -500000, Tegangan: 4000000, Papan: 57500, SoC: '', Detik: 5000, Layar: '120,00 Hz', Bangun: '7200.50 now at 5400000000000 nsecs' }).replace(/^Sesi: .*\n?/m, ''),
  games: ['Layar asli: 720x1612', 'Game: com.mobile.legends 100 1', 'Game: com.other.racer 100 0', 'Game: com.new.zzz9 90 1',
    'Driver RS4: ok', 'Renderer: com.mobile.legends default gles', 'Renderer: com.new.zzz9 native unknown'].join('\n'),
  'hud status': 'on=1\nrunning=0\nsize=110\nitems=cpu,gpu,chip\nlock=1\nswipes=3',
  memory: 'Total RAM (PSS): 4,63 MiB', widget: 'Widget: belum\nLatar widget: glass', busy: 'Sibuk: com.contoh.belanja 72.5 1\nSibuk: android 20.1 0',
  logs: '1798639946001|W|Sentuhan|Gagal menulis\n1798639946000|I|RS4MLFocus|Game dimulai\n1798639946002|E|APK|<b>Crash</b>\n1798639946082|S|RS4XArenaBypass|Jeda terverifikasi\nbaris rusak',
  health: 'Laporan: 2\nTerakhir: 01/01 03:00\nSumber: Otomatis\nStatus: perhatian\nBaterai: kapasitas 27% · suhu 40,0 °C · kapasitas penuh belum terverifikasi\nPengisian: charger terhubung · mode normal\nRAM: RAM tersedia 3,0 GiB dari 7,5 GiB (40%)\nTren: Ringkasan pertama\nSensor: 2 valid, 1 nilai tidak valid\nPenyimpanan: UFS life_time_a 0x02\nSaran: Sebagian data belum terverifikasi',
};
for (const [name, text] of Object.entries(real)) assert.match(text, /\S/, name);
base.control = put(base.control, { 'Respons sentuhan': 'auto' });
assert.match(real.monitor, /^cpu7 [\d ]+$/m); assert.match(real.monitor, /^Bangun: [\d.]+ now at \d+/m); assert.match(real.monitor, /^Simpan: \d+ \d+$/m);
assert.match(real.control, /^Penjadwal: \S+$/m); assert.match(real.widget, /^Widget: (belum|\d+)/); assert.match(real.control, /^Kunci panel: on$/m); assert.match(real.games, /^Game: [\w.]+ \d+ [01]$/m);
assert.match(real.games, /^Layar asli: \d+x\d+$/m); assert.match(real.status, /^Kapasitas: \d{4}$/m); assert.match(real.status, /^Pengaman boot: \S/m); assert.match(real.status, /^Mesin gaming: \S/m);
assert.match(real.games, /^Driver RS4: (ok|native|busy|unknown|global|features|invalid)$/m);
for (const [, app] of real.games.matchAll(/^Game: ([\w.]+) \d+ 1$/gm))
  assert.equal(real.games.includes(`\nRenderer: ${app} `), !real.games.includes('Driver RS4: invalid'));
