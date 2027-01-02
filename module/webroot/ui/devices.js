'use strict';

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
