extends RefCounted
## Shared art direction: warm coastal sun, blue sky fill and sea haze.
## Godot 4.7 Compatibility supports the simplified SSAO and glow used here.

static func build(parent: Node3D) -> void:
	var atmosphere := Node3D.new()
	atmosphere.name = "CoastalAtmosphere"
	parent.add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.name = "LateAfternoonSun"
	sun.rotation_degrees = Vector3(-24.0, -58.0, 0.0)
	sun.light_color = Color("ffe9cc")
	sun.light_energy = 0.68
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.55
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.27
	sun.directional_shadow_split_3 = 0.56
	sun.directional_shadow_blend_splits = true
	atmosphere.add_child(sun)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://assets/world_sky.gdshader")
	sky_material.set_shader_parameter("sun_direction", sun.basis.z.normalized())
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_512
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 0.96
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.48
	environment.ambient_light_sky_contribution = 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.94
	environment.tonemap_white = 5.0
	# Contact shading gives roots, feet, roof overlaps and wall recesses depth.
	# Compatibility supports these two AO controls from Godot 4.6 onward.
	environment.ssao_enabled = true
	environment.ssao_radius = 0.75
	environment.ssao_intensity = 1.18
	environment.glow_enabled = true
	environment.glow_intensity = 0.20
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.12
	environment.glow_hdr_scale = 1.3
	# The near world stays crisp; haze softens distant island silhouettes.
	environment.fog_enabled = true
	environment.fog_light_color = Color("91a9b7")
	environment.fog_light_energy = 0.78
	environment.fog_density = 0.0025
	environment.fog_aerial_perspective = 0.55
	environment.fog_sky_affect = 0.12
	environment.fog_sun_scatter = 0.12
	var world_environment := WorldEnvironment.new()
	world_environment.name = "CoastalEnvironment"
	world_environment.environment = environment
	atmosphere.add_child(world_environment)
	# A low opposing fill keeps dark hair and cloth readable. The sun, rather
	# than omnidirectional ambient, establishes the shapes of objects.
	var sea_fill := DirectionalLight3D.new()
	sea_fill.name = "SeaBounce"
	sea_fill.light_color = Color("b3d2e2")
	sea_fill.light_energy = 0.09
	sea_fill.rotation_degrees = Vector3(-35.0, 125.0, 0.0)
	sea_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	atmosphere.add_child(sea_fill)
	_build_distant_coast(atmosphere)

static func _build_distant_coast(parent: Node3D) -> void:
	# Sculpted smooth landforms replace the collection of low-sided orbs.
	# Distinct ridge profiles and layered colors imply an Aegean archipelago.
	var islands := [
		[Vector3(-142, -3, -225), Vector2(78, 35), 24.0, 17, "607f93"],
		[Vector3(114, -3, -263), Vector2(92, 43), 28.0, 39, "71859f"],
		[Vector3(-24, -4, -315), Vector2(96, 42), 32.0, 55, "8293aa"],
		[Vector3(270, -3, -96), Vector2(72, 39), 24.0, 87, "648296"],
		[Vector3(-285, -4, -38), Vector2(62, 48), 20.0, 105, "72899f"],
		[Vector3(215, -4, 204), Vector2(70, 34), 16.0, 123, "8092a9"],
		[Vector3(-207, -4, 245), Vector2(76, 39), 24.0, 141, "7b8ca5"]
	]
	for index in islands.size():
		var island: Array = islands[index]
		var shape := MeshInstance3D.new()
		shape.name = "DistantIsland%02d" % index
		shape.mesh = _island_mesh(island[1], island[2], island[3])
		shape.position = island[0]
		shape.rotation.y = float(island[3]) * 0.17
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		# Far silhouettes already include their atmospheric color. Relighting
		# and fogging them a second time turns the ridges into bright chalk.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.disable_fog = true
		material.albedo_color = Color(island[4])
		material.roughness = 1.0
		material.vertex_color_use_as_albedo = true
		shape.material_override = material
		parent.add_child(shape)

static func _island_mesh(size: Vector2, height: float, seed_value: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.025
	noise.fractal_octaves = 4
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	var rings := 28
	var sectors := 112
	for ring_index in rings:
		for sector in sectors:
			var r0 := float(ring_index) / float(rings)
			var r1 := float(ring_index + 1) / float(rings)
			var a0 := float(sector) / float(sectors) * TAU
			var a1 := float(sector + 1) / float(sectors) * TAU
			var p0 := _island_point(r0, a0, size, height, noise)
			var p1 := _island_point(r1, a0, size, height, noise)
			var p2 := _island_point(r1, a1, size, height, noise)
			var p3 := _island_point(r0, a1, size, height, noise)
			for point in [p0, p1, p2, p0, p2, p3]:
				var band := clampf(point.y / height, 0.0, 1.0)
				var tint := lerpf(0.88, 1.0, band)
				surface.set_color(Color(tint, tint, tint))
				surface.set_uv(Vector2(point.x, point.z) * 0.01)
				surface.add_vertex(point)
	surface.index()
	surface.generate_normals()
	return surface.commit()

static func _island_point(radius: float, angle: float, size: Vector2, height: float, noise: FastNoiseLite) -> Vector3:
	var coast := 1.0 + sin(angle * 3.0 + 0.7) * 0.075 + sin(angle * 7.0) * 0.028
	var x := cos(angle) * size.x * radius * coast
	var z := sin(angle) * size.y * radius * coast
	var envelope := pow(maxf(0.0, 1.0 - radius * radius), 1.18)
	var relief := 0.71 + noise.get_noise_2d(x, z) * 0.42 + sin(x * 0.041 + z * 0.023) * 0.19
	return Vector3(x, maxf(0.0, envelope * height * relief), z)
