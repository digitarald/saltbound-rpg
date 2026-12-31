extends MeshInstance3D
## One person of Nacre. Playing a clip only moves numbers in the instance's
## uniforms; the shader reads the skeleton from a texture baked per body.
const Cast = preload("res://content/villagers.gd")
const SHADER: Shader = preload("res://assets/shaders/villager.gdshader")
const FOLDER := "res://assets/nacre/villagers/"
const TEXTURES := "res://assets/characters/textures/"
var id := ""
var clip := ""
var clock := 0.0
var speed := 1.0
var level := -1
var look := Vector2.ZERO
var wet_line := -99.0
var visibility := 1.0
var _clips: Dictionary = {}
var _lods: Array[Mesh] = []
var _from := 0.0
var _blend := 1.0
var _blend_time := .3
var _material: ShaderMaterial

func setup(who: String) -> void:
	id = who
	name = who.capitalize()
	var person: Dictionary = Cast.PEOPLE[who]
	var moves: Texture2D = load(FOLDER + "moves_%d.res" % person.body)
	_clips = moves.get_meta("clips")
	for i in 3: _lods.append(load(FOLDER + "%s_lod%d.res" % [who, i]))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("moves", moves)
	material.set_shader_parameter("skin_map", load(TEXTURES + "skin_%d_color.png" % person.body))
	material.set_shader_parameter("skin_detail", load(TEXTURES + "skin_%d_detail.png" % person.body))
	material.set_shader_parameter("relief_map", load(TEXTURES + "fabric_relief.png"))
	material.set_shader_parameter("head_pivot", moves.get_meta("head"))
	material.set_shader_parameter("tone", Color(person.tone))
	material.set_shader_parameter("hair_tone", Color(person.hair))
	material.set_shader_parameter("dye_a", Color(person.a))
	material.set_shader_parameter("dye_b", Color(person.b))
	material.set_shader_parameter("age", person.age)
	if person.has("iris"): material.set_shader_parameter("iris", Color(person.iris))
	_material = material
	material_override = material
	scale = Vector3.ONE * float(person.scale)
	set_level(0)

func set_level(next: int) -> void:
	if next == level: return
	level = next
	mesh = _lods[next]
	cast_shadow = SHADOW_CASTING_SETTING_ON if next < 2 else SHADOW_CASTING_SETTING_OFF

## How strongly the sea answers through her: 0 for everyone else, always.
func set_tide(amount: float) -> void: _material.set_shader_parameter("tide", amount)

## Marble climbs a person from the ground up; `line` is how high it has got.
func set_stone(line: float) -> void: _material.set_shader_parameter("stone_line", line)

func has_clip(which: String) -> bool: return _clips.has(which)
func length() -> float: return _clips[clip][1] / _clips[clip][2]

func play(which: String, blend := .3, start := 0.0) -> void:
	if which == clip: return
	_from = row() if clip != "" else 0.0
	_blend = 0.0 if clip != "" and blend > 0.0 else 1.0
	_blend_time = maxf(blend, .01)
	clip = which
	clock = start

func row() -> float:
	var c: Array = _clips[clip]
	return c[0] + minf(fposmod(clock * float(c[2]), c[1]), c[1] - .001)

func advance(delta: float) -> void:
	clock += delta * speed
	_blend = minf(1.0, _blend + delta / _blend_time)
	set_instance_shader_parameter("pose", Vector4(_from, row(), smoothstep(0.0, 1.0, _blend), visibility))
	set_instance_shader_parameter("gaze", Vector4(look.x, look.y, 0.0, wet_line))
