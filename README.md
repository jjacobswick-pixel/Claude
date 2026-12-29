# Skyfall

A first-person game set in a realistic jungle, where the enemies and your inventory look like an 80s sword-and-sorcery cartoon. Built in Godot 4.6.

This is the first playable slice: a jungle trail, a clearing, a hollow pyramid, six brutes, and one rifle with 7 attachment slots and 19 parts.

| Action | Control |
|---|---|
| Move, run, crouch, jump | WASD, Shift, Ctrl, Space |
| Fire, aim, reload | Left click, right click, R |
| Take a part, heal | E, H |
| Weapon and pack | Tab |
| Menu and graphics settings | Esc |

## Working on it

Open this folder in Godot 4.6 and press F5.

- `scripts/parts.gd`: every gun part and its stats
- `scripts/gun.gd`: how each part looks
- `scripts/world.gd`: the level, lighting, and where things are placed
- `scripts/player.gd`, `scripts/brute.gd`: you and the enemies
- `scripts/inventory.gd`: the painted screen
- `tools/`: Python scripts that sculpt the characters, paint the leaves, synthesise the sounds, and download the scans

## Tests

- Rules: `godot --headless --path . --fixed-fps 60 -- rules`
- Screenshots: `godot --path . -- tour <folder>`

## Windows build

`godot --headless --export-release Windows build/Skyfall.exe`

Photo-scanned ground, rock, bark, boulders, trunks and ferns are from [Poly Haven](https://polyhaven.com), under CC0. Fonts are Bangers and Barlow Condensed, both under the SIL Open Font License (see `assets/fonts`).
