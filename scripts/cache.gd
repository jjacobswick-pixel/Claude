class_name Cache
extends Node3D
## A relic stone with a gun part floating over it, or a dropped supply.

var part := ""
var ammo := 0
var medicine := 0
var _show: Node3D

static func of_part(id: String) -> Cache:
	var c := Cache.new()
	c.part = id
	return c

static func of_supply(rounds: int, meds: int) -> Cache:
	var c := Cache.new()
	c.ammo = rounds
	c.medicine = meds
	return c

func label() -> String:
	return Parts.ALL[part].name if part else "%d rounds%s" % [ammo, " and a healing herb" if medicine else ""]

func _ready() -> void:
	add_to_group("caches")
	_show = Node3D.new()
	add_child(_show)
	if part:
		var base := MeshInstance3D.new()
		var s: Node = load("res://assets/models/block_1.glb").instantiate()
		base.mesh = s.find_children("*", "MeshInstance3D", true, false)[0].mesh
		s.free()
		base.material_override = Look.stone(0.5)
		base.scale = Vector3(0.62, 0.9, 0.62)
		base.position.y = 0.35
		add_child(base)
		var g := Gun.make(Parts.starting_build())
		var m := g.part_model(part)
		g.free()
		# Centre the part on its own bounds.
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var b := mi.transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		m.position = -box.get_center()
		_show.add_child(m)
		_show.position.y = 1.15
		_show.scale = Vector3.ONE * clampf(0.42 / box.get_longest_axis_size(), 1.4, 4.0)
	else:
		var crate := MeshInstance3D.new()
		crate.mesh = Shapes.box(-0.14, 0.14, 0.0, 0.16, 0.20, 0.012)
		crate.material_override = Look.surface(Color("55603f"), 0.2, 0.7)
		_show.add_child(crate)
	var l := OmniLight3D.new()
	l.light_color = Color("ff6db8") if part else Color("ffd890")
	l.light_energy = 0.9 if part else 0.4
	l.omni_range = 2.6
	l.position.y = 1.5 if part else 0.5
	add_child(l)

func _process(dt: float) -> void:
	if part:
		_show.rotation.y += dt * 0.9
		_show.position.y = 1.15 + sin(Time.get_ticks_msec() * 0.002) * 0.03
