extends RefCounted

static var cache := {}

static func _noise(type: String, normal: bool) -> NoiseTexture2D:
	var key := type + str(normal)
	if not cache.has(key):
		var noise := FastNoiseLite.new()
		noise.seed = type.hash()
		noise.fractal_octaves = 5
		noise.frequency = {"wood": 0.02, "stone": 0.015, "metal": 0.08, "plaster": 0.03, "brick": 0.03}[type]
		var texture := NoiseTexture2D.new()
		texture.seamless = true
		texture.noise = noise
		texture.as_normal_map = normal
		texture.bump_strength = 6.0
		if not normal:
			var ramp := Gradient.new()
			ramp.set_color(0, Color(0.55, 0.55, 0.55))
			ramp.set_color(1, Color.WHITE)
			texture.color_ramp = ramp
		cache[key] = texture
	return cache[key]

static func material(color: Color, type := "plaster") -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.uv1_triplanar = true
	result.uv1_scale = Vector3.ONE * 0.5
	var path := "res://textures/" + type
	if ResourceLoader.exists(path + "_color.jpg"):
		result.albedo_color = color.lerp(Color.WHITE, 0.45)
		result.albedo_texture = load(path + "_color.jpg")
		result.normal_enabled = true
		result.normal_texture = load(path + "_normal.jpg")
		result.roughness_texture = load(path + "_rough.jpg")
		result.metallic = 0.8 if type == "metal" else 0.0
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return result
	result.albedo_color = color.lightened(0.1)
	result.albedo_texture = _noise(type, false)
	result.normal_enabled = true
	result.normal_texture = _noise(type, true)
	result.uv1_scale = Vector3(0.25, 2.5, 2.5) if type == "wood" else Vector3.ONE * 0.5
	result.roughness = 0.35 if type == "metal" else 0.85
	result.metallic = 0.7 if type == "metal" else 0.0
	return result

static func rounded(size: Vector3, bevel := 0.06) -> ArrayMesh:
	var half := size / 2.0
	var radius: float = min(bevel, min(half.x, min(half.y, half.z)) * 0.5)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for way in [-1.0, 1.0]:
			var us := _steps(half[u], radius)
			var vs := _steps(half[v], radius)
			for i in us.size() - 1:
				for j in vs.size() - 1:
					var order := [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]] if way > 0 else [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]
					for corner in order:
						var point := Vector3.ZERO
						point[axis] = way * half[axis]
						point[u] = us[i + corner[0]]
						point[v] = vs[j + corner[1]]
						var limit := half - Vector3.ONE * radius
						var inner := point.clamp(-limit, limit)
						var normal := (point - inner).normalized()
						surface.set_normal(normal)
						surface.add_vertex(inner + normal * radius)
	return surface.commit()

static func _steps(half: float, radius: float) -> Array:
	return [-half, -half + radius * 0.4, -half + radius, half - radius, half - radius * 0.4, half]

static func rock(size: Vector3) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 64
	sphere.rings = 40
	var data := sphere.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.frequency = 2.2
	noise.fractal_octaves = 4
	for i in points.size():
		var p := points[i] * 2.0
		var boxy := Vector3(sign(p.x) * pow(abs(p.x), 0.6), sign(p.y) * pow(abs(p.y), 0.6), sign(p.z) * pow(abs(p.z), 0.6))
		points[i] = boxy * size * 0.5 * (0.93 + noise.get_noise_3dv(p) * 0.14)
	data[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var surface := SurfaceTool.new()
	surface.create_from(mesh, 0)
	surface.generate_normals()
	return surface.commit()
