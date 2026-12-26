extends PanelContainer

var interaction

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var list := VBoxContainer.new()
	add_child(list)
	_button(list, "Resume", toggle)
	for text in ["Bigger", "Smaller", "Ready", "Wait"]:
		_button(list, "Say: " + text, func():
			interaction.send(text)
			toggle())
	_button(list, "Restart chamber", func(): interaction.restart())
	_button(list, "Next chamber", func(): interaction.next_chamber())
	visible = false

func _button(list: VBoxContainer, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, 72)
	button.add_theme_font_size_override("font_size", 30)
	button.pressed.connect(action)
	list.add_child(button)

func toggle() -> void:
	visible = not visible
	if interaction.touch:
		interaction.touch.set_process_input(not visible)
		interaction.touch.reset()
