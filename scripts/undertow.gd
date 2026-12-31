extends Node3D
## The front that rolls out when Thessa grounds the trident. It is only
## dangerous where the water visibly stands: at the crest, once.
const Effects = preload("res://scripts/fx.gd")
const Melee = preload("res://scripts/melee_contact.gd")
var source: Node3D
var target: Node3D
var reach := 12.0
var speed := 8.5
var damage := 18.0
var front := 0.4
var spent := false
var _walls: Array[ShaderMaterial] = []

static func release(from: Node3D, to: Node3D, move: Dictionary, amount: float) -> Node3D:
	var wave: Node3D = new()
	wave.source = from
	wave.target = to
	wave.reach = move.reach
	wave.speed = move.speed
	wave.damage = amount
	from.get_parent().add_child(wave)
	wave.global_position = from.global_position + Vector3.UP * .04
	wave._build()
	if is_instance_valid(to): wave._sound(to.global_position - wave.global_position)
	return wave

func _build() -> void:
	name = "Undertow"
	add_to_group("waves")
	var quiet := Effects.reduced_motion(get_parent())
	for layer in 1 if quiet else 2:
		var wall := MeshInstance3D.new()
		wall.mesh = Effects._surge_wall()
		wall.custom_aabb = AABB(Vector3(-reach, -1, -reach) * 1.3, Vector3(reach * 2.6, 6, reach * 2.6))
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.rotation.y = layer * 2.0
		var material := ShaderMaterial.new()
		material.shader = Effects.SURGE
		material.set_shader_parameter("element", 0)
		material.set_shader_parameter("radius", _span() * (1.0 if layer == 0 else .90))
		material.set_shader_parameter("height", (1.7 if layer == 0 else 1.0) * (.6 if quiet else 1.0))
		wall.material_override = material
		add_child(wall)
		_walls.append(material)
	_shape()

func _span() -> float: return reach * 1.14

func _shape() -> void:
	# Invert the shader's ease so the crest moves at an even, readable pace.
	var out := clampf((front / _span() - .10) / .90, 0.0, .999)
	for material in _walls: material.set_shader_parameter("progress", 1.0 - pow(1.0 - out, 1.0 / 2.6))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target): queue_free(); return
	if not bool(target.get("enabled")): return
	var before := front
	front += speed * delta
	_shape()
	var gap := target.global_position - global_position
	var distance := Vector2(gap.x, gap.z).length()
	_sound(gap)
	if not spent and distance >= before - .2 and distance <= front + .2 and absf(gap.y) < 1.6:
		spent = true
		if not is_instance_valid(source) or Melee.has_clear_path(source, target):
			target.take_damage(damage, global_position, source, false)
	if front >= reach: queue_free()

func _sound(offset: Vector3) -> void:
	# Sound the point on the ring nearest the player. The camera trails the
	# hero, so use the hero's actual crossing to peak the rushing water.
	offset.y = 0.0
	var at := global_position + offset.normalized() * front + Vector3.UP * .7
	var seconds := _seconds_to(offset.length())
	var gain := .38 + .62 * (1.0 - smoothstep(.0, .62, seconds))
	gain *= 1.0 - smoothstep(.0, .44, -seconds)
	get_tree().call_group("soundscape", "follow", self, "crest", at, gain)

func _exit_tree() -> void:
	get_tree().call_group("soundscape", "unfollow", self)

## Seconds until the crest meets somebody standing there; negative once past.
func arrives_in(at: Vector3) -> float:
	return _seconds_to(Vector2(at.x - global_position.x, at.z - global_position.z).length()) if not spent else -1.0

func _seconds_to(distance: float) -> float:
	return (distance - front) / speed
