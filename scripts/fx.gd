extends Node3D
## Original mesh effects: readable silhouettes, brief lights, bounded lifetimes.
## Combat radii and timings live in the actors; these meshes never deal damage.

const SURGE: Shader = preload("res://assets/shaders/fx_surge.gdshader")
const BLADE: Shader = preload("res://assets/shaders/fx_blade.gdshader")

static func reduced_motion(parent: Node) -> bool:
	var current: Node = parent
	while is_instance_valid(current):
		for property: Dictionary in current.get_property_list():
			if property.get("name", "") == "settings":
				var options: Variant = current.get("settings")
				if options is Dictionary:
					return bool(options.get("reduced_motion", false))
		current = current.get_parent()
	return false

static func _material(color: Color, glow: float = 0.65) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = glow
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	return mat

static func _root(parent: Node3D, at: Vector3) -> Node3D:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var root: Node3D = Node3D.new()
	root.name = "TransientEffect"
	parent.add_child(root)
	root.global_position = at
	return root

static func _mesh(parent: Node3D, geometry: Mesh, mat: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = mat.duplicate()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

static func _cleanup(root: Node3D, seconds: float) -> void:
	var tween: Tween = root.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(root.queue_free)

static func _fade(mesh: MeshInstance3D, seconds: float, delay: float = 0.0) -> void:
	var tween: Tween = mesh.create_tween()
	tween.tween_property(mesh.material_override, "albedo_color:a", 0.0, seconds).set_delay(delay)

static func flash(parent: Node3D, at: Vector3, color: Color, energy: float = 1.0) -> void:
	if reduced_motion(parent):
		return
	var root: Node3D = _root(parent, at)
	if root == null:
		return
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 3.2
	light.shadow_enabled = false
	root.add_child(light)
	var tween: Tween = root.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.16).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(root.queue_free)

static func burst(parent: Node3D, at: Vector3, color: Color, count: int = 16) -> void:
	# One batched emitter per burst instead of a node and tween per spark.
	var root: Node3D = _root(parent, at)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	var sparks := CPUParticles3D.new()
	sparks.amount = maxi(4, count) if quiet else count * 2
	sparks.lifetime = 0.62
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.direction = Vector3.UP
	sparks.spread = 115.0
	sparks.gravity = Vector3(0, -7.5, 0)
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.4 if quiet else 5.4
	sparks.damping_min = 1.0
	sparks.damping_max = 3.0
	sparks.particle_flag_align_y = true
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.25
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = shrink
	var shard := QuadMesh.new()
	shard.size = Vector2(0.026, 0.20)
	shard.material = spark_material(color)
	sparks.mesh = shard
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sparks)
	sparks.emitting = true
	_cleanup(root, 0.8)

static func spark_material(color: Color) -> StandardMaterial3D:
	var glow := _material(Color(color * 1.9, 1.0), 0.0)
	glow.emission_enabled = false
	return glow

static func impact_sparks(parent: Node3D, at: Vector3, color: Color, strength: float = 1.0) -> void:
	burst(parent, at, color, int(8.0 + strength * 5.0))
	var root: Node3D = _root(parent, at)
	if root == null:
		return
	var shock: MeshInstance3D = _mesh(root, _ribbon_arc(0.42, 0.08, 0.0, TAU, 48, 0.0), _material(Color(color, 0.55)))
	# A small impact corona sits in the sword plane, never obscuring an enemy.
	shock.rotation.x = 0.55
	shock.scale = Vector3.ONE * 0.3
	var tween: Tween = root.create_tween().set_parallel(true)
	tween.tween_property(shock, "scale", Vector3.ONE * (1.2 + strength * 0.3), 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(shock.material_override, "albedo_color:a", 0.0, 0.23)
	tween.chain().tween_callback(root.queue_free)
	flash(parent, at, color, 0.75)

static func ring(parent: Node3D, at: Vector3, color: Color, radius: float = 2.0) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 0.065)
	if root == null:
		return
	var instance: MeshInstance3D = _mesh(root, _ribbon_arc(radius, 0.08, 0.0, TAU, 72, 0.0), _material(Color(color, 0.8)))
	instance.scale = Vector3.ONE * 0.15
	var tween: Tween = root.create_tween().set_parallel(true)
	tween.tween_property(instance, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(instance.material_override, "albedo_color:a", 0.0, 0.5)
	tween.chain().tween_callback(root.queue_free)

static func damage_number(parent: Node3D, at: Vector3, amount: int, color: Color = Color("#f0ddaf")) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var label: Label3D = Label3D.new()
	label.text = str(amount)
	label.font = load("res://assets/fonts/ZillaSlab-Regular.ttf")
	label.font_size = 54
	label.outline_size = 10
	label.outline_modulate = Color(0.02, 0.05, 0.07, 0.7)
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.009
	parent.add_child(label)
	label.global_position = at
	var tween: Tween = label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + (0.45 if reduced_motion(parent) else 1.2), 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.15)
	tween.chain().tween_callback(label.queue_free)

static func slash(parent: Node3D, at: Vector3, angle: float, color: Color) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 1.08)
	if root == null:
		return
	root.rotation = Vector3(-0.30, angle, 0.42)
	var wake := MeshInstance3D.new()
	wake.mesh = _wake_arc()
	var material := ShaderMaterial.new()
	material.shader = BLADE
	material.set_shader_parameter("tint", color)
	wake.material_override = material
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wake)
	var tween: Tween = root.create_tween().set_parallel(true)
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("progress", value), 0.12, 1.0, 0.27)
	if not reduced_motion(parent):
		tween.tween_property(root, "scale", Vector3.ONE * 1.10, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(root.queue_free)
	flash(parent, at + Vector3.UP, color, 0.4)

static var _wake_mesh: ArrayMesh
static func _wake_arc() -> ArrayMesh:
	if _wake_mesh != null: return _wake_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		for corner: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(0,1)]:
			var t := float(i + corner.x) / 40.0
			var theta := lerpf(1.45, -1.45, t)
			var r := 2.05 if corner.y == 1 else 0.90
			surface.set_uv(Vector2(t, corner.y))
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(sin(theta) * r, 0.30 * (t - 0.5), -cos(theta) * r))
	_wake_mesh = surface.commit()
	return _wake_mesh

## Four vertices across the width preserve a glowing core and soft outer edges.
static func _ribbon_arc(radius: float, width: float, start: float, end: float, segments: int, rise: float) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		for lane: int in range(3):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(0,1)]:
				var t: float = float(i + corner.x) / segments
				var across: float = float(lane + corner.y) / 3.0
				var theta: float = lerpf(start, end, t)
				var taper: float = 1.0 if absf(end - start) > 6.2 else pow(sin(t * PI), 0.5)
				var r: float = radius + (across - 0.5) * width * taper
				var alpha: float = 0.0 if lane + corner.y == 0 or lane + corner.y == 3 else taper
				surface.set_color(Color(1, 1, 1, alpha))
				surface.set_uv(Vector2(t, across))
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3(sin(theta) * r, rise * (t - 0.5), -cos(theta) * r))
	return surface.commit()

static func footstep(parent: Node3D, at: Vector3, direction: Vector3) -> void:
	if reduced_motion(parent):
		return
	var root: Node3D = _root(parent, at + Vector3.UP * 0.035)
	if root == null:
		return
	var dust: MeshInstance3D = _mesh(root, _ribbon_arc(0.18, 0.11, -1.7, 1.7, 16, 0.0), _material(Color(0.68, 0.74, 0.66, 0.19), 0.0))
	root.rotation.y = atan2(direction.x, direction.z)
	var tween: Tween = root.create_tween().set_parallel(true)
	tween.tween_property(dust, "scale", Vector3(2.1, 1, 1.6), 0.4)
	tween.tween_property(dust, "position:y", 0.12, 0.4)
	tween.tween_property(dust.material_override, "albedo_color:a", 0.0, 0.4)
	tween.chain().tween_callback(root.queue_free)

static func dodge_streak(parent: Node3D, at: Vector3, direction: Vector3, color: Color) -> void:
	if reduced_motion(parent):
		return
	var root: Node3D = _root(parent, at + Vector3.UP * 0.1)
	if root == null:
		return
	root.rotation.y = atan2(-direction.x, -direction.z)
	for side: float in [-1.0, 1.0]:
		var streak: MeshInstance3D = _mesh(root, _ribbon_arc(0.38, 0.05, -0.65, 0.65, 16, 0.0), _material(Color(color, 0.28), 0.25))
		streak.position.x = side * 0.30
		streak.scale = Vector3(0.7, 1.0, 2.8)
		_fade(streak, 0.28)
	_cleanup(root, 0.3)

static func gift(parent: Node3D, at: Vector3, affinity: int, radius: float) -> void:
	match affinity:
		1: _surge(parent, at, radius, 1, 1.7, Color("#ffb35c"), 1.6)
		2: _surge(parent, at, radius, 2, 2.1, Color("#b59bff"), 1.0)
		_: _surge(parent, at, radius, 0, 1.5, Color("#8ff5e6"), 1.2)

static var _surge_mesh: ArrayMesh
static func _surge_wall() -> ArrayMesh:
	if _surge_mesh != null: return _surge_mesh
	const AROUND := 128
	const UP := 10
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for j in UP + 1:
		for i in AROUND + 1:
			var a := TAU * i / AROUND
			vertices.append(Vector3(sin(a), float(j) / UP, cos(a)))
			normals.append(Vector3(sin(a), 0, cos(a)))
			uvs.append(Vector2(float(i) / AROUND, float(j) / UP))
	for j in UP:
		for i in AROUND:
			var q := j * (AROUND + 1) + i
			indices.append_array([q, q + 1, q + AROUND + 1, q + 1, q + AROUND + 2, q + AROUND + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_surge_mesh = ArrayMesh.new()
	_surge_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _surge_mesh

## One breaking front per gift. Its final radius is the ability's real reach.
static func _surge(parent: Node3D, at: Vector3, radius: float, element: int, height: float, color: Color, energy: float) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 0.04)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	for layer in (1 if quiet else 2):
		var wall := MeshInstance3D.new()
		wall.mesh = _surge_wall()
		wall.custom_aabb = AABB(Vector3(-radius, -1, -radius) * 1.2, Vector3(radius * 2.4, height * 2.0 + 1.0, radius * 2.4))
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.rotation.y = layer * 2.0
		var material := ShaderMaterial.new()
		material.shader = SURGE
		material.set_shader_parameter("element", element)
		material.set_shader_parameter("radius", radius * (1.0 if layer == 0 else 0.68))
		material.set_shader_parameter("height", height * (0.5 if quiet else 1.0) * (1.0 if layer == 0 else 0.6))
		wall.material_override = material
		root.add_child(wall)
		root.create_tween().tween_method(func(value: float) -> void: material.set_shader_parameter("progress", value), 0.0, 1.0, 0.78 + layer * 0.10)
	ring(parent, at, color, radius)
	burst(parent, at + Vector3.UP * 0.6, color, 22)
	flash(parent, at + Vector3.UP, color, energy)
	_cleanup(root, 0.95)
