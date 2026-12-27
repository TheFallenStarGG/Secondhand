extends Control

const Ui = preload("res://scripts/ui.gd")

var interaction

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var panel := PanelContainer.new()
	var style := Ui.box(Ui.INK, Ui.RAISED, 0, 10)
	style.set_border_width_all(2)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	middle.add_child(panel)
	var page := VBoxContainer.new()
	page.custom_minimum_size.x = 760
	page.add_theme_constant_override("separation", 16)
	panel.add_child(page)
	page.add_child(Ui.label(interaction.chamber.title, 34))
	page.add_child(Ui.label(interaction.chamber.hint, 19, Ui.MUTED))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 24)
	page.add_child(sides)

	var game := _column(sides, "Game")
	game.add_child(Ui.button("Resume", toggle, 60, true))
	game.add_child(Ui.button("Undo", func():
		toggle()
		interaction.undo()))
	game.add_child(Ui.button("Restart chamber", func(): interaction.restart()))
	if not Net.online:
		game.add_child(Ui.button("Next chamber", func(): interaction.next_chamber()))
	game.add_child(Ui.button("Back to lobby", func(): Net.leave()))

	var talk := _column(sides, "Tell your partner")
	var quick := GridContainer.new()
	quick.columns = 2
	quick.add_theme_constant_override("h_separation", 10)
	quick.add_theme_constant_override("v_separation", 10)
	talk.add_child(quick)
	for word in ["Bigger", "Smaller", "Ready", "Wait"]:
		quick.add_child(Ui.button(word, func():
			interaction.send(word)
			toggle(), 52))
	if Net.online:
		var voice = Net.voice
		talk.add_child(Ui.label("Voice", 18, Ui.MUTED))
		_setting(talk, func(): return "Microphone: " + ("muted" if voice.muted else "on"), func(): voice.muted = not voice.muted)
		_setting(talk, func(): return "Talk mode: " + ("push to talk" if voice.push_to_talk else "open mic"), func(): voice.push_to_talk = not voice.push_to_talk)
		_setting(talk, func(): return "Mic pickup: " + voice.THRESHOLD_NAMES[voice.sensitivity].to_lower(), func(): voice.sensitivity = (voice.sensitivity + 1) % 3)
		_setting(talk, func(): return "Partner volume: %d%%" % roundi(voice.VOLUMES[voice.volume] * 100), voice.cycle_volume)

	if not interaction.touch:
		page.add_child(Ui.label("Tab switch, R restart, Z undo, E grab, Q ping, B mute, T talk\nJ/L turn, I/K tip, U/O roll, Shift 15° steps, wheel push or pull, V level, X square", 16, Ui.MUTED))
	visible = false

func _column(into: HBoxContainer, heading: String) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.add_theme_constant_override("separation", 10)
	made.add_child(Ui.label(heading, 18, Ui.MUTED))
	into.add_child(made)
	return made

func _setting(into: VBoxContainer, text: Callable, action: Callable) -> void:
	var made := Ui.button(text.call(), action, 48)
	made.add_theme_font_size_override("font_size", 19)
	made.pressed.connect(func(): made.text = text.call())
	into.add_child(made)

func toggle() -> void:
	visible = not visible
	if interaction.touch:
		interaction.touch.set_process_input(not visible)
		interaction.touch.reset()
