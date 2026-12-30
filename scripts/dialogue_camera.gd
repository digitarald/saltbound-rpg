extends RefCounted
signal homecoming
## Dialogue is composed independently of the orbit rig and never changes its yaw.
## Keep faces in the strip above the transcript on short and ultrawide windows.
const Island = preload("res://content/island.gd")
const Topography = preload("res://content/topography.gd")
const IONE := ["keeper", "keeper_bargain", "keeper_guidance", "keeper_truth", "companion", "farewell"]
const REVEAL := 0.58
const DOLLY := 10.0

var _source: Transform3D
var _source_fov: float
var _elapsed: float
var _blend_time: float
var _anchor: Vector3
var _offset: Vector3
var _screen: Vector2
var _lens: float
var _turn_from: float
var _turn_to: float
var _portrait := false
var _framed := false
var _hide_hero := false
var _fading_hero: Node3D
var _arrival := false
var _narrated := false
var _signal_world: Node3D
var _sounded := false

func begin(id: String, camera: Camera3D, hero: CharacterBody3D, keeper: Node3D, boss: CharacterBody3D, still: bool) -> void:
	var already_hidden := _hide_hero
	close(hero)
	_source = camera.global_transform
	_source_fov = camera.fov
	_elapsed = 0.0
	_portrait = id in IONE
	_arrival = id == "arrival"
	_narrated = false
	_framed = true
	if _portrait:
		# Hold the same side of the eyeline through a chain of choices. Move in
		# when Ione trusts us, leaving a little room in the direction they look.
		var facing := (hero.global_position - keeper.global_position) * Vector3(1, 0, 1)
		facing = facing.normalized() if facing.length() > .2 else Vector3.BACK
		_turn_from = keeper.rotation.y
		_turn_to = atan2(-facing.x, -facing.z)
		var intimate := id in ["keeper_truth", "companion", "farewell"]
		var distance := 2.24 if intimate else 2.70
		var angle := -.28 if intimate else -.37
		var eyes := keeper.global_position + Vector3.UP * 1.74 + facing * .10
		# The dock's lantern is decorative, so it has no physics collider.
		# Pick one side of its post for both the wide and close coverage.
		var post := Vector3(-3.7, eyes.y, 9.6)
		var sightline := eyes + facing.rotated(Vector3.UP, -.325) * 2.7
		var mirror := Geometry3D.get_closest_point_to_segment(post, eyes, sightline).distance_to(post) < .48
		if mirror: angle = -angle
		var offset := facing.rotated(Vector3.UP, angle) * distance + Vector3.UP * .035
		_frame(eyes, offset, 32.0 if intimate else 35.0, Vector2(.57 if mirror else .43, .24))
	elif id in ["guardian", "guardian_choice"] and is_instance_valid(boss):
		_guardian(boss.visual)
	else:
		_cutaway(id)

	if not _framed:
		return
	# An edit across the island or behind a speaker should never fly through
	# them. Nearby aligned views can share a continuous dolly instead.
	var eye := _anchor + _offset
	var travel := _source.origin.distance_to(eye)
	var can_blend := not still and travel < 5.6 and _source.basis.z.dot(_offset.normalized()) > .82
	if can_blend and travel > .15:
		var ray := PhysicsRayQueryParameters3D.create(_source.origin, eye, 1)
		can_blend = camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	_blend_time = REVEAL if can_blend else 0.0
	# A player can approach from any side, even stand inside Ione. Keep the
	# player model out of inserts and shots where it would eclipse the face.
	_hide_hero = id != "arrival" and id != "clues_complete"
	if _hide_hero:
		if can_blend and not already_hidden:
			_fading_hero = hero.visual
		else:
			hero.visual.set_camera_visibility(0.0)
	update(0.0, camera, keeper, still)

func _frame(anchor: Vector3, offset: Vector3, lens: float, screen := Vector2(.50, .30)) -> void:
	_anchor = anchor
	_offset = offset
	_lens = lens
	_screen = screen

func _guardian(statue: Node3D) -> void:
	# A saved fall and an interrupted swing leave the head in different poses.
	var eyes := statue.to_global(Vector3(0, 3.8, -.22))
	for rig: Skeleton3D in statue.find_children("*", "Skeleton3D", true, false):
		var head := rig.find_bone("Head")
		if head >= 0:
			eyes = rig.global_transform * rig.get_bone_global_pose(head) * Vector3(0, .10, .07)
			break
	# Sweep for a clear portrait between the columns. The temple steps have
	# collision but its façade does not, so stop short of its front colonnade.
	var facing := (-statue.global_basis.z * Vector3(1, 0, 1)).normalized()
	# The decorative capitals rise above their collision cylinders.
	var volume := CylinderShape3D.new()
	volume.radius = .48
	volume.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = volume
	query.collision_mask = 1
	query.transform.origin = eyes + Vector3.DOWN * .35
	var desired := facing * 5.9 + Vector3.DOWN * 1.25
	var offset := desired
	var clearance := 0.0
	for angle: float in [-.19, .24, -.51, .64, -.92, 1.1]:
		query.motion = desired.rotated(Vector3.UP, angle)
		var safe := statue.get_world_3d().direct_space_state.cast_motion(query)[0]
		if query.motion.z < 0.0 and eyes.z > -53.0:
			safe = minf(safe, (-53.0 - eyes.z) / query.motion.z)
		if safe > clearance:
			offset = query.motion * maxf(safe, .35)
			clearance = safe
		if clearance > .82: break
	var lens := clampf(rad_to_deg(2.0 * atan(1.84 / offset.length())), 34.0, 62.0)
	_frame(eyes, offset, lens, Vector2(.56, .30))

func _cutaway(id: String) -> void:
	match id:
		"arrival":
			_frame(Island.ARRIVAL + Vector3(0, 1.64, 0), Vector3(1.1, .12, 3.52), 52.0, Vector2(.33, .40))
		"camp_letter":
			_frame(_at(-2.55, 20, .78), Vector3(.42, 1.46, 2.0), 34.0, Vector2(.58, .28))
		"prophecy":
			_frame(_at(-2.4, -32.6, 1.54), Vector3(.95, .57, 3.55), 38.0)
		"iris_message":
			_frame(_at(10, 3, .89), Vector3(-1.24, 1.14, 3.54), 37.0)
		"clue_net":
			_frame(_at(-15, -1, 1.42), Vector3(1.67, -.05, 3.7), 40.0)
		"clue_bell":
			_frame(_at(14, -9, 3.67), Vector3(-1.2, -1.37, 5.26), 39.0)
		"clue_memorial":
			_frame(_at(-9, -22.6, 1.39), Vector3(2.15, .53, 4.44), 46.0)
		"moonwell_unready", "altar":
			_frame(_at(2, -29, .93), Vector3(-1.37, 2.61, 4.26), 41.0)
		"clues_complete":
			_frame(_at(0, -55, 6.65), Vector3(2.18, -1.16, 24.45), 51.0)
		"echo", "guardian", "guardian_choice":
			# Until she can be approached, Thessa is only the sanctuary mosaic.
			_frame(_at(0, -45, 4.05) + Vector3(-.65, .49, -17.12), Vector3(-.92, -.20, 5.98), 41.0, Vector2(.43, .29))
		_:
			_framed = false

func _at(x: float, z: float, height: float) -> Vector3:
	return Vector3(x, Topography.surface(x, z) + height, z)

## Drive the signal from the heard paragraph, not an independent timer.
## A silent arrival instead gets a single cut at a natural reading pace.
func cue(world: Node3D, text: String, elapsed: float, duration: float, speaking: bool, still: bool) -> void:
	if not _arrival: return
	var time := _elapsed - 11.0 if not _signal_world else _elapsed
	var span := 6.0
	if speaking:
		_narrated = true
		var beat := text.findn("Across the harbor")
		var start := duration * beat / maxf(text.length(), 1.0)
		time = elapsed - start if beat >= 0 else -1.0
		span = duration - start
	elif _narrated:
		if _signal_world and text.is_empty(): _signal_world.set_lighthouse_signal(0.0)
		return
	if time < 0.0:
		if _signal_world: # Replay from the opening paragraph.
			_reset_signal()
			_cutaway("arrival")
			_elapsed = 0.0
		return
	if not _signal_world:
		_signal_world = world
		_elapsed = 0.0
		_blend_time = 0.0
		# Sightline between the lantern room's bronze uprights.
		_frame(world.lighthouse_position(), Vector3(18.5, -3.35, 18.5), 30.0, Vector2(.39, .28))
	# The three attacks in the recorded signal fall 0.8 seconds apart.
	var period := .8
	var beat_time := (time - clampf(span * .28, .55, 2.0)) / period
	if not _sounded and beat_time >= .08:
		_sounded = true
		if beat_time < 1.0: homecoming.emit()
	var pulse := 0.0
	if still:
		pulse = .34
	elif beat_time >= 0.0 and beat_time < 3.0:
		var t := fmod(beat_time, 1.0)
		pulse = smoothstep(0.0, .32, t) * (1.0 - smoothstep(.39, .86, t))
	_signal_world.set_lighthouse_signal(pulse)

func _reset_signal() -> void:
	_sounded = false
	if is_instance_valid(_signal_world): _signal_world.set_lighthouse_signal(0.0)
	_signal_world = null

func update(delta: float, camera: Camera3D, keeper: Node3D, still: bool) -> void:
	if not _framed: return
	_elapsed += delta
	var blend := 1.0 if still or _blend_time == 0.0 else smoothstep(0.0, _blend_time, _elapsed)
	if _fading_hero:
		_fading_hero.set_camera_visibility(1.0 - smoothstep(.0, .42, blend))
		if blend >= .42: _fading_hero = null
	if _portrait: keeper.rotation.y = lerp_angle(_turn_from, _turn_to, blend)
	# A single, small inward move settles on the character. No oscillation
	# while the player waits on a choice, and no motion in accessibility mode.
	var push := 0.0 if still else smoothstep(0.0, DOLLY, _elapsed) * .08
	var offset := _offset * (1.0 - push)
	var eye := _anchor + offset
	var axes := Basis.looking_at(-offset)
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var height := 2.0 * offset.length() * tan(deg_to_rad(_lens) * .5)
	var aim := _anchor + height * (axes.x * (.5 - _screen.x) * aspect + axes.y * (_screen.y - .5))
	var shot := Transform3D(Basis.looking_at(aim - eye), eye)
	camera.global_transform = _source.interpolate_with(shot, blend)
	camera.fov = lerpf(_source_fov, _lens, blend)

func close(hero: CharacterBody3D) -> void:
	_reset_signal()
	_arrival = false
	if _hide_hero:
		hero.visual.set_camera_visibility(1.0)
		_hide_hero = false
		_fading_hero = null
	_framed = false
