extends Node3D

const Player = preload("res://scripts/player.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Chamber = preload("res://scripts/chamber_1.gd")
const Marker = preload("res://scripts/marker.gd")
const Interaction = preload("res://scripts/interaction.gd")
const Hud = preload("res://scripts/hud.gd")

var players: Array = []
var ghosts: Array = []

func _ready() -> void:
	_build_light()
	var chamber := Chamber.new()
	add_child(chamber)
	var layer := CanvasLayer.new()
	add_child(layer)
	var touch = null
	if OS.has_feature("mobile"):
		touch = TouchControls.new()
		layer.add_child(touch)
	var markers: Array = []
	for side in 2:
		var player := Player.new()
		player.spawn = Chamber.SPAWN + Chamber.OFFSET * side
		player.position = player.spawn
		player.active = side == 0
		player.touch = touch
		add_child(player)
		players.append(player)
		var marker := Marker.new()
		add_child(marker)
		markers.append(marker)
		ghosts.append(_ghost())
	var interaction := Interaction.new()
	interaction.players = players
	interaction.markers = markers
	interaction.chamber = chamber
	interaction.touch = touch
	add_child(interaction)
	var hud := Hud.new()
	hud.interaction = interaction
	layer.add_child(hud)

func _process(_delta: float) -> void:
	for side in 2:
		var shift: Vector3 = Chamber.OFFSET * (1 - 2 * side)
		ghosts[side].position = players[1 - side].position + shift + Vector3(0, 0.85, 0)

func _ghost() -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.3
	mesh.height = 1.7
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.5, 1.0, 1.0, 0.35)
	material.no_depth_test = true
	var ghost := MeshInstance3D.new()
	ghost.mesh = mesh
	ghost.material_override = material
	add_child(ghost)
	return ghost

func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.12, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.8
	add_child(sun)
