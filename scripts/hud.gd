extends Control

const Swap = preload("res://scripts/swap.gd")
const PANEL := Color(0.05, 0.06, 0.09, 0.72)
const GOOD := Color(0.35, 1.0, 0.6)
const BAD := Color(1.0, 0.4, 0.35)
const WARM := Color(1.0, 0.8, 0.4)
const DIM := Color(0.72, 0.75, 0.82)

var interaction
var age := 0.0
var box := StyleBoxFlat.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_corner_radius_all(14)

func _process(delta: float) -> void:
	age += delta
	if interaction.touch:
		var side: int = interaction.side
		interaction.touch.holding = interaction.carried[side] != null
		interaction.touch.editing = interaction.carried[side] != null or interaction.offers[side] != null
	queue_redraw()

func _panel(rect: Rect2, color := PANEL) -> void:
	box.bg_color = color
	draw_style_box(box, rect)

func _text(at: Vector2, text: String, px := 18, color := Color.WHITE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, at, text, align, width, px, color)

func _centred(y: float, text: String, px: int, color: Color) -> void:
	var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_panel(Rect2((size.x - width) / 2.0 - 16, y - px - 8, width + 32, px + 20))
	_text(Vector2((size.x - width) / 2.0, y), text, px, color)

func _draw() -> void:
	var side: int = interaction.side
	var chamber = interaction.chamber
	_panel(Rect2(28, 16, 270, 74))
	_text(Vector2(42, 42), chamber.title, 20)
	for who in 2:
		var locked: bool = interaction.offers[side if who == 0 else 1 - side] != null
		var x := 42.0 + who * 122.0
		draw_circle(Vector2(x + 7, 68), 7, GOOD if locked else Color(1, 1, 1, 0.25))
		_text(Vector2(x + 22, 74), ("You " if who == 0 else "Partner ") + ("AB"[side if who == 0 else 1 - side]), 17, DIM)
	if age < 9.0:
		draw_multiline_string(ThemeDB.fallback_font, Vector2(36, 120), chamber.hint, HORIZONTAL_ALIGNMENT_LEFT, 300, 17, -1, Color(1, 1, 1, clamp(9.0 - age, 0.0, 1.0)))
	_card(side)
	if Net.online:
		_text(Vector2(size.x - 430, 116), Net.voice.label(), 17, GOOD if Net.voice.talking else DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT)
	var center := size / 2.0
	draw_circle(center, 5, Color(0, 0, 0, 0.6))
	draw_circle(center, 3, Color.WHITE)
	if interaction.progress[side] > 0.0:
		draw_arc(center, 22, -PI / 2.0, -PI / 2.0 + TAU * interaction.progress[side], 32, GOOD, 5, true)
	if interaction.complete:
		_centred(size.y * 0.35, "CHAMBER COMPLETE", 40, GOOD)
	elif interaction.countdown > 0.0:
		_centred(size.y * 0.35, "Swapping in %d" % ceili(interaction.countdown), 34, WARM)
	if interaction.message_time > 0.0:
		_centred(size.y - 130, interaction.message, 19, Color.WHITE)
	if interaction.inbox_time[side] > 0.0:
		_centred(150, "Partner: " + interaction.inbox[side], 19, WARM)

func _card(side: int) -> void:
	var mine = interaction.offers[side]
	var object = mine if mine else interaction.targets[side]
	var incoming = interaction.offers[1 - side]
	var rows: Array = []
	if object:
		var shot: Dictionary = interaction.shots[side] if mine else Swap.capture(object, interaction.players[side].camera, interaction.level[side])
		var out: Vector3 = object.base_size * shot.factor
		rows.append([object.display_name + ("  •  LOCKED" if mine else ""), 20, GOOD if mine else Color.WHITE])
		rows.append(["Sends %s  •  %d kg  •  ×%.2f" % [_dims(out), roundi(object.base_mass * pow(shot.factor, 3)), shot.factor / object.scale_factor], 17, Color.WHITE])
		if mine or interaction.carried[side]:
			var turn: Vector3 = shot.rel.get_euler() * 180.0 / PI
			rows.append(["Now %s, %.1f m away  •  turn %d° tip %d° roll %d°" % [_dims(object.current_size()), shot.distance, roundi(turn.y), roundi(turn.x), roundi(turn.z)], 15, DIM])
		if mine:
			var info: Dictionary = interaction.arrival(side)
			if info.is_empty():
				rows.append(["Partner has no marker yet", 16, WARM])
			else:
				rows.append(["Blocked: " + info.blocker if info.blocker else "Fits at partner’s marker", 16, BAD if info.blocker else GOOD])
	if incoming:
		var info: Dictionary = interaction.arrival(1 - side)
		var note := "place your marker" if info.is_empty() else ("blocked" if info.blocker else "ready")
		rows.append(["Incoming: %s  •  %s" % [incoming.display_name, note], 16, BAD if note == "blocked" else WARM])
	if rows.is_empty():
		return
	var height := 14.0
	for row in rows:
		height += row[1] + 8
	var left := size.x / 2.0 - 215.0
	_panel(Rect2(left, 16, 430, height))
	var y := 20.0
	for row in rows:
		y += row[1] + 6
		_text(Vector2(left + 8, y), row[0], row[1], row[2], 414, HORIZONTAL_ALIGNMENT_CENTER)
		y += 2

func _dims(extent: Vector3) -> String:
	return "%.1f×%.1f×%.1f m" % [extent.x, extent.y, extent.z]
