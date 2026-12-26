extends Node3D

const Tradeable = preload("res://scripts/tradeable.gd")

const OFFSET := Vector3(1000, 0, 0)
const SPAWN := Vector3(0, 0.1, 7)

func _ready() -> void:
	_side(Vector3.ZERO, Color(1.0, 0.82, 0.62))
	_side(OFFSET, Color(0.62, 0.78, 1.0))
	_object("A", 1, "Shipping box", Vector3(2, 2, 2), 80.0, Vector3(-3, 1, 0), Color(0.65, 0.45, 0.25))
	_object("B", 2, "Small box", Vector3(0.5, 0.5, 0.5), 5.0, OFFSET + Vector3(3, 0.25, 0), Color(0.7, 0.3, 0.25))

func in_exit(at: Vector3, side: int) -> bool:
	var local := at - OFFSET * side
	return abs(local.x) < 2.0 and abs(local.z + 9.0) < 1.5 and local.y > 1.8

func _side(origin: Vector3, tint: Color) -> void:
	_box(origin + Vector3(0, -0.5, 0), Vector3(16, 1, 22), _floor(tint))
	_box(origin + Vector3(0, 1, -8.5), Vector3(16, 2, 5), _floor(tint.darkened(0.15)))
	_box(origin + Vector3(0, 3, -11.25), Vector3(17, 6, 0.5), _flat(tint.darkened(0.4)))
	_box(origin + Vector3(0, 3, 11.25), Vector3(17, 6, 0.5), _flat(tint.darkened(0.4)))
	_box(origin + Vector3(-8.25, 3, 0), Vector3(0.5, 6, 22), _flat(tint.darkened(0.5)))
	_box(origin + Vector3(8.25, 3, 0), Vector3(0.5, 6, 22), _flat(tint.darkened(0.5)))
	var pad := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(4, 0.04, 3)
	pad.mesh = mesh
	var glow := _flat(Color(0.3, 1.0, 0.5))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pad.material_override = glow
	pad.position = origin + Vector3(0, 2.02, -9)
	add_child(pad)

func _object(side: String, id: int, title: String, extent: Vector3, weight: float, at: Vector3, color: Color) -> void:
	var object := Tradeable.new()
	object.setup(id, title, extent, weight, color)
	object.side = side
	object.position = at
	add_child(object)

func _box(at: Vector3, extent: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var mesh := BoxMesh.new()
	mesh.size = extent
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = extent
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material

func _floor(tint: Color) -> StandardMaterial3D:
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	image.fill(Color(0.7, 0.7, 0.7))
	image.set_pixel(0, 0, Color(0.5, 0.5, 0.5))
	image.set_pixel(1, 1, Color(0.5, 0.5, 0.5))
	var material := _flat(tint)
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return material
