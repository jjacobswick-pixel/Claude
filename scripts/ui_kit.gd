class_name Kit
## Small helpers for building screens in code.

static func painted_font() -> Font: return load("res://assets/fonts/bangers.woff2")
static func plain_font() -> Font: return load("res://assets/fonts/barlow.woff2")

static func text(s: String, size: int, color := Color.WHITE, painted := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", painted_font() if painted else plain_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color("1a0630"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func panel(bg: Color, border: Color, width := 4, radius := 6, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func button(s: String, size := 26, painted := false) -> Button:
	var b := Button.new()
	b.text = s
	b.add_theme_font_override("font", painted_font() if painted else plain_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", panel(Color(0.05, 0.07, 0.05, 0.75), Color(1, 1, 1, 0.15), 1, 2, 12))
	b.add_theme_stylebox_override("hover", panel(Color("5a6b3a"), Color(1, 1, 1, 0.4), 1, 2, 12))
	b.add_theme_stylebox_override("pressed", panel(Color("7b8f4e"), Color.WHITE, 1, 2, 12))
	b.add_theme_stylebox_override("focus", panel(Color.TRANSPARENT, Color.WHITE, 2, 2, 12))
	return b
