extends RefCounted

static func plan(object: RigidBody3D, sender: Vector3, marker: Node3D, factor: float) -> Transform3D:
	var extent: Vector3 = object.base_size * factor
	var local: Vector3 = object.global_basis.inverse() * (sender - object.global_position)
	var half: Vector3 = object.current_size() / 2.0
	var face := Vector3(sign(local.x), 0, 0)
	if abs(local.z / half.z) > abs(local.x / half.x):
		face = Vector3(0, 0, sign(local.z))
	var normal := marker.global_basis.y.normalized()
	var arrow := -marker.global_basis.z
	arrow.y = 0.0
	if arrow.length() < 0.3:
		arrow = Vector3(normal.x, 0, normal.z)
	var basis := Basis(Vector3.UP, atan2(arrow.x, arrow.z) - atan2(face.x, face.z))
	var reach: float = (abs(normal.dot(basis.x)) * extent.x + abs(normal.dot(basis.y)) * extent.y + abs(normal.dot(basis.z)) * extent.z) / 2.0
	var point := marker.global_position - normal * 0.03
	return Transform3D(basis, point + normal * (reach + 0.02))

static func fits(object: RigidBody3D, target: Transform3D, factor: float, leaving: Array[RID]) -> bool:
	var shape := BoxShape3D.new()
	shape.size = object.base_size * factor * 0.97
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = target
	query.exclude = leaving
	return object.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

static func move(object: RigidBody3D, target: Transform3D, factor: float, side: String) -> void:
	object.apply_factor(factor)
	object.side = side
	object.global_transform = target
	object.linear_velocity = Vector3.ZERO
	object.angular_velocity = Vector3.ZERO
	object.sleeping = false
