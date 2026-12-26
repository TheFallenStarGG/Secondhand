extends Node

const Tradeable = preload("res://scripts/tradeable.gd")

const LOCK_TIME := 0.6
const REACH := 30.0

var player: CharacterBody3D
var camera: Camera3D
var marker
var touch = null
var target = null
var locked = null
var progress := 0.0
var holding := false

func _ready() -> void:
	if touch:
		touch.offer_pressed.connect(press_offer)
		touch.offer_released.connect(release_offer)
		touch.marker_pressed.connect(place_marker)
		touch.marker_dragged.connect(_on_marker_drag)

func _unhandled_input(event: InputEvent) -> void:
	if touch or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press_offer()
			else:
				release_offer()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			place_marker()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			marker.turn(-PI / 12.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			marker.turn(PI / 12.0)

func _on_marker_drag(pixels: float) -> void:
	marker.turn(pixels * 0.012)

func press_offer() -> void:
	if locked:
		locked.set_state(0)
		locked = null
		return
	holding = true

func release_offer() -> void:
	holding = false
	progress = 0.0

func _cast() -> Dictionary:
	var from := camera.global_position
	var to := from - camera.global_basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	return camera.get_world_3d().direct_space_state.intersect_ray(query)

func place_marker() -> void:
	var hit := _cast()
	if hit:
		marker.place(hit.position, hit.normal, -camera.global_basis.z)

func distance_to(object: Node3D) -> float:
	var offset := object.global_position - player.global_position
	offset.y = 0.0
	return offset.length()

func _physics_process(delta: float) -> void:
	if not touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		release_offer()
	var hit := _cast()
	var seen = null
	if hit and hit.collider is Tradeable:
		seen = hit.collider
	if seen != target:
		if target and target != locked:
			target.set_state(0)
		target = seen
		progress = 0.0
	if target and target != locked:
		target.set_state(1)
	if holding and target and not locked:
		progress += delta / LOCK_TIME
		if progress >= 1.0:
			locked = target
			locked.set_state(2)
			holding = false
			progress = 0.0
