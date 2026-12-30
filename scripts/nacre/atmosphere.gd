extends RefCounted
## One late-afternoon key light, a Cycles-rendered sky and matching sea haze.
const SUN := Vector3(-0.80, 0.45, 0.42)

static func build(parent: Node3D) -> Dictionary:
	var toward := SUN.normalized()
	RenderingServer.global_shader_parameter_set("sun_direction", toward)
	var root := Node3D.new()
	root.name = "Atmosphere"
	parent.add_child(root)
	var sun := DirectionalLight3D.new()
	sun.name = "LateSun"
	sun.basis = Basis.looking_at(-toward)
	sun.light_color = Color(1.0, 0.83, 0.63)
	sun.light_energy = 2.05
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.1
	sun.shadow_blur = 1.3
	sun.shadow_opacity = 0.97
	sun.directional_shadow_max_distance = 78.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.075
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_blend_splits = true
	root.add_child(sun)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/sky.gdshader")
	material.set_shader_parameter("panorama", load("res://assets/nacre/sky.res"))
	material.set_shader_parameter("exposure", 0.80)
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 9.0
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 1.0
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.03
	env.adjustment_contrast = 1.0
	# Materials without the shared haze (characters, effects) use a close match.
	env.fog_enabled = true
	env.fog_light_color = Color(0.60, 0.66, 0.70)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = env
	root.add_child(holder)
	return {"sun": sun, "environment": env}
