extends RefCounted
## Conversation accents layered on the authored unarmed idle. The director turns
## Ione toward the listener. Rig-space +Z is therefore the intended eyeline.
const REACH_DURATION := 2.35

var _rig: Skeleton3D
var _head: int
var _neck: int
var _spine: int
var _interact: Animation
var _reach_tracks: Dictionary = {}
var _face: MeshInstance3D
var _rest_mesh: Mesh
var _teeth: BoneAttachment3D
var _target := false
var _scene := ""
var _time := 0.0
var _blend := 0.0
var _level := 0.0
var _jaw := 0.0
var _energy := 0.0
var _accent_age := 3.0
var _quiet := 1.0
var _pose := Vector3.ZERO
var _warmth := 0.0
var _reach_age := REACH_DURATION
var _reach_weight := 0.0
var _reach_at := INF
var _reach_strength := 0.0
var _focus := Vector2.ZERO
var _brow := 0.0

func _init(rig: Skeleton3D, interaction: Animation, body: int) -> void:
	_rig = rig
	_head = rig.find_bone("Head")
	_neck = rig.find_bone("neck_01")
	_spine = rig.find_bone("spine_03")
	_interact = interaction
	var clavicle := rig.find_bone("clavicle_l")
	for track in interaction.get_track_count():
		if interaction.track_get_type(track) != Animation.TYPE_ROTATION_3D: continue
		var bone := rig.find_bone(interaction.track_get_path(track).get_subname(0))
		var ancestor := bone
		while ancestor >= 0 and ancestor != clavicle:
			ancestor = rig.get_bone_parent(ancestor)
		if ancestor == clavicle: _reach_tracks[bone] = track
	_face = rig.get_node("FaceAndNeck")
	_rest_mesh = _face.mesh
	_shape_face(body)
	_fit_teeth(body)

func cue(active: bool, speaking: bool, intensity: float, scene_id: String) -> void:
	if active and (not _target or scene_id != _scene):
		_scene = scene_id
		_time = 0.0
		# A small offer of the hand to indicate the path or pass the lantern.
		match scene_id:
			"keeper_guidance":
				_reach_at = 1.0
				_reach_strength = .75
			"companion":
				_reach_at = 2.8
				_reach_strength = .93
			"keeper_bargain":
				_reach_at = 4.2
				_reach_strength = .48
			_: _reach_at = INF
	_target = active
	_level = clampf(intensity, 0.0, 1.0) if active and speaking else 0.0

func advance(delta: float) -> void:
	if delta <= 0.0 or (not _target and _blend == 0.0): return
	# The director can accrue several seconds of idle time while off screen.
	var dt := minf(delta, .1)
	_time += dt
	_blend = move_toward(_blend, 1.0 if _target else 0.0, dt * 2.6)
	var weight := smoothstep(0.0, 1.0, _blend)
	_jaw = lerpf(_jaw, smoothstep(.04, .96, _level), 1.0-exp(-dt*(32.0 if _level > _jaw else 19.0)))
	_energy = lerpf(_energy, _level, 1.0-exp(-dt*4.0))
	_accent_age += dt
	# A thought can start a nod. Individual syllables only move the jaw.
	if _level > .36:
		if _quiet > .19 and _accent_age > 1.35: _accent_age = 0.0
		_quiet = 0.0
	elif _level < .14:
		_quiet += dt
	var accent := _beat(_accent_age, 0, .16, .48) - .27*_beat(_accent_age,.16,.42,.76)
	var close := _scene in ["companion","farewell"]
	var heavy := _scene in ["keeper_bargain","keeper_truth"]
	_warmth = lerpf(_warmth, .48 if close else 0.0 if heavy else .12, 1.0-exp(-dt*3.2))
	_brow = (.0012*accent + .0006*_energy + (.0007 if close else -.0007 if heavy else .0)) * weight
	_face.set_blend_shape_value(0, _jaw * (1.0 - _warmth) * weight)
	_face.set_blend_shape_value(1, _warmth * weight)
	_teeth.visible = weight > 0.0

	# Break eye contact briefly on a difficult admission. A small glance leads
	# the head and returns to the listener before the shoulders catch up.
	var look := 0.0
	if heavy: look = _beat(_time, .48, 1.30, 2.65)
	elif close: look = _beat(_time, 1.65, 2.3, 3.5)
	elif _scene == "keeper_guidance": look = _beat(_time, .90, 1.65, 2.8)
	var sideways := -1.0 if heavy else 1.0
	var glance := Vector2(.11 * sideways, -.12 if heavy or close else 0.0) * look
	_focus = _focus.lerp(glance, 1.0-exp(-dt*24.0))
	var lean := .023 if close else -.014 if heavy else 0.0
	var aim := Vector3(sideways*.115*look, .054-.047*accent-(.098*look if close or heavy else 0.0),
		(.056 if close else -.022 if heavy else .012) + .016*accent)
	_pose = _pose.lerp(aim, 1.0-exp(-dt*10.0))

	_turn(_spine, Quaternion(Vector3.RIGHT, (lean+.019*_energy)*weight))
	var head_turn := _rig.get_bone_global_pose(_head).basis * _rig.get_bone_global_rest(_head).basis.inverse()
	var face := head_turn.z.normalized()
	var direction := Vector3(_pose.x, _pose.y, 1.0).normalized()
	var correction := Quaternion(face, direction)
	# Preserve a little of the breathing and weight shifts from Idle_Loop.
	_turn(_neck, Quaternion.IDENTITY.slerp(correction, .36*weight))
	_turn(_head, Quaternion(direction, _pose.z*weight) * Quaternion.IDENTITY.slerp(correction, .53*weight))

	_gesture(dt, weight)

func _gesture(dt: float, weight: float) -> void:
	if weight <= 0.0:
		# A dismissed offer must not finish when its owner is approached again.
		_reach_age = REACH_DURATION
		return
	_reach_age += dt
	if _target and _time >= _reach_at and _reach_age >= REACH_DURATION:
		_reach_age = 0.0
		_reach_weight = _reach_strength
		_reach_at = INF
	# Only borrow the left clavicle, arm and fingers from the authored Interact.
	# Torso, feet and the character's action state remain on the original clip.
	var phase := _reach_age / REACH_DURATION
	if phase < 1.0:
		var amount := _reach_weight * weight * smoothstep(0.0, .18, phase) * (1.0-smoothstep(.73, 1.0, phase))
		for bone: int in _reach_tracks:
			var rotation := _interact.rotation_track_interpolate(_reach_tracks[bone], phase*_interact.length)
			_rig.set_bone_pose_rotation(bone, _rig.get_bone_pose_rotation(bone).slerp(rotation, amount))

func brow_lift() -> float:
	return _brow

func gaze(idle: Vector2) -> Vector2:
	return idle.lerp(_focus + idle*.29, smoothstep(0.0, 1.0, _blend))

func reset_face() -> void:
	_teeth.free()
	var material := _face.get_active_material(0)
	_face.mesh = _rest_mesh
	_face.set_surface_override_material(0, material)

func _turn(bone: int, change: Quaternion) -> void:
	var parent := _rig.get_bone_parent(bone)
	var basis := _rig.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	var rotation := basis.inverse() * change * basis * _rig.get_bone_pose_rotation(bone)
	_rig.set_bone_pose_rotation(bone, rotation.normalized())

static func _beat(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0-smoothstep(peak, end, t))

func _shape_face(body: int) -> void:
	# The forge keeps the sculpted lip rims, recessed mouth and chin but has
	# no jaw bone. Build two small expression targets on this instance only.
	var arrays := _face.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var speech := points.duplicate()
	var smile := points.duplicate()
	for i in points.size():
		var p := points[i]
		# Midpoint between upper and lower lip rims on each rest mesh, in metres.
		var x := absf(p.x)
		var y := p.y - (1.5847 if body == 1 else 1.6222 + .0017*smoothstep(0.0,.017,x))
		if y < -.080 or y > .028 or p.z < .015 or x > .070: continue
		var front := smoothstep(.015,.068,p.z)
		var jaw_width := lerpf(.033, .067, smoothstep(.0,.034,-y))
		var lower := (1.0-smoothstep(-.0011,.0011,y)) * (1.0-smoothstep(.002,jaw_width,x))
		# Part the lips from both sides. Only the lower jaw moves back.
		var upper := smoothstep(-.0008,.0012,y) * (1.0-smoothstep(.003,.016,y)) * (1.0-smoothstep(.002,.022,x))
		speech[i] += (Vector3(0,-.0043,-.0013)*lower + Vector3.UP*.0022*upper)*front
		var corner := smoothstep(.0,.022,x)*(1.0-smoothstep(.022,.050,x))*(1.0-smoothstep(.0,.024,absf(y)))
		smile[i] += Vector3(signf(p.x)*.003, .0045, -.0015) * corner*front
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Speech")
	mesh.add_blend_shape("Smile")
	var shapes: Array[Array] = []
	for vertices: PackedVector3Array in [speech, smile]:
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = vertices
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	var material := _face.get_active_material(0)
	_face.mesh = mesh
	_face.set_surface_override_material(0, material)

func _fit_teeth(body: int) -> void:
	# A narrow arch tucked behind the upper lip. The skull holds it still
	# while the upper lip lifts off the edge of the incisors during speech.
	_teeth = BoneAttachment3D.new()
	_teeth.bone_name = "Head"
	_rig.add_child(_teeth)
	var arch := MeshInstance3D.new()
	arch.name = "UpperTeeth"
	arch.transform = _rig.get_bone_global_rest(_head).affine_inverse()
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_teeth.add_child(arch)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 41:
		var x := (i-20)*.001
		var side := x*x/.0004
		var bevel := pow(cos(PI*x/.008), 8)
		var y := (1.5859 if body == 1 else 1.6236) + (.0007 if body == 1 else .0012)*smoothstep(.0,.009,absf(x))
		var z := (.082 if body == 1 else .084) - .010*side - .00045*bevel
		var shade := (1.0-.72*side)*(1.0-.17*bevel)
		for row in 2:
			var light := shade*(1.0 if row == 0 else .28)
			surface.set_color(Color(light,light,light))
			surface.set_normal(Vector3(x*50.0, -.14, 1.0).normalized())
			surface.add_vertex(Vector3(x, y + row*.0045 + .00022*bevel, z))
		if i > 0:
			var a := 2*i-2
			for k in [0,1,2,2,1,3]: surface.add_index(a+k)
	arch.mesh = surface.commit()
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#aa927e")
	enamel.vertex_color_use_as_albedo = true
	enamel.metallic_specular = .08
	arch.material_override = enamel
