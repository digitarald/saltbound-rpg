extends Node
## Weather as storytelling. One baked sky serves every hour; light, haze and
## cloud cover move around it without re-baking reflections mid-scene.
signal lightning

var wind: float:
	get: return _state.wind

const MOODS := {
	"evening": {"sun":2.05, "sun_color":Color(1.0,.83,.63), "ambient":1.45, "sky":1.0, "far":Color(.46,.57,.68), "near":Color(1.02,.70,.43), "storm":0.0, "fog":Color(.60,.66,.70), "density":.0022, "wind":1.0},
	# The day goes as the truth comes out: scripts/main.gd counts the hours.
	"gloaming": {"sun":1.25, "sun_color":Color(1.0,.62,.42), "ambient":1.02, "sky":.62, "far":Color(.30,.32,.48), "near":Color(.96,.46,.30), "storm":0.0, "fog":Color(.36,.36,.46), "density":.0030, "wind":.9, "night":.28, "toward":Vector3(-.86,.24,.45)},
	"nightfall": {"sun":.96, "sun_color":Color(.60,.72,1.0), "ambient":.78, "sky":.55, "far":Color(.115,.155,.255), "near":Color(.20,.24,.36), "storm":0.0, "fog":Color(.12,.16,.25), "density":.0034, "wind":.8, "night":.86, "toward":MOON},
	"night": {"sun":1.08, "sun_color":Color(.60,.75,1.0), "ambient":.74, "sky":.62, "far":Color(.075,.115,.195), "near":Color(.15,.21,.32), "storm":0.0, "fog":Color(.08,.12,.19), "density":.0036, "wind":.8, "night":1.0, "toward":MOON},
	"flood": {"sun":1.05, "sun_color":Color(.55,.74,1.0), "ambient":.98, "sky":.50, "far":Color(.055,.095,.150), "near":Color(.13,.20,.27), "storm":.62, "fog":Color(.05,.10,.15), "density":.0070, "wind":2.2, "night":1.0, "toward":MOON},
	"storm": {"sun":.85, "sun_color":Color(.66,.78,.95), "ambient":1.05, "sky":.66, "far":Color(.17,.24,.30), "near":Color(.40,.42,.44), "storm":.88, "fog":Color(.20,.27,.32), "density":.0060, "wind":2.0},
	"unbound": {"sun":1.15, "sun_color":Color(1.0,.56,.36), "ambient":.95, "sky":.60, "far":Color(.17,.15,.20), "near":Color(.92,.34,.16), "storm":.90, "fog":Color(.30,.20,.20), "density":.0060, "wind":2.5},
	"dawn": {"sun":1.70, "sun_color":Color(1.0,.74,.62), "ambient":1.50, "sky":.98, "far":Color(.62,.60,.74), "near":Color(1.18,.76,.62), "storm":.10, "fog":Color(.72,.66,.72), "density":.0030, "wind":.55},
}
const DAY := Vector3(-.7925,.4458,.4161)
const MOON := Vector3(.42,.52,.744)
var environment: Environment
var sun: DirectionalLight3D
var current := "evening"
var _state: Dictionary = full("evening")
var _from: Dictionary = {}
var _time := 0.0
var _span := 0.0
var _flash := 0.0
var _drift := 0.0
var _toward := Vector3.ZERO
var _aimed := Vector3.ZERO

func setup(env: Environment, light: DirectionalLight3D) -> void:
	environment = env
	sun = light
	set_mood("evening", 0.0)

func set_mood(id: String, seconds: float) -> void:
	_aimed = Vector3.ZERO
	if id == current and seconds > 0.0: return
	current = id
	_from = _state.duplicate()
	_time = 0.0
	_span = seconds
	if seconds <= 0.0:
		_state = full(id)
		_apply()
	set_process(true)

## Every hour in full: a mood names only what it changes from broad day.
static func full(id: String) -> Dictionary:
	var mood: Dictionary = {"night":0.0, "toward":DAY}
	mood.merge(MOODS[id], true)
	return mood

## Swings the key light by hand, for nights that go by in a breath. The next
## mood takes it back.
func aim(toward: Vector3) -> void:
	_aimed = toward
	_apply()

## Lamps matter more once the light has gone.
func dark() -> float: return _state.night

## One soft sheet of distant lightning; never a strobe.
func flash(strength := 1.0) -> void:
	_flash = strength
	lightning.emit()
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	_flash = move_toward(_flash, 0.0, delta * 2.4)
	var t := 1.0 if _span <= 0.0 else smoothstep(0.0, _span, _time)
	var goal := full(current)
	for key: String in _state: _state[key] = goal[key] if t >= 1.0 or _from.is_empty() else lerp(_from[key], goal[key], t)
	# Sun and moon never slide across the sky: one goes down, one comes up.
	if t < 1.0 and not _from.is_empty() and (_from.toward as Vector3).angle_to(goal.toward) > .8:
		_state.toward = _from.toward if t < .5 else goal.toward
		_state.sun *= absf(t * 2.0 - 1.0)
	_apply()
	# Cloud keeps moving for as long as the weather holds.
	_drift = fmod(_drift + delta, 3600.0)
	RenderingServer.global_shader_parameter_set("storm_clock", _drift)
	if t >= 1.0 and _flash <= 0.0 and float(_state.storm) < .3 and float(_state.night) < .1: set_process(false)

func _apply() -> void:
	sun.light_energy = _state.sun + _flash * 1.6
	sun.light_color = (_state.sun_color as Color).lerp(Color(.80,.90,1.0), _flash * .7)
	environment.ambient_light_energy = _state.ambient + _flash * .5
	environment.background_energy_multiplier = _state.sky + _flash * .35
	environment.fog_light_color = _state.fog
	environment.fog_density = _state.density
	for pair in [["haze_far", _state.far], ["haze_sun", _state.near]]:
		var c: Color = pair[1]
		RenderingServer.global_shader_parameter_set(pair[0], Vector3(c.r, c.g, c.b))
	RenderingServer.global_shader_parameter_set("storm", _state.storm)
	RenderingServer.global_shader_parameter_set("night", _state.night)
	var toward: Vector3 = (_state.toward if _aimed == Vector3.ZERO else _aimed).normalized()
	if not toward.is_equal_approx(_toward):
		_toward = toward
		sun.basis = Basis.looking_at(-toward)
		RenderingServer.global_shader_parameter_set("sun_direction", toward)
	RenderingServer.global_shader_parameter_set("wind_strength", _state.wind)
