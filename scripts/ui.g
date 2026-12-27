extends RefCounted

# Shared look for every menu. Warm and cool are the two players' sides.
const INK := Color("12151f")
const SURFACE := Color("1d2231")
const RAISED := Color("2a3145")
const PAPER := Color("f2efe8")
const MUTED := Color("9aa2b5")
const WARM := Color("ffb36b")
const COOL := Color("7fb4ff")

static func box(fill: Color, edge := Color(0, 0, 0, 0), left := 0, radius := 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.border_width_left = left
	style.set_corner_radius_all(radius)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

static func theme() -> Theme:
	var made := Theme.new()
	made.default_font_size = 22
	made.set_stylebox("normal", "Button", box(SURFACE, RAISED, 4))
	made.set_stylebox("hover", "Button", box(RAISED, WARM, 4))
	made.set_stylebox("pressed", "Button", box(INK, WARM, 10))
	var ring := box(Color(0, 0, 0, 0), COOL)
	ring.set_border_width_all(2)
	made.set_stylebox("focus", "Button", ring)
	made.set_color("font_color", "Button", PAPER)
	made.set_color("font_hover_color", "Button", PAPER)
	made.set_color("font_pressed_color", "Button", WARM)
	made.set_color("font_focus_color", "Button", PAPER)
	made.set_color("font_color", "Label", PAPER)
	made.set_stylebox("normal", "LineEdit", box(INK, RAISED, 4))
	var typing := box(Color(0, 0, 0, 0), COOL)
	typing.set_border_width_all(2)
	made.set_stylebox("focus", "LineEdit", typing)
	made.set_color("font_color", "LineEdit", PAPER)
	made.set_color("font_placeholder_color", "LineEdit", MUTED)
	return made

static func label(text: String, px: int, color := PAPER) -> Label:
	var made := Label.new()
	made.text = text
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_font_size_override("font_size", px)
	made.add_theme_color_override("font_color", color)
	return made

static func button(text: String, action: Callable, height := 60, primary := false) -> Button:
	var made := Button.new()
	made.text = text
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.custom_minimum_size = Vector2(0, height)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		made.add_theme_stylebox_override("normal", box(WARM))
		made.add_theme_stylebox_override("hover", box(WARM.lightened(0.2)))
		made.add_theme_stylebox_override("pressed", box(WARM.darkened(0.2)))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			made.add_theme_color_override(state, INK)
	made.pressed.connect(action)
	return made
