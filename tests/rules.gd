extends Node
## Plays through the rules without drawing. godot --headless --path . --fixed-fps 60 -- rules
var bad := 0
var p: Player
var m: Node3D

func ok(cond: bool, what: String) -> void:
	print("ok   " if cond else "FAIL ", what)
	if not cond: bad += 1

func wait(sec: float) -> void:
	for i in int(sec * 60): await get_tree().physics_frame

func brutes() -> Array: return get_tree().get_nodes_in_group("brutes")

func _ready() -> void: _go.call_deferred()

## Turns the view toward a point.
func look(at: Vector3) -> void:
	var d := at - p.camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.camera.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func walk_to(goal: Vector3, limit := 14.0) -> bool:
	var t := 0.0
	Input.action_press("forward")
	while t < limit and Vector2(p.position.x - goal.x, p.position.z - goal.z).length() > 1.2:
		look(Vector3(goal.x, p.camera.global_position.y, goal.z))
		await get_tree().physics_frame
		t += 1.0 / 60
	Input.action_release("forward")
	return t < limit

func _go() -> void:
	m = Game.main; p = Game.player
	for b in brutes(): b.set_physics_process(false)
	await wait(0.5)
	ok(p.is_on_floor(), "player stands on the ground")
	var route := true
	for q in World.PATH.slice(1): route = await walk_to(Vector3(q.x, 0, q.y)) and route
	route = await walk_to(Vector3(0, 0, -44)) and route
	route = await walk_to(Vector3(2.3, 0, -56)) and route
	ok(route, "you can walk from the start into the hall")
	ok(absf(p.position.y) < 0.4, "the hall floor is level")

	var space := p.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.5
	for c in World.CACHES:
		var free := false
		for i in 12:
			var a := TAU * i / 12.0
			var at: Vector3 = c[1] + Vector3(cos(a), 0, sin(a)) * 1.3
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.collision_mask = 1
			q.transform.origin = Vector3(at.x, m.world.height(at.x, at.z) + 1.2, at.z)
			free = free or space.intersect_shape(q, 1).is_empty()
		ok(free, "room to stand beside %s" % Parts.ALL[c[0]].name)

	for c in World.CACHES:
		p.position = c[1] + Vector3(1.0, m.world.height(c[1].x, c[1].z) + 0.2, 0.6); p.velocity = Vector3.ZERO
		await wait(0.05)
		Input.action_press("use"); await wait(0.04); Input.action_release("use"); await wait(0.04)
	ok(p.pack.size() == World.CACHES.size(), "every relic stone can be taken (%d)" % p.pack.size())

	var broken := []
	for id: String in Parts.ALL:
		var g := Gun.make(p.build)
		if g.part_model(id).get_child_count() == 0: broken.append(id)
		g.free()
	ok(broken.is_empty(), "every part has a model %s" % [broken])

	var before := p.stats.duplicate()
	p.fit("muzzle", "muzzle_brake"); p.fit("mag", "mag_drum")
	ok(p.stats.recoil < before.recoil and p.stats.rounds == 60 and "mag_box" in p.pack, "fitting parts changes the gun and returns the old part")
	p.rounds = 60; p.fit("mag", "mag_box")
	ok(p.rounds == 30, "a smaller magazine hands back the extra rounds")
	m.inventory.toggle(); await get_tree().process_frame
	m.inventory._equip("core_frost"); m.inventory._slot_pressed("muzzle")
	ok(p.stats.element == "frost" and not p.build.has("muzzle"), "inventory fits and removes parts")
	m.inventory.toggle()
	ok(not get_tree().paused, "closing the inventory resumes the game")

	# Fighting
	for e in ["", "core_ember", "core_venom"]:
		var b: Brute = brutes()[0]
		if e: p.fit("core", e)
		elif p.build.has("core"): p.fit("core", "")
		p.position = Vector3(0, 0.3, -2); p.health = 100.0; p.rounds = 30; p.reserve = 90
		b.global_position = Vector3(0, 0.3, -11); b.set_physics_process(true)
		var t := 0.0
		Input.action_press("aim")
		while is_instance_valid(b) and b.state != Brute.DEAD and t < 20.0:
			look(b.global_position + Vector3.UP * 1.5); p.health = 100.0
			if t > 0.4: Input.action_press("fire")
			await get_tree().physics_frame
			t += 1.0 / 60
		Input.action_release("fire"); Input.action_release("aim")
		ok(t < 20.0, "brute beaten with %s in %.1fs" % [e if e else "the plain rifle", t])
	p.fit("core", "core_frost")
	var f: Brute = brutes()[0]
	for i in 7: f.take_hit(p.stats, f.global_position + Vector3.UP, Vector3.FORWARD)
	ok(f.frozen > 0.0, "frost freezes")

	# Being fought
	for b: Brute in brutes():
		if b.champion: continue
		b.health = b.max_health; b.frozen = 0.0; b.chill = 0.0; b.set_physics_process(true); b.wake()
		b.global_position = Vector3(0, 0.3, -11); p.position = Vector3(0, 0.3, 0); p.health = 100.0
		var seen := {}
		for i in 60 * 22:
			look(b.global_position + Vector3.UP)
			seen[b.state] = true
			if p.health < 40.0: p.health = 100.0; seen.hurt = true
			if i % 300 == 299: p.position = Vector3(0, 0.3, 2) if b.global_position.z < -4.0 else Vector3(0, 0.3, -12)
			await get_tree().physics_frame
		ok(seen.has("hurt") and seen.has(Brute.SWING) and seen.has(Brute.CHARGE) and seen.has(Brute.THROW), "a brute swings, charges, throws, and hurts")
		break
	p.health = 1.0; p.damage(5.0, Vector3.ZERO); await wait(1.4)
	ok(m.over and m.hud._menu != null, "death shows the retry screen")
	print("ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(bad)
