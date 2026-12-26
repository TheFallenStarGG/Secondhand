extends Node3D

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.2, 0.9, 1.0)
	material.no_depth_test = true
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.34
	_part(ring, Vector3.ZERO, material)
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.08, 0.02, 0.45)
	_part(shaft, Vector3(0, 0, -0.1), material)
	var head := PrismMesh.new()
	head.size = Vector3(0.3, 0.25, 0.02)
	var tip := _part(head, Vector3(0, 0, -0.45), material)
	tip.rotation.x = -PI / 2.0
	visible = false

func _part(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)
	return part

func place(point: Vector3, normal: Vector3, forward: Vector3) -> void:
	var direction := forward - normal * forward.dot(normal)
	if direction.length() < 0.35:
		direction = Vector3.UP - normal * normal.y
	if direction.length() < 0.35:
		direction = Vector3.FORWARD
	var back := -direction.normalized()
	global_transform = Transform3D(Basis(normal.cross(back), normal, back), point + normal * 0.03)
	visible = true

func turn(amount: float) -> void:
	if visible:
		rotate_object_local(Vector3.UP, -amount)
