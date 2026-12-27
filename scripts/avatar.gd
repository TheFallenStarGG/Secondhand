extends Node3D

const Art = preload("res://scripts/art.gd")
const LENGTHS := {"mark": 0.7, "ping": 0.9, "grab": 0.55, "drop": 0.4, "twist": 0.35, "nod": 0.5, "bigger": 1.6, "smaller": 1.6, "ready": 1.4, "wait": 1.4, "cheer": 1.8, "nope": 1.4, "undo": 1.2}
const STRONG := ["cheer", "nope", "undo"]
const WEAK := ["mark", "grab", "drop", "twist", "nod"]

var outline: ShaderMaterial
var solid := false

var pitch := 0.0
var reach := 0.0
var aiming := false
var offering := false
var carrying := false
var talking := false
var cheering := false
var waiting := false

var body: Node3D
var waist: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []

var gesture := ""
var gesture_time := 0.0
var clock := 0.0
var phase := 0.0
var still := 0.0
var air := 0.0
var land := 0.0
var velocity := Vector3.ZERO
var turning := 0.0
var last_at := Vector3.ZERO
var last_yaw := 0.0
var placed := false

func setup(color: Color, filled := false) -> void:
	solid = filled
	var mask_shader := Shader.new()
	mask_shader.code = "shader_type spatial; render_mode unshaded, depth_test_disabled, depth_draw_never; stencil_mode write, compare_always, 1; void fragment() { ALPHA = 0.0; }"
	var line_shader := Shader.new()
	line_shader.code = "shader_type spatial; render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never; stencil_mode read, compare_not_equal, 1; uniform vec4 tint : source_color; void vertex() { VERTEX += NORMAL * 0.018; } void fragment() { ALBEDO = tint.rgb; ALPHA = 1.0; }"
	var line := ShaderMaterial.new()
	line.shader = line_shader
	line.set_shader_parameter("tint", color)
	line.render_priority = 2
	outline = ShaderMaterial.new()
	outline.shader = mask_shader
	outline.render_priority = 1
	outline.next_pass = line
	var suit := color.darkened(0.45)
	var leather := Color(0.3, 0.2, 0.12)
	body = _joint(self, Vector3.ZERO)
	for x in [-1.0, 1.0]:
		var leg := _joint(body, Vector3(x * 0.13, 0.78, 0))
		_limb(leg, 0.095, 0.4, Vector3(0, -0.17, 0), suit)
		var knee := _joint(leg, Vector3(0, -0.33, 0))
		_limb(knee, 0.09, 0.38, Vector3(0, -0.16, 0), suit)
		_block(knee, Vector3(0.2, 0.14, 0.3), Vector3(0, -0.38, -0.03), leather)
		legs.append(leg)
		knees.append(knee)
	waist = _joint(body, Vector3(0, 0.8, 0))
	_block(waist, Vector3(0.46, 0.58, 0.28), Vector3(0, 0.26, 0), suit)
	_block(waist, Vector3(0.48, 0.09, 0.3), Vector3(0, 0, 0), leather)
	_block(waist, Vector3(0.1, 0.07, 0.04), Vector3(0, 0, -0.15), Color(0.9, 0.75, 0.3))
	_block(waist, Vector3(0.34, 0.4, 0.2), Vector3(0, 0.3, 0.23), leather)
	for x in [-1.0, 1.0]:
		var arm := _joint(waist, Vector3(x * 0.3, 0.52, 0))
		_ball(arm, 0.11, Vector3(x * -0.03, 0.01, 0), leather)
		_limb(arm, 0.075, 0.36, Vector3(0, -0.15, 0), suit)
		var elbow := _joint(arm, Vector3(0, -0.31, 0))
		_limb(elbow, 0.07, 0.32, Vector3(0, -0.13, 0), suit)
		_ball(elbow, 0.075, Vector3(0, -0.29, 0), leather)
		arms.append(arm)
		elbows.append(elbow)
	head = _joint(waist, Vector3(0, 0.6, 0))
	_ball(head, 0.19, Vector3(0, 0.14, 0), Color(0.85, 0.65, 0.52))
	_ball(head, 0.215, Vector3(0, 0.22, 0.02), color)
	_block(head, Vector3(0.3, 0.09, 0.08), Vector3(0, 0.15, -0.18), Color(0.1, 0.12, 0.16))
	_ball(head, 0.045, Vector3(0, 0.32, -0.19), Color(1, 0.95, 0.7))

func play(action: String) -> void:
	if not LENGTHS.has(action):
		return
	if gesture in STRONG and action in WEAK:
		return
	gesture = action
	gesture_time = 0.0

func _joint(into: Node3D, at: Vector3) -> Node3D:
	var made := Node3D.new()
	made.position = at
	into.add_child(made)
	return made

func _add(into: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	if solid:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		visual.material_override = paint
	else:
		visual.material_override = outline
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(visual)

func _block(into: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	_add(into, Art.rounded(size, 0.07), at, color)

func _limb(into: Node3D, radius: float, height: float, at: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	_add(into, mesh, at, color)

func _ball(into: Node3D, radius: float, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add(into, mesh, at, color)

func _track(delta: float) -> void:
	var at := global_position
	var yaw := global_rotation.y
	if not placed or at.distance_to(last_at) > 3.0:
		placed = true
		last_at = at
		last_yaw = yaw
		velocity = Vector3.ZERO
		return
	var raw := global_basis.inverse() * ((at - last_at) / delta)
	velocity = velocity.lerp(raw, min(1.0, delta * 10.0))
	turning = lerp(turning, abs(angle_difference(last_yaw, yaw)) / delta, min(1.0, delta * 8.0))
	last_at = at
	last_yaw = yaw
	var was := air
	if abs(velocity.y) > 0.8:
		air = 0.15
	else:
		air = max(air - delta, 0.0)
	if was > 0.0 and air == 0.0:
		land = 0.3

func _process(delta: float) -> void:
	if not body or delta <= 0.0:
		return
	_track(delta)
	clock += delta
	land = max(land - delta, 0.0)
	if gesture:
		gesture_time += delta
		if gesture_time > LENGTHS[gesture]:
			gesture = ""

	var speed := Vector2(velocity.x, velocity.z).length()
	var walk: float = clamp(speed / 4.0, 0.0, 1.0)
	if speed < 0.25:
		walk = 0.0
		if turning > 1.2:
			walk = 0.25
	phase += delta * (max(speed, 1.5) * 2.3)
	still = still + delta if walk == 0.0 and not gesture else 0.0
	var forward: float = -velocity.z / max(speed, 0.01)
	var strafe: float = velocity.x / max(speed, 0.01)
	var way := -1.0 if forward < -0.3 else 1.0

	var breathe := sin(clock * 2.2)
	var lift := breathe * 0.008 + absf(cos(phase)) * 0.06 * walk
	var chest := Vector3(-0.12 * walk * way, sin(phase) * 0.12 * walk, 0)
	var look := Vector3(clamp(pitch, -0.9, 0.9), 0, 0)
	if still > 3.0:
		look.y = sin(clock * 0.7) * 0.5
	var arm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var leg: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var knee: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var swing := phase + i * PI
		leg[i] = Vector3(sin(swing) * 0.75 * walk * way, 0, sin(swing) * 0.35 * strafe * walk)
		knee[i] = Vector3(-max(0.0, cos(swing) * way) * 1.1 * walk - 0.04, 0, 0)
		arm[i] = Vector3(-sin(swing) * 0.65 * walk * way, 0, side * (0.1 + breathe * 0.025))
		elbow[i] = Vector3(0.15 + 0.45 * walk, 0, 0)

	if air > 0.0:
		var rising := velocity.y > 0.0
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			leg[i] = Vector3(0.7 if i == 0 else 0.15, 0, 0) if rising else Vector3(0.25, 0, side * 0.12)
			knee[i] = Vector3(-1.3 if i == 0 else -0.6, 0, 0) if rising else Vector3(-0.35, 0, 0)
			arm[i] = Vector3(0.6, 0, side * 0.7) if rising else Vector3(0.2, 0, side * 1.3)
			elbow[i] = Vector3(0.5, 0, 0)
		chest.x = -0.15
	elif land > 0.0:
		var bend := land / 0.3
		lift -= 0.14 * bend
		chest.x -= 0.3 * bend
		for i in 2:
			leg[i].x += 0.6 * bend
			knee[i].x -= 1.1 * bend

	if carrying:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			arm[i] = Vector3(0.75 + 0.75 * reach + pitch * 0.6, 0, side * 0.08)
			elbow[i] = Vector3(0.95 * (1.0 - reach) + 0.1, 0, 0)
		chest.x += 0.08 * (1.0 - reach)
	elif aiming:
		arm[1] = Vector3(1.55 + pitch, 0, 0.0)
		elbow[1] = Vector3(0.05 + sin(clock * 30.0) * 0.04, 0, 0)
		arm[0] = Vector3(0.9 + pitch * 0.7, 0, 0.45)
		elbow[0] = Vector3(0.9, 0, 0)
	elif offering:
		arm[1] = Vector3(1.9 + pitch * 0.6 + breathe * 0.06, 0, 0.15)
		elbow[1] = Vector3(0.35, 0, 0)

	if waiting and walk == 0.0 and fmod(clock, 3.5) < 1.4:
		arm[1] = Vector3(0, 0, 2.4)
		elbow[1] = Vector3(0, 0, sin(clock * 11.0) * 0.6 + 0.3)

	if talking:
		look.x += sin(clock * 13.0) * 0.07
		look.z = sin(clock * 6.0) * 0.06

	var action := "cheer" if cheering else gesture
	var t := clock if cheering else gesture_time
	match action:
		"mark":
			arm[1] = Vector3(0.85, 0, 0.05)
			elbow[1] = Vector3(0.05, 0, 0)
			chest.x = -0.35
			look.x = -0.45
		"ping":
			arm[1] = Vector3(2.3 + pitch * 0.5, 0, 0.1)
			elbow[1] = Vector3(max(0.0, sin(t * 16.0)) * 0.35, 0, 0)
		"grab":
			var dip := sin(clamp(t / 0.55, 0.0, 1.0) * PI)
			chest.x = -0.8 * dip
			lift -= 0.16 * dip
			for i in 2:
				arm[i] = Vector3(1.1, 0, 0)
				elbow[i] = Vector3(0.25, 0, 0)
				leg[i].x += 0.6 * dip
				knee[i].x -= 1.1 * dip
		"drop":
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(0.6, 0, side * 0.7)
				elbow[i] = Vector3(0.1, 0, 0)
		"twist":
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i].z += sin(t * 20.0) * 0.3
				arm[i].x += side * sin(t * 20.0) * 0.35
		"nod":
			look.x += -abs(sin(t * 12.0)) * 0.4
		"bigger":
			var grow := 0.5 + 0.5 * sin(t * 6.0 - PI / 2.0)
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(1.2, 0, side * (0.1 + 1.2 * grow))
				elbow[i] = Vector3(0.2, 0, 0)
		"smaller":
			var close := 0.5 + 0.5 * sin(t * 6.0 - PI / 2.0)
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(0.8, 0, side * (0.45 - 0.75 * close))
				elbow[i] = Vector3(0.9, 0, 0)
			chest.x = -0.2 * close
		"ready":
			var pump := absf(sin(t * 7.0))
			arm[1] = Vector3(2.0 + pump * 0.6, 0, 0.3)
			elbow[1] = Vector3(1.5 - pump * 1.2, 0, 0)
			look.x = 0.15
		"wait":
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(1.25, 0, side * 0.2 + sin(t * 14.0) * 0.12)
				elbow[i] = Vector3(0.85, 0, 0)
			chest.x = 0.12
		"cheer":
			var hop := absf(sin(t * 6.0))
			lift += hop * 0.18
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(0.2, 0, side * (2.6 + sin(t * 12.0) * 0.25))
				elbow[i] = Vector3(0.3, 0, 0)
				knee[i].x -= (1.0 - hop) * 0.5
				leg[i].x += (1.0 - hop) * 0.25
		"nope":
			look.y = sin(t * 11.0) * 0.6
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				arm[i] = Vector3(0.35, 0, side * 0.75)
				elbow[i] = Vector3(1.2, 0, side * 0.4)
		"undo":
			for i in 2:
				var turn := t * 10.0 + i * PI
				arm[i] = Vector3(1.1 + sin(turn) * 0.7, 0, cos(turn) * 0.5)
				elbow[i] = Vector3(0.8, 0, 0)

	var blend: float = min(1.0, delta * 14.0)
	body.position.y = lerp(body.position.y, lift, blend)
	waist.rotation = waist.rotation.lerp(chest, blend)
	head.rotation = head.rotation.lerp(look, blend)
	for i in 2:
		arms[i].rotation = arms[i].rotation.lerp(arm[i], blend)
		elbows[i].rotation = elbows[i].rotation.lerp(elbow[i], blend)
		legs[i].rotation = legs[i].rotation.lerp(leg[i], blend)
		knees[i].rotation = knees[i].rotation.lerp(knee[i], blend)
