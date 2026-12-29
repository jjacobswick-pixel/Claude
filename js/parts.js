// Weapon parts. Everything about how a build behaves starts here, so tune or add parts in this file.

const SLOTS = [
  { id: 'frame', name: 'Frame' },
  { id: 'core', name: 'Core' },
  { id: 'relic', name: 'Relic' },
];

const PARTS = {
  blade: {
    slot: 'frame', name: 'Obsidian Blade', color: '#5c5470',
    text: 'Wide, heavy cuts at close range.',
    stats: { damage: 20, interval: 0.4, reach: 78 },
  },
  caster: {
    slot: 'frame', name: 'Bolt Caster', color: '#c9a36a',
    text: 'Fires bolts from a distance. Weaker per hit.',
    stats: { damage: 12, interval: 0.36, reach: 430 },
  },

  frost: {
    slot: 'core', name: 'Frost Core', color: '#a5e6ff',
    text: 'Three hits freeze a target. Water does not like it either.',
    cost: 'Attacks 20% slower', mods: { interval: 1.2 },
  },
  ember: {
    slot: 'core', name: 'Ember Core', color: '#ff8a3c',
    text: 'Sets targets alight. Dry growth goes up fast.',
    cost: '15% less hit damage', mods: { damage: 0.85 },
  },
  storm: {
    slot: 'core', name: 'Storm Core', color: '#ffe45c',
    text: 'Hits arc to nearby enemies. Old machines may answer to it.',
    cost: '20% shorter reach', mods: { reach: 0.8 },
  },
  venom: {
    slot: 'core', name: 'Venom Core', color: '#b9ee55',
    text: 'Poison stacks up to five times. Useless on stone.',
    cost: '30% less hit damage', mods: { damage: 0.7 },
  },

  gravity: {
    slot: 'relic', name: 'Gravity Shard', color: '#c79bff',
    text: 'Opens a well that drags enemies together.',
    cost: 'Move 10% slower', mods: { speed: 0.9 }, cooldown: 7,
  },
  echo: {
    slot: 'relic', name: 'Echo Lens', color: '#ff8fc4',
    text: 'A pulse that marks enemies and shows what is hidden.',
    cost: '20 less health', mods: { health: -20 }, cooldown: 6,
  },
};

const ELEMENTS = {
  frost: { color: '#a5e6ff' },
  ember: { color: '#ff8a3c' },
  storm: { color: '#ffe45c' },
  venom: { color: '#b9ee55' },
};

// Relic + core pairings. The game never lists these: using a pair for the first time records it.
const RESONANCES = {
  'gravity+frost': { name: 'Glacier Heart', text: 'The well freezes everything inside as it closes.' },
  'gravity+ember': { name: 'Dying Star', text: 'The well collapses in an explosion.' },
  'gravity+storm': { name: 'Eye of the Storm', text: 'Lightning strikes inside the well without pause.' },
  'gravity+venom': { name: 'Rot Bloom', text: 'The well leaves a poison cloud behind.' },
  'echo+frost': { name: 'Cold Echo', text: 'The pulse chills enemies and freezes all water it crosses.' },
  'echo+ember': { name: 'Solar Flare', text: 'The pulse ignites everything it touches.' },
  'echo+storm': { name: 'Thunderclap', text: 'The pulse shocks enemies and wakes machines from afar.' },
  'echo+venom': { name: 'Whispering Plague', text: 'Everything the pulse marks is poisoned.' },
};

function weaponStats(loadout) {
  const s = { ...PARTS[loadout.frame].stats, speed: 190, health: 100 };
  for (const id of [loadout.core, loadout.relic]) {
    const mods = id ? PARTS[id].mods : {};
    for (const key in mods) {
      if (key === 'health') s.health += mods[key];
      else s[key] *= mods[key];
    }
  }
  return s;
}

function weaponName(loadout) {
  const core = loadout.core ? PARTS[loadout.core].name.split(' ')[0] + ' ' : '';
  return core + PARTS[loadout.frame].name;
}
