extends Node3D

const Tradeable = preload("res://scripts/tradeable.gd")
const Art = preload("res://scripts/art.gd")
const Sculpt = preload("res://scripts/sculpt.gd")
const PAD_NAMES := ["RED", "BLUE", "GOLD", "GREEN"]
const PAD_COLORS := [Color(0.95, 0.25, 0.2), Color(0.25, 0.55, 1.0), Color(1.0, 0.75, 0.15), Color(0.25, 0.85, 0.35)]
const OFFSET := Vector3(1000, 0, 0)

var title := ""
var hint := ""
var spawn_z := 7.0
var exit_at := Vector3.ZERO
var sends := 4
var plates: Array = []
var labels: Array = []
var flood_side := -1
var water := -0.3
var grace := 20.0
var rise := 0.0
var pool: MeshInstance3D
var gauge: Label3D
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
	for p in plates:
		if p.count > 1:
			continue
		var centre: Vector3 = p.at
		if Vector2(point.x - centre.x, point.z - centre.z).length() < 0.6 and abs(point.y - centre.y) < 0.4:
			return Vector3(centre.x, point.y, centre.z)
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

func words(side: int, text: String, at: Vector3, px := 72, color := Color.WHITE) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.position = OFFSET * side + at
	made.font_size = px
	made.outline_size = 16
	made.pixel_size = 0.006
	made.modulate = color
	add_child(made)
	return made

func live(side: int, at: Vector3, px := 72) -> Label3D:
	var made := words(side, "", at, px)
	labels.append(made)
	return made

func plate(side: int, at: Vector3, low: float, high: float, only := "", count := 1) -> Dictionary:
	var centre := OFFSET * side + at
	var art := Sculpt.new()
	var iron := Color(0.22, 0.24, 0.27)
	art.lathe([Vector2(1.2, 0.0), Vector2(1.28, 0.012), Vector2(1.24, 0.035), Vector2(1.12, 0.022), Vector2(1.08, 0.004)], Color(0.75, 0.3, 0.2), "metal", Transform3D.IDENTITY, 72, false)
	for i in 24:
		var way := Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0))
		art.stud(way * 1.18 + Vector3(0, 0.03, 0), Vector3.UP, 0.035, iron.lightened(0.3))
		art.beam(way * 0.25 + Vector3(0, 0.006, 0), way * 1.05 + Vector3(0, 0.006, 0), 0.07, 0.012, Vector3.UP, iron, "metal")
	var holder := Node3D.new()
	holder.position = centre
	add_child(holder)
	art.commit(holder)
	var made := {"side": side, "at": centre, "low": low, "high": high, "count": count, "only": only, "label": live(side, at + Vector3(0, 2.3, -1.3), 56), "ok": false}
	made.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plates.append(made)
	return made

func door(side: int, z: float, needs: Array, code: Array = []) -> void:
	var o := OFFSET * side
	var width := limits.x * 2.0
	var wing := (width - 4.0) / 2.0
	for x in [-1.0, 1.0]:
		box(o + Vector3(x * (2.0 + wing / 2.0), 3.5, z), Vector3(wing, 7, 0.5), wall_color, wall_type)
	box(o + Vector3(0, 5.1, z), Vector3(4, 3.8, 0.5), wall_color, wall_type)
	var panel := box(o + Vector3(0, 1.6, z), Vector3(4, 3.2, 0.25), door_color, "metal")
	for y in [-1.0, 0.0, 1.0]:
		var bar := _visual(Vector3(3.9, 0.15, 0.35), door_color.darkened(0.5), "metal", false)
		bar.position.y = y
		panel.add_child(bar)
	doors.append({"panel": panel, "z": z, "side": side, "plates": needs, "code": code, "step": 0, "last": -1, "open": false, "label": live(side, Vector3(0, 3.9, z + 0.4), 64), "base": 0.0})

func pad_at(index: int) -> Vector3:
	return Vector3(-4.5 + index * 3.0, 0.0, 3.0)

func keypad(side: int, code: Array) -> void:
	for i in 4:
		var art := Sculpt.new()
		var color: Color = PAD_COLORS[i]
		art.lathe([Vector2(0.01, 0.03), Vector2(0.55, 0.03), Vector2(0.62, 0.05), Vector2(0.7, 0.02), Vector2(0.75, 0.0)], color, "metal", Transform3D.IDENTITY, 64, false)
		for n in 12:
			var way := Vector3(cos(TAU * n / 12.0), 0, sin(TAU * n / 12.0))
			art.stud(way * 0.66 + Vector3(0, 0.04, 0), Vector3.UP, 0.035, color.lightened(0.4))
		var holder := Node3D.new()
		holder.position = OFFSET * side + pad_at(i)
		add_child(holder)
		art.commit(holder)
		words(side, PAD_NAMES[i], pad_at(i) + Vector3(0, 0.12, 0), 48, color).rotation.x = -PI / 2.0
	var other := 1 - side
	words(other, "PARTNER'S PAD ORDER", Vector3(-limits.x + 0.1, 3.8, 1.0), 72).rotation.y = PI / 2.0
	for i in code.size():
		var color: Color = PAD_COLORS[code[i]]
		words(other, "%d. %s" % [i + 1, PAD_NAMES[code[i]]], Vector3(-limits.x + 0.1, 3.2 - i * 0.45, 1.0), 64, color).rotation.y = PI / 2.0

func secret(side: int, length: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d %d %d" % [Net.epoch, int(Engine.get_meta("level", 0)), side])
	var code: Array = []
	while code.size() < length:
		var next := rng.randi_range(0, 3)
		if code.is_empty() or code.back() != next:
			code.append(next)
	return code

func flood(side: int, seconds: float) -> void:
	flood_side = side
	rise = 1.8 / seconds
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(limits.x * 2.0, limits.z - limits.y)
	mesh.subdivide_width = 64
	mesh.subdivide_depth = 96
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode blend_mix, cull_disabled; void vertex() { VERTEX.y += sin(VERTEX.x * 2.3 + TIME * 1.7) * 0.025 + cos(VERTEX.z * 3.1 + TIME * 2.1) * 0.02; } void fragment() { ALBEDO = vec3(0.05, 0.32, 0.4) + vec3(0.12) * sin(UV.x * 90.0 + TIME) * sin(UV.y * 130.0 - TIME); ALPHA = 0.62; ROUGHNESS = 0.08; METALLIC = 0.3; }"
	var material := ShaderMaterial.new()
	material.shader = shader
	pool = MeshInstance3D.new()
	pool.mesh = mesh
	pool.material_override = material
	pool.position = OFFSET * side + Vector3(0, water, (limits.y + limits.z) / 2.0)
	add_child(pool)

func set_water(level: float) -> void:
	water = level
	if pool:
		pool.position.y = level

func update_flood(delta: float) -> bool:
	if flood_side < 0:
		return false
	var drained := false
	for d in doors:
		if d.side == flood_side and not d.code.is_empty() and d.step >= d.code.size():
			drained = true
	grace -= delta
	if not drained and grace <= 0.0:
		set_water(water + rise * delta)
	if gauge:
		gauge.text = "SLUICE DRAINED" if drained else "PARTNER DROWNS IN %d s" % ceili(max(grace, 0.0) + (1.5 - water) / rise)
	return water >= 1.5

func all_open() -> bool:
	for d in doors:
		if not d.open:
			return false
	return true

func update_doors(delta: float, players: Array) -> void:
	for p in plates:
		var weight := 0.0
		var things := 0
		for object in objects:
			if object.freeze or (p.only != "" and object.kind != p.only):
				continue
			var extent: Vector3 = object.global_basis.x.abs() * object.current_size().x + object.global_basis.y.abs() * object.current_size().y + object.global_basis.z.abs() * object.current_size().z
			var at: Vector3 = object.global_position
			if abs(at.x - p.at.x) < 1.3 and abs(at.z - p.at.z) < 1.3 and abs(at.y - extent.y / 2.0 - p.at.y) < 0.3:
				weight += object.mass
				things += 1
		p.ok = roundi(weight) >= p.low and roundi(weight) <= p.high and things >= p.count
		if p.only != "":
			p.label.text = "%s SOCKET %s" % [p.only.to_upper(), "FILLED" if p.ok else ("WRONG SIZE" if things > 0 else "EMPTY")]
		else:
			p.label.text = "%d kg  •  %d on plate" % [roundi(weight), things]
	for d in doors:
		var powered := true
		for p in d.plates:
			powered = powered and p.ok
		var feet: Vector3 = players[d.side].global_position - OFFSET * d.side
		if not d.code.is_empty() and d.step < d.code.size():
			var on := -1
			for i in 4:
				if Vector2(feet.x - pad_at(i).x, feet.z - pad_at(i).z).length() < 0.7 and feet.y < 0.2:
					on = i
			if not powered:
				d.step = 0
			elif on >= 0 and on != d.last:
				if on == d.code[d.step]:
					d.step += 1
				else:
					d.step = 1 if on == d.code[0] else 0
			d.last = on
		d.open = powered and d.step >= d.code.size()
		if not powered:
			d.label.text = "NO POWER"
		elif d.open:
			d.label.text = "OPEN"
		else:
			d.label.text = "CODE %d / %d" % [d.step, d.code.size()]
		var lift := 3.2 if d.open else 0.0
		if abs(feet.x) < 2.0 and abs(feet.z - d.z) < 0.55:
			lift = max(lift, d.base)
		d.base = move_toward(d.base, lift, delta * 2.5)
		d.panel.position.y = 1.6 + d.base
