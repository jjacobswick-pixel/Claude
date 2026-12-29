class_name Hud
extends CanvasLayer
## Sparse, realistic overlay used while exploring, plus the pause and death screens.

const QUALITY := ["Low", "Medium", "High", "Ultra"]

var _msg: Label
var _prompt: Label
var _ammo: Label
var _reserve: Label
var _vitals: Label
var _bar: ColorRect
var _track: ColorRect
var _cross: Control
var _hit := 0.0
var _kill := false
var _pain := 0.0
var _msg_t := 0.0
var _vignette: TextureRect
var _scope: ColorRect
var _menu: Control
var _start: Button
var _quality_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p := Game.player
	_scope = ColorRect.new()
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float amount = 0.0; uniform float aspect = 1.78;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0); float r = length(p);
	float mask = smoothstep(0.425, 0.435, r);
	float line = step(abs(p.x), 0.0008) * step(0.012, abs(p.y)) + step(abs(p.y), 0.0008) * step(0.012, abs(p.x));
	line += step(abs(p.x), 0.003) * step(0.16, abs(p.y)) + step(abs(p.y), 0.003) * step(0.16, abs(p.x));
	for (int i = 1; i < 5; i++) line += step(abs(p.y - 0.032 * float(i)), 0.0008) * step(abs(p.x), 0.009);
	float dot_ = smoothstep(0.0030, 0.0020, r);
	float edge = smoothstep(0.30, 0.43, r) * 0.65;
	COLOR = vec4(vec3(dot_ * 0.9, dot_ * 0.1, dot_ * 0.1), max(max(mask, edge), max(clamp(line, 0.0, 1.0) * 0.92, dot_)) * amount);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_scope.material = m
	add_child(_scope)

	_vignette = TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.05, 0.5)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0.4, 0, 0, 0), Color(0.4, 0, 0, 0), Color(0.35, 0, 0, 1)])
	g.gradient.offsets = PackedFloat32Array([0, 0.45, 1])
	_vignette.texture = g
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	add_child(_cross)

	_ammo = _place(Kit.text("", 46), Control.PRESET_BOTTOM_RIGHT, Vector2(-210, -96), 100)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reserve = _place(Kit.text("", 26, Color(1, 1, 1, 0.65)), Control.PRESET_BOTTOM_RIGHT, Vector2(-98, -77), 80)
	_vitals = _place(Kit.text("", 22, Color(1, 1, 1, 0.8)), Control.PRESET_BOTTOM_LEFT, Vector2(40, -96), 400)
	for c in [[Color(0, 0, 0, 0.5), 0], [Color("d8d2c0"), 1]]:
		var r := ColorRect.new()
		r.color = c[0]
		r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		r.position = Vector2(40, get_viewport().get_visible_rect().size.y - 60)
		r.anchor_top = 1.0
		r.anchor_bottom = 1.0
		r.offset_left = 40
		r.offset_top = -60
		r.offset_right = 260
		r.offset_bottom = -54
		add_child(r)
		if _bar:
			_track = _bar
		_bar = r
	_prompt = _place(Kit.text("", 26), Control.PRESET_CENTER, Vector2(-300, 90), 600)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg = _place(Kit.text("", 28), Control.PRESET_CENTER_BOTTOM, Vector2(-450, -170), 900)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [_ammo, _reserve, _vitals, _prompt, _msg]:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("shadow_offset_y", 2)
	p.hit_confirmed.connect(func(k: bool) -> void:
		_hit = 1.0
		_kill = k)
	p.hurt.connect(func(_f: Vector3) -> void: _pain = 1.0)

func _place(l: Label, preset: int, at: Vector2, width: float) -> Label:
	add_child(l)
	l.set_anchors_preset(preset)
	l.offset_left = at.x
	l.offset_top = at.y
	l.offset_right = at.x + width
	l.offset_bottom = at.y + 50
	return l

func _draw_cross() -> void:
	var p := Game.player
	if p.aim < 0.4 and p.health > 0.0:
		var gap: float = 5.0 + 9.0 * p.stats.spread + p._heat * 14.0 + Vector2(p.velocity.x, p.velocity.z).length() * 1.5
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_cross.draw_line(d * gap, d * (gap + 8.0), Color(1, 1, 1, 0.75 - p.aim * 1.8), 2.0)
	if _hit > 0.0:
		var c := Color("ff4fb0", _hit) if _kill else Color(1, 1, 1, _hit)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(d * 8.0, d * (15.0 if _kill else 12.0), c, 2.5)

func _process(dt: float) -> void:
	var p := Game.player
	_hit = move_toward(_hit, 0.0, dt * 4.0)
	_pain = move_toward(_pain, 0.0, dt * 1.6)
	_msg_t -= dt
	_msg.modulate.a = clampf(_msg_t * 2.0, 0.0, 1.0)
	_cross.queue_redraw()
	_ammo.text = str(p.rounds) if p.reloading <= 0.0 else "··"
	_reserve.text = "/ %d" % p.reserve
	_vitals.text = "Herbs %d" % p.medicine
	_bar.offset_right = 40 + 220 * clampf(p.health / 100.0, 0.0, 1.0)
	_bar.color = Color("d8d2c0") if p.health > 35.0 else Color("d6453a")
	_vignette.modulate.a = clampf(_pain * 0.7 + (1.0 - p.health / 45.0 if p.health < 45.0 else 0.0) * 0.8, 0.0, 1.0)
	_prompt.text = "E   Take %s" % p.near_cache.label() if p.near_cache else ""
	var scoped: float = smoothstep(0.75, 1.0, p.aim) if p.build.get("sight") == "sight_scope" else 0.0
	var m: ShaderMaterial = _scope.material
	m.set_shader_parameter("amount", scoped)
	var s := get_viewport().get_visible_rect().size
	m.set_shader_parameter("aspect", s.x / s.y)
	p._rig.visible = scoped < 0.6 and _menu == null
	for c: CanvasItem in [_ammo, _reserve, _vitals, _bar, _track, _cross, _prompt]:
		c.visible = _menu == null

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu") and not Game.main.inventory.visible and not Game.main.over:
		if _menu:
			_close_menu()
		else:
			show_menu(false)

func say(s: String) -> void:
	_msg.text = s
	_msg_t = 2.5 + s.length() * 0.05

func _screen(title: String, note: String) -> VBoxContainer:
	if _menu:
		_menu.queue_free()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0.02, 0.04, 0.02, 0.92), Color(0.02, 0.04, 0.02, 0.0)])
	g.fill_to = Vector2(0.75, 0)
	shade.texture = g
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 110
	v.offset_right = 590
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	_menu.add_child(v)
	v.add_child(Kit.text(title, 92, Color("f2ead2")))
	var n := Kit.text(note, 23, Color(1, 1, 1, 0.8))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 470
	v.add_child(n)
	return v

func show_menu(first: bool) -> void:
	var v := _screen("SKYFALL" if first else "PAUSED", "Something crashed into this jungle long before anyone wrote it down. The temple was built around it. The things guarding it do not belong here, and neither do you." if first else "")
	_start = Kit.button("Enter the jungle" if first else "Resume")
	_start.pressed.connect(_close_menu)
	v.add_child(_start)
	_quality_btn = Kit.button("Graphics: " + QUALITY[Game.main.quality])
	_quality_btn.pressed.connect(func() -> void:
		Game.main.set_quality((Game.main.quality + 1) % 4)
		_quality_btn.text = "Graphics: " + QUALITY[Game.main.quality])
	v.add_child(_quality_btn)
	v.add_child(Kit.text("Mouse sensitivity", 20, Color(1, 1, 1, 0.7)))
	var s := HSlider.new()
	s.min_value = 0.0005
	s.max_value = 0.006
	s.step = 0.0001
	s.value = Game.player.sensitivity
	s.custom_minimum_size.y = 30
	s.value_changed.connect(func(x: float) -> void: Game.player.sensitivity = x)
	v.add_child(s)
	if not first:
		var r := Kit.button("Start over")
		r.pressed.connect(func() -> void: Game.main.restart())
		v.add_child(r)
	var q := Kit.button("Quit")
	q.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(q)
	v.add_child(Kit.text("WASD move     Shift run     Ctrl crouch     Space jump\nLeft click fire     Right click aim     R reload\nE take     H heal     Tab weapon and pack", 20, Color(1, 1, 1, 0.6)))
	_start.grab_focus()

func _close_menu() -> void:
	Game.main.save_settings()
	_menu.queue_free()
	_menu = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_death() -> void:
	await get_tree().create_timer(1.2).timeout
	var v := _screen("YOU DIED", "The jungle keeps what you were carrying.")
	var r := Kit.button("Try again")
	r.pressed.connect(func() -> void: Game.main.restart())
	v.add_child(r)
	r.grab_focus()
