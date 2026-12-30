extends CharacterBody3D
## Telegraph-driven encounter AI with an interruptible hunt and a two-phase guardian.
signal defeated(enemy)
const Effects = preload("res://scripts/fx.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
const Melee = preload("res://scripts/melee_contact.gd")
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
var _slam: bool = false
var _facing: Vector3 = Vector3.FORWARD
var _ring: MeshInstance3D
var _ring_fill: MeshInstance3D
var _health_bar: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _tell_mat: StandardMaterial3D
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
var _tell_marks: Node3D
var _motion_quiet: bool = false
var _visual_settings_clock: float = 0.0
var _avoid_side: float = 1.0

func configure(type: String, at: Vector3) -> void:
	kind = type
	position = at
	_spawn_position = at
	max_health = 480.0 if kind == "guardian" else 54.0
	health = max_health
	display_name = "Thessa · The Bound Tide" if kind == "guardian" else "Salt-woken"
	if is_inside_tree():
		_build()
	_configured = true

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	if not _configured:
		configure(kind, position)
	else:
		_build()

func _build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	regalia = Regalia.new()
	visual = Node3D.new()
	add_child(visual)
	_collision = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 1.0 if kind == "guardian" else 0.42
	shape.height = 3.8 if kind == "guardian" else 2.0
	_collision.shape = shape
	_collision.position.y = shape.height * 0.5
	add_child(_collision)
	_glow_mat = _mat(Color("#8debd8"), 0.1, true)
	_tell_mat = _mat(Color("#ef8d68"), 0.0, true)
	_tell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tell_mat.albedo_color.a = 0.85
	if kind == "guardian":
		_build_guardian()
	else:
		_build_wraith()
	_ring = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.96
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 6
	_ring.mesh = ring_mesh
	_ring.material_override = _tell_mat
	_ring.position.y = 0.07
	_ring.visible = false
	add_child(_ring)
	_ring_fill = MeshInstance3D.new()
	var fill_mesh: CylinderMesh = CylinderMesh.new()
	fill_mesh.top_radius = 1
	fill_mesh.bottom_radius = 1
	fill_mesh.height = 0.012
	fill_mesh.radial_segments = 48
	_ring_fill.mesh = fill_mesh
	var fill_mat: StandardMaterial3D = _mat(Color("#f37653"), 0, true)
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.albedo_color.a = 0.09
	fill_mat.emission_energy_multiplier = 0.5
	_ring_fill.material_override = fill_mat
	_ring_fill.position.y = 0.045
	_ring_fill.visible = false
	add_child(_ring_fill)
	_build_telegraph_details()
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
	_clock += delta
	_strike_remaining = maxf(0.0,_strike_remaining-delta)
	_state_time -= delta
	var to_target: Vector3 = target.global_position - global_position
	to_target.y = 0
	var distance: float = to_target.length()
	if distance > (27.0 if kind == "guardian" else 15.0) and state != "windup":
		state = "idle"
		velocity = Vector3.ZERO
		return
	if is_instance_valid(_health_bar):
		_health_bar.get_parent().visible = distance < 11.0
	if kind == "guardian" and health <= max_health * 0.5 and phase == 1:
		phase = 2
		_glow_mat.albedo_color = Color("#f3bd85")
		_glow_mat.emission = Color("#f3bd85")
		_light.light_color = Color("#f3bd85")
		Effects.gift(get_parent(), global_position, 0, 7.0)
		regalia.set_glow(Color("#ff9a4a"))
		Effects.burst(get_parent(), global_position + Vector3.UP * 2.5, Color("#efbc88"), 32)
		_ring.visible = false
		_ring_fill.visible = false
		state = "recover"
		_state_time = 1.4
	match state:
		"idle", "chase":
			state = "chase"
			var stop_distance: float = 3.2 if kind == "guardian" else 1.8
			if distance > stop_distance or not Melee.has_clear_path(self,target):
				var speed: float = (2.1 + (phase-1) * 0.5) if kind == "guardian" else 2.7
				var approach: Vector3 = _clear_approach(to_target.normalized(),distance)
				if kind != "guardian" and distance < 4.0 and approach.dot(to_target.normalized())>0.98:
					approach = (approach + approach.cross(Vector3.UP) * sin(_clock * 0.7) * 0.20).normalized()
				velocity.x = approach.x * speed
				velocity.z = approach.z * speed
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-approach.x, -approach.z), delta * 5.0)
			else:
				velocity.x = move_toward(velocity.x, 0, delta * 15)
				velocity.z = move_toward(velocity.z, 0, delta * 15)
				if _state_time <= 0:
					_begin_attack(to_target.normalized())
		"windup":
			velocity.x = 0
			velocity.z = 0
			var duration: float = _windup_duration()
			var progress: float = clampf(1.0 - _state_time / duration, 0.0, 1.0)
			_ring.scale = Vector3.ONE * _attack_radius
			_ring_fill.scale = Vector3.ONE * _attack_radius * progress
			_tell_mat.emission_energy_multiplier = 0.8 + progress * 1.3
			_tell_marks.rotation.y = 0.0 if _motion_quiet else _clock * (0.14 if phase == 1 else -0.22)
			_tell_marks.position.y = 0.008 + progress * (0.012 if _slam else 0.004)
			_light.light_color = Color("#f59979")
			_light.light_energy = 0.8 + progress
			if _state_time <= 0:
				_resolve_attack()
		"recover":
			velocity.x = move_toward(velocity.x, 0, delta * 16)
			velocity.z = move_toward(velocity.z, 0, delta * 16)
			if _state_time <= 0:
				state = "chase"
				_state_time = 0.12
		"stagger":
			velocity.x = move_toward(velocity.x, 0, delta * 9)
			velocity.z = move_toward(velocity.z, 0, delta * 9)
			if _state_time <= 0:
				state = "chase"
				_state_time = 0.45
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
	if dead or not enabled: return
	_render_clock+=delta
	_idle_animation(delta)

func _begin_attack(direction: Vector3) -> void:
	state = "windup"
	_attack_count += 1
	_slam = kind == "guardian" and _attack_count % (2 if phase == 2 else 3) == 0
	_attack_radius = (5.6 if _slam else 3.8) if kind == "guardian" else 2.6
	_state_time = _windup_duration()
	_facing = direction
	visual.rotation.y = atan2(-direction.x, -direction.z)
	_ring.visible = true
	_ring_fill.visible = true
	_ring.scale = Vector3.ONE * _attack_radius
	_ring_fill.scale = Vector3.ONE * 0.001
	var tell_color: Color = Color("#ffbd7b") if _slam else Color("#ed8a72")
	if phase == 2:
		tell_color = Color("#ffb6c3") if _slam else Color("#ff9868")
	_tell_mat.albedo_color = Color(tell_color, 0.82)
	_tell_mat.emission = tell_color
	_refresh_telegraph_shape()
	_begin_swing()
	_cue("strain" if _slam else "windup", _light.global_position, _state_time)

func _windup_duration() -> float:
	if kind == "guardian":
		return (1.35 if _slam else 0.95) * (0.86 if phase == 2 else 1.0)
	return 0.82

func _resolve_attack() -> void:
	_strike_remaining = 0.28
	_ring.visible = false
	_ring_fill.visible = false
	var color: Color = Color("#ffb28a") if kind == "guardian" else Color("#80c9c7")
	if _slam:
		_cue("slam", global_position)
		Effects.gift(get_parent(), global_position, 0, _attack_radius)
		Effects.ring(get_parent(), global_position, color, _attack_radius)
		Effects.burst(get_parent(), global_position + Vector3.UP * 0.3, color, 18)
	else:
		# This is the swing through the air. Only the hero can confirm hurt
		# after the reach, obstruction and invulnerability checks.
		_cue("strike", _light.global_position + _facing * _body_scale)
		Effects.slash(get_parent(), global_position, visual.rotation.y, color)
	if is_instance_valid(target) and bool(target.get("enabled")):
		if Melee.can_hit(self,target,_attack_radius,_facing,-1.1 if _slam else -0.15,1.0):
			var amount: float = (27.0 if _slam else 20.0) if kind == "guardian" else 12.0
			target.call("take_damage", amount * damage_multiplier, global_position)
	state = "recover"
	_state_time = (1.3 if _slam else 0.95) if kind == "guardian" else 1.05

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
		var score: float=direction.dot(desired)+(0.18 if signf(degrees)==_avoid_side else 0.0)
		if score>best_score:
			best_score=score
			best=direction
	if best.length_squared()>0.1:
		var turn:=desired.signed_angle_to(best,Vector3.UP)
		if absf(turn)>0.1: _avoid_side=signf(turn)
	return best

func restore_defeated() -> void:
	# Save reconstruction: no rewards, audio, effects or defeated callback.
	dead=true
	enabled=false
	health=0.0
	state="dead"
	velocity=Vector3.ZERO
	_strike_remaining=0.0
	set_physics_process(false)
	_ring.visible=false
	_ring_fill.visible=false
	_tell_marks.visible=false
	_collision.set_deferred("disabled",true)
	if is_instance_valid(_health_bar): _health_bar.get_parent().visible=false
	visual.position.y=-0.75 if kind=="guardian" else 0.4
	visual.rotation.x=0.2 if kind=="guardian" else 0.0
	if kind!="guardian": visual.scale=Vector3(0.2,0.05,0.2)
	_light.light_energy=1.0 if kind=="guardian" else 0.0

func _refresh_telegraph_shape() -> void:
	# A directional sweep plus its close-range contact disc matches can_hit().
	# Slam remains a complete circle. Geometry is normalized to attack radius.
	_ring.mesh=_telegraph_surface(false)
	_ring_fill.mesh=_telegraph_surface(true)
	var facing_angle:=atan2(-_facing.x,-_facing.z)
	_ring.rotation.y=facing_angle
	_ring_fill.rotation.y=facing_angle
	_tell_marks.visible=_slam

func _telegraph_surface(fill: bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_angle: float=acos(-0.15)
	var angles: Array[float]=[]
	if _slam:
		for i in range(65): angles.append(float(i)/64.0*TAU)
	else:
		# Exact boundary angles make both radial edges line up with the damage arc.
		for i in range(41): angles.append(-half_angle+float(i)/40.0*half_angle*2.0)
		angles.append(half_angle)
		for i in range(1,25): angles.append(half_angle+float(i)/24.0*(TAU-half_angle*2.0))
		angles.append(TAU-half_angle)
	var points: Array[Vector3]=[]
	for i in range(angles.size()):
		var radius: float=1.0
		if not _slam and i>=41: radius=1.0/_attack_radius
		points.append(Vector3(sin(angles[i])*radius,0,-cos(angles[i])*radius))
	if not _slam: points.append(points[0])
	for i in range(points.size()-1):
		var a:=points[i]
		var b:=points[i+1]
		var edge: Vector3=(b-a).normalized()
		var inward:=Vector3(-edge.z,0,edge.x)*0.025
		var inner_a:=Vector3.ZERO if fill else a+inward
		var inner_b:=Vector3.ZERO if fill else b+inward
		for point in [inner_a,b,a,inner_a,inner_b,b]:
			st.set_normal(Vector3.UP)
			st.add_vertex(point)
	return st.commit()

func receive_hit(amount: float, source: Vector3, stagger: float = 0.2) -> void:
	if dead or not enabled:
		return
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
	if amount > 0.0:
		_cue("hit", global_position + Vector3.UP * 1.4, clampf(amount / 28.0, .25, 1.0))
	# Guardian resists ordinary sword stagger; divine gifts interrupt it.
	if kind != "guardian" or stagger >= 1.0:
		_strike_remaining = 0.0
		state = "stagger"
		_state_time = stagger * (0.55 if kind == "guardian" else 1.0)
		_ring.visible = false
		_ring_fill.visible = false
		var push: Vector3 = global_position - source
		push.y = 0
		_swing_clip = ""
		_body.motion.play("hurt",0,clampf(_state_time,.30,.60))
		velocity = push.normalized() * (0.8 if kind == "guardian" else 3.0)

func _die() -> void:
	dead = true
	enabled = false
	state = "dead"
	_ring.visible = false
	_ring_fill.visible = false
	velocity = Vector3.ZERO
	_collision.set_deferred("disabled", true)
	if is_instance_valid(_health_bar):
		_health_bar.get_parent().visible = false
	Effects.burst(get_parent(), global_position + Vector3.UP * 1.7, Color("#a0f1dd"), 32)
	_cue("death", global_position + Vector3.UP * 1.7)
	if kind == "guardian":
		var settle: Tween = create_tween().set_parallel(true)
		settle.tween_property(visual, "position:y", -0.75, 1.3).set_trans(Tween.TRANS_SINE)
		settle.tween_property(visual, "rotation:x", 0.2, 1.3).set_trans(Tween.TRANS_SINE)
		_light.light_energy = 1.0
	else:
		create_tween().tween_method(regalia.set_flash, 1.6, 0.4, 0.6)
		var dissolve: Tween = create_tween().set_parallel(true)
		dissolve.tween_property(visual, "scale", Vector3(0.2, 0.05, 0.2), 0.6)
		dissolve.tween_property(visual, "position:y", 0.4, 0.6)
		dissolve.tween_property(_light, "light_energy", 0.0, 0.6)
		dissolve.chain().tween_callback(queue_free)
	defeated.emit(self)

func _cue(event: String, at: Vector3, strength: float = 1.0) -> void:
	var sound := get_tree().get_first_node_in_group("soundscape")
	if sound == null: return
	var key := kind + "_" + event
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
	if is_instance_valid(_tell_marks):
		_tell_marks.visible = state == "windup" and _slam
	var moving: float = Vector2(velocity.x, velocity.z).length()
	var recoil: float = 0.10 if state=="stagger" else 0.0
	visual.rotation.x = lerp_angle(visual.rotation.x,-recoil,1.0-exp(-delta*12.0))
	_drive_swing(delta)
	_body.animate(delta,moving/_body_scale)
	regalia.set_travel(lerpf(regalia.travel,clampf(moving*.12,0.0,.35),1.0-exp(-delta*4.0)))
	if kind == "guardian":
		visual.position.y = 0.02 + sin(_render_clock * 1.3) * 0.03
		if is_instance_valid(_wake):
			_wake.rotation.y = _render_clock * 0.08
			_wake.scale = Vector3.ONE * (1.0 + sin(_render_clock * 1.1) * 0.06)
	else:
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
	regalia.wield(_body,"hero_sword")

func _build_guardian() -> void:
	# Thessa: a colossal votive statue the drowned sea has learned to wear.
	_embody(1,2.45)
	regalia.statue(_body,Color("aaa595"),Color("56646a"),Color("33463c"),[.62,.42,.12,.66,.95],true)
	regalia.bind(_body,"tide_crown","Head")
	regalia.bind(_body,"tide_gorget","spine_03")
	regalia.bind(_body,"tide_pauldron_l","upperarm_l")
	regalia.bind(_body,"tide_pauldron_r","upperarm_r")
	regalia.bind(_body,"tide_skirt","pelvis")
	regalia.wield(_body,"tide_trident")
	_body.motion.set_armed(false)
	_build_wake()

func _embody(body: int, size: float) -> void:
	_body = Visual.new()
	_body.scale = Vector3.ONE*size
	_body_scale = size
	_body.appearance = {"body":body}
	visual.add_child(_body)

## The authored swing is slowed into a readable tell, then released so its
## contact frame coincides with the gameplay hit at the end of the wind-up.
func _begin_swing() -> void:
	_swing_clip = "power" if _slam else "attack"
	_swing_contact = .36 if _slam else .30
	_swing_at = 0.0
	_body.motion.play(_swing_clip,0,_windup_duration()+(1.3 if _slam else .95))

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

func _build_telegraph_details() -> void:
	_tell_marks = Node3D.new()
	_tell_marks.name = "TideCountdown"
	_ring.add_child(_tell_marks)
	var geometry: SurfaceTool = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 20 if kind == "guardian" else 12
	for i: int in range(count):
		var a: float = float(i) / float(count) * TAU
		var direction: Vector3 = Vector3(sin(a), 0, cos(a))
		var sideways: Vector3 = Vector3(cos(a), 0, -sin(a))
		for vertex: Vector3 in [direction * 0.90, direction * 0.96 + sideways * 0.014, direction * 0.96 - sideways * 0.014]:
			geometry.set_normal(Vector3.UP)
			geometry.add_vertex(vertex)
	var glyphs: MeshInstance3D = MeshInstance3D.new()
	glyphs.mesh = geometry.commit()
	glyphs.material_override = _tell_mat
	glyphs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tell_marks.add_child(glyphs)
