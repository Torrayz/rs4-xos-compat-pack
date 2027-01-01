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

function gameReport(output) {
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
    finding(heated ? 'warm' : '', 'Panas saat main', `Puncak papan ${unit(Math.max(...peers.map(m => m.board)), ' °C')} · baterai ${unit(Math.max(...peers.map(m => m.batt)), ' °C')}. ${heated ? `Batas kernel paling sering tercatat saat FPS turun pada ${heated} match. Coba Seimbang.` : 'Batas CPU/GPU bukan petunjuk utama yang tercatat.'}`),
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
  const parts = [];
  let failed = false;
  listen(['page', tab], (name, code, text) => {
    if (turn !== loads || !doctor.open || name === 'go') return;
    if (code) failed = true;
    else parts.push(text);
  }, code => {
    if (turn !== loads || !doctor.open || document.hidden || suspended) return;
    el('doctorRead').disabled = false;
    try {
      if (code || failed || parts.length !== (tab === 'doctor' ? 2 : 1)) throw new Error('Data belum tersedia. Ketuk panah untuk mencoba lagi.');
      const output = parts.join('\n');
      const rows = tab === 'coach' ? gameReport(output) :
        ({ doctor: conditionReport, signal: signalReport, rest: sleepReport })[tab](parse(output));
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
  onChoice(el('doctorTabs'), tab => { if (tab !== doctorTab) { doctorTab = tab; readDoctor(); } });
}
