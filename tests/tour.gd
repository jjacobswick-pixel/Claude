extends Node
## Takes screenshots around the level. godot --path . -- tour <folder> [names,comma,separated]
const SHOTS := {
	start = [Vector3(1.5, 0, 48), 0.0, 0.0], trail = [Vector3(3.5, 0, 33), 0.35, 0.02], clearing = [Vector3(1, 0, 7), 0.0, 0.06],
	temple = [Vector3(-3, 0, -13), -0.12, 0.12], hall = [Vector3(0, 0, -44), 0.0, 0.02], look_back = [Vector3(0, 0, -30), PI, 0.0],
}
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_go.call_deferred(a[1], a[2].split(",") if a.size() > 2 else PackedStringArray(SHOTS.keys()))

func snap(folder: String, n: String, frames := 4) -> void:
	for i in frames: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, n])
	print("shot ", n, "  triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _go(folder: String, names: PackedStringArray) -> void:
	var m := Game.main
	var p := Game.player
	m.set_quality(1)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = 1.0
	for n in names:
		if SHOTS.has(n):
			for b in get_tree().get_nodes_in_group("brutes"): b.set_physics_process(false)
			var s: Array = SHOTS[n]
			p.position = s[0] + Vector3(0, m.world.height(s[0].x, s[0].z) + 0.1, 0)
			p.rotation.y = s[1]; p.camera.rotation.x = s[2]
			await snap(folder, n)
		elif n == "menu":
			m.hud.show_menu(true)
			await snap(folder, n)
		elif n == "brute":
			p.position = Vector3(0, 0.1, -2); p.rotation.y = 0; p.camera.rotation.x = 0.02
			var b: Brute = get_tree().get_nodes_in_group("brutes")[0]
			b.set_physics_process(true); b.global_position = Vector3(-0.9, 0.2, -5.4); b.wake()
			await snap(folder, n, 5)
		elif n == "ads":
			p.fit("sight", "sight_dot"); p.fit("grip", "grip_angled")
			p.position = Vector3(0, 0.1, 2); p.rotation.y = 0; p.camera.rotation.x = 0.03
			Input.action_press("aim"); p.aim = 0.95
			await snap(folder, n, 5); Input.action_release("aim")
		elif n == "loaded":
			p.build = {barrel = "barrel_bone", mag = "mag_drum", stock = "stock_heavy", muzzle = "muzzle_maw", sight = "sight_eye", grip = "grip_post", core = "core_ember"}
			p.fit("core", "core_ember"); p.position = Vector3(0, 0.1, 4); p.rotation.y = 0; p.camera.rotation.x = 0.05; p.aim = 0.0
			await snap(folder, n, 5)
		elif n == "inventory":
			p.build = {barrel = "barrel_bone", mag = "mag_drum", stock = "stock_wire", muzzle = "muzzle_maw", sight = "sight_scope", core = "core_ember"}
			p.stats = Parts.stats(p.build)
			p.pack.assign(["sight_eye", "grip_post", "barrel_field", "mag_box", "stock_heavy", "core_frost", "muzzle_quiet", "grip_angled"])
			m.inventory.toggle()
			m.inventory._describe("stock_heavy", "")
			await snap(folder, n, 6)
	get_tree().quit()
