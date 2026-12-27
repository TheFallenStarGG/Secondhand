extends Node3D

const Art = preload("res://scripts/art.gd")

var outline: ShaderMaterial
var solid := false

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
	for x in [-1.0, 1.0]:
		_block(Vector3(0.2, 0.14, 0.3), Vector3(x * 0.13, 0.07, -0.03), leather)
		_limb(0.095, 0.66, Vector3(x * 0.13, 0.45, 0), suit)
		_limb(0.075, 0.62, Vector3(x * 0.34, 1.05, 0), suit, x * 0.12)
		_ball(0.075, Vector3(x * 0.38, 0.72, 0), leather)
		_ball(0.11, Vector3(x * 0.27, 1.33, 0), leather)
	_block(Vector3(0.46, 0.58, 0.28), Vector3(0, 1.06, 0), suit)
	_block(Vector3(0.48, 0.09, 0.3), Vector3(0, 0.8, 0), leather)
	_block(Vector3(0.1, 0.07, 0.04), Vector3(0, 0.8, -0.15), Color(0.9, 0.75, 0.3))
	_block(Vector3(0.34, 0.4, 0.2), Vector3(0, 1.1, 0.23), leather)
	_ball(0.19, Vector3(0, 1.54, 0), Color(0.85, 0.65, 0.52))
	_ball(0.215, Vector3(0, 1.62, 0.02), color)
	_block(Vector3(0.3, 0.09, 0.08), Vector3(0, 1.55, -0.18), Color(0.1, 0.12, 0.16))
	_ball(0.045, Vector3(0, 1.72, -0.19), Color(1, 0.95, 0.7))

func _add(mesh: Mesh, at: Vector3, color: Color, tilt := 0.0) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	visual.rotation.z = tilt
	if solid:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		visual.material_override = paint
	else:
		visual.material_override = outline
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)

func _block(size: Vector3, at: Vector3, color: Color) -> void:
	_add(Art.rounded(size, 0.07), at, color)

func _limb(radius: float, height: float, at: Vector3, color: Color, tilt := 0.0) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	_add(mesh, at, color, tilt)

func _ball(radius: float, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add(mesh, at, color)
