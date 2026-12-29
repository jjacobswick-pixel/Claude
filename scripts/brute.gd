class_name Brute
extends CharacterBody3D
## A hulking, hand-painted enemy: it stalks, charges, swings a club, and hurls alien fire.

enum {IDLE, CHASE, SWING, CHARGE, THROW, STAGGER, DEAD}

var champion := false
var max_health := 280.0
var health := 280.0
var state := IDLE
var t := 0.0
var home := Vector3.ZERO

var burn := 0.0
var chill := 0.0
var frozen := 0.0
var poison := 0
var poison_time := 0.0

var fig: Figure
var _xray: ShaderMaterial
var _club: Node3D
var _orb: MeshInstance3D
var _gait := 0.0
var _hit_done := false
var _throw_wait := 2.0
var _charge_wait := 3.0
var _stagger_pool := 0.0
var _seen := Vector3.ZERO
var _lost := 0.0
var _knock := Vector3.ZERO
var _tick := 0.0
var _swing_side := 1
var _flash := 0.0
var _dir := Vector3.ZERO

func _ready() -> void:
	add_to_group("brutes")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	home = global_position
	var size := 1.5 if champion else 1.18
	if champion:
		max_health = 950.0
		health = max_health
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40 * size
	cap.height = 2.0 * size
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = 1.0 * size
	add_child(cs)
	fig = Figure.make("brute", 0.010, Color(1.25, 0.55, 0.62) if champion else Color.WHITE)
	fig.scale = Vector3.ONE * size
	add_child(fig)
	_club = load("res://assets/models/club.glb").instantiate()
	for m: MeshInstance3D in _club.find_children("*", "MeshInstance3D", true, false):
		m.material_override = fig.skins[0]
	_club.position = Vector3(0, -0.36, 0.0)
	_club.rotation.x = PI / 2
	fig.hold("fore_r", _club)
	_orb = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	_orb.mesh = s
	_orb.material_override = Look.glow(Color("ff4fb0"), 4.0)
	_orb.position = Vector3(0, -0.52, 0.05)
	_orb.visible = false
	fig.hold("fore_l", _orb)
	_xray = Look.shader("xray")
	fig.skins[0].next_pass.next_pass = _xray
	rotation.y = randf() * TAU
	t = randf() * 3.0

func hear(at: Vector3, reach: float) -> void:
	if state == IDLE and global_position.distance_to(at) < reach:
		wake()

func wake() -> void:
	if state != IDLE:
		return
	state = CHASE
	_seen = Game.player.global_position
	_lost = 0.0
	Effects.sound("roar", global_position + Vector3.UP * 2.0, 4.0, 0.8 if champion else 1.0)

func sees_player() -> bool:
	var a := global_position + Vector3.UP * 1.9
	var b := Game.player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Returns true if this hit was the killing blow.
func take_hit(s: Dictionary, at: Vector3, dir: Vector3) -> bool:
	if state == DEAD:
		return false
	var amount: float = s.damage
	var local := fig.to_local(at)
	if local.y > 1.66:
		amount *= 2.2
		Effects.burst(at, Color("fff2c8"), 12, 5.0, 0.05, 0.4, -dir, true)
	if frozen > 0.0:
		amount *= 1.5
	match s.element:
		"ember": burn = 3.0
		"frost":
			chill += 1.0
			if chill >= (14.0 if champion else 7.0):
				chill = 0.0
				frozen = 1.0 if champion else 2.2
				Effects.sound("attach", at, 4.0, 1.6)
		"venom":
			poison = mini(poison + 1, 8)
			poison_time = 4.0
	_flash = 0.8
	_knock += Vector3(dir.x, 0, dir.z).normalized() * (0.5 + s.knock) * (0.3 if champion else 1.0)
	_stagger_pool += amount
	Effects.sound("hit", at, -3.0)
	wake()
	_seen = Game.player.global_position
	_lost = 0.0
	return _lose(amount)

func _lose(amount: float) -> bool:
	health -= amount
	if health <= 0.0:
		_die()
		return true
	if _stagger_pool > max_health * 0.38 and state != STAGGER:
		_stagger_pool = 0.0
		state = STAGGER
		t = 0.0
		_orb.visible = false
		Effects.sound("grunt", global_position + Vector3.UP * 2.0, 3.0)
	return false

func _die() -> void:
	state = DEAD
	t = 0.0
	collision_layer = 0
	collision_mask = 1
	remove_from_group("brutes")
	_orb.visible = false
	Effects.sound("death", global_position + Vector3.UP * 1.5, 4.0, 0.8 if champion else 1.0)
	var c := Cache.of_supply(randi_range(25, 45) if not champion else 90, int(champion or randf() < 0.4))
	Game.main.add_child.call_deferred(c)
	c.position = global_position + Vector3(0.7, 0.05, 0.3)
	Game.main.brute_died(self)

func _physics_process(dt: float) -> void:
	t += dt
	_flash = move_toward(_flash, 0.0, dt * 6.0)
	fig.set_all("flash", _flash)
	_knock = _knock.lerp(Vector3.ZERO, minf(1.0, dt * 7.0))
	if state == DEAD:
		_dead(dt)
		return
	_ailments(dt)
	var p := Game.player
	_xray.set_shader_parameter("amount", p.aim if p.stats.xray else 0.0)
	if frozen > 0.0:
		velocity = Vector3(0, velocity.y - 16.0 * dt, 0)
		move_and_slide()
		return
	var slow := 1.0 - clampf(chill * 0.08, 0.0, 0.45)
	var to := p.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var sight := sees_player()
	if sight and state != IDLE:
		_seen = p.global_position
		_lost = 0.0
	else:
		_lost += dt
	_throw_wait -= dt
	_charge_wait -= dt
	var go := Vector3.ZERO
	match state:
		IDLE:
			_pose_idle(dt)
			var facing := global_basis.z.dot(to.normalized())
			var range_ := 15.0 if p._crouch < 0.5 else 8.0
			if p.health > 0.0 and sight and (d < 4.0 or (d < range_ and facing > 0.1)):
				wake()
		CHASE:
			if p.health <= 0.0 or _lost > 9.0:
				state = IDLE
			var target := _seen - global_position
			target.y = 0.0
			if d < 2.1 * fig.scale.x and sight:
				_begin(SWING)
				_swing_side = -_swing_side
			elif sight and d > 5.0 and d < 11.0 and _charge_wait <= 0.0:
				_begin(CHARGE)
				Effects.sound("grunt", global_position + Vector3.UP * 2.0, 4.0, 0.8)
			elif sight and d > 7.0 and _throw_wait <= 0.0:
				_begin(THROW)
			elif target.length() > 0.8:
				go = _steer(target.normalized()) * (3.9 if champion else 3.5) * slow
			_face(target if target.length() > 0.8 else to, dt * 6.0)
			_pose_walk(dt, go.length())
		SWING:
			_swing(dt, to, d, slow)
			go = to.normalized() * (2.2 if t > 0.28 and t < 0.58 and d > 1.3 else 0.0)
		CHARGE:
			if t < 0.65:
				_face(to, dt * 8.0)
				_dir = to.normalized()
				fig.pose({torso = Vector3(0.55, 0, 0), head = Vector3(-0.4, 0, 0), arm_r = Vector3(0.9, 0, -0.4), arm_l = Vector3(0.9, 0, 0.4), fore_r = Vector3(-0.9, 0, 0), fore_l = Vector3(-0.9, 0, 0), thigh_l = Vector3(-0.7, 0, 0), shin_l = Vector3(0.9, 0, 0), thigh_r = Vector3(0.3, 0, 0)}, dt * 9.0)
			else:
				go = _dir * 10.5 * slow
				_pose_walk(dt, 9.0)
				fig.pose({torso = Vector3(0.6, 0, 0), head = Vector3(-0.45, 0, 0)}, 0.0)
				if d < 1.5 * fig.scale.x and not _hit_done:
					_hit_done = true
					p.damage(30.0 if champion else 24.0, global_position)
					p.velocity += _dir * 9.0 + Vector3.UP * 3.0
					Effects.sound("slam", p.global_position)
				if t > 1.45 or is_on_wall() or _hit_done:
					_charge_wait = randf_range(5.0, 8.0)
					_begin(CHASE if _hit_done or not is_on_wall() else STAGGER)
		THROW:
			_face(to, dt * 7.0)
			_orb.visible = t < 0.75
			if t < 0.75:
				fig.pose({arm_l = Vector3(-2.7, 0, 0.3), fore_l = Vector3(-0.8, 0, 0), torso = Vector3(-0.2, 0.4, 0), arm_r = Vector3(0.3, 0, -0.5), thigh_l = Vector3(-0.3, 0, 0.1), thigh_r = Vector3(0.3, 0, -0.1), shin_r = Vector3(0.3, 0, 0)}, dt * 8.0)
				_orb.scale = Vector3.ONE * clampf(t * 1.6, 0.1, 1.2)
			else:
				if not _hit_done:
					_hit_done = true
					Orb.throw(_orb.global_position, p.global_position + Vector3.UP * 1.1 + p.velocity * d / 26.0, champion)
				fig.pose({arm_l = Vector3(-0.9, 0, 0.1), torso = Vector3(0.35, -0.4, 0)}, dt * 18.0)
				if t > 1.15:
					_throw_wait = randf_range(3.0, 5.5) * (0.6 if champion else 1.0)
					_begin(CHASE)
		STAGGER:
			fig.pose({torso = Vector3(-0.45, 0.3, 0.15), head = Vector3(-0.35, 0, 0.2), arm_l = Vector3(-0.5, 0, 1.1), arm_r = Vector3(-0.3, 0, -1.0), fore_l = Vector3(-0.7, 0, 0), fore_r = Vector3(-0.5, 0, 0), thigh_r = Vector3(0.4, 0, 0), shin_r = Vector3(0.6, 0, 0)}, dt * 12.0)
			if t > 0.9:
				_begin(CHASE)
	velocity.x = lerpf(velocity.x, go.x, minf(1.0, dt * 9.0)) + _knock.x * dt * 40.0
	velocity.z = lerpf(velocity.z, go.z, minf(1.0, dt * 9.0)) + _knock.z * dt * 40.0
	velocity.y -= 16.0 * dt
	move_and_slide()

func _begin(s: int) -> void:
	state = s
	t = 0.0
	_hit_done = false
	_orb.visible = false

func _ailments(dt: float) -> void:
	burn = maxf(0.0, burn - dt)
	frozen = maxf(0.0, frozen - dt)
	chill = maxf(0.0, chill - dt * 0.8)
	poison_time -= dt
	if poison_time <= 0.0:
		poison = 0
	var c := Color(0, 0, 0, 0)
	if frozen > 0.0:
		c = Color("7fdcff", 2.4)
	elif burn > 0.0:
		c = Color("ff7a2a", 0.9 + 0.4 * sin(t * 30.0))
	elif poison > 0:
		c = Color("a6f03c", 0.2 + poison * 0.12)
	elif chill > 0.0:
		c = Color("7fdcff", chill * 0.12)
	fig.set_all("status_color", c)
	_tick += dt
	if _tick > 0.4:
		_tick = 0.0
		if burn > 0.0:
			Effects.burst(global_position + Vector3(randf_range(-0.4, 0.4), randf_range(0.6, 2.0), randf_range(-0.4, 0.4)), Color("ff8a3c"), 8, 2.5, 0.07, 0.5, Vector3.UP, true)
			_lose(6.0)
		if poison > 0 and state != DEAD:
			_lose(poison * 1.5)

func _face(to: Vector3, k: float) -> void:
	if to.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, k))

## Feels ahead and turns aside for trees, walls and fallen stone.
func _steer(want: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var dir := want.rotated(Vector3.UP, turn * (1.0 if get_instance_id() % 2 else -1.0))
		var side := dir.cross(Vector3.UP) * 0.42
		var free := true
		for s: float in [-1.0, 1.0]:
			var q := PhysicsRayQueryParameters3D.create(from + side * s, from + side * s + dir * 2.0, 1)
			if not space.intersect_ray(q).is_empty():
				free = false
				break
		if free:
			return dir
	return want

func _swing(dt: float, to: Vector3, d: float, slow: float) -> void:
	var windup := 0.42 / slow
	if t < windup:
		_face(to, dt * 7.0)
		fig.pose({arm_r = Vector3(-2.8, 0, -0.35), fore_r = Vector3(-0.9, 0, 0), torso = Vector3(-0.25, -0.5 * _swing_side, 0), arm_l = Vector3(-0.6, 0, 0.5), fore_l = Vector3(-1.2, 0, 0), thigh_l = Vector3(-0.4, 0, 0.1), shin_l = Vector3(0.4, 0, 0), thigh_r = Vector3(0.25, 0, -0.1)}, dt * 11.0)
	else:
		if t - dt < windup:
			Effects.sound("swing", global_position + Vector3.UP * 1.5, 2.0)
		fig.pose({arm_r = Vector3(-0.35, 0, -0.1), fore_r = Vector3(-0.15, 0, 0), torso = Vector3(0.65, 0.45 * _swing_side, 0), head = Vector3(-0.35, 0, 0), arm_l = Vector3(0.6, 0, 0.5), thigh_l = Vector3(-0.6, 0, 0.1), shin_l = Vector3(0.5, 0, 0), thigh_r = Vector3(0.4, 0, -0.1), shin_r = Vector3(0.3, 0, 0)}, dt * 22.0)
		if t > windup + 0.13 and not _hit_done:
			_hit_done = true
			Effects.sound("slam", global_position, -2.0)
			if d < 2.5 * fig.scale.x and global_basis.z.dot(to.normalized()) > 0.35:
				Game.player.damage(28.0 if champion else 19.0, global_position)
				Game.player.velocity += to.normalized() * 5.0
	if t > windup + (0.45 if champion else 0.62):
		_begin(CHASE)

func _pose_idle(dt: float) -> void:
	var b := sin(t * 1.6) * 0.04
	fig.pose({torso = Vector3(0.10 + b, sin(t * 0.4) * 0.2, 0), head = Vector3(0, sin(t * 0.6) * 0.5, 0), arm_l = Vector3(0.05, 0, 0.32 + b), arm_r = Vector3(-0.25, 0, -0.34 - b), fore_l = Vector3(-0.35, 0, 0), fore_r = Vector3(-0.55, 0, 0), thigh_l = Vector3(0, 0, 0.13), thigh_r = Vector3(0, 0, -0.13)}, dt * 5.0)

func _pose_walk(dt: float, speed: float) -> void:
	_gait += dt * (2.2 + speed * 1.15)
	var s := sin(_gait)
	var a := minf(speed / 4.0, 1.4) * 0.62
	fig.pose({
		hips = Vector3(0, s * 0.12, 0), torso = Vector3(0.22 + 0.05 * speed, -s * 0.22, 0), head = Vector3(-0.2 - 0.04 * speed, s * 0.1, 0),
		thigh_l = Vector3(-s * a, 0, 0.06), thigh_r = Vector3(s * a, 0, -0.06), shin_l = Vector3(maxf(0.0, -cos(_gait)) * a * 1.7 + 0.1, 0, 0) if s < 2.0 else Vector3.ZERO,
		shin_r = Vector3(maxf(0.0, cos(_gait)) * a * 1.7 + 0.1, 0, 0),
		arm_l = Vector3(s * a * 0.9, 0, 0.34), arm_r = Vector3(-s * a * 0.7 - 0.5, 0, -0.32), fore_l = Vector3(-0.9, 0, 0), fore_r = Vector3(-0.8, 0, 0)}, dt * 12.0)
	fig.position.y = absf(cos(_gait)) * 0.05

func _dead(dt: float) -> void:
	velocity = Vector3(_knock.x, velocity.y - 16.0 * dt, _knock.z)
	move_and_slide()
	fig.set_all("status_color", Color(0, 0, 0, 0))
	_xray.set_shader_parameter("amount", 0.0)
	fig.pose({torso = Vector3(-0.3, 0.2, 0), head = Vector3(-0.5, 0.4, 0), arm_l = Vector3(-2.2, 0, 0.9), arm_r = Vector3(-1.9, 0, -1.1), fore_l = Vector3(-0.4, 0, 0), thigh_l = Vector3(-0.35, 0, 0.2), shin_l = Vector3(0.7, 0, 0), thigh_r = Vector3(0.1, 0, -0.25)}, dt * 7.0)
	var fall := minf(1.0, t / 0.55)
	fig.rotation.x = -PI / 2 * fall * fall
	fig.position.y = 0.22 * fall
	if t > 1.6:
		fig.set_all("dissolve", clampf((t - 1.6) / 1.4, 0.0, 1.0))
	if t > 3.1:
		queue_free()
