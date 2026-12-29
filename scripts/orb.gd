class_name Orb
extends MeshInstance3D
## Alien fire thrown by brutes. Slow enough to sidestep.

var _v := Vector3.ZERO
var _life := 4.0
var _power := 16.0

static func throw(from: Vector3, at: Vector3, big: bool) -> void:
	var o := Orb.new()
	var s := SphereMesh.new()
	s.radius = 0.24 if big else 0.16
	s.height = s.radius * 2.0
	o.mesh = s
	o.material_override = Look.glow(Color("ff4fb0"), 5.0)
	o._v = (at - from).normalized() * (18.0 if big else 14.0)
	o._power = 22.0 if big else 15.0
	var l := OmniLight3D.new()
	l.light_color = Color("ff4fb0")
	l.light_energy = 2.0
	l.omni_range = 4.0
	o.add_child(l)
	Game.main.add_child(o)
	o.global_position = from
	Effects.sound("orb", from, 2.0)

func _physics_process(dt: float) -> void:
	_life -= dt
	var next := global_position + _v * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, next, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit or _life <= 0.0:
		Effects.burst(global_position, Color("ff4fb0"), 30, 6.0, 0.07, 0.5, Vector3.UP, true)
		Effects.sound("slam", global_position, -4.0, 1.4)
		if Game.player.global_position.distance_to(global_position - Vector3.UP * 0.9) < 1.5:
			Game.player.damage(_power, global_position)
		queue_free()
	else:
		global_position = next
