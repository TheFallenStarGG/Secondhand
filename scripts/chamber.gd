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
var wall_color := Color(0.4, 0.42, 0.45)
var wall_type := "stone"
var door_color := Color(0.4, 0.45, 0.5)
var floor_color := Color(0.5, 0.5, 0.5)
var floor_type := "plaster"
var floor_tiles := false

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

func atmosphere(top: Color, horizon: Color, ambient: Color, energy: float, haze: float, sun_angle: Vector3, sun_color: Color, sun_energy: float) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = top
	sky_material.sky_horizon_color = horizon
	sky_material.ground_horizon_color = horizon
	sky_material.ground_bottom_color = top.darkened(0.6)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.1
	env.ssao_enabled = not OS.has_feature("mobile")
	env.fog_enabled = true
	env.fog_density = haze
	env.fog_light_color = horizon
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = energy
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	if sun_energy > 0.0:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = sun_angle
		sun.light_color = sun_color
		sun.light_energy = sun_energy
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 60.0
		add_child(sun)

func enclose(side: int, width: float, front: float, back: float, open_sky := true, visible_walls := true) -> void:
	var o := OFFSET * side
	var length := front - back
	var middle := (front + back) / 2.0
	limits = Vector3(width / 2.0, back, front)
	var roof := box(o + Vector3(0, 7.25, middle), Vector3(width + 1, 0.5, length + 1), wall_color.darkened(0.4), wall_type)
	if open_sky:
		roof.set_meta("sky", true)
		roof.get_child(0).visible = false
	var walls: Array = []
	for x in [-1.0, 1.0]:
		walls.append(box(o + Vector3(x * (width / 2.0 + 0.25), 1, middle), Vector3(0.5, 12, length), wall_color, wall_type))
	for z in [back - 0.25, front + 0.25]:
		walls.append(box(o + Vector3(0, 1, z), Vector3(width + 1, 12, 0.5), wall_color.darkened(0.12), wall_type))
	if not visible_walls:
		for wall in walls:
			wall.get_child(0).visible = false

func lamp(at: Vector3, color: Color, energy := 2.0, reach := 12.0) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)

func cylinder(at: Vector3, radius: float, height: float, color: Color, type := "metal", glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return _mesh(mesh, at, color, type, glow)

func orb(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return _mesh(mesh, at, color, "plaster", true)

func rock(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _mesh(Art.rock(size), at, color, "stone", false)

func _mesh(mesh: Mesh, at: Vector3, color: Color, type: String, glow: bool) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	visual.material_override = _paint(color, type, glow)
	add_child(visual)
	return visual

func _paint(color: Color, type: String, glow: bool) -> StandardMaterial3D:
	if not glow:
		return Art.material(color, type)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_fog = true
	return material

const DARKWOOD := Color(0.28, 0.19, 0.12)

func floor_slab(side: int, width: float, front: float, back: float, top: float) -> void:
	var body := box(OFFSET * side + Vector3(0, top / 2.0 - 0.5, (front + back) / 2.0), Vector3(width, top + 1.0, front - back), floor_color, floor_type)
	var visual: MeshInstance3D = body.get_child(0)
	var material: StandardMaterial3D = visual.material_override
	if not floor_tiles:
		return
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


func ledge(side: int, width: float, front: float, top: float) -> void:
	if top > 0.0:
		decor(OFFSET * side + Vector3(0, top - 0.08, front + 0.03), Vector3(width, 0.16, 0.06), Color(0.9, 0.7, 0.2))

func box(at: Vector3, size: Vector3, color: Color, type := "plaster") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.add_child(_visual(size, color, type, false))
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body

func decor(at: Vector3, size: Vector3, color: Color, type := "plaster", glow := false) -> MeshInstance3D:
	var visual := _visual(size, color, type, glow)
	visual.position = at
	add_child(visual)
	return visual

func _visual(size: Vector3, color: Color, type: String, glow: bool) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = Art.rounded(size, 0.08)
	visual.material_override = _paint(color, type, glow)
	return visual

func exit_pads() -> void:
	for side in 2:
		var at := OFFSET * side + exit_at
		decor(at + Vector3(0, 0.02, 0), Vector3(4, 0.04, 3), Color(0.3, 1.0, 0.5), "plaster", true)
		for x in [-2.1, 2.1]:
			decor(at + Vector3(x, 1.4, 0), Vector3(0.2, 2.8, 0.2), Color(0.3, 1.0, 0.5), "plaster", true)
		decor(at + Vector3(0, 2.9, 0), Vector3(4.4, 0.2, 0.2), Color(0.3, 1.0, 0.5), "plaster", true)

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
		box(o + Vector3(x * (2.0 + wing / 2.0), 3.5, z), Vector3(wing, 7, 0.5), wall_color, wall_type)
	box(o + Vector3(0, 6.6, z), Vector3(4, 0.8, 0.5), wall_color, wall_type)
	var panel := box(o + Vector3(0, 1.6, z), Vector3(4, 3.2, 0.25), door_color, "metal")
	for y in [-1.0, 0.0, 1.0]:
		var bar := _visual(Vector3(3.9, 0.15, 0.35), door_color.darkened(0.5), "metal", false)
		bar.position.y = y
		panel.add_child(bar)
	var label: Label3D = null
	if need > 0.0:
		decor(o + plate + Vector3(0, 0.03, 0), Vector3(3.5, 0.06, 3.5), Color(0.8, 0.3, 0.2), "plaster", true)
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
