class_name Gun
extends Node3D
## Builds the rifle from its parts. Points down -z, with the bore 3cm above the origin.
## `painted` draws it in the cartoon style used by the inventory.

const BORE := 0.03
const BARREL_END := {barrel_field = -0.62, barrel_short = -0.46, barrel_bone = -0.72}
## Height of the line of sight for each optic.
const EYE := {none = 0.083, sight_dot = 0.098, sight_scope = 0.098, sight_eye = 0.104}

var painted := false
var build := {}
var muzzle_z := -0.62
var eye_height := 0.083
var mag_node: Node3D
var anchors := {} ## Slot -> where its label line should point.
var _mats := {}

static func make(b: Dictionary, paint := false) -> Gun:
	var g := Gun.new()
	g.painted = paint
	g.rebuild(b)
	return g

func rebuild(b: Dictionary) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	build = b.duplicate()
	_receiver()
	muzzle_z = BARREL_END[b.barrel]
	for slot in Parts.SLOTS:
		if b.has(slot):
			add_child(part_model(b[slot]))
	if not b.has("sight"):
		_iron_sights()
	eye_height = EYE[b.get("sight", "none")]
	anchors = {
		muzzle = Vector3(0, BORE, muzzle_z - 0.02), barrel = Vector3(0, BORE, (muzzle_z - 0.38) * 0.5), sight = Vector3(0, 0.10, -0.03),
		grip = Vector3(0, -0.02, -0.29), mag = Vector3(0, -0.13, -0.10), stock = Vector3(0, 0.0, 0.29), core = Vector3(0, 0.012, 0.055),
	}

func _mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var real := {
		steel = [Color("9a9fa6"), 0.75, 0.55], dark = [Color("5d6167"), 0.55, 0.7], polymer = [Color("8a9470"), 0.0, 0.85],
		tan = [Color("d8c298"), 0.0, 0.7], black = [Color("0b0b0c"), 0.2, 0.9], brass = [Color("c49a4a"), 1.0, 0.35],
	}
	var paint := {
		steel = Color("8fb0d8"), dark = Color("4b5a9c"), polymer = Color("e8622c"), tan = Color("ffc23d"), black = Color("241038"), brass = Color("ffd75a"),
		bone = Color("f6e7c4"), flesh = Color("c23a8c"), alien = Color("20c9b4"),
	}
	var m: Material
	if painted or not real.has(kind):
		m = Look.toon(paint[kind], false, 0.0, 0.0032 if painted else 0.0016)
	else:
		m = Look.surface(real[kind][0], real[kind][1], real[kind][2])
	_mats[kind] = m
	return m

func _add(to: Node3D, mesh: Mesh, kind: String, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(kind)
	mi.position = pos
	mi.rotation = rot
	to.add_child(mi)
	return mi

func _glow(to: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, energy := 2.5) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Look.glow(color, energy)
	mi.position = pos
	to.add_child(mi)

func _ball(r: float, stretch := 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * stretch
	return s

func _pin(z: float, y: float, r: float, w: float) -> void:
	_add(self, Shapes.lathe([Vector2(-w, 0), Vector2(-w, r * 0.8), Vector2(-w + 0.001, r), Vector2(w - 0.001, r), Vector2(w, r * 0.8), Vector2(w, 0)], 16), "steel", Vector3(0, y, z), Vector3(0, PI / 2, 0))

func _v(list: Array) -> Array:
	var out := []
	for i in range(0, list.size(), 2):
		out.append(Vector2(list[i], list[i + 1]))
	return out

func _receiver() -> void:
	var S := self
	_add(S, Shapes.prism(_v([-0.165, 0.012, 0.128, 0.012, 0.135, 0.022, 0.135, 0.048, 0.118, 0.059, -0.165, 0.059]), 0.040, 0.005), "steel")
	_add(S, Shapes.rail(-0.160, 0.112, 0.058), "dark")
	_add(S, Shapes.prism(_v([-0.150, 0.013, -0.150, -0.040, -0.142, -0.050, -0.062, -0.050, -0.054, -0.030, 0.095, -0.026, 0.130, 0.000, 0.130, 0.013]), 0.036, 0.004), "dark")
	# Ejection port with its bolt, dust cover and brass deflector
	_add(S, Shapes.box(-0.088, -0.018, 0.022, 0.046, 0.0415, 0.001), "black")
	_add(S, Shapes.box(-0.084, -0.030, 0.026, 0.042, 0.0422, 0.002), "brass")
	_add(S, Shapes.box(-0.090, -0.016, 0.012, 0.018, 0.047, 0.0015, 0.002), "steel")
	_add(S, Shapes.prism(_v([-0.014, 0.018, 0.004, 0.018, -0.006, 0.046, -0.014, 0.046]), 0.010, 0.002, 0.023), "steel")
	# Charging handle, forward assist, selector, pins, magazine release
	_add(S, Shapes.box(0.112, 0.142, 0.050, 0.058, 0.052, 0.002), "dark")
	_add(S, Shapes.lathe(_v([0, 0, 0, 0.007, 0.018, 0.008, 0.022, 0.006, 0.022, 0]), 14), "steel", Vector3(0.024, 0.034, 0.030), Vector3(0, 0.5, 0))
	_add(S, Shapes.prism(_v([0.044, -0.006, 0.072, -0.010, 0.072, -0.004, 0.050, 0.004, 0.044, 0.002]), 0.044, 0.0015), "steel")
	for p in [[-0.128, 0.004, 0.0040], [0.022, -0.012, 0.0030], [0.046, -0.014, 0.0030], [0.112, 0.004, 0.0040]]:
		_pin(p[0], p[1], p[2], 0.0195)
	_add(S, Shapes.box(-0.050, -0.036, -0.016, -0.004, 0.043, 0.0015), "steel")
	for i in 5:
		_add(S, Shapes.box(-0.140 + i * 0.014, -0.134 + i * 0.014, -0.044, -0.020, 0.0385, 0.001), "black")
	# Trigger and guard
	_add(S, Shapes.prism(_v([-0.036, -0.028, -0.030, -0.054, 0.032, -0.056, 0.044, -0.030, 0.040, -0.030, 0.030, -0.052, -0.028, -0.050, -0.032, -0.028]), 0.012, 0.001), "dark")
	_add(S, Shapes.prism(_v([0.006, -0.026, 0.014, -0.026, 0.010, -0.038, 0.004, -0.049, 0.001, -0.047, 0.004, -0.037]), 0.007, 0.001), "steel")
	# Pistol grip with finger grooves
	_add(S, Shapes.prism(_v([0.042, -0.024, 0.090, -0.022, 0.096, -0.036, 0.118, -0.120, 0.114, -0.130, 0.080, -0.134, 0.073, -0.118, 0.069, -0.106, 0.064, -0.098, 0.063, -0.084, 0.056, -0.074, 0.056, -0.060, 0.050, -0.048]), 0.030, 0.007), "polymer")
	for i in 7:
		_add(S, Shapes.box(0.074 + i * 0.0032, 0.098 + i * 0.0030, -0.062 - i * 0.0085, -0.059 - i * 0.0085, 0.0315, 0.0006), "black")
	# Handguard: eight sides, cut vents, rails above and below
	var hg := _add(S, Shapes.lathe(_v([-0.385, 0, -0.385, 0.023, -0.380, 0.026, -0.172, 0.027, -0.165, 0.024, -0.165, 0]), 8), "polymer", Vector3(0, BORE, 0))
	hg.rotation.z = PI / 8
	for i in 5:
		for a: float in [0.0, PI, PI * 0.25, PI * 0.75]:
			var slot := _add(S, Shapes.box(-0.365 + i * 0.040, -0.341 + i * 0.040, -0.0045, 0.0045, 0.004, 0.001), "black", Vector3(cos(a) * 0.0235, BORE + sin(a) * 0.0235, 0))
			slot.rotation.z = a
	_add(S, Shapes.rail(-0.380, -0.168, 0.054, 1.0, 0.020), "dark")
	_add(S, Shapes.rail(-0.370, -0.200, 0.006, -1.0, 0.020), "dark")
	_add(S, Shapes.lathe(_v([-0.172, 0.027, -0.170, 0.030, -0.160, 0.030, -0.158, 0.025]), 24), "steel", Vector3(0, BORE, 0))

func _iron_sights() -> void:
	_add(self, Shapes.prism(_v([0.070, 0.064, 0.100, 0.064, 0.094, 0.076, 0.078, 0.076]), 0.020, 0.001), "dark")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.0042
	ring.outer_radius = 0.0075
	_add(self, ring, "dark", Vector3(0, 0.083, 0.086), Vector3(PI / 2, 0, 0))
	_add(self, Shapes.prism(_v([-0.372, 0.060, -0.340, 0.060, -0.350, 0.070, -0.362, 0.070]), 0.020, 0.001), "dark")
	_add(self, Shapes.box(-0.357, -0.354, 0.068, 0.083, 0.0022, 0.0003), "dark")
	for x: float in [-0.009, 0.009]:
		_add(self, Shapes.prism(_v([-0.364, 0.068, -0.348, 0.068, -0.352, 0.090, -0.360, 0.090]), 0.0025, 0.0005, x), "dark")

## One part on its own, placed where it sits on the gun.
func part_model(id: String) -> Node3D:
	var N := Node3D.new()
	var bore := Vector3(0, BORE, 0)
	var mz := Vector3(0, BORE, muzzle_z)
	match id:
		"barrel_field", "barrel_short":
			var e: float = BARREL_END[id]
			_add(N, Shapes.lathe(_v([e, 0.0045, e, 0.0085, e + 0.002, 0.0095, e + 0.030, 0.0095, e + 0.032, 0.0115, -0.45, 0.0125, -0.43, 0.0155, -0.38, 0.0155])), "steel", bore)
			_add(N, Shapes.lathe(_v([e, 0.0, e + 0.001, 0.0045]), 12), "black", bore)
			_add(N, Shapes.prism(_v([-0.432, 0.012, -0.402, 0.012, -0.402, 0.050, -0.410, 0.056, -0.426, 0.056, -0.432, 0.048]), 0.024, 0.003), "dark")
			if id == "barrel_field":
				for i in 6:
					_add(N, Shapes.lathe(_v([-0.56 + i * 0.018, 0.0115, -0.558 + i * 0.018, 0.0150, -0.551 + i * 0.018, 0.0150, -0.549 + i * 0.018, 0.0115])), "steel", bore)
		"barrel_bone":
			var pts := []
			for i in 34:
				var t := i / 33.0
				pts.append(Vector2(-0.72 + t * 0.34, 0.0105 + 0.0085 * t + 0.0050 * pow(absf(sin(t * 15.0)), 3.0)))
			_add(N, Shapes.lathe(pts, 20), "bone", bore)
			_add(N, Shapes.lathe(_v([-0.722, 0, -0.720, 0.0075, -0.720, 0.0105]), 16), "black", bore)
			for i in 6:
				var spike := CylinderMesh.new()
				spike.top_radius = 0.0
				spike.bottom_radius = 0.005
				spike.height = 0.034 - i * 0.003
				_add(N, spike, "bone", Vector3(0, BORE + 0.028, -0.445 - i * 0.042), Vector3(-0.7, 0, 0))
			_glow(N, _ball(0.006, 1.6), Color("ff4aa8"), Vector3(0.017, BORE, -0.42))
			_glow(N, _ball(0.006, 1.6), Color("ff4aa8"), Vector3(-0.017, BORE, -0.42))
		"muzzle_brake":
			_add(N, Shapes.lathe(_v([-0.058, 0.006, -0.058, 0.013, -0.054, 0.0155, 0.002, 0.0155, 0.006, 0.012])), "dark", mz)
			for i in 3:
				_add(N, Shapes.box(-0.048 + i * 0.015, -0.040 + i * 0.015, -0.0065, 0.0065, 0.0325, 0.001), "black", mz)
		"muzzle_quiet":
			_add(N, Shapes.lathe(_v([-0.185, 0.0055, -0.185, 0.018, -0.180, 0.0205, -0.006, 0.0205, 0.002, 0.014])), "dark", mz)
			_add(N, Shapes.lathe(_v([-0.186, 0, -0.184, 0.0055]), 12), "black", mz)
			for i in 9:
				_add(N, Shapes.lathe(_v([-0.060 + i * 0.006, 0.0202, -0.059 + i * 0.006, 0.0212, -0.057 + i * 0.006, 0.0212, -0.056 + i * 0.006, 0.0202])), "steel", mz)
		"muzzle_maw":
			_add(N, Shapes.lathe(_v([-0.080, 0.010, -0.082, 0.024, -0.070, 0.027, -0.035, 0.018, 0.004, 0.016])), "flesh", mz)
			_glow(N, Shapes.lathe(_v([-0.050, 0, -0.078, 0.012]), 16), Color("ff4aa8"), mz, 1.6)
			for i in 9:
				var a := TAU * i / 9.0
				var tooth := CylinderMesh.new()
				tooth.top_radius = 0.0
				tooth.bottom_radius = 0.0045
				tooth.height = 0.024
				_add(N, tooth, "bone", mz + Vector3(cos(a) * 0.021, sin(a) * 0.021, -0.090), Vector3(-PI / 2 - sin(a) * 0.25, 0, 0))
		"sight_dot":
			_add(N, Shapes.prism(_v([-0.055, 0.064, 0.000, 0.064, 0.000, 0.074, -0.018, 0.078, -0.055, 0.078]), 0.026, 0.002), "dark")
			for x: float in [-0.0165, 0.0165]:
				_add(N, Shapes.prism(_v([-0.050, 0.076, -0.026, 0.076, -0.034, 0.116, -0.046, 0.116]), 0.003, 0.0006, x), "dark")
			_add(N, Shapes.box(-0.046, -0.034, 0.114, 0.118, 0.036, 0.001), "dark")
			_lens(N, Vector3(0, 0.097, -0.041), 0.0155, Color(0.5, 0.7, 0.8, 0.10))
			_glow(N, _ball(0.0016), Color("ff2020"), Vector3(0, 0.098, -0.041), 6.0)
		"sight_scope":
			var o := Vector3(0, 0.098, 0)
			_add(N, Shapes.lathe(_v([-0.150, 0.0185, -0.150, 0.0215, -0.145, 0.0225, -0.105, 0.0225, -0.090, 0.0150, 0.020, 0.0150, 0.034, 0.0190, 0.062, 0.0190, 0.066, 0.0175, 0.066, 0.0150])), "dark", o)
			for z: float in [-0.072, 0.000]:
				_add(N, Shapes.lathe(_v([z - 0.008, 0.015, z - 0.008, 0.0185, z + 0.008, 0.0185, z + 0.008, 0.015])), "steel", o)
				_add(N, Shapes.box(z - 0.008, z + 0.008, 0.064, 0.084, 0.024, 0.002), "steel")
			var knob := _v([0, 0, 0, 0.0095, 0.012, 0.0095, 0.013, 0.008, 0.013, 0])
			_add(N, Shapes.lathe(knob, 18), "steel", Vector3(0, 0.112, -0.036), Vector3(-PI / 2, 0, 0))
			_add(N, Shapes.lathe(knob, 18), "steel", Vector3(0.013, 0.098, -0.036), Vector3(0, PI / 2, 0))
			_lens(N, Vector3(0, 0.098, -0.146), 0.0185, Color(0.45, 0.25, 0.7, 0.75))
			_lens(N, Vector3(0, 0.098, 0.062), 0.0150, Color(0.2, 0.3, 0.4, 0.75))
		"sight_eye":
			_add(N, Shapes.prism(_v([-0.050, 0.064, 0.010, 0.064, 0.000, 0.080, -0.040, 0.080]), 0.024, 0.003), "alien")
			var eye := TorusMesh.new()
			eye.inner_radius = 0.0165
			eye.outer_radius = 0.0245
			_add(N, eye, "alien", Vector3(0, 0.104, -0.022), Vector3(PI / 2, 0, 0)).scale = Vector3(1.25, 1.0, 0.95)
			for i in 5:
				var a2 := PI * (0.15 + 0.7 * i / 4.0)
				var lash := CylinderMesh.new()
				lash.top_radius = 0.0
				lash.bottom_radius = 0.0028
				lash.height = 0.018
				_add(N, lash, "bone", Vector3(cos(a2) * 0.034, 0.104 + sin(a2) * 0.029, -0.022), Vector3(0, 0, a2 - PI / 2))
			_lens(N, Vector3(0, 0.104, -0.022), 0.0185, Color(1.0, 0.25, 0.65, 0.13))
			_glow(N, Shapes.box(-0.0222, -0.0218, 0.098, 0.110, 0.0009, 0.0001), Color("ff4aa8"), Vector3.ZERO, 5.0)
		"grip_post":
			_add(N, Shapes.lathe(_v([0, 0.013, 0.010, 0.0155, 0.022, 0.0135, 0.034, 0.0150, 0.046, 0.0135, 0.058, 0.0150, 0.080, 0.0140, 0.086, 0.0165, 0.092, 0.0150, 0.092, 0]), 20), "polymer", Vector3(0, 0.002, -0.290), Vector3(PI / 2, 0, 0))
		"grip_angled":
			_add(N, Shapes.prism(_v([-0.350, 0.002, -0.215, 0.002, -0.222, -0.020, -0.262, -0.034, -0.288, -0.030, -0.345, -0.006]), 0.027, 0.006), "polymer")
			for i in 5:
				_add(N, Shapes.box(-0.330 + i * 0.016, -0.325 + i * 0.016, -0.028, -0.004, 0.0285, 0.0006), "black")
		"mag_box", "mag_short":
			var n := 5 if id == "mag_box" else 2
			var front := []
			var rear := []
			for i in n + 1:
				var y := -0.040 - i * 0.026
				var z := -0.146 - 0.0016 * i * i
				front.append(Vector2(z, y))
				rear.push_front(Vector2(z + 0.074, y - 0.003))
			_add(N, Shapes.prism(front + rear, 0.025, 0.003), "tan" if id == "mag_short" else "dark")
			for i in n:
				_add(N, Shapes.box(-0.132 - 0.0016 * i * i, -0.086 - 0.0016 * i * i, -0.060 - i * 0.026, -0.056 - i * 0.026, 0.0275, 0.0008), "steel")
			_add(N, Shapes.box(-0.151 - 0.0016 * n * n, -0.067 - 0.0016 * n * n, -0.050 - n * 0.026, -0.040 - n * 0.026, 0.029, 0.002), "black")
			mag_node = N
		"mag_drum":
			_add(N, Shapes.box(-0.146, -0.072, -0.085, -0.040, 0.025, 0.003), "dark")
			_add(N, Shapes.lathe(_v([-0.034, 0, -0.034, 0.046, -0.029, 0.054, 0.029, 0.054, 0.034, 0.046, 0.034, 0]), 32), "dark", Vector3(0, -0.128, -0.109), Vector3(0, PI / 2, 0))
			_add(N, Shapes.lathe(_v([-0.037, 0, -0.037, 0.012, 0.037, 0.012, 0.037, 0]), 20), "steel", Vector3(0, -0.128, -0.109), Vector3(0, PI / 2, 0))
			for i in 8:
				var a3 := TAU * i / 8.0
				_add(N, Shapes.box(-0.004, 0.004, 0.018, 0.044, 0.0705, 0.001), "steel", Vector3(0, -0.128, -0.109), Vector3(a3, 0, 0))
			mag_node = N
		"stock_wire":
			_add(N, Shapes.lathe(_v([0.130, 0.0165, 0.140, 0.0175, 0.150, 0.0145, 0.215, 0.0145, 0.215, 0])), "steel", Vector3(0, 0.022, 0))
			_add(N, Shapes.prism(_v([0.180, 0.030, 0.345, 0.034, 0.345, 0.026, 0.190, 0.021]), 0.011, 0.0025), "dark")
			_add(N, Shapes.prism(_v([0.180, 0.014, 0.196, 0.014, 0.345, -0.062, 0.345, -0.072]), 0.011, 0.0025), "dark")
			_add(N, Shapes.prism(_v([0.340, 0.042, 0.354, 0.042, 0.360, -0.080, 0.344, -0.080]), 0.026, 0.004), "black")
		"stock_heavy":
			_add(N, Shapes.lathe(_v([0.130, 0.0165, 0.140, 0.0185, 0.170, 0.0165, 0.180, 0.0165])), "steel", Vector3(0, 0.022, 0))
			_add(N, Shapes.prism(_v([0.160, 0.044, 0.350, 0.050, 0.356, -0.086, 0.330, -0.088, 0.262, -0.036, 0.238, -0.012, 0.160, 0.000]), 0.036, 0.007), "polymer")
			_add(N, Shapes.prism(_v([0.280, 0.022, 0.330, 0.022, 0.330, -0.050, 0.290, -0.018]), 0.0375, 0.001), "black")
			_add(N, Shapes.prism(_v([0.190, 0.046, 0.330, 0.050, 0.322, 0.062, 0.200, 0.058]), 0.030, 0.005), "tan")
			_add(N, Shapes.prism(_v([0.348, 0.052, 0.366, 0.048, 0.370, -0.084, 0.354, -0.088]), 0.038, 0.005), "black")
		"core_ember", "core_frost", "core_venom":
			var col: Color = Parts.ELEMENT_COLORS[Parts.ALL[id].element]
			for s: float in [-1.0, 1.0]:
				var cage := TorusMesh.new()
				cage.inner_radius = 0.0115
				cage.outer_radius = 0.0175
				_add(N, cage, "alien", Vector3(s * 0.0205, 0.016, 0.062), Vector3(0, 0, PI / 2))
				_glow(N, _ball(0.0125), col, Vector3(s * 0.0205, 0.016, 0.062), 2.2)
				for i in 3:
					_add(N, Shapes.box(-0.030 + i * 0.012, -0.024 + i * 0.012, 0.015, 0.018, 0.003, 0.0006), "alien", Vector3(s * 0.0205, 0, 0.0))
			if not painted:
				var l := OmniLight3D.new()
				l.light_color = col
				l.light_energy = 0.12
				l.omni_range = 0.6
				l.position = Vector3(0, 0.05, 0.06)
				N.add_child(l)
	return N

func _lens(to: Node3D, pos: Vector3, r: float, color: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.0006
	var mi := MeshInstance3D.new()
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.4
	mi.material_override = m
	mi.position = pos
	mi.rotation.x = PI / 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
