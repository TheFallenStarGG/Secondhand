extends Node3D

const Tradeable = preload("res://scripts/tradeable.gd")
const Art = preload("res://scripts/art.gd")
const OFFSET := Vector3(1000, 0, 0)

var title := ""
var hint := ""
var spawn_z := 7.0
var exit_at := Vector3.ZERO
var snaps: Array[Vector3] = []
var objects: Array = []
var doors: Array = []
var limits := Vector3.ZERO
var safe := {}

func spawn(side: int) -> Vector3:
	return OFFSET * side + Vector3(-1.5 + 3.0 * side, 0.1, spawn_z)

func tint(side: int) -> Color:
	return Color(0.62, 0.78, 1.0) if side else Color(1.0, 0.82, 0.62)

func in_exit(at: Vector3, side: int) -> bool:
	var local := at - OFFSET * side - exit_at
	return abs(local.x) < 2.0 and abs(local.z) < 1.5 and local.y > -0.2

func snap(point: Vector3) -> Vector3:
	for spot in snaps:
		for side in 2:
			var centre: Vector3 = spot + OFFSET * side
			if point.distance_to(centre) < 0.8:
				return centre
	for d in doors:
		var centre: Vector3 = OFFSET * d.side
		if abs(point.x - centre.x) < 2.0 and abs(point.z - d.z) < 0.8 and point.y < 0.3:
			return Vector3(point.x, 0, d.z)
	return point

func shell(side: int, width: float, front: float, back: float) -> void:
	var o := OFFSET * side
	var t := tint(side)
	var length := front - back
	var middle := (front + back) / 2.0
	limits = Vector3(width / 2.0, back, front)
	var roof := box(o + Vector3(0, 7.25, middle), Vector3(width + 1, 0.5, length + 1), t.darkened(0.6))
	var roof_visual: MeshInstance3D = roof.get_child(0)
	roof_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [-1.0, 1.0]:
		box(o + Vector3(x * (width / 2.0 + 0.25), 1, middle), Vector3(0.5, 12, length), t.darkened(0.55))
		var z := back + 2.0
		while z < front:
			decor(o + Vector3(x * (width / 2.0 - 0.15), 3, z), Vector3(0.4, 8, 0.6), t.darkened(0.7))
			decor(o + Vector3(x * (width / 2.0 - 0.45), 4.3, z + 2.0), Vector3(0.9, 0.12, 3), DARKWOOD)
			for i in 3:
				var junk := 0.35 + 0.15 * fmod(z + i + 20.0, 3.0)
				decor(o + Vector3(x * (width / 2.0 - 0.45), 4.36 + junk / 2.0, z + 1.0 + i), Vector3(junk, junk, junk), Color.from_hsv(fmod(abs(z) * 0.13 + i * 0.29, 1.0), 0.35, 0.55))
			z += 5.0
	for z in [back - 0.25, front + 0.25]:
		box(o + Vector3(0, 1, z), Vector3(width + 1, 12, 0.5), t.darkened(0.45))
	var beam := back + 3.0
	while beam < front:
		decor(o + Vector3(0, 6.6, beam), Vector3(width, 0.35, 0.35), t.darkened(0.7))
		beam += 6.0
	for z in [back + length * 0.25, front - length * 0.25]:
		decor(o + Vector3(0, 6.3, z), Vector3(0.05, 1.4, 0.05), Color.BLACK)
		decor(o + Vector3(0, 5.6, z), Vector3(0.7, 0.25, 0.7), t, true)
		var lamp := OmniLight3D.new()
		lamp.position = o + Vector3(0, 5.2, z)
		lamp.light_color = t
		lamp.omni_range = 14.0
		lamp.light_energy = 2.2
		lamp.shadow_enabled = true
		add_child(lamp)

const DARKWOOD := Color(0.28, 0.19, 0.12)

func floor_slab(side: int, width: float, front: float, back: float, top: float) -> void:
	var body := box(OFFSET * side + Vector3(0, top / 2.0 - 0.5, (front + back) / 2.0), Vector3(width, top + 1.0, front - back), tint(side))
	var visual: MeshInstance3D = body.get_child(0)
	var material: StandardMaterial3D = visual.material_override
	var image := Image.create_empty(64, 64, true, Image.FORMAT_RGB8)
	image.fill(Color(0.45, 0.45, 0.45))
	for x in 2:
		for y in 2:
			var shade := 1.0 if (x + y) % 2 == 0 else 0.78
			image.fill_rect(Rect2i(x * 32 + 1, y * 32 + 1, 30, 30), Color(shade, shade, shade))
	image.generate_mipmaps()
	material.detail_enabled = true
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.detail_albedo = ImageTexture.create_from_image(image)
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	if top > 0.0:
		decor(OFFSET * side + Vector3(0, top - 0.08, front + 0.03), Vector3(width, 0.16, 0.06), Color(0.9, 0.7, 0.2))

func box(at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.add_child(_visual(size, color, false))
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body

func decor(at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var visual := _visual(size, color, glow)
	visual.position = at
	add_child(visual)
	return visual

func _visual(size: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var mesh := Art.rounded(size, 0.08)
	var material := Art.material(color, "wood" if color.r > color.b * 1.6 and size.x < 2.0 else ("brick" if size.y >= 6.0 else "plaster"))
	if glow:
		material.albedo_texture = null
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	return visual

func exit_pads() -> void:
	for side in 2:
		var at := OFFSET * side + exit_at
		decor(at + Vector3(0, 0.02, 0), Vector3(4, 0.04, 3), Color(0.3, 1.0, 0.5), true)
		for x in [-2.1, 2.1]:
			decor(at + Vector3(x, 1.4, 0), Vector3(0.2, 2.8, 0.2), Color(0.3, 1.0, 0.5), true)
		decor(at + Vector3(0, 2.9, 0), Vector3(4.4, 0.2, 0.2), Color(0.3, 1.0, 0.5), true)

func item(side: int, type: String, label: String, size: Vector3, weight: float, at: Vector3) -> void:
	var object := Tradeable.new()
	object.setup(type, label, size, weight)
	object.side = "B" if side else "A"
	object.position = at + OFFSET * side
	add_child(object)
	objects.append(object)
	safe[object] = [object.global_transform, object.scale_factor, object.side]

func is_socket(point: Vector3) -> bool:
	for spot in snaps:
		for side in 2:
			if point.distance_to(spot + OFFSET * side) < 0.2:
				return true
	return false

func recover() -> String:
	var returned := ""
	for object in objects:
		if object.collision_layer == 0:
			continue
		var local: Vector3 = object.global_position - (OFFSET if object.global_position.x > 500.0 else Vector3.ZERO)
		if abs(local.x) < limits.x and local.z > limits.y and local.z < limits.z and local.y > -1.5 and local.y < 7.0:
			if object.sleeping and not object.freeze:
				safe[object] = [object.global_transform, object.scale_factor, object.side]
			continue
		var state: Array = safe[object]
		if not is_equal_approx(object.scale_factor, state[1]):
			object.apply_factor(state[1])
		object.side = state[2]
		object.freeze = false
		object.global_transform = state[0]
		object.linear_velocity = Vector3.ZERO
		object.angular_velocity = Vector3.ZERO
		object.sleeping = false
		returned = object.display_name
	return returned

func door(side: int, width: float, z: float, plate: Vector3, need: float) -> void:
	var o := OFFSET * side
	var wing := (width - 4.0) / 2.0
	for x in [-1.0, 1.0]:
		box(o + Vector3(x * (2.0 + wing / 2.0), 3.5, z), Vector3(wing, 7, 0.5), tint(side).darkened(0.35))
	box(o + Vector3(0, 6.6, z), Vector3(4, 0.8, 0.5), tint(side).darkened(0.35))
	var panel := box(o + Vector3(0, 1.6, z), Vector3(4, 3.2, 0.25), Color(0.4, 0.45, 0.5))
	for y in [-1.0, 0.0, 1.0]:
		var bar := _visual(Vector3(3.9, 0.15, 0.35), Color(0.2, 0.22, 0.25), false)
		bar.position.y = y
		panel.add_child(bar)
	var label: Label3D = null
	if need > 0.0:
		decor(o + plate + Vector3(0, 0.03, 0), Vector3(3.5, 0.06, 3.5), Color(0.8, 0.3, 0.2), true)
		label = Label3D.new()
		label.position = o + Vector3(0, 4.2, z + 0.4)
		label.font_size = 96
		add_child(label)
	doors.append({"panel": panel, "z": z, "side": side, "plate": o + plate, "need": need, "label": label, "base": 0.0})

func update_doors(delta: float, players: Array) -> void:
	for d in doors:
		var centre: Vector3 = OFFSET * d.side + Vector3(0, 0, d.z)
		var weight := 0.0
		var lift := 0.0
		for object in objects:
			if object.freeze:
				continue
			var extent: Vector3 = object.global_basis.x.abs() * object.current_size().x + object.global_basis.y.abs() * object.current_size().y + object.global_basis.z.abs() * object.current_size().z
			var at: Vector3 = object.global_position
			var bottom := at.y - extent.y / 2.0
			if abs(at.x - d.plate.x) < 1.75 and abs(at.z - d.plate.z) < 1.75 and abs(bottom) < 0.3:
				weight += object.mass
			if abs(at.x - centre.x) < 2.0 and abs(at.z - centre.z) < extent.z / 2.0 + 0.05 and bottom < 0.3:
				lift = max(lift, at.y + extent.y / 2.0 + 0.02)
		if d.need > 0.0:
			d.label.text = "%d / %d kg" % [roundi(weight), roundi(d.need)]
			if weight >= d.need:
				lift = 3.2
		var player: Vector3 = players[d.side].global_position
		if abs(player.x - centre.x) < 2.0 and abs(player.z - centre.z) < 0.55:
			lift = max(lift, d.base)
		lift = min(lift, 3.2)
		d.base = lift if lift > d.base else move_toward(d.base, lift, delta * 1.5)
		d.panel.position.y = 1.6 + d.base
