class_name Effects
## Short-lived sparks, tracers and sounds.

static func burst(at: Vector3, color: Color, amount := 14, speed := 4.0, size := 0.035, life := 0.45, dir := Vector3.UP, glow := false) -> void:
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = 55.0
	pm.initial_velocity_min = speed * 0.3
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -7, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color * 2.5
	q.material = m
	g.draw_pass_1 = q
	g.amount = amount
	g.lifetime = life
	g.one_shot = true
	g.explosiveness = 0.95
	Game.main.add_child(g)
	g.global_position = at
	g.emitting = true
	Game.main.get_tree().create_timer(life + 0.3, false).timeout.connect(g.queue_free)

static func tracer(a: Vector3, b: Vector3, color: Color) -> void:
	var len := a.distance_to(b)
	if len < 1.0:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, minf(len, 5.0))
	mi.mesh = bm
	mi.material_override = Look.glow(color, 5.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.main.add_child(mi)
	mi.global_position = a
	mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	var t := mi.create_tween()
	t.tween_property(mi, "global_position", b, len / 220.0)
	t.tween_callback(mi.queue_free)

static func sound(name: String, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = Look.sound(name)
	p.volume_db = volume
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.unit_size = 9.0
	Game.main.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
