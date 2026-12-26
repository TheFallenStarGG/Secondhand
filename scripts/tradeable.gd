extends RigidBody3D

const IDLE := Color(1.0, 0.75, 0.2)
const AIMED := Color(1.0, 1.0, 1.0)
const LOCKED := Color(0.2, 1.0, 0.4)

var object_id := 0
var display_name := ""
var base_size := Vector3.ONE
var base_mass := 1.0
var scale_factor := 1.0
var side := "A"
var trim: StandardMaterial3D
var tint := Color.WHITE

func setup(id: int, title: String, size: Vector3, weight: float, color: Color) -> void:
	object_id = id
	display_name = title
	base_size = size
	base_mass = weight
	tint = color
	_rebuild()

func current_size() -> Vector3:
	return base_size * scale_factor

func apply_factor(factor: float) -> void:
	scale_factor = factor
	_rebuild()

func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var extent := current_size()
	mass = base_mass * pow(scale_factor, 3)
	var mesh := BoxMesh.new()
	mesh.size = extent
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = tint
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = body_material
	add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = extent
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	_build_trim()
	set_state(0)

func _build_trim() -> void:
	trim = StandardMaterial3D.new()
	trim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var half := current_size() / 2.0
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var size := Vector3.ONE * 0.04
				size[axis] = half[axis] * 2.0 + 0.04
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

func set_state(state: int) -> void:
	trim.albedo_color = [IDLE, AIMED, LOCKED][state]

func factor_at(distance: float) -> float:
	return clamp(scale_factor * 3.0 / max(distance, 0.01), 0.25, 4.0)

func longest_side() -> float:
	return max(base_size.x, max(base_size.y, base_size.z))
