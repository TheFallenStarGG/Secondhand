extends RefCounted

const REF := 3.0
const SMALLEST := 0.2
const BIGGEST := 5.0

static func capture(object: RigidBody3D, camera: Camera3D) -> Dictionary:
	var distance: float = max(camera.global_position.distance_to(object.nearest_point(camera.global_position)), 0.1)
	return {"factor": clamp(object.scale_factor * REF / distance, SMALLEST, BIGGEST)}

static func support(basis: Basis, size: Vector3, axis: Vector3) -> float:
	return (abs(axis.dot(basis.x)) * size.x + abs(axis.dot(basis.y)) * size.y + abs(axis.dot(basis.z)) * size.z) / 2.0

static func plan(object: RigidBody3D, factor: float, marker: Node3D) -> Transform3D:
	var normal := marker.global_basis.y.normalized()
	var arrow := -marker.global_basis.z
	arrow.y = 0.0
	if arrow.length() < 0.3:
		arrow = -Vector3(normal.x, 0, normal.z)
	var basis := Basis.looking_at(arrow.normalized(), Vector3.UP)
	var reach := support(basis, object.base_size * factor, normal)
	return Transform3D(basis, marker.global_position + normal * (reach + 0.005))

static func blocker(object: RigidBody3D, target: Transform3D, factor: float) -> String:
	var shape := BoxShape3D.new()
	shape.size = object.base_size * factor * 0.95
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = target
	query.exclude = [object.get_rid()]
	var hits := object.get_world_3d().direct_space_state.intersect_shape(query, 1)
	if hits.is_empty():
		return ""
	var body = hits[0].collider
	if body is CharacterBody3D:
		return "a player is in the way"
	if body is RigidBody3D:
		return "hits the " + body.display_name.to_lower()
	return "hits a wall or floor"

static func move(object: RigidBody3D, target: Transform3D, factor: float, side: String) -> void:
	object.apply_factor(factor)
	object.side = side
	object.global_transform = target
	object.linear_velocity = Vector3.ZERO
	object.angular_velocity = Vector3.ZERO
	object.freeze = false
	object.sleeping = false
