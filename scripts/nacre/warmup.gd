extends Node3D
## Compiles every shader variant a few at a time behind the loading screen.
## Browsers compile on first draw and block the page while they do, so without
## this a first visit freezes for many seconds and the first sword hit stutters.
const FX = preload("res://scripts/fx.gd")
const Enemy = preload("res://scripts/enemy.gd")
const LowRoad = preload("res://scripts/nights/low_road.gd")
## Only this layer is drawn, and only it casts shadows, while warming up.
const LAYER := 1 << 19
# Retain warmed shaders after the stand-ins leave the scene. Otherwise
# the first real instance may recompile them over the start of a line.
const RELIC := preload("res://assets/shaders/relic.gdshader")
const LATER := [
	preload("res://assets/shaders/statue.gdshader"), RELIC, preload("res://assets/shaders/drape.gdshader"),
	preload("res://assets/shaders/fx_surge.gdshader"), preload("res://assets/shaders/fx_blade.gdshader"),
	preload("res://assets/shaders/telegraph.gdshader"), preload("res://assets/shaders/beacon.gdshader"),
	preload("res://assets/shaders/net.gdshader"), preload("res://assets/shaders/sea_wall.gdshader"),
	preload("res://assets/shaders/court_water.gdshader"),
]
signal progressed(fraction: float)

func run(game: Node3D, camera: Camera3D, sun: DirectionalLight3D) -> void:
	var jobs := _collect(game)
	var camera_mask := camera.cull_mask
	var shadow_mask := sun.shadow_caster_mask
	camera.cull_mask = LAYER
	sun.shadow_caster_mask = LAYER
	# The camera's mask hides lights too, not only meshes.
	sun.layers |= LAYER
	# Lit by a lamp and out of its reach are separate variants of each shader.
	var lamp := OmniLight3D.new()
	lamp.omni_range = .5
	lamp.light_energy = .1
	lamp.layers = LAYER
	add_child(lamp)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * .08
	for i in jobs.size():
		global_transform = camera.global_transform.translated_local(Vector3(0, 0, -3))
		lamp.position = Vector3(-.7, 0, 0)
		var shown: Array[Node] = []
		for x: float in [-.7, .7]:
			var proxy := _proxy(jobs[i], box)
			proxy.layers = LAYER
			proxy.position.x = x
			add_child(proxy)
			shown.append(proxy)
		await get_tree().process_frame
		await get_tree().process_frame
		for node in shown: node.queue_free()
		progressed.emit(.95 * (i + 1) / jobs.size())
	# A box misses the skinned and lit variants in Thessa's first portrait.
	# Draw those once on the isolated layer, before the audio mixer starts.
	var portrait := _guardian(camera)
	await get_tree().process_frame
	await get_tree().process_frame
	portrait.queue_free()
	camera.cull_mask = camera_mask
	sun.shadow_caster_mask = shadow_mask
	sun.layers &= ~LAYER
	# One real frame picks up anything the stand-ins missed.
	await get_tree().process_frame
	await get_tree().process_frame
	progressed.emit(1.0)
	queue_free()

func _guardian(camera: Camera3D) -> Enemy:
	var statue := Enemy.new()
	statue.configure("guardian", Vector3.ZERO)
	statue.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(statue)
	statue.remove_from_group("enemies")
	statue.collision_layer = 0
	statue.collision_mask = 0
	statue.lie_dormant()
	statue.global_position = camera.to_global(Vector3(0, 0, -7)) - Vector3.UP * 2.0
	for part: VisualInstance3D in statue.find_children("*", "VisualInstance3D", true, false):
		part.layers = LAYER
	return statue

func _collect(game: Node) -> Array:
	var seen: Dictionary = {}
	var jobs: Array = []
	var want := func(material: Material, batched: bool) -> void:
		if material == null: return
		var key := "%s:%s" % [_shader_key(material), batched]
		if seen.has(key): return
		seen[key] = true
		jobs.append([material, batched])
	for node: Node in game.find_children("*", "GeometryInstance3D", true, false):
		var batched := node is MultiMeshInstance3D or node is CPUParticles3D
		var mesh: Mesh = null
		if node is MeshInstance3D or node is CPUParticles3D: mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh: mesh = node.multimesh.mesh
		if node.material_override: want.call(node.material_override, batched); continue
		if mesh == null: continue
		for s in mesh.get_surface_count():
			var material: Material = node.get_active_material(s) if node is MeshInstance3D else null
			want.call(material if material else mesh.surface_get_material(s), batched)
	for shader: Shader in LATER:
		var material := ShaderMaterial.new()
		material.shader = shader
		want.call(material, false)
		# The court uses the same bronze on hundreds of instanced links.
		if shader == RELIC: want.call(material, true)
	want.call(LowRoad.mist_material(), false)
	want.call(FX._material(Color.WHITE), false)
	want.call(FX.spark_material(Color.WHITE), true)
	return jobs

## Built-in materials generate one shader per combination of these switches.
func _shader_key(material: Material) -> String:
	if material is ShaderMaterial: return str(material.shader.get_instance_id())
	var m := material as BaseMaterial3D
	if m == null: return str(material.get_instance_id())
	return str([m.transparency, m.shading_mode, m.cull_mode, m.blend_mode, m.billboard_mode, m.no_depth_test, m.emission_enabled, m.normal_enabled, m.rim_enabled, m.clearcoat_enabled, m.backlight_enabled, m.vertex_color_use_as_albedo, m.uv1_triplanar, m.proximity_fade_enabled, m.distance_fade_mode, m.texture_filter, m.particles_anim_h_frames])

func _proxy(job: Array, mesh: Mesh) -> GeometryInstance3D:
	if not job[1]:
		var plain := MeshInstance3D.new()
		plain.mesh = mesh
		plain.material_override = job[0]
		return plain
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = 1
	batch.set_instance_transform(0, Transform3D.IDENTITY)
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = job[0]
	return node
