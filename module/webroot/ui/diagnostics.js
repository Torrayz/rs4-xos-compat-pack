'use strict';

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
