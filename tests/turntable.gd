extends SceneTree
func _initialize() -> void:
	var root3 := Node3D.new(); root.add_child(root3)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("8a93a8"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5; we.environment = e; root3.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.shadow_enabled = true; root3.add_child(l)
	var x := -1.0
	for m in ["hero", "brute"]:
		var f := Figure.make(m); f.position = Vector3(x * 0.75, 0, 0); f.rotation.y = 0.35; root3.add_child(f); x += 2.0
		f.pose({arm_l = Vector3(-0.2, 0, 0.35), arm_r = Vector3(-0.3, 0, -0.35), fore_l = Vector3(-0.7, 0, 0), fore_r = Vector3(-0.9, 0, 0), thigh_l = Vector3(0, 0, 0.14), thigh_r = Vector3(0, 0, -0.14)}, 1.0)
	var full := {barrel = "barrel_bone", mag = "mag_drum", stock = "stock_heavy", muzzle = "muzzle_maw", sight = "sight_eye", grip = "grip_post", core = "core_ember"}
	var plain := {barrel = "barrel_field", mag = "mag_box", stock = "stock_wire", muzzle = "muzzle_quiet", sight = "sight_scope", grip = "grip_angled"}
	var y := 1.75
	for b in [[plain, false], [full, false], [full, true], [Parts.starting_build(), false]]:
		var g := Gun.make(b[0], b[1]); g.position = Vector3(2.6, y, 0); g.rotation_degrees = Vector3(0, -70, 0); g.scale = Vector3.ONE * 1.35; root3.add_child(g); y -= 0.52
	var c := Camera3D.new(); c.position = Vector3(0.1, 1.15, 3.6); c.fov = 36; root3.add_child(c); c.make_current()
	for i in 12: await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); quit()
