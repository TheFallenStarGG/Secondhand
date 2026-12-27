extends Node3D

const Player = preload("res://scripts/player.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Chambers = [preload("res://scripts/chamber_1.gd"), preload("res://scripts/chamber_2.gd"), preload("res://scripts/chamber_3.gd")]
const Marker = preload("res://scripts/marker.gd")
const Interaction = preload("res://scripts/interaction.gd")
const Avatar = preload("res://scripts/avatar.gd")
const Menu = preload("res://scripts/menu.gd")
const Hud = preload("res://scripts/hud.gd")
const Lobby = preload("res://scripts/lobby.gd")
const Hub = preload("res://scripts/hub.gd")
const Performer = preload("res://scripts/performer.gd")

var players: Array = []
var ghosts: Array = []

func _ready() -> void:
	_build_light()
	if not Engine.has_meta("mode"):
		if Engine.has_meta("in_lobby"):
			add_child(Hub.new())
			return
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var front := CanvasLayer.new()
		add_child(front)
		front.add_child(Lobby.new())
		return
	var mine: int = Net.side if Net.online else 0
	var chamber = Chambers[int(Engine.get_meta("level", 0))].new()
	add_child(chamber)
	var layer := CanvasLayer.new()
	add_child(layer)
	var shade := Shader.new()
	shade.code = "shader_type canvas_item; void fragment() { COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.35, 0.8, distance(UV, vec2(0.5))) * 0.7); }"
	var lens := ColorRect.new()
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lens_material := ShaderMaterial.new()
	lens_material.shader = shade
	lens.material = lens_material
	layer.add_child(lens)
	var touch = null
	if OS.has_feature("mobile"):
		touch = TouchControls.new()
		layer.add_child(touch)
	var markers: Array = []
	for side in 2:
		var player := Player.new()
		player.spawn = chamber.spawn(side)
		player.position = player.spawn
		player.active = side == mine
		player.touch = touch
		add_child(player)
		if Net.online and side != mine:
			player.set_physics_process(false)
		players.append(player)
		var marker := Marker.new()
		add_child(marker)
		markers.append(marker)
		ghosts.append(_ghost(chamber.tint(1 - side)))
	var interaction := Interaction.new()
	interaction.side = mine
	interaction.players = players
	interaction.markers = markers
	interaction.chamber = chamber
	interaction.touch = touch
	add_child(interaction)
	var performer := Performer.new()
	performer.game = interaction
	performer.ghosts = ghosts
	add_child(performer)
	var hud := Hud.new()
	hud.interaction = interaction
	layer.add_child(hud)
	var menu := Menu.new()
	menu.interaction = interaction
	interaction.menu = menu
	layer.add_child(menu)

func _process(delta: float) -> void:
	if players.is_empty():
		return
	if Net.online:
		Net.send_pose(players[Net.side].position, players[Net.side].rotation.y, players[Net.side].camera.rotation.x)
		if not Net.remote_pose.is_empty():
			var other = players[1 - Net.side]
			var blend: float = min(1.0, delta * 15.0)
			other.position = other.position.lerp(Net.remote_pose[0], blend)
			other.rotation.y = lerp_angle(other.rotation.y, Net.remote_pose[1], blend)
			other.camera.rotation.x = lerp_angle(other.camera.rotation.x, Net.remote_pose[2], blend)
	for side in 2:
		var shift: Vector3 = Vector3(1000, 0, 0) * (2 * side - 1)
		ghosts[side].position = players[1 - side].position + shift
		ghosts[side].rotation.y = players[1 - side].rotation.y

func _ghost(color: Color) -> Node3D:
	var ghost := Avatar.new()
	ghost.setup(color)
	add_child(ghost)
	return ghost

func _build_light() -> void:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.1
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	env.fog_enabled = true
	env.fog_density = 0.008
	env.fog_light_color = Color(0.2, 0.2, 0.24)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.12, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.ambient_light_energy = 0.35
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
