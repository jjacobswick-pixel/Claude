class_name Parts
## Every gun part and what it does. Tune or add parts here; Gun builds how they look.

const SLOTS := ["muzzle", "barrel", "sight", "grip", "mag", "stock", "core"]
const SLOT_NAMES := {
	muzzle = "Muzzle", barrel = "Barrel", sight = "Sight", grip = "Foregrip",
	mag = "Magazine", stock = "Stock", core = "Alien core",
}
## These slots can be swapped but never left empty.
const REQUIRED := ["barrel", "mag", "stock"]

## Multipliers on the bare gun. For recoil, spread and aim_time, lower is better.
const ALL := {
	barrel_field = {slot = "barrel", name = "Field Barrel", text = "Plain steel. Does the job."},
	barrel_short = {slot = "barrel", name = "Cut-Down Barrel", text = "Quick to aim, wild at range.", mods = {aim_time = 0.72, spread = 1.7, damage = 0.92, recoil = 1.12, speed = 1.04}},
	barrel_bone = {slot = "barrel", name = "Dragonbone Barrel", text = "Carved from something that fell from the sky.", alien = true, mods = {damage = 1.3, spread = 0.55, aim_time = 1.25, speed = 0.96}},

	muzzle_brake = {slot = "muzzle", name = "Muzzle Brake", text = "Vents gas to hold the barrel down.", mods = {recoil = 0.72, noise = 1.3}},
	muzzle_quiet = {slot = "muzzle", name = "Suppressor", text = "Brutes notice you from half as far.", mods = {noise = 0.45, aim_time = 1.12, damage = 0.95}},
	muzzle_maw = {slot = "muzzle", name = "Screaming Maw", text = "Every shot knocks its target back.", alien = true, mods = {noise = 1.6, damage = 1.12, recoil = 1.18}, knock = 3.2},

	sight_dot = {slot = "sight", name = "Red Dot", text = "Clear view, fast target.", mods = {aim_time = 0.9}, zoom = 1.25},
	sight_scope = {slot = "sight", name = "3x Scope", text = "For the far side of the clearing.", mods = {aim_time = 1.22, spread = 0.8}, zoom = 3.0},
	sight_eye = {slot = "sight", name = "Echo Eye", text = "Aim, and see them through stone.", alien = true, mods = {aim_time = 1.1}, zoom = 1.5, xray = true},

	grip_post = {slot = "grip", name = "Post Grip", text = "A firm handle for long bursts.", mods = {recoil = 0.82}},
	grip_angled = {slot = "grip", name = "Angled Grip", text = "Brings the sights up faster.", mods = {aim_time = 0.8, recoil = 0.94}},

	mag_box = {slot = "mag", name = "Box Magazine", text = "30 rounds.", rounds = 30},
	mag_short = {slot = "mag", name = "Quick Magazine", text = "20 rounds, very fast reload.", rounds = 20, mods = {reload = 0.6, aim_time = 0.94}},
	mag_drum = {slot = "mag", name = "Drum Magazine", text = "60 rounds and all of their weight.", rounds = 60, mods = {reload = 1.45, aim_time = 1.2, speed = 0.93}},

	stock_wire = {slot = "stock", name = "Wire Stock", text = "Light and a bit loose."},
	stock_heavy = {slot = "stock", name = "Heavy Stock", text = "Soaks up kick, slows you down.", mods = {recoil = 0.66, aim_time = 1.14, speed = 0.96}},

	core_ember = {slot = "core", name = "Ember Core", text = "Rounds set targets alight.", alien = true, element = "ember", mods = {damage = 0.9}},
	core_frost = {slot = "core", name = "Frost Core", text = "Rounds slow, then freeze.", alien = true, element = "frost", mods = {rate = 0.88}},
	core_venom = {slot = "core", name = "Venom Core", text = "Poison builds with each hit.", alien = true, element = "venom", mods = {damage = 0.8}},
}

const BASE := {damage = 24.0, rate = 10.0, recoil = 1.0, spread = 1.0, aim_time = 0.26, reload = 2.0, noise = 26.0, speed = 1.0}
const ELEMENT_COLORS := {ember = Color("ff7a2a"), frost = Color("7fdcff"), venom = Color("a6f03c")}

## Rows in the inventory: key, label, how to print it, whether lower is better.
const STAT_ROWS := [
	["damage", "Damage", "%d", false], ["rate", "Shots per second", "%.1f", false], ["recoil", "Recoil", "%d%%", true],
	["spread", "Spread", "%d%%", true], ["aim_time", "Aim time", "%.2fs", true], ["reload", "Reload", "%.1fs", true],
	["noise", "Heard from", "%dm", true], ["speed", "Move speed", "%d%%", false], ["rounds", "Rounds", "%d", false],
]

static func starting_build() -> Dictionary:
	return {barrel = "barrel_field", mag = "mag_box", stock = "stock_wire"}

static func stats(build: Dictionary) -> Dictionary:
	var s := BASE.duplicate()
	s.merge({rounds = 30, zoom = 1.15, element = "", knock = 0.0, xray = false})
	for id in build.values():
		var p: Dictionary = ALL[id]
		for k in p.get("mods", {}):
			s[k] *= p.mods[k]
		for k in ["rounds", "zoom", "element", "knock", "xray"]:
			if p.has(k):
				s[k] = p[k]
	return s

static func stat_text(row: Array, s: Dictionary) -> String:
	var v: float = s[row[0]]
	return row[2] % (v * 100.0 if row[2].ends_with("%%") else v)
