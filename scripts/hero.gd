extends CharacterBody3D
## Camera-relative action controller. Combat is independent of narrative state.

signal died
## The sea has put the hero back on their feet instead.
signal caught
signal stats_changed
signal feedback(text: String)
## Optional presentation hook. Strength is normalized; this never changes simulation time.
signal impact(kind: String, strength: float, at: Vector3)

const CharacterModel = preload("res://scripts/character_visual.gd")
const Effects = preload("res://scripts/fx.gd")
const Timing = preload("res://scripts/action_timing.gd")
const MeleeContact = preload("res://scripts/melee_contact.gd")
const Trail = preload("res://scripts/nacre/blade_trail.gd")
const WALK_SPEED: float = 5.2
const EXPLORATION_WALK_SPEED: float = 1.7
const RUN_SPEED: float = 7.6
const SPRINT_EXHAUSTION_THRESHOLD: float = 4.0
const SPRINT_RECOVERY_THRESHOLD: float = 24.0
const DODGE_DURATION: float = Timing.DODGE_DURATION
const DODGE_DISTANCE: float = 3.2
const DODGE_INVULNERABILITY: float = 0.34
const DODGE_SPEED: float = 2.0 * DODGE_DISTANCE / DODGE_DURATION
const ATTACK_CHAIN_WINDOW: float = Timing.ATTACK_CHAIN_WINDOW
const SWING_SOUND_LEAD := 0.10
const ACCELERATION: float = 34.0
const BRAKING: float = 46.0
const ACTION_BUFFERS: Dictionary = {"attack":0.18, "dodge":0.16, "power":0.16, "heal":0.16, "parry":0.10}
const LOCK_RANGE: float = 17.0
## Damage and stagger for the strike that answers an opening.
const RIPOSTE_DAMAGE: float = 46.0
## What moonwort oil adds against the bound.
const OIL_EDGE: float = 1.4

var profile: Dictionary = {}
var health: float = 100.0
var stamina: float = 100.0
var focus: float = 100.0
var enabled: bool = false:
	set(value):
		if value == enabled:
			return
		enabled = value
		clear_input()
		# The click that dismissed a menu must not become an attack on resume.
		_input_guard_frames = 2 if value else 0
var invulnerable: bool = false
## In a memory there is nobody to fight and nothing in the hand.
var pacified: bool = false
## The sea gives a discount to people it owes.
var gift_cost: float = 35.0
## Metres of water around the shins; wading is slower, diving is not.
var wading: float = 0.0
## What the nights left behind: one catch from the sea, and a brittle link.
var safety_net: bool = false
var knows_the_link: bool = false
var oil_active: bool = false
var potions: int = 3
var camera: Camera3D
var camera_rig: Node
var visual: Node3D
var damage_multiplier: float = 1.0
var damage_received_multiplier: float = 1.0
var move_direction: Vector3 = Vector3.ZERO
var walking: bool = false
var _sprint_exhausted: bool = false
var _sprinting: bool = false
var attack_timer: float = 0.0
var attack_impact: float = 0.0
var attack_pending: bool = false
var attack_combo: int = 0
var combo_timeout: float = 0.0
var dodge_timer: float = 0.0
var dodge_invulnerability_timer: float = 0.0
var dodge_direction: Vector3 = Vector3.ZERO
var hurt_timer: float = 0.0
var power_timer: float = 0.0
var recovery_timer: float = 0.0
var attack_facing: float = 0.0
var dodge_facing: float = 0.0
var _visual_speed: float = 0.0
var _stats_clock: float = 0.0
var _trail_clock: float = 0.0
var _motion_quiet: bool = false
var _configured: bool = false
var _dead_emitted: bool = false
var _pulse_light: OmniLight3D
var parry_timer: float = 0.0
## An enemy just turned aside or perfectly evaded; the next strike is a riposte.
var opening_timer: float = 0.0
var opening: Node3D
var riposting: bool = false
var lock_target: Node3D
## Walking pace while a scene moves the body.
var stage_speed: float = 0.0
var _trail: MeshInstance3D
var _trail_weapon: Node3D
var _buffered_actions: Dictionary = {"attack":0.0, "dodge":0.0, "power":0.0, "heal":0.0, "parry":0.0}
var _blocked_actions: Dictionary = {}
var _input_guard_frames: int = 0
var _walk_toggle_pending: bool = false
var _blocked_walk_toggle: bool = false

func _ready() -> void:
	add_to_group("hero")
	collision_layer = 2
	# Walls, and the people of Nacre (scripts/nacre/villagers.gd).
	collision_mask = 1 | 8
	var collision: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.9
	collision.shape = capsule
	collision.position.y = 0.95
	add_child(collision)
	visual = CharacterModel.new()
	add_child(visual)
	visual.call("configure", profile)
	visual.footstep.connect(_on_footstep)
	_pulse_light = OmniLight3D.new()
	_pulse_light.position = Vector3(0, 1.3, 0)
	_pulse_light.light_color = Color("#72eddf")
	_pulse_light.light_energy = 0.35
	_pulse_light.omni_range = 2.5
	add_child(_pulse_light)
	_configured = true

func configure(data: Dictionary) -> void:
	profile = data.duplicate()
	if is_instance_valid(visual):
		visual.call("configure", profile)
	if is_instance_valid(_pulse_light):
		_pulse_light.light_color = _gift_color()

func _physics_process(delta: float) -> void:
	if not enabled or health <= 0.0:
		velocity = Vector3.ZERO
		_visual_speed = 0.0
		_sprinting = false
		return
	hurt_timer = maxf(0.0, hurt_timer - delta)
	dodge_invulnerability_timer = maxf(0.0, dodge_invulnerability_timer - delta)
	power_timer = maxf(0.0, power_timer - delta)
	recovery_timer = maxf(0.0, recovery_timer - delta)
	combo_timeout = maxf(0.0, combo_timeout - delta)
	parry_timer = maxf(0.0, parry_timer - delta)
	opening_timer = maxf(0.0, opening_timer - delta)
	_check_lock()
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_pending:
		# Cue the moving blade just before contact, on the same cancellable
		# clock as the swing. A queued button press isn't a swing yet.
		var before := attack_impact
		attack_impact -= delta
		if before > SWING_SOUND_LEAD and attack_impact <= SWING_SOUND_LEAD:
			var blade := global_position + Vector3.UP * 1.1 - visual.global_basis.z * .7
			_cue("attack_%d" % attack_combo, blade)
		if attack_impact <= 0.0:
			attack_pending = false
			_resolve_attack()
	var axis: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.16)
	var move_basis: Basis = movement_basis()
	move_direction = move_basis * Vector3(axis.x, 0.0, axis.y)
	_poll_buffered_input()
	_consume_buffered_actions()
	for action: String in ACTION_BUFFERS:
		_buffered_actions[action] = maxf(0.0, float(_buffered_actions[action]) - delta)
	if dodge_timer > 0.0:
		_sprinting = false
		visual.rotation.y = lerp_angle(visual.rotation.y,dodge_facing,1.0-exp(-delta*28.0))
		# Integrate an ease-out distance curve over this physics tick. The full
		# authored roll stays readable without doubling its gameplay travel.
		var progress_before: float = 1.0 - dodge_timer / DODGE_DURATION
		dodge_timer = maxf(0.0, dodge_timer - delta)
		var progress_after: float = 1.0 - dodge_timer / DODGE_DURATION
		var travel: float = _dodge_distance_at(progress_after) - _dodge_distance_at(progress_before)
		var speed: float = travel / maxf(delta, 0.0001)
		velocity.x = dodge_direction.x * speed
		velocity.z = dodge_direction.z * speed
		_trail_clock -= delta
		if _trail_clock <= 0.0:
			_trail_clock = 0.075
			Effects.dodge_streak(get_parent(), global_position, dodge_direction, _gift_color())
	else:
		# Exhaustion is a resource state, not an input state. Releasing Shift or
		# opening a menu cannot bypass the recovery threshold.
		if stamina <= SPRINT_EXHAUSTION_THRESHOLD:
			_sprint_exhausted = true
		elif stamina >= SPRINT_RECOVERY_THRESHOLD:
			_sprint_exhausted = false
		_sprinting = Input.is_action_pressed("sprint") and not _sprint_exhausted and move_direction.length() > 0.1
		var speed: float = RUN_SPEED if _sprinting else (EXPLORATION_WALK_SPEED if walking else WALK_SPEED)
		if attack_timer > 0.0:
			speed *= 0.45
		elif parry_timer > 0.0:
			speed *= 0.35
		elif is_instance_valid(lock_target) and not _sprinting:
			speed *= 0.80
		speed *= 1.0 - clampf(wading, 0.0, .5) * .42
		var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		var acceleration: float = ACCELERATION if move_direction.length_squared() > 0.001 else BRAKING
		horizontal_velocity = horizontal_velocity.move_toward(move_direction * speed, acceleration * delta)
		velocity.x = horizontal_velocity.x
		velocity.z = horizontal_velocity.z
		if _sprinting:
			stamina = maxf(0.0, stamina - delta * 11.0)
		else:
			stamina = minf(100.0, stamina + delta * (16.0 if attack_timer <= 0.0 else 6.0))
		if attack_timer > 0.0:
			visual.rotation.y = lerp_angle(visual.rotation.y,attack_facing,1.0-exp(-delta*25.0))
		elif is_instance_valid(lock_target) and not _sprinting:
			visual.rotation.y = lerp_angle(visual.rotation.y,_bearing(lock_target),1.0-exp(-delta*15.0))
		elif move_direction.length() > 0.1:
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-move_direction.x, -move_direction.z), 1.0 - exp(-delta * 17.0))
	focus = minf(100.0, focus + delta * 4.2)
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	# Generous safety bounds complement world collision; rescue rare falls.
	if global_position.y < -7.0:
		global_position = Vector3(0, 0.1, 18)
		velocity = Vector3.ZERO
	if is_instance_valid(visual):
		if visual.has_method("set_movement"):
			visual.call("set_movement", visual.global_basis.inverse() * velocity)
		_visual_speed = Vector2(velocity.x, velocity.z).length()
	_pulse_light.light_energy = lerpf(_pulse_light.light_energy, 0.35, delta * 5.0)
	_stats_clock += delta
	if _stats_clock > 0.1:
		_stats_clock = 0.0
		_motion_quiet = Effects.reduced_motion(get_parent())
		stats_changed.emit()

func _process(delta: float) -> void:
	if is_instance_valid(visual):
		# Render-rate skeletal playback; physics remains authoritative for movement.
		visual.visible = true
		visual.animate(delta,_visual_speed if enabled else stage_speed)
		_advance_trail(delta)

func _advance_trail(delta: float) -> void:
	var blade: Node3D = visual.get("sword")
	if not is_instance_valid(blade): return
	if _trail_weapon != blade or not is_instance_valid(_trail):
		if is_instance_valid(_trail): _trail.queue_free()
		_trail_weapon = blade
		_trail = Trail.attach(self,blade,Color("#ffe3a6"))
	_trail.tint = Color("#a5ffe2") if oil_active else Color("#ffe3a6")
	var through: float = visual.motion.action_elapsed/maxf(visual.motion.action_duration,.01)
	_trail.advance(delta,visual.current_action in ["attack","riposte"] and through > .13 and through < .46)

func _on_footstep(side: float) -> void:
	var foot := global_position + visual.global_basis.x * side * .14
	# The arrival moves the hero along the pier without a physics floor test.
	if not enabled and stage_speed > 0.0:
		_cue("step", foot, stage_speed)
	elif enabled and is_on_floor() and dodge_timer <= 0.0 and _visual_speed > .7:
		Effects.footstep(get_parent(),foot,move_direction)
		_cue("step", foot, _visual_speed)

func perform_attack() -> void:
	if pacified: return
	if not enabled or health <= 0.0 or attack_timer > ATTACK_CHAIN_WINDOW or dodge_timer > 0.0 or recovery_timer > 0.0:
		return
	if opening_timer > 0.0 and is_instance_valid(opening) and not bool(opening.get("dead")) and global_position.distance_to(opening.global_position) < 5.0:
		_riposte()
		return
	var next_combo: int = 1 if combo_timeout <= 0.0 else (attack_combo % 3) + 1
	var stamina_cost: float = 15.0 if next_combo == 3 else 9.0
	if stamina < stamina_cost:
		feedback.emit("Your finisher needs 15 stamina." if next_combo == 3 else "Catch your breath — stamina is low.")
		return
	attack_combo = next_combo
	riposting = false
	parry_timer = 0.0
	combo_timeout = 1.2
	stamina -= stamina_cost
	attack_timer = Timing.duration("attack",attack_combo-1)
	attack_impact = Timing.contact(attack_combo-1)
	attack_pending = true
	attack_facing = visual.rotation.y
	var nearest: Node3D = lock_target if is_instance_valid(lock_target) and global_position.distance_to(lock_target.global_position) < 5.0 else _nearest_enemy(4.1)
	if nearest != null: attack_facing = _bearing(nearest)
	_visual_action("attack", attack_combo - 1)
	stats_changed.emit()

func _resolve_attack() -> void:
	if not enabled or health <= 0.0:
		return
	var amount: float = (RIPOSTE_DAMAGE * (1.4 if knows_the_link and is_instance_valid(opening) and opening.kind == "guardian" else 1.0) if riposting else 29.0 if attack_combo == 3 else 18.0) * damage_multiplier
	var heavy: bool = riposting or attack_combo == 3
	if oil_active:
		amount *= OIL_EDGE
	var forward: Vector3 = -visual.global_basis.z
	var hit_registered: bool = false
	for candidate: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or bool(candidate.get("dead")):
			continue
		var enemy: Node3D = candidate as Node3D
		var reach: float = (3.3 if str(enemy.get("kind")) == "guardian" else 2.75) + (0.7 if riposting else 0.0)
		if MeleeContact.can_hit(self, enemy, reach, forward, 0.05, 0.8):
			enemy.call("receive_hit", amount, global_position, 0.6 if riposting else 0.4 if attack_combo == 3 else 0.17)
			focus = minf(100.0, focus + 5.0)
			if not hit_registered:
				var contact := enemy.global_position + Vector3.UP * 1.1
				if riposting: _cue("riposte", contact)
				impact.emit("finisher" if heavy else "hit", 1.0 if riposting else 0.75 if heavy else 0.42, contact)
				hit_registered = true

## The answer to an opening: no stamina, a longer step, and most of a health bar.
func _riposte() -> void:
	riposting = true
	attack_combo = 3
	combo_timeout = 0.0
	parry_timer = 0.0
	attack_timer = Timing.duration("riposte")
	attack_impact = Timing.RIPOSTE_CONTACT
	attack_pending = true
	attack_facing = _bearing(opening)
	var gap: Vector3 = (opening.global_position - global_position) * Vector3(1,0,1)
	velocity = gap.normalized() * clampf((gap.length()-2.0)*9.0,0.0,14.0)
	opening_timer = 0.0
	opening = null
	_visual_action("riposte")
	stats_changed.emit()

func perform_parry() -> void:
	if pacified: return
	if not enabled or health <= 0.0 or attack_timer > ATTACK_CHAIN_WINDOW or dodge_timer > 0.0 or recovery_timer > 0.0 or parry_timer > 0.0:
		return
	if stamina < 8.0:
		feedback.emit("Catch your breath — stamina is low.")
		return
	stamina -= 8.0
	parry_timer = Timing.duration("parry")
	attack_timer = 0.0
	attack_pending = false
	var threat: Node3D = lock_target if is_instance_valid(lock_target) else _nearest_enemy(7.0)
	if threat != null: visual.rotation.y = _bearing(threat)
	_visual_action("parry")
	_cue("parry_attempt", global_position + Vector3.UP * 1.25 - visual.global_basis.z * .65)
	stats_changed.emit()

func _parrying() -> bool:
	return parry_timer > Timing.duration("parry") - Timing.PARRY_WINDOW

func _open(attacker: Node3D) -> void:
	# Only a body can be answered; a thrown note already flies home by itself.
	if attacker == null or not attacker.is_in_group("enemies"): return
	opening = attacker
	opening_timer = Timing.RIPOSTE_WINDOW

func _bearing(at: Node3D) -> float:
	var offset: Vector3 = at.global_position - global_position
	return atan2(-offset.x, -offset.z)

# ------------------------------------------------------------------- lock-on
func toggle_lock() -> void:
	if is_instance_valid(lock_target):
		lock_target = null
		get_tree().call_group("soundscape", "cue", "lock_off")
		return
	lock_target = _lock_candidate(0.0)
	if lock_target == null: feedback.emit("No enemy in sight.")
	else: get_tree().call_group("soundscape", "cue", "lock_on")

## side: -1 looks left of the current target, 1 right, 0 straight ahead.
func shift_lock(side: float) -> void:
	if not is_instance_valid(lock_target): return
	var next: Node3D = _lock_candidate(side)
	if next != null:
		lock_target = next
		get_tree().call_group("soundscape", "cue", "lock_on")

func _lock_candidate(side: float) -> Node3D:
	var forward: Vector3 = -movement_basis().z
	var from: float = 0.0
	if side != 0.0 and is_instance_valid(lock_target): from = forward.signed_angle_to(((lock_target.global_position-global_position)*Vector3(1,0,1)).normalized(),Vector3.UP)
	var best: Node3D = null
	var best_score: float = INF
	for candidate: Node in get_tree().get_nodes_in_group("enemies"):
		if candidate == lock_target or not is_instance_valid(candidate) or bool(candidate.get("dead")) or candidate.get("dormant") == true: continue
		var enemy: Node3D = candidate as Node3D
		var gap: Vector3 = (enemy.global_position-global_position)*Vector3(1,0,1)
		if gap.length() > LOCK_RANGE or not _can_see(enemy): continue
		var angle: float = forward.signed_angle_to(gap.normalized(),Vector3.UP)-from
		if side != 0.0 and signf(-angle) != signf(side): continue
		var score: float = absf(angle)*(9.0 if side == 0.0 else 14.0)+gap.length()
		if score < best_score:
			best_score = score
			best = enemy
	return best

## Eyes, not reach: an enemy up a flight of stairs is out of a sword's way but
## plainly in view.
func _can_see(enemy: Node3D) -> bool:
	var chest: float = 2.6 if str(enemy.get("kind")) == "guardian" else 1.3
	var query := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*1.55,enemy.global_position+Vector3.UP*chest,1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _check_lock() -> void:
	# A freed enemy equals null yet still poisons a typed reference.
	if not is_instance_valid(lock_target):
		lock_target = null
		return
	var lost: bool = not is_instance_valid(lock_target) or lock_target.is_queued_for_deletion() or bool(lock_target.get("dead"))
	if lost:
		lock_target = null
		# Carry on to whoever is still close enough to matter.
		var next: Node3D = _nearest_enemy(9.0)
		if next != null: lock_target = next
	elif global_position.distance_to(lock_target.global_position) > LOCK_RANGE + 6.0: lock_target = null

func perform_dodge() -> void:
	if not enabled or health <= 0.0 or dodge_timer > 0.0:
		return
	if stamina < 24.0:
		feedback.emit("You need 24 stamina to dodge.")
		return
	stamina -= 24.0
	dodge_timer = DODGE_DURATION
	dodge_invulnerability_timer = DODGE_INVULNERABILITY
	dodge_direction = move_direction.normalized()
	if dodge_direction.length() < 0.1:
		dodge_direction = -visual.global_basis.z
	dodge_facing = atan2(-dodge_direction.x, -dodge_direction.z)
	attack_pending = false
	attack_timer = 0.0
	parry_timer = 0.0
	recovery_timer = 0.0
	combo_timeout = 0.0
	_buffered_actions["attack"] = 0.0
	_trail_clock = 0.0
	_visual_action("dodge")
	impact.emit("dodge", 0.22, global_position)
	_cue("dodge", global_position)
	stats_changed.emit()

func cast_power() -> void:
	if pacified: return
	if not enabled or health <= 0.0 or power_timer > 0.0 or attack_timer>0.0 or dodge_timer>0.0 or recovery_timer>0.0:
		return
	if focus < gift_cost:
		feedback.emit("Your gift needs %d divine focus." % int(gift_cost))
		return
	focus -= gift_cost
	power_timer = 1.3
	recovery_timer = Timing.duration("power")
	var affinity: int = int(profile.get("affinity", 0))
	var color: Color = _gift_color()
	var radius: float = 6.0 if affinity == 0 else 5.0
	_visual_action("power")
	Effects.gift(get_parent(), global_position, affinity, radius)
	_cue("power_%d" % affinity, global_position)
	impact.emit("power", 0.85, global_position)
	_pulse_light.light_color = color
	_pulse_light.light_energy = 3.0
	var amount: float = 26.0
	var stagger: float = 1.3
	if affinity == 1:
		amount = 48.0
		stagger = 0.55
	elif affinity == 2:
		amount = 16.0
		stagger = 1.8
		health = minf(100.0, health + 20.0)
		hurt_timer = maxf(hurt_timer, 0.75)
	for candidate: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or bool(candidate.get("dead")):
			continue
		var enemy: Node3D = candidate as Node3D
		if enemy.global_position.distance_to(global_position) <= radius:
			enemy.call("receive_hit", amount * damage_multiplier, global_position, stagger)
			if affinity == 0 and str(enemy.get("kind")) != "guardian":
				var push: Vector3 = (enemy.global_position - global_position).normalized()
				enemy.set("velocity", push * 12.0)
	stats_changed.emit()

## Returns how the blow was answered: hit, parried, evaded or ignored.
func take_damage(amount: float, from_position: Vector3, attacker: Node3D = null, can_parry: bool = false) -> String:
	if not enabled or health <= 0.0: return "ignored"
	if dodge_invulnerability_timer > 0.0:
		if attacker != null and dodge_invulnerability_timer > DODGE_INVULNERABILITY - Timing.PERFECT_DODGE:
			stamina = minf(100.0, stamina + 24.0)
			focus = minf(100.0, focus + 10.0)
			_open(attacker)
			impact.emit("perfect", 0.6, global_position)
			_cue("perfect", global_position + Vector3.UP)
			stats_changed.emit()
		return "evaded"
	if can_parry and _parrying():
		var toward: Vector3 = (from_position - global_position) * Vector3(1,0,1)
		if toward.length() < 0.2 or (-visual.global_basis.z).dot(toward.normalized()) > -0.1:
			var contact: Vector3 = global_position + Vector3.UP * 1.25 + toward.normalized() * 0.65
			Effects.impact_sparks(get_parent(), contact, Color("#fff0c4"), 1.6)
			stamina = minf(100.0, stamina + 20.0)
			focus = minf(100.0, focus + 12.0)
			parry_timer = minf(parry_timer, 0.12)
			_open(attacker)
			if attacker != null and attacker.has_method("parried"): attacker.call("parried", global_position)
			impact.emit("parry", 0.9, contact)
			_cue("parry", contact)
			stats_changed.emit()
			return "parried"
	if invulnerable or hurt_timer > 0.0: return "ignored"
	health = maxf(0.0, health - amount * damage_received_multiplier)
	if health <= 0.0 and safety_net:
		safety_net = false
		health = 45.0
		stamina = 100.0
		caught.emit()
	hurt_timer = 0.65
	combo_timeout = 0.0
	parry_timer = 0.0
	opening_timer = 0.0
	# A replaced attack cannot keep its pending invisible damage contact.
	attack_pending = false
	attack_timer = 0.0
	attack_impact = 0.0
	dodge_timer = 0.0
	dodge_invulnerability_timer = 0.0
	recovery_timer = Timing.HURT_DURATION
	for action: String in ACTION_BUFFERS: _buffered_actions[action]=0.0
	var away: Vector3 = global_position - from_position
	away.y = 0
	if away.length() > 0.01:
		velocity += away.normalized() * 3.0
	Effects.burst(get_parent(), global_position + Vector3.UP, Color("#ff9f8f"), 12)
	Effects.damage_number(get_parent(), global_position + Vector3.UP * 2.5, int(amount * damage_received_multiplier), Color("#ffab96"))
	_visual_action("hit", MeleeContact.struck_side(visual.global_basis, global_position, from_position))
	var strength := clampf(amount * damage_received_multiplier / 30.0, 0.25, 1.0)
	impact.emit("hurt", strength, global_position)
	if health > 0.0 and amount * damage_received_multiplier > 0.0:
		_cue("hurt", global_position + Vector3.UP, strength)
	stats_changed.emit()
	if health <= 0.0 and not _dead_emitted:
		_dead_emitted = true
		enabled = false
		visual.visible = true
		_visual_action("death")
		_cue("death", global_position)
		died.emit()
	return "hit"

func heal() -> void:
	if pacified: return
	if not enabled or health <= 0.0 or attack_timer>0.0 or dodge_timer>0.0 or recovery_timer>0.0:
		return
	if potions <= 0:
		feedback.emit("No ambrosia remains. Rest at the tide altar.")
		return
	if health >= 100.0:
		feedback.emit("Your health is already full.")
		return
	potions -= 1
	recovery_timer = Timing.duration("heal")
	health = minf(100.0, health + 55.0)
	Effects.ring(get_parent(), global_position, Color("#d7ecac"), 1.5)
	Effects.burst(get_parent(), global_position + Vector3.UP, Color("#d7ecac"), 14)
	_visual_action("heal")
	impact.emit("heal", 0.25, global_position)
	feedback.emit("Ambrosia restores 55 health.")
	_cue("heal", global_position + Vector3.UP)
	stats_changed.emit()

func restore() -> void:
	clear_input()
	_visual_action("revive")
	health = 100.0
	stamina = 100.0
	_sprint_exhausted = false
	_sprinting = false
	focus = 100.0
	potions = 3
	attack_timer = 0.0
	attack_pending = false
	dodge_timer = 0.0
	dodge_invulnerability_timer = 0.0
	hurt_timer = 0.0
	power_timer = 0.0
	recovery_timer = 0.0
	parry_timer = 0.0
	opening_timer = 0.0
	lock_target = null
	_dead_emitted = false
	velocity = Vector3.ZERO
	if is_instance_valid(visual):
		visual.visible = true
	stats_changed.emit()

func _nearest_enemy(distance_limit: float) -> Node3D:
	var nearest: Node3D = null
	var shortest: float = distance_limit
	for candidate: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or bool(candidate.get("dead")):
			continue
		var enemy: Node3D = candidate as Node3D
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance < shortest and MeleeContact.has_clear_path(self, enemy):
			shortest = distance
			nearest = enemy
	return nearest

func _gift_color() -> Color:
	match int(profile.get("affinity", 0)):
		1: return Color("#ffa461")
		2: return Color("#c6acff")
		_: return Color("#7ff6e6")

func _cue(kind: String, at: Vector3, strength: float = 1.0) -> void:
	var sound := get_tree().get_first_node_in_group("soundscape")
	if sound == null: return
	if sound.has_method("emit_at"):
		sound.call("emit_at", kind, at, strength)
	elif sound.has_method("cue"):
		sound.call("cue", kind)

func movement_basis() -> Basis:
	if is_instance_valid(camera_rig) and camera_rig.has_method("movement_basis"):
		return camera_rig.call("movement_basis")
	if is_instance_valid(camera):
		var back: Vector3 = camera.global_basis.z
		back.y = 0.0
		if back.length_squared() > 0.001:
			return Basis(Vector3.UP, atan2(back.x, back.z))
	return Basis.IDENTITY

func clear_input() -> void:
	for action: String in ACTION_BUFFERS:
		_buffered_actions[action] = 0.0
		_blocked_actions[action] = InputMap.has_action(action) and Input.is_action_pressed(action)
	walking = false
	_walk_toggle_pending = false
	_blocked_walk_toggle = InputMap.has_action("walk_toggle") and Input.is_action_pressed("walk_toggle")
	_sprinting = false
	attack_pending = false
	attack_timer = 0.0
	attack_impact = 0.0
	combo_timeout = 0.0
	dodge_timer = 0.0
	dodge_invulnerability_timer = 0.0
	recovery_timer = 0.0
	parry_timer = 0.0
	opening_timer = 0.0
	riposting = false
	_visual_speed = 0.0
	move_direction = Vector3.ZERO
	velocity = Vector3.ZERO
	if is_instance_valid(visual) and visual.has_method("cancel_action"):
		visual.cancel_action()

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or health <= 0.0:
		return
	if InputMap.has_action("walk_toggle"):
		if event.is_action_released("walk_toggle"):
			_blocked_walk_toggle = false
		elif event.is_action_pressed("walk_toggle", false) and _input_guard_frames <= 0 and not _blocked_walk_toggle:
			_walk_toggle_pending = true
	for action: String in ACTION_BUFFERS:
		if event.is_action_released(action):
			_blocked_actions[action] = false
		elif event.is_action_pressed(action, false) and _input_guard_frames <= 0 and not bool(_blocked_actions.get(action, false)):
			# Capture even a press and release delivered between physics ticks.
			_queue_action(action)

func _poll_buffered_input() -> void:
	for action: String in ACTION_BUFFERS:
		if not Input.is_action_pressed(action):
			_blocked_actions[action] = false
	if InputMap.has_action("walk_toggle") and not Input.is_action_pressed("walk_toggle"):
		_blocked_walk_toggle = false
	if _input_guard_frames > 0:
		_input_guard_frames -= 1
		return
	if InputMap.has_action("walk_toggle") and not _blocked_walk_toggle and Input.is_action_just_pressed("walk_toggle"):
		_walk_toggle_pending = true
	for action: String in ACTION_BUFFERS:
		if not bool(_blocked_actions.get(action, false)) and Input.is_action_just_pressed(action):
			_queue_action(action)

func _consume_buffered_actions() -> void:
	if _walk_toggle_pending:
		_walk_toggle_pending = false
		walking = not walking
		feedback.emit("Walking pace · hold sprint to hurry." if walking else "Jogging pace restored.")
	# Dodge has priority and cancels the current attack exactly as before.
	if float(_buffered_actions["dodge"]) > 0.0 and dodge_timer <= 0.0:
		_buffered_actions["dodge"] = 0.0
		perform_dodge()
		if dodge_timer>0.0: return
	if float(_buffered_actions["parry"]) > 0.0 and attack_timer <= ATTACK_CHAIN_WINDOW and dodge_timer <= 0.0 and recovery_timer <= 0.0 and parry_timer <= 0.0:
		_buffered_actions["parry"] = 0.0
		perform_parry()
	if float(_buffered_actions["attack"]) > 0.0 and attack_timer <= ATTACK_CHAIN_WINDOW and dodge_timer <= 0.0 and recovery_timer<=0.0:
		_buffered_actions["attack"] = 0.0
		perform_attack()
	if float(_buffered_actions["power"]) > 0.0 and power_timer <= 0.0 and attack_timer<=0.0 and dodge_timer<=0.0 and recovery_timer<=0.0:
		_buffered_actions["power"] = 0.0
		cast_power()
	if float(_buffered_actions["heal"]) > 0.0 and attack_timer<=0.0 and dodge_timer<=0.0 and recovery_timer<=0.0:
		_buffered_actions["heal"] = 0.0
		heal()

func _visual_action(kind: String, variant: int = 0) -> void:
	if is_instance_valid(visual) and visual.has_method("play_action"):
		visual.call("play_action", kind, variant)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_input()
		_input_guard_frames = 2

func _queue_action(action: String) -> void:
	# One deliberate follow-up survives the current swing, including a fast
	# second tap. No unbounded queue and no automatic attacks from holding input.
	if action == "attack" and attack_timer > 0.0:
		var elapsed: float=Timing.duration("attack",attack_combo-1)-attack_timer
		if elapsed<Timing.COMBO_INPUT_START: return
		_buffered_actions[action]=maxf(float(ACTION_BUFFERS[action]),attack_timer+0.05)
		return
	_buffered_actions[action] = float(ACTION_BUFFERS[action])

func _dodge_distance_at(progress: float) -> float:
	var t: float = clampf(progress, 0.0, 1.0)
	return DODGE_DISTANCE * (2.0 * t - t * t)
