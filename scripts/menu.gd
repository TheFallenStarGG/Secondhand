extends PanelContainer

var interaction

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.09, 0.94)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	var info := Label.new()
	info.custom_minimum_size = Vector2(520, 0)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = interaction.chamber.title + "\n" + interaction.chamber.hint
	if not interaction.touch:
		info.text += "\n\nTab switch, R restart, Z undo, E grab, Q ping\nJ/L turn, I/K tip, U/O roll, Shift 15° steps\nWheel push/pull, V level, X square"
	column.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	_button(grid, "Resume", toggle)
	_button(grid, "Undo", func():
		toggle()
		interaction.undo())
	for text in ["Bigger", "Smaller", "Ready", "Wait"]:
		_button(grid, "Say: " + text, func():
			interaction.send(text)
			toggle())
	_button(grid, "Restart chamber", func(): interaction.restart())
	if not Net.online:
		_button(grid, "Next chamber", func(): interaction.next_chamber())
	_button(grid, "Main menu", func(): Net.leave())
	if Net.online:
		var voice = Net.voice
		_voice_button(grid, func(): return "Mic: " + ("Muted" if voice.muted else "On"), func(): voice.muted = not voice.muted)
		_voice_button(grid, func(): return "Push to talk" if voice.push_to_talk else "Open mic", func(): voice.push_to_talk = not voice.push_to_talk)
		_voice_button(grid, func(): return "Mic pickup: " + voice.THRESHOLD_NAMES[voice.sensitivity], func(): voice.sensitivity = (voice.sensitivity + 1) % 3)
		_voice_button(grid, func(): return "Partner: %d%%" % roundi(voice.VOLUMES[voice.volume] * 100), voice.cycle_volume)
	visible = false

func _voice_button(grid: GridContainer, text: Callable, action: Callable) -> void:
	var button := _button(grid, text.call(), action)
	button.pressed.connect(func(): button.text = text.call())

func _button(grid: GridContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(255, 58)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	grid.add_child(button)
	return button

func toggle() -> void:
	visible = not visible
	if interaction.touch:
		interaction.touch.set_process_input(not visible)
		interaction.touch.reset()
