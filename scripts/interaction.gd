extends Node

const Tradeable = preload("res://scripts/tradeable.gd")
const Swap = preload("res://scripts/swap.gd")

const LOCK_TIME := 0.6
const REACH := 40.0
const CARRY_LIMIT := 250.0
const GRAB_RANGE := 4.0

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
var carried: Array = [null, null]
var inbox: Array = ["", ""]
var inbox_time: Array = [0.0, 0.0]
var menu
var shots: Array = [{}, {}]
var holds: Array = [{}, {}]
var level: Array = [false, false]
var previews: Array = [null, null]
var keys_down := {}

func _ready() -> void:
	if touch:
		touch.offer_pressed.connect(press_offer)
		touch.offer_released.connect(release_offer)
		touch.marker_pressed.connect(place_marker)
		touch.marker_dragged.connect(_on_marker_drag)
		touch.switch_pressed.connect(switch_side)
		touch.restart_pressed.connect(restart)
		touch.undo_pressed.connect(undo)
		touch.menu_pressed.connect(toggle_menu)
		touch.grab_pressed.connect(grab)
		touch.ping_pressed.connect(ping)
		touch.rotate_dragged.connect(rotate_object)
		touch.distance_dragged.connect(push)
		touch.level_pressed.connect(toggle_level)
		touch.reset_pressed.connect(reset_angle)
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
		elif event.physical_keycode == KEY_E:
			grab()
		elif event.physical_keycode == KEY_Q:
			ping()
		elif event.physical_keycode == KEY_V:
			toggle_level()
		elif event.physical_keycode == KEY_X:
			reset_angle()
		elif event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_M:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			toggle_menu()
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
		wheel(1.0)
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		wheel(-1.0)

func _on_marker_drag(pixels: float) -> void:
	markers[side].turn(pixels * 0.012)

func switch_side() -> void:
	if Net.online:
		return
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

func toggle_menu() -> void:
	release_offer()
	menu.toggle()

func send(text: String) -> void:
	inbox[1 - side] = text
	inbox_time[1 - side] = 20.0
	say("Sent: " + text)

func drop(who: int) -> void:
	var object = carried[who]
	if object:
		object.freeze = false
		object.collision_layer = 1
		object.sleeping = false
		carried[who] = null
		players[who].load_weight = 0.0

func grab() -> void:
	if carried[side]:
		drop(side)
		return
	if not target:
		say("Aim at something to pick it up")
		return
	var camera: Camera3D = players[side].camera
	var gap: float = camera.global_position.distance_to(target.nearest_point(camera.global_position))
	if target.mass > CARRY_LIMIT:
		say("Too heavy: %d kg (limit %d kg). Trade it smaller" % [roundi(target.mass), int(CARRY_LIMIT)])
	elif gap > GRAB_RANGE:
		say("Too far: get within %d m" % int(GRAB_RANGE))
	elif carried[1 - side] == target:
		say("Your partner has it")
	else:
		carried[side] = target
		holds[side] = {"rel": camera.global_basis.inverse() * target.global_basis, "gap": max(gap, 0.6)}
		players[side].load_weight = target.mass
		target.freeze = true
		target.collision_layer = 0

func wheel(step: float) -> void:
	if carried[side]:
		push(step * 0.25)
	else:
		markers[side].turn(step * PI / 12.0)

func push(amount: float) -> void:
	if carried[side]:
		holds[side].gap = clamp(holds[side].gap + amount, 0.5, 15.0)

func rotate_object(angles: Vector3) -> void:
	var turn := Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, angles.y) * Basis(Vector3.BACK, angles.z)
	if carried[side]:
		holds[side].rel = (turn * holds[side].rel).orthonormalized()
		if offers[side] == carried[side]:
			_sync_held()
	elif offers[side]:
		shots[side].rel = (turn * shots[side].rel).orthonormalized()

func reset_angle() -> void:
	if carried[side]:
		holds[side].rel = Basis.IDENTITY
	if offers[side]:
		if offers[side] == carried[side]:
			_sync_held()
		else:
			shots[side].rel = Basis.IDENTITY
	say("Angle squared to view")

func _sync_held() -> void:
	var camera: Camera3D = players[side].camera
	shots[side].rel = Swap.view_basis(camera, level[side]).inverse() * camera.global_basis * holds[side].rel

func toggle_level() -> void:
	level[side] = not level[side]
	say("Level ON: head tilt ignored" if level[side] else "Level OFF: exact view angle")
	if offers[side]:
		say("Re-lock to apply")

func _rotate_keys(delta: float) -> void:
	if touch:
		return
	var axis := Vector3(
		float(Input.is_physical_key_pressed(KEY_L)) - float(Input.is_physical_key_pressed(KEY_J)),
		float(Input.is_physical_key_pressed(KEY_K)) - float(Input.is_physical_key_pressed(KEY_I)),
		float(Input.is_physical_key_pressed(KEY_U)) - float(Input.is_physical_key_pressed(KEY_O)))
	if axis == Vector3.ZERO:
		keys_down.clear()
	elif Input.is_physical_key_pressed(KEY_SHIFT):
		if not keys_down.has(axis):
			keys_down = {axis: true}
			rotate_object(axis * deg_to_rad(15.0))
	else:
		rotate_object(axis * delta * 1.6)

func ping() -> void:
	var hit := _cast()
	if not hit:
		return
	for who in 2:
		var beacon := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.03
		mesh.bottom_radius = 0.18
		mesh.height = 1.2
		beacon.mesh = mesh
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.3, 0.8)
		material.no_depth_test = true
		beacon.material_override = material
		chamber.add_child(beacon)
		beacon.position = hit.position + Vector3(1000.0 * (who - side), 0.7, 0)
		var tween := beacon.create_tween()
		tween.tween_property(beacon, "scale", Vector3(1.5, 1, 1.5), 0.4).set_trans(Tween.TRANS_SINE)
		tween.tween_interval(6.0)
		tween.tween_callback(beacon.queue_free)

func _carry() -> void:
	for who in 2:
		var object = carried[who]
		if object:
			var camera: Camera3D = players[who].camera
			var forward := -camera.global_basis.z
			var basis: Basis = (camera.global_basis * holds[who].rel).orthonormalized()
			var deep := Swap.support(basis, object.current_size(), forward)
			var from := camera.global_position
			var to: Vector3 = from + forward * (holds[who].gap + deep)
			var query := PhysicsRayQueryParameters3D.create(from, to)
			query.exclude = [players[who].get_rid()]
			var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
			if hit:
				to = hit.position + hit.normal * Swap.support(basis, object.current_size(), hit.normal)
			object.global_transform = Transform3D(basis, to)

func _leaving() -> Array[RID]:
	var list: Array[RID] = []
	for offer in offers:
		if offer:
			list.append(offer.get_rid())
	return list

func arrival(from: int) -> Dictionary:
	if not offers[from] or not markers[1 - from].visible:
		return {}
	var place: Transform3D = Swap.plan(offers[from], shots[from], markers[1 - from], chamber.is_socket(markers[1 - from].global_position - markers[1 - from].global_basis.y * 0.03))
	return {"place": place, "blocker": Swap.blocker(offers[from], place, shots[from].factor, _leaving())}

func _update_previews() -> void:
	for from in 2:
		var info := arrival(from)
		if info.is_empty():
			if previews[from]:
				previews[from].visible = false
			continue
		if not previews[from]:
			var made := Node3D.new()
			var front := Label3D.new()
			front.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			front.no_depth_test = true
			front.font_size = 36
			front.outline_size = 10
			made.add_child(front)
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for i in 12:
				var edge := MeshInstance3D.new()
				edge.mesh = BoxMesh.new()
				edge.material_override = material
				edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				made.add_child(edge)
			chamber.add_child(made)
			previews[from] = made
		var ghost: Node3D = previews[from]
		var size: Vector3 = offers[from].base_size * shots[from].factor
		ghost.global_transform = info.place
		var index := 1
		for axis in 3:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			for a in [-0.5, 0.5]:
				for b in [-0.5, 0.5]:
					var edge: MeshInstance3D = ghost.get_child(index)
					var thick := Vector3.ONE * 0.025
					thick[axis] = size[axis] + 0.025
					var at := Vector3.ZERO
					at[u] = a * size[u]
					at[v] = b * size[v]
					edge.mesh.size = thick
					edge.position = at
					edge.material_override.albedo_color = Color(1.0, 0.3, 0.25) if info.blocker else Color(0.3, 1.0, 0.55)
					index += 1
		ghost.get_child(0).text = offers[from].display_name
		ghost.visible = true

func next_chamber() -> void:
	if Net.online:
		return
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
	drop(0)
	drop(1)
	for state in history.pop_back():
		var object = state[0]
		object.apply_factor(state[2])
		object.side = state[3]
		object.global_transform = state[1]
		object.linear_velocity = Vector3.ZERO
		object.angular_velocity = Vector3.ZERO
		object.sleeping = false
	offers = [null, null]
	shots = [{}, {}]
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

func _cast(skip = null) -> Dictionary:
	var camera: Camera3D = players[side].camera
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	query.exclude = [players[side].get_rid()]
	if skip:
		query.exclude = [players[side].get_rid(), skip.get_rid()]
	return camera.get_world_3d().direct_space_state.intersect_ray(query)

func place_marker() -> void:
	var hit := _cast(offers[side])
	if hit:
		markers[side].place(chamber.snap(hit.position), hit.normal, -players[side].camera.global_basis.z)

func say(text: String) -> void:
	message = text
	message_time = 2.5

func _physics_process(delta: float) -> void:
	message_time -= delta
	for who in 2:
		inbox_time[who] -= delta
	_rotate_keys(delta)
	_carry()
	if not touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		release_offer()
	var hit := _cast()
	var seen = null
	if hit and hit.collider is Tradeable:
		seen = hit.collider
	if carried[side]:
		seen = carried[side]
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
			shots[side] = Swap.capture(target, players[side].camera, level[side])
			target.set_state(2)
			release_offer()
			if not markers[side].visible:
				say("Place your marker so something can arrive")
	var returned: String = chamber.recover()
	if returned:
		say(returned + " was out of reach and has been returned")
	_update_previews()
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
	drop(0)
	drop(1)
	var factors: Array = []
	var targets: Array = []
	var problem := ""
	for from in 2:
		var info := arrival(from)
		if info.blocker:
			problem = "%s %s" % [offers[from].display_name, info.blocker]
		factors.append(shots[from].factor)
		targets.append(info.place)
	var ok := problem == ""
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
		say("Nothing moved: " + problem)
	for from in 2:
		offers[from].set_state(0)
		offers[from] = null
		shots[from] = {}
	for marker in markers:
		if ok:
			marker.visible = false
	target = null
