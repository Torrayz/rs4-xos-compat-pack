'use strict';

// ---- loading: the last answers first, then fresh ones as they arrive

const renderers = { live: renderLive, status: renderStatus, control: renderControls, gaming: renderGaming, hud: renderHud, games: renderGames, profile: renderProfile, monitor: renderMonitor, widget: renderWidget, logs: renderLogs };
// What each page can show from memory while the phone is still answering.
const recalls = { home: ['control', 'status'], gaming: ['gaming', 'hud', 'control', 'games'], control: ['control', 'profile'], monitor: [], look: [], logs: [] };
let page = 'home', loads = 0, stream = 0, suspended = false;
if (['0', '2', '5', '15'].includes(keep.get('rate'))) el('auto').value = keep.get('rate');
function notice(text, error = false) {
  el('notice').hidden = !text;
  el('notice').textContent = text || '';
  el('notice').dataset.error = String(error);
}
const stamp = () => { el('updated').textContent = `Diperbarui ${new Date().toLocaleTimeString('id-ID')}`; };
let adviceReady = false;
function load() {
  if (doctor.open) return readDoctor();
  const at = logs.open ? 'logs' : page, turn = ++loads;
  adviceReady = false;
  el('drivers').disabled = true;
  el('adviceDo').disabled = true;
  stream++;
  if (document.hidden || suspended) return Promise.resolve();
  if (at === 'logs') {
    el('logRead').disabled = el('logClear').disabled = true;
    choose(el('logFilter'), filter);
    logNote('Membaca catatan RS4…');
  }
  let failed = '';
  const received = new Set();
  document.body.dataset.busy = '';
  return new Promise(resolve => {
    const finish = (code, error) => {
      clearTimeout(limit);
      if (code) failed ||= error || 'Gagal membaca perangkat.';
      if (turn === loads) {
        delete document.body.dataset.busy;
        el(at).dataset.ready = '';
        if (failed && code !== 3) webIssue(`Gagal membaca halaman ${pages[at] || 'Log diagnostik'}`);
        if (at === 'logs') {
          el('logRead').disabled = clearing;
          if (failed) { renderLogs(''); logNote(failed, true); }
        } else {
          notice(failed, true);
          if (at === 'gaming' && !failed && ['gaming', 'games', 'control'].every(k => received.has(k))) {
            adviceReady = true;
            el('drivers').disabled = savingDriver;
            paintAdvice();
          }
          if (!failed) { stamp(); follow(); }
        }
      }
      resolve();
    };
    const limit = setTimeout(() => finish(1, lost), 15000);
    listen(['page', at], (name, code, text) => {
      if (turn !== loads || (logs.open ? 'logs' : page) !== at || suspended) return;
      // The widget on the home screen was touched: show what is under the finger.
      if (name === 'go') return void select(text);
      try {
        if (code) throw new Error(text || 'Gagal membaca perangkat.');
        renderers[name](text);
        received.add(name);
        el(at).dataset.ready = '';
        if (recalls[at].includes(name)) keep.set('v31.' + name, text);
      } catch (error) {
        failed ||= error.message;
      }
    }, finish);
  });
}
// Live readings: one shell that keeps talking, instead of a new one every time.
function follow() {
  const at = page, mine = ++stream;
  const seconds = at === 'home' ? 3 : at === 'monitor' ? Number(el('auto').value) : 0;
  // Without spawn() a stream would freeze the page for as long as it runs.
  if (!seconds || document.hidden || suspended || !window.ksu?.spawn) return;
  listen(['stream', at, String(seconds)], (name, code, text) => {
    if (mine !== stream || document.hidden || code || sheets.some(s => s.open)) return;
    try { renderers[name](text); stamp(); } catch {}
  }, code => { if (code === 0 && mine === stream) follow(); });
}
const remembered = new Set();
function remind() {
  for (const name of recalls[page]) {
    const text = keep.get('v31.' + name);
    if (!text || remembered.has(name)) continue;
    remembered.add(name);
    try { renderers[name](text, true); el(page).dataset.ready = ''; } catch {}
  }
}

function select(next) {
  if (page === next || !Object.hasOwn(pages, next)) return;
  el(next).dataset.from = order.indexOf(next) > order.indexOf(page) ? 'right' : 'left';
  page = next;
  const nav = document.querySelector('nav');
  nav.dataset.page = next;
  el('pageName').textContent = pages[next];
  window.scrollTo?.(0, 0);
  for (const name of order) el(name).hidden = name !== next;
  for (const b of all('button', nav)) b.setAttribute('aria-pressed', String(b.dataset.page === next));
  el('refresh').hidden = next === 'look';
  el('updated').textContent = '';
  notice();
  remind();
  // Show the page first. Its slide runs on while the shell starts.
  requestAnimationFrame(() => setTimeout(() => { if (page === next) load(); }, 30));
}
for (const b of all('nav button')) b.onclick = () => select(b.dataset.page);
for (const b of all('[data-go]')) b.onclick = () => select(b.dataset.go);
el('refresh').onclick = () => load();
el('auto').onchange = () => { keep.set('rate', el('auto').value); follow(); };

// Sheets: tap outside, or pull down from the top, to close.
for (const sheet of sheets) {
  let y;
  sheet.onclick = event => {
    if (event.target === sheet && event.clientY < sheet.getBoundingClientRect().top) sheet.close();
  };
  sheet.addEventListener('touchstart', event => {
    const free = sheet.scrollTop <= 0 && event.touches.length === 1 && !event.target.closest?.('input[type=range], #logList');
    y = free ? event.touches[0].clientY : undefined;
  }, { passive: true });
  sheet.addEventListener('touchmove', event => {
    if (y === undefined) return;
    const pull = event.touches[0].clientY - y;
    if (pull <= 0 || sheet.scrollTop > 0) return;
    sheet.classList.add('dragging');
    sheet.style.translate = `0 ${pull}px`;
  }, { passive: true });
  const release = event => {
    if (y === undefined) return;
    const pull = event.changedTouches[0].clientY - y;
    y = undefined;
    const dragged = sheet.classList.contains('dragging');
    sheet.classList.remove('dragging');
    sheet.style.translate = '';
    if (dragged && event.type === 'touchend' && pull > 90) sheet.close();
  };
  sheet.addEventListener('touchend', release);
  sheet.addEventListener('touchcancel', release);
}

// Swipe between pages. Leave the screen edges to Android's back gesture and
// sliders to themselves.
let swipe;
const main = document.querySelector('main');
main.addEventListener('touchstart', event => {
  const touch = event.touches[0];
  const edge = touch.clientX < 28 || touch.clientX > window.innerWidth - 28;
  swipe = event.touches.length === 1 && !edge && !event.target.closest?.('input[type=range]') ? { x: touch.clientX, y: touch.clientY, at: Date.now() } : undefined;
}, { passive: true });
main.addEventListener('touchend', event => {
  if (!swipe) return;
  const { clientX, clientY } = event.changedTouches[0];
  const dx = clientX - swipe.x;
  const quick = Date.now() - swipe.at < 500;
  const flat = Math.abs(clientY - swipe.y) < Math.abs(dx) / 2;
  swipe = undefined;
  const next = order[order.indexOf(page) + (dx < 0 ? 1 : -1)];
  if (quick && flat && Math.abs(dx) > 70 && next) select(next);
}, { passive: true });

// Answers that are still on their way no longer count: load() asks again.
function leave() {
  stream++;
  loads++;
  hush();
}
document.addEventListener('visibilitychange', () => {
  document.body.toggleAttribute('data-still', document.hidden);
  if (document.hidden) leave();
  else load();
});
window.addEventListener('pagehide', () => { suspended = true; leave(); });
window.addEventListener('pageshow', () => {
  if (!suspended) return;
  suspended = false;
  load();
});

const hour = new Date().getHours();
installGuides();
installDoctor();
el('hello').textContent = `Selamat ${hour < 4 ? 'malam' : hour < 11 ? 'pagi' : hour < 15 ? 'siang' : hour < 18 ? 'sore' : 'malam'} · itel RS4`;
paintTheme();
paintHud();
paintWidget();
drawLive();
remind();
load();
