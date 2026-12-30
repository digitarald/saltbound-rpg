extends SceneTree
## Isolated, real-physics control regression suite. No quest/save mutations.
## Godot --headless --path saltbound --script res://tests/controls_test.gd
const HeroScript = preload("res://scripts/hero.gd")
const RigScript = preload("res://scripts/camera_rig.gd")

class TestWorld extends Node3D:
	var settings: Dictionary = {"reduced_motion":true}

class DamageTarget extends Node3D:
	var kind: String = "wraith"
	var dead: bool = false
	var total_damage: float = 0.0
	var hits: int = 0
	func receive_hit(amount: float, _source: Vector3, _stagger: float = 0.0) -> void:
		total_damage += amount
		hits += 1

class VisualSpy extends Node3D:
	var actions: Array = []
	var local_velocity: Vector3 = Vector3.ZERO
	func animate(_delta: float, _speed: float, _attacking: bool = false) -> void:
		pass
	func set_movement(value: Vector3) -> void:
		local_velocity = value
	func play_action(action: String, variant: int = 0) -> void:
		actions.append([action, variant])

var world: Node3D
var hero
var rig
var camera: Camera3D
var spy: VisualSpy
var checks: Array[Dictionary] = []
var started: int

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	started = Time.get_ticks_msec()
	_setup_actions()
	world = TestWorld.new()
	root.add_child(world)
	_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	hero = HeroScript.new()
	world.add_child(hero)
	hero.visual.free()
	spy = VisualSpy.new()
	hero.add_child(spy)
	hero.visual = spy
	camera = Camera3D.new()
	world.add_child(camera)
	rig = RigScript.new()
	world.add_child(rig)
	rig.configure(camera, hero)
	hero.camera = camera
	hero.camera_rig = rig
	rig.set_active(true)
	hero.enabled = true
	await _frames(5)
	rig.update(1.0 / 60.0, true)
	_record("camera remains director-owned", camera.get_parent() == world, "No reparenting of Camera3D")
	_record("camera starts behind hero at shoulder height", camera.global_position.z > 4.0 and camera.global_position.y > 1.6 and camera.global_position.x > 0.3, str(camera.global_position))
	_record("third-person field of view", is_equal_approx(camera.fov, 68.0), str(camera.fov))

	for fixture: Dictionary in [
		{"action":"move_forward", "direction":Vector3.FORWARD},
		{"action":"move_back", "direction":Vector3.BACK},
		{"action":"move_left", "direction":Vector3.LEFT},
		{"action":"move_right", "direction":Vector3.RIGHT}]:
		await _reset()
		rig.yaw = 0.0
		var initial: Vector3 = hero.position
		Input.action_press(fixture.action)
		await _frames(22)
		Input.action_release(fixture.action)
		var displacement: Vector3 = hero.position - initial
		var expected: Vector3 = fixture.direction
		_record(str(fixture.action) + " follows camera yaw", displacement.dot(expected) > 1.4 and displacement.cross(expected).length() < 0.06, str(displacement))
		await _frames(10)
		_record(str(fixture.action) + " stops promptly", Vector2(hero.velocity.x, hero.velocity.z).length() < 0.02, "Brakes within 167 ms")

	await _reset()
	rig.yaw = PI * 0.5
	camera.rotation = Vector3(-0.9, -1.5, 0.25)
	Input.action_press("move_forward")
	await _frames(20)
	Input.action_release("move_forward")
	_record("movement ignores camera shake and director pose", hero.position.x < -1.1 and absf(hero.position.z) < 0.05, str(hero.position))
	_record("movement basis is horizontal and orthonormal", absf(rig.movement_basis().z.y) < 0.0001 and absf(rig.movement_basis().determinant() - 1.0) < 0.0001, "Yaw reference is independent of camera transform")

	await _reset()
	rig.yaw = 0.0
	Input.action_press("move_forward")
	Input.action_press("move_right")
	await _frames(24)
	var diagonal_speed: float = Vector2(hero.velocity.x, hero.velocity.z).length()
	_record("diagonal movement does not exceed walk speed", absf(diagonal_speed - hero.WALK_SPEED) < 0.02, str(diagonal_speed))
	_record("movement reaches animation in model space", spy.local_velocity.length() > 5.0 and spy.local_velocity.z < -4.5, str(spy.local_velocity))
	_release_actions()
	await _frames(10)
	await _reset()
	Input.action_press("move_right", 0.55)
	await _frames(20)
	_record("analog movement preserves partial speed", hero.velocity.x > 1.0 and hero.velocity.x < 4.0, str(hero.velocity.x))
	_release_actions()

	await _reset()
	var movement_wall: StaticBody3D = _box(Vector3(2.0, 1.5, 0), Vector3(0.4, 3, 8))
	await _frames(2)
	Input.action_press("move_right")
	await _frames(50)
	Input.action_release("move_right")
	_record("player capsule stops at solid wall", hero.position.x < 1.5 and hero.position.x > 1.2, str(hero.position))
	movement_wall.queue_free()
	await _frames(2)

	await _reset()
	_pulse("attack")
	await _frames(2)
	_record("sub-frame press and release starts attack", hero.attack_pending and hero.attack_timer > 0.2 and hero.stamina < 100, "InputEventAction press/release in one frame; observed within two physics frames")
	_record("accepted attack starts authored action hook", spy.actions.has(["attack", 0]), str(spy.actions))
	_pulse("attack")
	await _until(func() -> bool: return hero.attack_timer <= 0.13)
	_record("fast combo click is retained until recovery", hero.attack_combo == 1 and hero._buffered_actions["attack"]>0.0, "One queued follow-up survives the current swing")
	_pulse("attack")
	await _until(func() -> bool: return hero.attack_combo == 2, 30)
	_record("attack press during recovery is buffered", hero.attack_combo == 2 and hero.attack_timer > 0.50, "combo=" + str(hero.attack_combo) + " remaining=" + str(hero.attack_timer))
	await _until(func() -> bool: return hero.attack_timer <= 0.0)
	_record("one buffered press never repeats indefinitely", hero.attack_combo == 2 and hero.attack_timer == 0.0, str(hero.attack_combo))

	await _reset()
	var target: DamageTarget = DamageTarget.new()
	target.position = Vector3(0, 0, -1.6)
	world.add_child(target)
	target.add_to_group("enemies")
	hero.perform_attack()
	_record("light swing locks for authored animation duration", is_equal_approx(hero.attack_timer, 0.68), str(hero.attack_timer))
	await _until(func() -> bool: return hero.attack_impact <= 0.06)
	_record("sword anticipation cannot damage early", target.hits == 0 and hero.attack_pending, "No damage before the .19 s contact")
	await _until(func() -> bool: return not hero.attack_pending)
	_record("light sword contact preserves damage", target.hits == 1 and target.total_damage == 18.0, str(target.total_damage))
	await _until(func() -> bool: return hero.attack_timer <= 0.0)
	hero.attack_combo = 2
	hero.combo_timeout = 1.0
	hero.perform_attack()
	_record("finisher aligns lock and delayed contact", is_equal_approx(hero.attack_timer, 0.82) and is_equal_approx(hero.attack_impact, 0.23), "Lock .82 s; contact .23 s")
	await _until(func() -> bool: return not hero.attack_pending)
	_record("finisher preserves damage", target.hits == 2 and target.total_damage == 47.0, str(target.total_damage))
	target.queue_free()

	await _reset()
	var roll_origin: Vector3 = hero.position
	hero.perform_dodge()
	var protected_health: float = hero.health
	hero.take_damage(10.0, hero.position + Vector3.RIGHT)
	_record("roll begins with a short protected window", hero.health == protected_health and hero.dodge_invulnerability_timer <= 0.36 and hero.dodge_invulnerability_timer >= 0.30, str(hero.dodge_invulnerability_timer))
	await _until(func() -> bool: return hero.dodge_invulnerability_timer <= 0.0)
	hero.take_damage(10.0, hero.position + Vector3.RIGHT)
	_record("vulnerable roll recovery yields to hit reaction", hero.health == protected_health - 10.0 and hero.dodge_timer == 0.0 and spy.actions.has(["hit",3]), "Hit reaction cancels residual roll travel")
	await _reset()
	roll_origin = hero.position
	hero.perform_dodge()
	await _until(func() -> bool: return hero.dodge_timer <= 0.0)
	await _frames(2)
	var roll_displacement: Vector3 = hero.position - roll_origin
	var roll_distance: float = Vector2(roll_displacement.x, roll_displacement.z).length()
	_record("authored roll preserves bounded gameplay distance", absf(roll_distance - 3.2) < 0.08, "Actual physics travel=" + str(roll_distance))

	await _reset()
	_pulse("dodge")
	await _frames(2)
	_record("dodge input immediately commits stamina", hero.dodge_timer > 0.5 and hero.stamina <= 76.0, str(hero.stamina))
	_record("dodge starts authored action hook", spy.actions.has(["dodge", 0]), str(spy.actions))
	await _until(func() -> bool: return hero.dodge_timer <= 0.12)
	_pulse("dodge")
	await _until(func() -> bool: return spy.actions.count(["dodge", 0]) >= 2, 30)
	_record("late dodge press is buffered until recovery", hero.dodge_timer > 0.5 and hero.stamina < 55.0, "remaining=" + str(hero.dodge_timer))
	_record("dodge preserves authored model roll", is_zero_approx(spy.rotation.z), str(spy.rotation.z))

	await _reset()
	hero.perform_attack()
	hero.enabled = false
	await _frames(2)
	_record("menu transition cancels pending strike", not hero.attack_pending and hero.attack_timer == 0.0, "No deferred hit after resume")
	var saved_stamina: float = hero.stamina
	var press: InputEventAction = InputEventAction.new()
	press.action = "attack"
	press.pressed = true
	Input.parse_input_event(press)
	hero.enabled = true
	await _frames(5)
	_record("held menu click does not attack on resume", hero.attack_timer == 0.0 and hero.stamina >= saved_stamina, "Held input must be released")
	var release: InputEventAction = InputEventAction.new()
	release.action = "attack"
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)
	_pulse("attack")
	await _frames(2)
	_record("fresh click after menu release attacks normally", hero.attack_timer > 0.20, str(hero.attack_timer))
	hero.enabled = false
	hero.health = 50.0
	hero.stamina = 80.0
	hero.focus = 80.0
	var potions_before: int = hero.potions
	hero.perform_attack()
	hero.perform_dodge()
	hero.cast_power()
	hero.heal()
	hero.take_damage(12.0, Vector3.ZERO)
	_record("disabled hero rejects every combat action", hero.health == 50 and hero.stamina == 80 and hero.focus == 80 and hero.potions == potions_before and not hero.attack_pending, "Attack/dodge/power/heal/hurt gated")

	await _reset()
	var raw_key: InputEventKey = InputEventKey.new()
	raw_key.physical_keycode = KEY_W
	raw_key.keycode = KEY_W
	raw_key.pressed = true
	Input.parse_input_event(raw_key)
	await _frames(22)
	var raw_release: InputEventKey = InputEventKey.new()
	raw_release.physical_keycode = KEY_W
	raw_release.keycode = KEY_W
	raw_release.pressed = false
	Input.parse_input_event(raw_release)
	_record("physical W binding moves forward", hero.position.z < -1.3, str(hero.position))
	await _reset()
	var mouse_down: InputEventMouseButton = InputEventMouseButton.new()
	mouse_down.button_index = MOUSE_BUTTON_LEFT
	mouse_down.pressed = true
	mouse_down.position = Vector2(320, 240)
	Input.parse_input_event(mouse_down)
	var mouse_up: InputEventMouseButton = InputEventMouseButton.new()
	mouse_up.button_index = MOUSE_BUTTON_LEFT
	mouse_up.position = Vector2(320, 240)
	mouse_up.pressed = false
	Input.parse_input_event(mouse_up)
	await _frames(2)
	_record("physical left-click binding starts attack", hero.attack_timer > 0.2 and spy.actions.has(["attack", 0]), str(hero.attack_timer))
	mouse_down.double_click = true
	Input.parse_input_event(mouse_down)
	Input.parse_input_event(mouse_up)
	await _until(func() -> bool: return hero.attack_combo==2,60)
	_record("fast raw mouse double-click starts the second animation",spy.actions.has(["attack",1]) and hero.attack_combo==2,"Both discrete mouse edges reach the action adapter")
	await _frames(55)
	_record("raw mouse double-click queues only one follow-up",spy.actions.count(["attack",0])==1 and spy.actions.count(["attack",1])==1 and hero.attack_combo==2,"No phantom third strike")
	hero.restore()
	_record("retry clears held authored death pose", spy.actions.has(["revive", 0]), str(spy.actions))

	await _reset()
	var original_mouse_mode: int = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(120, 0)
	var yaw_before: float = rig.yaw
	rig.handle_input(motion)
	_record("routed mouse motion orbits camera right", absf(wrapf(rig.yaw - yaw_before, -PI, PI) + 0.30) < 0.001, "yaw=" + str(rig.yaw))
	motion.relative = Vector2(0, 10000)
	rig.handle_input(motion)
	_record("camera downward pitch clamps", is_equal_approx(rig.pitch, rig.minimum_pitch), str(rig.pitch))
	motion.relative = Vector2(0, -10000)
	rig.handle_input(motion)
	_record("camera upward pitch clamps", is_equal_approx(rig.pitch, rig.maximum_pitch), str(rig.pitch))
	rig.set_active(false)
	var stopped_yaw: float = rig.yaw
	motion.relative = Vector2(300, 0)
	rig.handle_input(motion)
	var director_pose: Transform3D = Transform3D(Basis.from_euler(Vector3(-0.3, 1.2, 0)), Vector3(12, 8, 15))
	camera.global_transform = director_pose
	rig.update(0.1)
	_record("inactive rig cannot steal menu camera", camera.global_transform.is_equal_approx(director_pose) and is_equal_approx(stopped_yaw, rig.yaw), "Director pose and orbit preserved")
	rig.set_active(true)
	Input.mouse_mode = original_mouse_mode

	rig.yaw = 0.0
	rig.pitch = -0.18
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.device = 99
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.12
	rig.handle_input(stick)
	rig.update(1.0)
	_record("right-stick dead zone prevents drift", is_zero_approx(rig.yaw), str(rig.yaw))
	stick.axis_value = 1.0
	rig.handle_input(stick)
	for i: int in range(60):
		rig.update(1.0 / 60.0)
	var yaw_60: float = rig.yaw
	rig.yaw = 0.0
	for i: int in range(30):
		rig.update(1.0 / 30.0)
	_record("right-stick camera is frame-rate independent", absf(wrapf(rig.yaw - yaw_60, -PI, PI)) < 0.001 and absf(yaw_60) > 2.0, "Synthetic axis, 30 vs 60 updates: " + str(rig.yaw) + " / " + str(yaw_60))
	stick.axis_value = 0.0
	rig.handle_input(stick)

	await _reset()
	rig.update(0.016, true)
	var unobstructed: Vector3 = camera.global_position
	var camera_wall: StaticBody3D = _box(Vector3(0, 2.0, 2.0), Vector3(8, 4, 0.3))
	await _frames(3)
	rig.update(0.016)
	_record("camera sphere sweep prevents wall clipping", camera.global_position.z < 1.65 and camera.global_position.z > 0.3, str(camera.global_position))
	camera_wall.queue_free()
	await _frames(3)
	rig.update(0.016)
	var first_recovery: float = camera.global_position.z
	_record("occlusion recovery eases instead of snapping", first_recovery < unobstructed.z - 0.5, str(first_recovery))
	for i: int in range(100):
		rig.update(1.0 / 60.0)
	_record("camera recovers full distance after obstruction", camera.global_position.distance_to(unobstructed) < 0.03, str(camera.global_position))
	spy.rotation.y = 1.1
	rig.yaw = -2.0
	rig.reset_behind_character()
	rig.update(0.016, true)
	_record("camera reset aligns behind character", absf(rig.yaw - spy.global_rotation.y) < 0.001, str(rig.yaw))

	await _reset()
	hero.set_physics_process(false)
	rig.reduced_motion = false
	hero.velocity = Vector3(0, 0, -7.6)
	rig.update(0.016, true)
	_record("normal camera widens slightly while sprinting", camera.fov > rig.base_fov + 2.5, str(camera.fov))
	rig.reduced_motion = true
	rig.update(0.016, true)
	_record("reduced motion suppresses sprint field-of-view pulse", is_equal_approx(camera.fov, rig.base_fov), str(camera.fov))
	var quiet_offset: Vector3 = camera.global_position - hero.global_position
	hero.position.x += 1.5
	rig.update(1.0 / 60.0)
	_record("reduced motion removes follow-camera lag", (camera.global_position - hero.global_position).distance_to(quiet_offset) < 0.005, str(camera.global_position - hero.global_position))
	var quiet_wall: StaticBody3D = _box(hero.position + Vector3(0, 2, 2), Vector3(8, 4, 0.3))
	await _frames(3)
	rig.update(0.016)
	_record("reduced motion retains camera collision safety", camera.global_position.z - hero.global_position.z < 1.65, str(camera.global_position))
	quiet_wall.queue_free()
	hero.set_physics_process(true)
	await _finish()

func _setup_actions() -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "sprint", "attack", "dodge", "power", "heal", "parry"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.16)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	InputMap.action_add_event("move_forward", key)
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse)

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	return body

func _pulse(action: String) -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = action
	press.pressed = true
	press.strength = 1.0
	Input.parse_input_event(press)
	var release: InputEventAction = InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)

func _release_actions() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)

func _reset() -> void:
	_release_actions()
	hero.enabled = false
	hero.restore()
	hero.position = Vector3.ZERO
	spy.rotation = Vector3.ZERO
	spy.actions.clear()
	rig.yaw = 0.0
	rig.pitch = -0.18
	hero.enabled = true
	await _frames(5)

func _until(condition: Callable, maximum_frames: int = 150) -> bool:
	for i: int in range(maximum_frames):
		if bool(condition.call()):
			return true
		await physics_frame
	return bool(condition.call())

func _frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame

func _record(label: String, passed: bool, detail: String) -> void:
	checks.append({"name":label, "passed":passed, "detail":detail})
	print(("PASS " if passed else "FAIL ") + label + " — " + detail)

func _finish() -> void:
	_release_actions()
	hero.enabled = false
	rig.set_active(false)
	var failed: int = 0
	for check: Dictionary in checks:
		if not check.passed:
			failed += 1
	var report: Dictionary = {"passed":checks.size() - failed, "failed":failed, "checks":checks, "elapsed_ms":Time.get_ticks_msec()-started, "scope":"Isolated native headless real-physics movement, buffered action events, actual sword contact damage, separate dodge invulnerability/recovery, measured roll distance, menu gating, reduced-motion camera behavior, camera sphere collision, synthetic mouse/right-stick input, and visual action adapter calls. Mouse capture ownership is tested by the director suite; headless look events are routed synthetically. Physical controller hardware and native graphical play are not certified by this suite."}
	var output: String = ProjectSettings.globalize_path("res://.build/test-results/controls-test-report.json")
	var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	print("SALTBOUND_CONTROLS_RESULT ", JSON.stringify({"passed":checks.size()-failed, "failed":failed}))
	world.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed == 0 else 1)
