extends MeshInstance3D
## The promise court under water. It comes up when Thessa breaks three of her
## chains, stays while she fights, and leaves when she kneels.
const Topography = preload("res://content/topography.gd")
const CENTER := Vector2(0, -45)
const DEEP := .34
const REACH := 14.5
var level := 0.0
var _goal := 0.0
var _pace := .25
var _floor := 0.0
var _surface: ShaderMaterial

func _ready() -> void:
	name = "CourtTide"
	_floor = Topography.surface(CENTER.x, CENTER.y)
	mesh = _shape()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface = ShaderMaterial.new()
	_surface.shader = load("res://assets/shaders/court_water.gdshader")
	_surface.set_shader_parameter("water_detail", load("res://assets/nacre/water_detail.png"))
	material_override = _surface
	visible = false

## Water fills the court to its edge: out to rising ground, or to where the
## terrace falls away.
func _shape() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rays := 96
	var steps := 18
	for i in rays + 1:
		var a := TAU * i / rays
		var way := Vector2(sin(a), cos(a))
		var out := 2.0
		while out < REACH:
			var at := CENTER + way * (out + .25)
			var lift := Topography.surface(at.x, at.y) - _floor
			if lift > DEEP + .05 or lift < -.30: break
			out += .25
		for s in steps + 1:
			var r := out * s / steps
			var p := CENTER + way * r
			st.set_color(Color(1, smoothstep(1.3, 0.0, out - r), 0))
			st.add_vertex(Vector3(p.x, _floor, p.y))
	for i in rays:
		for s in steps:
			var q := i * (steps + 1) + s
			for index: int in [q, q + steps + 1, q + 1, q + 1, q + steps + 1, q + steps + 2]: st.add_index(index)
	st.generate_normals()
	return st.commit()

func rise(seconds: float) -> void: _go(DEEP, seconds)
func drain(seconds: float) -> void: _go(0.0, seconds)

func _go(to: float, seconds: float) -> void:
	# Scene skips and resets settle the water instantly, without a second surge.
	if seconds > 0.0 and to != _goal and to != level:
		var at := Vector3(CENTER.x, _floor + level, CENTER.y)
		get_tree().call_group("soundscape", "emit_at", "court_fill" if to > level else "court_drain", at)
	_goal = to
	_pace = DEEP / maxf(seconds, .001)
	if seconds <= 0.0: level = to
	_apply()

func _process(delta: float) -> void:
	if level == _goal: return
	level = move_toward(level, _goal, _pace * delta)
	_apply()

func _apply() -> void:
	visible = level > .01
	position.y = level
	_surface.set_shader_parameter("fill", level / DEEP)

## How deep somebody standing here is wading.
func depth(at: Vector3) -> float:
	if level <= 0.0 or Vector2(at.x, at.z).distance_to(CENTER) > REACH: return 0.0
	return clampf(_floor + level - at.y, 0.0, DEEP)
