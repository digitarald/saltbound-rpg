extends RefCounted
## Sustained sources live outside the impact pool. Projectiles can cross a
## crowded fight without losing their sound to a new footstep.
const Bank = preload("res://content/sound_bank.gd")
const Map = preload("res://scripts/nacre/acoustics.gd")
const MANIFEST := "res://assets/voice/manifest.json"

var parent: Node
var loops: Dictionary = {}
var moving: Dictionary = {}
var fire: AudioStreamPlayer3D
var speech: AudioStreamPlayer3D
var _speaker: Node3D
var _lines: Dictionary = {}
var _voice_level := .85
var _paused := false

func setup(host: Node) -> void:
	parent = host
	for spec: Array in Bank.LOOPS.values():
		if not loops.has(spec[0]):
			loops[spec[0]] = load(Bank.ROOT + spec[0] + ".ogg")
	fire = _player(&"Ambience", Bank.LOOPS.fire[2])
	fire.global_position = Map.campfire()
	fire.max_distance = 17.0
	fire.stream = loops.fire
	speech = _player(&"Dialogue", 8.0)
	speech.panning_strength = .62
	speech.max_distance = 35.0
	speech.finished.connect(stop_line)
	if FileAccess.file_exists(MANIFEST):
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if manifest is Dictionary: _lines = manifest.get("scenes", {})

func _player(bus: StringName, radius: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.unit_size = radius
	p.max_db = 0
	p.panning_strength = .85
	parent.add_child(p)
	return p

func configure(settings: Dictionary) -> void:
	var level: Variant = settings.get("voice_volume", .85)
	if not (level is float or level is int) or not is_finite(level): level = .85
	_voice_level = clampf(level, 0.0, 1.0) if settings.get("voice_enabled", true) else 0.0
	speech.volume_db = linear_to_db(maxf(.0001, _voice_level))
	if _voice_level == 0: stop_line()

func remark(who: Node3D, line: String) -> float:
	stop_line()
	if _voice_level <= 0 or not is_instance_valid(who): return 0.0
	var sequence: Array = _lines.get(line.sha256_text(), [])
	if sequence.size() != 1: return 0.0
	var path: String = sequence[0]
	if path.get_base_dir() != "res://assets/voice" or not ResourceLoader.exists(path): return 0.0
	speech.stream = load(path)
	if not speech.stream: return 0.0
	_speaker = who
	speech.global_position = who.to_global(Vector3.UP * 1.5)
	speech.play()
	return speech.stream.get_length()

func stop_line() -> void:
	if _speaker != null or speech.stream:
		speech.stream_paused = false
		speech.stop()
		speech.stream = null
	_speaker = null

func follow(body: Node3D, key: String, at: Vector3, gain: float) -> void:
	if _paused or not is_instance_valid(body) or not Bank.LOOPS.has(key): return
	var spec: Array = Bank.LOOPS[key]
	var id := body.get_instance_id()
	var p: AudioStreamPlayer3D = moving.get(id)
	if p == null:
		p = _player(&"Effects", spec[2])
		moving[id] = p
		# A skipped scene can remove an owner before its next physics tick.
		var remove := _release.bind(id)
		if not body.tree_exiting.is_connected(remove):
			body.tree_exiting.connect(remove, CONNECT_ONE_SHOT)
	p.global_position = at
	p.set_meta("sustained", key in Bank.SUSTAINED)
	p.bus = &"Ambience" if key == "wall" else &"Effects"
	p.unit_size = spec[2]
	p.pitch_scale = lerpf(.84, 1.13, gain) if key == "wall" else spec[3]
	p.volume_db = spec[1] + linear_to_db(maxf(.0001,gain))
	if p.stream != loops[spec[0]]:
		p.stream = loops[spec[0]]
		p.play()

func unfollow(body: Node3D) -> void:
	if is_instance_valid(body): _release(body.get_instance_id())

func _release(id: int) -> void:
	var player: AudioStreamPlayer3D = moving.get(id)
	if player:
		player.stop()
		player.stream = null
		player.queue_free()
		moving.erase(id)

func pause(value: bool) -> void:
	if value == _paused: return
	_paused = value
	for p: AudioStreamPlayer3D in moving.values() + [speech,fire]:
		if p.playing or p.stream_paused: p.stream_paused = value

func leave_play(keep_sustained := false) -> void:
	for id: int in moving.keys():
		if keep_sustained and moving[id].get_meta("sustained", false): continue
		_release(id)
	stop_line()

func update(refuge: bool, at: Vector3, duck: float) -> void:
	if _paused: return
	if speech.stream != null:
		if is_instance_valid(_speaker): speech.global_position = _speaker.to_global(Vector3.UP * 1.5)
		else: stop_line()
	if refuge and at.distance_squared_to(fire.global_position) < 18.0 * 18.0:
		fire.volume_db = Bank.LOOPS.fire[1] + duck
		if not fire.playing: fire.play()
	elif fire.playing: fire.stop()

func reset() -> void:
	pause(false)
	leave_play()
	fire.stop()

func shutdown() -> void:
	reset()
	loops.clear()
	_lines.clear()
	parent = null
