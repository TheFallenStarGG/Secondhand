extends Node3D

const Player = preload("res://scripts/player.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Chambers = [preload("res://scripts/chamber_1.gd"), preload("res://scripts/chamber_2.gd"), preload("res://scripts/chamber_3.gd")]
const Marker = preload("res://scripts/marker.gd")
const Interaction = preload("res://scripts/interaction.gd")
const Hud = preload("res://scripts/hud.gd")

var players: Array = []
var ghosts: Array = []

func _ready() -> void:
	_build_light()
	var chamber = Chambers[int(Engine.get_meta("level", 0))].new()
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
		player.spawn = chamber.spawn(side)
		player.position = player.spawn
		player.active = side == 0
		player.touch = touch
		add_child(player)
		players.append(player)
		var marker := Marker.new()
		add_child(marker)
		markers.append(marker)
		ghosts.append(_ghost(chamber.tint(1 - side)))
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
		var shift: Vector3 = Vector3(1000, 0, 0) * (2 * side - 1)
		ghosts[side].position = players[1 - side].position + shift
		ghosts[side].rotation.y = players[1 - side].rotation.y

func _ghost(color: Color) -> Node3D:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, depth_test_disabled, blend_mix, cull_back; uniform vec4 tint : source_color; void fragment() { float rim = 1.0 - abs(dot(NORMAL, VIEW)); ALBEDO = tint.rgb; ALPHA = clamp(0.12 + smoothstep(0.35, 0.8, rim), 0.0, 1.0); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", color.lightened(0.2))
	var ghost := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.3
	body.height = 1.25
	var head := SphereMesh.new()
	head.radius = 0.24
	head.height = 0.48
	var visor := BoxMesh.new()
	visor.size = Vector3(0.3, 0.08, 0.1)
	for part in [[body, Vector3(0, 0.65, 0)], [head, Vector3(0, 1.52, 0)], [visor, Vector3(0, 1.55, -0.24)]]:
		var visual := MeshInstance3D.new()
		visual.mesh = part[0]
		visual.position = part[1]
		visual.material_override = material
		ghost.add_child(visual)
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
