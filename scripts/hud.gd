extends Control

var interaction
var readout: Label
var status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	status = _label(24)
	status.position = Vector2(20, 20)
	readout = _label(30)
	readout.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	readout.offset_top = 230
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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
		status.text += "\nTab: switch | R: restart | Z: undo | E: grab | Q: ping | Esc: menu"
	var chamber = interaction.chamber
	status.text += "\n\n%s\n%s" % [chamber.title, chamber.hint]
	var lines: Array[String] = []
	if interaction.complete:
		lines.append("CHAMBER COMPLETE!")
	if interaction.countdown > 0.0:
		lines.append("Swapping in %d" % ceili(interaction.countdown))
	var object = interaction.offers[side] if interaction.offers[side] else interaction.target
	if object:
		var distance: float = interaction.distance_to(object, side)
		var factor: float = object.factor_at(distance)
		lines.append("%s | %.1f m away\nPartner gets %.2f m, %d kg" % [object.display_name, distance, object.longest_side() * factor, roundi(object.base_mass * pow(factor, 3))])
	if interaction.inbox_time[side] > 0.0:
		lines.append("Partner says: " + interaction.inbox[side])
	if interaction.message_time > 0.0:
		lines.append(interaction.message)
	readout.text = "\n".join(lines)
	queue_redraw()

func _draw() -> void:
	var center := size / 2.0
	draw_circle(center, 4, Color.WHITE)
	if interaction.progress > 0.0:
		draw_arc(center, 24, -PI / 2.0, -PI / 2.0 + TAU * interaction.progress, 32, Color(0.2, 1.0, 0.4), 6)
