class_name Inventory
extends CanvasLayer
## The painted screen: your hero, your weapon laid out large, and the parts in your pack.

const INK := Color("1a0630")
const CREAM := Color("fff0c8")
const GOLD := Color("ffc23d")
const PURPLE := Color("4a1f78")
const HOT := Color("ff3f8e")

## Where each slot's card sits, as a fraction of the gun panel.
const SPOTS := {
	muzzle = Vector2(0.0, 0.0), barrel = Vector2(0.26, 0.0), sight = Vector2(0.52, 0.0), core = Vector2(0.78, 0.0),
	grip = Vector2(0.10, 1.0), mag = Vector2(0.40, 1.0), stock = Vector2(0.70, 1.0),
}

var _hero: Figure
var _gun_view: SubViewport
var _gun_holder: Node3D
var _gun: Gun
var _gun_cam: Camera3D
var _gun_rect: TextureRect
var _cards := {}
var _lines: Control
var _grid: GridContainer
var _stats: GridContainer
var _tip: Label
var _filter := ""
var _icons := {}
var _t := 0.0
var _title: Label
var _drag := 0.0
var _held: Gun

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.material = Look.shader("painted_sky")
	sky.resized.connect(func() -> void: sky.material.set_shader_parameter("aspect", sky.size.x / sky.size.y))
	root.add_child(sky)

	_hero_panel(root)
	_title = Kit.text("", 58, GOLD, true, 16)
	_title.position = Vector2(470, 18)
	_title.rotation = -0.02
	root.add_child(_title)
	_gun_panel(root)
	_pack_panel(root)
	var close := Kit.text("Tab  Close", 28, CREAM, true, 10)
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -170
	close.offset_top = 26
	root.add_child(close)

func _studio(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("e8c8ff")
	e.ambient_light_energy = 0.30
	var we := WorldEnvironment.new()
	we.environment = e
	v.add_child(we)
	for l in [[Vector3(-38, -42, 0), Color("fff0d0"), 1.0], [Vector3(-10, 150, 0), Color("ff6a9a"), 0.6]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		v.add_child(d)
	return v

func _hero_panel(root: Control) -> void:
	var v := _studio(Vector2i(940, 1800))
	root.add_child(v)
	_hero = Figure.make("hero", 0.010)
	_hero.rotation.y = 0.42
	v.add_child(_hero)
	var head: MeshInstance3D = _hero.bones.head
	head.material_override = Look.toon(Color.WHITE, true, 0.0, 0.004)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.10, 5.2)
	cam.fov = 25.5
	v.add_child(cam)
	var r := TextureRect.new()
	r.texture = v.get_texture()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	r.offset_left = 5
	r.offset_right = 465
	r.offset_top = 20
	r.offset_bottom = 10
	root.add_child(r)
	set_meta("hero_view", v)

func _gun_panel(root: Control) -> void:
	var area := Control.new()
	area.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.offset_left = 470
	area.offset_right = -36
	area.offset_top = 100
	area.offset_bottom = -330
	root.add_child(area)
	_gun_view = _studio(Vector2i(2100, 900))
	root.add_child(_gun_view)
	_gun_holder = Node3D.new()
	_gun_view.add_child(_gun_holder)
	_gun_cam = Camera3D.new()
	_gun_cam.position = Vector3(0, 0, 3.0)
	_gun_cam.fov = 9.4
	_gun_view.add_child(_gun_cam)
	_gun_rect = TextureRect.new()
	_gun_rect.texture = _gun_view.get_texture()
	_gun_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gun_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gun_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gun_rect.offset_top = 40
	_gun_rect.offset_bottom = -40
	_gun_rect.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag = clampf(_drag + e.relative.x * 0.006, -1.1, 1.1))
	area.add_child(_gun_rect)
	_lines = Control.new()
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.draw.connect(_draw_lines)
	area.add_child(_lines)
	for slot in Parts.SLOTS:
		var b := Button.new()
		var at: Vector2 = SPOTS[slot]
		b.anchor_left = at.x
		b.anchor_right = at.x + 0.215
		b.anchor_top = at.y
		b.anchor_bottom = at.y
		b.offset_top = 0 if at.y == 0.0 else -76
		b.offset_bottom = 76 if at.y == 0.0 else 0
		b.pressed.connect(_slot_pressed.bind(slot))
		b.mouse_entered.connect(func() -> void: _describe(Game.player.build.get(slot, ""), slot))
		area.add_child(b)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 14
		v.offset_top = 6
		v.offset_right = -8
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", -4)
		b.add_child(v)
		v.add_child(Kit.text(Parts.SLOT_NAMES[slot], 22, GOLD, true))
		var name_l := Kit.text("", 24, CREAM)
		name_l.clip_text = true
		v.add_child(name_l)
		_cards[slot] = [b, name_l]

func _pack_panel(root: Control) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Kit.panel(Color(PURPLE, 0.93), INK, 6, 10, 14))
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 470
	box.offset_right = -36
	box.offset_top = -300
	box.offset_bottom = -26
	root.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	box.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	_tip = Kit.text("", 23, CREAM)
	_tip.custom_minimum_size.y = 30
	_tip.clip_text = true
	left.add_child(_tip)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(_grid)
	_stats = GridContainer.new()
	_stats.columns = 3
	_stats.custom_minimum_size.x = 290
	_stats.add_theme_constant_override("h_separation", 16)
	_stats.add_theme_constant_override("v_separation", -2)
	h.add_child(_stats)

## A small painted picture of a part, drawn once and reused.
func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var v := _studio(Vector2i(220, 150))
		add_child(v)
		var g := Gun.make(Parts.starting_build(), true)
		var m := g.part_model(id)
		g.free()
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var b := mi.transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		m.position = -box.get_center()
		var pivot := Node3D.new()
		pivot.add_child(m)
		pivot.rotation = Vector3(0.25, 1.15, 0)
		v.add_child(pivot)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(maxf(box.size.y, box.size.z * 0.72), 0.05) * 1.25
		cam.position.z = 1.0
		cam.near = 0.01
		v.add_child(cam)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		_icons[id] = v
	return _icons[id].get_texture()

func toggle() -> void:
	if not visible and (get_tree().paused or Game.main.over):
		return
	visible = not visible
	get_tree().paused = visible
	Game.main.hud.visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	var mode := SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	_gun_view.render_target_update_mode = mode
	(get_meta("hero_view") as SubViewport).render_target_update_mode = mode
	_filter = ""
	if visible:
		refresh()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("inventory") or (visible and e.is_action_pressed("menu")):
		toggle()
		get_viewport().set_input_as_handled()

func refresh() -> void:
	var p := Game.player
	if _gun:
		_gun.queue_free()
	_gun = Gun.make(p.build, true)
	_gun_holder.add_child(_gun)
	_gun.position = Vector3(0, 0.0, -(_gun.muzzle_z - 0.06 + 0.36) * 0.5)
	_hero_weapon()
	for slot in Parts.SLOTS:
		var b: Button = _cards[slot][0]
		var id: String = p.build.get(slot, "")
		var spare := p.pack.any(func(q: String) -> bool: return Parts.ALL[q].slot == slot)
		_cards[slot][1].text = Parts.ALL[id].name if id else ("Empty: part in pack" if spare else "Empty")
		var bg := HOT.darkened(0.25) if _filter == slot else PURPLE
		for s in [["normal", bg], ["hover", bg.lightened(0.15)], ["pressed", HOT], ["focus", Color.TRANSPARENT]]:
			b.add_theme_stylebox_override(s[0], Kit.panel(s[1], GOLD if spare else INK, 5, 8, 6))
	for c in _grid.get_children():
		c.queue_free()
	var list := p.pack.filter(func(q: String) -> bool: return _filter == "" or Parts.ALL[q].slot == _filter)
	for id: String in list:
		var b := Button.new()
		b.custom_minimum_size = Vector2(116, 100)
		for s in [["normal", Color("7a35a8")], ["hover", Color("b0408f")], ["pressed", HOT], ["focus", Color.TRANSPARENT]]:
			b.add_theme_stylebox_override(s[0], Kit.panel(s[1], INK, 4, 8, 4))
		var tr := TextureRect.new()
		tr.texture = _icon(id)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_bottom = -26
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
		var l := Kit.text(Parts.ALL[id].name, 16, CREAM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -26
		b.add_child(l)
		b.mouse_entered.connect(_describe.bind(id, ""))
		b.mouse_exited.connect(_describe.bind("", ""))
		b.pressed.connect(_equip.bind(id))
		_grid.add_child(b)
	_describe("", "")
	_title.text = _name()

func _name() -> String:
	var b := Game.player.build
	var out := ""
	if b.has("core"):
		out += {core_ember = "Ember ", core_frost = "Frost ", core_venom = "Venom "}[b.core]
	if b.barrel == "barrel_bone":
		out += "Dragonbone "
	elif b.barrel == "barrel_short":
		out += "Sawn-off "
	return out + ("Hydra" if b.mag == "mag_drum" else "Whisper" if b.get("muzzle") == "muzzle_quiet" else "Screamer" if b.get("muzzle") == "muzzle_maw" else "Rifle")

func _hero_weapon() -> void:
	var hand: Node3D = _hero.bones.fore_r
	for c in hand.get_children():
		if c is Gun:
			c.queue_free()
	var g := Gun.make(Game.player.build, true)
	g.scale = Vector3.ONE * 1.25
	g.top_level = true
	hand.add_child(g)
	_held = g

func _describe(id: String, slot: String) -> void:
	var p := Game.player
	var next := p.stats
	if id:
		_tip.text = "%s: %s" % [Parts.ALL[id].name, Parts.ALL[id].text]
		var b := p.build.duplicate()
		if slot == "":
			b[Parts.ALL[id].slot] = id
			next = Parts.stats(b)
	elif slot:
		_tip.text = "Nothing fitted here yet."
	elif p.pack.is_empty():
		_tip.text = "Your pack is empty. Relic stones in the jungle hold more parts."
	elif _filter:
		_tip.text = "Showing parts for: %s. Click the slot again to show all." % Parts.SLOT_NAMES[_filter]
	else:
		_tip.text = "Click a part to fit it. Click a fitted slot to take it off."
	for c in _stats.get_children():
		c.queue_free()
	for row in Parts.STAT_ROWS:
		_stats.add_child(Kit.text(row[1], 20, Color(CREAM, 0.75)))
		_stats.add_child(Kit.text(Parts.stat_text(row, p.stats), 20, CREAM))
		var d: float = next[row[0]] - p.stats[row[0]]
		var good: bool = (d < 0.0) == row[3]
		_stats.add_child(Kit.text("" if absf(d) < 0.001 else Parts.stat_text(row, next), 20, Color("8ff56a") if good else Color("ff8a7a")))

func _slot_pressed(slot: String) -> void:
	var p := Game.player
	if p.build.has(slot) and slot not in Parts.REQUIRED and _filter != slot:
		p.fit(slot, "")
		Effects.sound("attach", p.global_position, -4.0, 0.85)
		_filter = slot
	else:
		_filter = "" if _filter == slot else slot
	refresh()

func _equip(id: String) -> void:
	Game.player.fit(Parts.ALL[id].slot, id)
	Effects.sound("attach", Game.player.global_position)
	_filter = ""
	_t = 0.0
	refresh()

func _draw_lines() -> void:
	if not _gun or not _gun.is_inside_tree():
		return
	# Map the gun view's pixels onto the picture as it is fitted in the panel.
	var r := _gun_rect.get_rect()
	var vs := Vector2(_gun_view.size)
	var k := minf(r.size.x / vs.x, r.size.y / vs.y)
	var origin := r.position + (r.size - vs * k) * 0.5
	for slot in Parts.SLOTS:
		var to := origin + _gun_cam.unproject_position(_gun.to_global(_gun.anchors[slot])) * k
		var card: Button = _cards[slot][0]
		var from := card.position + Vector2(card.size.x * 0.5, card.size.y if SPOTS[slot].y == 0.0 else 0.0)
		var elbow := Vector2(to.x, from.y + (18.0 if SPOTS[slot].y == 0.0 else -18.0))
		var pts := PackedVector2Array([from, Vector2(from.x, elbow.y), elbow, to])
		_lines.draw_polyline(pts, INK, 8.0, true)
		_lines.draw_polyline(pts, GOLD, 3.0, true)
		_lines.draw_circle(to, 8.0, INK)
		_lines.draw_circle(to, 5.0, GOLD)

func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_gun_holder.rotation = Vector3(0.10 + sin(_t * 0.7) * 0.02, PI / 2 + _drag + sin(_t * 0.5) * 0.06, 0)
	_lines.queue_redraw()
	if is_instance_valid(_held):
		# Pistol grip in the fist, muzzle up and tipped back over the shoulder.
		_held.global_basis = (_hero.global_basis * Basis(Vector3.BACK, -0.04) * Basis(Vector3.RIGHT, 1.45) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 1.15)
		_held.global_position = _hero.bones.fore_r.to_global(Vector3(0, -0.355, 0.03)) - _held.global_basis * Vector3(0, -0.075, 0.085)
	var b := sin(_t * 1.8) * 0.03
	_hero.pose({
		torso = Vector3(-0.05 + b, 0.10, 0), head = Vector3(0.02, -0.30, 0), arm_l = Vector3(0.30, 0, 0.62 + b), fore_l = Vector3(-0.35, 0, -1.15),
		arm_r = Vector3(-0.55, 0, -0.38 - b), fore_r = Vector3(-1.25, 0, 0), thigh_l = Vector3(-0.08, 0, 0.20), thigh_r = Vector3(0.05, 0, -0.16), hips = Vector3(0, -0.1, 0)}, dt * 9.0)
