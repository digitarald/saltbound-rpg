extends Node
## Prerecorded performances only. No HTTP, microphone, or API key at runtime.
signal state_changed
signal speaking_changed(speaking: bool)

const MANIFEST := "res://assets/voice/manifest.json"
var actor := ""
var segment := ""
var occurrence := 0
var segment_duration := 0.0
var segment_time := 0.0
var intensity := 0.0
var progress := 0.0
var _cues: Dictionary = {}
var _jaw := PackedByteArray()
var _duration := 0.0
var _offset := 0.0
var _latency := 0.0
var current_key := ""
var enabled := true
var muted := false
var volume := 0.85
var paused := false
var speaking := false
var completed := false
var available := false
var _catalogue: Dictionary = {}
var _clips: Array = []
var _keys: Array[String] = []
var _index := 0
var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "DialoguePerformance"
	_player.bus = &"Dialogue"
	add_child(_player)
	_player.finished.connect(_next)
	_latency = AudioServer.get_output_latency()
	if FileAccess.file_exists(MANIFEST):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if value is Dictionary and value.get("schema") == 1 and value.get("scenes") is Dictionary:
			_catalogue = value.scenes
			_cues = value.get("cues", {})

# Sample the mix clock once for the subtitles, camera and character. A stalled
# video frame catches up to the spoken word without advancing any story state.
func sample() -> void:
	if not speaking:
		intensity = 0.0
		return
	var heard := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
	segment_time = clampf(heard, segment_time, segment_duration)
	progress = clampf((_offset + segment_time) / maxf(_duration, .001), 0.0, 1.0)
	# Lead the vowel slightly to allow the rig to ease the jaw into position.
	var frame := int((segment_time + .035) * 50.0)
	intensity = float(_jaw[frame]) / 255.0 if frame < _jaw.size() else 0.0

func has_recordings() -> bool:
	return not _catalogue.is_empty()

func audible(key: String) -> bool:
	return enabled and not muted and volume > 0 and _catalogue.has(key)

func duration() -> float:
	return _duration

func configure(settings: Dictionary) -> void:
	enabled = bool(settings.get("voice_enabled", true))
	muted = bool(settings.get("muted", false))
	var level: Variant = settings.get("voice_volume", 0.85)
	volume = clampf(float(level), 0.0, 1.0) if (level is float or level is int) and is_finite(float(level)) else 0.85
	_player.volume_db = linear_to_db(maxf(volume, 0.0001))
	# Muting suspends the take instead of allowing unheard dialogue to run ahead.
	_sync_pause()

func present(key: String, resume_existing: bool = false) -> void:
	present_parts([key], resume_existing)

## Selected replies and ending paragraphs share a single replay / skip transport.
func present_parts(keys: Array, resume_existing := false) -> void:
	if resume_existing and not _keys.is_empty() and not keys.is_empty() and _keys.front() == keys.front():
		set_paused(false)
		return
	stop()
	# Validate the whole sequence before starting. A missing paragraph must
	# never hide unrecorded text behind a successful first paragraph.
	var clips := []
	for key: String in keys:
		var sequence: Variant = _catalogue.get(key, [])
		if not sequence is Array or sequence.is_empty(): return
		for path: Variant in sequence:
			if not path is String or path.get_base_dir() != "res://assets/voice" or not ResourceLoader.exists(path):
				return
			clips.append(path)
	for key: String in keys:
		for path: String in _catalogue[key]:
			_keys.append(key)
			_duration += float(_cues.get(path, {}).get("seconds", 0.0))
	_clips = clips
	available = not _clips.is_empty()
	if available:
		_next()
	state_changed.emit()

func replay() -> void:
	if not available:
		return
	_player.stop()
	paused = false
	completed = false
	_index = 0
	_offset = 0.0
	progress = 0.0
	_next()

func stop() -> void:
	if is_instance_valid(_player):
		_player.stop()
		_player.stream = null
	_clips.clear()
	_keys.clear()
	_duration = 0.0
	_offset = 0.0
	progress = 0.0
	_clear_segment()
	_index = 0
	paused = false
	available = false
	completed = false
	current_key = ""
	_set_speaking(false)
	state_changed.emit()

func skip() -> void:
	_player.stop()
	completed = false
	_index = _clips.size()
	_clear_segment()
	_set_speaking(false)
	state_changed.emit()

func set_paused(value: bool) -> void:
	paused = value
	_sync_pause()

func _sync_pause() -> void:
	_player.stream_paused = paused or muted or not enabled or volume <= 0.0
	_set_speaking(_player.playing and not _player.stream_paused)
	state_changed.emit()

func _next() -> void:
	if _index >= _clips.size():
		progress = 1.0
		completed = true
		_clear_segment()
		_set_speaking(false)
		state_changed.emit()
		return
	if _index > 0: _offset += segment_duration
	var path: String = _clips[_index]
	current_key = _keys[_index]
	var stream: AudioStream = load(path) as AudioStream
	_index += 1
	if stream == null:
		skip()
		return
	var cue: Dictionary = _cues.get(path, {})
	actor = str(cue.get("actor", "")).capitalize()
	segment = cue.get("text", "")
	# The elders repeat one another. Remember which reading this is even
	# when the journal or a subtitle toggle rebuilds the conversation pane.
	occurrence = 0
	for i in _index - 1:
		if _cues.get(_clips[i], {}).get("text", "") == segment: occurrence += 1
	segment_duration = float(cue.get("seconds", stream.get_length()))
	segment_time = 0.0
	intensity = 0.0
	_jaw = Marshalls.base64_to_raw(cue.jaw) if cue.has("jaw") else PackedByteArray()
	_player.stream = stream
	_player.play()
	_sync_pause()

func _clear_segment() -> void:
	actor = ""
	segment = ""
	occurrence = 0
	segment_duration = 0.0
	segment_time = 0.0
	intensity = 0.0
	_jaw.clear()

func _set_speaking(value: bool) -> void:
	if speaking == value:
		return
	speaking = value
	speaking_changed.emit(value)
