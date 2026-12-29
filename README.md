# Skyfall Temple

A top-down browser game about exploring an alien-touched jungle and building a weapon from what you find. The art style is an 80s sword-and-sorcery cartoon.

**Play:** open `index.html` in a browser. There is nothing to install or build.

| Action | Keys |
|---|---|
| Move | WASD or arrows |
| Aim, attack | Mouse, left click |
| Relic | Right click or Q |
| Dodge | Space |
| Use | E |
| Pause | Esc |

Touch controls appear on phones. Parts you find are only yours once you carry them back to camp. Progress is saved in the browser.

## Files

- `js/parts.js`: weapon parts, stats and resonances
- `js/world.js`: map, murals, pickups and enemy positions
- `js/game.js`: rules
- `js/render.js`: art
- `js/ui.js`: controls, menus and main loop
- `tests/game.test.js`: run with `node tests/game.test.js` (needs Playwright)

## Build order

- [x] 1. Moving, fighting and one jungle area
- [x] 2. Workbench and swappable parts
- [ ] 3. Temple, tunnels and glyph puzzles
- [ ] 4. Pyramid core, the choice and the endings
- [ ] 5. Art, sound and polish
