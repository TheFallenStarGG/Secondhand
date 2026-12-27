extends Control

var column: VBoxContainer
var info: Label
var code: LineEdit

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.09)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.offset_top = 40
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	Net.status.connect(_on_status)
	Net.connected.connect(_on_connected)
	_home()

func _clear(heading: String) -> void:
	for child in column.get_children():
		child.queue_free()
	_label(heading, 44)

func _label(text: String, px: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", px)
	column.add_child(label)
	return label

func _button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, 64)
	button.add_theme_font_size_override("font_size", 26)
	button.pressed.connect(action)
	column.add_child(button)

func _home() -> void:
	Net.cancel()
	_clear("Secondhand")
	_button("Singleplayer", _single)
	_button("Multiplayer", _multi)
	info = _label(Net.notice, 20)
	Net.notice = ""

func _multi() -> void:
	Net.cancel()
	_clear("Multiplayer")
	_button("Host a room", Net.host)
	code = LineEdit.new()
	code.placeholder_text = "ROOM CODE"
	code.max_length = 5
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.custom_minimum_size = Vector2(420, 60)
	code.add_theme_font_size_override("font_size", 30)
	column.add_child(code)
	_button("Join", func(): Net.join(code.text))
	_button("Back", _home)
	info = _label("", 24)

func _single() -> void:
	_play("single")

func _on_status(text: String) -> void:
	info.text = text

func _on_connected() -> void:
	_play("multi")

func _play(mode: String) -> void:
	Engine.set_meta("mode", mode)
	Engine.set_meta("level", 0)
	get_tree().reload_current_scene()
