extends RefCounted

const Art = preload("res://scripts/art.gd")

var tools := {}
var materials := {}

func _tool(color: Color, type: String) -> SurfaceTool:
	var key := color.to_html() + type
	if not tools.has(key):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = made
		materials[key] = Art.material(color, type)
	return tools[key]

func _tri(tool: SurfaceTool, at: Transform3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(at * a)
	tool.add_vertex(at * b)
	tool.add_vertex(at * c)

func loft(rings: Array, color: Color, type: String, at := Transform3D.IDENTITY, caps := true) -> void:
	var tool := _tool(color, type)
	tool.set_smooth_group(0)
	for i in rings.size() - 1:
		var low: PackedVector3Array = rings[i]
		var high: PackedVector3Array = rings[i + 1]
		for j in low.size():
			var k := (j + 1) % low.size()
			_tri(tool, at, low[j], low[k], high[j])
			_tri(tool, at, low[k], high[k], high[j])
	if not caps:
		return
	tool.set_smooth_group(1)
	for end in 2:
		var ring: PackedVector3Array = rings[0] if end == 0 else rings[rings.size() - 1]
		var centre := Vector3.ZERO
		for point in ring:
			centre += point / ring.size()
		for j in ring.size():
			var k := (j + 1) % ring.size()
			if end == 0:
				_tri(tool, at, centre, ring[k], ring[j])
			else:
				_tri(tool, at, centre, ring[j], ring[k])

func outline(half_x: float, half_z: float, bevel: float, y: float, shift := 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	var round_by: float = min(bevel, min(half_x, half_z) * 0.8)
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for c in 4:
		var corner: Vector2 = corners[c]
		for i in 5:
			var angle := (c + i / 4.0) * PI / 2.0
			points.append(Vector3(shift + corner.x * (half_x - round_by) + cos(angle) * round_by, y, corner.y * (half_z - round_by) + sin(angle) * round_by))
	return points

func sector(from: float, to: float, outer: float, inner: float, y: float, depth := 1.0, steps := 6) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in steps + 1:
		var angle := lerpf(from, to, float(i) / steps)
		points.append(Vector3(cos(angle) * outer, y, sin(angle) * outer * depth))
	for i in steps + 1:
		var angle := lerpf(to, from, float(i) / steps)
		points.append(Vector3(cos(angle) * inner, y, sin(angle) * inner * depth))
	return points

func lathe(profile: Array, color: Color, type: String, at := Transform3D.IDENTITY, segments := 48, caps := true) -> void:
	var rings: Array = []
	for step in profile:
		var ring := PackedVector3Array()
		for j in segments:
			var angle := TAU * j / segments
			ring.append(Vector3(cos(angle) * step.x, step.y, sin(angle) * step.x))
		rings.append(ring)
	loft(rings, color, type, at, caps)

func beam(from: Vector3, to: Vector3, width: float, thick: float, facing: Vector3, color: Color, type: String) -> void:
	var along := (to - from).normalized()
	var z := (facing - along * facing.dot(along)).normalized()
	var at := Transform3D(Basis(along.cross(z), along, z), from)
	var length := from.distance_to(to)
	var bevel: float = min(width, thick) * 0.22
	var noise := FastNoiseLite.new()
	noise.seed = int(abs(from.x * 977.0 + from.y * 613.0 + from.z * 389.0))
	noise.frequency = 3.0
	var rings: Array = []
	for i in 15:
		var t: float = clamp((i - 1) / 12.0, 0.0, 1.0)
		var shrink := bevel * 0.7 if i == 0 or i == 14 else 0.0
		var wear := 0.0 if type == "metal" else noise.get_noise_1d(t * length) * bevel * 0.7
		var y := t * length
		if i == 1:
			y = bevel * 0.7
		elif i == 13:
			y = length - bevel * 0.7
		rings.append(outline(width / 2.0 - shrink - abs(wear), thick / 2.0 - shrink - abs(wear) * 0.5, bevel, y))
	loft(rings, color, type, at)

func tube(path: Array, radii: Array, color: Color, type: String, segments := 14) -> void:
	var rings: Array = []
	var x := Vector3.ZERO
	for i in path.size():
		var ahead: Vector3 = (path[min(i + 1, path.size() - 1)] - path[max(i - 1, 0)]).normalized()
		x = x - ahead * x.dot(ahead)
		if x.length() < 0.001:
			x = ahead.cross(Vector3.FORWARD if abs(ahead.z) < 0.9 else Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(ahead)
		var ring := PackedVector3Array()
		for j in segments:
			var angle := TAU * j / segments
			ring.append(path[i] + (x * cos(angle) + z * sin(angle)) * radii[i])
		rings.append(ring)
	loft(rings, color, type)

func stud(at: Vector3, facing: Vector3, radius: float, color: Color) -> void:
	var turn := Basis(Quaternion(Vector3.UP, facing.normalized()))
	var profile := [Vector2(radius * 1.35, 0), Vector2(radius * 1.35, radius * 0.2), Vector2(radius, radius * 0.25), Vector2(radius * 0.85, radius * 0.55), Vector2(radius * 0.5, radius * 0.75), Vector2(radius * 0.08, radius * 0.82)]
	lathe(profile, color, "metal", Transform3D(turn, at), 10)

func commit(parent: Node3D, override: Material = null) -> void:
	for key in tools:
		var tool: SurfaceTool = tools[key]
		tool.generate_normals()
		var visual := MeshInstance3D.new()
		visual.mesh = tool.commit()
		visual.material_override = override if override else materials[key]
		parent.add_child(visual)
	tools.clear()
