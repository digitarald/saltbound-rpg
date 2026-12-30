extends Node
## Weather as storytelling. One baked sky serves every hour; light, haze and
## cloud cover move around it without re-baking reflections mid-scene.
const MOODS := {
	"evening": {"sun":2.05, "sun_color":Color(1.0,.83,.63), "ambient":1.45, "sky":1.0, "far":Color(.46,.57,.68), "near":Color(1.02,.70,.43), "storm":0.0, "fog":Color(.60,.66,.70), "density":.0022, "wind":1.0},
	"storm": {"sun":.85, "sun_color":Color(.66,.78,.95), "ambient":1.05, "sky":.66, "far":Color(.17,.24,.30), "near":Color(.40,.42,.44), "storm":.88, "fog":Color(.20,.27,.32), "density":.0060, "wind":2.0},
	"unbound": {"sun":1.15, "sun_color":Color(1.0,.56,.36), "ambient":.95, "sky":.60, "far":Color(.17,.15,.20), "near":Color(.92,.34,.16), "storm":.90, "fog":Color(.30,.20,.20), "density":.0060, "wind":2.5},
	"dawn": {"sun":1.70, "sun_color":Color(1.0,.74,.62), "ambient":1.50, "sky":.98, "far":Color(.62,.60,.74), "near":Color(1.18,.76,.62), "storm":.10, "fog":Color(.72,.66,.72), "density":.0030, "wind":.55},
}
var environment: Environment
var sun: DirectionalLight3D
var current := "evening"
var _state: Dictionary = MOODS.evening.duplicate()
var _from: Dictionary = {}
var _time := 0.0
var _span := 0.0
var _flash := 0.0
var _drift := 0.0

func setup(env: Environment, light: DirectionalLight3D) -> void:
	environment = env
	sun = light
	set_mood("evening", 0.0)

func set_mood(id: String, seconds: float) -> void:
	if id == current and seconds > 0.0: return
	current = id
	_from = _state.duplicate()
	_time = 0.0
	_span = seconds
	if seconds <= 0.0:
		_state = MOODS[id].duplicate()
		_apply()
	set_process(true)

## One soft sheet of distant lightning; never a strobe.
func flash(strength := 1.0) -> void:
	_flash = strength
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	_flash = move_toward(_flash, 0.0, delta * 2.4)
	var t := 1.0 if _span <= 0.0 else smoothstep(0.0, _span, _time)
	for key: String in _state:
		_state[key] = MOODS[current][key] if t >= 1.0 or _from.is_empty() else lerp(_from[key], MOODS[current][key], t)
	_apply()
	# Cloud keeps moving for as long as the weather holds.
	_drift = fmod(_drift + delta, 3600.0)
	RenderingServer.global_shader_parameter_set("storm_clock", _drift)
	if t >= 1.0 and _flash <= 0.0 and float(_state.storm) < .3: set_process(false)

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
	RenderingServer.global_shader_parameter_set("wind_strength", _state.wind)
