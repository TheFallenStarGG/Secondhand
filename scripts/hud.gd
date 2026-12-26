extends Control

var interaction
var readout: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout = Label.new()
	readout.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	readout.offset_top = 60
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.add_theme_font_size_override("font_size", 30)
	readout.add_theme_constant_override("outline_size", 8)
	readout.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(readout)
	if not interaction.touch:
		var hint := Label.new()
		hint.text = "Click to play | WASD | Space | Hold left click: offer | Right click: marker | Scroll: rotate | Esc"
		hint.position = Vector2(20, 16)
		add_child(hint)

func _process(_delta: float) -> void:
	var object = interaction.locked if interaction.locked else interaction.target
	if object:
		var distance: float = interaction.distance_to(object)
		var factor: float = object.factor_at(distance)
		var title: String = object.display_name
		if interaction.locked:
			title += " (LOCKED)"
		readout.text = "%s\n%.1f m away\nPartner gets %.2f m (x%.2f)" % [title, distance, object.longest_side() * factor, factor]
	else:
		readout.text = ""
	queue_redraw()

func _draw() -> void:
	var center := size / 2.0
	draw_circle(center, 4, Color.WHITE)
	if interaction.progress > 0.0:
		draw_arc(center, 24, -PI / 2.0, -PI / 2.0 + TAU * interaction.progress, 32, Color(0.2, 1.0, 0.4), 6)
