'use strict';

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
