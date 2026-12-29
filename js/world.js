// The handmade jungle: tiles, places, pickups, murals and enemy spawns.

const TILE = 40;
const MAP_W = 64;
const MAP_H = 46;

const T = {
  GRASS: 0, TREE: 1, WATER: 2, WALL: 3, VINES: 4, DOOR: 5,
  ILLUSION: 6, BRIDGE: 7, FLOOR: 8, PYLON: 9, PYLON_ON: 10,
};
const SOLID = new Set([T.TREE, T.WATER, T.WALL, T.VINES, T.DOOR, T.ILLUSION, T.PYLON, T.PYLON_ON]);

const CAMP = { x: 9, y: 37, r: 5 };
const BENCH = { x: 7.5, y: 35.5 };
const LOG = { x: 41, y: 30.5 };
const GATE_ROOM = { x0: 48, x1: 52, y0: 3, y1: 6 };

const PICKUPS = [
  { part: 'caster', x: 6.5, y: 25.5 },
  { part: 'ember', x: 15.5, y: 10.5 },
  { part: 'venom', x: 26.5, y: 38.5 },
  { part: 'frost', x: 28.5, y: 20.5 },
  { part: 'storm', x: 52.5, y: 19.5 },
  { part: 'echo', x: 52.5, y: 38.5 },
  { part: 'gravity', x: 60.5, y: 29.5 },
  { part: 'heart', x: 17.5, y: 43.5 },
];

const MURALS = [
  { x: 18.5, y: 25.5, text: 'A carved figure descends on a beam of light. Four people kneel, each holding out a tool. Every tool has three hollows cut into it.' },
  { x: 20.5, y: 22.5, text: 'The carving shows a green wall and a burning blade. Behind the wall, a pale stone breathes out snow.' },
  { x: 32.5, y: 26.5, text: 'A traveler walks across the river. Under each footstep the water is drawn in straight, hard lines.' },
  { x: 48.5, y: 23.5, text: 'Stone giants stand in rain. Where lightning touches them, they crack.' },
  { x: 50.5, y: 33.5, text: 'A great eye opens, and trees that were never there fade away. Below it: "East, where the leaves do not move."' },
  { x: 48.5, y: 12.5, text: 'Two pillars, and the sky throwing light into both. The door between them has no handle and no hinge. It is not made of stone.' },
  { x: 16.5, y: 42.5, text: 'A star map, scratched with great care. One star has been circled. Beside it, in every script you know and several you do not: "Home."' },
];

const SPAWNS = [
  ['dummy', 12.5, 38.5],
  ['stalker', 19, 29], ['stalker', 7, 24],
  ['stalker', 13, 11], ['stalker', 17, 12], ['stalker', 15, 14],
  ['spitter', 24, 36], ['spitter', 27, 40], ['stalker', 25, 38],
  ['spitter', 27, 19], ['stalker', 27, 21],
  ['spitter', 43, 26], ['stalker', 44, 28],
  ['guardian', 51, 20], ['stalker', 48, 19],
  ['spitter', 53, 36], ['spitter', 50, 38], ['stalker', 51, 35],
  ['guardian', 50, 10], ['stalker', 47, 12], ['stalker', 53, 12],
];

const at = (x, y) => y * MAP_W + x;
const inMap = (x, y) => x >= 0 && y >= 0 && x < MAP_W && y < MAP_H;

// Repeatable per-tile noise in 0..1, so the map looks the same every time.
function noise(x, y, seed = 0) {
  const n = Math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453;
  return n - Math.floor(n);
}

function buildMap() {
  const map = new Uint8Array(MAP_W * MAP_H).fill(T.TREE);
  const set = (x, y, t) => {
    if (x > 0 && y > 0 && x < MAP_W - 1 && y < MAP_H - 1) map[at(x, y)] = t;
  };
  const blob = (cx, cy, r) => {
    for (let y = Math.floor(cy - r); y <= cy + r; y++)
      for (let x = Math.floor(cx - r); x <= cx + r; x++)
        if (Math.hypot(x - cx, y - cy) <= r - noise(x, y) * 0.8) set(x, y, T.GRASS);
  };
  const path = (points, r = 1.9) => {
    for (let i = 1; i < points.length; i++) {
      const [ax, ay] = points[i - 1], [bx, by] = points[i];
      const n = Math.ceil(Math.hypot(bx - ax, by - ay) * 2);
      for (let k = 0; k <= n; k++) blob(ax + (bx - ax) * k / n, ay + (by - ay) * k / n, r);
    }
  };
  const rect = (x0, y0, x1, y1, t) => {
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) set(x, y, t);
  };
  const room = (x0, y0, x1, y1) => {
    rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, T.WALL);
    rect(x0, y0, x1, y1, T.FLOOR);
  };

  // West bank
  blob(CAMP.x, CAMP.y, 5.5);
  path([[9, 37], [13, 32], [18, 28]]);
  blob(18, 28, 4.5);
  path([[18, 28], [11, 26], [7, 25]]);
  blob(7, 25, 3.5);
  path([[18, 28], [13, 20], [15, 12]]);
  blob(15, 12, 5);
  path([[9, 37], [24, 38]]);
  blob(25, 38, 5);
  [[23, 40], [24, 40], [27, 36], [28, 36], [22, 36]].forEach(([x, y]) => set(x, y, T.WATER));
  path([[18, 28], [20, 21]]);
  path([[18, 28], [33, 28]]);
  blob(33, 28, 4);

  // Secret near camp
  path([[10, 40], [17, 43]], 1.6);
  blob(17, 43, 2.6);

  // East bank
  blob(42, 28, 4.2);
  path([[42, 28], [46, 23], [50, 20]]);
  blob(50, 20, 5.5);
  path([[42, 28], [46, 34], [51, 36]]);
  blob(51, 36, 4.6);
  path([[52, 36], [60, 30]], 1.6);
  blob(60, 30, 2.8);
  path([[50, 20], [50, 13]]);

  // Open ground at both ends of the future bridge
  rect(32, 29, 42, 32, T.GRASS);

  // River, three tiles wide. The two bridge rows are filled in when the log is pushed.
  for (let y = 0; y < MAP_H; y++) {
    const c = 37 + Math.round(1.5 * Math.sin((y === 31 ? 30 : y) * 0.3));
    for (let x = c - 1; x <= c + 1; x++) map[at(x, y)] = T.WATER;
  }

  // Trees that are not there
  for (let y = 26; y < 41; y++) if (map[at(57, y)] === T.GRASS) set(57, y, T.ILLUSION);
  for (let y = 39; y < 45; y++) if (map[at(14, y)] === T.GRASS && y > 40) set(14, y, T.ILLUSION);

  // Frost ruin, sealed by vines
  room(24, 18, 29, 22);
  rect(21, 19, 22, 21, T.GRASS);
  rect(23, 19, 23, 21, T.VINES);

  // Guardian court
  for (let y = 16; y <= 24; y++) for (let x = 46; x <= 54; x++)
    if (map[at(x, y)] === T.GRASS && Math.hypot(x - 50, y - 20) < 4.6) set(x, y, T.FLOOR);

  // Temple forecourt and gate
  room(44, 8, 56, 13);
  rect(49, 14, 51, 14, T.FLOOR);
  room(GATE_ROOM.x0, GATE_ROOM.y0, GATE_ROOM.x1, GATE_ROOM.y1);
  rect(49, 7, 51, 7, T.DOOR);
  set(46, 10, T.PYLON);
  set(54, 10, T.PYLON);
  [[46, 12], [54, 12], [48, 9], [52, 9]].forEach(([x, y]) => set(x, y, T.WALL));

  return map;
}
