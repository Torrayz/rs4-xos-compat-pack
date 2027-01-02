'use strict';

// ---- monitor

const track = [];
let series = keep.get('series', 'load');
const plots = {
  load: { lines: [['CPU', p => p.load], ['GPU', p => p.gpu]], unit: '%', range: () => [0, 100] },
  heat: { lines: [['Chip', p => p.soc], ['Papan', p => p.board], ['Baterai', p => p.batt]], unit: '°', range: v => [Math.floor(Math.min(...v, 30) / 5) * 5, Math.ceil(Math.max(...v, 50) / 5) * 5] },
  power: { lines: [['Daya', p => Math.abs(p.watts)]], unit: ' W', digits: 1, range: v => [0, Math.ceil(Math.max(...v, 3))] },
};
if (!Object.hasOwn(plots, series)) series = 'load';
function drawLive() {
  const plot = plots[series], svg = el('liveChart');
  choose(el('series'), series);
  svg.replaceChildren();
  const values = track.flatMap(p => plot.lines.map(([, get]) => get(p))).filter(Number.isFinite);
  const [low, high] = plot.range(values);
  const x = i => 30 + (60 - track.length + i) / 59 * 284, y = v => 116 - (Math.min(high, Math.max(low, v)) - low) / (high - low) * 104;
  for (const part of [0, .5, 1]) {
    const value = low + (high - low) * part;
    drawn(svg, 'line', { x1: 30, x2: 314, y1: y(value), y2: y(value), class: 'grid' });
    drawn(svg, 'text', { x: 25, y: y(value) + 3, 'text-anchor': 'end' }, String(Math.round(value * 10) / 10).replace('.', ','));
  }
  plot.lines.forEach(([, get], i) => {
    const points = track.map((p, at) => [x(at), get(p)]).filter(p => Number.isFinite(p[1])).map(p => `${p[0].toFixed(1)},${y(p[1]).toFixed(1)}`);
    if (points.length < 2) return;
    if (i === 0) drawn(svg, 'path', { class: 'area', d: `M${points.join('L')}V116H${points[0].split(',')[0]}Z` });
    drawn(svg, 'polyline', { class: `s${i + 1}`, points: points.join(' ') });
  });
  const last = track.at(-1);
  el('liveLegend').replaceChildren(...plot.lines.map(([name, get], i) => {
    const item = node('span');
    item.append(node('i', undefined, `s${i + 1}`), `${name} `, node('b', last ? unit(get(last), plot.unit, plot.digits) : '—'));
    return item;
  }));
}
onChoice(el('series'), value => { series = value; keep.set('series', value); drawLive(); });
el('cores').append(...Array.from({ length: 8 }, () => { const core = node('span'); core.append(node('i')); return core; }));
const bar = (id, part) => { el(id).style.transform = `scaleX(${Number.isFinite(part) ? Math.min(1, Math.max(0, part)) : 0})`; };

let sessionOpen = false;
function renderSession(saved, now) {
  const values = saved ? saved.split(/\s+/).map(Number) : [];
  const valid = point => point.length === 3 && point.every(Number.isInteger) && point[0] >= 0 && point[1] >= 0 && point[1] <= 100;
  const start = values.slice(0, 3);
  sessionOpen = valid(start) && values.length === 3;
  const end = sessionOpen ? now : values.slice(3);
  el('record').textContent = sessionOpen ? 'Selesai' : saved ? 'Mulai lagi' : 'Mulai';
  el('record').disabled = !valid(now);
  if (!saved) return;
  if (!valid(start) || !valid(end) || end[0] < start[0]) {
    el('sessionInfo').textContent = 'Data sesi belum lengkap. Segarkan Monitor.';
    return;
  }
  const delta = end[1] - start[1], temp = point => unit(point[2] / 10, ' °C', 1);
  el('sessionValue').textContent = `${start[1]}% → ${end[1]}% (${delta > 0 ? '+' : ''}${delta}%)`;
  el('sessionInfo').textContent = `${sessionOpen ? 'Berjalan' : 'Selesai'} · ${span(end[0] - start[0])} · ${temp(start)} → ${temp(end)}`;
}
function renderMonitor(output) {
  const now = sample(output), { fields, value, load, watts, current, voltage } = now;
  if (!fields.has('Persen')) throw new Error('Data monitor tidak tersedia.');
  track.push({ load: load[0], gpu: now.gpu, soc: now.soc, board: now.board, batt: now.batt, watts });
  if (track.length > 60) track.shift();
  drawLive();
  tween('watts', Math.abs(watts), v => unit(v, ' W', 2));
  el('direction').textContent = !Number.isFinite(watts) ? '—' : Math.abs(watts) < .05 ? 'Hampir nol' : watts > 0 ? 'Masuk ke baterai' : 'Keluar dari baterai';
  el('hz').textContent = (fields.get('Layar') || '—').replace(/[.,]00 Hz$/, ' Hz');
  el('fpsgo').textContent = ({ 0: 'FPSGO mati', 1: 'FPSGO aktif' })[fields.get('FPSGO')] || '—';
  [...el('cores').children].forEach((core, i) => { core.firstChild.style.transform = `scaleY(${Number.isFinite(load[i + 1]) ? Math.max(.03, load[i + 1] / 100) : 0})`; });
  for (const id of ['0', '6']) {
    const [gov, freq, max] = (fields.get('CPU' + id) || '').split(' ');
    el('gov' + id).textContent = gov || '—';
    el('mhz' + id).textContent = max > 0 ? `${unit(freq / 1e6, '', 1)} / ${unit(max / 1e6, ' GHz', 1)}` : '—';
  }
  el('gpu').textContent = unit(now.mhz, ' MHz');
  el('gpuLoad').textContent = `beban ${unit(now.gpu, '%')}`;
  // Bars run from 25 C to the point where this module or the chip steps back.
  for (const [id, degrees, warm, limit] of [['soc', now.soc, 70, 85], ['board', now.board, 50, 58], ['temp', now.batt, 43, 48]]) {
    tween(id, degrees, v => unit(v, ' °C', 1));
    bar(id + 'Bar', Number.isFinite(degrees) ? Math.max(.02, (degrees - 25) / (limit - 25)) : 0);
    el(id + 'Row').dataset.level = degrees >= limit - 1 ? 'hot' : degrees >= warm ? 'warm' : '';
  }
  el('ram').textContent = `${unit(now.total - now.free, '', 1)} / ${unit(now.total, ' GB', 1)}`;
  bar('ramBar', now.used / 100);
  const swap = value('SwapTotal') / 1048576, inside = swap - value('SwapFree') / 1048576, packed = Number((fields.get('ZRAM') || '').split(' ')[1]) / 1073741824;
  el('zram').textContent = `${unit(inside, '', 1)} / ${unit(swap, ' GB', 1)}`;
  bar('zramBar', inside / swap);
  el('zramNote').textContent = `Dimampatkan jadi ${unit(packed, ' GB', 2)} di RAM`;
  const [size, taken] = (fields.get('Simpan') || '').split(' ').map(n => Number(n) / 1048576);
  el('disk').textContent = `${unit(taken, '')} / ${unit(size, ' GB')}`;
  bar('diskBar', taken / size);
  const awake = /^([\d.]+) now at (\d+)/.exec(fields.get('Bangun') || '');
  el('uptime').textContent = awake ? span(Number(awake[1])) : '—';
  el('asleep').textContent = awake ? `${span(Math.max(0, awake[1] - awake[2] / 1e9))} (${Math.round(Math.max(0, 100 - awake[2] / 1e7 / awake[1]))}%)` : '—';
  el('volts').textContent = voltage > 0 ? unit(voltage / 1e6, ' V', 2) : '—';
  el('amps').textContent = (current > 0 ? '+' : '') + unit(current / 1000, ' mA');
  el('plug').textContent = ({ 0: 'Terlepas', 1: 'Terhubung' })[fields.get('Online')] || '—';
  el('pause').textContent = ({ 0: 'Tidak aktif', 1: current > 100000 ? 'Diminta, arus masih masuk' : 'Aktif' })[fields.get('Jeda')] || '—';
  renderSession(fields.get('Sesi'), [value('Detik'), value('Persen'), value('Suhu')]);
}
el('record').onclick = async () => {
  el('record').disabled = true;
  try { renderMonitor(await run(sessionOpen ? 'session-stop' : 'session-start')); } catch (error) { toast(error.message, true); }
};
el('busyRun').onclick = async () => {
  const button = el('busyRun');
  button.disabled = true;
  button.textContent = 'Mengukur…';
  try {
    const list = [...(await run('busy')).matchAll(/^Sibuk: ([\w.]+) ([\d.]+) ([01])$/gm)];
    const rows = list.map(([, name, share, able]) => {
      const row = node('div', undefined, 'app'), gauge = node('div', undefined, 'gauge'), line = node('i');
      line.style.transform = `scaleX(${Math.min(1, share / 100)})`;
      gauge.append(line);
      row.append(node('span', gameName(name)), node('b', unit(Number(share), '%')), gauge);
      row.title = name;
      if (able === '1') {
        const stop = node('button', 'Hentikan');
        stop.onclick = async () => {
          if (!await confirmed(`Hentikan ${gameName(name)}?|${name} berhenti sampai dibuka lagi. Notifikasinya juga berhenti.`)) return;
          stop.disabled = true;
          await say('stop', name);
        };
        row.append(stop);
      }
      return row;
    });
    el('busy').replaceChildren(...rows.length ? rows : [node('p', 'Semua aplikasi sedang tenang.', 'empty')], node('p', 'Persen dari satu inti CPU selama 2 detik.', 'caption'), button);
  } catch (error) {
    toast(error.message, true);
  }
  button.disabled = false;
  button.textContent = 'Periksa lagi';
};
