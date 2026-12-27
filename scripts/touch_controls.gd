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

const STICK_RADIUS := 110.0
const JUMP_RADIUS := 75.0
const BUTTON_RADIUS := 70.0

var move := Vector2.ZERO
var move_finger := -1
var look_finger := -1
var jump_finger := -1
var offer_finger := -1
var marker_finger := -1
var jump_queued := false
var drag_fingers := {}
const EXTRA := {"ROTATE": Vector2(170, 520), "ROLL": Vector2(365, 520), "DIST": Vector2(555, 520), "LEVEL": Vector2(555, 345), "SQUARE": Vector2(745, 345)}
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

func _jump_center() -> Vector2:
	return size - Vector2(170, 150)

func _offer_center() -> Vector2:
	return size - Vector2(170, 345)

func _marker_center() -> Vector2:
	return size - Vector2(365, 150)

func _switch_rect() -> Rect2:
	return Rect2(size.x - 230, 20, 200, 80)

func _restart_rect() -> Rect2:
	return Rect2(size.x - 450, 20, 200, 80)

func _undo_rect() -> Rect2:
	return Rect2(size.x - 670, 20, 200, 80)

func _next_rect() -> Rect2:
	return Rect2(size.x - 890, 20, 200, 80)

func _grab_center() -> Vector2:
	return size - Vector2(365, 345)

func _ping_center() -> Vector2:
	return size - Vector2(555, 150)

func reset() -> void:
	move_finger = -1
	look_finger = -1
	jump_finger = -1
	offer_finger = -1
	marker_finger = -1
	drag_fingers.clear()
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
	for title in EXTRA:
		if at.distance_to(size - EXTRA[title]) <= BUTTON_RADIUS * 1.2:
			if title == "LEVEL":
				level_pressed.emit()
			elif title == "SQUARE":
				reset_pressed.emit()
			else:
				drag_fingers[index] = title
			queue_redraw()
			return
	if _switch_rect().has_point(at):
		switch_pressed.emit()
	elif _restart_rect().has_point(at):
		restart_pressed.emit()
	elif _undo_rect().has_point(at):
		undo_pressed.emit()
	elif _next_rect().has_point(at):
		menu_pressed.emit()
	elif at.distance_to(_grab_center()) <= BUTTON_RADIUS * 1.2:
		grab_pressed.emit()
	elif at.distance_to(_ping_center()) <= BUTTON_RADIUS * 1.2:
		ping_pressed.emit()
	elif at.distance_to(_jump_center()) <= JUMP_RADIUS * 1.3:
		jump_finger = index
		jump_queued = true
	elif at.distance_to(_offer_center()) <= BUTTON_RADIUS * 1.2 and offer_finger == -1:
		offer_finger = index
		offer_pressed.emit()
	elif at.distance_to(_marker_center()) <= BUTTON_RADIUS * 1.2 and marker_finger == -1:
		marker_finger = index
		marker_pressed.emit()
	elif at.x < size.x * 0.45 and move_finger == -1:
		move_finger = index
		origin = at
		knob = at
	elif look_finger == -1:
		look_finger = index
	queue_redraw()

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
	queue_redraw()

func _draw() -> void:
	var idle := Vector2(200, size.y - 180)
	var base := origin if move_finger != -1 else idle
	var tip := knob if move_finger != -1 else idle
	draw_circle(base, STICK_RADIUS, Color(1, 1, 1, 0.15))
	draw_circle(tip, 50, Color(1, 1, 1, 0.4))
	draw_circle(_jump_center(), JUMP_RADIUS, Color(1, 1, 1, 0.45 if jump_finger != -1 else 0.25))
	draw_string(ThemeDB.fallback_font, _jump_center() + Vector2(-38, 10), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	_button(_offer_center(), "OFFER", offer_finger != -1)
	_button(_marker_center(), "MARK", marker_finger != -1)

	_top(_switch_rect(), "SWITCH")
	_top(_restart_rect(), "RESTART")
	_top(_undo_rect(), "UNDO")
	_top(_next_rect(), "MENU")
	_button(_grab_center(), "GRAB", false)
	_button(_ping_center(), "PING", false)
	for title in EXTRA:
		_button(size - EXTRA[title], title, title in drag_fingers.values())

func _top(rect: Rect2, title: String) -> void:
	draw_rect(rect, Color(1, 1, 1, 0.25))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 50), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 28)

func _button(center: Vector2, title: String, pressed: bool) -> void:
	draw_circle(center, BUTTON_RADIUS, Color(1, 1, 1, 0.45 if pressed else 0.25))
	draw_string(ThemeDB.fallback_font, center + Vector2(-BUTTON_RADIUS, 10), title, HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 28)
