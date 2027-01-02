'use strict';

// ---- gaming

function parseHistory(output) {
  const list = [], ids = new Set();
  const changed = new Map([...output.matchAll(/^Renderer sejak: ([\w.]+) (\d{1,10})$/gm)].map(([, app, time]) => [app, Number(time)]));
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
      if (id <= (changed.get(app) || 0)) m.beforeRenderer = true;
      list.push(m);
      continue;
    }
    if (!m || !/^[TSDHPVFGA]\|/.test(line)) continue;
    const [kind, ...p] = line.split('|');
    if (seen.has(kind)) { m.invalid = true; continue; }
    seen.add(kind);
    // Distinguish an unreadable V from an older record with D alone.
    if (kind === 'V') m.context = null;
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
    const charge = `${facts.from}% → ${facts.to}%`, mixed = mixedPowerInfo(match);
    if (mixed) {
      parts.push(factRow('Baterai', charge), node('small', `${mixed.title}. ${mixed.note}`, 'note'));
      if (facts.drain > 0) parts.push(factRow('Arus keluar tanpa charger', `${facts.drain} mA · ${match.context.drains} sampel`));
    } else if (match.context !== undefined && !powerMode(match)) {
      parts.push(factRow('Baterai', `${charge} · daya belum pasti`));
    } else {
      parts.push(factRow('Baterai', `${charge} · ${facts.drain > 0 ? `${facts.drain} mA tanpa charger` : `charger ${facts.plugged}% sampel`}`));
    }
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
