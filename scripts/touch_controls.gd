extends Control

signal look(delta: Vector2)

const STICK_RADIUS := 110.0
const JUMP_RADIUS := 75.0

var move := Vector2.ZERO
var move_finger := -1
var look_finger := -1
var jump_finger := -1
var jump_queued := false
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
		elif event.index == look_finger:
			look.emit(event.relative)

func _press(index: int, at: Vector2) -> void:
	if at.distance_to(_jump_center()) <= JUMP_RADIUS * 1.3:
		jump_finger = index
		jump_queued = true
	elif at.x < size.x * 0.45 and move_finger == -1:
		move_finger = index
		origin = at
		knob = at
	elif look_finger == -1:
		look_finger = index
	queue_redraw()

func _release(index: int) -> void:
	if index == move_finger:
		move_finger = -1
		move = Vector2.ZERO
	if index == look_finger:
		look_finger = -1
	if index == jump_finger:
		jump_finger = -1
	queue_redraw()

func _draw() -> void:
	var idle := Vector2(200, size.y - 180)
	var base := origin if move_finger != -1 else idle
	var tip := knob if move_finger != -1 else idle
	draw_circle(base, STICK_RADIUS, Color(1, 1, 1, 0.15))
	draw_circle(tip, 50, Color(1, 1, 1, 0.4))
	draw_circle(_jump_center(), JUMP_RADIUS, Color(1, 1, 1, 0.45 if jump_finger != -1 else 0.25))
	draw_string(ThemeDB.fallback_font, _jump_center() + Vector2(-38, 10), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
