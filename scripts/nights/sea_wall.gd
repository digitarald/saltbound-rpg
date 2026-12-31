extends MeshInstance3D
## Nine metres of sea standing on end around the harbor mouth.
const Topography = preload("res://content/topography.gd")
const COLUMNS := 150
const ROWS := 26
const CENTRE := Vector2(0, 5)
var strength := 1.0
var rise := 0.0
var sound_gain := 1.0
var _surface: ShaderMaterial
var _glows: Array[OmniLight3D] = []
var _clock := 0.0
var _foot := Curve3D.new()
var _sounding := false

func _ready() -> void:
	name = "SeaWall"
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for r in ROWS + 1:
		for c in COLUMNS + 1:
			var u := float(c) / COLUMNS
			var a := lerpf(-1.32, 1.36, u)
			# It comes in close behind the lighthouse, where the boats were tied.
			var radius := 34.0 - 5.5 * smoothstep(.30, .06, u)
			var out := Vector3(sin(a), 0, cos(a))
			points.append(Vector3(CENTRE.x, 0, CENTRE.y) + out * radius)
			if r == 0: _foot.add_point(points[-1])
			normals.append(out)
			uvs.append(Vector2(u, float(r) / ROWS))
			if r < ROWS and c < COLUMNS:
				var i := r * (COLUMNS + 1) + c
				index.append_array(PackedInt32Array([i, i + 1, i + COLUMNS + 1, i + 1, i + COLUMNS + 2, i + COLUMNS + 1]))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var built := ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	built.custom_aabb = AABB(Vector3(-45, -4, -10), Vector3(90, 20, 60))
	mesh = built
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface = ShaderMaterial.new()
	_surface.shader = load("res://assets/shaders/sea_wall.gdshader")
	_surface.set_shader_parameter("water_detail", load("res://assets/nacre/water_detail.png"))
	material_override = _surface
	# So much lit water throws its own colour back over the quay.
	for at: Vector3 in [Vector3(-13, 6, 27), Vector3(1, 6.5, 31), Vector3(15, 6, 26)]:
		var glow := OmniLight3D.new()
		glow.position = at
		glow.light_color = Color("3fd0c4")
		glow.light_energy = 2.3
		glow.omni_range = 21.0
		glow.omni_attenuation = .9
		glow.light_specular = .25
		_glows.append(glow)
		add_child(glow)

func _process(delta: float) -> void:
	_clock += delta
	for i in _glows.size(): _glows[i].light_energy = (2.1 + .35 * sin(_clock * 1.3 + i * 2.0) + .2 * sin(_clock * 3.1 + i)) * lerpf(1.35, 1.0, strength)
	position.y = Topography.SEA_LEVEL + rise
	_surface.set_shader_parameter("strength", strength)
	var ear := get_viewport().get_camera_3d()
	var gain := sound_gain * smoothstep(.05, .72, scale.y) * lerpf(1.0, .56, strength)
	if not is_visible_in_tree() or is_queued_for_deletion() or not ear or is_zero_approx(gain):
		_stop_sound()
		return
	# Follow the nearest stretch of the curved wall, including when the
	# column moves out past the wreck. The closer she is to losing her
	# grip, the louder it bears down. The last few feet drain to silence.
	var near := _foot.get_closest_point(to_local(ear.global_position))
	near.y = lerpf(2.0, 3.2, strength)
	get_tree().call_group("soundscape", "follow", self, "wall", to_global(near), gain)
	_sounding = true

func _stop_sound() -> void:
	if not _sounding: return
	_sounding = false
	get_tree().call_group("soundscape", "unfollow", self)

func _exit_tree() -> void:
	_stop_sound()
