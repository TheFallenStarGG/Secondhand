extends Node3D

const Player = preload("res://scripts/player.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

const Tradeable = preload("res://scripts/tradeable.gd")
const Marker = preload("res://scripts/marker.gd")
const Interaction = preload("res://scripts/interaction.gd")
const Hud = preload("res://scripts/hud.gd")

const ROOM := 10.0
const HEIGHT := 4.0

func _ready() -> void:
	_build_light()
	_build_room()
	_add_object(1, "Shipping box", Vector3(2, 2, 2), 80.0, Vector3(-2.8, 1.0, -2.5), Color(0.65, 0.45, 0.25))
	_add_object(2, "Small box", Vector3(0.5, 0.5, 0.5), 5.0, Vector3(2.5, 0.25, -1.0), Color(0.7, 0.3, 0.25))
	_add_object(3, "Plank", Vector3(3, 0.2, 0.6), 15.0, Vector3(1.0, 0.1, -3.8), Color(0.55, 0.38, 0.2))
	var marker := Marker.new()
	add_child(marker)
	var layer := CanvasLayer.new()
	add_child(layer)
	var player := Player.new()
	player.position = Vector3(0, 0.1, 3)
	var touch = null
	if OS.has_feature("mobile"):
		touch = TouchControls.new()
		layer.add_child(touch)
		player.touch = touch
	add_child(player)
	var interaction := Interaction.new()
	interaction.player = player
	interaction.camera = player.camera
	interaction.marker = marker
	interaction.touch = touch
	player.add_child(interaction)
	var hud := Hud.new()
	hud.interaction = interaction
	layer.add_child(hud)

func _add_object(id: int, title: String, size: Vector3, weight: float, at: Vector3, color: Color) -> void:
	var object := Tradeable.new()
	object.setup(id, title, size, weight, color)
	object.position = at
	add_child(object)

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

func _build_room() -> void:
	var half := ROOM / 2.0
	_box(Vector3(0, -0.5, 0), Vector3(ROOM, 1, ROOM), _floor_material())
	_box(Vector3(0, HEIGHT / 2.0, -half - 0.25), Vector3(ROOM + 1, HEIGHT, 0.5), _flat(0.55))
	_box(Vector3(0, HEIGHT / 2.0, half + 0.25), Vector3(ROOM + 1, HEIGHT, 0.5), _flat(0.55))
	_box(Vector3(-half - 0.25, HEIGHT / 2.0, 0), Vector3(0.5, HEIGHT, ROOM), _flat(0.45))
	_box(Vector3(half + 0.25, HEIGHT / 2.0, 0), Vector3(0.5, HEIGHT, ROOM), _flat(0.45))

func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _flat(shade: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(shade, shade, shade)
	return material

func _floor_material() -> StandardMaterial3D:
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	image.fill(Color(0.6, 0.6, 0.6))
	image.set_pixel(0, 0, Color(0.42, 0.42, 0.42))
	image.set_pixel(1, 1, Color(0.42, 0.42, 0.42))
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return material
