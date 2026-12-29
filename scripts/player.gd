class_name Player
extends CharacterBody3D
## First-person movement, shooting, and the gun you are carrying.

signal changed
signal hurt(from: Vector3)
signal hit_confirmed(kill: bool)

const WALK := 3.6
const RUN := 6.0

var health := 100.0
var medicine := 2
var reserve := 150
var rounds := 30
var build := Parts.starting_build()
var pack: Array[String] = [] ## Parts carried but not fitted.
var stats := Parts.stats(build)

var camera := Camera3D.new()
var gun: Gun
var aim := 0.0 ## 0 at the hip, 1 down the sights.
var reloading := 0.0
var sensitivity := 0.0022
var near_cache: Cache

var _rig := Node3D.new()
var _arms := {}
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _cool := 0.0
var _kick := 0.0
var _kick_side := 0.0
var _climb := 0.0
var _sway := Vector2.ZERO
var _bob := 0.0
var _crouch := 0.0
var _heat := 0.0 ## Grows with sustained fire and widens the spread.
var _shape := CapsuleShape3D.new()
var _step := 0.0
var _heal := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	_shape.radius = 0.32
	_shape.height = 1.8
	var cs := CollisionShape3D.new()
	cs.shape = _shape
	cs.position.y = 0.9
	add_child(cs)
	camera.position.y = 1.68
	camera.near = 0.02
	camera.far = 220.0
	add_child(camera)
	camera.add_child(_rig)
	_rig.position = Vector3(0.155, -0.185, -0.45)
	gun = Gun.make(build)
	_rig.add_child(gun)
	_make_arms()
	_flash = OmniLight3D.new()
	_flash.light_color = Color("ffc070")
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	gun.add_sibling(_flash)
	_flash_mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.16
	_flash_mesh.mesh = s
	_flash_mesh.rotation.x = PI / 2
	_flash_mesh.visible = false
	_rig.add_child(_flash_mesh)

## The strongman's own forearms, in realistic skin and metal to match the world.
func _make_arms() -> void:
	var scene: Node = load("res://assets/models/hero.glb").instantiate()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.albedo_color = Color(0.80, 0.74, 0.70)
	skin.roughness = 0.58
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.12
	for n in ["fore_l", "fore_r"]:
		var mi := MeshInstance3D.new()
		mi.mesh = (scene.find_child(n, true, false) as MeshInstance3D).mesh
		mi.material_override = skin
		mi.scale = Vector3.ONE * 0.68
		gun.add_sibling(mi)
		# Carries on past the elbow, out of view.
		var upper := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.066
		cap.height = 0.7
		upper.mesh = cap
		upper.position.y = 0.29
		var plain: StandardMaterial3D = skin.duplicate()
		plain.vertex_color_use_as_albedo = false
		plain.albedo_color = Color("de8e58") * Color(0.80, 0.74, 0.70)
		upper.material_override = plain
		mi.add_child(upper)
		_arms[n] = mi
	scene.free()

## Aims a forearm so that its fist rests at `hand`, coming from `elbow`.
func _place_arm(n: String, elbow: Vector3, hand: Vector3, roll: float) -> void:
	var mi: MeshInstance3D = _arms[n]
	var y := (elbow - hand).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	mi.basis = (Basis(x, y, x.cross(y)) * Basis(Vector3.UP, roll)).scaled(Vector3.ONE * 0.68)
	mi.position = hand + y * 0.355 * 0.68

func fit(slot: String, id: String) -> void:
	if build.has(slot):
		pack.append(build[slot])
		build.erase(slot)
	if id:
		pack.erase(id)
		build[slot] = id
	stats = Parts.stats(build)
	if rounds > stats.rounds:
		reserve += rounds - int(stats.rounds)
		rounds = int(stats.rounds)
	gun.rebuild(build)
	reloading = 0.0
	changed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = sensitivity / lerpf(1.0, stats.zoom, aim)
		rotation.y -= e.relative.x * s
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * s, -1.45, 1.45)
		_sway += e.relative * 0.00035

func _physics_process(dt: float) -> void:
	if health <= 0.0:
		return
	var dir := Input.get_vector("left", "right", "forward", "back")
	var crouch := Input.is_action_pressed("crouch")
	var running := Input.is_action_pressed("run") and dir.y < -0.5 and not crouch and aim < 0.3 and reloading <= 0.0
	_crouch = move_toward(_crouch, 1.0 if crouch else 0.0, dt * 6.0)
	_shape.height = 1.8 - 0.65 * _crouch
	(get_child(0) as CollisionShape3D).position.y = _shape.height * 0.5
	var speed: float = (RUN if running else WALK) * stats.speed * lerpf(1.0, 0.55, maxf(aim, _crouch))
	var want := transform.basis * Vector3(dir.x, 0, dir.y) * speed
	var grip := 11.0 if is_on_floor() else 2.5
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, grip * dt))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, grip * dt))
	velocity.y -= 16.0 * dt
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = 5.4
	move_and_slide()
	var ground := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		_step += ground * dt
		if _step > (2.5 if running else 1.7):
			_step = 0.0
			Effects.sound("step", global_position, -8.0 if crouch else -2.0)
	_bob += ground * dt * 2.3
	_find_cache()
	_shooting(dt, running)
	_animate(dt, running, ground)
	for n in ["fern", "broadleaf", "grass"]:
		Look.foliage(n, 0.06 if n == "broadleaf" else 0.05, 1.0).set_shader_parameter("player_pos", global_position)
	Look.foliage("palm", 0.09, 0.7).set_shader_parameter("player_pos", global_position)

func _find_cache() -> void:
	near_cache = null
	var best := 2.3
	for c: Cache in get_tree().get_nodes_in_group("caches"):
		var d := c.global_position.distance_to(global_position)
		if c.part == "" and d < 1.4:
			_take(c)
		elif d < best:
			best = d
			near_cache = c
	if near_cache and Input.is_action_just_pressed("use"):
		_take(near_cache)

func _take(c: Cache) -> void:
	if c.part:
		pack.append(c.part)
		Effects.sound("pickup", c.global_position)
		Game.main.say("Found: %s. Press Tab to fit it." % c.label())
	else:
		reserve += c.ammo
		medicine += c.medicine
		Effects.sound("attach", c.global_position, -4.0)
		Game.main.say("Picked up %s." % c.label())
	c.remove_from_group("caches")
	c.queue_free()
	near_cache = null
	changed.emit()

func _shooting(dt: float, running: bool) -> void:
	_cool -= dt
	_heat = move_toward(_heat, 0.0, dt * 1.6)
	var aiming := Input.is_action_pressed("aim") and not running and reloading <= 0.0
	aim = move_toward(aim, 1.0 if aiming else 0.0, dt / stats.aim_time)
	if Input.is_action_just_pressed("heal") and medicine > 0 and health < 100.0 and _heal <= 0.0:
		medicine -= 1
		_heal = 40.0
		Effects.sound("attach", global_position, -6.0, 0.7)
		changed.emit()
	if _heal > 0.0:
		var h := minf(_heal, dt * 30.0)
		_heal -= h
		health = minf(100.0, health + h)
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0:
			var n := mini(int(stats.rounds) - rounds, reserve)
			rounds += n
			reserve -= n
			changed.emit()
		return
	var wants := Input.is_action_pressed("fire")
	if (Input.is_action_just_pressed("reload") and rounds < stats.rounds or wants and rounds == 0 and _cool <= 0.0) and reserve > 0:
		reloading = stats.reload
		Effects.sound("reload", global_position, 0.0, 1.5 / stats.reload)
	elif wants and rounds == 0 and Input.is_action_just_pressed("fire"):
		Effects.sound("dry", global_position)
	elif wants and rounds > 0 and _cool <= 0.0 and not running:
		_fire()

func _fire() -> void:
	_cool = 1.0 / stats.rate
	rounds -= 1
	var tint: Color = Parts.ELEMENT_COLORS.get(stats.element, Color("ffd890"))
	var moving := Vector2(velocity.x, velocity.z).length()
	var cone: float = stats.spread * lerpf(0.030 + moving * 0.004, 0.0022, aim) + _heat * 0.012 * stats.recoil
	var a := randf() * TAU
	var r := sqrt(randf()) * cone
	var dir := (-camera.global_basis.z + camera.global_basis.x * cos(a) * r + camera.global_basis.y * sin(a) * r).normalized()
	var from := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 160.0, 1 | 4, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if hit else from + dir * 160.0
	var muzzle := gun.to_global(Vector3(0, Gun.BORE, gun.muzzle_z - 0.05))
	Effects.tracer(muzzle, end, tint)
	if hit:
		if hit.collider is Brute:
			var kill: bool = hit.collider.take_hit(stats, end, dir)
			hit_confirmed.emit(kill)
			Effects.burst(end, Color("ff4fb0"), 16, 4.5, 0.05, 0.4, hit.normal, true)
		else:
			Effects.burst(end, Color("8f8468"), 14, 3.2, 0.035, 0.5, hit.normal)
			if stats.element:
				Effects.burst(end, tint, 8, 2.0, 0.03, 0.35, hit.normal, true)
	get_tree().call_group("brutes", "hear", global_position, stats.noise)
	Effects.sound("shot_quiet" if stats.noise < 20.0 else "shot", muzzle, 3.0, 1.0 if stats.noise < 30.0 else 0.85)
	var up: float = 0.0105 * stats.recoil * lerpf(1.0, 0.8, aim) * lerpf(1.0, 0.8, _crouch)
	camera.rotation.x = minf(camera.rotation.x + up, 1.45)
	_climb += up * 0.55
	rotation.y += randf_range(-0.5, 0.5) * up
	_kick = minf(_kick + 0.55 * stats.recoil, 1.6)
	_kick_side = randf_range(-1.0, 1.0)
	_heat = minf(_heat + 0.18, 1.0)
	_flash.light_energy = 0.8 if stats.noise < 20.0 else 4.0
	_flash_mesh.visible = stats.noise >= 20.0
	_flash_mesh.material_override = Look.glow(tint, 9.0)
	_flash_mesh.scale = Vector3.ONE * randf_range(0.7, 1.5)
	changed.emit()

func _animate(dt: float, running: bool, ground: float) -> void:
	_kick = lerpf(_kick, 0.0, minf(1.0, dt * 13.0))
	var back := minf(_climb, dt * 0.16)
	_climb -= back
	camera.rotation.x -= back * float(not Input.is_action_pressed("fire"))
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 9.0)).limit_length(0.05)
	_flash.light_energy = lerpf(_flash.light_energy, 0.0, minf(1.0, dt * 30.0))
	if _cool < 1.0 / stats.rate - 0.035:
		_flash_mesh.visible = false
	var e := smoothstep(0.0, 1.0, aim)
	var hip := Vector3(0.155, -0.185, -0.45)
	var sights := Vector3(0, -gun.eye_height, -0.13 if build.get("sight") == "sight_scope" else -0.19)
	var bob := Vector3(sin(_bob) * 0.011, -absf(cos(_bob)) * 0.012, 0) * minf(ground / WALK, 1.6) * lerpf(1.0, 0.10, e)
	var breath := Vector3(sin(Time.get_ticks_msec() * 0.0011), cos(Time.get_ticks_msec() * 0.0017), 0) * lerpf(0.0022, 0.0004, e)
	var pos := hip.lerp(sights, e) + bob + breath + Vector3(-_sway.x, _sway.y, 0) * lerpf(0.5, 0.12, e) + Vector3(0, 0.004, 0.034) * _kick
	var rot := Vector3(_kick * lerpf(0.05, 0.008, e) - _sway.y * 0.5, _sway.x * 0.8 + _kick_side * _kick * 0.008, _sway.x * 0.9) * lerpf(1.0, 0.35, e)
	if running:
		pos += Vector3(-0.05, -0.05, 0.05)
		rot += Vector3(-0.35, 0.75, 0.1)
	# Drop the gun out of the way when something is right in front of it.
	var ahead := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * 0.95, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(ahead)
	if wall:
		var close := 1.0 - camera.global_position.distance_to(wall.position) / 0.95
		pos += Vector3(0, -0.06, 0.24) * close
		rot.x += 0.7 * close
	var load_t := 0.0
	if reloading > 0.0:
		load_t = 1.0 - reloading / stats.reload
		var tip := sin(PI * clampf(load_t * 1.15, 0.0, 1.0))
		rot += Vector3(0.25, 0.1, -0.45) * tip
		pos += Vector3(-0.03, 0.01, 0) * tip
	var k := minf(1.0, dt * 16.0)
	_rig.position = _rig.position.lerp(pos, k if e < 1.0 or reloading > 0.0 else minf(1.0, dt * 30.0))
	_rig.quaternion = _rig.quaternion.slerp(Quaternion.from_euler(rot), k)
	# Hands: right on the grip, left on the foregrip, except when it fetches a magazine.
	var drop := smoothstep(0.10, 0.30, load_t) * (1.0 - smoothstep(0.42, 0.62, load_t))
	if gun.mag_node:
		gun.mag_node.position = Vector3(0, -0.42, 0.10) * drop
		gun.mag_node.rotation.x = -0.6 * drop
	_place_arm("fore_r", Vector3(0.20, -0.33, 0.36), Vector3(0.006, -0.078, 0.092), 2.4)
	var rest_hand := Vector3(0, -0.030, -0.27)
	if build.get("grip") == "grip_post":
		rest_hand = Vector3(0, -0.055, -0.288)
	elif build.get("grip") == "grip_angled":
		rest_hand = Vector3(0, -0.042, -0.275)
	var busy := smoothstep(0.05, 0.2, load_t) * (1.0 - smoothstep(0.68, 0.85, load_t))
	var hand := rest_hand.lerp(Vector3(-0.01, -0.17, -0.10) + Vector3(0, -0.42, 0.10) * drop, busy)
	_place_arm("fore_l", Vector3(-0.26, -0.34, 0.02), hand, 0.9)
	_flash.position = Vector3(0, Gun.BORE, gun.muzzle_z - 0.15)
	_flash_mesh.position = Vector3(0, Gun.BORE, gun.muzzle_z - 0.12)
	camera.fov = lerpf(74.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(37.0)) / stats.zoom)), e) + (5.0 if running else 0.0) * (1.0 - e)
	camera.position.y = lerpf(1.68, 1.08, _crouch) + sin(_bob * 2.0) * 0.012 * minf(ground / WALK, 1.6)

func damage(amount: float, from: Vector3) -> void:
	if health <= 0.0:
		return
	health -= amount
	_heal = 0.0
	hurt.emit(from)
	Effects.sound("hit", global_position, 2.0, 0.8)
	camera.rotation.z = randf_range(-0.06, 0.06)
	create_tween().tween_property(camera, "rotation:z", 0.0, 0.3)
	if health <= 0.0:
		Game.main.player_died()
	changed.emit()
