extends Node3D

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
var hands: Array[Node3D] = []
var feet: Array[Node3D] = []

var skeleton: Skeleton3D
var joints: Array[Node3D] = []
var tools := {}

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
	line_shader.code = "shader_type spatial; render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never; stencil_mode read, compare_not_equal, 1; uniform vec4 tint : source_color; void vertex() { VERTEX += NORMAL * 0.014; } void fragment() { ALBEDO = tint.rgb; ALPHA = 1.0; }"
	var line := ShaderMaterial.new()
	line.shader = line_shader
	line.set_shader_parameter("tint", color)
	line.render_priority = 2
	outline = ShaderMaterial.new()
	outline.shader = mask_shader
	outline.render_priority = 1
	outline.next_pass = line
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	body = _joint(self, -1, Vector3.ZERO)
	for x: float in [-1.0, 1.0]:
		var leg := _joint(body, 0, Vector3(x * 0.1, 0.87, 0))
		var knee := _joint(leg, joints.size() - 1, Vector3(0, -0.4, 0))
		var foot := _joint(knee, joints.size() - 1, Vector3(0, -0.38, 0))
		legs.append(leg)
		knees.append(knee)
		feet.append(foot)
	waist = _joint(body, 0, Vector3(0, 0.95, 0))
	var spine := joints.size() - 1
	for x: float in [-1.0, 1.0]:
		var arm := _joint(waist, spine, Vector3(x * 0.215, 0.43, 0))
		var elbow := _joint(arm, joints.size() - 1, Vector3(0, -0.28, 0))
		var hand := _joint(elbow, joints.size() - 1, Vector3(0, -0.26, 0))
		arms.append(arm)
		elbows.append(elbow)
		hands.append(hand)
	head = _joint(waist, spine, Vector3(0, 0.53, 0))
	_sculpt(color)
	_finish()

func play(action: String) -> void:
	if not LENGTHS.has(action):
		return
	if gesture in STRONG and action in WEAK:
		return
	gesture = action
	gesture_time = 0.0

func _joint(into: Node3D, parent: int, at: Vector3) -> Node3D:
	var made := Node3D.new()
	made.position = at
	into.add_child(made)
	var bone := joints.size()
	skeleton.add_bone("bone%d" % bone)
	if parent >= 0:
		skeleton.set_bone_parent(bone, parent)
	skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
	joints.append(made)
	return made

func _bone(joint: Node3D) -> int:
	return joints.find(joint)

func _place(joint: Node3D) -> Vector3:
	return skeleton.get_bone_global_rest(_bone(joint)).origin

func _tool(color: Color) -> SurfaceTool:
	var key := color.to_html()
	if not tools.has(key):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		made.set_smooth_group(0)
		tools[key] = made
	return tools[key]

func _vertex(tool: SurfaceTool, at: Vector3, skin: Vector3) -> void:
	tool.set_bones(PackedInt32Array([int(skin.x), int(skin.y), 0, 0]))
	tool.set_weights(PackedFloat32Array([1.0 - skin.z, skin.z, 0.0, 0.0]))
	tool.add_vertex(at)

func _shell(rings: Array, skins: Array, color: Color) -> void:
	var tool := _tool(color)
	for i in rings.size() - 1:
		var low: PackedVector3Array = rings[i]
		var high: PackedVector3Array = rings[i + 1]
		for j in low.size():
			var k := (j + 1) % low.size()
			for corner: Vector2i in [Vector2i(0, j), Vector2i(0, k), Vector2i(1, j), Vector2i(0, k), Vector2i(1, k), Vector2i(1, j)]:
				var ring: PackedVector3Array = high if corner.x else low
				_vertex(tool, ring[corner.y], skins[i + corner.x])
	for end in 2:
		var index := 0 if end == 0 else rings.size() - 1
		var ring: PackedVector3Array = rings[index]
		var centre := Vector3.ZERO
		for point in ring:
			centre += point / ring.size()
		for j in ring.size():
			var k := (j + 1) % ring.size()
			_vertex(tool, centre, skins[index])
			_vertex(tool, ring[k] if end == 0 else ring[j], skins[index])
			_vertex(tool, ring[j] if end == 0 else ring[k], skins[index])

func _oval(centre: Vector3, wide: float, deep: float, square := 1.0, count := 28) -> PackedVector3Array:
	var points := PackedVector3Array()
	for j in count:
		var a := TAU * j / count
		points.append(centre + Vector3(signf(cos(a)) * pow(absf(cos(a)), square) * wide, 0, signf(sin(a)) * pow(absf(sin(a)), square) * deep))
	return points

func _tube(path: Array, radii: Array, bone: int, color: Color, count := 10) -> void:
	var rings: Array = []
	var skins: Array = []
	var x := Vector3.ZERO
	for i in path.size():
		var ahead: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		x -= ahead * x.dot(ahead)
		if x.length() < 0.001:
			x = ahead.cross(Vector3.FORWARD if absf(ahead.z) < 0.9 else Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(ahead)
		var ring := PackedVector3Array()
		for j in count:
			var a := TAU * j / count
			ring.append(path[i] + (x * cos(a) + z * sin(a)) * radii[i])
		rings.append(ring)
		skins.append(Vector3(bone, bone, 0))
	_shell(rings, skins, color)

func _sculpt(color: Color) -> void:
	var jacket := color.darkened(0.35)
	var trouser := Color(0.19, 0.2, 0.25)
	var leather := Color(0.27, 0.16, 0.09)
	var sole := Color(0.08, 0.07, 0.06)
	var skin := Color(0.82, 0.6, 0.47)
	var hair := Color(0.14, 0.08, 0.05)
	var brass := Color(0.85, 0.66, 0.25)
	for i in 2:
		_leg(i, trouser, leather, sole)
		_arm(i, jacket, leather, skin)
	_torso(jacket, trouser, leather, brass)
	_head(color, skin, hair, leather, brass)

func _leg(i: int, trouser: Color, leather: Color, sole: Color) -> void:
	var top := _place(legs[i])
	var hip := _bone(legs[i])
	var knee := _bone(knees[i])
	var ankle := _bone(feet[i])
	var rings: Array = []
	var skins: Array = []
	for step: Vector3 in [Vector3(0.14, 0.052, 0), Vector3(0.22, 0.056, 0.004), Vector3(0.33, 0.066, 0.012), Vector3(0.41, 0.058, 0), Vector3(0.45, 0.062, -0.006), Vector3(0.48, 0.063, -0.008), Vector3(0.52, 0.066, -0.004), Vector3(0.62, 0.076, 0), Vector3(0.74, 0.088, 0), Vector3(0.84, 0.095, 0.004), Vector3(0.9, 0.088, 0.004)]:
		rings.append(_oval(Vector3(top.x, step.x, step.z), step.y, step.y * 1.05))
		var bend := clampf((step.x - 0.41) / 0.12, 0.0, 1.0)
		var rise := clampf((step.x - 0.8) / 0.12, 0.0, 1.0)
		skins.append(Vector3(hip, 0, rise) if step.x > 0.8 else Vector3(knee, hip, bend))
	_shell(rings, skins, trouser)
	var shaft: Array = []
	var fixed: Array = []
	for step: Vector2 in [Vector2(0.07, 0.066), Vector2(0.11, 0.06), Vector2(0.17, 0.062), Vector2(0.21, 0.066), Vector2(0.225, 0.07), Vector2(0.24, 0.063)]:
		shaft.append(_oval(Vector3(top.x, step.x, 0.004), step.y, step.y * 1.08))
		fixed.append(Vector3(knee, ankle, 1.0 - clampf((step.x - 0.08) / 0.1, 0.0, 1.0)))
	_shell(shaft, fixed, leather)
	for layer: Array in [[sole, [Vector3(0.0, 0.064, 0.145), Vector3(0.012, 0.07, 0.155), Vector3(0.032, 0.067, 0.15)]], [leather, [Vector3(0.03, 0.064, 0.145), Vector3(0.06, 0.066, 0.142), Vector3(0.082, 0.06, 0.12), Vector3(0.1, 0.052, 0.085)]]]:
		var boot: Array = []
		var stiff: Array = []
		for step: Vector3 in layer[1]:
			boot.append(_oval(Vector3(top.x, step.x, -0.05 + maxf(step.x - 0.06, 0.0) * 1.1), step.y, step.z, 0.75, 32))
			stiff.append(Vector3(ankle, ankle, 0))
		_shell(boot, stiff, layer[0])
	for n in 4:
		var y := 0.105 + n * 0.028
		_tube([Vector3(top.x - 0.03, y, -0.058), Vector3(top.x, y + 0.008, -0.074), Vector3(top.x + 0.03, y, -0.058)], [0.004, 0.005, 0.004], ankle, sole, 6)
	var out := signf(top.x)
	_tube([Vector3(top.x + out * 0.078, 0.74, -0.02), Vector3(top.x + out * 0.092, 0.69, -0.012), Vector3(top.x + out * 0.08, 0.61, -0.008)], [0.018, 0.032, 0.016], hip, trouser.darkened(0.2), 12)
	_tube([Vector3(top.x - 0.035, 0.47, -0.058), Vector3(top.x, 0.485, -0.072), Vector3(top.x + 0.035, 0.47, -0.058)], [0.012, 0.026, 0.012], knee, leather, 10)

func _arm(i: int, jacket: Color, leather: Color, skin: Color) -> void:
	var top := _place(arms[i])
	var shoulder := _bone(arms[i])
	var elbow := _bone(elbows[i])
	var wrist := _bone(hands[i])
	var out := signf(top.x)
	var rings: Array = []
	var skins: Array = []
	for step: Vector2 in [Vector2(-0.5, 0.033), Vector2(-0.45, 0.038), Vector2(-0.36, 0.048), Vector2(-0.31, 0.045), Vector2(-0.28, 0.047), Vector2(-0.25, 0.048), Vector2(-0.17, 0.055), Vector2(-0.08, 0.059), Vector2(-0.01, 0.068), Vector2(0.03, 0.058), Vector2(0.05, 0.03)]:
		rings.append(_oval(top + Vector3(-out * maxf(step.x + 0.02, 0.0) * 0.4, step.x, 0), step.y, step.y * 1.05))
		var bend := clampf((step.x + 0.33) / 0.1, 0.0, 1.0)
		skins.append(Vector3(elbow, shoulder, bend))
	_shell(rings, skins, jacket)
	var cuff: Array = []
	var fixed: Array = []
	for step: Vector2 in [Vector2(-0.515, 0.036), Vector2(-0.505, 0.042), Vector2(-0.47, 0.043), Vector2(-0.46, 0.037)]:
		cuff.append(_oval(top + Vector3(0, step.x, 0), step.y, step.y * 1.05))
		fixed.append(Vector3(elbow, elbow, 0))
	_shell(cuff, fixed, leather)
	var palm: Array = []
	var held: Array = []
	for step: Vector3 in [Vector3(-0.625, 0.016, 0.036), Vector3(-0.6, 0.021, 0.042), Vector3(-0.565, 0.023, 0.036), Vector3(-0.535, 0.02, 0.027), Vector3(-0.51, 0.023, 0.028)]:
		palm.append(_oval(top + Vector3(0, step.x, 0), step.y, step.z, 0.7, 20))
		held.append(Vector3(wrist, wrist, 0))
	_shell(palm, held, skin)
	for n in 4:
		var z := (n - 1.5) * 0.018
		var long := 1.0 - absf(n - 1.3) * 0.11
		var base := top + Vector3(0, -0.615, z)
		var mid := base + Vector3(-out * 0.006, -0.036 * long, 0)
		var near := mid + Vector3(-out * 0.018, -0.022 * long, 0)
		var tip := near + Vector3(-out * 0.018, -0.006 * long, 0)
		_tube([base, mid, near, tip], [0.0095, 0.009, 0.008, 0.005], wrist, skin, 8)
	_tube([top + Vector3(0, -0.545, -0.026), top + Vector3(-out * 0.01, -0.575, -0.047), top + Vector3(-out * 0.022, -0.605, -0.052), top + Vector3(-out * 0.03, -0.622, -0.052)], [0.016, 0.012, 0.01, 0.006], wrist, skin, 8)

func _torso(jacket: Color, trouser: Color, leather: Color, brass: Color) -> void:
	var spine := _bone(waist)
	var rings: Array = []
	var skins: Array = []
	for step: Vector3 in [Vector3(0.8, 0.09, 0.07), Vector3(0.84, 0.165, 0.11), Vector3(0.9, 0.17, 0.115), Vector3(0.97, 0.152, 0.105)]:
		rings.append(_oval(Vector3(0, step.x, 0), step.y, step.z, 0.85, 40))
		skins.append(Vector3(0, spine, clampf((step.x - 0.91) / 0.14, 0.0, 1.0)))
	_shell(rings, skins, trouser)
	var coat: Array = []
	var weights: Array = []
	for step: Vector4 in [Vector4(0.9, 0.182, 0.128, 0), Vector4(0.95, 0.165, 0.116, 0), Vector4(1.02, 0.152, 0.104, 0), Vector4(1.12, 0.168, 0.115, -0.004), Vector4(1.23, 0.19, 0.132, -0.012), Vector4(1.31, 0.202, 0.128, -0.008), Vector4(1.38, 0.212, 0.108, 0), Vector4(1.43, 0.17, 0.09, 0.004), Vector4(1.46, 0.072, 0.064, 0.004)]:
		coat.append(_oval(Vector3(0, step.x, step.w), step.y, step.z, 0.82, 40))
		weights.append(Vector3(0, spine, clampf((step.x - 0.91) / 0.14, 0.0, 1.0)))
	_shell(coat, weights, jacket)
	var belt: Array = []
	var tight: Array = []
	for step: Vector2 in [Vector2(0.965, 0.156), Vector2(0.972, 0.167), Vector2(1.012, 0.165), Vector2(1.02, 0.153)]:
		belt.append(_oval(Vector3(0, step.x, 0), step.y, step.y * 0.72, 0.82, 40))
		tight.append(Vector3(spine, 0, 0.4))
	_shell(belt, tight, leather)
	_tube([Vector3(-0.028, 1.01, -0.122), Vector3(0.028, 1.01, -0.122), Vector3(0.028, 0.975, -0.122), Vector3(-0.028, 0.975, -0.122), Vector3(-0.028, 1.01, -0.122)], [0.006, 0.006, 0.006, 0.006, 0.006], spine, brass, 8)
	_tube([Vector3(0, 1.03, -0.108), Vector3(0, 1.13, -0.12), Vector3(0, 1.23, -0.145), Vector3(0, 1.31, -0.137), Vector3(0, 1.4, -0.103)], [0.006, 0.006, 0.006, 0.006, 0.005], spine, brass, 8)
	for x: float in [-1.0, 1.0]:
		_tube([Vector3(x * 0.005, 1.43, -0.085), Vector3(x * 0.055, 1.44, -0.09), Vector3(x * 0.1, 1.385, -0.115)], [0.012, 0.022, 0.005], spine, jacket.darkened(0.25))
		_tube([Vector3(x * 0.1, 1.25, -0.132), Vector3(x * 0.11, 1.34, -0.125), Vector3(x * 0.115, 1.45, -0.05), Vector3(x * 0.11, 1.42, 0.09), Vector3(x * 0.1, 1.22, 0.14), Vector3(x * 0.11, 1.1, 0.12)], [0.014, 0.016, 0.018, 0.018, 0.016, 0.014], spine, leather)
		_tube([Vector3(x * 0.05, 1.15, -0.122), Vector3(x * 0.095, 1.155, -0.12), Vector3(x * 0.135, 1.15, -0.092)], [0.007, 0.01, 0.007], spine, jacket.darkened(0.3))
	var pack: Array = []
	var carried: Array = []
	for step: Vector3 in [Vector3(1.07, 0.08, 0.035), Vector3(1.1, 0.125, 0.068), Vector3(1.2, 0.135, 0.08), Vector3(1.31, 0.125, 0.07), Vector3(1.37, 0.09, 0.045)]:
		pack.append(_oval(Vector3(0, step.x, 0.175), step.y, step.z, 0.65, 36))
		carried.append(Vector3(spine, spine, 0))
	_shell(pack, carried, leather)
	_tube([Vector3(-0.15, 1.39, 0.17), Vector3(-0.075, 1.4, 0.175), Vector3(0.075, 1.4, 0.175), Vector3(0.15, 1.39, 0.17)], [0.028, 0.048, 0.048, 0.028], spine, jacket.lightened(0.15), 16)
	for x: float in [-0.065, 0.065]:
		_tube([Vector3(x, 1.45, 0.175), Vector3(x, 1.4, 0.228), Vector3(x, 1.3, 0.25), Vector3(x, 1.18, 0.25)], [0.007, 0.008, 0.008, 0.008], spine, Color(0.08, 0.07, 0.06), 8)

func _head(color: Color, skin: Color, hair: Color, leather: Color, brass: Color) -> void:
	var base := _place(head)
	var bone := _bone(head)
	var centre := base + Vector3(0, 0.135, -0.005)
	var neck: Array = []
	var turn: Array = []
	for step: Vector2 in [Vector2(-0.04, 0.056), Vector2(0.02, 0.048), Vector2(0.09, 0.05)]:
		neck.append(_oval(base + Vector3(0, step.x, 0), step.y, step.y))
		turn.append(Vector3(_bone(waist), bone, clampf((step.x + 0.04) / 0.07, 0.0, 1.0)))
	_shell(neck, turn, skin)
	var face: Array = []
	var skull: Array = []
	for i in 37:
		var tilt := -PI / 2.0 + PI * i / 36.0
		var ring := PackedVector3Array()
		for j in 48:
			var a := TAU * j / 48.0
			var d := Vector3(cos(tilt) * cos(a), sin(tilt), cos(tilt) * sin(a))
			var front := maxf(-d.z, 0.0)
			var jaw := 1.0 - maxf(-d.y - 0.15, 0.0) * 0.38
			var socket := exp(-(pow(absf(d.x) - 0.35, 2.0) + pow(d.y - 0.08, 2.0)) * 40.0) * front
			var brow := exp(-pow(d.y - 0.27, 2.0) * 90.0) * front
			var chin := exp(-(d.x * d.x * 14.0 + pow(d.y + 0.72, 2.0) * 30.0)) * front
			var point := Vector3(d.x * 0.095 * jaw, d.y * 0.125, d.z * 0.108)
			point.z += socket * 0.014 - brow * 0.006 - chin * 0.014
			ring.append(centre + point)
		face.append(ring)
		skull.append(Vector3(bone, bone, 0))
	_shell(face, skull, skin)
	_tube([centre + Vector3(0, 0.022, -0.1), centre + Vector3(0, -0.008, -0.12), centre + Vector3(0, -0.024, -0.128), centre + Vector3(0, -0.032, -0.106)], [0.008, 0.01, 0.015, 0.006], bone, skin)
	_tube([centre + Vector3(-0.03, -0.058, -0.095), centre + Vector3(0, -0.055, -0.107), centre + Vector3(0.03, -0.058, -0.095)], [0.003, 0.008, 0.003], bone, Color(0.66, 0.36, 0.33))
	for x: float in [-1.0, 1.0]:
		var eye := centre + Vector3(x * 0.033, 0.01, -0.092)
		_tube([eye + Vector3(-0.015, 0, 0.004), eye, eye + Vector3(0.015, 0, 0.004)], [0.003, 0.009, 0.003], bone, Color(0.92, 0.9, 0.86))
		_tube([eye + Vector3(0, 0, -0.005), eye + Vector3(0, 0, -0.01)], [0.0055, 0.003], bone, Color(0.1, 0.16, 0.2))
		_tube([eye + Vector3(-0.017, 0.005, 0), eye + Vector3(0, 0.012, -0.008), eye + Vector3(0.017, 0.005, 0)], [0.002, 0.004, 0.002], bone, skin.darkened(0.12), 8)
		_tube([eye + Vector3(-x * 0.018, 0.024, -0.008), eye + Vector3(0, 0.03, -0.012), eye + Vector3(x * 0.022, 0.024, -0.002)], [0.004, 0.006, 0.002], bone, hair, 8)
		var ear := centre + Vector3(x * 0.095, 0.0, 0.008)
		_tube([ear + Vector3(0, -0.028, -0.006), ear + Vector3(x * 0.008, -0.008, -0.012), ear + Vector3(x * 0.012, 0.022, -0.004), ear + Vector3(x * 0.008, 0.026, 0.014), ear + Vector3(x * 0.004, -0.004, 0.014)], [0.006, 0.007, 0.008, 0.008, 0.005], bone, skin, 8)
	for n in 22:
		var spread := (n / 21.0 - 0.5) * 2.0
		var side := sin(spread * 1.45)
		var back := cos(spread * 1.45)
		var low := -0.055 + absf(sin(n * 2.4)) * 0.02 if absf(spread) < 0.75 else 0.02
		_tube([centre + Vector3(side * 0.03, 0.128, -0.02), centre + Vector3(side * 0.088, 0.09, back * 0.09), centre + Vector3(side * 0.104, 0.03, back * 0.112), centre + Vector3(side * 0.09, low, back * 0.1)], [0.018, 0.026, 0.022, 0.003], bone, hair.lightened(0.06 * (n % 3)), 8)
	var cap: Array = []
	var worn: Array = []
	for step: Vector2 in [Vector2(0.062, 0.108), Vector2(0.08, 0.114), Vector2(0.11, 0.1), Vector2(0.138, 0.07), Vector2(0.152, 0.025)]:
		cap.append(_oval(centre + Vector3(0, step.x, 0.004), step.y, step.y * 1.1, 1.0, 40))
		worn.append(Vector3(bone, bone, 0))
	_shell(cap, worn, color)
	_tube([centre + Vector3(-0.08, 0.064, -0.09), centre + Vector3(-0.045, 0.067, -0.135), centre + Vector3(0, 0.068, -0.148), centre + Vector3(0.045, 0.067, -0.135), centre + Vector3(0.08, 0.064, -0.09)], [0.006, 0.012, 0.014, 0.012, 0.006], bone, color.darkened(0.3))
	var lamp := centre + Vector3(0, 0.098, -0.116)
	_tube([lamp + Vector3(0, 0, 0.012), lamp, lamp + Vector3(0, 0, -0.016), lamp + Vector3(0, 0, -0.02)], [0.02, 0.026, 0.024, 0.02], bone, brass, 20)
	_tube([lamp + Vector3(0, 0, -0.02), lamp + Vector3(0, 0, -0.026)], [0.017, 0.008], bone, Color(1.0, 0.96, 0.75), 20)
	_tube([centre + Vector3(-0.112, 0.07, 0), centre + Vector3(-0.085, 0.085, -0.09), centre + Vector3(0, 0.09, -0.124), centre + Vector3(0.085, 0.085, -0.09), centre + Vector3(0.112, 0.07, 0)], [0.007, 0.007, 0.007, 0.007, 0.007], bone, leather, 8)

func _finish() -> void:
	skeleton.reset_bone_poses()
	var fit := skeleton.create_skin_from_rest_transforms()
	for key: String in tools:
		var tool: SurfaceTool = tools[key]
		tool.generate_normals()
		var visual := MeshInstance3D.new()
		visual.mesh = tool.commit()
		if solid:
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color.html(key)
			paint.roughness = 0.75
			paint.rim_enabled = true
			paint.rim = 0.25
			visual.material_override = paint
		else:
			visual.material_override = outline
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skeleton.add_child(visual)
		visual.skin = fit
		visual.skeleton = NodePath("..")
	tools.clear()

func _pose() -> void:
	for bone in joints.size():
		skeleton.set_bone_pose_position(bone, joints[bone].position)
		skeleton.set_bone_pose_rotation(bone, joints[bone].quaternion)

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
		var sole: float = -(legs[i].rotation.x + knees[i].rotation.x) * (0.85 if air == 0.0 else 0.3)
		feet[i].rotation = Vector3(sole, 0, -legs[i].rotation.z)
		var side := -1.0 if i == 0 else 1.0
		var flex := 0.3 if carrying else 0.08 + sin(clock * 1.7 + i) * 0.04
		var roll := -side * 0.25 if carrying else 0.0
		hands[i].rotation = hands[i].rotation.lerp(Vector3(flex, 0, roll), blend)
	_pose()
