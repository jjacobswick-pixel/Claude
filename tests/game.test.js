// Plays through the rules in a real browser. Run: node tests/game.test.js
const { chromium } = require('playwright');
const path = require('path');
const assert = require('assert');
const shots = process.argv[2]; // optional folder for screenshots

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.goto('file://' + path.resolve(__dirname, '../index.html'), { waitUntil: 'domcontentloaded' });
  const snap = name => shots && page.screenshot({ path: `${shots}/${name}.png` });
  const test = async (name, fn) => { await fn(); console.log('ok -', name); };
  await page.waitForTimeout(400);
  await snap('title');

  await test('map gates open in the intended order', async () => {
    const r = await page.evaluate(() => {
      const reach = open => {
        const seen = new Set([at(CAMP.x, CAMP.y)]), q = [...seen];
        while (q.length) {
          const i = q.pop();
          for (const d of [1, -1, MAP_W, -MAP_W]) {
            const j = i + d;
            if (j >= 0 && j < G.map.length && !seen.has(j) && (!SOLID.has(G.map[j]) || open.includes(G.map[j]))) { seen.add(j); q.push(j); }
          }
        }
        return PICKUPS.filter(k => seen.has(at(Math.floor(k.x), Math.floor(k.y)))).map(k => k.part).sort().join()
          + (seen.has(at(50, 5)) ? ',gate' : '');
      };
      const badSpawns = [...SPAWNS.map(s => s.slice(1)), ...PICKUPS.map(k => [k.x, k.y]), ...MURALS.map(m => [m.x, m.y]), [LOG.x, LOG.y]]
        .filter(([x, y]) => blocked(px(x), px(y)));
      return [reach([]), reach([T.VINES]), reach([T.VINES, T.WATER]), reach([T.VINES, T.WATER, T.ILLUSION]), reach([T.VINES, T.WATER, T.DOOR]), badSpawns];
    });
    assert.deepEqual(r, ['caster,ember,venom', 'caster,ember,frost,venom', 'caster,echo,ember,frost,storm,venom',
      'caster,echo,ember,frost,gravity,heart,storm,venom', 'caster,echo,ember,frost,storm,venom,gate', []]);
  });

  await page.click('#start');
  // Drive the rules directly from here on, with the page's own loop held still.
  await page.evaluate(() => {
    window.put = (x, y) => { G.player.x = px(x); G.player.y = px(y); G.player.vx = G.player.vy = 0; };
    window.run = (s, o = {}) => { for (let t = 0; t < s; t += 0.016) { Object.assign(input, { mx: 0, my: 0, attack: false }, o); update(0.016); } };
    window.realFrame = window.readInput; window.readInput = () => {};
    window.fit = (frame, core, relic) => { G.owned = Object.keys(PARTS); equip('frame', frame); equip('core', core); equip('relic', relic); };
  });
  const run = fn => page.evaluate(fn);

  await test('death loses the satchel, camp banks it', async () => {
    const r = await run(() => {
      G.enemies = [];
      put(6.5, 25.5); run(0.1);
      const carried = [...G.satchel];
      G.player.safe = 0; hurtPlayer(999);
      const afterDeath = [G.satchel.length, G.owned.includes('caster')];
      G.enemies = [];
      put(6.5, 25.5); run(0.1); put(9.5, 38); run(0.1);
      return { carried, afterDeath, kept: G.owned.includes('caster') };
    });
    assert.deepEqual(r, { carried: ['caster'], afterDeath: [0, false], kept: true });
  });

  await test('each core opens its own obstacle with both frames', async () => {
    const r = await run(() => {
      const out = [];
      for (const frame of ['blade', 'caster']) {
        newWorld(); G.enemies = [];
        const hit = (core, x, y, tx, ty) => { fit(frame, core, null); put(x, y); G.player.cool = 0; run(0.6, { aimX: px(tx), aimY: px(ty), attack: true }); };
        hit('frost', 22, 20.5, 25, 20.5); out.push(G.map[at(23, 20)] === T.VINES);
        hit('ember', 22, 20.5, 25, 20.5); out.push(G.map[at(23, 20)] === T.FLOOR);
        hit('storm', 47.5, 10.5, 46.5, 10.5); out.push(G.map[at(50, 7)] === T.DOOR);
        hit('storm', 53.5, 10.5, 54.5, 10.5); out.push(G.map[at(50, 7)] === T.FLOOR);
        G.ice.clear(); fit(frame, 'frost', null); put(34.5, 28.5);
        run(4, { mx: 1, aimX: px(60), aimY: px(28.5), attack: true }); out.push(G.player.x > px(39));
      }
      return out;
    });
    assert(r.every(Boolean), JSON.stringify(r));
  });

  await test('trunk becomes a bridge that needs no frost', async () => {
    assert(await run(() => {
      G.enemies = []; G.ice.clear(); fit('blade', null, null); put(41, 30.5); input.use = true; run(0.05);
      put(41, 31); run(3, { mx: -1 }); return G.player.x < px(36);
    }));
  });

  await test('echo reveals hidden trees; every resonance works', async () => {
    const r = await run(() => {
      const out = {};
      for (const relic of ['gravity', 'echo']) for (const core of Object.keys(ELEMENTS)) {
        fit('blade', core, relic); spawnEnemies(); put(48, 34);
        const foe = G.enemies.find(e => e.type === 'stalker'); foe.x = px(50); foe.y = px(35);
        G.enemies = [foe]; const hp = foe.hp;
        input.relic = true; run(2.2, { aimX: px(50), aimY: px(35) });
        out[relic + core] = foe.hp < hp;
        G.player.hp = 100;
      }
      put(55, 34); G.player.relicCool = 0; input.relic = true; run(0.05);
      return { out, n: G.resonances.length, hidden: G.map[at(57, 32)] };
    });
    assert(Object.values(r.out).every(Boolean), JSON.stringify(r)); assert.equal(r.n, 8); assert.equal(r.hidden, 0);
  });

  await test('enemies can hurt you, and can be beaten', async () => {
    const r = await run(() => {
      const out = {};
      for (const type of ['stalker', 'spitter', 'guardian']) {
        fit('blade', null, null); spawnEnemies();
        const e = G.enemies.find(e => e.type === type); G.enemies = [e];
        put(e.x / TILE - 1.6, e.y / TILE); G.player.hp = 100;
        let low = 100;
        for (let i = 0; i < 40 && G.enemies.length; i++) { run(0.2); low = Math.min(low, G.player.hp); G.player.hp = 100; }
        const hurt = low < 100;
        for (let i = 0; i < 300 && G.enemies.length; i++) { G.player.hp = 100; put(e.x / TILE - 1, e.y / TILE); run(0.1, { aimX: e.x, aimY: e.y, attack: true }); }
        out[type] = [hurt, G.enemies.length === 0];
      }
      return out;
    });
    assert.deepEqual(r, { stalker: [true, true], spitter: [true, true], guardian: [true, true] });
  });

  await test('progress survives a reload', async () => {
    await run(() => save());
    await page.reload({ waitUntil: 'domcontentloaded' });
    assert.deepEqual(await run(() => [G.owned.length, G.resonances.length, G.map.includes(T.BRIDGE)]), [8, 8, true]);
  });

  await test('keyboard, workbench and pause work for a real player', async () => {
    await page.click('#start');
    const x = await run(() => G.player.x);
    await page.keyboard.down('KeyD'); await page.waitForTimeout(300); await page.keyboard.up('KeyD');
    assert(await run(() => G.player.x) > x + 20);
    await run(() => { G.player.x = px(BENCH.x); G.player.y = px(BENCH.y) + 30; });
    await page.waitForTimeout(100); await page.keyboard.press('KeyE'); await page.waitForTimeout(200);
    await page.click('[data-part=ember]'); await page.click('[data-part=gravity]'); await page.click('[data-part=caster]');
    await snap('bench');
    await page.click('#bench-close');
    assert.equal(await run(() => weaponName(G.loadout)), 'Ember Bolt Caster');
    await page.waitForTimeout(200); await snap('camp');
    await page.keyboard.press('Escape'); assert.equal(await run(() => G.mode), 'paused');
    await page.keyboard.press('Escape'); assert.equal(await run(() => G.mode), 'play');
  });

  if (shots) {
    for (const [name, x, y] of [['river', 34, 28], ['court', 48, 21], ['forest', 15, 15], ['gate', 50, 12]]) {
      await run(`G.player.x=px(${x});G.player.y=px(${y});G.player.hp=100;G.player.relicCool=0`);
      await page.mouse.move(700, 330); await page.waitForTimeout(150);
      if (name === 'court') await page.keyboard.press('KeyQ');
      await page.mouse.down(); await page.waitForTimeout(500); await snap(name); await page.mouse.up();
    }
    const phone = await browser.newPage({ viewport: { width: 390, height: 780 }, hasTouch: true, isMobile: true });
    await phone.goto('file://' + path.resolve(__dirname, '../index.html'), { waitUntil: 'domcontentloaded' });
    await phone.tap('#start'); await phone.waitForTimeout(400);
    await phone.evaluate(() => { G.loadout.core = 'storm'; G.enemies.find(e => e.type === 'stalker').x = G.player.x + 60; });
    await phone.dispatchEvent('#t-attack', 'pointerdown'); await phone.waitForTimeout(80);
    await phone.screenshot({ path: `${shots}/phone.png` });
  }
  assert.deepEqual(errors, []);
  await browser.close();
  console.log('all passed');
})().catch(e => { console.error(e); process.exit(1); });
