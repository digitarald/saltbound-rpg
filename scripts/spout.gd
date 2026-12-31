extends Node3D
## Columns of water that come up where the hero is standing, one after another.
## Each shows its circle first; keep moving and none of them ever arrives.
const Effects = preload("res://scripts/fx.gd")
const TELEGRAPH: Shader = preload("res://assets/shaders/telegraph.gdshader")
const Topography = preload("res://content/topography.gd")
const RADIUS := 1.75
const WARNING := 1.0
const COUNT := 3
const APART := .62
var source: Node3D
var target: Node3D
var damage := 15.0
var wait := 0.0
var spent := false
var _age := 0.0
var _placed := false
var _tell: ShaderMaterial

static func chase(from: Node3D, to: Node3D, amount: float) -> void:
	for i in COUNT:
		var spout: Node3D = new()
		spout.source = from
		spout.target = to
		spout.damage = amount
		spout.wait = i * APART
		from.get_parent().add_child(spout)

func _ready() -> void:
	name = "Spout"
	add_to_group("waves")

func _place() -> void:
	_placed = true
	# A step ahead of a runner, right under somebody who stands still.
	var lead: Vector3 = target.velocity * Vector3(1, 0, 1) * .28
	global_position = target.global_position + lead
	global_position.y = Topography.surface(global_position.x, global_position.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, .4, .75, .9, .96, 1.0]
	for ring: float in rings:
		for i in 41:
			var a := TAU * i / 40.0
			var at := Vector3(sin(a), 0, cos(a)) * ring * RADIUS
			at.y = clampf(Topography.surface(global_position.x + at.x, global_position.z + at.z) - global_position.y, -.6, .6) + .09
			st.set_uv(Vector2(i / 40.0, ring))
			st.set_uv2(Vector2(RADIUS * (1.0 - ring), 0))
			st.add_vertex(at)
	for r in rings.size() - 1:
		for i in 40:
			var q := r * 41 + i
			for index: int in [q, q + 41, q + 1, q + 1, q + 41, q + 42]: st.add_index(index)
	var circle := MeshInstance3D.new()
	circle.mesh = st.commit()
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tell = ShaderMaterial.new()
	_tell.shader = TELEGRAPH
	_tell.set_shader_parameter("tint", Color("#ffbf45"))
	_tell.set_shader_parameter("heavy", 1.0)
	_tell.set_shader_parameter("still", 1.0 if Effects.reduced_motion(get_parent()) else 0.0)
	circle.material_override = _tell
	# The water must not hide the warning.
	circle.position.y = float(source.get_meta("water", 0.0)) if is_instance_valid(source) else 0.0
	add_child(circle)
	# The three circles overlap. Give each its own warning at the fixed mark.
	get_tree().call_group("soundscape", "emit_at", "spout_warn", circle.global_position, WARNING)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target): queue_free(); return
	if not bool(target.get("enabled")): return
	if wait > 0.0:
		wait -= delta
		return
	if not _placed: _place()
	_age += delta
	_tell.set_shader_parameter("progress", clampf(_age / WARNING, 0.0, 1.0))
	if spent or _age < WARNING: return
	spent = true
	get_tree().call_group("soundscape", "emit_at", "spout_burst", global_position + Vector3.UP * .8)
	Effects.gift(get_parent(), global_position, 0, RADIUS)
	for i in 4: Effects.burst(get_parent(), global_position + Vector3.UP * (.3 + i * .7), Color("bff6ea"), 16)
	var gap := target.global_position - global_position
	if Vector2(gap.x, gap.z).length() < RADIUS and absf(gap.y) < 1.6: target.take_damage(damage, global_position, source, false)
	queue_free()

## Seconds until it breaks the surface.
func arrives_in(_at: Vector3) -> float: return maxf(0.0, wait) + WARNING - _age
