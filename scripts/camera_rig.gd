extends Node
## A director-owned third-person camera. The camera is never reparented.
## Movement depends only on yaw, never on visual shake, pitch or dialogue poses.

var camera: Camera3D
var hero: CharacterBody3D
var yaw: float = 0.0
var pitch: float = -0.18
var sensitivity: float = 0.0025
var enabled: bool = false
var distance: float = 4.8
var shoulder_offset: float = 0.55
var pivot_height: float = 1.45
var base_fov: float = 68.0
var invert_y: bool = false
var reduced_motion: bool = false
var collision_mask: int = 1
var collision_radius: float = 0.23
var minimum_pitch: float = -1.10
var maximum_pitch: float = 0.55
var stick_deadzone: float = 0.18
var stick_yaw_speed: float = 2.65
var stick_pitch_speed: float = 2.05

## Lock-on turns the orbit toward this body; the player keeps every other control.
var focus: Node3D
signal focus_flicked(side: float)
var _flick := 0.0
var _flick_rest := 0.0
var _focus_blend := 0.0

var _pivot: Vector3 = Vector3.ZERO
var _last_hero_position: Vector3 = Vector3.ZERO
var _safe_fraction: float = 1.0
var _snap_next: bool = true
var _right_stick: Vector2 = Vector2.ZERO
var _joy_device: int = -1
var _joy_was_connected: bool = false
var _sphere: SphereShape3D = SphereShape3D.new()

func configure(view: Camera3D, actor: CharacterBody3D) -> void:
	camera = view
	hero = actor
	_sphere.radius = collision_radius
	_snap_next = true
	if is_instance_valid(camera):
		camera.near = 0.10
	reset_behind_character()

func set_active(value: bool) -> void:
	if value == enabled:
		return
	enabled = value
	_right_stick = Vector2.ZERO
	_joy_device = -1
	_joy_was_connected = false
	if enabled:
		_snap_next = true
	else:
		_set_hero_camera_visibility(1.0)

func movement_basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func reset_behind_character() -> void:
	if is_instance_valid(hero):
		var model: Variant = hero.get("visual")
		if model is Node3D and is_instance_valid(model):
			yaw = model.global_rotation.y
		else:
			yaw = hero.global_rotation.y
	pitch = -0.18
	_safe_fraction = 1.0
	_snap_next = true

func handle_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion:
		# The director forwards mouse events only while it owns pointer capture.
		# Keeping routing outside this class also supports deterministic replay.
		var mouse: InputEventMouseMotion = event as InputEventMouseMotion
		var motion: Vector2 = mouse.screen_relative
		if motion.is_zero_approx():
			motion = mouse.relative
		if is_instance_valid(focus):
			_flick += motion.x
			if absf(_flick) > 110.0 and _flick_rest <= 0.0: _send_flick(signf(_flick))
			return
		yaw = wrapf(yaw - motion.x * sensitivity, -PI, PI)
		pitch = clampf(pitch - motion.y * sensitivity * (-1.0 if invert_y else 1.0), minimum_pitch, maximum_pitch)
	elif event is InputEventJoypadMotion:
		var joystick: InputEventJoypadMotion = event as InputEventJoypadMotion
		if joystick.axis == JOY_AXIS_RIGHT_X:
			_right_stick.x = joystick.axis_value
			_joy_device = joystick.device
		elif joystick.axis == JOY_AXIS_RIGHT_Y:
			_right_stick.y = joystick.axis_value
			_joy_device = joystick.device
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 0.4, 3.0, 7.0)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 0.4, 3.0, 7.0)

func update(delta: float, snap: bool = false) -> void:
	if not enabled or not is_instance_valid(camera) or not is_instance_valid(hero) or not hero.is_inside_tree():
		return
	_update_stick_look(delta)
	_follow_focus(delta)
	pitch = clampf(pitch, minimum_pitch, maximum_pitch)
	yaw = wrapf(yaw, -PI, PI)
	var raw_pivot: Vector3 = hero.global_position + Vector3.UP * pivot_height
	var immediate: bool = snap or _snap_next or hero.global_position.distance_to(_last_hero_position) > 9.0
	_pivot = raw_pivot if immediate or reduced_motion else _pivot.lerp(raw_pivot, 1.0 - exp(-18.0 * maxf(delta, 0.0)))
	_last_hero_position = hero.global_position
	_snap_next = false
	var horizontal: Basis = movement_basis()
	var orbit: Basis = horizontal * Basis(Vector3.RIGHT, pitch)
	var shoulder: Vector3 = horizontal.x * shoulder_offset
	var desired: Vector3 = _pivot + shoulder + orbit.z * (distance + _focus_blend)
	# Sweep the near-plane volume, not just a point, so wall edges cannot clip.
	var motion: Vector3 = desired - raw_pivot
	var allowed_fraction: float = _collision_fraction(raw_pivot, motion)
	if immediate or allowed_fraction < _safe_fraction:
		_safe_fraction = allowed_fraction
	else:
		_safe_fraction = lerpf(_safe_fraction, allowed_fraction, 1.0 - exp(-8.0 * maxf(delta, 0.0)))
	camera.global_position = raw_pivot + motion * _safe_fraction
	# A wall can bring the safe camera inside the character. Fade only that
	# character's meshes; dialogue/creator modes restore their normal opacity.
	_set_hero_camera_visibility(smoothstep(0.30, 0.90, camera.global_position.distance_to(raw_pivot)))
	# A stable orientation places the hero just left of centre. Neither camera
	# collision nor follow lag rotates the movement reference underneath input.
	camera.global_basis = orbit
	var speed: float = Vector2(hero.velocity.x, hero.velocity.z).length()
	var desired_fov: float = base_fov if reduced_motion else base_fov + clampf((speed - 5.2) / 2.4, 0.0, 1.0) * 3.0
	camera.fov = desired_fov if immediate else lerpf(camera.fov, desired_fov, 1.0 - exp(-7.0 * maxf(delta, 0.0)))

func _send_flick(side: float) -> void:
	_flick = 0.0
	_flick_rest = .38
	focus_flicked.emit(side)

func _follow_focus(delta: float) -> void:
	_flick_rest = maxf(0.0, _flick_rest - delta)
	_flick = move_toward(_flick, 0.0, delta * 260.0)
	var tall := 0.0
	if is_instance_valid(focus):
		var gap := focus.global_position - hero.global_position
		var span := Vector2(gap.x, gap.z).length()
		tall = 1.7 if str(focus.get("kind")) == "guardian" else .35
		if span > .6:
			# Aim past the shoulder so the target sits opposite the hero.
			var wanted := atan2(-gap.x, -gap.z) - atan2(shoulder_offset * .6, span + distance)
			yaw = lerp_angle(yaw, wanted, 1.0 - exp(-delta * 7.5))
			var level := clampf(-.20 + (gap.y * .5 + tall * .55) / (span + distance), -.42, .22)
			pitch = lerpf(pitch, level, 1.0 - exp(-delta * 4.5))
	_focus_blend = lerpf(_focus_blend, tall, 1.0 - exp(-delta * 3.5))

func _update_stick_look(delta: float) -> void:
	var devices: PackedInt32Array = Input.get_connected_joypads()
	if _joy_device < 0 and not devices.is_empty():
		_joy_device = devices[0]
	if _joy_device >= 0 and devices.has(_joy_device):
		_right_stick = Vector2(Input.get_joy_axis(_joy_device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(_joy_device, JOY_AXIS_RIGHT_Y))
		_joy_was_connected = true
	elif _joy_was_connected:
		_right_stick = Vector2.ZERO
		_joy_device = -1
		_joy_was_connected = false
	var length: float = _right_stick.length()
	if length <= stick_deadzone:
		return
	if is_instance_valid(focus):
		if absf(_right_stick.x) > .7 and _flick_rest <= 0.0: _send_flick(signf(_right_stick.x))
		return
	var strength: float = pow(clampf((length - stick_deadzone) / (1.0 - stick_deadzone), 0.0, 1.0), 1.35)
	var look: Vector2 = _right_stick.normalized() * strength
	# The director stores the player's look multiplier in mouse units. Share
	# that multiplier while retaining the stick's independent angular speeds.
	var look_multiplier: float = clampf(sensitivity / 0.0025, 0.35, 2.0)
	yaw = wrapf(yaw - look.x * stick_yaw_speed * look_multiplier * delta, -PI, PI)
	pitch = clampf(pitch - look.y * stick_pitch_speed * look_multiplier * delta * (-1.0 if invert_y else 1.0), minimum_pitch, maximum_pitch)

func _set_hero_camera_visibility(weight: float) -> void:
	if not is_instance_valid(hero):
		return
	var model: Variant = hero.get("visual")
	if model is Node3D and is_instance_valid(model) and model.has_method("set_camera_visibility"):
		model.call("set_camera_visibility", weight)

func _collision_fraction(origin: Vector3, motion: Vector3) -> float:
	if motion.length_squared() < 0.001:
		return 1.0
	var space: PhysicsDirectSpaceState3D = hero.get_world_3d().direct_space_state
	_sphere.radius = collision_radius
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.motion = motion
	query.margin = 0.035
	query.collision_mask = collision_mask
	query.exclude = [hero.get_rid()]
	query.collide_with_areas = false
	var fractions: PackedFloat32Array = space.cast_motion(query)
	var safe: float = fractions[0] if fractions.size() >= 2 else 1.0
	# The ray also covers casts whose origin starts within a wall. The hero RID
	# is excluded and enemy capsules are on another layer.
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + motion, collision_mask, [hero.get_rid()])
	ray.hit_from_inside = true
	var hit: Dictionary = space.intersect_ray(ray)
	if not hit.is_empty():
		var hit_position: Vector3 = hit["position"]
		safe = minf(safe, maxf(0.0, origin.distance_to(hit_position) - collision_radius - 0.035) / motion.length())
	return clampf(safe, 0.0, 1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_right_stick = Vector2.ZERO
		_joy_device = -1
		_joy_was_connected = false
