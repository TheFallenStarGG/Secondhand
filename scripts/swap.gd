extends RefCounted

const REF := 3.0
const SMALLEST := 0.2
const BIGGEST := 5.0

static func support(basis: Basis, size: Vector3, axis: Vector3) -> float:
	return (abs(axis.dot(basis.x)) * size.x + abs(axis.dot(basis.y)) * size.y + abs(axis.dot(basis.z)) * size.z) / 2.0

static func view_basis(camera: Camera3D, level: bool) -> Basis:
	if level:
		return Basis(Vector3.UP, camera.global_rotation.y)
	return camera.global_basis.orthonormalized()

static func capture(object: RigidBody3D, camera: Camera3D, level: bool) -> Dictionary:
	var distance: float = max(camera.global_position.distance_to(object.nearest_point(camera.global_position)), 0.1)
	var raw: float = object.scale_factor * REF / distance
	return {
		"rel": view_basis(camera, level).inverse() * object.global_basis.orthonormalized(),
		"distance": distance,
		"factor": clamp(raw, SMALLEST, BIGGEST),
		"raw": raw,
	}

static func plan(object: RigidBody3D, shot: Dictionary, marker: Node3D) -> Transform3D:
	var normal := marker.global_basis.y.normalized()
	var arrow := -marker.global_basis.z
	arrow.y = 0.0
	if arrow.length() < 0.3:
		arrow = -Vector3(normal.x, 0, normal.z)
	var basis: Basis = Basis.looking_at(arrow.normalized(), Vector3.UP) * shot.rel
	var reach := support(basis, object.base_size * shot.factor, normal)
	return Transform3D(basis, marker.global_position + normal * (reach - 0.01))

static func blocker(object: RigidBody3D, target: Transform3D, factor: float, leaving: Array[RID]) -> String:
	var shape := BoxShape3D.new()
	shape.size = object.base_size * factor * 0.97
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = target
	query.exclude = leaving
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
	object.freeze = true
	var tween := object.create_tween()
	tween.tween_interval(1.5)
	tween.tween_callback(func():
		if object.collision_layer != 0:
			object.freeze = false
			object.sleeping = false)
