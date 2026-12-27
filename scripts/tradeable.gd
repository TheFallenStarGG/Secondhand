extends RigidBody3D

const Art = preload("res://scripts/art.gd")
const WOOD := Color(0.62, 0.42, 0.22)
const DARK := Color(0.32, 0.2, 0.11)
const IRON := Color(0.25, 0.27, 0.3)
const RUST := Color(0.55, 0.25, 0.18)
const STONE := Color(0.5, 0.48, 0.45)

var kind := "crate"
var display_name := ""
var base_size := Vector3.ONE
var base_mass := 1.0
var scale_factor := 1.0
var side := "A"
var trim: StandardMaterial3D

func setup(type: String, title: String, size: Vector3, weight: float) -> void:
	kind = type
	display_name = title
	base_size = size
	base_mass = weight
	_rebuild()

func current_size() -> Vector3:
	return base_size * scale_factor

func longest_side() -> float:
	return max(base_size.x, max(base_size.y, base_size.z))

func nearest_point(from: Vector3) -> Vector3:
	var half := current_size() / 2.0
	return global_transform * (global_transform.affine_inverse() * from).clamp(-half, half)

func apply_factor(factor: float) -> void:
	scale_factor = factor
	_rebuild()

func set_state(state: int) -> void:
	trim.albedo_color = [Color(1.0, 0.75, 0.2), Color.WHITE, Color(0.2, 1.0, 0.4)][state]

func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	mass = base_mass * pow(scale_factor, 3)
	var shape := BoxShape3D.new()
	shape.size = current_size()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	match kind:
		"crate":
			_part(0, Vector3.ZERO, Vector3(0.92, 0.92, 0.92), WOOD)
			for x in [-0.44, 0.44]:
				for z in [-0.44, 0.44]:
					_part(0, Vector3(x, 0, z), Vector3(0.12, 1, 0.12), DARK)
			for y in [-0.44, 0.0, 0.44]:
				_part(0, Vector3(0, y, 0), Vector3(0.96, 0.08, 0.96), DARK)
		"barrel":
			_part(1, Vector3.ZERO, Vector3(0.9, 1, 0.9), WOOD)
			for y in [-0.34, 0.0, 0.34]:
				_part(1, Vector3(0, y, 0), Vector3(0.97, 0.08, 0.97), IRON)
		"anvil":
			_part(0, Vector3(0, -0.38, 0), Vector3(0.8, 0.24, 0.8), IRON)
			_part(0, Vector3(0, -0.05, 0), Vector3(0.45, 0.45, 0.45), IRON)
			_part(0, Vector3(0, 0.33, 0), Vector3(1, 0.34, 0.6), IRON.lightened(0.15))
		"plank":
			for z in [-0.34, 0.0, 0.34]:
				_part(0, Vector3(0, 0, z), Vector3(1, 0.85, 0.31), WOOD)
			for x in [-0.4, 0.0, 0.4]:
				_part(0, Vector3(x, 0, 0), Vector3(0.03, 1, 1), DARK)
		"girder":
			_part(0, Vector3(0, 0.38, 0), Vector3(1, 0.24, 1), RUST)
			_part(0, Vector3(0, -0.38, 0), Vector3(1, 0.24, 1), RUST)
			_part(0, Vector3.ZERO, Vector3(1, 0.55, 0.25), RUST.darkened(0.2))
			for x in [-0.45, -0.22, 0.0, 0.22, 0.45]:
				_part(0, Vector3(x, 0, 0), Vector3(0.015, 0.55, 0.85), RUST)
		"boulder":
			_part(2, Vector3.ZERO, Vector3(0.95, 1, 0.95), STONE)
			_part(2, Vector3(0.18, -0.2, 0.15), Vector3(0.65, 0.6, 0.7), STONE.darkened(0.15))
			_part(2, Vector3(-0.2, 0.15, -0.14), Vector3(0.6, 0.65, 0.7), STONE.lightened(0.1))
		"statue":
			_part(0, Vector3(0, -0.4, 0), Vector3(1, 0.2, 1), STONE.darkened(0.2))
			_part(1, Vector3(0, -0.05, 0), Vector3(0.6, 0.5, 0.6), STONE)
			_part(0, Vector3(0, 0.12, 0), Vector3(0.9, 0.1, 0.35), STONE)
			_part(2, Vector3(0, 0.35, 0), Vector3(0.55, 0.3, 0.55), STONE.lightened(0.15))
	if kind == "crate" or kind == "girder":
		for x in [-0.44, 0.44]:
			for y in [-0.44, 0.44]:
				for z in [-0.49, 0.49]:
					_part(2, Vector3(x, y, z), Vector3.ONE * 0.07 / current_size(), IRON)
	_build_trim()

func _part(shape: int, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh: Mesh
	var extent := size * current_size()
	if shape == 0:
		mesh = Art.rounded(extent, 0.04)
	elif shape == 1:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 48
		cylinder.top_radius = 0.5
		cylinder.bottom_radius = 0.5
		cylinder.height = 1.0
		mesh = cylinder
	elif shape == 2:
		var sphere := SphereMesh.new()
		mesh = sphere
	if shape == 2 and kind == "boulder":
		mesh = Art.rock(Vector3.ONE)
	var type := "stone"
	if color.r > color.b * 1.6:
		type = "wood"
	if kind in ["anvil", "girder"] or color == IRON:
		type = "metal"
	var material := Art.material(color, type)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at * current_size()
	if shape != 0:
		visual.scale = extent
	add_child(visual)

func _build_trim() -> void:
	trim = StandardMaterial3D.new()
	trim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var half := current_size() / 2.0
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var size := Vector3.ONE * 0.03
				size[axis] = half[axis] * 2.0 + 0.03
				var at := Vector3.ZERO
				at[u] = a * half[u]
				at[v] = b * half[v]
				var mesh := BoxMesh.new()
				mesh.size = size
				var edge := MeshInstance3D.new()
				edge.mesh = mesh
				edge.material_override = trim
				edge.position = at
				add_child(edge)
	set_state(0)
