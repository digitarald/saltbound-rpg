extends Node3D
## Original mesh effects: readable silhouettes, brief lights, bounded lifetimes.
## Combat radii and timings live in the actors; these meshes never deal damage.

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
	var root: Node3D = _root(parent, at)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	var particles: int = maxi(3, count / 2) if quiet else count
	var mat: StandardMaterial3D = _material(color, 0.8)
	for i: int in range(particles):
		var needle: SphereMesh = SphereMesh.new()
		needle.radius = 0.018 + float(i % 3) * 0.009
		needle.height = needle.radius * (7.0 if i % 3 != 0 else 2.0)
		needle.radial_segments = 6
		needle.rings = 3
		var mote: MeshInstance3D = _mesh(root, needle, mat)
		var angle: float = float(i) * 2.3999632
		var direction: Vector3 = Vector3(cos(angle), 0.25 + float(i % 5) * 0.19, sin(angle)).normalized()
		var destination: Vector3 = direction * (0.65 + float(i % 4) * 0.31) * (0.55 if quiet else 1.0)
		mote.quaternion = Quaternion(Vector3.UP, direction)
		var duration: float = 0.28 + float(i % 4) * 0.06
		var tween: Tween = root.create_tween().set_parallel(true)
		tween.tween_property(mote, "position", destination, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tween.tween_property(mote, "scale", Vector3(0.05, 0.15, 0.05), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(mote.material_override, "albedo_color:a", 0.0, duration * 0.7).set_delay(duration * 0.3)
	_cleanup(root, 0.65)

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
	label.font_size = 44
	label.outline_size = 8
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
	var root: Node3D = _root(parent, at + Vector3.UP * 0.96)
	if root == null:
		return
	root.rotation = Vector3(-0.13, angle, 0.08)
	var quiet: bool = reduced_motion(parent)
	var blade: MeshInstance3D = _mesh(root, _ribbon_arc(1.80, 0.15, -1.08, 1.1, 48, 0.20), _material(Color(color, 0.85), 0.85))
	var edge: MeshInstance3D = _mesh(root, _ribbon_arc(1.87, 0.024, -1.05, 1.11, 48, 0.20), _material(Color("#fff2d9"), 1.15))
	var echo: MeshInstance3D = _mesh(root, _ribbon_arc(1.66, 0.23, -1.25, 0.95, 48, 0.20), _material(Color(color, 0.19), 0.4))
	echo.position.y = -0.045
	for piece: MeshInstance3D in [blade, edge, echo]:
		_fade(piece, 0.19, 0.02)
	var tween: Tween = root.create_tween().set_parallel(true)
	tween.tween_property(root, "rotation:y", angle + (0.18 if quiet else 0.58), 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3(1.13, 0.7, 1.13), 0.23)
	tween.chain().tween_callback(root.queue_free)
	flash(parent, at + Vector3.UP, color, 0.4)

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
		1: _ember(parent, at, radius)
		2: _veil(parent, at, radius)
		_: _tide(parent, at, radius)

static func _tide(parent: Node3D, at: Vector3, radius: float) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 0.08)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	# A low, curling wall of water with a separate ivory foam crest.
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(96):
		for j: int in range(4):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(0,1)]:
				var t: float = float(i + corner.x) / 96.0
				var v: float = float(j + corner.y) / 4.0
				var a: float = t * TAU
				var r: float = radius - sin(v * PI * 0.75) * 0.34
				var y: float = v * (0.55 + 0.1 * sin(a * 8.0)) * (0.55 if quiet else 1.0)
				surface.set_normal(Vector3(sin(a), 0.5, cos(a)).normalized())
				surface.set_color(Color(0.34 + v * 0.5, 0.84 + v * 0.15, 0.82 + v * 0.16, sin(v * PI) * 0.30))
				surface.add_vertex(Vector3(sin(a) * r, y, cos(a) * r))
	var wave: MeshInstance3D = _mesh(root, surface.commit(), _material(Color.WHITE, 0.35))
	var crest: MeshInstance3D = _mesh(root, _ribbon_arc(radius - 0.28, 0.10, 0, TAU, 96, 0), _material(Color(0.75, 1, 0.95, 0.65), 0.45))
	crest.position.y = 0.48 if not quiet else 0.24
	root.scale = Vector3(0.12, 0.5, 0.12)
	var tween: Tween = root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE, 0.54).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_fade(wave, 0.35, 0.24)
	_fade(crest, 0.35, 0.24)
	ring(parent, at, Color("#71e4d8"), radius)
	burst(parent, at + Vector3.UP * 0.6, Color("#bbfff2"), 16)
	_cleanup(root, 0.65)
	flash(parent, at + Vector3.UP, Color("#77f2df"), 1.2)

static func _ember(parent: Node3D, at: Vector3, radius: float) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 0.06)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	# Broken radial flames communicate the same circular area as the ability.
	for i: int in range(12):
		var a: float = float(i) * TAU / 12.0
		var flame: MeshInstance3D = _mesh(root, _ribbon_arc(radius - 0.4, 0.75, a, a + 0.32, 12, 0.6), _material(Color(1, 0.40 + float(i % 3) * 0.13, 0.16, 0.55), 0.65))
		flame.rotation.x = sin(a) * 0.08
		var tween: Tween = root.create_tween().set_parallel(true)
		tween.tween_property(flame, "position:y", (0.4 if quiet else 1.0) + float(i % 3) * 0.18, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(flame.material_override, "albedo_color:a", 0.0, 0.45).set_delay(0.05)
	root.scale = Vector3(0.16, 0.4, 0.16)
	var expansion: Tween = root.create_tween()
	expansion.tween_property(root, "scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	ring(parent, at, Color("#efaf63"), radius)
	burst(parent, at + Vector3.UP * 0.75, Color("#ffd69a"), 23)
	flash(parent, at + Vector3.UP, Color("#ff9a50"), 1.3)
	_cleanup(root, 0.65)

static func _veil(parent: Node3D, at: Vector3, radius: float) -> void:
	var root: Node3D = _root(parent, at + Vector3.UP * 0.1)
	if root == null:
		return
	var quiet: bool = reduced_motion(parent)
	for i: int in range(3):
		var wisp: MeshInstance3D = _mesh(root, _ribbon_arc(radius * (0.65 + float(i) * 0.12), 0.15, float(i) * 2.1, float(i) * 2.1 + 3.7, 56, 1.3), _material(Color(0.73, 0.63, 1.0, 0.35), 0.55))
		wisp.position.y = 0.8 + float(i) * 0.16
		var tween: Tween = root.create_tween().set_parallel(true)
		tween.tween_property(wisp, "rotation:y", 0.25 if quiet else 0.95, 0.72)
		tween.tween_property(wisp, "position:y", wisp.position.y + 0.6, 0.72)
		tween.tween_property(wisp.material_override, "albedo_color:a", 0.0, 0.72)
	var star_mat: StandardMaterial3D = _material(Color("#e5d9ff"), 0.8)
	for i: int in range(12 if quiet else 24):
		var star_root: Node3D = Node3D.new()
		root.add_child(star_root)
		var a: float = float(i) * 2.3999632
		var r: float = sqrt(float(i) / 24.0) * radius * 0.8
		star_root.position = Vector3(cos(a) * r, 0.35 + float(i % 5) * 0.29, sin(a) * r)
		for axis: int in range(2):
			var shape: SphereMesh = SphereMesh.new()
			shape.radius = 0.017
			shape.height = 0.14
			shape.radial_segments = 4
			shape.rings = 2
			var star: MeshInstance3D = _mesh(star_root, shape, star_mat)
			star.rotation.z = float(axis) * PI * 0.5
			_fade(star, 0.55, 0.1)
		var drift: Tween = root.create_tween().set_parallel(true)
		drift.tween_property(star_root, "position:y", star_root.position.y + 0.7, 0.75)
		drift.tween_property(star_root, "scale", Vector3.ZERO, 0.6).set_delay(0.1)
	ring(parent, at, Color("#c1a4ed"), radius)
	flash(parent, at + Vector3.UP, Color("#b3a2ef"), 0.8)
	_cleanup(root, 0.9)
