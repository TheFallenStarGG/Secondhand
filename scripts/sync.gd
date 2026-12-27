extends Node

const ROUTED := ["press_offer", "release_offer", "place_marker", "turn_marker", "grab", "push", "rotate_object", "reset_angle", "toggle_level", "undo", "restart"]

var game
var timer := 0.0
var refresh := 0.0
var last := ""
var goals := {}
var pending := {}
var pressing := false
var born := 0

func current() -> bool:
	return is_inside_tree() and born == Net.epoch

func client() -> bool:
	return Net.online and Net.side == 1

func _ready() -> void:
	born = Net.epoch
	Net.received.connect(_on_message)
	if client():
		for object in game.chamber.objects:
			object.freeze = true

func ask(action: String, value = null) -> void:
	if action in ["push", "rotate_object", "turn_marker"]:
		pending[action] = pending[action] + value if pending.has(action) else value
	else:
		_act(action, value)

func _act(action: String, value) -> void:
	if value is Vector3:
		value = [value.x, value.y, value.z]
	var player = game.players[1]
	Net.send_msg({"t": "a", "e": Net.epoch, "n": action, "v": value, "p": [player.position.x, player.position.y, player.position.z, player.rotation.y, player.camera.rotation.x]})

func _physics_process(delta: float) -> void:
	if not Net.online or not current():
		return
	if client():
		_follow()
	timer += delta
	if timer < (0.1 if Net.relay else 0.05):
		return
	if client():
		for action in pending:
			_act(action, pending[action])
		pending.clear()
	else:
		var state := _encode()
		var text := JSON.stringify(state)
		refresh += timer
		if text != last or refresh > 1.0:
			Net.send_msg(state, false)
			last = text
			refresh = 0.0
	timer = 0.0

func _follow() -> void:
	for object in goals:
		if object in game.carried:
			continue
		var goal: Transform3D = goals[object]
		if object.global_position.distance_to(goal.origin) > 3.0:
			object.global_transform = goal
		else:
			object.global_transform = object.global_transform.interpolate_with(goal, 0.4)

func _on_message(data: Dictionary) -> void:
	if not current():
		return
	match data.get("t", ""):
		"a":
			if not client() and int(data.e) == Net.epoch and data.n in ROUTED:
				_perform(data)
		"s":
			if client() and int(data.e) == Net.epoch:
				_apply(data)
		"cue":
			if client():
				game.cued.emit(int(data.w), str(data.n))
		"say":
			game.show_text(data.text)
		"note":
			game.inbox[Net.side] = data.text
			game.inbox_time[Net.side] = 20.0
		"ping":
			game.beacon(Vector3(data.p[0], data.p[1], data.p[2]), int(data.s))
		"buzz":
			Input.vibrate_handheld(300)

func _perform(data: Dictionary) -> void:
	var player = game.players[1]
	var p: Array = data.p
	player.position = Vector3(p[0], p[1], p[2])
	player.rotation.y = p[3]
	player.camera.rotation.x = p[4]
	Net.remote_pose = [player.position, p[3], p[4]]
	var mine: int = game.side
	game.side = 1
	var value = data.v
	if value is Array:
		value = Vector3(value[0], value[1], value[2])
	if value == null:
		game.call(data.n)
	else:
		game.call(data.n, value)
	game.side = mine

func _floats(values: Array) -> Array:
	return values.map(func(v): return snappedf(v, 0.001))

func _basis(b: Basis) -> Array:
	return _floats([b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z])

func _to_basis(a: Array) -> Basis:
	return Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))

func _transform(t: Transform3D) -> Array:
	return _basis(t.basis) + _floats([t.origin.x, t.origin.y, t.origin.z])

func _to_transform(a: Array) -> Transform3D:
	return Transform3D(_to_basis(a), Vector3(a[9], a[10], a[11]))

func _index(object) -> int:
	return game.chamber.objects.find(object) if object else -1

func _encode() -> Dictionary:
	var objects: Array = []
	for object in game.chamber.objects:
		objects.append([_transform(object.global_transform), object.scale_factor, object.side, object.collision_layer])
	var shots: Array = []
	var holds: Array = []
	var markers: Array = []
	for who in 2:
		var shot: Dictionary = game.shots[who]
		shots.append(null if shot.is_empty() else [_basis(shot.rel), shot.factor, shot.distance, shot.raw])
		var hold: Dictionary = game.holds[who]
		holds.append(null if hold.is_empty() else [_basis(hold.rel), snappedf(hold.gap, 0.001)])
		markers.append([_transform(game.markers[who].global_transform), game.markers[who].visible])
	var doors: Array = []
	for door in game.chamber.doors:
		doors.append([snappedf(door.panel.position.y, 0.01), door.label.text if door.label else ""])
	return {
		"t": "s", "e": Net.epoch, "o": objects, "sh": shots, "h": holds, "m": markers, "d": doors,
		"off": [_index(game.offers[0]), _index(game.offers[1])],
		"car": [_index(game.carried[0]), _index(game.carried[1])],
		"cd": snappedf(game.countdown, 0.1), "c": game.complete, "lv": game.level.duplicate(),
		"pr": [snappedf(game.progress[0], 0.05), snappedf(game.progress[1], 0.05)],
	}

func _apply(data: Dictionary) -> void:
	var all: Array = game.chamber.objects
	for i in all.size():
		var object = all[i]
		var state: Array = data.o[i]
		if not is_equal_approx(object.scale_factor, state[1]):
			object.apply_factor(state[1])
		object.side = state[2]
		object.collision_layer = int(state[3])
		goals[object] = _to_transform(state[0])
	for who in 2:
		var offer := int(data.off[who])
		var carry := int(data.car[who])
		game.offers[who] = all[offer] if offer >= 0 else null
		game.carried[who] = all[carry] if carry >= 0 else null
		var shot = data.sh[who]
		game.shots[who] = {} if shot == null else {"rel": _to_basis(shot[0]), "factor": shot[1], "distance": shot[2], "raw": shot[3]}
		var hold = data.h[who]
		game.holds[who] = {} if hold == null else {"rel": _to_basis(hold[0]), "gap": hold[1]}
		game.markers[who].global_transform = _to_transform(data.m[who][0])
		game.markers[who].visible = data.m[who][1]
		game.level[who] = data.lv[who]
	var held = game.carried[1]
	game.players[1].load_weight = held.mass if held else 0.0
	game.countdown = data.cd
	game.complete = data.c
	game.progress = [data.pr[0], data.pr[1]]
	for i in game.chamber.doors.size():
		var door: Dictionary = game.chamber.doors[i]
		door.panel.position.y = data.d[i][0]
		if door.label:
			door.label.text = data.d[i][1]
