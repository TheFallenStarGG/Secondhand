extends Control

signal look(delta: Vector2)
signal offer_pressed
signal offer_released
signal marker_pressed
signal marker_dragged(pixels: float)
signal switch_pressed
signal restart_pressed
signal undo_pressed
signal menu_pressed
signal grab_pressed
signal ping_pressed
signal rotate_dragged(angles: Vector3)
signal distance_dragged(metres: float)
signal level_pressed
signal reset_pressed

const STICK_RADIUS := 85.0

var lobby := false
var move := Vector2.ZERO
var move_finger := -1
var look_finger := -1
var jump_finger := -1
var offer_finger := -1
var marker_finger := -1
var talk_finger := -1
var jump_queued := false
var drag_fingers := {}
var holding := false
var editing := false
var origin := Vector2.ZERO
var knob := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func take_jump() -> bool:
	var queued := jump_queued
	jump_queued = false
	return queued

func _buttons() -> Dictionary:
	var list := {
		"JUMP": [size - Vector2(100, 100), 58.0],
		"OFFER": [size - Vector2(235, 150), 62.0],
		"GRAB": [size - Vector2(105, 250), 48.0],
		"MARK": [size - Vector2(365, 88), 46.0],
		"PING": [size - Vector2(250, 300), 36.0],
		"MENU": [Vector2(size.x - 70, 56), 30.0],
		"SWITCH": [Vector2(size.x - 148, 56), 30.0],
	}
	if lobby:
		return {"JUMP": list["JUMP"], "MENU": list["MENU"]}
	if Net.online:
		list.erase("SWITCH")
		if Net.voice.push_to_talk:
			list["TALK"] = [size - Vector2(100, 360), 40.0]
	if editing:
		var tools := ["ROTATE", "ROLL", "LEVEL", "SQUARE"]
		if holding:
			tools.insert(2, "DIST")
		for i in tools.size():
			list[tools[i]] = [Vector2(size.x / 2.0 + (i - (tools.size() - 1) / 2.0) * 92.0, size.y - 62), 38.0]
	return list

func _process(_delta: float) -> void:
	queue_redraw()

func reset() -> void:
	move_finger = -1
	look_finger = -1
	jump_finger = -1
	offer_finger = -1
	marker_finger = -1
	drag_fingers.clear()
	talk_finger = -1
	Net.voice.touch_talk = false
	move = Vector2.ZERO
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			var offset: Vector2 = (event.position - origin).limit_length(STICK_RADIUS)
			knob = origin + offset
			move = offset / STICK_RADIUS
			queue_redraw()
		elif drag_fingers.has(event.index):
			var mode: String = drag_fingers[event.index]
			if mode == "ROTATE":
				rotate_dragged.emit(Vector3(event.relative.x, event.relative.y, 0) * 0.012)
			elif mode == "ROLL":
				rotate_dragged.emit(Vector3(0, 0, -event.relative.x) * 0.012)
			else:
				distance_dragged.emit(-event.relative.y * 0.02)
		elif event.index == marker_finger:
			marker_dragged.emit(event.relative.x)
		elif event.index == look_finger or event.index == offer_finger or event.index == jump_finger:
			look.emit(event.relative)

func _press(index: int, at: Vector2) -> void:
	var buttons := _buttons()
	for title in buttons:
		if at.distance_to(buttons[title][0]) > buttons[title][1] * 1.15:
			continue
		match title:
			"JUMP":
				jump_finger = index
				jump_queued = true
			"OFFER":
				offer_finger = index
				offer_pressed.emit()
			"MARK":
				marker_finger = index
				marker_pressed.emit()
			"TALK":
				talk_finger = index
				Net.voice.touch_talk = true
			"GRAB": grab_pressed.emit()
			"PING": ping_pressed.emit()
			"MENU": menu_pressed.emit()
			"SWITCH": switch_pressed.emit()
			"LEVEL": level_pressed.emit()
			"SQUARE": reset_pressed.emit()
			_: drag_fingers[index] = title
		return
	if at.x < size.x * 0.45 and move_finger == -1:
		move_finger = index
		origin = at
		knob = at
	elif look_finger == -1:
		look_finger = index

func _release(index: int) -> void:
	drag_fingers.erase(index)
	if index == move_finger:
		move_finger = -1
		move = Vector2.ZERO
	if index == look_finger:
		look_finger = -1
	if index == jump_finger:
		jump_finger = -1
	if index == offer_finger:
		offer_finger = -1
		offer_released.emit()
	if index == marker_finger:
		marker_finger = -1
	if index == talk_finger:
		talk_finger = -1
		Net.voice.touch_talk = false
	queue_redraw()

func _draw() -> void:
	var idle := Vector2(150, size.y - 140)
	var base := origin if move_finger != -1 else idle
	var tip := knob if move_finger != -1 else idle
	draw_arc(base, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.3), 3, true)
	draw_circle(tip, 34, Color(1, 1, 1, 0.3))
	var pressed: Array = drag_fingers.values()
	if offer_finger != -1:
		pressed.append("OFFER")
	if marker_finger != -1:
		pressed.append("MARK")
	if jump_finger != -1:
		pressed.append("JUMP")
	if talk_finger != -1:
		pressed.append("TALK")
	var buttons := _buttons()
	for title in buttons:
		var c: Vector2 = buttons[title][0]
		var r: float = buttons[title][1]
		var accent := Color(0.35, 1.0, 0.6) if title == "OFFER" else Color.WHITE
		draw_circle(c, r, Color(accent, 0.4) if title in pressed else Color(0.05, 0.06, 0.09, 0.45))
		draw_arc(c, r, 0, TAU, 48, Color(accent, 0.7), 2, true)
		if title == "MENU":
			for y in [-8.0, 0.0, 8.0]:
				draw_line(c + Vector2(-11, y), c + Vector2(11, y), Color.WHITE, 3, true)
		else:
			var px := 18 if r > 55.0 else (15 if r > 40.0 else 12)
			var word: String = "SIDE" if title == "SWITCH" else title
			draw_string(ThemeDB.fallback_font, c + Vector2(-r, px * 0.36), word, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, Color.WHITE)
