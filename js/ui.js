// Page elements, controls and the main loop.

const $ = id => document.getElementById(id);
const setText = (el, text) => { if (el.textContent !== text) el.textContent = text; };

// ---------- Keyboard and mouse ----------

const keys = new Set();
const mouse = { x: innerWidth / 2 + 100, y: innerHeight / 2, down: false };
const touch = { on: false, attack: false, x: 0, y: 0 };

addEventListener('keydown', e => {
  if (e.code === 'Escape') {
    if (G.mode === 'bench') hideBench();
    else if (G.mode === 'play') showTitle();
    else if (G.mode === 'paused') play();
    return;
  }
  if (G.mode !== 'play') return;
  if (/^(Arrow|Space)/.test(e.code)) e.preventDefault();
  keys.add(e.code);
  if (e.repeat) return;
  if (e.code === 'Space') input.dodge = true;
  if (e.code === 'KeyQ') input.relic = true;
  if (e.code === 'KeyE') input.use = true;
});
addEventListener('keyup', e => keys.delete(e.code));
function releaseAll() { keys.clear(); mouse.down = touch.attack = false; touch.x = touch.y = 0; }
addEventListener('blur', () => { releaseAll(); if (G.mode === 'play') showTitle(); });

canvas.addEventListener('pointermove', e => { mouse.x = e.clientX; mouse.y = e.clientY; });
canvas.addEventListener('pointerdown', e => {
  if (e.pointerType !== 'mouse') return;
  mouse.x = e.clientX; mouse.y = e.clientY;
  if (e.button === 0) mouse.down = true;
  if (e.button === 2) input.relic = true;
});
addEventListener('pointerup', e => { if (e.pointerType === 'mouse' && e.button === 0) mouse.down = false; });
addEventListener('contextmenu', e => e.preventDefault());

// ---------- Touch ----------

function useTouch() {
  if (touch.on) return;
  touch.on = true;
  document.body.classList.add('touching');
  $('keys').hidden = true;
}
if (matchMedia('(pointer: coarse)').matches) useTouch();
addEventListener('pointerdown', e => { if (e.pointerType === 'touch') useTouch(); }, true);

const stick = $('stick');
function moveStick(e) {
  const b = stick.getBoundingClientRect();
  let x = (e.clientX - b.left - 60) / 45, y = (e.clientY - b.top - 60) / 45;
  const len = Math.max(1, Math.hypot(x, y));
  touch.x = x / len; touch.y = y / len;
  stick.firstElementChild.style.transform = `translate(${touch.x * 40}px, ${touch.y * 40}px)`;
}
stick.addEventListener('pointerdown', e => { stick.setPointerCapture(e.pointerId); moveStick(e); });
stick.addEventListener('pointermove', e => { if (stick.hasPointerCapture(e.pointerId)) moveStick(e); });
const dropStick = () => { touch.x = touch.y = 0; stick.firstElementChild.style.transform = ''; };
stick.addEventListener('pointerup', dropStick);
stick.addEventListener('pointercancel', dropStick);
$('t-attack').addEventListener('pointerdown', () => { touch.attack = true; });
for (const type of ['pointerup', 'pointercancel']) $('t-attack').addEventListener(type, () => { touch.attack = false; });
for (const k of ['dodge', 'relic', 'use']) $('t-' + k).addEventListener('pointerdown', () => { input[k] = true; });

const touchAim = { x: 100, y: 0 };
function readInput() {
  const held = (...codes) => codes.some(c => keys.has(c)) ? 1 : 0;
  input.mx = held('KeyD', 'ArrowRight') - held('KeyA', 'ArrowLeft') + touch.x;
  input.my = held('KeyS', 'ArrowDown') - held('KeyW', 'ArrowUp') + touch.y;
  input.attack = mouse.down || touch.attack;
  const p = G.player;
  if (!touch.on) {
    input.aimX = view.x + mouse.x / view.scale;
    input.aimY = view.y + mouse.y / view.scale;
    return;
  }
  // On touch, face the nearest visible enemy, or the way you are walking.
  const target = G.enemies.filter(e => e.awake && dist(e, p) < 330 && canSee(p, e)).sort((a, b) => dist(a, p) - dist(b, p))[0];
  if (touch.x || touch.y) { touchAim.x = touch.x * 120; touchAim.y = touch.y * 120; }
  input.aimX = target ? target.x : p.x + touchAim.x;
  input.aimY = target ? target.y : p.y + touchAim.y;
}

// ---------- Screens ----------

function showScreens() {
  $('title').hidden = G.mode !== 'title' && G.mode !== 'paused';
  $('bench').hidden = G.mode !== 'bench';
  $('hud').hidden = G.mode === 'title';
  $('touch').hidden = !touch.on || G.mode !== 'play';
}

function play() {
  G.mode = 'play';
  releaseAll();
  input.dodge = input.relic = input.use = false;
  showScreens();
}

function showTitle() {
  G.mode = 'paused';
  $('start').textContent = 'Keep exploring';
  $('reset').hidden = false;
  disarmReset();
  showScreens();
}

$('start').addEventListener('click', () => {
  const first = G.mode === 'title';
  $('start').blur();
  play();
  if (first) say(G.owned.length > 1 ? 'Back at camp. The jungle has not slept.' : 'Your camp. Test your blade on the straw figure, then follow the trails out.', 6);
});

// Erasing progress takes a second press.
let resetArmed = false;
function disarmReset() { resetArmed = false; $('reset').textContent = 'Start over'; }
$('reset').addEventListener('click', () => {
  if (!resetArmed) { resetArmed = true; $('reset').textContent = 'Erase all progress?'; return; }
  clearSave();
  location.reload();
});

function buildBench() {
  const s = G.stats;
  $('build').innerHTML = `<strong>${weaponName(G.loadout)}</strong>` + [
    ['Damage', s.damage.toFixed(0)], ['Attacks per second', (1 / s.interval).toFixed(1)],
    ['Reach', (s.reach / TILE).toFixed(1) + ' tiles'], ['Health', s.health], ['Speed', Math.round(s.speed / 1.9) + '%'],
  ].map(([k, v]) => `<span>${k} <em>${v}</em></span>`).join('');

  $('slots').innerHTML = SLOTS.map(slot => {
    const mine = Object.keys(PARTS).filter(id => PARTS[id].slot === slot.id && G.owned.includes(id));
    const total = Object.values(PARTS).filter(p => p.slot === slot.id).length;
    const button = (id, p) => `<button class="part" data-slot="${slot.id}" data-part="${id}" aria-pressed="${(G.loadout[slot.id] || '') === id}" style="--c:${p.color}">
      <b><i></i>${p.name}</b>${p.text}${p.cost ? `<small>${p.cost}</small>` : ''}</button>`;
    return `<div><h3>${slot.name}</h3>${mine.map(id => button(id, PARTS[id])).join('')}` +
      (slot.id !== 'frame' && mine.length ? button('', { name: 'Empty', text: 'Leave this slot open.', color: '#7f9c8f' }) : '') +
      (mine.length < total ? `<p class="note">${total - mine.length} more to find</p>` : '') + '</div>';
  }).join('');

  $('journal').innerHTML = Object.entries(RESONANCES).map(([key, r]) => G.resonances.includes(key)
    ? `<li><b>${r.name}</b>: ${r.text}</li>` : '<li class="unknown">Not yet discovered</li>').join('');
}
$('slots').addEventListener('click', e => {
  const b = e.target.closest('.part');
  if (!b) return;
  const { slot, part } = b.dataset;
  equip(slot, part || null);
  buildBench();
  document.querySelector(`.part[data-slot="${slot}"][data-part="${part}"]`).focus();
});
function hideBench() { closeBench(); play(); }
$('bench-close').addEventListener('click', hideBench);

function updateHud() {
  const p = G.player, s = G.stats, relic = G.loadout.relic;
  $('hp').firstElementChild.style.transform = `scaleX(${clamp(p.hp / s.health, 0, 1)})`;
  setText($('hp').lastElementChild, `${Math.ceil(p.hp)} / ${s.health}`);
  setText($('weapon'), weaponName(G.loadout));
  $('relic').hidden = !relic;
  if (relic) $('relic').firstElementChild.style.transform = `scaleX(${1 - p.relicCool / PARTS[relic].cooldown})`;
  setText($('satchel'), G.satchel.length ? 'Carrying: ' + G.satchel.map(id => PARTS[id].name).join(', ') : '');
  setText($('prompt'), G.prompt ? (touch.on ? '' : 'E: ') + G.prompt : '');
  if (G.messageTime > 0) setText($('message'), G.message);
  $('message').classList.toggle('on', G.messageTime > 0);
}

// ---------- Loop ----------

let last = performance.now(), miniClock = 0;
function frame(now) {
  const dt = Math.min(0.033, (now - last) / 1000);
  last = now;
  if (G.mode === 'play') {
    readInput();
    update(dt);
    if (G.mode === 'bench') { releaseAll(); buildBench(); showScreens(); }
    if ((miniClock -= dt) <= 0) { miniClock = 0.2; renderMinimap(); }
    updateHud();
  } else if (G.mode === 'title') G.time += dt;
  render();
  requestAnimationFrame(frame);
}

newWorld();
if (load()) { $('start').textContent = 'Return to camp'; $('reset').hidden = false; }
respawn();
showScreens();
requestAnimationFrame(frame);
