extends Control

const Swap = preload("res://scripts/swap.gd")

var interaction
var readout: Label
var status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	status = _label(24)
	status.position = Vector2(20, 20)
	readout = _label(21)
	readout.position = Vector2(20, 230)

func _label(font: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(label)
	return label

func _process(_delta: float) -> void:
	var side: int = interaction.side
	status.text = "Side %s\nYou: %s\nPartner: %s" % ["A" if side == 0 else "B", "locked" if interaction.offers[side] else "not locked", "locked" if interaction.offers[1 - side] else "not locked"]
	if not interaction.touch:
		status.text += "\nTab: switch | R: restart | Z: undo | E: grab | Q: ping | Esc: menu\nJ/L turn, I/K tip, U/O roll (Shift: 15° steps)\nWheel: push/pull held | V: level | X: square up"
	var chamber = interaction.chamber
	status.text += "\n\n%s\n%s" % [chamber.title, chamber.hint]
	var lines: Array[String] = []
	if interaction.complete:
		lines.append("CHAMBER COMPLETE!")
	if interaction.countdown > 0.0:
		lines.append("Swapping in %d" % ceili(interaction.countdown))
	var object = interaction.offers[side] if interaction.offers[side] else interaction.target
	if object:
		var locked: bool = interaction.offers[side] == object
		var shot: Dictionary = interaction.shots[side] if locked else Swap.capture(object, interaction.players[side].camera, interaction.level[side])
		lines.append("%s %s" % ["LOCKED:" if locked else "Aiming:", object.display_name])
		lines.append("Now: %s, %d kg, %.2f m to nearest edge" % [_dims(object.current_size()), roundi(object.mass), shot.distance])
		var note := " (max size)" if shot.raw > Swap.BIGGEST else (" (min size)" if shot.raw < Swap.SMALLEST else "")
		lines.append("Arrives: %s, %d kg%s" % [_dims(object.base_size * shot.factor), roundi(object.base_mass * pow(shot.factor, 3)), note])
		lines.append("Scale x%.2f | %s" % [shot.factor / object.scale_factor, _angles(shot.rel)])
		var info: Dictionary = interaction.arrival(side) if locked else {}
		if not info.is_empty():
			lines.append("Blocked: " + info.blocker if info.blocker else "Fits at partner's marker")
	if interaction.carried[side]:
		lines.append("Holding %.1f m out" % interaction.holds[side].gap)
	var incoming = interaction.offers[1 - side]
	if incoming:
		var theirs: Dictionary = interaction.shots[1 - side]
		lines.append("Incoming: %s, %s" % [incoming.display_name, _dims(incoming.base_size * theirs.factor)])
		var info: Dictionary = interaction.arrival(1 - side)
		if info.is_empty():
			lines.append("Place your marker to see it")
		elif info.blocker:
			lines.append("Incoming blocked: " + info.blocker)
	if interaction.inbox_time[side] > 0.0:
		lines.append("Partner says: " + interaction.inbox[side])
	if interaction.message_time > 0.0:
		lines.append(interaction.message)
	readout.text = "\n".join(lines)
	queue_redraw()

func _dims(extent: Vector3) -> String:
	return "%.1f x %.1f x %.1f m" % [extent.x, extent.y, extent.z]

func _angles(basis: Basis) -> String:
	var turn := basis.get_euler() * 180.0 / PI
	return "turn %d° tip %d° roll %d°" % [roundi(turn.y), roundi(turn.x), roundi(turn.z)]

func _draw() -> void:
	var center := size / 2.0
	draw_circle(center, 4, Color.WHITE)
	if interaction.progress > 0.0:
		draw_arc(center, 24, -PI / 2.0, -PI / 2.0 + TAU * interaction.progress, 32, Color(0.2, 1.0, 0.4), 6)
