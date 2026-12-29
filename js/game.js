// Game state and rules. No drawing and no page elements here.

const SAVE_KEY = 'skyfall-temple-1';

const ENEMIES = {
  dummy: { hp: 9999, r: 15, speed: 0, sight: 0, damage: 0 },
  stalker: { hp: 46, r: 14, speed: 125, sight: 270, damage: 14, weak: 'ember' },
  spitter: { hp: 36, r: 15, speed: 70, sight: 330, damage: 11, weak: 'frost', immune: 'venom' },
  guardian: { hp: 230, r: 24, speed: 52, sight: 230, damage: 32, weak: 'storm', immune: 'venom' },
};

const ICE_TIME = 9;
const LEASH = 520;

const input = { mx: 0, my: 0, aimX: 0, aimY: 0, attack: false, relic: false, dodge: false, use: false };

const G = {
  mode: 'title', // title, play, bench, paused
  time: 0,
  map: null, base: null,
  ice: new Map(), // tile index -> seconds left
  explored: new Uint8Array(MAP_W * MAP_H),
  owned: ['blade'], satchel: [], heart: false,
  loadout: { frame: 'blade', core: null, relic: null },
  resonances: [], finished: false,
  player: null, stats: null,
  enemies: [], shots: [], wells: [], clouds: [], fx: [], texts: [],
  message: '', messageTime: 0, prompt: '', shake: 0,
};

const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
const px = t => t * TILE;
const angleGap = (a, b) => Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));

// ---------- Save and load ----------

function save() {
  const changes = [];
  G.map.forEach((t, i) => { if (t !== G.base[i]) changes.push([i, t]); });
  const data = {
    owned: G.owned, loadout: G.loadout, heart: G.heart, resonances: G.resonances,
    finished: G.finished, changes, explored: Array.from(G.explored).join(''),
  };
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(data)); } catch { /* storage blocked: play without saving */ }
}

function load() {
  try {
    const d = JSON.parse(localStorage.getItem(SAVE_KEY));
    if (!d) return false;
    G.owned = d.owned.filter(id => PARTS[id]);
    for (const s of SLOTS) if (G.owned.includes(d.loadout[s.id])) G.loadout[s.id] = d.loadout[s.id];
    G.heart = d.heart; G.resonances = d.resonances; G.finished = d.finished;
    for (const [i, t] of d.changes) G.map[i] = t;
    G.explored = Uint8Array.from(d.explored, Number);
    return true;
  } catch { return false; }
}

function clearSave() {
  try { localStorage.removeItem(SAVE_KEY); } catch { /* nothing to clear */ }
}

function newWorld() {
  G.base = buildMap();
  G.map = G.base.slice();
}

function respawn() {
  G.stats = weaponStats(G.loadout);
  G.stats.health += G.heart ? 25 : 0;
  G.player = {
    x: px(CAMP.x + 0.5), y: px(CAMP.y + 1), r: 12, angle: 0, hp: G.stats.health,
    vx: 0, vy: 0, cool: 0, relicCool: 0, swing: 0, dodge: 0, dodgeCool: 0, safe: 0, hurt: 0,
  };
  G.shots = []; G.wells = []; G.clouds = []; G.ice.clear();
  spawnEnemies();
}

function spawnEnemies() {
  G.enemies = SPAWNS.map(([type, x, y]) => ({
    type, ...ENEMIES[type], max: ENEMIES[type].hp, x: px(x), y: px(y), home: { x: px(x), y: px(y) },
    angle: Math.PI / 2, state: 'idle', t: 0, awake: false,
    burn: 0, poison: 0, poisonT: 0, chill: 0, chillT: 0, frozen: 0, mark: 0, flash: 0, tick: 0,
  }));
}

// ---------- Tiles ----------

function tileAt(x, y) {
  const tx = Math.floor(x / TILE), ty = Math.floor(y / TILE);
  return inMap(tx, ty) ? G.map[at(tx, ty)] : T.TREE;
}

function blocked(x, y, overWater = false) {
  const tx = Math.floor(x / TILE), ty = Math.floor(y / TILE);
  if (!inMap(tx, ty)) return true;
  const i = at(tx, ty), t = G.map[i];
  if (t === T.WATER) return !overWater && !G.ice.has(i);
  return SOLID.has(t);
}

const circleBlocked = (x, y, r) =>
  blocked(x - r, y - r) || blocked(x + r, y - r) || blocked(x - r, y + r) || blocked(x + r, y + r);

function move(o, dx, dy) {
  const r = Math.min(o.r, 16) * 0.8;
  const steps = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dy)) / 10));
  for (let i = 0; i < steps; i++) {
    if (!circleBlocked(o.x + dx / steps, o.y, r)) o.x += dx / steps;
    if (!circleBlocked(o.x, o.y + dy / steps, r)) o.y += dy / steps;
  }
}

function canSee(a, b) {
  const d = dist(a, b), n = Math.ceil(d / 14);
  for (let i = 1; i < n; i++)
    if (blocked(a.x + (b.x - a.x) * i / n, a.y + (b.y - a.y) * i / n, true)) return false;
  return true;
}

function eachTile(x, y, r, fn) {
  for (let ty = Math.floor((y - r) / TILE); ty <= (y + r) / TILE; ty++)
    for (let tx = Math.floor((x - r) / TILE); tx <= (x + r) / TILE; tx++) {
      if (!inMap(tx, ty)) continue;
      const nx = clamp(x, px(tx), px(tx + 1)), ny = clamp(y, px(ty), px(ty + 1));
      if (Math.hypot(x - nx, y - ny) <= r) fn(tx, ty, at(tx, ty));
    }
}

// Changes a tile and every matching tile joined to it.
function flood(tx, ty, from, to, color) {
  if (!inMap(tx, ty) || G.map[at(tx, ty)] !== from) return;
  G.map[at(tx, ty)] = to;
  burst(px(tx + 0.5), px(ty + 0.5), color, 10);
  for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) flood(tx + x, ty + y, from, to, color);
}

// What an element does to the world itself. This is what turns a weapon into a key.
function touchTiles(x, y, r, element) {
  if (!element) return;
  eachTile(x, y, r, (tx, ty, i) => {
    const t = G.map[i];
    if (element === 'frost' && t === T.WATER) G.ice.set(i, ICE_TIME);
    if (element === 'ember' && t === T.VINES) {
      flood(tx, ty, T.VINES, T.FLOOR, '#ff8a3c');
      say('The vines burn away.');
      save();
    }
    if (element === 'storm' && t === T.PYLON) {
      G.map[i] = T.PYLON_ON;
      burst(px(tx + 0.5), px(ty + 0.5), '#ff8fc4', 24);
      if (G.map.includes(T.PYLON)) say('The pylon hums awake. Somewhere close, another stays silent.');
      else openGate();
      save();
    }
  });
}

function openGate() {
  G.map.forEach((t, i) => { if (t === T.DOOR) G.map[i] = T.FLOOR; });
  G.shake = 14;
  say('Both pylons blaze. The door does not open so much as stop being there.');
}

// ---------- Effects ----------

function say(text, time = 0) {
  G.message = text;
  G.messageTime = time || 2.2 + text.length * 0.045;
}
function burst(x, y, color, n = 8, speed = 130) {
  for (let i = 0; i < n && G.fx.length < 400; i++) {
    const a = Math.random() * 7, v = speed * (0.3 + Math.random());
    G.fx.push({ kind: 'dot', x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, t: 0, life: 0.3 + Math.random() * 0.35, color });
  }
}
const ring = (x, y, r, color, life = 0.4) => G.fx.push({ kind: 'ring', x, y, r, t: 0, life, color });
const zap = (a, b) => G.fx.push({ kind: 'zap', x: a.x, y: a.y, x2: b.x, y2: b.y, t: 0, life: 0.18, color: '#ffe45c' });
function number(e, n, color = '#fff') {
  G.texts.push({ x: e.x + (Math.random() - 0.5) * 16, y: e.y - e.r - 6, text: String(Math.round(n)), t: 0, color });
}

// ---------- Damage ----------

function hurtEnemy(e, amount, element, direct = true) {
  if (e.hp <= 0) return;
  if (element && e.weak === element) amount *= 1.5;
  if (e.mark > 0) amount *= 1.4;
  if (direct && e.frozen > 0) {
    amount *= 1.8;
    e.frozen = 0;
    burst(e.x, e.y, '#a5e6ff', 14);
  }
  e.hp -= amount;
  e.awake = true;
  if (direct) e.flash = 0.1;
  number(e, amount, element ? ELEMENTS[element].color : '#fff');
  if (e.type === 'dummy') { e.hp = e.max; return; }
  if (e.hp <= 0) {
    burst(e.x, e.y, e.type === 'guardian' ? '#b9ad94' : '#d6455a', 18);
    if (e.type === 'guardian') G.shake = 10;
    if (Math.random() < 0.45 || e.type === 'guardian') G.clouds.push({ kind: 'herb', x: e.x, y: e.y, r: 14, t: 40 });
  }
}

function applyElement(e, element) {
  if (!element || e.hp <= 0 || e.immune === element) return;
  if (element === 'ember') e.burn = 3;
  if (element === 'venom') { e.poison = Math.min(5, e.poison + 1); e.poisonT = 5; }
  if (element === 'frost' && e.frozen <= 0) {
    e.chill++; e.chillT = 4;
    if (e.chill >= 3) freeze(e);
  }
}

function freeze(e) {
  e.chill = 0;
  e.frozen = e.type === 'guardian' ? 1 : 2;
  if (e.type !== 'dummy') e.state = 'idle';
  ring(e.x, e.y, e.r + 14, '#a5e6ff');
}

function chain(from, amount) {
  G.enemies.filter(e => e !== from && e.hp > 0 && dist(e, from) < 140)
    .sort((a, b) => dist(a, from) - dist(b, from)).slice(0, 2)
    .forEach(e => { zap(from, e); hurtEnemy(e, amount, 'storm'); });
}

function weaponHit(e, amount) {
  const core = G.loadout.core;
  hurtEnemy(e, amount, core);
  applyElement(e, core);
  if (core === 'storm') chain(e, amount * 0.5);
}

function hurtPlayer(amount) {
  const p = G.player;
  if (p.safe > 0 || p.dodge > 0 || G.mode !== 'play') return;
  p.hp -= amount;
  p.safe = 0.5; p.hurt = 0.25;
  G.shake = Math.max(G.shake, 7);
  burst(p.x, p.y, '#d6455a', 8);
  if (p.hp <= 0) die();
}

function die() {
  const lost = G.satchel.map(id => PARTS[id].name);
  G.satchel = [];
  respawn();
  say(lost.length
    ? `You wake at camp with an empty satchel. The jungle has taken back: ${lost.join(', ')}.`
    : 'You wake at camp, sore and alive.', 5);
}

// ---------- Player ----------

const inCamp = o => Math.hypot(o.x - px(CAMP.x + 0.5), o.y - px(CAMP.y + 0.5)) < px(CAMP.r);

function updatePlayer(dt) {
  const p = G.player, s = G.stats;
  for (const k of ['cool', 'relicCool', 'swing', 'dodge', 'dodgeCool', 'safe', 'hurt']) p[k] = Math.max(0, p[k] - dt);
  p.angle = Math.atan2(input.aimY - p.y, input.aimX - p.x);

  let mx = input.mx, my = input.my;
  const len = Math.hypot(mx, my);
  if (len > 1) { mx /= len; my /= len; }
  if (input.dodge && p.dodgeCool <= 0) {
    const a = len > 0.1 ? Math.atan2(my, mx) : p.angle;
    p.dodge = 0.18; p.dodgeCool = 0.75; p.vx = Math.cos(a) * 520; p.vy = Math.sin(a) * 520;
    burst(p.x, p.y, '#dfe8cf', 6, 60);
  }
  if (p.dodge <= 0) { p.vx = mx * s.speed; p.vy = my * s.speed; }
  move(p, p.vx * dt, p.vy * dt);

  if (input.attack && p.cool <= 0) attack();
  if (input.relic && p.relicCool <= 0 && G.loadout.relic) useRelic();

  eachTile(p.x, p.y, 250, (x, y, i) => { G.explored[i] = 1; });
  updateInteraction(dt);
  input.dodge = input.relic = input.use = false;
}

function attack() {
  const p = G.player, s = G.stats, core = G.loadout.core;
  p.cool = s.interval;
  if (G.loadout.frame === 'caster') {
    G.shots.push({
      x: p.x + Math.cos(p.angle) * 16, y: p.y + Math.sin(p.angle) * 16,
      vx: Math.cos(p.angle) * 640, vy: Math.sin(p.angle) * 640,
      r: 5, left: s.reach, damage: s.damage, element: core, mine: true,
    });
    return;
  }
  p.swing = 0.18;
  for (const e of G.enemies) {
    if (e.hp <= 0 || dist(e, p) > s.reach + e.r) continue;
    if (angleGap(Math.atan2(e.y - p.y, e.x - p.x), p.angle) > 1.1 || !canSee(p, e)) continue;
    weaponHit(e, s.damage);
    if (e.type !== 'guardian' && e.type !== 'dummy') move(e, Math.cos(p.angle) * 14, Math.sin(p.angle) * 14);
  }
  for (const a of [-0.6, 0, 0.6]) for (const k of [0.5, 0.9])
    touchTiles(p.x + Math.cos(p.angle + a) * s.reach * k, p.y + Math.sin(p.angle + a) * s.reach * k, 12, core);
}

function useRelic() {
  const p = G.player, { relic, core } = G.loadout;
  p.relicCool = PARTS[relic].cooldown;
  const color = core ? ELEMENTS[core].color : PARTS[relic].color;

  if (relic === 'gravity') {
    const d = Math.min(260, Math.hypot(input.aimX - p.x, input.aimY - p.y));
    G.wells.push({ x: p.x + Math.cos(p.angle) * d, y: p.y + Math.sin(p.angle) * d, r: 150, t: 1.7, tick: 0, core, color });
  } else {
    const r = 270;
    ring(p.x, p.y, r, color, 0.7);
    for (const e of G.enemies) {
      if (e.hp <= 0 || dist(e, p) > r) continue;
      e.mark = 6;
      if (core) {
        hurtEnemy(e, 10, core);
        for (let i = 0; i < (core === 'venom' ? 3 : 2); i++) applyElement(e, core);
      }
    }
    touchTiles(p.x, p.y, r, core);
    let found = false;
    eachTile(p.x, p.y, r, (tx, ty, i) => {
      if (G.map[i] === T.ILLUSION) { flood(tx, ty, T.ILLUSION, T.GRASS, '#ff8fc4'); found = true; }
    });
    if (found) { say('The trees ripple like water, and then there are no trees.'); save(); }
  }

  const key = `${relic}+${core}`;
  if (core && !G.resonances.includes(key)) {
    G.resonances.push(key);
    say(`Resonance discovered: ${RESONANCES[key].name}. ${RESONANCES[key].text}`);
    save();
  }
}

function pickupsLeft() {
  return PICKUPS.filter(k => k.part === 'heart' ? !G.heart : !G.owned.includes(k.part) && !G.satchel.includes(k.part));
}

function updateInteraction(dt) {
  const p = G.player;
  const near = (o, r = 48) => Math.hypot(px(o.x) - p.x, px(o.y) - p.y) < r;

  if (inCamp(p)) {
    p.hp = Math.min(G.stats.health, p.hp + 35 * dt);
    if (G.satchel.length) {
      G.owned.push(...G.satchel);
      say(`Safe at camp: ${G.satchel.map(id => PARTS[id].name).join(', ')}. Fit new parts at the workbench.`);
      G.satchel = [];
      save();
    }
  }

  for (const k of pickupsLeft()) {
    if (!near(k, 30)) continue;
    burst(px(k.x), px(k.y), '#ff8fc4', 20);
    if (k.part === 'heart') {
      G.heart = true; G.stats.health += 25; p.hp = G.stats.health;
      say("Visitor's Heart. It beats once in your hand, then somewhere inside your chest. Maximum health up by 25.");
      save();
    } else {
      G.satchel.push(k.part);
      say(`Found: ${PARTS[k.part].name}. Carry it back to camp to keep it.`);
    }
  }

  const x0 = px(GATE_ROOM.x0), x1 = px(GATE_ROOM.x1 + 1), y1 = px(GATE_ROOM.y1 + 1);
  if (!G.finished && p.x > x0 && p.x < x1 && p.y < y1) {
    G.finished = true;
    say('The stairs go down, and the walls are warm. You have found the way into the temple. This is as far as the path goes for now.', 10);
    save();
  }

  G.prompt = '';
  const mural = MURALS.find(m => near(m));
  const bridged = G.map.includes(T.BRIDGE);
  if (near(BENCH, 62)) {
    G.prompt = 'Use workbench';
    if (input.use) openBench();
  } else if (!bridged && near(LOG, 60)) {
    G.prompt = 'Push the fallen trunk into the river';
    if (input.use) {
      for (const y of [30, 31]) for (let x = 34; x < 42; x++) if (G.map[at(x, y)] === T.WATER) G.map[at(x, y)] = T.BRIDGE;
      G.shake = 8;
      say('The trunk crashes across the river. You can cross here from now on.');
      save();
    }
  } else if (mural) {
    G.prompt = 'Study the carving';
    if (input.use) say(mural.text);
  }
}

function openBench() {
  G.mode = 'bench';
  G.player.hp = G.stats.health;
}

// Choosing null empties a slot. Frames can only be swapped.
function equip(slot, id) {
  if (id ? !G.owned.includes(id) || PARTS[id].slot !== slot : slot === 'frame') return;
  G.loadout[slot] = id;
  G.stats = weaponStats(G.loadout);
  G.stats.health += G.heart ? 25 : 0;
  G.player.hp = G.stats.health;
  G.player.relicCool = 0;
  save();
}

function closeBench() {
  G.mode = 'play';
  spawnEnemies(); // resting stirs the jungle again
}

// ---------- Enemies ----------

function updateEnemy(e, dt) {
  const p = G.player;
  for (const k of ['flash', 'mark', 'frozen', 'burn', 'poisonT', 'chillT']) e[k] = Math.max(0, e[k] - dt);
  if (!e.poisonT) e.poison = 0;
  if (!e.chillT) e.chill = 0;
  e.tick += dt;
  if (e.tick > 0.5) {
    e.tick = 0;
    if (e.burn > 0) { hurtEnemy(e, 4, 'ember', false); burst(e.x, e.y, '#ff8a3c', 3, 50); }
    if (e.poison > 0) hurtEnemy(e, e.poison * 1.4, 'venom', false);
  }
  if (e.hp <= 0 || e.frozen > 0 || e.type === 'dummy') return;

  const d = dist(e, p), homeD = dist(e, e.home);
  const slow = e.chill ? 0.6 : 1;
  if (e.awake ? homeD > LEASH || inCamp(p) : false) { e.awake = false; e.state = 'idle'; }
  if (!e.awake) {
    if (d < e.sight && !inCamp(p) && canSee(e, p)) e.awake = true;
    else if (homeD > 12) walk(e, Math.atan2(e.home.y - e.y, e.home.x - e.x), e.speed * 0.7 * dt);
    else e.hp = Math.min(e.max, e.hp + 10 * dt);
    return;
  }

  e.t -= dt;
  const toPlayer = Math.atan2(p.y - e.y, p.x - e.x);
  if (e.state === 'idle') { e.state = 'chase'; e.t = 0.3; }

  if (e.type === 'stalker') {
    if (e.state === 'chase') {
      walk(e, toPlayer, e.speed * slow * dt);
      if (d < 115 && e.t <= 0 && canSee(e, p)) { e.state = 'windup'; e.t = 0.42; }
    } else if (e.state === 'windup') {
      e.angle = toPlayer;
      if (e.t <= 0) { e.state = 'lunge'; e.t = 0.28; }
    } else if (e.state === 'lunge') {
      move(e, Math.cos(e.angle) * 460 * slow * dt, Math.sin(e.angle) * 460 * slow * dt);
      if (d < e.r + p.r + 4) hurtPlayer(e.damage);
      if (e.t <= 0) { e.state = 'rest'; e.t = 0.65; }
    } else if (e.t <= 0) { e.state = 'chase'; e.t = 0.5; }
  }

  if (e.type === 'spitter') {
    if (e.state === 'chase') {
      const see = canSee(e, p);
      if (d < 150) walk(e, toPlayer + Math.PI, e.speed * slow * dt);
      else if (d > 260 || !see) walk(e, toPlayer, e.speed * slow * dt);
      e.angle = toPlayer;
      if (d < 340 && e.t <= 0 && see) { e.state = 'windup'; e.t = 0.55; }
    } else if (e.t <= 0) {
      G.shots.push({ x: e.x, y: e.y, vx: Math.cos(toPlayer) * 230, vy: Math.sin(toPlayer) * 230, r: 7, left: 440, damage: e.damage });
      e.state = 'chase'; e.t = 1.3;
    }
  }

  if (e.type === 'guardian') {
    if (e.state === 'chase') {
      walk(e, toPlayer, e.speed * slow * dt);
      if (d < 85 && e.t <= 0) { e.state = 'windup'; e.t = 0.85; }
    } else if (e.state === 'windup' && e.t <= 0) {
      ring(e.x, e.y, 105, '#e8dcc0');
      G.shake = 8;
      if (d < 105 + p.r) hurtPlayer(e.damage);
      e.state = 'rest'; e.t = 0.9;
    } else if (e.t <= 0) { e.state = 'chase'; e.t = 0.4; }
  }

  for (const o of G.enemies) {
    if (o === e || o.hp <= 0) continue;
    const gap = dist(e, o), want = e.r + o.r;
    if (gap < want && gap > 0) move(e, (e.x - o.x) / gap * 40 * dt, (e.y - o.y) / gap * 40 * dt);
  }
}

// Steps toward an angle, sliding around obstacles when the direct way is shut.
function walk(e, angle, step) {
  e.angle = angle;
  const x = e.x, y = e.y;
  for (const turn of [0, 0.7, -0.7, 1.4, -1.4]) {
    move(e, Math.cos(angle + turn) * step, Math.sin(angle + turn) * step);
    if (Math.hypot(e.x - x, e.y - y) > step * 0.6) return;
  }
}

// ---------- Projectiles, wells, clouds ----------

function updateShots(dt) {
  for (const s of G.shots) {
    const step = Math.hypot(s.vx, s.vy) * dt, n = Math.ceil(step / 10);
    for (let i = 0; i < n && s.left > 0; i++) {
      s.x += s.vx * dt / n; s.y += s.vy * dt / n; s.left -= step / n;
      if (s.mine) {
        touchTiles(s.x, s.y, 14, s.element);
        const e = G.enemies.find(e => e.hp > 0 && dist(e, s) < e.r + s.r + 2);
        if (e) { weaponHit(e, s.damage); s.left = 0; }
      } else if (dist(s, G.player) < s.r + G.player.r && G.player.dodge <= 0) {
        hurtPlayer(s.damage); s.left = 0;
      }
      if (blocked(s.x, s.y, true)) s.left = 0;
    }
    if (s.left <= 0) burst(s.x, s.y, s.mine ? (s.element ? ELEMENTS[s.element].color : '#ffe9c0') : '#8fd36b', 5, 70);
  }
  G.shots = G.shots.filter(s => s.left > 0);
}

function updateWells(dt) {
  for (const w of G.wells) {
    w.t -= dt; w.tick -= dt;
    const inside = G.enemies.filter(e => e.hp > 0 && dist(e, w) < w.r);
    for (const e of inside) {
      const d = dist(e, w), pull = Math.min(d, (e.type === 'guardian' ? 60 : e.type === 'dummy' ? 0 : 210) * dt);
      if (d > 4) move(e, (w.x - e.x) / d * pull, (w.y - e.y) / d * pull);
    }
    if (w.tick <= 0) {
      w.tick = w.core === 'storm' ? 0.2 : 0.4;
      for (const e of inside) {
        hurtEnemy(e, 5, w.core, false);
        applyElement(e, w.core);
        if (w.core === 'storm') zap(w, e);
      }
      touchTiles(w.x, w.y, 60, w.core);
    }
    if (w.t > 0) continue;
    if (w.core === 'ember') {
      G.shake = 10; ring(w.x, w.y, w.r, '#ff8a3c'); burst(w.x, w.y, '#ff8a3c', 40, 260);
      inside.forEach(e => hurtEnemy(e, 38, 'ember'));
      touchTiles(w.x, w.y, w.r, 'ember');
    }
    if (w.core === 'frost') { inside.forEach(freeze); touchTiles(w.x, w.y, w.r, 'frost'); ring(w.x, w.y, w.r, '#a5e6ff'); }
    if (w.core === 'venom') G.clouds.push({ kind: 'poison', x: w.x, y: w.y, r: 95, t: 5, tick: 0 });
  }
  G.wells = G.wells.filter(w => w.t > 0);
}

function updateClouds(dt) {
  for (const c of G.clouds) {
    c.t -= dt;
    if (c.kind === 'herb') {
      if (dist(c, G.player) < 30 && G.player.hp < G.stats.health) {
        G.player.hp = Math.min(G.stats.health, G.player.hp + 25);
        c.t = 0;
        burst(c.x, c.y, '#8fe08a', 10);
      }
    } else if ((c.tick -= dt) <= 0) {
      c.tick = 0.6;
      G.enemies.filter(e => e.hp > 0 && dist(e, c) < c.r + e.r).forEach(e => applyElement(e, 'venom'));
    }
  }
  G.clouds = G.clouds.filter(c => c.t > 0);
}

function updateIce(dt) {
  for (const [i, t] of G.ice) {
    // Ice never gives way under someone standing on it.
    const x = px(i % MAP_W), y = px(Math.floor(i / MAP_W));
    const held = o => o.hp > 0 && o.x > x - 18 && o.x < x + TILE + 18 && o.y > y - 18 && o.y < y + TILE + 18;
    if (t - dt > 0) G.ice.set(i, t - dt);
    else if (held(G.player) || G.enemies.some(held)) G.ice.set(i, 0.3);
    else G.ice.delete(i);
  }
}

// ---------- Step ----------

function update(dt) {
  G.time += dt;
  G.messageTime = Math.max(0, G.messageTime - dt);
  G.shake = Math.max(0, G.shake - 30 * dt);
  if (G.mode !== 'play') return;
  updatePlayer(dt);
  G.enemies.forEach(e => updateEnemy(e, dt));
  G.enemies = G.enemies.filter(e => e.hp > 0);
  updateShots(dt); updateWells(dt); updateClouds(dt); updateIce(dt);
  for (const f of G.fx) { f.t += dt; if (f.kind === 'dot') { f.x += f.vx * dt; f.y += f.vy * dt; f.vx *= 0.93; f.vy *= 0.93; } }
  for (const t of G.texts) { t.t += dt; t.y -= 34 * dt; }
  G.fx = G.fx.filter(f => f.t < f.life);
  G.texts = G.texts.filter(t => t.t < 0.7);
}
