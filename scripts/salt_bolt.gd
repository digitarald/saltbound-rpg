extends Node3D
## A cantor's note, given a body. It can be dodged, blocked by stone, or turned
## back on the singer with a parry.
const Effects = preload("res://scripts/fx.gd")
const SPEED := 10.5
const LIFE := 2.6
const RADIUS := 0.62
var target: Node3D
var singer: Node3D
var heading := Vector3.FORWARD
var damage := 13.0
var returned := false
var _age := 0.0
var _tail: Array[MeshInstance3D] = []

static func launch(from: Node3D, at: Vector3, to: Node3D, amount: float, color: Color) -> Node3D:
	var bolt: Node3D = new()
	bolt.singer = from
	bolt.target = to
	bolt.damage = amount
	from.get_parent().add_child(bolt)
	bolt.global_position = at
	bolt.heading = (to.global_position + Vector3.UP * 1.05 - at).normalized()
	bolt._build(color)
	bolt.get_tree().call_group("soundscape", "emit_at", "cantor_strike", at)
	bolt._sound()
	return bolt

func _build(color: Color) -> void:
	name = "SaltBolt"
	add_to_group("bolts")
	var ball := SphereMesh.new()
	ball.radius = .15
	ball.height = .30
	ball.radial_segments = 16
	ball.rings = 8
	for i in 6:
		var bead := Effects._mesh(self, ball, Effects._material(Color(color * (2.0 - i * .2), .95 - i * .15), 0.0))
		bead.top_level = true
		bead.global_position = global_position
		bead.scale = Vector3.ONE * (1.0 - i * .13)
		_tail.append(bead)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 4.0
	add_child(light)

func _physics_process(delta: float) -> void:
	# It waits with the fight: pausing, a journal or a scene stops the note.
	if not is_instance_valid(target) or not (returned or bool(target.get("enabled"))):
		if not is_instance_valid(target) or bool(target.get("dead")): _break()
		return
	if returned and is_instance_valid(singer) and not bool(singer.get("enabled")) and not bool(singer.get("dead")): return
	_age += delta
	if _age > LIFE: _break(); return
	var aim := target.global_position + Vector3.UP * 1.05 - global_position
	# A gentle lean toward its mark; a sidestep still beats it.
	heading = heading.slerp(aim.normalized(), clampf(delta * (6.0 if returned else .55), 0.0, 1.0)).normalized()
	var step := heading * SPEED * (1.7 if returned else 1.0) * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step, 1)
	query.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): _break(); return
	global_position += step
	_sound()
	var gap := target.global_position + Vector3.UP * 1.05 - global_position
	if Vector2(gap.x, gap.z).length() < RADIUS and absf(gap.y) < 1.25:
		if returned:
			target.receive_hit(60.0, global_position - heading, .6)
			_break()
		elif target.take_damage(damage, global_position - heading, self, true) != "evaded":
			if not returned: _break()
		else: set_physics_process(false); _break()

func _process(delta: float) -> void:
	var lead := global_position
	for i in _tail.size():
		var bead := _tail[i]
		bead.global_position = lead if i == 0 else bead.global_position.lerp(lead, 1.0 - exp(-delta * 26.0))
		lead = bead.global_position

func parried(by: Vector3) -> void:
	returned = true
	_age = 0.0
	if not is_instance_valid(singer) or bool(singer.get("dead")): _break(); return
	target = singer
	heading = (singer.global_position + Vector3.UP - by).normalized()
	get_tree().call_group("soundscape", "emit_at", "bolt_reflect", global_position)
	_sound()

func _sound() -> void:
	get_tree().call_group("soundscape", "follow", self, "bolt_return" if returned else "bolt", global_position)

func _exit_tree() -> void:
	# Clearing a fight also removes bolts, without playing a false impact.
	get_tree().call_group("soundscape", "unfollow", self)

func _break() -> void:
	if is_queued_for_deletion(): return
	get_tree().call_group("soundscape", "emit_at", "bolt_break", global_position)
	Effects.burst(get_parent(), global_position, Color("d8f7c4"), 10)
	queue_free()
