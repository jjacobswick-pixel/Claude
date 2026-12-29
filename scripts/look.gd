class_name Look
## Shared materials.

static var _cache := {}

static func tex(name: String, kind: String) -> Texture2D:
	var path := "res://assets/textures/%s_%s." % [name, kind]
	return load(path + ("jpg" if ResourceLoader.exists(path + "jpg") else "png"))

static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func toon(color := Color.WHITE, vertex_color := false, glow := 0.0, outline := 0.011) -> ShaderMaterial:
	var m := shader("toon", {tint = color, use_vertex_color = vertex_color, glow = glow})
	m.next_pass = shader("outline", {width = outline})
	return m

## Machined surfaces for the realistic gun.
static func surface(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var key := [color, metallic, rough]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = tex("metal", "albedo")
		m.metallic = metallic
		m.roughness = rough
		m.roughness_texture = tex("metal", "albedo")
		m.normal_enabled = true
		m.normal_texture = tex("metal", "normal")
		m.normal_scale = 0.35
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 5.0
		_cache[key] = m
	return _cache[key]

static func glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func stone(moss := 0.6, tint := Color.WHITE, scale := 0.33) -> ShaderMaterial:
	return shader("stone", {albedo_map = tex("stone", "albedo"), normal_map = tex("stone", "normal"), moss_map = tex("moss", "albedo"), vary_map = tex("vary", "albedo"), moss_amount = moss, stone_tint = tint, scale = scale})

static func foliage(name: String, sway := 0.05, brush := 0.0) -> ShaderMaterial:
	var key := [name, sway, brush]
	if not _cache.has(key):
		_cache[key] = shader("foliage", {albedo_map = tex(name, "albedo"), normal_map = tex(name, "normal"), sway = sway, brush = brush})
	return _cache[key]

static func sound(name: String) -> AudioStream:
	return load("res://assets/sounds/%s.wav" % name)
