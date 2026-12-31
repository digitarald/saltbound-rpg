extends Node3D
## Compiles every shader variant a few at a time behind the loading screen.
## Browsers compile on first draw and block the page while they do, so without
## this a first visit freezes for many seconds and the first sword hit stutters.
const FX = preload("res://scripts/fx.gd")
## Only this layer is drawn, and only it casts shadows, while warming up.
const LAYER := 1 << 19
## Used by enemies and effects that do not exist yet on the title screen.
const LATER := ["statue", "relic", "drape", "fx_surge", "fx_blade", "telegraph", "beacon", "net", "sea_wall", "court_water"]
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
	camera.cull_mask = camera_mask
	sun.shadow_caster_mask = shadow_mask
	sun.layers &= ~LAYER
	# One real frame picks up anything the stand-ins missed.
	await get_tree().process_frame
	await get_tree().process_frame
	progressed.emit(1.0)
	queue_free()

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
	for id: String in LATER:
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/%s.gdshader" % id)
		want.call(material, false)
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
