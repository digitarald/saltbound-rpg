extends Node3D
## Small motion that keeps Nacre inhabited: gulls, butterflies, drifting pollen
## and embers. All presentation; nothing here touches gameplay.
var _gulls: Array[Node3D] = []
var _clock := 0.0

func _ready() -> void:
	name = "Life"
	var mesh := _gull()
	var plumage := ShaderMaterial.new()
	plumage.shader = load("res://assets/shaders/gull.gdshader")
	for i in 11:
		var bird := MeshInstance3D.new()
		bird.mesh = mesh
		bird.material_override = plumage
		bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.set_instance_shader_parameter("phase", i * 1.7)
		bird.scale = Vector3.ONE * (1.0 + .2 * (i % 3))
		add_child(bird)
		_gulls.append(bird)
	_pollen(Vector3(0, 3, -2), Vector3(24, 3, 24), 90)
	_pollen(Vector3(0, 9, -44), Vector3(12, 3, 10), 40, Color("9ff5e4"))

func _process(delta: float) -> void:
	_clock += delta
	for i in _gulls.size():
		var circle := i % 3
		var center: Vector3 = [Vector3(14, 13, 30), Vector3(38, 20, -44), Vector3(-26, 22, 10)][circle]
		var radius := 9.0 + i * 1.9
		var a := _clock * (.20 - .008 * i) + i * 2.4
		var here := center + Vector3(cos(a) * radius, sin(_clock * .4 + i) * 1.7, sin(a) * radius * .8)
		var ahead := center + Vector3(cos(a + .05) * radius, sin(_clock * .4 + .1 + i) * 1.7, sin(a + .05) * radius * .8)
		_gulls[i].position = here
		_gulls[i].look_at(ahead, Vector3.UP + (center - here).normalized() * .45)

static func _gull() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	for side: float in [-1.0, 1.0]:
		var ribs := [[0.0, .10, .13], [.22, .12, .15], [.48, .06, .13], [.72, -.10, .05], [.95, -.30, -.18]]
		for k in 4:
			var a: Array = ribs[k]
			var b: Array = ribs[k + 1]
			var corners := [Vector3(side * a[0], 0, -a[1]), Vector3(side * b[0], 0, -b[1]), Vector3(side * b[0], 0, -b[1] + b[2] + .05), Vector3(side * a[0], 0, -a[1] + a[2] + .09)]
			for c in [0, 1, 2, 0, 2, 3]:
				v.append(corners[c]); n.append(Vector3.UP); u.append(Vector2(absf(corners[c].x), 0))
	for ring_index in 7:
		for s in 6:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var t := (ring_index + c.x) / 7.0
				var r := .065 * sqrt(maxf(sin(PI * minf(t * .92 + .06, 1.0)), 0.0))
				var a := TAU * (s + c.y) / 6.0
				var d := Vector3(cos(a), sin(a) * .85, 0)
				v.append(Vector3(0, .005, -.30 + t * .58) + d * r); n.append(d); u.append(Vector2.ZERO)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = u
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-1.4, -1, -1), Vector3(2.8, 2, 2))
	return mesh

func _pollen(at: Vector3, extents: Vector3, amount: int, color := Color("ffe9b8")) -> void:
	var motes := CPUParticles3D.new()
	motes.position = at
	motes.amount = amount
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = extents
	motes.gravity = Vector3(.05, .015, -.03)
	motes.initial_velocity_min = .05
	motes.initial_velocity_max = .28
	motes.spread = 180.0
	motes.scale_amount_min = .5
	motes.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(.25, Color(color, .75))
	fade.add_point(.75, Color(color, .75))
	fade.set_color(fade.get_point_count() - 1, Color(color, 0.0))
	motes.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * .035
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(.5, .5)
	dot.fill_to = Vector2(.5, 0)
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = g
	material.albedo_texture = dot
	quad.material = material
	motes.mesh = quad
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
