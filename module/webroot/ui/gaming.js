'use strict';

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
  if (match.beforeRenderer) return tip('', 'Renderer sudah diganti', `Tutup ${match.name} sepenuhnya lalu buka lagi. Main satu match sebelum mengubah setelan lain.`);
  if (match.mins < 3) return tip('', `${match.name} baru ${match.mins} menit`, 'Main minimal 3 menit supaya sarannya tepat.');
  const mixed = mixedPowerInfo(match);
  if (mixed) {
    const score = matchScore(match);
    if (score.score === null) return tip('', mixed.title, scoreDetail(score));
    const peak = match.peakSamples;
    return tip('', `${mixed.title} · ${score.score}/${score.weight}`,
      `Rata-rata ${peak.fps} FPS saat target ${match.limits.peak} FPS. Konsumsi baterai tidak dinilai. Lihat rincian di Riwayat match.`);
  }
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
  renderDrivers(output, list, fields.get('Driver RS4'));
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
