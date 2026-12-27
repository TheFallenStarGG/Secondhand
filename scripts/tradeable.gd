extends RigidBody3D

const Sculpt = preload("res://scripts/sculpt.gd")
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
var tag: Label3D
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
	var art := Sculpt.new()
	match kind:
		"crate":
			_crate(art, current_size())
		"barrel":
			_barrel(art, current_size())
		"anvil":
			_anvil(art, current_size())
		"plank":
			_plank(art, current_size())
		"girder":
			_girder(art, current_size())
		"boulder":
			_boulder(art, current_size())
		"statue":
			_statue(art, current_size())
		"wheel":
			_wheel(art, current_size())
	art.commit(self)
	_build_trim()
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.outline_size = 12
	tag.pixel_size = 0.004
	tag.position.y = current_size().y / 2.0 + 0.25
	tag.text = "%d kg" % roundi(mass)
	add_child(tag)

func _crate(art: Sculpt, s: Vector3) -> void:
	var small: float = min(s.x, min(s.y, s.z))
	var thick := small * 0.045
	var frame := small * 0.12
	var h := s / 2.0
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			n[axis] = way
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			if axis == 2:
				var swap := u
				u = v
				v = swap
			var hn := h.dot(n.abs())
			var hu := h.dot(u.abs())
			var hv := h.dot(v.abs())
			var width := (hu * 2.0 - frame) / 5.0
			for i in 5:
				var c := n * (hn - thick * 1.8) + u * (-hu + frame / 2.0 + width * (i + 0.5))
				art.beam(c - v * (hv - thick), c + v * (hv - thick), width * 0.94, thick, n, WOOD.darkened(0.08 * (i % 2)), "wood")
			var rim := n * (hn - thick * 0.6)
			for side_way: float in [-1.0, 1.0]:
				var a := rim + u * side_way * (hu - frame / 2.0)
				art.beam(a - v * hv, a + v * hv, frame, thick * 1.2, n, DARK, "wood")
				var b := rim + v * side_way * (hv - frame / 2.0)
				art.beam(b - u * (hu - frame), b + u * (hu - frame), frame, thick * 1.2, n, DARK, "wood")
				for end: float in [-1.0, 1.0]:
					var corner: Vector3 = n * hn + u * side_way * (hu - frame / 2.0) + v * end * (hv - frame / 2.0)
					art.stud(corner - n * thick * 0.2, n, small * 0.018, IRON)
			var low := n * (hn - thick * 0.9) - u * (hu - frame) - v * (hv - frame)
			var high := n * (hn - thick * 0.9) + u * (hu - frame) + v * (hv - frame)
			art.beam(low, high, frame * 0.8, thick * 0.9, n, DARK.lightened(0.08), "wood")

func _barrel(art: Sculpt, s: Vector3) -> void:
	var r := s.x * 0.47
	var bulge := func(y: float) -> float: return r * (0.84 + 0.16 * cos(y / s.y * 2.4))
	for i in 20:
		var from := TAU * i / 20.0 + 0.008
		var to := TAU * (i + 1) / 20.0 - 0.008
		var rings: Array = []
		for k in 17:
			var y := (k / 16.0 - 0.5) * s.y * 0.98
			var out: float = bulge.call(y)
			rings.append(art.sector(from, to, out, out - r * 0.09, y, 1.0, 4))
		art.loft(rings, WOOD.darkened(0.07 * (i % 3)), "wood")
	for level: float in [-0.43, -0.28, 0.28, 0.43]:
		var y: float = level * s.y
		var w := s.y * 0.028
		var low: float = bulge.call(y - w)
		var high: float = bulge.call(y + w)
		var out: float = bulge.call(y) + r * 0.025
		art.lathe([Vector2(low - 0.01, y - w), Vector2(out, y - w * 0.7), Vector2(out + r * 0.008, y), Vector2(out, y + w * 0.7), Vector2(high - 0.01, y + w)], IRON, "metal", Transform3D.IDENTITY, 64, false)
		for i in 8:
			var way := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
			art.stud(way * out + Vector3(0, y, 0), way, r * 0.028, IRON.lightened(0.2))
	var inner: float = bulge.call(s.y * 0.45) - r * 0.08
	for end: float in [-1.0, 1.0]:
		var y: float = end * s.y * 0.43
		for i in 5:
			var x := (i - 2) * inner * 0.38
			var reach := sqrt(maxf(inner * inner - x * x, 0.01))
			art.beam(Vector3(x, y, -reach), Vector3(x, y, reach), inner * 0.37, s.y * 0.035, Vector3.UP, WOOD.darkened(0.15), "wood")
	art.stud(Vector3(inner * 0.35, s.y * 0.447, 0), Vector3.UP, r * 0.07, DARK)

func _anvil(art: Sculpt, s: Vector3) -> void:
	var waist: Array = []
	for step: Vector3 in [Vector3(0.34, -0.5, 0.42), Vector3(0.37, -0.47, 0.45), Vector3(0.36, -0.39, 0.44), Vector3(0.28, -0.35, 0.34), Vector3(0.24, -0.29, 0.29), Vector3(0.17, -0.19, 0.2), Vector3(0.14, -0.06, 0.16), Vector3(0.15, 0.06, 0.17), Vector3(0.21, 0.13, 0.21), Vector3(0.29, 0.18, 0.24)]:
		waist.append(art.outline(step.x * s.x, step.z * s.z, 0.08 * s.x, step.y * s.y))
	art.loft(waist, IRON, "metal")
	var face: Array = []
	for step: Vector3 in [Vector3(0.31, 0.17, 0.23), Vector3(0.35, 0.21, 0.27), Vector3(0.35, 0.44, 0.27), Vector3(0.355, 0.455, 0.275), Vector3(0.355, 0.485, 0.275), Vector3(0.34, 0.5, 0.26)]:
		face.append(art.outline(step.x * s.x, step.z * s.z, 0.04 * s.x, step.y * s.y, 0.145 * s.x))
	art.loft(face, IRON.lightened(0.18), "metal")
	var horn: Array = []
	var radii: Array = []
	for i in 9:
		var t := i / 8.0
		horn.append(Vector3(lerpf(-0.17, -0.5, t), 0.32 + 0.11 * t * t, 0) * s)
		radii.append(lerpf(0.155, 0.006, pow(t, 1.3)) * s.y)
	art.tube(horn, radii, IRON.lightened(0.1), "metal", 24)
	art.lathe([Vector2(0.045 * s.x, 0), Vector2(0.038 * s.x, 0.004)], Color(0.03, 0.03, 0.03), "metal", Transform3D(Basis.IDENTITY, Vector3(0.38, 0.497, 0) * s), 4)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.33, 0.33]:
			art.stud(Vector3(x, -0.39, z) * s, Vector3.UP, 0.035 * s.x, RUST)

func _plank(art: Sculpt, s: Vector3) -> void:
	for i in 3:
		var z := (i - 1) * s.z / 3.0
		var short := 0.012 * s.x * (i % 2)
		art.beam(Vector3(-s.x / 2.0 + short, -s.y * 0.06, z), Vector3(s.x / 2.0 - short, -s.y * 0.06, z), s.z * 0.325, s.y * 0.82, Vector3.UP, WOOD.darkened(0.1 * (i % 2)), "wood")
	for x: float in [-0.42, 0.0, 0.42]:
		var at: float = x * s.x
		art.beam(Vector3(at, s.y * 0.38, -s.z / 2.0), Vector3(at, s.y * 0.38, s.z / 2.0), s.x * 0.028, s.y * 0.14, Vector3.UP, IRON, "metal")
		for i in 3:
			art.stud(Vector3(at, s.y * 0.44, (i - 1) * s.z / 3.0), Vector3.UP, s.y * 0.07, IRON.lightened(0.2))

func _girder(art: Sculpt, s: Vector3) -> void:
	var h := s / 2.0
	for way: float in [-1.0, 1.0]:
		var y: float = way * h.y * 0.86
		art.beam(Vector3(-h.x, y, 0), Vector3(h.x, y, 0), s.z, s.y * 0.13, Vector3.UP, RUST, "metal")
		for i in 33:
			for z: float in [-0.38, -0.13, 0.13, 0.38]:
				art.stud(Vector3((i / 32.0 - 0.5) * s.x * 0.98, way * h.y * 0.965, z * s.z), Vector3(0, way, 0), s.y * 0.035, IRON)
		art.beam(Vector3(-h.x, way * h.y * 0.72, 0), Vector3(h.x, way * h.y * 0.72, 0), s.z * 0.34, s.y * 0.16, Vector3.UP, RUST.darkened(0.1), "metal")
	art.beam(Vector3(-h.x, 0, 0), Vector3(h.x, 0, 0), s.z * 0.14, s.y * 0.74, Vector3.UP, RUST.darkened(0.25), "metal")
	for i in 11:
		var x := (i / 10.0 - 0.5) * s.x * 0.97
		for z: float in [-0.28, 0.28]:
			art.beam(Vector3(x, -h.y * 0.8, z * s.z), Vector3(x, h.y * 0.8, z * s.z), s.x * 0.008, s.z * 0.42, Vector3.BACK, RUST, "metal")

func _boulder(art: Sculpt, s: Vector3) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(s.x * 100.0)
	noise.frequency = 1.6
	noise.fractal_octaves = 5
	var cracks := FastNoiseLite.new()
	cracks.seed = 7
	cracks.frequency = 1.3
	var rings: Array = []
	for i in 65:
		var tilt := -PI / 2.0 + PI * i / 64.0
		var ring := PackedVector3Array()
		for j in 96:
			var turn := TAU * j / 96.0
			var d := Vector3(cos(tilt) * cos(turn), sin(tilt), cos(tilt) * sin(turn))
			var boxy := Vector3(sign(d.x) * pow(abs(d.x), 0.55), sign(d.y) * pow(abs(d.y), 0.55), sign(d.z) * pow(abs(d.z), 0.55))
			var crack: float = max(0.0, 1.0 - abs(cracks.get_noise_3dv(d * 2.0)) * 14.0)
			var reach := 0.9 + noise.get_noise_3dv(d) * 0.16 - crack * 0.05
			ring.append(boxy * s * 0.5 * clamp(reach, 0.7, 1.0))
		rings.append(ring)
	art.loft(rings, STONE, "stone", Transform3D.IDENTITY, false)

func _statue(art: Sculpt, s: Vector3) -> void:
	var w := s.x
	var y := s.y
	var pale := STONE.lightened(0.15)
	var plinth: Array = []
	for step: Vector2 in [Vector2(0.5, -0.5), Vector2(0.5, -0.46), Vector2(0.46, -0.45), Vector2(0.43, -0.43), Vector2(0.4, -0.42), Vector2(0.4, -0.34), Vector2(0.43, -0.33), Vector2(0.47, -0.315), Vector2(0.47, -0.3)]:
		plinth.append(art.outline(step.x * w, step.x * s.z, 0.02 * w, step.y * y))
	art.loft(plinth, STONE.darkened(0.25), "stone")
	var robe: Array = []
	var shape := [Vector3(0.36, -0.3, 0.3), Vector3(0.31, -0.24, 0.26), Vector3(0.25, -0.14, 0.21), Vector3(0.2, -0.02, 0.17), Vector3(0.18, 0.04, 0.15), Vector3(0.22, 0.1, 0.18), Vector3(0.3, 0.17, 0.19), Vector3(0.33, 0.21, 0.17), Vector3(0.24, 0.245, 0.14), Vector3(0.09, 0.27, 0.09)]
	for n in shape.size():
		var step: Vector3 = shape[n]
		var deep := clampf(1.0 - n / 6.0, 0.08, 1.0)
		var ring := PackedVector3Array()
		for j in 96:
			var a := TAU * j / 96.0
			var fold := 1.0 + deep * (0.11 * sin(a * 13.0 + n * 0.5) + 0.04 * sin(a * 23.0))
			ring.append(Vector3(cos(a) * step.x * w * fold, step.y * y, sin(a) * step.z * s.z * fold))
		robe.append(ring)
	art.loft(robe, STONE, "stone")
	var head: Array = []
	for i in 33:
		var tilt := -PI / 2.0 + PI * i / 32.0
		var ring := PackedVector3Array()
		for j in 48:
			var a := TAU * j / 48.0
			var d := Vector3(cos(tilt) * cos(a), sin(tilt), cos(tilt) * sin(a))
			var front: float = max(d.z, 0.0)
			var socket := exp(-(pow(abs(d.x) - 0.36, 2.0) + pow(d.y - 0.12, 2.0)) * 45.0) * front
			var jaw := 1.0 - maxf(-d.y - 0.2, 0.0) * 0.3
			ring.append(Vector3(d.x * 0.12 * w * jaw, 0.35 * y + d.y * 0.078 * y, d.z * 0.13 * s.z * (1.0 - socket * 0.16)))
		head.append(ring)
	art.loft(head, pale, "stone", Transform3D.IDENTITY, false)
	var face := func(x: float, up: float, out: float) -> Vector3: return Vector3(x * w, up * y, out * s.z)
	art.tube([face.call(0.0, 0.367, 0.122), face.call(0.0, 0.347, 0.148), face.call(0.0, 0.336, 0.14)], [0.012 * w, 0.022 * w, 0.016 * w], pale, "stone")
	art.tube([face.call(-0.085, 0.366, 0.09), face.call(-0.04, 0.373, 0.123), face.call(0.0, 0.368, 0.126), face.call(0.04, 0.373, 0.123), face.call(0.085, 0.366, 0.09)], [0.008 * w, 0.017 * w, 0.012 * w, 0.017 * w, 0.008 * w], pale, "stone")
	for x: float in [-0.042, 0.042]:
		art.tube([face.call(x - 0.018, 0.357, 0.11), face.call(x, 0.358, 0.118), face.call(x + 0.018, 0.357, 0.11)], [0.004 * w, 0.013 * w, 0.004 * w], STONE, "stone")
	art.tube([face.call(-0.035, 0.317, 0.115), face.call(0.0, 0.32, 0.128), face.call(0.035, 0.317, 0.115)], [0.005 * w, 0.011 * w, 0.005 * w], STONE, "stone")
	for i in 9:
		var x := (i - 4) * 0.018
		var low: float = 0.215 + abs(x) * 0.5
		art.tube([face.call(x, 0.307, 0.105), face.call(x * 1.15 + 0.006, 0.265, 0.14), face.call(x * 0.7 - 0.004, low, 0.17)], [0.016 * w, 0.019 * w, 0.003 * w], pale, "stone", 8)
	var hood: Array = []
	for step: Vector2 in [Vector2(0.17, 0.24), Vector2(0.155, 0.29), Vector2(0.165, 0.35), Vector2(0.16, 0.4), Vector2(0.125, 0.44), Vector2(0.06, 0.47), Vector2(0.02, 0.485)]:
		hood.append(art.sector(PI / 2.0 + 0.85, PI / 2.0 + TAU - 0.85, step.x * w, step.x * w * 0.82, step.y * y, 1.05, 32))
	art.loft(hood, STONE.darkened(0.08), "stone")
	for x: float in [-1.0, 1.0]:
		var arm := [face.call(x * 0.27, 0.2, 0.0), face.call(x * 0.36, 0.12, 0.03), face.call(x * 0.34, 0.05, 0.09), face.call(x * 0.2, 0.06, 0.21), face.call(x * 0.07, 0.085, 0.25)]
		art.tube(arm, [0.085 * w, 0.078 * w, 0.075 * w, 0.085 * w, 0.06 * w], STONE, "stone", 24)
		for i in 4:
			var up := 0.068 + i * 0.011
			art.tube([face.call(x * 0.075, up, 0.26), face.call(x * 0.015, up + 0.006, 0.29), face.call(-x * 0.035, up, 0.265)], [0.017 * w, 0.015 * w, 0.01 * w], pale, "stone", 8)

func _wheel(art: Sculpt, s: Vector3) -> void:
	var r := s.x * 0.5
	var h := s.y * 0.5
	var brass := Color(0.72, 0.55, 0.2)
	art.lathe([Vector2(r * 0.8, -h * 0.5), Vector2(r * 0.95, -h * 0.55), Vector2(r, 0.0), Vector2(r * 0.95, h * 0.55), Vector2(r * 0.8, h * 0.5), Vector2(r * 0.76, 0.0), Vector2(r * 0.8, -h * 0.5)], RUST, "metal", Transform3D.IDENTITY, 72, false)
	art.lathe([Vector2(0.01, -h), Vector2(r * 0.24, -h), Vector2(r * 0.28, -h * 0.6), Vector2(r * 0.18, h * 0.3), Vector2(r * 0.22, h * 0.7), Vector2(r * 0.12, h), Vector2(0.01, h)], IRON, "metal", Transform3D.IDENTITY, 48, false)
	for i in 6:
		var way := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		art.tube([way * r * 0.2, way * r * 0.5 + Vector3(0, h * 0.3, 0), way * r * 0.82], [r * 0.075, r * 0.05, r * 0.065], IRON.lightened(0.15), "metal", 16)
		art.stud(way * r * 0.89 + Vector3(0, h * 0.5, 0), Vector3.UP, r * 0.05, brass)
		art.stud(way * r * 0.1 + Vector3(0, h * 0.98, 0), Vector3.UP, r * 0.025, brass)

func _build_trim() -> void:
	trim = StandardMaterial3D.new()
	trim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var art := Sculpt.new()
	var half := current_size() / 2.0
	var reach: float = min(half.x, min(half.y, half.z)) * 0.45
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var way := Vector3(x, y, z)
				var corner := half * way
				for axis in 3:
					var step := Vector3.ZERO
					step[axis] = -way[axis] * reach
					art.tube([corner, corner + step * 0.5, corner + step], [0.022, 0.015, 0.002], Color.WHITE, "metal", 8)
	art.commit(self, trim)
	set_state(0)
