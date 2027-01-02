'use strict';

// A preference for GLES calls and Android's accumulated observations are
// different things. Never promote a successful save to "running on Vulkan".
const driverLabels = { default: 'Bawaan', native: 'GLES Mali', angle: 'ANGLE' };
const driverNotes = {
  default: 'Android memilih driver untuk game ini.',
  native: 'OpenGL ES memakai driver Mali secara langsung.',
  angle: 'OpenGL ES akan diterjemahkan lewat Vulkan. Jika gambar bermasalah, pilih Bawaan.',
};
const driverHints = {
  ok: 'Pilihan berlaku setelah game dibuka ulang. Jejak GPU bisa berasal dari sesi lama. ANGLE menerjemahkan OpenGL ES lewat Vulkan.',
  native: 'ANGLE sistem belum tersedia. Kamu masih bisa memilih Bawaan atau GLES Mali.',
  busy: 'Keluar dari game dulu, lalu perbarui halaman.',
  global: 'Driver diatur untuk seluruh HP. Periksa opsi developer Android untuk memilih per game.',
  features: 'Ada pengaturan khusus ANGLE di Android. Daftar ini hanya bisa dibaca.',
  invalid: 'Daftar aplikasi dan driver Android tidak terbaca atau tidak cocok. Periksa opsi developer.',
  unknown: 'Dukungan driver belum terbaca. Perbarui halaman.',
};
let savingDriver = false;
async function changeDriver(app, before, value) {
  const turn = loads;
  const ready = () => !savingDriver && adviceReady && turn === loads && page === 'gaming' && !suspended && !document.hidden;
  if (!ready() || value === before || !Object.hasOwn(driverLabels, value)) return;
  const label = gameName(app).replaceAll('|', '·');
  if (!await confirmed(`Ganti renderer?|${label}: ${driverLabels[before]} → ${driverLabels[value]}. ${driverNotes[value]} Tutup game sepenuhnya lalu buka lagi.`) || !ready()) return;
  savingDriver = el('drivers').disabled = true;
  try {
    toast(await run('renderer', app, value, before));
  } catch (error) {
    toast(error.message, true);
  } finally {
    savingDriver = false;
    if (page === 'gaming' && !suspended && !document.hidden) await load();
  }
}
function renderDrivers(output, games, status) {
  const seen = { gles: 'OpenGL ES', angle: 'ANGLE', vulkan: 'Vulkan', mixed: 'GLES dan Vulkan', unknown: 'belum ada data' };
  const data = new Map([...output.matchAll(/^Renderer: ([\w.]+) (default|native|angle) (gles|angle|vulkan|mixed|unknown)$/gm)]
    .map(([, app, value, api]) => [app, { value, api }]));
  const list = games.filter(([, , , able]) => able === '1');
  const root = el('drivers');
  el('driverHint').textContent = list.length ? driverHints[status] || driverHints.unknown : '';
  if (!list.length) {
    root.replaceChildren(node('p', 'Buka game yang dikenali Android sekali, lalu kembali ke sini.', 'empty'));
    return;
  }
  root.replaceChildren(...list.map(([, app]) => {
    const name = gameName(app), entry = data.get(app);
    const box = node('div', undefined, 'game');
    box.append(node('b', name));
    if (!entry || !['ok', 'native', 'busy', 'features', 'global'].includes(status)) {
      box.append(node('em', 'Pilihan belum terbaca'));
      return box;
    }
    const group = node('div', undefined, 'seg');
    group.setAttribute('role', 'group');
    group.setAttribute('aria-label', `Renderer ${name}`);
    for (const [key, label] of Object.entries(driverLabels)) {
      const button = node('button', label);
      button.dataset.value = key;
      button.disabled = !['ok', 'native'].includes(status) || (key === 'angle' && status !== 'ok');
      group.append(button);
    }
    choose(group, entry.value);
    onChoice(group, value => changeDriver(app, entry.value, value));
    box.append(node('em', `Jejak GPU Android: ${seen[entry.api]}`), group);
    if (entry.api === 'vulkan' || entry.api === 'mixed')
      box.append(node('em', 'Pilihan ini hanya berlaku untuk OpenGL ES. Vulkan asli diatur oleh game.'));
    return box;
  }));
}
