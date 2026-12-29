class_name Figure
extends Node3D
## A sculpted, painted character made of jointed pieces, posed in code.

var bones := {}
var rest := {}
var skins: Array[ShaderMaterial] = []

static func make(model: String, outline := 0.011, tint := Color.WHITE) -> Figure:
	var f := Figure.new()
	var scene: Node3D = load("res://assets/models/%s.glb" % model).instantiate()
	f.add_child(scene)
	var mat := Look.toon(tint, true, 0.0, outline)
	f.skins = [mat]
	for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		n.material_override = mat
		f.bones[String(n.name)] = n
		f.rest[String(n.name)] = n.position
	return f

func set_all(param: String, value: Variant) -> void:
	for m in skins:
		m.set_shader_parameter(param, value)
		if param == "dissolve":
			m.next_pass.set_shader_parameter(param, value)

## Blends toward a pose: bone name -> rotation in radians. Bones left out return to rest.
func pose(p: Dictionary, blend: float) -> void:
	for b in bones:
		var n: Node3D = bones[b]
		var want: Vector3 = p.get(b, Vector3.ZERO)
		n.quaternion = n.quaternion.slerp(Quaternion.from_euler(want), clampf(blend, 0.0, 1.0))

func hold(bone: String, item: Node3D) -> void:
	bones[bone].add_child(item)
