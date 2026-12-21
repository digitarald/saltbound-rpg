extends CharacterBody3D
## Telegraph-driven encounter AI with an interruptible hunt and a two-phase guardian.
signal defeated(enemy)
const Effects = preload("res://scripts/fx.gd")
const SeaSilk = preload("res://assets/fx_silk.gdshader")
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
var _core: MeshInstance3D
var _health_bar: MeshInstance3D
var _arms: Array[Node3D] = []
var _fins: Array[Node3D] = []
var _body_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _tell_mat: StandardMaterial3D
var _light: OmniLight3D
var _collision: CollisionShape3D
var _configured: bool = false
var _spawn_position: Vector3
var _wake: MeshInstance3D
var _tell_marks: Node3D
var _silks: Array[ShaderMaterial] = []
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
	_arms.clear()
	_fins.clear()
	_silks.clear()
	visual = Node3D.new()
	add_child(visual)
	_collision = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 1.0 if kind == "guardian" else 0.42
	shape.height = 3.8 if kind == "guardian" else 2.0
	_collision.shape = shape
	_collision.position.y = shape.height * 0.5
	add_child(_collision)
	_body_mat = _mat(Color("#2c535b") if kind == "guardian" else Color("#294454"), 0.15)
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
		bar_root.position.y = 2.5
		add_child(bar_root)
		var background: MeshInstance3D = _box(bar_root, Vector3.ZERO, Vector3(0.85, 0.065, 0.04), _mat(Color("#182b32")))
		background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_health_bar = _box(bar_root, Vector3(0, 0, 0.03), Vector3(0.82, 0.047, 0.018), _mat(Color("#9bd5c3"), 0, true))
		bar_root.rotation.y = 0.65
		bar_root.rotation.x = -0.58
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
		for silk: ShaderMaterial in _silks:
			silk.set_shader_parameter("edge_color", Color("#ffc18b"))
			silk.set_shader_parameter("glow", 0.35)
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
		Effects.gift(get_parent(), global_position, 0, _attack_radius)
		Effects.ring(get_parent(), global_position, color, _attack_radius)
		Effects.burst(get_parent(), global_position + Vector3.UP * 0.3, color, 18)
	else:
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
	_body_mat.emission_enabled = true
	_body_mat.emission = Color("#a9eee1")
	_body_mat.emission_energy_multiplier = 1.1
	var flash: Tween = create_tween()
	flash.tween_property(_body_mat, "emission_energy_multiplier", 0.0, 0.16)
	if is_instance_valid(_health_bar):
		_health_bar.scale.x = maxf(health/max_health, 0.001)
	if health <= 0:
		_die()
		return
	# Guardian resists ordinary sword stagger; divine gifts interrupt it.
	if kind != "guardian" or stagger >= 1.0:
		_strike_remaining = 0.0
		state = "stagger"
		_state_time = stagger * (0.55 if kind == "guardian" else 1.0)
		_ring.visible = false
		_ring_fill.visible = false
		var push: Vector3 = global_position - source
		push.y = 0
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
	if kind == "guardian":
		var settle: Tween = create_tween().set_parallel(true)
		settle.tween_property(visual, "position:y", -0.75, 1.3).set_trans(Tween.TRANS_SINE)
		settle.tween_property(visual, "rotation:x", 0.2, 1.3).set_trans(Tween.TRANS_SINE)
		_light.light_energy = 1.0
	else:
		var dissolve: Tween = create_tween().set_parallel(true)
		dissolve.tween_property(visual, "scale", Vector3(0.2, 0.05, 0.2), 0.6)
		dissolve.tween_property(visual, "position:y", 0.4, 0.6)
		dissolve.tween_property(_light, "light_energy", 0.0, 0.6)
		dissolve.chain().tween_callback(queue_free)
	defeated.emit(self)

func _idle_animation(delta: float) -> void:
	_visual_settings_clock -= delta
	if _visual_settings_clock <= 0.0:
		_visual_settings_clock = 0.4
		_motion_quiet = Effects.reduced_motion(get_parent())
		for silk: ShaderMaterial in _silks:
			silk.set_shader_parameter("sway", 0.0 if _motion_quiet else float(silk.get_meta("sway", 0.08)))
	if not is_instance_valid(visual):
		return
	if is_instance_valid(_tell_marks):
		_tell_marks.visible = state == "windup" and _slam
	var moving: float = Vector2(velocity.x, velocity.z).length()
	var wave: float = sin(_render_clock * (3.8 if moving > 0.2 else 1.5))
	var anticipation: float = smoothstep(0.78,1.0,clampf(1.0-_state_time/_windup_duration(),0.0,1.0)) if state=="windup" else 0.0
	var follow_through: float = smoothstep(0.0,0.28,_strike_remaining)
	var recoil: float = 0.15 if state=="stagger" else 0.0
	visual.rotation.x = lerp_angle(visual.rotation.x,-recoil,1.0-exp(-delta*12.0))
	if kind == "guardian":
		visual.position.y = sin(_render_clock * 1.8) * 0.065
		if is_instance_valid(_wake):
			_wake.rotation.y = _render_clock * 0.08
			_wake.scale = Vector3.ONE * (1.0 + sin(_render_clock * 1.1) * 0.06)
		for i: int in range(_arms.size()):
			var arm: Node3D = _arms[i]
			var rest_x: float = wave * 0.12 * (1.0 if i == 0 else -1.0)
			var rest_z: float = 0.12 if i == 0 else -0.12
			if state == "windup":
				rest_x = lerpf(-0.9 if _slam else 0.8,0.95 if _slam else -1.25,anticipation)
				rest_z *= 3.0
			elif _strike_remaining>0.0:
				rest_x = lerpf(rest_x,0.95 if _slam else -1.25,follow_through)
			arm.rotation.x = lerp_angle(arm.rotation.x, rest_x, minf(delta * 9.0, 1.0))
			arm.rotation.z = lerp_angle(arm.rotation.z, rest_z, minf(delta * 9.0, 1.0))
		for i: int in range(_fins.size()):
			_fins[i].rotation.z = sin(_render_clock * 2.1 + i) * 0.10
	else:
		visual.position.y = 0.14 + sin(_render_clock * 2.5) * 0.12
		visual.rotation.z = sin(_render_clock * 1.9) * 0.04
		for i: int in range(_arms.size()):
			var pose_x: float = -0.2 + sin(_render_clock * 2.0 + i) * 0.1
			if state=="windup": pose_x=lerpf(-1.1,0.75,anticipation)
			elif _strike_remaining>0.0: pose_x=lerpf(pose_x,0.75,follow_through)
			_arms[i].rotation.x = lerp_angle(_arms[i].rotation.x, pose_x, minf(delta * 10.0, 1.0))
	if is_instance_valid(_core):
		var pulse: float = 1.0 + sin(_render_clock * 3.0) * 0.06
		_core.scale = _core.get_meta("rest_scale", Vector3.ONE) * pulse

func _build_wraith() -> void:
	var dark: StandardMaterial3D = _mat(Color("#182b3b"), 0.0)
	var bone: StandardMaterial3D = _mat(Color("#b3c7bd"), 0.25)
	_spectral_mantle()
	_sphere(visual, Vector3(0, 1.75, 0), Vector3(0.28, 0.32, 0.26), dark)
	_sphere(visual, Vector3(0, 1.76, -0.18), Vector3(0.20, 0.24, 0.10), bone)
	_sphere(visual, Vector3(-0.08, 1.81, -0.28), Vector3(0.045, 0.035, 0.02), _glow_mat)
	_sphere(visual, Vector3(0.08, 1.81, -0.28), Vector3(0.045, 0.035, 0.02), _glow_mat)
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = Node3D.new()
		arm.position = Vector3(side * 0.34, 1.5, 0)
		visual.add_child(arm)
		_cone(arm, Vector3(side * 0.06, -0.34, 0), 0.12, 0.07, 0.75, dark)
		for i: int in range(3):
			var claw: MeshInstance3D = _cone(arm, Vector3(side * 0.06 + (i-1) * 0.06, -0.8, -0.06), 0.027, 0, 0.32, bone, 5)
			claw.rotation.x = 0.25
		_arms.append(arm)
		var horn: MeshInstance3D = _cone(visual, Vector3(side * 0.23, 2.07, 0.06), 0, 0.09, 0.45, bone, 6)
		horn.rotation.z = -side * 0.4
	_core = _sphere(visual, Vector3(0, 1.25, -0.28), Vector3(0.065, 0.12, 0.05), _glow_mat)
	_prepare_core(_core)

func _build_guardian() -> void:
	var stone: StandardMaterial3D = _mat(Color("#527c7c"), 0.25)
	var pale: StandardMaterial3D = _mat(Color("#a2bbaa"), 0.25)
	var bronze: StandardMaterial3D = _mat(Color("#b69360"), 0.65)
	var deep: StandardMaterial3D = _mat(Color("#163842"))
	_sphere(visual, Vector3(0, 1.95, 0), Vector3(1.02, 1.44, 0.73), _body_mat)
	_sphere(visual, Vector3(0, 2.4, -0.47), Vector3(0.74, 0.92, 0.30), stone)
	_cone(visual, Vector3(0, 3.25, 0), 0.29, 0.45, 0.7, _body_mat)
	_sphere(visual, Vector3(0, 3.73, -0.09), Vector3(0.45, 0.53, 0.37), stone)
	_sphere(visual, Vector3(0, 3.55, -0.39), Vector3(0.29, 0.31, 0.26), pale)
	_sphere(visual, Vector3(0, 3.37, -0.55), Vector3(0.18, 0.10, 0.11), deep)
	for side: float in [-1.0, 1.0]:
		_sphere(visual, Vector3(side * 0.23, 3.81, -0.40), Vector3(0.10, 0.075, 0.045), _glow_mat)
		var brow: MeshInstance3D = _box(visual, Vector3(side * 0.25, 3.93, -0.36), Vector3(0.29, 0.06, 0.13), bronze)
		brow.rotation.z = side * 0.25
		_coral_antler(side, pale)
		var arm: Node3D = Node3D.new()
		arm.position = Vector3(side * 0.91, 2.85, 0)
		visual.add_child(arm)
		_sphere(arm, Vector3(side * 0.18, -0.50, 0), Vector3(0.29, 0.75, 0.32), _body_mat)
		_sphere(arm, Vector3(side * 0.25, -1.23, -0.05), Vector3(0.26, 0.51, 0.23), stone)
		_sphere(arm, Vector3(side * 0.29, -1.68, -0.10), Vector3(0.28, 0.26, 0.19), stone)
		for i: int in range(3):
			var claw: MeshInstance3D = _cone(arm, Vector3(side * 0.29 + (i-1)*0.16, -1.97, -0.16), 0.07, 0, 0.46, pale, 6)
			claw.rotation.x = 0.3
		_cone(arm, Vector3(side * 0.20, -1.0, 0), 0.28, 0.27, 0.15, bronze, 10)
		_arms.append(arm)
		var fin: Node3D = Node3D.new()
		fin.position = Vector3(side * 0.85, 2.75, 0.10)
		visual.add_child(fin)
		for i: int in range(4):
			var ray: MeshInstance3D = _cone(fin, Vector3(side * (0.20+i*0.13), 0.16-i*0.15, 0), 0, 0.11, 0.85, stone, 4)
			ray.rotation.z = -side * (0.70+i*0.18)
		_fin_membrane(fin, side)
		_fins.append(fin)
		# Webbed, weighty feet.
		_sphere(visual, Vector3(side * 0.45, 0.61, 0.08), Vector3(0.32, 0.62, 0.34), _body_mat)
		_sphere(visual, Vector3(side * 0.50, 0.18, -0.29), Vector3(0.43, 0.20, 0.65), stone)
		for i: int in range(3):
			_sphere(visual, Vector3(side * 0.50 + (i-1)*0.21, 0.13, -0.78), Vector3(0.09, 0.09, 0.22), pale)
	_shell_armor(stone, pale, bronze)
	_build_wake()
	# Barnacle armor and ancient oath chains cross the chest.
	for i: int in range(7):
		var angle: float = float(i) / 6.0 * PI
		_sphere(visual, Vector3(cos(angle)*0.68, 2.58-sin(angle)*0.39, -0.74), Vector3(0.075,0.075,0.06), bronze)
	for i: int in range(9):
		var a: float = i * 2.4
		_sphere(visual, Vector3(sin(a)*0.72, 1.4+float(i%4)*0.35, 0.48+cos(a)*0.12), Vector3(0.12,0.08,0.12), pale)
	_core = _sphere(visual, Vector3(0, 2.25, -0.80), Vector3(0.16, 0.25, 0.08), _glow_mat)
	_prepare_core(_core)
	for i: int in range(5):
		var tail: MeshInstance3D = _sphere(visual, Vector3(sin(float(i)*0.5)*0.5, 0.4-float(i)*0.03, 0.5+float(i)*0.42), Vector3(0.36-i*0.045,0.30-i*0.035,0.45), _body_mat)
		tail.rotation.y = float(i)*0.14

func _prepare_core(mesh: MeshInstance3D) -> void:
	mesh.set_meta("rest_scale", mesh.scale)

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

func _sphere(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1
	mesh.height = 2
	mesh.radial_segments = 24
	mesh.rings = 12
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.scale = size
	parent.add_child(instance)
	return instance

func _cone(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, mat: Material, sides: int = 12) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _segment(parent: Node3D, start: Vector3, end: Vector3, radius: float, mat: Material) -> void:
	var cylinder: MeshInstance3D = _cone(parent, (start+end)*0.5, radius*0.65, radius, start.distance_to(end), mat, 7)
	var up: Vector3 = (end-start).normalized()
	var right: Vector3 = Vector3.RIGHT
	if absf(up.dot(right)) > 0.98:
		right = Vector3.FORWARD
	var forward: Vector3 = right.cross(up).normalized()
	right = up.cross(forward).normalized()
	cylinder.basis = Basis(right, up, forward)

func _silk(color: Color, amplitude: float, membrane: bool = false) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SeaSilk
	mat.set_shader_parameter("silk_color", color)
	mat.set_shader_parameter("edge_color", Color("#8dd9c8"))
	mat.set_shader_parameter("sway", 0.0 if Effects.reduced_motion(get_parent()) else amplitude)
	mat.set_meta("sway", amplitude)
	mat.set_shader_parameter("phase", float(_silks.size()) * 1.7)
	mat.set_shader_parameter("membrane", 1.0 if membrane else 0.0)
	mat.set_shader_parameter("glow", 0.22 if membrane else 0.15)
	_silks.append(mat)
	return mat

func _spectral_mantle() -> void:
	# A continuous tailored shoulder/waist/hem profile with stitched vertical folds.
	var cloth: SurfaceTool = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(18):
		for column: int in range(56):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,1), Vector2i(1,0), Vector2i(0,0), Vector2i(0,1), Vector2i(1,1)]:
				var u: float = float(column + corner.x) / 56.0
				var v: float = float(row + corner.y) / 18.0
				var a: float = u * TAU
				var width: float = 0.29 + sin(v * PI * 1.7) * 0.11 + v * v * 0.38
				var pleat: float = sin(a * 11.0 + v * 0.4) * (0.025 + v * 0.025)
				var hem: float = pow(v, 6.0) * (0.10 * sin(a * 7.0) + 0.06 * sin(a * 13.0))
				cloth.set_uv(Vector2(u, v))
				cloth.set_normal(Vector3(sin(a), 0.1, -cos(a)).normalized())
				cloth.add_vertex(Vector3(sin(a) * (width + pleat), 1.65 - v * 1.48 + hem, -cos(a) * (width + pleat) * 0.78))
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = cloth.commit()
	mesh.material_override = _silk(Color("#294956"), 0.10)
	visual.add_child(mesh)
	# Ragged, weightless ribbons trail behind the creature's shoulders.
	for side: float in [-1.0, 1.0]:
		var strip: SurfaceTool = SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row: int in range(14):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,1), Vector2i(1,0), Vector2i(0,0), Vector2i(0,1), Vector2i(1,1)]:
				var v: float = float(row + corner.y) / 14.0
				var u: float = float(corner.x)
				var width: float = (1.0 - v * 0.85) * 0.20
				strip.set_uv(Vector2(u * 0.15 + v * 0.2, v))
				strip.set_normal(Vector3(0, 0.3, -1).normalized())
				strip.add_vertex(Vector3(side * (0.25 + v * 0.18) + (u - 0.5) * width, 1.52 - v * 1.20, 0.20 + v * v * 0.83))
		var ribbon: MeshInstance3D = MeshInstance3D.new()
		ribbon.mesh = strip.commit()
		ribbon.material_override = _silk(Color(0.18, 0.37, 0.42, 0.70), 0.13)
		visual.add_child(ribbon)

func _coral_antler(side: float, mat: Material) -> void:
	# Curved tapered tubes are fused into one surface for an organic silhouette.
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main: PackedVector3Array = PackedVector3Array()
	for i: int in range(15):
		var t: float = float(i) / 14.0
		main.append(Vector3(side * (0.27 + 0.93 * t + 0.06 * sin(t * PI)), 4.02 + 1.32 * t, 0.06 + 0.12 * t + 0.08 * sin(t * 3.0)))
	_append_tube(surface, main, 0.125)
	for branch: int in range(7):
		var t: float = 0.23 + float(branch) * 0.10
		var origin: Vector3 = Vector3(side * (0.27 + 0.93 * t + 0.06 * sin(t * PI)), 4.02 + 1.32 * t, 0.06 + 0.12 * t + 0.08 * sin(t * 3.0))
		var outward: float = 1.0 if branch % 2 == 0 else -1.0
		var points: PackedVector3Array = PackedVector3Array()
		for j: int in range(9):
			var v: float = float(j) / 8.0
			points.append(origin + Vector3(side * outward * sin(v * 1.2) * 0.46, v * (0.48 + float(branch % 3) * 0.09), sin(v * 1.4) * (0.20 if branch % 3 == 0 else -0.12)))
		_append_tube(surface, points, 0.055 - float(branch) * 0.003)
		# A second fork gives coral its antlerlike rather than geometric shape.
		var fork: PackedVector3Array = PackedVector3Array()
		for j: int in range(7):
			var v: float = float(j) / 6.0
			fork.append(points[4] + Vector3(side * outward * v * 0.28, v * 0.23, v * v * 0.20))
		_append_tube(surface, fork, 0.029)
		var tip: Vector3 = points[8]
		_sphere(visual, tip, Vector3.ONE * 0.032, _glow_mat)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = mat
	visual.add_child(mesh)

func _append_tube(surface: SurfaceTool, points: PackedVector3Array, radius: float) -> void:
	for segment: int in range(points.size() - 1):
		for side: int in range(9):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,1), Vector2i(1,0), Vector2i(0,0), Vector2i(0,1), Vector2i(1,1)]:
				var index: int = segment + corner.y
				var along: float = float(index) / float(points.size() - 1)
				var tangent: Vector3 = (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()
				var right: Vector3 = tangent.cross(Vector3.FORWARD).normalized()
				var back: Vector3 = tangent.cross(right).normalized()
				var angle: float = float(side + corner.x) / 9.0 * TAU
				var normal: Vector3 = right * cos(angle) + back * sin(angle)
				var r: float = radius * pow(1.0 - along * 0.96, 0.75) * (1.0 + 0.06 * sin(angle * 3.0 + along * 12.0))
				surface.set_normal(normal)
				surface.set_uv(Vector2(float(side + corner.x) / 9.0, along))
				surface.add_vertex(points[index] + normal * r)

func _fin_membrane(fin: Node3D, side: float) -> void:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: int in range(28):
		for row: int in range(10):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,1), Vector2i(1,0), Vector2i(0,0), Vector2i(0,1), Vector2i(1,1)]:
				var u: float = float(column + corner.x) / 28.0
				var v: float = float(row + corner.y) / 10.0
				var a: float = -0.65 + u * 1.5
				var length: float = 1.02 + 0.14 * cos(u * TAU * 4.0)
				var at: Vector3 = Vector3(side * (0.15 + cos(a) * v * length), 0.15 - sin(a) * v * length, 0.11 + sin(u * PI) * sin(v * PI) * 0.20)
				surface.set_uv(Vector2(u, v))
				surface.set_normal(Vector3(0, 0, -1))
				surface.add_vertex(at)
	var membrane: MeshInstance3D = MeshInstance3D.new()
	membrane.mesh = surface.commit()
	membrane.material_override = _silk(Color(0.19, 0.48, 0.48, 0.52), 0.09, true)
	membrane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fin.add_child(membrane)

func _shell_armor(stone: Material, pale: Material, bronze: Material) -> void:
	# Interlocking scalloped plates follow the torso's curvature, with ridged faces.
	for row: int in range(5):
		for column: int in range(5):
			var a: float = (float(column) - 2.0) * 0.39 + float(row % 2) * 0.10
			var at: Vector3 = Vector3(sin(a) * 0.88, 1.30 + float(row) * 0.28, -0.62 * cos(a) - 0.10)
			var plate: MeshInstance3D = _shell(visual, at, Vector3(0.28, 0.32, 0.12), pale if (row + column) % 4 == 0 else stone)
			plate.rotation.y = -a
	# Shell epaulettes break up the ball-joint shoulders.
	for side: int in range(_arms.size()):
		var arm: Node3D = _arms[side]
		var sign_side: float = -1.0 if side == 0 else 1.0
		for row: int in range(3):
			var shell: MeshInstance3D = _shell(arm, Vector3(sign_side * (0.18 + float(row) * 0.02), -0.08 - float(row) * 0.17, -0.20), Vector3(0.38 - row * 0.025, 0.35, 0.17), pale if row == 0 else stone)
			shell.rotation.z = sign_side * 0.27
	# Worn bronze gorget and a pearl inset, all original geometry.
	var gorget: MeshInstance3D = _shell(visual, Vector3(0, 2.91, -0.55), Vector3(0.47, 0.28, 0.16), bronze)
	gorget.rotation.x = -0.18

func _shell(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(8):
		for column: int in range(16):
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,1), Vector2i(1,0), Vector2i(0,0), Vector2i(0,1), Vector2i(1,1)]:
				var u: float = float(column + corner.x) / 16.0
				var v: float = float(row + corner.y) / 8.0
				var a: float = (u - 0.5) * 2.7
				var width: float = sin(v * PI * 0.87) * 0.92 + 0.08
				var x: float = sin(a) * width
				var y: float = 0.7 - v * 1.55 + cos(a) * 0.08
				var z: float = -sin(v * PI) * cos(a) - sin(a * 7.0) * 0.06 * sin(v * PI)
				surface.set_uv(Vector2(u, v))
				surface.add_vertex(Vector3(x, y, z))
	surface.generate_normals()
	var shell: MeshInstance3D = MeshInstance3D.new()
	shell.mesh = surface.commit()
	shell.material_override = mat
	shell.position = at
	shell.scale = size
	parent.add_child(shell)
	return shell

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
