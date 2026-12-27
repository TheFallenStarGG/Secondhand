extends Node

var game
var ghosts: Array = []
var last_carried: Array = [null, null]
var last_marker: Array = [Vector3.ZERO, Vector3.ZERO]
var last_shown: Array = [false, false]
var last_level: Array = [false, false]
var last_inbox: Array = [0.0, 0.0]
var last_turn: Array = [Basis.IDENTITY, Basis.IDENTITY]

func _ready() -> void:
	game.cued.connect(_on_cue)

func _on_cue(who: int, action: String) -> void:
	ghosts[1 - who].play(action)

func _process(_delta: float) -> void:
	for who in 2:
		var ghost = ghosts[1 - who]
		var held = game.carried[who]
		var offered = game.offers[who]
		var marker = game.markers[who]

		ghost.pitch = game.players[who].camera.rotation.x
		ghost.carrying = held != null
		ghost.offering = offered != null
		ghost.aiming = game.progress[who] > 0.0
		ghost.cheering = game.complete
		ghost.talking = Net.online and who != Net.side and Net.voice.heard > 0.0

		var turn: Basis = last_turn[who]
		if held and not game.holds[who].is_empty():
			ghost.reach = clamp((game.holds[who].gap - 0.5) / 4.0, 0.0, 1.0)
			turn = game.holds[who].rel
		elif offered and not game.shots[who].is_empty():
			turn = game.shots[who].rel

		if held != last_carried[who]:
			ghost.play("grab" if held else "drop")
		elif (held or offered) and not turn.is_equal_approx(last_turn[who]):
			ghost.play("twist")

		var at: Vector3 = marker.global_position
		if marker.visible and (not last_shown[who] or at.distance_to(last_marker[who]) > 0.05):
			ghost.play("mark")

		if game.level[who] != last_level[who]:
			ghost.play("nod")

		var receiver: int = 1 - who
		if game.inbox_time[receiver] > last_inbox[receiver] + 1.0:
			ghost.play(str(game.inbox[receiver]).to_lower())
		last_inbox[receiver] = game.inbox_time[receiver]

		last_carried[who] = held
		last_turn[who] = turn
		last_shown[who] = marker.visible
		last_marker[who] = at
		last_level[who] = game.level[who]
