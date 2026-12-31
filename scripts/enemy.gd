extends CharacterBody3D
## Telegraph-driven encounter AI: three drowned fighters and a two-phase guardian.
## What each strike does lives in content/attacks.gd.
signal defeated(enemy)
## They have seen the hero, and feel the need to say something about it.
signal noticed(enemy)
## A shield did its job, or a singer did hers: worth explaining once.
signal blocked(enemy)
signal mended(enemy)
## The guardian has broken half her chains; the director may stage it.
signal unbound(enemy)
const Effects = preload("res://scripts/fx.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
const Melee = preload("res://scripts/melee_contact.gd")
const Attacks = preload("res://content/attacks.gd")
const Topography = preload("res://content/topography.gd")
const Trail = preload("res://scripts/nacre/blade_trail.gd")
const Bolt = preload("res://scripts/salt_bolt.gd")
const Spout = preload("res://scripts/spout.gd")
const Undertow = preload("res://scripts/undertow.gd")
const TELEGRAPH: Shader = preload("res://assets/shaders/telegraph.gdshader")
## Coral can be turned aside with a parry; gold can only be dodged.
const TURNABLE := Color("#ff6a4a")
const HEAVY := Color("#ffbf45")
var kind: String = "wraith"
var target: Node3D
var enabled: bool = true
var health: float = 54.0
var max_health: float = 54.0
var dead: bool = false
var display_name: String = "Salt-woken"
var damage_multiplier: float = 1.0
var state: String = "idle"
var phase: int = 1
var visual: Node3D
var _state_time: float = 0.0
var _clock: float = 0.0
var _render_clock: float = 0.0
var _attack_count: int = 0
var _strike_remaining: float = 0.0
var _attack_radius: float = 2.7
## The strike in progress or most recently thrown; see content/attacks.gd.
var attack: Dictionary = {}
var attack_id := ""
var spec: Dictionary = {}
## A scene is moving this body; the fight itself stays suspended.
var staged := false
## Chained and asleep. She can be seen from the Moonwell long before the hunt.
var dormant := false
## The idea this fighter brings to an encounter; see content/island.gd.
var twist := ""
## Waiting under the ground: not seen, not targeted, not yet here.
var lurking := false
var _song := 0.0
const MEND := 7.0
const EARSHOT := 9.0
var _chain: Array = []
var _jolt := Vector2.ZERO
var _trail: MeshInstance3D
var _weapon: MeshInstance3D
var _facing: Vector3 = Vector3.FORWARD
var _telegraph: MeshInstance3D
var _tell: ShaderMaterial
var _health_bar: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _light: OmniLight3D
var _collision: CollisionShape3D
var regalia: RefCounted
var _body: Node3D
var _body_scale := 1.0
var _swing_clip := ""
var _swing_contact := .3
var _swing_at := 0.0
var _configured: bool = false
var _spawn_position: Vector3
var _wake: MeshInstance3D
var _motion_quiet: bool = false
var _visual_settings_clock: float = 0.0
var _avoid_side: float = 1.0
## Seconds a fighter stands firm after their guard has been opened.
const STEELED := 2.4
var _poise := 0.0
var _avoid_until := 0.0
var _steeled_until := 0.0
var _humming := false

func configure(type: String, at: Vector3, idea: String = "") -> void:
	kind = type
	twist = idea
	position = at
	_spawn_position = at
	spec = Attacks.FIGHTERS.get("captain" if twist == "captain" else kind, Attacks.FIGHTERS.wraith)
	max_health = spec.health
	health = max_health
	_poise = float(spec.get("poise",0))
	display_name = spec.name
	if is_inside_tree():
		_build()
		if twist == "ambush": _lurk()
	_configured = true

func _ready() -> void:
	add_to_group("enemies")
	# Entering a memory hides the present and disables its physics ticks.
	visibility_changed.connect(_stop_singing)
	collision_layer = 4
	collision_mask = 1
	if not _configured:
		configure(kind, position)
	else:
		_build()
		if twist == "ambush": _lurk()

func _build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if spec.is_empty(): spec = Attacks.FIGHTERS.get(kind, Attacks.FIGHTERS.wraith)
	regalia = Regalia.new()
	visual = Node3D.new()
	add_child(visual)
	_collision = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = spec.radius
	shape.height = spec.height
	_collision.shape = shape
	_collision.position.y = shape.height * 0.5
	add_child(_collision)
	_glow_mat = _mat(Color("#8debd8"), 0.1, true)
	match kind:
		"guardian": _build_guardian()
		"lancer": _build_lancer()
		"cantor": _build_cantor()
		_: _build_wraith()
	if twist == "captain": visual.scale = Vector3.ONE * 1.15
	_telegraph = MeshInstance3D.new()
	_telegraph.name = "Telegraph"
	_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tell = ShaderMaterial.new()
	_tell.shader = TELEGRAPH
	_telegraph.material_override = _tell
	_telegraph.visible = false
	add_child(_telegraph)
	if is_instance_valid(_weapon): _trail = Trail.attach(self, _weapon, Color("ffd9a0") if kind == "guardian" else regalia.glow.lerp(Color.WHITE, .45), .55)
	_light = OmniLight3D.new()
	_light.position.y = 2.4 if kind == "guardian" else 1.3
	_light.light_color = Color("#69d7ce")
	_light.light_energy = 0.6 if kind == "guardian" else 0.3
	_light.omni_range = 6.0 if kind == "guardian" else 3.0
	add_child(_light)
	if kind != "guardian":
		var bar_root: Node3D = Node3D.new()
		bar_root.position.y = 2.42
		add_child(bar_root)
		var background: MeshInstance3D = _box(bar_root, Vector3.ZERO, Vector3(0.78, 0.046, 0.004), _mat(Color("#182b32")))
		background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_health_bar = _box(bar_root, Vector3(0, 0, 0.006), Vector3(0.76, 0.026, 0.004), _mat(Color("#9bd5c3"), 0, true))
		bar_root.visible = false
	state = "idle"
	_state_time = 0.7

func _physics_process(delta: float) -> void:
	if dead:
		return
	if not enabled:
		velocity = Vector3.ZERO
		return
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("hero") as Node3D
	if not is_instance_valid(target) or not bool(target.get("enabled")):
		velocity = Vector3.ZERO
		return
	if lurking:
		if target.global_position.distance_to(global_position) < 5.4: _rise()
		return
	_clock += delta
	if twist == "mend": _sing(delta)
	_strike_remaining = maxf(0.0,_strike_remaining-delta)
	_state_time -= delta
	var to_target: Vector3 = target.global_position - global_position
	to_target.y = 0
	var distance: float = to_target.length()
	if kind == "cantor": _hum(distance)
	if distance > float(spec.sight) and state != "windup":
		state = "idle"
		velocity = Vector3.ZERO
		return
	if is_instance_valid(_health_bar):
		_health_bar.get_parent().visible = distance < 11.0
	if kind == "guardian" and health <= max_health * 0.5 and phase == 1:
		_unbind()
		return
	match state:
		"idle", "chase":
			if state == "idle": noticed.emit(self)
			state = "chase"
			var next: Dictionary = Attacks.ATTACKS[_plan()[0]]
			var toward := to_target.normalized()
			var clear: bool = Melee.has_clear_path(self,target)
			var keep: float = spec.get("keep",0.0)
			if distance > float(next.start) or not clear:
				var speed: float = float(spec.speed) + (phase-1) * 0.5
				var approach: Vector3 = _clear_approach(toward,distance)
				if kind != "guardian" and distance < 4.0 and approach.dot(toward)>0.98:
					approach = (approach + approach.cross(Vector3.UP) * sin(_clock * 0.7) * 0.20).normalized()
				velocity.x = approach.x * speed
				velocity.z = approach.z * speed
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-approach.x, -approach.z), delta * 5.0)
			elif _state_time <= 0 and _may_strike(next):
				velocity.x = 0.0
				velocity.z = 0.0
				_begin_attack(toward)
			else:
				# Hold the measure: give ground when crowded, otherwise circle.
				var drift := Vector3.ZERO
				if distance < keep: drift = _clear_approach(-toward,3.0) * float(spec.speed)
				elif kind != "guardian": drift = toward.cross(Vector3.UP) * _avoid_side * 0.95
				velocity.x = move_toward(velocity.x, drift.x, delta * 15)
				velocity.z = move_toward(velocity.z, drift.z, delta * 15)
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-toward.x, -toward.z), delta * 6.0)
		"windup":
			velocity.x = 0
			velocity.z = 0
			var progress: float = clampf(1.0 - _state_time / _windup_duration(), 0.0, 1.0)
			_tell.set_shader_parameter("progress", progress)
			_light.light_color = HEAVY if not attack.parry else TURNABLE
			_light.light_energy = 0.8 + progress
			if _state_time <= 0:
				_resolve_attack()
		"recover":
			velocity.x = move_toward(velocity.x, 0, delta * 16)
			velocity.z = move_toward(velocity.z, 0, delta * 16)
			if _state_time <= 0:
				if not _chain.is_empty() and distance < float(attack.reach) + 1.4: _begin_attack(to_target.normalized())
				else:
					_chain.clear()
					state = "chase"
					# Company takes turns; a duel presses on.
					_state_time = 0.12 if kind == "guardian" else 0.35
		"stagger":
			velocity.x = move_toward(velocity.x, 0, delta * 9)
			velocity.z = move_toward(velocity.z, 0, delta * 9)
			if _state_time <= 0:
				state = "chase"
				# Whoever got back up answers before the next flurry lands.
				_state_time = 0.45 if kind == "guardian" else 0.12
	if not is_on_floor():
		velocity.y -= delta * 22.0
	else:
		velocity.y = -0.1
	move_and_slide()
	if global_position.y < -6.0:
		global_position = _spawn_position + Vector3.UP
		velocity = Vector3.ZERO
	if state != "windup":
		_light.light_energy = lerpf(_light.light_energy, 0.6 if kind == "guardian" else 0.3, delta * 5)
		_light.light_color = _glow_mat.emission

func _process(delta: float) -> void:
	if not enabled and not staged: return
	_render_clock+=delta
	_idle_animation(delta)
	if kind == "guardian":
		var rig: Skeleton3D = _body.skeleton
		var hip := rig.find_bone("pelvis")
		regalia.set_drop(maxf(rig.get_bone_global_rest(hip).origin.y-rig.get_bone_global_pose(hip).origin.y,0.0))

## The next combination, chosen by rhythm rather than chance: a fight can be learned.
func _plan() -> Array:
	if not _chain.is_empty(): return _chain
	var patterns: Array = Attacks.PATTERNS.get("guardian_unbound" if phase == 2 else "captain" if twist == "captain" else kind, Attacks.PATTERNS.wraith)
	return patterns[_attack_count % patterns.size()]

## One blade at a time. Singers may join in over a friend's shoulder.
func _may_strike(next: Dictionary) -> bool:
	if next.get("bolt", false): return true
	for other: Node in get_tree().get_nodes_in_group("enemies"):
		if other == self or bool(other.get("dead")) or other.get("state") != "windup": continue
		if not (other.get("attack") as Dictionary).get("bolt", false) and global_position.distance_to(other.global_position) < 12.0: return false
	return true

func _begin_attack(direction: Vector3) -> void:
	if _chain.is_empty():
		_chain = _plan().duplicate()
		_attack_count += 1
	attack_id = _chain.pop_front()
	attack = Attacks.ATTACKS[attack_id]
	state = "windup"
	_attack_radius = attack.reach
	_state_time = _windup_duration()
	_facing = direction
	visual.rotation.y = atan2(-direction.x, -direction.z)
	_tell.set_shader_parameter("tint", TURNABLE if attack.parry else HEAVY)
	_tell.set_shader_parameter("heavy", 0.0 if attack.parry else 1.0)
	_tell.set_shader_parameter("progress", 0.0)
	_telegraph.mesh = _telegraph_surface()
	_telegraph.rotation.y = visual.rotation.y
	_telegraph.position.y = float(get_meta("water", 0.0))
	_telegraph.visible = true
	_begin_swing()
	# Gold attacks begin with a chain catch. The wave adds water to the
	# warning, then a travelling crest instead of an immediate ground hit.
	var warning := "windup" if attack.parry else "strain"
	if attack.shape == "wave": warning = "wave"
	elif attack.shape == "spout": warning = "geyser"
	elif attack_id in ["backhand", "backsweep"]: warning = "backhand"
	_cue(warning, _light.global_position, _state_time)

func _windup_duration() -> float:
	return float(attack.get("windup", .82)) * (0.88 if phase == 2 else 1.0)

func _resolve_attack() -> void:
	_strike_remaining = 0.28
	_telegraph.visible = false
	state = "recover"
	# A linked blow follows almost at once; the last one leaves the opening.
	_state_time = 0.16 if not _chain.is_empty() else float(attack.recover)
	var amount: float = float(attack.damage) * damage_multiplier
	if attack.has("lunge"): velocity = _facing * float(attack.lunge)
	if attack.get("bolt", false):
		Bolt.launch(self, _hand(), target, amount, regalia.glow)
		return
	# The swing through the air. Only the hero can confirm hurt after the
	# reach, obstruction and invulnerability checks.
	match str(attack.shape):
		"spout":
			# Only the marked columns deal damage, after each ring's warning.
			Spout.chase(self, target, amount)
			return
		"circle":
			_cue("slam", global_position)
			Effects.gift(get_parent(), global_position, 0, _attack_radius)
			Effects.burst(get_parent(), global_position + Vector3.UP * 0.3, HEAVY, 22)
		"wave":
			Undertow.release(self, target, attack, amount)
			Effects.burst(get_parent(), global_position + Vector3.UP * 0.3, Color("#bff6ea"), 26)
			return
		_:
			_cue("strike", _light.global_position + _facing)
	if is_instance_valid(target) and bool(target.get("enabled")) and _reaches(target):
		target.call("take_damage", amount, global_position, self, bool(attack.parry))

func _reaches(other: Node3D) -> bool:
	if attack.shape == "lane": return Melee.in_lane(self, other, _attack_radius, attack.width, _facing)
	return Melee.can_hit(self, other, _attack_radius, _facing, float(attack.get("min_dot", -1.1)), 1.0)

func _hand() -> Vector3:
	var rig: Skeleton3D = _body.skeleton
	return rig.global_transform * rig.get_bone_global_pose(rig.find_bone("hand_l")).origin

## Turned aside: the swing dies and the guard stays open.
func parried(from: Vector3) -> void:
	if dead: return
	_break_guard(1.35 if kind == "guardian" else 1.7, from, 1.0)

## Called by her own name, she forgets for a moment what she was told to do.
func hear_name(from: Vector3, seconds := 3.4) -> void:
	if dead or dormant: return
	_break_guard(seconds, from, 0.0)

func _break_guard(seconds: float, source: Vector3, push: float) -> void:
	_poise = float(spec.get("poise",0))
	_steeled_until = _clock + seconds + STEELED
	_strike_remaining = 0.0
	_chain.clear()
	_telegraph.visible = false
	state = "stagger"
	_state_time = seconds
	_swing_clip = ""
	_body.motion.play("hurt", Melee.struck_side(visual.global_basis, global_position, source), clampf(seconds, .34, .85))
	var away: Vector3 = (global_position - source) * Vector3(1, 0, 1)
	velocity = away.normalized() * push * (0.8 if kind == "guardian" else 3.0)

func _unbind() -> void:
	phase = 2
	_attack_count = 0
	_chain.clear()
	_glow_mat.albedo_color = Color("#f3bd85")
	_glow_mat.emission = Color("#f3bd85")
	_light.light_color = Color("#f3bd85")
	Effects.gift(get_parent(), global_position, 0, 7.0)
	regalia.set_glow(Color("#ff9a4a"))
	Effects.burst(get_parent(), global_position + Vector3.UP * 2.5, Color("#efbc88"), 32)
	_telegraph.visible = false
	state = "recover"
	_state_time = 1.4
	velocity = Vector3.ZERO
	unbound.emit(self)

func _clear_approach(desired: Vector3, distance: float) -> Vector3:
	# A short collision fan lets a pursuing enemy round a trunk or memorial.
	# Three parallel probes include capsule width rather than just its center.
	var best:=Vector3.ZERO
	var best_score: float=-INF
	var radius: float=1.03 if kind=="guardian" else 0.46
	var length: float=minf(distance,1.8+radius)
	for degrees: float in [0.0,30.0,-30.0,60.0,-60.0,90.0,-90.0,120.0,-120.0]:
		var direction:=desired.rotated(Vector3.UP,deg_to_rad(degrees))
		var sideways:=direction.cross(Vector3.UP)
		var clear: bool=true
		for offset: float in [-radius,0.0,radius]:
			var start:=global_position+Vector3.UP+sideways*offset
			var query:=PhysicsRayQueryParameters3D.create(start,start+direction*length,1)
			query.hit_from_inside=true
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				clear=false
				break
		if not clear: continue
		if is_zero_approx(degrees): return desired
		var score: float=direction.dot(desired)+((1.1 if _clock<_avoid_until else 0.18) if signf(degrees)==_avoid_side else 0.0)
		if score>best_score:
			best_score=score
			best=direction
	if best.length_squared()>0.1:
		var turn:=desired.signed_angle_to(best,Vector3.UP)
		if absf(turn)>0.1:
			# Commit to one way round, or a long wall holds a pursuer forever.
			if _clock>=_avoid_until: _avoid_until=_clock+2.2
			_avoid_side=signf(turn)
	return best

func restore_defeated() -> void:
	# Save reconstruction: no rewards, audio, effects or defeated callback.
	_stop_singing()
	dead=true
	enabled=false
	health=0.0
	state="dead"
	velocity=Vector3.ZERO
	_strike_remaining=0.0
	set_physics_process(false)
	_telegraph.visible=false
	if is_instance_valid(_trail): _trail.clear()
	_collision.set_deferred("disabled",true)
	if is_instance_valid(_health_bar): _health_bar.get_parent().visible=false
	if kind=="guardian":
		visual.position.y=0.0
		visual.rotation.x=0.0
		perform("yield",2.0)
		_body.animate(2.5,0.0)
	else:
		visual.position.y=0.4
		visual.rotation.x=0.0
		visual.scale=Vector3(0.2,0.05,0.2)
	_light.light_energy=1.0 if kind=="guardian" else 0.0

## The strike's true footprint, laid over the ground it covers. UV.y runs out
## from the attacker, UV2.x is the distance to the nearest border in metres.
func _telegraph_surface() -> ArrayMesh:
	var rows: Array = [] # each row: [position, edge, along, around]
	var yaw := Basis(Vector3.UP, atan2(-_facing.x, -_facing.z))
	var size: float = 2.4 if attack.shape in ["wave", "spout"] else _attack_radius
	if attack.shape == "lane":
		var half: float = attack.width
		for i in 26:
			var z := (size - .16) * i / 24.0 if i < 25 else size
			var row: Array = []
			for x: float in [-half, -half * .5, 0.0, half * .5, half]:
				row.append([Vector3(x, 0, -z), minf(half - absf(x), minf(size - z, z + .3)), z / size, x])
			rows.append(row)
	else:
		var half := PI if attack.shape != "arc" else acos(float(attack.min_dot))
		for ring: float in [0.0, .25, .5, .75, .9, .96, 1.0]:
			var row: Array = []
			for i in 97:
				var a := lerpf(-PI, PI, i / 96.0)
				# Behind the sweep only the close-contact disc can hurt.
				var limit := size if absf(a) <= half + .001 else 1.0
				var r := ring * limit
				var edge := limit - r
				if half < PI and absf(a) <= half and r > 1.0: edge = minf(edge, r * sin(minf(half - absf(a), PI * .5)))
				row.append([Vector3(sin(a) * r, 0, -cos(a) * r), edge, r / size, float(i) / 96.0])
			rows.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = rows[0].size()
	for row: Array in rows:
		for point: Array in row:
			var at: Vector3 = point[0]
			var world := global_position + yaw * at
			# Follow gentle ground, but never leap up a wall or down a cliff.
			at.y = clampf(Topography.surface(world.x, world.z) - global_position.y, -1.2, 1.2) + .07
			st.set_uv(Vector2(point[3], point[2]))
			st.set_uv2(Vector2(point[1], 0))
			st.add_vertex(at)
	for r in rows.size() - 1:
		for c in columns - 1:
			var q := r * columns + c
			for index: int in [q, q + 1, q + columns, q + 1, q + columns + 1, q + columns]: st.add_index(index)
	return st.commit()

## A shield answers light cuts from the front for as long as it is up: it comes
## down to strike, and anything heavy, sideways or divine gets past it.
func _shielded(source: Vector3, stagger: float) -> bool:
	if twist != "shield" or stagger >= .3 or not state in ["idle", "chase"]: return false
	var toward := (source - global_position) * Vector3(1, 0, 1)
	return (-visual.global_basis.z).dot(toward.normalized()) > .35

func _lurk() -> void:
	lurking = true
	visible = false
	remove_from_group("enemies")
	_collision.disabled = true

func _rise() -> void:
	lurking = false
	visible = true
	add_to_group("enemies")
	_collision.disabled = false
	state = "recover"
	attack = Attacks.ATTACKS.cut
	_state_time = 1.0
	visual.rotation.y = atan2(global_position.x - target.global_position.x, global_position.z - target.global_position.z)
	for i in 3: Effects.burst(get_parent(), global_position + Vector3.UP * (.2 + i * .5), Color("bff6ea"), 20)
	Effects.ring(get_parent(), global_position, Color("8debd8"), 2.2)
	if not Effects.reduced_motion(get_parent()):
		visual.scale = Vector3(1.0, .05, 1.0)
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(visual, "scale", Vector3.ONE, .55)
	get_tree().call_group("soundscape", "emit_at", "ambush", global_position)
	noticed.emit(self)

## Everyone in earshot is put back together, a little at a time.
func _sing(delta: float) -> void:
	if state == "stagger": return
	_song -= delta
	if _song > 0.0: return
	_song = 1.0
	var restored := false
	for other: Node in get_tree().get_nodes_in_group("enemies"):
		if other == self or bool(other.get("dead")) or other.get("kind") == "guardian" or global_position.distance_to(other.global_position) > EARSHOT: continue
		if other.mend(MEND, self): restored = true
	# One note from the singer, even if several friends were mended together.
	if restored and is_visible_in_tree():
		get_tree().call_group("soundscape", "emit_at", "mend_song", _light.global_position)

func mend(amount: float, singer: Node3D) -> bool:
	if dead or health >= max_health: return false
	health = minf(max_health, health + amount)
	if is_instance_valid(_health_bar): _health_bar.scale.x = maxf(health / max_health, .001)
	Effects.ring(get_parent(), global_position, Color("d8f7c4"), 1.3)
	Effects.burst(get_parent(), global_position.lerp(singer.global_position, .5) + Vector3.UP * 1.5, Color("d8f7c4"), 6)
	mended.emit(self)
	return true

func receive_hit(amount: float, source: Vector3, stagger: float = 0.2) -> void:
	if dead or not enabled or lurking:
		return
	var guarded := _shielded(source, stagger)
	if guarded:
		amount *= .2
		stagger = 0.0
		_poise -= .5
		var contact := global_position + Vector3.UP * 1.3 - visual.global_basis.z * .5
		Effects.impact_sparks(get_parent(), contact, Color("ffd9a0"), 1.3)
		get_tree().call_group("soundscape", "emit_at", "shield", contact)
		blocked.emit(self)
	health = maxf(0.0, health - amount)
	var color: Color = Color("#d7f8d8") if kind == "guardian" else Color("#94eddb")
	Effects.damage_number(get_parent(), global_position + Vector3.UP * (4.5 if kind == "guardian" else 2.2), int(amount), color)
	Effects.impact_sparks(get_parent(), global_position + Vector3.UP * 1.4, color, 0.9 if amount >= 28.0 else 0.45)
	create_tween().tween_method(regalia.set_flash, 0.9, 0.0, 0.20)
	if is_instance_valid(_health_bar):
		_health_bar.scale.x = maxf(health/max_health, 0.001)
	if health <= 0:
		_die()
		return
	if amount > 0.0 and not guarded:
		_cue("hit", global_position + Vector3.UP * 1.4, clampf(amount / 28.0, .25, 1.0))
	# Guardian resists ordinary sword stagger; divine gifts interrupt it.
	if _yields(stagger):
		# A guard already broken by a parry stays open for its full time.
		var seconds: float = stagger * (0.55 if kind == "guardian" else 1.0)
		_break_guard(maxf(seconds, _state_time if state == "stagger" else 0.0), source, 1.0)
	else:
		# Stone still feels it: rock away from the blow without losing the swing.
		var local := visual.global_basis.inverse() * (global_position - source).normalized()
		_jolt = Vector2(local.z, -local.x) * (0.085 if amount >= 28.0 else 0.05)

## Trading blows with a mashed button has a price: light cuts chip at a guard
## and only weight, a parry or a gift opens it. Once open, it steels itself.
func _yields(stagger: float) -> bool:
	if kind == "guardian": return stagger >= 1.0
	if stagger >= .5: return true
	# Reeling is not a trap: only a riposte or a gift can prolong it.
	if state == "stagger" or _clock < _steeled_until: return false
	_poise -= 2.0 if stagger >= .3 else 1.0
	return _poise <= 0.0

func _die() -> void:
	_stop_singing()
	dead = true
	enabled = false
	state = "dead"
	_telegraph.visible = false
	velocity = Vector3.ZERO
	_collision.set_deferred("disabled", true)
	if is_instance_valid(_health_bar):
		_health_bar.get_parent().visible = false
	if kind == "guardian": Effects.burst(get_parent(), global_position + Vector3.UP * 1.7, Color("#a0f1dd"), 32)
	else:
		# Every camper knows this one: monsters end as gold dust, and it stains.
		for i in 3: Effects.burst(get_parent(), global_position + Vector3.UP * (.5 + i * .65), Color("#ffcf6b"), 26)
	_cue("death", global_position + Vector3.UP * 1.7)
	if kind == "guardian":
		# She has a last choice coming: the body kneels, it does not break.
		visual.position.y = 0.0
		staged = true
		perform("yield",2.0)
		_light.light_energy = 1.0
	else:
		create_tween().tween_method(regalia.set_flash, 1.6, 0.4, 0.6)
		var dissolve: Tween = create_tween().set_parallel(true)
		dissolve.tween_property(visual, "scale", Vector3(0.2, 0.05, 0.2), 0.6)
		dissolve.tween_property(visual, "position:y", 0.4, 0.6)
		dissolve.tween_property(_light, "light_energy", 0.0, 0.6)
		dissolve.chain().tween_callback(queue_free)
	defeated.emit(self)

## Foreshadow the cantor from beyond sight range. Make room for her hymn.
func _hum(distance: float) -> void:
	var gain := 1.0 - smoothstep(float(spec.sight), float(spec.sight) + 9.0, distance)
	if gain <= 0.0 or state == "stagger" or dormant or not is_visible_in_tree():
		_stop_singing()
		return
	if state == "windup": gain *= .2
	_humming = true
	get_tree().call_group("soundscape", "follow", self, "hum", _light.global_position, gain)

func _stop_singing() -> void:
	if not _humming: return
	_humming = false
	get_tree().call_group("soundscape", "unfollow", self)

func _exit_tree() -> void:
	_stop_singing()

func _on_footstep(side: float) -> void:
	if not enabled or dead or dormant or not is_visible_in_tree() or not is_on_floor() or state != "chase": return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < .7: return
	_cue("step", global_position + visual.global_basis.x * side * .14 * _body_scale, speed)

func _cue(event: String, at: Vector3, strength: float = 1.0) -> void:
	var sound := get_tree().get_first_node_in_group("soundscape")
	if sound == null: return
	# The drowned share armor and ground contacts but have distinct attacks.
	var family := kind
	if kind != "guardian":
		if event in ["hit", "death"]: family = "wraith"
		elif event == "step": family = "enemy"
	var key := family + "_" + event
	if sound.has_method("emit_at"):
		sound.call("emit_at", key, at, strength)
	elif sound.has_method("cue"):
		sound.call("cue", key)

func _idle_animation(delta: float) -> void:
	_visual_settings_clock -= delta
	if _visual_settings_clock <= 0.0:
		_visual_settings_clock = 0.4
		_motion_quiet = Effects.reduced_motion(get_parent())
		regalia.set_still(_motion_quiet)
	if not is_instance_valid(visual):
		return
	_tell.set_shader_parameter("still", 1.0 if _motion_quiet else 0.0)
	var moving: float = Vector2(velocity.x, velocity.z).length()
	_jolt = _jolt.lerp(Vector2.ZERO, 1.0 - exp(-delta * 9.0))
	var recoil: float = 0.10 if state=="stagger" and kind!="guardian" else 0.0
	visual.rotation.x = lerp_angle(visual.rotation.x,-recoil+_jolt.x,1.0-exp(-delta*22.0))
	visual.rotation.z = lerp_angle(visual.rotation.z,_jolt.y,1.0-exp(-delta*22.0))
	_body.set_movement(visual.global_basis.inverse()*velocity)
	_drive_swing(delta)
	_body.animate(delta,moving/_body_scale)
	if is_instance_valid(_trail): _trail.advance(delta, not _swing_clip.is_empty() and _swing_at > _swing_contact*.72 and _swing_at < _swing_contact*1.75 and not attack.get("bolt",false) and not attack.get("shape","") in ["wave","spout"])
	regalia.set_travel(lerpf(regalia.travel,clampf(moving*.12,0.0,.35),1.0-exp(-delta*4.0)))
	if kind == "guardian":
		visual.position.y = 0.0
		if is_instance_valid(_wake):
			_wake.rotation.y = _render_clock * 0.08
			_wake.scale = Vector3.ONE * (1.0 + sin(_render_clock * 1.1) * 0.06)
	elif not dead:
		visual.position.y = 0.10 + sin(_render_clock * 1.9) * 0.06
		var camera := get_viewport().get_camera_3d()
		if camera and is_instance_valid(_health_bar): _health_bar.get_parent().global_basis = camera.global_basis

func _build_wraith() -> void:
	# A drowned hoplite: patinated panoply over a body that never reaches shore.
	regalia.aliases = {"bronze":"verdigris","edge":"verdigris"}
	regalia.glow = Color("38d6cc")
	_embody(0,1.10)
	regalia.statue(_body,Color("5d7270"),Color("20343a"),Color("1b2b22"),[.52,.62,.16,.16,.74])
	regalia.bind(_body,"drowned_helm","Head")
	regalia.bind(_body,"drowned_cuirass","spine_03")
	regalia.bind(_body,"drowned_skirt","pelvis")
	regalia.bind(_body,"drowned_shield","lowerarm_l")
	_weapon = regalia.wield(_body,"hero_sword")

func _build_lancer() -> void:
	# Lighter armour, a longer reach, and a colder light in the helm.
	regalia.aliases = {"bronze":"verdigris","edge":"verdigris"}
	regalia.glow = Color("5b9dff")
	_embody(1,1.13)
	regalia.statue(_body,Color("66717d"),Color("1d2a3c"),Color("1b2730"),[.44,.52,.18,.10,.70])
	regalia.bind(_body,"drowned_helm","Head")
	regalia.bind(_body,"drowned_skirt","pelvis")
	_weapon = regalia.wield(_body,"drowned_spear")

func _build_cantor() -> void:
	# Bare-headed and unarmed: the pipes at her back carry the note.
	regalia.aliases = {"bronze":"verdigris","edge":"verdigris"}
	regalia.glow = Color("b8ef74")
	_embody(1,1.08)
	regalia.statue(_body,Color("7f8472"),Color("33402a"),Color("2a3322"),[.40,.60,.10,.24,.86],true)
	regalia.bind(_body,"choir_halo","spine_03")
	regalia.bind(_body,"drowned_skirt","pelvis")
	for child in _body.sword.get_parent().get_children(): (child as Node3D).visible = false
	_body.motion.set_armed(false)

func _build_guardian() -> void:
	# Thessa: a colossal votive statue the drowned sea has learned to wear.
	_embody(1,2.45)
	regalia.statue(_body,Color("aaa595"),Color("56646a"),Color("33463c"),[.62,.42,.12,.66,.95],true)
	regalia.bind(_body,"tide_crown","Head")
	regalia.bind(_body,"tide_gorget","spine_03")
	regalia.bind(_body,"tide_pauldron_l","upperarm_l")
	regalia.bind(_body,"tide_pauldron_r","upperarm_r")
	regalia.bind(_body,"tide_skirt","pelvis")
	_weapon = regalia.wield(_body,"tide_trident")
	_body.motion.set_armed(false)
	_build_wake()

func _embody(body: int, size: float) -> void:
	_body = Visual.new()
	_body.footstep.connect(_on_footstep)
	_body.scale = Vector3.ONE*size
	_body_scale = size
	_body.appearance = {"body":body}
	visual.add_child(_body)

## The authored swing is slowed into a readable tell, then released so its
## contact frame coincides with the gameplay hit at the end of the wind-up.
func _begin_swing() -> void:
	_swing_clip = attack.clip
	_swing_contact = attack.contact
	_swing_at = 0.0
	_body.motion.play(_swing_clip,int(attack.get("variant",0)),_windup_duration()+maxf(float(attack.recover),.95))

## Hands the body to a scene: any authored move, at the scene's pace.
func perform(move: String, seconds: float) -> void:
	_swing_clip = ""
	_body.motion.play(move,0,seconds)

func set_weapon_visible(value: bool) -> void:
	if is_instance_valid(_weapon): _weapon.visible = value

func wake() -> void:
	dormant = false
	staged = false
	_state_time = 0.9

## Asleep in her chains until the hunt begins.
func lie_dormant() -> void:
	enabled = false
	staged = true
	dormant = true
	visual.rotation.y = PI
	perform("kneel",4.0)
	_body.animate(.5,0.0)

func _drive_swing(delta: float) -> void:
	if _swing_clip.is_empty() or _body.motion.action != _swing_clip: return
	var goal: float
	if state == "windup":
		var progress := clampf(1.0-_state_time/_windup_duration(),0.0,1.0)
		var raised := _swing_contact*.60
		goal = raised*smoothstep(0.0,.62,progress) if progress<.80 else lerpf(raised,_swing_contact,(progress-.80)/.20)
	else:
		goal = lerpf(_swing_at,1.0,1.0-exp(-delta*3.4))
	var length: float = _body.motion.player.get_animation(_body.motion.action_clip).length
	var rate := maxf(goal-_swing_at,0.0)*length/maxf(delta,.0001)
	for branch: String in ["Upper","Full"]: _body.motion.tree.set("parameters/"+branch+"Rate/scale",rate)
	_swing_at = maxf(goal,_swing_at)

func _mat(color: Color, metallic: float = 0.0, glow: bool = false) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mat.metallic = metallic
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.4
	return mat

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _build_wake() -> void:
	_wake = MeshInstance3D.new()
	_wake.mesh = Effects._ribbon_arc(1.36, 0.16, 0, TAU, 72, 0)
	_wake.material_override = Effects._material(Color(0.35, 0.83, 0.74, 0.23), 0.2)
	_wake.position.y = 0.07
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake)
