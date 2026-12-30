extends Node
## Local assets only. The director supplies game state, never audio timing.
const Bank = preload("res://content/sound_bank.gd")
const Map = preload("res://scripts/nacre/acoustics.gd")
const Island = preload("res://content/island.gd")
const SILENT := -80.0
const CONTROLS := {"Music":"music_volume", "Ambience":"ambience_volume", "Effects":"effects_volume"}
const POINT_COUNT := 16
const UI_COUNT := 5

var _started := false
var _muted := false
var _dialogue_active := false
var _dialogue_duck := 0.0
var _track := "beacon"
var _mode := "title"
var _last_place := Island.ARRIVAL
var _danger_hold := 0.0
var _open_sea := false
var _quiet := false
var _paused := false
var _score: Dictionary = {}
var _beds: Dictionary = {}
var _mix: Dictionary = {}
var _gains: Dictionary = {}
var _clips: Dictionary = {}
var _last_variant: Dictionary = {}
var _spot_at := Map.sources()
var _spot_wait: Dictionary = {}
var _times: Dictionary = {}
var _points: Array[AudioStreamPlayer3D] = []
var _accents: Array[AudioStreamPlayer] = []
var _signal_player: AudioStreamPlayer
var _random := RandomNumberGenerator.new()

func start() -> void:
	if _started: return
	_started = true
	_random.randomize()
	for key: String in Bank.clips():
		_clips[key] = load(Bank.ROOT + "foley/" + key + ".wav")
	for key: String in Bank.MUSIC:
		_score[key] = _loop(key, &"Music")
	for key: String in Bank.BEDS:
		_beds[key] = _loop(key, &"Ambience")
	for i in POINT_COUNT:
		var emitter := AudioStreamPlayer3D.new()
		emitter.name = "Point%d" % i
		emitter.unit_size = 6.0
		emitter.max_db = 0.0
		emitter.panning_strength = .88
		# Keep close contact consistent when the orbit camera meets a wall.
		emitter.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(emitter)
		_points.append(emitter)
	for i in UI_COUNT:
		var player := AudioStreamPlayer.new()
		player.bus = &"Effects"
		add_child(player)
		_accents.append(player)
	_signal_player = AudioStreamPlayer.new()
	_signal_player.bus = &"Music"
	add_child(_signal_player)
	reset_scene()
	set_muted(_muted)

func _loop(key: String, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = key.capitalize()
	player.bus = bus
	player.volume_db = SILENT
	player.stream = load(Bank.ROOT + key + ".ogg")
	add_child(player)
	_gains[key] = 0.0
	return player

func reset_scene() -> void:
	_track = "beacon"
	_mode = "title"
	_danger_hold = 0.0
	_open_sea = false
	_quiet = false
	_paused = false
	_times.clear()
	_last_place = Island.ARRIVAL
	_mix = Map.ambience(_last_place)
	for key: String in Bank.SPOTS:
		_spot_wait[key] = _random.randf_range(1.5, 6.0)
	for player in _points:
		player.stream_paused = false
		player.stop()
	for player in _accents: player.stop()
	_signal_player.stream_paused = false
	stop_signal()

func set_dialogue_active(value: bool) -> void:
	_dialogue_active = value

func configure(settings: Dictionary) -> void:
	for bus: String in CONTROLS:
		var level: Variant = settings.get(CONTROLS[bus], .8)
		if not (level is float or level is int) or not is_finite(level): level = .8
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(level, .0001, 1.0)))
		AudioServer.set_bus_mute(index, level <= 0)
	set_muted(bool(settings.get("muted", false)))

func set_muted(value: bool) -> void:
	_muted = value
	if not _started: return
	for player: AudioStreamPlayer in _score.values() + _beds.values():
		player.stream_paused = value
	if value:
		for player in _points:
			player.stream_paused = false
			player.stop()
		for player in _accents: player.stop()
	_signal_player.stream_paused = value or _paused

# Pause a sword mid-swing without silencing the menu. Keep the same music
# playhead under the journal, so opening it never restarts an encounter.
func direct(mode: String, at: Vector3, scene: String, flags: Dictionary, nearby: bool) -> void:
	if not _started: return
	var paused := mode in ["pause", "journal"]
	if _paused != paused:
		_paused = paused
		for p in _points:
			# A paused 3D stream reports playing=false in Godot.
			if p.playing or p.stream_paused: p.stream_paused = paused
		_signal_player.stream_paused = _muted or paused
	_mode = mode
	if _paused: return
	if scene != "arrival" or mode != "dialogue": stop_signal()
	if mode in ["title", "creator"]: at = Island.ARRIVAL
	if _last_place.distance_squared_to(at) > .09:
		_last_place = at
		_mix = Map.ambience(at)
	var released := flags.has("spared") and mode not in ["title", "creator"]
	var fallen: bool = flags.get("boss_defeated",false) and not released and mode == "play" and at.z < -32
	_open_sea = mode == "dialogue" and scene == "guardian_choice"
	_quiet = _open_sea or fallen or mode == "dead"
	if mode != "play" or released or fallen:
		_danger_hold = 0.0
	elif nearby:
		_danger_hold = 3.5
	if _quiet:
		_track = ""
	elif released or mode == "ending":
		_track = "after"
	elif mode == "play" and flags.get("hunt_started", false) and not flags.get("boss_defeated", false):
		_track = "oath"
	elif _danger_hold > 0.0 or (mode == "dialogue" and scene in ["altar","guardian"]):
		_track = "undertow"
	else:
		_track = "beacon"

func _process(delta: float) -> void:
	if not _started or _muted: return
	if not _paused: _danger_hold = maxf(0, _danger_hold - delta)
	_dialogue_duck = move_toward(_dialogue_duck, -9.0 if _dialogue_active else 0.0, delta * (60.0 if _dialogue_active else 18.0))
	var pause_trim := -10.0 if _paused else 0.0
	for key: String in _score:
		var rise := .66 if key in ["undertow", "oath"] else 1.8
		var fade := .38 if _quiet else 1.35
		var gain := move_toward(float(_gains[key]), 1.0 if key == _track else 0.0, delta / (rise if key == _track else fade))
		var trim := -5.0 if _mode in ["title", "ending", "creator"] else -8.0
		if key == "oath": trim += 2.5
		if _mode == "dialogue" and _track == "undertow": trim -= 3.0
		_mix_loop(_score[key], key, gain, trim + _dialogue_duck + pause_trim)
	for key: String in _beds:
		var target: float = _mix[key]
		# When the binding breaks, only the open water remains.
		if _open_sea: target = 1.0 if key == "surf" else 0.0
		var gain := move_toward(float(_gains[key]), target, delta / (.48 if _open_sea else 1.5))
		var level := -7.0 if _open_sea else float(Bank.BEDS[key])
		_mix_loop(_beds[key], key, gain, level + _dialogue_duck * (.42 if _open_sea else .72) + pause_trim)
	if _mode == "play" and not _quiet and _danger_hold == 0.0 and _track != "oath":
		_update_spots(delta)

func _mix_loop(player: AudioStreamPlayer, key: String, gain: float, trim: float) -> void:
	_gains[key] = gain
	if gain <= 0.0:
		if player.playing: player.stop()
		return
	player.volume_db = trim + linear_to_db(sin(gain * PI * .5))
	if not player.playing:
		# Ambience enters at a different point each time we revisit a region.
		var offset := _random.randf() * player.stream.get_length() if Bank.BEDS.has(key) else 0.0
		player.play(offset)

func _update_spots(delta: float) -> void:
	for key: String in Bank.SPOTS:
		if key == "chains" and _track == "after": continue
		var spec: Array = Bank.SPOTS[key]
		var at: Vector3 = _spot_at[key]
		if _last_place.distance_to(at) > float(spec[0]): continue
		_spot_wait[key] -= delta
		if _spot_wait[key] > 0.0: continue
		_spot_wait[key] = _random.randf_range(spec[1], spec[2])
		_point(key, at, spec[3], 0, _random.randf_range(.96, 1.04), &"Ambience")

func _allowed(key: String, milliseconds: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_times.get(key, -1000)) < milliseconds: return false
	_times[key] = now
	return true

func stop_signal() -> void:
	if is_instance_valid(_signal_player) and (_signal_player.playing or _signal_player.stream_paused):
		_signal_player.stop()

func cue(kind: String) -> void:
	if _muted or not _started or not Bank.ACCENTS.has(kind): return
	if not _allowed(kind, 95 if kind == "ui_focus" else 60): return
	var spec: Array = Bank.ACCENTS[kind]
	# The clapper is missing. Only the trace can sound this bell.
	if kind == "clue_bell":
		_point(spec[0], _spot_at.bell, spec[1], 2, spec[2], &"Effects")
		return
	var player := _signal_player
	if kind != "signal":
		# Reserve two independent slots for navigation. Clicking over a
		# discovery or turning a page cannot steal the end of its decay.
		if kind.begins_with("ui_"):
			player = _accents[0 if kind == "ui_focus" else 1]
		else:
			player = _accents[2]
			for i in range(2, _accents.size()):
				player = _accents[i]
				if not player.playing: break
	player.stream = _clips[spec[0]]
	player.bus = &"Music" if kind in ["signal","win"] else &"Effects"
	player.volume_db = spec[1]
	player.pitch_scale = spec[2]
	player.play()

func _variant(group: String) -> String:
	if not Bank.VARIANTS.has(group): return group
	var count: int = Bank.VARIANTS[group]
	var last: int = _last_variant.get(group, -1)
	var next := _random.randi_range(0, count - 1 if last < 0 else count - 2)
	if last >= 0 and next >= last: next += 1
	_last_variant[group] = next
	return "%s_%d" % [group, next]

func emit_at(kind: String, at: Vector3, strength: float = 1.0) -> void:
	if _muted or _paused or not _started or not Bank.CUES.has(kind): return
	var spec: Array = Bank.CUES[kind]
	var group: String = spec[0]
	var db: float = spec[1]
	if kind == "step":
		group = Map.surface(at)
		db += lerpf(-4.0, 2.0, smoothstep(1.2, 7.0, strength))
		if strength > 3.0 and _allowed("cloth", 630): emit_at("cloth", at + Vector3.UP)
	elif kind in ["hurt","wraith_hit","guardian_hit"]:
		db += lerpf(-4.0, .0, clampf(strength, 0.0, 1.0))
	var pitch := 1.0 + _random.randf_range(-spec[3], spec[3])
	if kind in ["guardian_windup", "guardian_strain"]:
		# The enemy passes the actual wind-up duration, including phase two.
		pitch *= _clips[group].get_length() / maxf(.1, strength * .965)
	_point(_variant(group), at, db, spec[2], pitch, &"Sanctuary" if at.z < -30.0 else &"Effects")

func _point(key: String, at: Vector3, db: float, priority: int, pitch: float, bus: StringName) -> void:
	var pick: AudioStreamPlayer3D
	var oldest := Time.get_ticks_msec() + 1
	var lowest := priority
	for player in _points:
		if not player.playing:
			pick = player
			break
		var rank: int = player.get_meta("priority", 0)
		var began: int = player.get_meta("began", 0)
		if rank < lowest or (rank == lowest and began < oldest):
			pick = player
			lowest = rank
			oldest = began
	if not pick: return
	pick.stop()
	pick.bus = bus
	pick.global_position = at
	pick.stream = _clips[key]
	pick.volume_db = db
	pick.pitch_scale = pitch
	pick.set_meta("priority", priority)
	pick.set_meta("began", Time.get_ticks_msec())
	pick.play()

func shutdown() -> void:
	_started = false
	for player: Node in get_children():
		player.stop()
		player.stream = null
		player.queue_free()
	_score.clear()
	_beds.clear()
	_points.clear()
	_accents.clear()
	_clips.clear()

func _exit_tree() -> void:
	if _started: shutdown()
