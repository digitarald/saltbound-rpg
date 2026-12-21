extends SceneTree
## Native headless regression for the v1.3 controller fixes. No player saves.
const HeroScript = preload("res://scripts/hero.gd")
const RigScript = preload("res://scripts/camera_rig.gd")
const MainScript = preload("res://scripts/main.gd")

class TestWorld extends Node3D:
	var settings: Dictionary = {"reduced_motion":true}
	func set_environment_detail(_value: bool) -> void: pass
class VisualSpy extends Node3D:
	var actions: Array = []
	var camera_visibility: float = 1.0
	func animate(_delta: float, _speed: float, _attack: bool = false) -> void: pass
	func set_movement(_velocity: Vector3) -> void: pass
	func play_action(kind: String, variant: int = 0) -> void: actions.append([kind, variant])
	func cancel_action() -> void: pass
	func set_camera_visibility(weight: float) -> void: camera_visibility = weight
class DamageTarget extends Node3D:
	var dead: bool = false
	var kind: String = "wraith"
	var hits: int = 0
	var damage: float = 0.0
	func receive_hit(amount: float, _at: Vector3, _stagger: float = 0.0) -> void:
		hits += 1
		damage += amount

var world: TestWorld
var main
var hero
var rig
var camera: Camera3D
var spy: VisualSpy
var checks: Array[Dictionary] = []
var details: Dictionary = {}

func _initialize() -> void: call_deferred("run")
func run() -> void:
	main = MainScript.new()
	main._setup_input()
	world = TestWorld.new()
	root.add_child(world)
	_box(Vector3(0,-0.5,0), Vector3(1000,1,1000))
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
	hero.camera_rig = rig
	hero.camera = camera
	main.camera_rig = rig
	main.world = world
	rig.set_active(true)
	hero.enabled = true
	await _frames(5)

	# Exhaustion is latched through release/repress and modal transitions.
	hero.stamina = 4.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(3)
	_check("depletion enters stable recovery", hero._sprint_exhausted and not hero._sprinting)
	Input.action_release("sprint")
	await _frames(2)
	Input.action_press("sprint")
	await _frames(2)
	_check("repress cannot bypass exhaustion", hero._sprint_exhausted and not hero._sprinting)
	hero.enabled = false
	hero.enabled = true
	await _frames(3)
	_check("modal transition cannot bypass exhaustion", hero._sprint_exhausted and not hero._sprinting)
	var premature_sprints: int = 0
	var speed_max: float = 0.0
	var recovering_ticks: int = 0
	while hero.stamina < hero.SPRINT_RECOVERY_THRESHOLD and recovering_ticks < 120:
		if hero._sprinting: premature_sprints += 1
		speed_max = maxf(speed_max, Vector2(hero.velocity.x,hero.velocity.z).length())
		recovering_ticks += 1
		await _frames(1)
	_check("exhaustion never chatters during recovery", premature_sprints == 0 and speed_max <= hero.WALK_SPEED + 0.01)
	await _frames(8)
	_check("sprint resumes after meaningful recovery", not hero._sprint_exhausted and hero._sprinting and Vector2(hero.velocity.x,hero.velocity.z).length() > 7.5)
	details["exhaustion"] = {"recovering_ticks":recovering_ticks,"premature_sprints":premature_sprints,"recovery_max_speed":speed_max}
	await _reset()

	# Use the production InputMap and actual physical controller button event.
	var sprint_bindings: Array = []
	for event: InputEvent in InputMap.action_get_events("sprint"): sprint_bindings.append(event.as_text())
	Input.action_press("move_forward")
	_joy_button(JOY_BUTTON_LEFT_STICK, true)
	await _frames(25)
	_check("left-stick press starts mapped controller sprint", hero._sprinting and Vector2(hero.velocity.x,hero.velocity.z).length() > 7.5)
	_joy_button(JOY_BUTTON_LEFT_STICK, false)
	await _frames(10)
	_check("controller release returns to jog", not hero._sprinting and absf(Vector2(hero.velocity.x,hero.velocity.z).length()-hero.WALK_SPEED) < 0.02)
	details["sprint_bindings"] = sprint_bindings
	await _reset()

	# V is edge triggered, sprint temporarily overrides walking, modals reset it.
	_key(KEY_V, true)
	await _frames(3)
	Input.action_press("move_forward")
	await _frames(12)
	_check("V chooses deliberate walking pace", hero.walking and absf(Vector2(hero.velocity.x,hero.velocity.z).length()-hero.EXPLORATION_WALK_SPEED) < 0.02)
	_key(KEY_V, true, true)
	await _frames(3)
	_check("key repeat does not flip walk mode", hero.walking)
	_key(KEY_V, false)
	Input.action_press("sprint")
	await _frames(20)
	_check("sprint temporarily overrides walk mode", hero.walking and hero._sprinting and Vector2(hero.velocity.x,hero.velocity.z).length() > 7.5)
	Input.action_release("sprint")
	await _frames(20)
	_check("sprint release returns to chosen walk pace", hero.walking and absf(Vector2(hero.velocity.x,hero.velocity.z).length()-hero.EXPLORATION_WALK_SPEED) < 0.02)
	hero.enabled = false
	_check("modal entry resets walk toggle", not hero.walking)
	_key(KEY_V, true)
	hero.enabled = true
	await _frames(5)
	_check("held menu key cannot toggle walk on resume", not hero.walking)
	_key(KEY_V, false)
	_key(KEY_V, true)
	_key(KEY_V, false)
	await _frames(3)
	_check("fresh walk press works after menu release", hero.walking)
	hero.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("focus loss clears walking and velocity", not hero.walking and hero.velocity == Vector3.ZERO)
	await _reset()

	# Short integration avoids wraparound at the maximum stick sensitivity.
	var stick = InputEventJoypadMotion.new()
	stick.device = 99
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 1.0
	var yaw_values: Array = []
	for factor: float in [0.35, 2.0]:
		main.settings.look_sensitivity = factor
		main._apply_camera_settings()
		rig.yaw = 0.0
		rig.handle_input(stick)
		for i: int in range(15): rig._update_stick_look(1.0/60.0)
		yaw_values.append(rig.yaw)
	_check("stick uses low sensitivity multiplier", absf(float(yaw_values[0])-(-2.65*0.35*0.25)) < 0.0001)
	_check("stick uses high sensitivity multiplier", absf(float(yaw_values[1])-(-2.65*2.0*0.25)) < 0.0001)
	details["stick_yaw_quarter_second"] = yaw_values
	stick.axis_value = 0.12
	rig.yaw = 0.0
	rig.handle_input(stick)
	rig._update_stick_look(1.0)
	_check("sensitivity preserves stick deadzone", is_zero_approx(rig.yaw))
	stick.axis_value = 0.0
	rig.handle_input(stick)
	main.settings.look_sensitivity = 1.0
	main._apply_camera_settings()

	# Action admission must validate the actual upcoming cost before mutation.
	hero.set_physics_process(false)
	hero.stamina = 14.0
	hero.attack_combo = 2
	hero.combo_timeout = 1.0
	var actions_before: int = spy.actions.size()
	hero.perform_attack()
	_check("14 stamina rejects finisher without state mutation", hero.attack_combo == 2 and hero.combo_timeout == 1.0 and hero.stamina == 14.0 and not hero.attack_pending and spy.actions.size() == actions_before)
	hero.stamina = 15.0
	hero.perform_attack()
	_check("15 stamina accepts finisher and spends exactly 15", hero.attack_combo == 3 and hero.stamina == 0.0 and hero.attack_pending and spy.actions.back() == ["attack",2])
	for combo: int in [0, 1]:
		hero.clear_input()
		hero.attack_combo = combo
		hero.combo_timeout = 1.0
		hero.stamina = 9.0
		hero.perform_attack()
		_check("light strike %d still costs nine" % (combo+1), hero.attack_combo == combo+1 and hero.stamina == 0.0 and hero.attack_pending)
	hero.clear_input()
	hero.attack_combo = 2
	hero.combo_timeout = 0.0
	hero.stamina = 9.0
	hero.perform_attack()
	_check("expired chain restarts with nine-stamina opener", hero.attack_combo == 1 and hero.attack_pending and hero.stamina == 0.0)
	hero.clear_input()
	hero.stamina = 100.0
	hero.attack_combo = 1
	hero.position = Vector3.ZERO
	spy.rotation = Vector3.ZERO
	var target = DamageTarget.new()
	target.position = Vector3(0,0,-1.8)
	world.add_child(target)
	target.add_to_group("enemies")
	var wall = _box(Vector3(0,1,-0.9), Vector3(5,2,0.2))
	await _frames(3)
	_check("soft targeting ignores enemy behind solid wall", hero._nearest_enemy(4.1) == null)
	hero._resolve_attack()
	_check("solid wall blocks hero blade damage", target.hits == 0)
	wall.queue_free()
	await _frames(3)
	_check("clear enemy remains available for soft targeting", hero._nearest_enemy(4.1) == target)
	hero._resolve_attack()
	_check("removing wall restores normal blade contact", target.hits == 1 and target.damage == 18.0)
	target.position.y = 4.0
	hero._resolve_attack()
	_check("blade cannot damage vertically separated target", target.hits == 1)
	target.queue_free()

	# Reproduce the close-wall camera case; verify the visual API and restoration.
	hero.enabled = false
	hero.position = Vector3.ZERO
	rig.yaw = 0.0
	rig.pitch = -0.18
	var close_wall = _box(Vector3(0,2,0.52), Vector3(8,4,0.2))
	await _frames(3)
	rig.update(1.0/60.0,true)
	_check("near-body camera requests full character fade", spy.camera_visibility < 0.01)
	_check("camera fade preserves collision safety", camera.position.z < 0.2)
	close_wall.queue_free()
	await _frames(3)
	for i: int in range(100): rig.update(1.0/60.0)
	_check("unobstructed camera restores opaque character", spy.camera_visibility > 0.99)
	spy.camera_visibility = 0.0
	rig.set_active(false)
	_check("modal camera restores character opacity", spy.camera_visibility == 1.0)
	await _finish()

func _key(code: Key, pressed: bool, echo: bool = false) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
func _joy_button(index: JoyButton, pressed: bool) -> void:
	var event = InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body = StaticBody3D.new()
	body.position = at
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	return body
func _release() -> void:
	for action: StringName in InputMap.get_actions(): Input.action_release(action)
func _reset() -> void:
	_release()
	hero.enabled = false
	hero.restore()
	hero.position = Vector3.ZERO
	spy.rotation = Vector3.ZERO
	spy.actions.clear()
	rig.yaw = 0.0
	hero.enabled = true
	await _frames(5)
func _frames(count: int) -> void:
	for i: int in range(count): await physics_frame
func _check(label: String, passed: bool) -> void:
	checks.append({"name":label,"passed":passed})
	print(("PASS " if passed else "FAIL ")+label)
func _finish() -> void:
	_release()
	var failed: int = 0
	for check: Dictionary in checks:
		if not check.passed: failed += 1
	var file = FileAccess.open("res://.build/test-results/v1.3/controls/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":checks.size()-failed,"failed":failed,"checks":checks,"details":details},"\t"))
	file.close()
	print("CONTROLS_FIXES_RESULT ",JSON.stringify({"passed":checks.size()-failed,"failed":failed}))
	main.free()
	world.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed == 0 else 1)
