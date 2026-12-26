extends Node

const Tradeable = preload("res://scripts/tradeable.gd")
const Swap = preload("res://scripts/swap.gd")

const LOCK_TIME := 0.6
const REACH := 40.0

var players: Array = []
var markers: Array = []
var chamber
var touch = null
var side := 0
var target = null
var offers: Array = [null, null]
var progress := 0.0
var holding := false
var countdown := -1.0
var message := ""
var message_time := 0.0
var complete := false
var done_time := 0.0
var history: Array = []
var votes: Array = [false, false]

func _ready() -> void:
	if touch:
		touch.offer_pressed.connect(press_offer)
		touch.offer_released.connect(release_offer)
		touch.marker_pressed.connect(place_marker)
		touch.marker_dragged.connect(_on_marker_drag)
		touch.switch_pressed.connect(switch_side)
		touch.restart_pressed.connect(restart)
		touch.undo_pressed.connect(undo)
		touch.next_pressed.connect(next_chamber)
	players[side].camera.make_current()

func _unhandled_input(event: InputEvent) -> void:
	if touch:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			switch_side()
		elif event.physical_keycode == KEY_R:
			restart()
		elif event.physical_keycode == KEY_Z:
			undo()
		elif event.physical_keycode == KEY_N:
			next_chamber()
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_offer()
		else:
			release_offer()
	elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		place_marker()
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		markers[side].turn(-PI / 12.0)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		markers[side].turn(PI / 12.0)

func _on_marker_drag(pixels: float) -> void:
	markers[side].turn(pixels * 0.012)

func switch_side() -> void:
	release_offer()
	if target and target != offers[side]:
		target.set_state(0)
	target = null
	players[side].active = false
	side = 1 - side
	players[side].active = true
	players[side].camera.make_current()

func restart() -> void:
	get_tree().reload_current_scene()

func next_chamber() -> void:
	Engine.set_meta("level", (int(Engine.get_meta("level", 0)) + 1) % 3)
	restart()

func undo() -> void:
	if history.is_empty():
		say("Nothing to undo")
		return
	votes[side] = true
	if not votes[1 - side]:
		say("Undo requested. Partner must press Undo too")
		return
	for state in history.pop_back():
		var object = state[0]
		object.apply_factor(state[2])
		object.side = state[3]
		object.global_transform = state[1]
		object.linear_velocity = Vector3.ZERO
		object.angular_velocity = Vector3.ZERO
		object.sleeping = false
	offers = [null, null]
	votes = [false, false]
	complete = false
	done_time = 0.0
	target = null
	for object in chamber.objects:
		object.set_state(0)
	say("Rewound")

func press_offer() -> void:
	if offers[side]:
		offers[side].set_state(0)
		offers[side] = null
		countdown = -1.0
		return
	holding = true

func release_offer() -> void:
	holding = false
	progress = 0.0

func _cast() -> Dictionary:
	var camera: Camera3D = players[side].camera
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	query.exclude = [players[side].get_rid()]
	return camera.get_world_3d().direct_space_state.intersect_ray(query)

func place_marker() -> void:
	var hit := _cast()
	if hit:
		markers[side].place(chamber.snap(hit.position), hit.normal, -players[side].camera.global_basis.z)

func distance_to(object: Node3D, who: int) -> float:
	var offset: Vector3 = object.global_position - players[who].global_position
	offset.y = 0.0
	return offset.length()

func say(text: String) -> void:
	message = text
	message_time = 2.5

func _physics_process(delta: float) -> void:
	message_time -= delta
	if not touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		release_offer()
	var hit := _cast()
	var seen = null
	if hit and hit.collider is Tradeable:
		seen = hit.collider
	if seen != target:
		if target and target != offers[side]:
			target.set_state(0)
		target = seen
		progress = 0.0
	if target and target != offers[side]:
		target.set_state(1)
	if holding and target and not offers[side]:
		progress += delta / LOCK_TIME
		if progress >= 1.0:
			offers[side] = target
			target.set_state(2)
			release_offer()
			if not markers[side].visible:
				say("Place your marker so something can arrive")
	_run_countdown(delta)
	chamber.update_doors(delta, players)
	complete = complete or (chamber.in_exit(players[0].global_position, 0) and chamber.in_exit(players[1].global_position, 1))
	if complete:
		done_time += delta
		if done_time > 4.0:
			next_chamber()

func _run_countdown(delta: float) -> void:
	if not (offers[0] and offers[1] and markers[0].visible and markers[1].visible):
		countdown = -1.0
		return
	if countdown < 0.0:
		countdown = 3.0
	countdown -= delta
	if countdown <= 0.0:
		countdown = -1.0
		_swap()

func _swap() -> void:
	var leaving: Array[RID] = [offers[0].get_rid(), offers[1].get_rid()]
	var factors: Array = []
	var targets: Array = []
	var ok := true
	for from in 2:
		var object = offers[from]
		var factor: float = object.factor_at(distance_to(object, from))
		var place: Transform3D = Swap.plan(object, players[from].global_position, markers[1 - from], factor)
		ok = ok and Swap.fits(object, place, factor, leaving)
		factors.append(factor)
		targets.append(place)
	if ok:
		var snapshot: Array = []
		for object in chamber.objects:
			snapshot.append([object, object.global_transform, object.scale_factor, object.side])
		history.append(snapshot)
		votes = [false, false]
		for from in 2:
			Swap.move(offers[from], targets[from], factors[from], "B" if from == 0 else "A")
		say("Traded!")
	else:
		Input.vibrate_handheld(300)
		say("No room at a marker. Nothing moved")
	for from in 2:
		offers[from].set_state(0)
		offers[from] = null
	for marker in markers:
		if ok:
			marker.visible = false
	target = null
