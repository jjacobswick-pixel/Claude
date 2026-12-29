// Draws the game state. Nothing here changes the rules.

const canvas = document.getElementById('view');
const ctx = canvas.getContext('2d');
const view = { w: 0, h: 0, scale: 1, dpr: 1, x: 0, y: 0 };
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

function resize() {
  const w = innerWidth, h = innerHeight;
  view.dpr = Math.min(2, devicePixelRatio || 1);
  canvas.width = w * view.dpr; canvas.height = h * view.dpr;
  view.scale = clamp(Math.sqrt(w * h / (1000 * 620)), 0.65, 2.2);
  view.w = w / view.scale; view.h = h / view.scale;
}
addEventListener('resize', resize);
resize();

// Art style: 80s sword-and-sorcery cartoon. Loud colours, violet shadows, heavy ink outlines.
// While `ink` is on, every solid #rrggbb shape gets an outline, like a painted animation cel.
const INK = '#170b26';
let ink = false;
function paint(fill) {
  if (ink && fill.length === 7) { ctx.strokeStyle = INK; ctx.lineWidth = 4; ctx.lineJoin = 'round'; ctx.stroke(); }
  ctx.fillStyle = fill; ctx.fill();
}
function circle(x, y, r, fill) { ctx.beginPath(); ctx.arc(x, y, Math.max(0, r), 0, 7); paint(fill); }
function shape(points, fill) { ctx.beginPath(); points.forEach(([x, y]) => ctx.lineTo(x, y)); ctx.closePath(); paint(fill); }
function oval(x, y, rx, ry, fill) { ctx.beginPath(); ctx.ellipse(x, y, rx, ry, 0, 0, 7); paint(fill); }
function box(x, y, w, h, fill) { ctx.beginPath(); ctx.rect(x, y, w, h); paint(fill); }
function inked(draw) { ink = true; draw(); ink = false; }

const isGround = t => t === T.GRASS || t === T.TREE || t === T.ILLUSION;

function drawGround(tx, ty) {
  const i = at(tx, ty), t = G.map[i], x = px(tx), y = px(ty), n = noise(tx, ty);
  if (isGround(t)) {
    ctx.fillStyle = ['#2f9150', '#339856', '#2b8a4b'][Math.floor(n * 3)];
    ctx.fillRect(x, y, TILE + 1, TILE + 1);
    if (t === T.GRASS && n > 0.55) {
      const gx = x + noise(tx, ty, 1) * 26 + 6, gy = y + noise(tx, ty, 2) * 22 + 12;
      ctx.strokeStyle = '#6cc75a'; ctx.lineWidth = 2; ctx.beginPath();
      for (const k of [-4, 0, 4]) { ctx.moveTo(gx + k / 2, gy); ctx.lineTo(gx + k * 1.4, gy - 8); }
      ctx.stroke();
      if (n > 0.93) { circle(gx + 8, gy - 4, 3.5, '#e8a34e'); circle(gx + 8, gy - 4, 1.4, '#7a3b1c'); }
    }
  } else if (t === T.WATER || t === T.BRIDGE) {
    ctx.fillStyle = '#1277a8'; ctx.fillRect(x, y, TILE + 1, TILE + 1);
    const wave = calm ? 0 : Math.sin(G.time * 1.6 + tx * 2 + ty) * 4;
    ctx.strokeStyle = '#5cc4e0'; ctx.lineWidth = 2; ctx.beginPath();
    ctx.moveTo(x + 8 + wave, y + 12 + n * 14); ctx.lineTo(x + 24 + wave, y + 12 + n * 14); ctx.stroke();
    if (G.ice.has(i)) {
      ctx.globalAlpha = clamp(G.ice.get(i) / 2.5, 0.35, 1);
      ctx.fillStyle = '#bfeaf5'; ctx.fillRect(x, y, TILE + 1, TILE + 1);
      ctx.strokeStyle = '#fff'; ctx.beginPath();
      ctx.moveTo(x + 6, y + 30 * n + 4); ctx.lineTo(x + 20, y + 18); ctx.lineTo(x + 34, y + 30 - 20 * n); ctx.stroke();
      ctx.globalAlpha = 1;
    }
    if (t === T.BRIDGE) {
      ctx.fillStyle = '#6d4a2f'; ctx.fillRect(x, y + 2, TILE + 1, TILE - 4);
      ctx.fillStyle = '#87603d'; ctx.fillRect(x, y + 6, TILE + 1, 9);
      ctx.fillStyle = '#4c321f'; ctx.fillRect(x + n * 20, y + 24, 14, 2);
    }
  } else {
    ctx.fillStyle = n > 0.5 ? '#c98d5c' : '#c08355'; ctx.fillRect(x, y, TILE + 1, TILE + 1);
    ctx.fillStyle = '#8a5150'; ctx.fillRect(x, y + TILE - 2, TILE, 2); ctx.fillRect(x + TILE - 2, y, 2, TILE);
    if (n > 0.8) circle(x + 12, y + 14, 7, '#4fa04e');
  }
}

function drawTall(tx, ty) {
  const t = G.map[at(tx, ty)], x = px(tx), y = px(ty), n = noise(tx, ty, 3);
  if (t === T.TREE || t === T.ILLUSION) {
    // An illusion never sways, which is the clue the mural gives.
    const sway = calm || t === T.ILLUSION ? 0 : Math.sin(G.time * 0.9 + tx * 1.3 + ty) * 1.8;
    const cx = x + 20 + sway + (noise(tx, ty, 4) - 0.5) * 8, cy = y + 16;
    circle(x + 23, y + 27, 24, '#2a1748');
    circle(cx, cy, 21 + n * 4, n > 0.5 ? '#0f6b52' : '#13754f');
    circle(cx - 5, cy - 6, 13 + n * 3, n > 0.5 ? '#1f9a5c' : '#2aa557');
    if (n > 0.72) shape([[cx, cy - 16], [cx + 5, cy - 2], [cx, cy + 6], [cx - 5, cy - 2]], '#8adf5e');
  } else if (t === T.WALL) {
    ctx.fillStyle = '#4a2350'; ctx.fillRect(x, y, TILE + 1, TILE + 1);
    ctx.fillStyle = '#e0a063'; ctx.fillRect(x, y - 10, TILE + 1, 34);
    ctx.fillStyle = '#ffd08a'; ctx.fillRect(x, y - 10, TILE + 1, 5);
    ctx.fillStyle = '#170b26'; ctx.fillRect(x, y + 22, TILE + 1, 3);
    if (n > 0.6) glyph(x + 20, y + 8, Math.floor(n * 40) % 4, '#8a3f5c');
    else if (n < 0.25) circle(x + 10, y - 2, 9, '#4fb04e');
  } else if (t === T.VINES) {
    ctx.lineWidth = 7; ctx.lineCap = 'round';
    for (let k = 0; k < 4; k++) {
      ctx.strokeStyle = k % 2 ? '#6f8a2f' : '#546f26'; ctx.beginPath();
      ctx.moveTo(x + k * 12, y - 8); ctx.quadraticCurveTo(x + 40 - k * 14, y + 18, x + 6 + k * 10, y + 44); ctx.stroke();
    }
    ctx.lineCap = 'butt';
  } else if (t === T.DOOR) {
    ctx.fillStyle = '#2b2338'; ctx.fillRect(x, y - 12, TILE + 1, 52);
    ctx.fillStyle = '#453a59'; ctx.fillRect(x, y - 12, TILE + 1, 6);
    glyph(x + 20, y + 14, tx % 4, '#ff8fc4');
  } else if (t === T.PYLON || t === T.PYLON_ON) {
    const on = t === T.PYLON_ON;
    oval(x + 22, y + 34, 20, 9, '#0005');
    shape([[x + 6, y + 36], [x + 13, y - 34], [x + 27, y - 34], [x + 34, y + 36]], '#2b2338');
    shape([[x + 6, y + 36], [x + 13, y - 34], [x + 18, y - 34], [x + 16, y + 36]], '#4a3e60');
    if (on) circle(x + 20, y - 40, 18, '#ff8fc455');
    circle(x + 20, y - 40, 8, on ? '#ffd3e8' : '#55496b');
    glyph(x + 21, y + 4, 1, on ? '#ff8fc4' : '#6a5c85');
  }
}

// Alien writing: four symbols that the later glyph puzzles can build on.
function glyph(x, y, kind, color) {
  ctx.strokeStyle = color; ctx.lineWidth = 2.2; ctx.beginPath();
  if (kind === 0) { ctx.arc(x, y, 7, 0, 7); ctx.moveTo(x, y - 7); ctx.lineTo(x, y + 7); }
  if (kind === 1) { ctx.moveTo(x - 7, y + 6); ctx.lineTo(x, y - 7); ctx.lineTo(x + 7, y + 6); ctx.moveTo(x + 2, y + 3); ctx.arc(x, y + 3, 2, 0, 7); }
  if (kind === 2) { ctx.arc(x, y, 7, 0.6, 5); ctx.moveTo(x + 2, y); ctx.arc(x, y, 2, 0, 7); }
  if (kind === 3) { ctx.moveTo(x - 7, y - 5); ctx.lineTo(x + 7, y - 5); ctx.moveTo(x - 7, y + 5); ctx.lineTo(x + 7, y + 5); ctx.moveTo(x, y - 5); ctx.lineTo(x, y + 5); }
  ctx.stroke();
}

function drawProps() {
  // Camp
  const cx = px(CAMP.x + 0.5), cy = px(CAMP.y + 0.5), f = calm ? 0 : Math.sin(G.time * 11) * 2;
  circle(cx, cy, 92, '#ffb45a14'); circle(cx, cy, 54, '#ffb45a22');
  oval(cx, cy + 6, 20, 9, '#3a2c20');
  shape([[cx - 10, cy + 5], [cx - 3 + f, cy - 20], [cx + 2, cy - 8], [cx + 6 - f, cy - 15], [cx + 10, cy + 5]], '#ff9a3c');
  shape([[cx - 5, cy + 5], [cx, cy - 9 + f], [cx + 5, cy + 5]], '#ffe08a');
  const tx = px(6), ty = px(38.7);
  shape([[tx - 40, ty + 24], [tx, ty - 34], [tx + 40, ty + 24]], '#c9b98f');
  shape([[tx, ty - 34], [tx + 40, ty + 24], [tx + 12, ty + 24]], '#9c8d68');
  shape([[tx - 8, ty + 24], [tx, ty - 10], [tx + 10, ty + 24]], '#3a3226');

  const bx = px(BENCH.x), by = px(BENCH.y);
  oval(bx, by + 18, 38, 10, '#0004');
  ctx.fillStyle = '#5b3d27'; ctx.fillRect(bx - 32, by, 6, 20); ctx.fillRect(bx + 26, by, 6, 20);
  ctx.fillStyle = '#8a5f3c'; ctx.fillRect(bx - 36, by - 14, 72, 18);
  ctx.fillStyle = '#6d4a2f'; ctx.fillRect(bx - 36, by + 1, 72, 5);
  shape([[bx - 24, by - 6], [bx - 2, by - 12], [bx + 2, by - 8]], '#5c5470');
  shape([[bx + 18, by - 20], [bx + 24, by - 12], [bx + 18, by - 4], [bx + 12, by - 12]], '#ff8fc4');

  if (!G.map.includes(T.BRIDGE)) {
    const lx = px(LOG.x), ly = px(LOG.y);
    ctx.save(); ctx.translate(lx, ly); ctx.rotate(-1.2);
    box(-44, -13, 88, 28, '#5b3d27');
    ctx.fillStyle = '#87603d'; ctx.fillRect(-44, -9, 88, 9);
    oval(44, 1, 7, 14, '#c9a36a'); ctx.restore();
  }

  for (const m of MURALS) {
    const x = px(m.x), y = px(m.y);
    oval(x + 3, y + 16, 21, 8, '#0004');
    shape([[x - 16, y + 16], [x - 14, y - 20], [x - 6, y - 28], [x + 10, y - 26], [x + 16, y - 16], [x + 17, y + 16]], '#e0a063');
    shape([[x + 8, y + 16], [x + 7, y - 26], [x + 10, y - 26], [x + 16, y - 16], [x + 17, y + 16]], '#a3595a');
    glyph(x - 3, y - 7, Math.floor(m.x + m.y) % 4, '#ff8fc4');
  }

  for (const k of pickupsLeft()) {
    const x = px(k.x), y = px(k.y), bob = calm ? 0 : Math.sin(G.time * 2.4 + k.x) * 4;
    const c = k.part === 'heart' ? '#ff5d8f' : PARTS[k.part].color;
    oval(x, y + 14, 20, 8, '#7f7560'); oval(x, y + 11, 20, 8, '#a3977a');
    circle(x, y - 10 + bob, 24, c + '33');
    shape([[x, y - 26 + bob], [x + 10, y - 10 + bob], [x, y + 6 + bob], [x - 10, y - 10 + bob]], c);
    shape([[x, y - 26 + bob], [x, y + 6 + bob], [x - 10, y - 10 + bob]], '#fff5');
  }

  // Stairs inside the gate
  for (let i = 0; i < 5; i++) {
    ctx.fillStyle = ['#6b6076', '#594e66', '#463c53', '#33293f', '#20182b'][i];
    ctx.fillRect(px(49) + i * 6, px(3) + 8 + i * 9, 120 - i * 12, 10);
  }
}

function drawPlayer() {
  const p = G.player, { frame, core, relic } = G.loadout;
  const steel = core ? ELEMENTS[core].color : frame === 'blade' ? '#6b6283' : '#ffe9c0';
  oval(p.x, p.y + 17, 17, 6, '#0005');
  if (p.safe > 0 && Math.floor(G.time * 16) % 2) ctx.globalAlpha = 0.5;
  const step = Math.hypot(p.vx, p.vy) > 10 ? Math.sin(G.time * 14) * 3 : 0;
  const skin = p.hurt > 0 ? '#ffffff' : '#d98a4e', lit = p.hurt > 0 ? '#ffffff' : '#f5b173';
  const x = p.x, y = p.y, side = Math.cos(p.angle) < 0 ? -1 : 1, back = Math.sin(p.angle) < -0.4;

  const weapon = () => {
    ctx.save(); ctx.translate(x, y - 4);
    if (frame === 'blade') {
      const swing = p.swing > 0 ? (p.swing / 0.18 - 0.5) * -2.2 : 0.7;
      ctx.rotate(p.angle + swing);
      box(12, -2, 9, 4, '#8a4b2a'); box(20, -8, 4, 16, '#ffc23d');
      shape([[24, -6], [48, -6], [58, 0], [48, 6], [24, 6]], '#4a3a78');
      ink = false; shape([[25, -5], [48, -5], [56, 0], [25, 0]], steel); ink = true;
    } else {
      ctx.rotate(p.angle);
      box(8, -4, 28, 8, '#8a4b2a'); box(26, -6, 10, 12, '#ffc23d'); circle(36, 0, 4, steel);
    }
    circle(13, 0, 4.5, skin);
    ctx.restore();
  };
  inked(() => {
    if (back) weapon();
    // Boots, trunks, a chest like a barrel, one alien gauntlet and a red mane
    oval(x - 6, y + 13 + step, 5, 7, '#7a3a2a'); oval(x + 6, y + 13 - step, 5, 7, '#7a3a2a');
    shape([[x - 9, y + 2], [x + 9, y + 2], [x + 8, y + 11], [x, y + 13], [x - 8, y + 11]], '#5a3a8a');
    circle(x - 15, y - 8, 6.5, skin); circle(x + 15, y - 8, 6.5, skin);
    circle(x - 16 * side, y + 1, 5, '#18b8a8');
    shape([[x - 15, y - 13], [x + 15, y - 13], [x + 9, y + 3], [x - 9, y + 3]], skin);
    box(x - 9, y + 1, 18, 3.5, '#ffc23d');
    circle(x, y - 20, 10, '#c22a2a');
    if (!back) {
      circle(x + 2 * side, y - 19, 6.5, lit);
      ink = false;
      oval(x - 5, y - 8, 5, 3.5, lit); oval(x + 5, y - 8, 5, 3.5, lit);
      ctx.fillStyle = '#a85a34'; ctx.fillRect(x - 0.7, y - 11, 1.4, 11); ctx.fillRect(x - 6, y - 3, 12, 1.2);
      circle(x, y + 2.6, 2.4, '#ff5da8');
      circle(x - 1 + 3 * side, y - 19, 1.2, INK); circle(x + 3 + 3 * side - 2, y - 19, 1.2, INK);
      ctx.fillStyle = '#c22a2a'; ctx.fillRect(x - 7, y - 27, 14, 4);
      ink = true;
    } else shape([[x - 9, y - 20], [x + 9, y - 20], [x + 6, y - 5], [x, y - 1], [x - 6, y - 5]], '#c22a2a');
    if (!back) weapon();
  });
  ctx.globalAlpha = 1;
  if (p.swing > 0) {
    ctx.strokeStyle = steel; ctx.globalAlpha = p.swing / 0.18 * 0.6; ctx.lineWidth = 12;
    ctx.beginPath(); ctx.arc(p.x, p.y, G.stats.reach - 10, p.angle - 1.1, p.angle + 1.1); ctx.stroke(); ctx.globalAlpha = 1;
  }
  if (relic) {
    const a = G.time * 1.8;
    circle(p.x + Math.cos(a) * 22, p.y - 8 + Math.sin(a) * 9, 3.5, p.relicCool > 0 ? '#6b6283' : PARTS[relic].color);
  }
}

function drawEnemy(e) {
  const { x, y, r } = e, lit = e.flash > 0, wind = e.state === 'windup';
  const c = v => lit ? '#ffffff' : e.frozen > 0 ? '#bfeaf5' : v;
  if (wind && e.type === 'guardian') {
    circle(x, y, 105, '#d6455a22'); circle(x, y, 105 * (1 - e.t / 0.85), '#d6455a33');
  }
  oval(x, y + r * 0.7, r * 1.1, r * 0.45, '#0005');
  ctx.save(); ctx.translate(x, y); ink = true;
  if (e.type === 'dummy') {
    box(-3, 0, 6, 20, '#6d4a2f'); box(-18, -8, 36, 5, '#6d4a2f');
    oval(0, -4, 11, 15, c('#d3b56e')); circle(0, -22, 8, c('#e0c684')); circle(0, -4, 4, '#c4553b');
  } else if (e.type === 'stalker') {
    ctx.rotate(e.angle);
    if (wind) ctx.scale(0.82, 1.15);
    const run = Math.sin(G.time * 16) * 3;
    ctx.strokeStyle = c('#6e1240'); ctx.lineWidth = 4;
    ctx.beginPath(); ctx.moveTo(-16, 0); ctx.quadraticCurveTo(-26, run * 2, -34, run); ctx.stroke();
    for (const [lx, ly] of [[-9, -9], [-9, 9], [9, -9], [9, 9]]) oval(lx + (ly > 0 ? run : -run), ly, 5, 3, c('#6e1240'));
    oval(0, 0, 19, 9, c('#d42a55')); oval(-3, -3, 12, 4, c('#ff6a5c'));
    circle(18, 0, 8, c('#d42a55'));
    shape([[13, -7], [19, -12], [20, -5]], c('#d42a55')); shape([[13, 7], [19, 12], [20, 5]], c('#d42a55'));
    circle(21, -3.5, 2, wind ? '#ffffff' : '#ffe45c'); circle(21, 3.5, 2, wind ? '#ffffff' : '#ffe45c');
  } else if (e.type === 'spitter') {
    for (let k = 0; k < 6; k++) { ctx.save(); ctx.rotate(k * 1.05 + 0.3); oval(15, 0, 9, 5, c(k % 2 ? '#1f9a7c' : '#4fd06a')); ctx.restore(); }
    circle(0, -3, wind ? 15 : 12, c('#8a35c9')); circle(-3, -6, 6, c('#c470ff'));
    ctx.rotate(e.angle); circle(7, 0, wind ? 7 : 5, '#3a1023'); circle(8, 0, 2, '#b9ee55');
  } else {
    // Skull-faced stone giant
    const lift = wind ? -16 : 0;
    box(-17, 8, 13, 18, c('#6a4a9a')); box(4, 8, 13, 18, c('#6a4a9a'));
    shape([[-28, -22], [28, -22], [18, 12], [-18, 12]], c('#9a78d0'));
    box(-40, -18 + lift, 14, 32, c('#8260b8')); box(26, -18 + lift, 14, 32, c('#8260b8'));
    circle(-29, -19, 10, c('#ffc23d')); circle(29, -19, 10, c('#ffc23d'));
    circle(0, -36, 14, c('#f3e3c0')); box(-8, -27, 16, 9, c('#f3e3c0'));
    ink = false;
    circle(-6, -36, 4.5, INK); circle(6, -36, 4.5, INK); circle(-6, -36, 2, '#ff5da8'); circle(6, -36, 2, '#ff5da8');
    shape([[0, -32], [3, -27], [-3, -27]], INK);
    ctx.fillStyle = INK; for (const k of [-5, -1, 3]) ctx.fillRect(k, -23, 1.8, 5);
    glyph(0, -4, 2, '#ff8fc4');
  }
  ink = false; ctx.restore();

  if (e.mark > 0) { ctx.strokeStyle = '#ff8fc4'; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(x, y, r + 10, 0, 7); ctx.stroke(); }
  for (let i = 0; i < e.poison; i++) circle(x - 12 + i * 6, y + r + 12, 2.5, '#b9ee55');
  for (let i = 0; i < e.chill; i++) circle(x - 3 + i * 6, y + r + 12, 2.5, '#a5e6ff');
  if (e.hp < e.max && e.type !== 'dummy') {
    const w = r * 2.4, top = y - (e.type === 'guardian' ? 62 : r + 16);
    ctx.fillStyle = '#0009'; ctx.fillRect(x - w / 2, top, w, 5);
    ctx.fillStyle = '#d6455a'; ctx.fillRect(x - w / 2, top, w * e.hp / e.max, 5);
  }
}

function drawEffects() {
  for (const w of G.wells) {
    const spin = G.time * 6;
    circle(w.x, w.y, w.r, w.color + '1c'); circle(w.x, w.y, 17, '#160f22');
    ctx.strokeStyle = w.color; ctx.lineWidth = 3;
    for (let k = 0; k < 4; k++) { ctx.beginPath(); ctx.arc(w.x, w.y, 24 + k * 30, spin + k * 1.7, spin + k * 1.7 + 1.9); ctx.stroke(); }
  }
  for (const s of G.shots) {
    const a = Math.atan2(s.vy, s.vx), c = s.mine ? (s.element ? ELEMENTS[s.element].color : '#ffe9c0') : '#b7e86a';
    if (s.mine) {
      ctx.strokeStyle = c; ctx.lineWidth = 4; ctx.beginPath();
      ctx.moveTo(s.x, s.y); ctx.lineTo(s.x - Math.cos(a) * 18, s.y - Math.sin(a) * 18); ctx.stroke();
    } else { circle(s.x, s.y, s.r + 4, c + '44'); circle(s.x, s.y, s.r, c); }
  }
  for (const f of G.fx) {
    const k = 1 - f.t / f.life;
    ctx.globalAlpha = k; ctx.strokeStyle = f.color;
    if (f.kind === 'dot') circle(f.x, f.y, 1 + 3 * k, f.color);
    if (f.kind === 'ring') { ctx.lineWidth = 5 * k + 1; ctx.beginPath(); ctx.arc(f.x, f.y, f.r * (1 - k * k), 0, 7); ctx.stroke(); }
    if (f.kind === 'zap') {
      ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(f.x, f.y);
      for (let i = 1; i < 5; i++) ctx.lineTo(f.x + (f.x2 - f.x) * i / 5 + (Math.random() - 0.5) * 18, f.y + (f.y2 - f.y) * i / 5 + (Math.random() - 0.5) * 18);
      ctx.lineTo(f.x2, f.y2); ctx.stroke();
    }
    ctx.globalAlpha = 1;
  }
  ctx.font = '700 16px "Alegreya Sans", sans-serif'; ctx.textAlign = 'center';
  for (const t of G.texts) { ctx.globalAlpha = 1 - t.t / 0.7; ctx.fillStyle = '#0008'; ctx.fillText(t.text, t.x + 1, t.y + 1); ctx.fillStyle = t.color; ctx.fillText(t.text, t.x, t.y); }
  ctx.globalAlpha = 1;
}

function render() {
  // The title screen looks at the temple gate; play follows the explorer.
  const title = G.mode === 'title';
  const fx = title ? px(50.5) - (innerWidth > 640 ? view.w * 0.2 : 0) : G.player.x, fy = title ? px(9.5) : G.player.y;
  view.x = clamp(fx - view.w / 2, 0, px(MAP_W) - view.w); view.y = clamp(fy - view.h / 2, 0, px(MAP_H) - view.h);
  const k = view.scale * view.dpr, shake = calm ? 0 : G.shake;
  ctx.setTransform(k, 0, 0, k, 0, 0);
  ctx.fillStyle = '#2a1748'; ctx.fillRect(0, 0, view.w, view.h);
  ctx.translate(-view.x + (Math.random() - 0.5) * shake, -view.y + (Math.random() - 0.5) * shake);

  const x0 = Math.max(0, Math.floor(view.x / TILE) - 1), x1 = Math.min(MAP_W - 1, Math.ceil((view.x + view.w) / TILE) + 1);
  const y0 = Math.max(0, Math.floor(view.y / TILE) - 1), y1 = Math.min(MAP_H - 1, Math.ceil((view.y + view.h) / TILE) + 2);
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) drawGround(x, y);
  inked(drawProps);
  for (const c of G.clouds) {
    if (c.kind === 'poison') { circle(c.x, c.y, c.r, '#b9ee5533'); circle(c.x + Math.sin(G.time * 2) * 14, c.y - 10, c.r * 0.6, '#b9ee5533'); }
    else { circle(c.x, c.y, 12, '#8fe08a33'); for (const a of [0, 2.1, 4.2]) oval(c.x + Math.cos(a) * 5, c.y + Math.sin(a) * 5, 5, 4, '#8fe08a'); circle(c.x, c.y, 3, '#fff'); }
  }
  const actors = G.enemies.map(e => [e.y, () => drawEnemy(e)]);
  if (!title) actors.push([G.player.y, drawPlayer]);
  actors.sort((a, b) => a[0] - b[0]);
  let next = 0;
  for (let y = y0; y <= y1; y++) {
    while (next < actors.length && actors[next][0] < px(y) + 18) actors[next++][1]();
    for (let x = x0; x <= x1; x++) drawTall(x, y);
  }
  while (next < actors.length) actors[next++][1]();
  drawEffects();

  ctx.setTransform(k, 0, 0, k, 0, 0);
  const g = ctx.createRadialGradient(view.w / 2, view.h / 2, Math.min(view.w, view.h) * 0.35, view.w / 2, view.h / 2, Math.hypot(view.w, view.h) * 0.55);
  g.addColorStop(0, '#2a104800'); g.addColorStop(1, '#1d0a3a99');
  ctx.fillStyle = g; ctx.fillRect(0, 0, view.w, view.h);
}

const mini = document.getElementById('minimap');
mini.width = MAP_W; mini.height = MAP_H;
const miniCtx = mini.getContext('2d');
const MINI = ['#4fbf60', '#14563f', '#2a9fd0', '#ffd08a', '#a0b84a', '#ff8fc4', '#14563f', '#87603d', '#9a8f74', '#8a7bb0', '#ff8fc4'];
function renderMinimap() {
  miniCtx.clearRect(0, 0, MAP_W, MAP_H);
  G.map.forEach((t, i) => {
    if (G.explored[i]) { miniCtx.fillStyle = MINI[t]; miniCtx.fillRect(i % MAP_W, Math.floor(i / MAP_W), 1, 1); }
  });
  miniCtx.fillStyle = '#ffb45a'; miniCtx.fillRect(CAMP.x, CAMP.y, 2, 2);
  miniCtx.fillStyle = '#fff'; miniCtx.fillRect(Math.floor(G.player.x / TILE) - 1, Math.floor(G.player.y / TILE) - 1, 3, 3);
}
