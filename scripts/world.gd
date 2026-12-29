class_name World
extends Node3D
## The first area: a jungle trail, a clearing, and a hollow pyramid. Realistic style. +z is where you start.

const PATH := [Vector2(1, 52), Vector2(4, 38), Vector2(-3, 24), Vector2(0, 8), Vector2(0, -12), Vector2(0, -34)]
const CLEARING := Vector2(0, -8)
const CLEARING_R := 15.0

const START := Vector3(1.5, 0, 48)
const BRUTES := [Vector3(-7, 0, -8), Vector3(8, 0, -14), Vector3(3, 0, 18), Vector3(-5, 0, -52), Vector3(5, 0, -50)]
const CHAMPION := Vector3(0, 0, -59)
## Part id and where its relic stone stands.
const CACHES := [
	["sight_dot", Vector3(-1.5, 0, 36)], ["grip_angled", Vector3(7.5, 0, 24)], ["muzzle_brake", Vector3(-8, 0, 13)],
	["core_ember", Vector3(-12, 0, -4)], ["mag_short", Vector3(12, 0, -2)], ["barrel_short", Vector3(13, 0, -20)],
	["stock_heavy", Vector3(-13.5, 0, -19)], ["muzzle_quiet", Vector3(-24.5, 0, -40)], ["sight_scope", Vector3(24.5, 0, -46)],
	["core_frost", Vector3(-6.8, 0, -47.5)], ["mag_drum", Vector3(6.8, 0, -47.5)], ["grip_post", Vector3(24, 0, -66)],
	["muzzle_maw", Vector3(-24, 0, -66)], ["sight_eye", Vector3(-6.8, 0, -60.5)], ["core_venom", Vector3(6.8, 0, -60.5)],
]
const PRIZE := ["barrel_bone", Vector3(0, 0, -60)]

var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var sun: DirectionalLight3D
var env: Environment
var artifact: Node3D
var _solids: StaticBody3D
var _boulder_shape: Shape3D

func _ready() -> void:
	noise.frequency = 0.035
	rng.seed = 7
	_solids = StaticBody3D.new()
	add_child(_solids)
	_lighting()
	_terrain()
	_trees()
	_undergrowth()
	_pyramid()
	_dressing()

func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for i in PATH.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, PATH[i], PATH[i + 1])))
	return best

## Distance outside the pyramid footprint; negative within it.
func ruin_distance(x: float, z: float) -> float:
	return maxf(absf(x) - 20.0, absf(z + 52.0) - 20.0)

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 2.2 + noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	h *= smoothstep(1.0, 9.0, path_distance(x, z)) * 0.9 + 0.1
	h *= smoothstep(CLEARING_R * 0.6, CLEARING_R + 8.0, Vector2(x, z).distance_to(CLEARING)) * 0.85 + 0.15
	h *= smoothstep(0.0, 7.0, ruin_distance(x, z))
	var edge := maxf(absf(x) / 44.0, absf(z + 10.0) / 72.0)
	return h + pow(maxf(0.0, edge - 0.78) / 0.22, 2.0) * 11.0

func _lighting() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -128, 0)
	sun.light_color = Color("ffe6c0")
	sun.light_energy = 3.0
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.light_volumetric_fog_energy = 1.5
	add_child(sun)
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("5d8fc0")
	sm.sky_horizon_color = Color("d9dcc0")
	sm.ground_bottom_color = Color("28301c")
	sm.ground_horizon_color = Color("8f9a78")
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("d6dcb0")
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0065
	env.volumetric_fog_albedo = Color("d4ddd0")
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.08
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.86
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func set_quality(level: int) -> void:
	env.ssao_enabled = level > 0
	env.volumetric_fog_enabled = level > 0
	env.fog_enabled = level == 0
	env.fog_density = 0.012
	env.fog_light_color = Color("a9b894")
	env.ssil_enabled = level > 1
	env.sdfgi_enabled = level > 2
	sun.directional_shadow_max_distance = [35.0, 60.0, 80.0, 110.0][level]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][level], true)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.mesh_lod_threshold = [5.0, 2.5, 1.5, 1.0][level]
	vp.scaling_3d_scale = [0.6, 0.77, 1.0, 1.0][level]
	for m in get_tree().get_nodes_in_group("small_plants"):
		m.multimesh.visible_instance_count = int(m.multimesh.instance_count * [0.4, 0.8, 1.0, 1.0][level])

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.9
	var nx := 108
	var nz := 166
	for j in nz + 1:
		for i in nx + 1:
			var x := (i - nx * 0.5) * step
			var z := (j - nz * 0.5) * step - 10.0
			var clear := smoothstep(CLEARING_R + 3.0, CLEARING_R - 5.0, Vector2(x, z).distance_to(CLEARING))
			var trail := smoothstep(2.6, 0.6, path_distance(x, z) + noise.get_noise_2d(x * 9.0, z * 9.0) * 1.2)
			st.set_color(Color(maxf(trail, clear * 0.35), clampf(noise.get_noise_2d(x * 2.0 + 50.0, z * 2.0) + 0.35 + clear * 0.2, 0.0, 1.0), 0))
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, height(x, z), z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var p := {}
	for t in ["litter", "soil", "moss"]:
		p[t] = Look.tex(t, "albedo")
		p[t + "_n"] = Look.tex(t, "normal")
	p.vary_map = Look.tex("vary", "albedo")
	mi.material_override = Look.shader("ground", p)
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	_solids.add_child(cs)
	for w in [[Vector3(-43, 10, -10), Vector3(2, 40, 160)], [Vector3(43, 10, -10), Vector3(2, 40, 160)], [Vector3(0, 10, 57), Vector3(90, 40, 2)], [Vector3(0, 10, -80), Vector3(90, 40, 2)]]:
		_solid_box(w[0], w[1])

func _solid_box(c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = c
	_solids.add_child(cs)

func _solid_post(c: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	cs.position = c + Vector3(0, h * 0.5, 0)
	_solids.add_child(cs)

func _scatter(mesh: Mesh, mat: Material, spots: Array, far := 0.0, shadows := true, small := false) -> void:
	# Split into regions, so what is behind you is not drawn.
	var cells := {}
	for s: Transform3D in spots:
		var key := Vector2i(floori(s.origin.x / 28.0), floori(s.origin.z / 28.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(s)
	for list: Array in cells.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		var mid := Vector3.ZERO
		for s: Transform3D in list:
			mid += s.origin / list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - mid))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		if mat:
			mi.material_override = mat
		if far > 0.0:
			mi.visibility_range_end = far + 20.0
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if small:
			mi.add_to_group("small_plants")
		add_child(mi)

func _spin(pos: Vector3, scale: float, tilt := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
	return Transform3D(b.scaled(Vector3.ONE * scale), pos)

func _tree(seed_value: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_bark())
	var tall := r.randf_range(13.0, 17.0)
	var lean := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1))
	var pts := []
	for i in 13:
		var t := i / 12.0
		var h := -0.5 + (tall + 0.5) * pow(t, 1.35)
		pts.append(Vector3(lean.x * t * t * 1.6 + sin(t * 5.0) * 0.18, h, lean.y * t * t * 1.6 + cos(t * 4.0) * 0.18))
	var fins := r.randi_range(4, 6)
	var girth := r.randf_range(0.36, 0.5)
	Shapes.tube(st, pts, func(k: int, a: float) -> float:
		var h: float = maxf(0.0, pts[k].y)
		return girth * (1.0 - 0.62 * h / tall) + 0.95 * exp(-h / 0.75) * pow(maxf(0.0, cos(a * fins * 0.5)), 4.0) + 0.03 * sin(a * 7.0 + h), 22, 2.6)
	var tips := []
	for i in 9:
		var from: Vector3 = pts[7 + i % 5]
		var a := i * 2.4 + r.randf()
		var reach := r.randf_range(2.2, 4.2)
		var b := [from]
		for k in range(1, 5):
			var t := k / 4.0
			b.append(from + Vector3(cos(a + t * 0.5) * reach * t, reach * 0.42 * t + sin(t * 5.0) * 0.12, sin(a + t * 0.5) * reach * t))
		Shapes.tube(st, b, func(k: int, _a: float) -> float: return 0.12 * (1.0 - k / 4.6), 7, 1.5)
		tips.append_array([b[2], b[3], b[4]])
	tips.append(pts[12])
	var mesh := st.commit()
	var lf := SurfaceTool.new()
	lf.begin(Mesh.PRIMITIVE_TRIANGLES)
	lf.set_material(Look.foliage("canopy", 0.10))
	for t: Vector3 in tips:
		for i in 3:
			var xf := Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.BACK, r.randf_range(-0.9, 0.9)), t + Vector3(0, -0.25, 0))
			Shapes.leaf(lf, xf, r.randf_range(2.4, 3.6), r.randf_range(2.6, 3.6), r.randf_range(0.7, 1.5), 3, r.randf_range(0.1, 1.0))
	lf.commit(mesh)
	return mesh

func _bark() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Look.tex("bark", "albedo")
	m.normal_enabled = true
	m.normal_texture = Look.tex("bark", "normal")
	m.normal_scale = 1.4
	m.roughness = 0.92
	return m

func _trees() -> void:
	var kinds := [[], [], [], []]
	var spots: Array[Vector2] = []
	for i in 2600:
		var p := Vector2(rng.randf_range(-48, 48), rng.randf_range(-86, 64))
		var need := 3.1 if spots.size() < 230 else 4.0
		if path_distance(p.x, p.y) < 3.3 or p.distance_to(CLEARING) < CLEARING_R + 0.5 or ruin_distance(p.x, p.y) < 6.5:
			continue
		if CACHES.any(func(c: Array) -> bool: return Vector2(c[1].x, c[1].z).distance_to(p) < 2.4):
			continue
		if spots.any(func(q: Vector2) -> bool: return q.distance_to(p) < need):
			continue
		spots.append(p)
		var s := rng.randf_range(0.75, 1.2)
		var pos := Vector3(p.x, height(p.x, p.y) - 0.1, p.y)
		kinds[rng.randi() % 4].append(_spin(pos, s))
		_solid_post(pos, 0.48 * s, 8.0)
	for k in 4:
		_scatter(_tree(100 + k), null, kinds[k])
	# Vines hanging from the canopy
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		Shapes.leaf(st, Transform3D(Basis(Vector3.UP, i * PI / 3.0), Vector3.ZERO), 5.0, 1.5, 0.0, 4, PI / 2)
	var hang := []
	for i in 90:
		var p: Vector2 = spots[rng.randi() % spots.size()] + Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
		var s := rng.randf_range(0.8, 1.5)
		hang.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI).scaled(Vector3(1, 1, 1) * s), Vector3(p.x, height(p.x, p.y) + 5.0 * s + rng.randf_range(2.2, 4.5), p.y)))
	_scatter(st.commit(), Look.foliage("ivy", 0.16), hang, 60.0)

func _plant(leaves: int, length: float, width: float, droop: float, lift: float, spread := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in leaves:
		var a := TAU * i / leaves + rng.randf_range(-0.25, 0.25)
		var b := Basis(Vector3.UP, a) * Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25))
		Shapes.leaf(st, Transform3D(b, b * Vector3(0, 0, -spread)), length * rng.randf_range(0.72, 1.1), width, droop * rng.randf_range(0.8, 1.2), 6, lift + rng.randf_range(-0.2, 0.2))
	return st.commit()

func _undergrowth() -> void:
	# mesh, material, count, nearest the trail, min scale, max scale, distance drawn, casts shadows
	var kinds := [
		[_plant(11, 1.15, 0.52, 1.7, 1.15), Look.foliage("fern", 0.05, 1.0), 1100, 1.6, 0.7, 1.3, 55.0, true],
		[_plant(7, 1.7, 0.62, 1.5, 1.25), Look.foliage("broadleaf", 0.06, 1.0), 520, 2.2, 0.6, 1.35, 70.0, true],
		[_plant(12, 2.7, 0.95, 1.55, 1.2), Look.foliage("palm", 0.09, 0.7), 260, 2.9, 0.7, 1.3, 90.0, true],
		[_plant(5, 0.55, 0.62, 0.35, 1.35), Look.foliage("grass", 0.05, 1.0), 5200, 0.7, 0.6, 1.3, 32.0, false],
	]
	for k in kinds:
		var spots := []
		var tries := 0
		while spots.size() < k[2] and tries < k[2] * 6:
			tries += 1
			var x := rng.randf_range(-44, 44)
			var z := rng.randf_range(-80, 58)
			var open := Vector2(x, z).distance_to(CLEARING) < CLEARING_R - 1.0
			if path_distance(x, z) < k[3] or ruin_distance(x, z) < 0.7:
				continue
			if open and k[2] != 5200 and rng.randf() < 0.86:
				continue
			if noise.get_noise_2d(x * 3.0, z * 3.0 + k[2]) < -0.12 and not open:
				continue
			spots.append(_spin(Vector3(x, height(x, z) - 0.03, z), rng.randf_range(k[4], k[5]), 0.12))
		_scatter(k[0], k[1], spots, k[6], k[7], k[2] > 1000)

func _mesh_of(model: String) -> Mesh:
	var s: Node = load("res://assets/models/%s.glb" % model).instantiate()
	var m: Mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	s.free()
	return m

func _mass(mat: Material, a: Vector3, b: Vector3) -> void:
	# A solid lump of the pyramid between two corners. The dressed blocks sit on its faces.
	var c := (a + b) * 0.5
	var size := (b - a).abs()
	_solid_box(c, size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size - Vector3.ONE * 0.05
	mi.mesh = bm
	mi.material_override = mat
	mi.position = c
	add_child(mi)

## Lays courses of stone along a wall from a to b, facing `out`.
func _courses(into: Array, a: Vector3, b: Vector3, high: float, out: Vector3, course := 1.0) -> void:
	var along := (b - a).normalized()
	var length := a.distance_to(b)
	var rows := maxi(1, roundi(high / course))
	var rh := high / rows
	for r in rows:
		var d := -rng.randf_range(0.0, 0.5)
		while d < length:
			var w := rng.randf_range(1.1, 2.3)
			var lo := maxf(d, 0.0)
			var hi := minf(d + w, length)
			d += w
			if hi - lo < 0.25:
				continue
			var depth := rng.randf_range(0.55, 0.75)
			var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP)).scaled_local(Vector3((hi - lo) * 1.0, rh * 1.0, depth))
			var pos := a + along * (lo + hi) * 0.5 + Vector3(0, (r + 0.5) * rh, 0) + out * rng.randf_range(-0.12, 0.05)
			into[rng.randi() % 4].append(Transform3D(basis * Basis(Vector3.UP, 0.0), pos))

func _pyramid() -> void:
	var core := Look.stone(0.3, Color(0.42, 0.40, 0.38))
	# Tier 1, with a passage at the front and a hall behind it
	_mass(core, Vector3(-20, -1, -46), Vector3(-2, 4, -32))
	_mass(core, Vector3(2, -1, -46), Vector3(20, 4, -32))
	_mass(core, Vector3(-2, 3.4, -46), Vector3(2, 4, -32))
	_mass(core, Vector3(-20, -1, -72), Vector3(-8, 4, -46))
	_mass(core, Vector3(8, -1, -72), Vector3(20, 4, -46))
	_mass(core, Vector3(-8, -1, -72), Vector3(8, 4, -62))
	# Tier 2 wraps the top of the hall; its roof has a broken skylight
	_mass(core, Vector3(-17, 4, -46), Vector3(17, 8, -35))
	_mass(core, Vector3(-17, 4, -69), Vector3(-8, 8, -46))
	_mass(core, Vector3(8, 4, -69), Vector3(17, 8, -46))
	_mass(core, Vector3(-8, 4, -69), Vector3(8, 8, -62))
	# Tier 3 is hollow above the skylight
	for q in [[-14, 14, -66, -58], [-14, 14, -50, -38], [-14, -4, -58, -50], [4, 14, -58, -50]]:
		_mass(core, Vector3(q[0], 7.2, q[2]), Vector3(q[1], 12, q[3]))
	for q in [[-11, 11, -63, -57], [-11, 11, -51, -41], [-11, -3.4, -57, -51], [3.4, 11, -57, -51]]:
		_mass(core, Vector3(q[0], 12, q[2]), Vector3(q[1], 15.5, q[3]))

	var skin := [[], [], [], []]
	for t in [[20.0, -72.0, -32.0, 0.0, 4.0], [17.0, -69.0, -35.0, 4.0, 4.0], [14.0, -66.0, -38.0, 8.0, 4.0], [11.0, -63.0, -41.0, 12.0, 3.5]]:
		var x: float = t[0]
		var y: float = t[3]
		if y == 0.0:
			_courses(skin, Vector3(-x, y, t[2]), Vector3(-2.6, y, t[2]), t[4], Vector3.BACK)
			_courses(skin, Vector3(2.6, y, t[2]), Vector3(x, y, t[2]), t[4], Vector3.BACK)
		else:
			_courses(skin, Vector3(-x, y, t[2]), Vector3(x, y, t[2]), t[4], Vector3.BACK)
		_courses(skin, Vector3(-x, y, t[1]), Vector3(x, y, t[1]), t[4], Vector3.FORWARD)
		_courses(skin, Vector3(-x, y, t[1]), Vector3(-x, y, t[2]), t[4], Vector3.LEFT)
		_courses(skin, Vector3(x, y, t[1]), Vector3(x, y, t[2]), t[4], Vector3.RIGHT)
	# Door frame
	for s: float in [-1.0, 1.0]:
		for i in 3:
			skin[i].append(Transform3D(Basis.from_scale(Vector3(1.1, 1.25, 1.5)), Vector3(s * 2.45, 0.6 + i * 1.22, -31.9)))
	skin[0].append(Transform3D(Basis.from_scale(Vector3(6.6, 1.1, 1.7)), Vector3(0, 4.05, -31.8)))
	# Passage and hall
	for s: float in [-1.0, 1.0]:
		_courses(skin, Vector3(s * 2.1, 0, -46), Vector3(s * 2.1, 0, -32.6), 3.4, Vector3(-s, 0, 0), 0.85)
		_courses(skin, Vector3(s * 8.1, 0, -62), Vector3(s * 8.1, 0, -46), 7.2, Vector3(-s, 0, 0), 1.2)
		_courses(skin, Vector3(s * 2.6, 0, -45.9), Vector3(s * 8.0, 0, -45.9), 7.2, Vector3.FORWARD, 1.2)
	_courses(skin, Vector3(-2.6, 3.6, -45.9), Vector3(2.6, 3.6, -45.9), 3.6, Vector3.FORWARD, 1.2)
	_courses(skin, Vector3(-8, 0, -62.1), Vector3(8, 0, -62.1), 7.2, Vector3.BACK, 1.2)
	# Paving: the approach, the passage, the hall
	for z in range(-62, -26, 2):
		for x in range(-4, 5):
			var w := 1 if z > -46 else 4
			if absi(x) > w or (z > -32 and rng.randf() < 0.25):
				continue
			skin[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)).scaled_local(Vector3(1.9, 0.5, 1.95)), Vector3(x * 1.95, -0.21 + rng.randf_range(-0.03, 0.03), z + 0.9)))
	# Columns in the hall
	for x: float in [-4.6, 4.6]:
		for z: float in [-49.5, -54.0, -58.5]:
			_solid_post(Vector3(x, 0, z), 0.62, 7.2)
			for i in 8:
				skin[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)).scaled_local(Vector3(1.0 + 0.35 * float(i == 0 or i == 7), 0.93, 1.0 + 0.35 * float(i == 0 or i == 7))), Vector3(x, 0.42 + i * 0.92, z)))
	var stone := Look.stone(0.5, Color(1.0, 0.96, 0.86))
	for i in 4:
		_scatter(_mesh_of("block_%d" % i), stone, skin[i])

	# Ivy over the ledges
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-0.5, 0.45]:
		Shapes.leaf(st, Transform3D(Basis.IDENTITY, Vector3(s, 0, 0)), 2.8, 1.4, -0.3, 4, PI / 2)
	var ivy := []
	for t in [[20.0, 4.1, -31.6], [17.0, 8.1, -34.6], [14.0, 12.1, -37.6]]:
		for i in int(t[0] * 1.1):
			var x := rng.randf_range(-t[0], t[0])
			if t[1] > 5.0 or absf(x) > 3.4:
				ivy.append(Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * rng.randf_range(0.6, 1.35)), Vector3(x, t[1] + 0.1, t[2])))
	_scatter(st.commit(), Look.foliage("ivy", 0.05), ivy)

	# Inside: no daylight except the skylight, then alien light
	for q in [[Vector3(4.6, 3.8, 13.4), Vector3(0, 1.7, -39.6)], [Vector3(17, 8, 17), Vector3(0, 3.6, -54)]]:
		var probe := ReflectionProbe.new()
		probe.interior = true
		probe.size = q[0]
		probe.position = q[1]
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = Color("6a5878")
		probe.ambient_color_energy = 0.7
		probe.blend_distance = 0.6
		add_child(probe)
	var shaft := SpotLight3D.new()
	shaft.position = Vector3(0, 14, -53.4)
	shaft.rotation_degrees = Vector3(-90, 0, 0)
	shaft.spot_range = 18.0
	shaft.spot_angle = 17.0
	shaft.light_color = Color("ffe3b0")
	shaft.light_energy = 22.0
	shaft.light_volumetric_fog_energy = 3.0
	shaft.shadow_enabled = true
	add_child(shaft)
	for p in [Vector3(-6.9, 2.6, -54), Vector3(6.9, 2.6, -54), Vector3(1.55, 2.3, -39.5)]:
		_alien_lamp(p)

	artifact = Node3D.new()
	artifact.position = Vector3(0, 2.9, -60)
	add_child(artifact)
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.52 + i * 0.22
		tm.outer_radius = 0.60 + i * 0.22
		ring.mesh = tm
		ring.material_override = Look.surface(Color("6c5a86"), 1.0, 0.25)
		artifact.add_child(ring)
	var heart := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.24
	sp.height = 0.62
	sp.radial_segments = 6
	sp.rings = 2
	heart.mesh = sp
	heart.material_override = Look.glow(Color("ff3f9e"), 5.0)
	artifact.add_child(heart)
	var ol := OmniLight3D.new()
	ol.light_color = Color("ff4fa8")
	ol.light_energy = 5.0
	ol.omni_range = 11.0
	ol.shadow_enabled = true
	artifact.add_child(ol)

func _alien_lamp(p: Vector3) -> void:
	var c := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.42
	s.radial_segments = 6
	s.rings = 2
	c.mesh = s
	c.material_override = Look.glow(Color("38e0c8"), 4.0)
	c.position = p
	add_child(c)
	var l := OmniLight3D.new()
	l.light_color = Color("38e0c8")
	l.light_energy = 2.2
	l.omni_range = 6.5
	l.position = p - Vector3(signf(p.x) * 0.4, 0, 0)
	add_child(l)

## Places one photo-scanned model.
func _scan(file: String, node: String, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _scan_mesh(file, node)
	mi.transform = xf
	add_child(mi)
	return mi

func _scan_mesh(file: String, node: String) -> Mesh:
	var s: Node = load("res://assets/scans/%s/%s.gltf" % [file, file]).instantiate()
	var m: Mesh = (s.find_child(node, true, false) as MeshInstance3D).mesh
	s.free()
	return m

func _dressing() -> void:
	var stone := Look.stone(0.85)
	_boulder_shape = _scan_mesh("boulder_01", "boulder_01").create_convex_shape(true, true)
	# Fallen trunks: x, z, facing, scale
	for q in [[-4.4, 27.0, 0.5, 1.0], [5.6, 14.0, -0.9, 1.15], [-11.0, 3.5, 1.9, 1.1], [11.0, -15.0, 0.3, 1.2], [6.2, 43.0, 2.2, 0.9]]:
		var b := Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * q[3])
		_scan("dead_tree_trunk_02", "dead_tree_trunk_02", Transform3D(b, Vector3(q[0], height(q[0], q[1]) + 0.22, q[1])))
		var tc := CollisionShape3D.new()
		var tb := BoxShape3D.new()
		tb.size = Vector3(3.7, 0.95, 0.75) * q[3]
		tc.shape = tb
		tc.position = Vector3(q[0], height(q[0], q[1]) + 0.32, q[1])
		tc.rotation.y = q[2]
		_solids.add_child(tc)
	for q in [[-15.0, -10.0, 0.4], [15.5, -9.0, 3.3], [-5.0, 37.0, 1.2]]:
		_scan("root_cluster_01", "root_cluster_01", Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], height(q[0], q[1]) - 0.1, q[1])))
	var ferns := {fern_02_a = [], fern_02_b = [], fern_02_c = [], fern_02_d = []}
	for i in 900:
		var x := rng.randf_range(-30, 30)
		var z := rng.randf_range(-31, 56)
		var d := path_distance(x, z)
		if d < 1.1 or d > 13.0 or ruin_distance(x, z) < 0.8 or (Vector2(x, z).distance_to(CLEARING) < CLEARING_R - 2.0 and rng.randf() < 0.7):
			continue
		ferns[ferns.keys()[rng.randi() % 4]].append(_spin(Vector3(x, height(x, z), z), rng.randf_range(1.0, 2.0), 0.1))
	for n: String in ferns:
		_scatter(_scan_mesh("fern_02", n), null, ferns[n], 28.0, false, true)
	for s: float in [-1.0, 1.0]:
		var head := MeshInstance3D.new()
		head.mesh = _mesh_of("statue")
		head.material_override = stone
		head.position = Vector3(s * 7.2, -0.35, -28.6)
		head.rotation.y = -s * 0.22
		head.rotation.z = s * 0.04
		add_child(head)
		_solid_post(head.position, 1.25, 4.6)
	# Fallen columns and masonry give cover in the clearing
	var fallen := [[], [], [], []]
	for p in [Vector3(-5.5, 0, -2), Vector3(6.5, 0, -7), Vector3(-9.5, 0, -14), Vector3(5, 0, -20), Vector3(-3.6, 0, -17)]:
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), 0, -sin(yaw))
		for i in 3:
			var q: Vector3 = p + dir * (i - 1) * 1.05
			fallen[i].append(Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))).scaled_local(Vector3(1.0, 1.15, 1.05)), q + Vector3(0, height(q.x, q.z) + 0.4, 0)))
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3.2, 1.2, 1.05)
		cs.shape = b
		cs.position = p + Vector3(0, 0.4, 0)
		cs.rotation.y = yaw
		_solids.add_child(cs)
	for i in 4:
		_scatter(_mesh_of("block_%d" % i), stone, fallen[i])
	for k in 3:
		var spots := []
		for i in 46:
			var x := rng.randf_range(-40, 40)
			var z := rng.randf_range(-76, 54)
			if path_distance(x, z) < 2.6 or ruin_distance(x, z) < 1.0:
				continue
			var s := rng.randf_range(0.2, 1.15)
			if s > 0.65:
				# Big ones are scanned boulders, each placed singly so distant ones simplify.
				var big := _scan("boulder_01", "boulder_01", _spin(Vector3(x, height(x, z) - 0.12, z), s * 1.7, 0.15))
				var cs := CollisionShape3D.new()
				cs.shape = _boulder_shape
				cs.transform = big.transform
				_solids.add_child(cs)
				continue
			spots.append(_spin(Vector3(x, height(x, z) + 0.05, z), s, 0.3))
			if s > 0.45:
				_solid_post(Vector3(x, height(x, z) - 0.3, z), 0.8 * s, 0.95 * s)
		_scatter(_mesh_of("rock_%d" % k), stone, spots)
	# Drifting pollen
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 4, 45)
	pm.gravity = Vector3(0.02, -0.02, 0)
	pm.initial_velocity_max = 0.15
	pm.direction = Vector3.ONE
	pm.spread = 180.0
	g.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.007, 0.007)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color("fff0c0")
	m.emission_enabled = true
	m.emission = Color("ffe8a0")
	m.emission_energy_multiplier = 0.7
	quad.material = m
	g.draw_pass_1 = quad
	g.amount = 900
	g.lifetime = 14.0
	g.preprocess = 14.0
	g.position = Vector3(0, 4, 4)
	g.visibility_aabb = AABB(Vector3(-30, -8, -50), Vector3(60, 16, 100))
	add_child(g)

func _process(dt: float) -> void:
	if artifact:
		for i in 3:
			artifact.get_child(i).rotation += Vector3(0.5 + i * 0.2, 0.35 * (i - 1), 0.3) * dt
		artifact.get_child(3).rotation.y += dt
		artifact.position.y = 2.9 + sin(Time.get_ticks_msec() * 0.001) * 0.08
