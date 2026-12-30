extends Node
## Self-contained original procedural score and sound design.
## PCM is generated once, then mixed by Godot's audio thread; no per-sample
## work occurs in _process. No network, imported recordings, or plugins.

const RATE: int = 22050
const SCORE_SECONDS: float = 16.0
const SURF_SECONDS: float = 8.0
const VOICE_COUNT: int = 8
const TWO_PI: float = TAU

var _started: bool = false
var _muted: bool = false
var _target_tension: float = 0.0
var _tension: float = 0.0
var _dialogue_active := false
var _dialogue_duck := 0.0
var _score: AudioStreamPlayer
var _surf: AudioStreamPlayer
var _threat: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _clips: Dictionary = {}


func start() -> void:
	if _started:
		return
	_started = true
	_score = _player(_make_score(), -18.5)
	_surf = _player(_make_surf(), -21.0)
	_threat = _player(_make_threat(), -60.0)
	for i: int in range(VOICE_COUNT):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "CueVoice%d" % i
		voice.volume_db = -13.0
		add_child(voice)
		_voices.append(voice)
	_build_cues()
	_score.play()
	_surf.play()
	_threat.play()
	set_muted(_muted)


func set_tension(value: float) -> void:
	_target_tension = clampf(value, 0.0, 1.0)


func set_dialogue_active(value: bool) -> void:
	_dialogue_active = value


func set_muted(value: bool) -> void:
	_muted = value
	if not _started:
		return
	for player: AudioStreamPlayer in [_score, _surf, _threat]:
		if is_instance_valid(player):
			player.stream_paused = value
	if value:
		for player: AudioStreamPlayer in _voices:
			player.stop()


func cue(kind: String) -> void:
	if not _started:
		start()
	if _muted or not _clips.has(kind) or _voices.is_empty():
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stop()
	voice.stream = _clips[kind]
	voice.pitch_scale = 1.0
	match kind:
		"hit":
			voice.volume_db = -12.0
		"attack", "dodge":
			voice.volume_db = -15.5
		"win", "clue":
			voice.volume_db = -13.0
		_:
			voice.volume_db = -14.0
	voice.play()


func _process(delta: float) -> void:
	if not _started:
		return
	_tension = move_toward(_tension, _target_tension, delta * 0.28)
	_dialogue_duck = move_toward(_dialogue_duck, -9.0 if _dialogue_active else 0.0, delta * (60.0 if _dialogue_active else 18.0))
	_score.volume_db = -18.5 - _tension * 5.5 + _dialogue_duck
	_surf.volume_db = -21.0 + _tension * 1.0 + _dialogue_duck * 0.7
	_threat.volume_db = -60.0 + _tension * 40.0 + _dialogue_duck


func _player(stream: AudioStreamWAV, level: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = level
	add_child(player)
	return player


func _pcm(samples: PackedFloat32Array, looping: bool = false) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var signed_value: int = int(clampf(samples[i], -0.96, 0.96) * 32767.0)
		bytes.encode_s16(i * 2, signed_value)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


func _make_score() -> AudioStreamWAV:
	var size: int = int(SCORE_SECONDS * RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(size)
	# Open fifths under a D-minor-pentatonic motif. All sustained oscillators
	# complete an integer number of cycles per loop for a seamless boundary.
	var frequencies: Array[float] = [146.8125, 220.0, 293.6875, 349.25]
	for i: int in range(size):
		var t: float = float(i) / float(RATE)
		var breathing: float = 0.62 + 0.13 * cos(TWO_PI * t / SCORE_SECONDS)
		var pad: float = 0.0
		for f: float in frequencies:
			pad += sin(TWO_PI * f * t) * 0.045
			pad += sin(TWO_PI * f * 2.0 * t) * 0.011
		samples[i] = pad * breathing
	var notes: Array = [
		[0.0, 587.33, 0.15], [2.0, 440.0, 0.11],
		[4.0, 523.25, 0.13], [5.5, 698.46, 0.10],
		[8.0, 587.33, 0.14], [10.0, 783.99, 0.10],
		[12.0, 698.46, 0.12], [14.0, 440.0, 0.11]
	]
	for note: Array in notes:
		_add_bell(samples, float(note[0]), float(note[1]), 3.2, float(note[2]), true)
	return _pcm(samples, true)


func _add_bell(samples: PackedFloat32Array, onset: float, frequency: float, duration: float, strength: float, wrap: bool = false) -> void:
	var offset: int = int(onset * RATE)
	var length: int = int(duration * RATE)
	for i: int in range(length):
		var t: float = float(i) / float(RATE)
		var attack: float = minf(t / 0.014, 1.0)
		var end_fade: float = clampf((duration - t) / 0.18, 0.0, 1.0)
		var env: float = attack * exp(-t * 1.75) * end_fade
		var bell: float = sin(TWO_PI * frequency * t)
		bell += 0.30 * sin(TWO_PI * frequency * 2.003 * t) * exp(-t * 1.9)
		bell += 0.10 * sin(TWO_PI * frequency * 3.997 * t) * exp(-t * 3.0)
		var index: int = offset + i
		if wrap:
			index = posmod(index, samples.size())
		elif index >= samples.size():
			break
		samples[index] += bell * env * strength


func _make_surf() -> AudioStreamWAV:
	var size: int = int(SURF_SECONDS * RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(size)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 90210
	var low: float = 0.0
	var body: float = 0.0
	for i: int in range(size):
		var t: float = float(i) / float(RATE)
		var noise: float = random.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.13)
		body = lerpf(body, low, 0.025)
		var wave: float = 0.38 + 0.24 * sin(TWO_PI * t / SURF_SECONDS - 1.0)
		wave += 0.08 * sin(TWO_PI * t * 3.0 / SURF_SECONDS)
		samples[i] = (low * 0.8 + body * 1.7) * wave
	_seam(samples, int(RATE * 0.20))
	return _pcm(samples, true)


func _make_threat() -> AudioStreamWAV:
	var seconds: float = 8.0
	var size: int = int(seconds * RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(size)
	for i: int in range(size):
		var t: float = float(i) / float(RATE)
		var pulse: float = pow(0.5 + 0.5 * sin(TWO_PI * t * 1.5), 6.0)
		var low: float = sin(TWO_PI * 55.0 * t) * 0.18
		low += sin(TWO_PI * 73.375 * t) * 0.085
		low += sin(TWO_PI * 110.0 * t) * (0.035 + pulse * 0.14)
		samples[i] = low * (0.6 + pulse * 0.4)
	return _pcm(samples, true)


func _seam(samples: PackedFloat32Array, crossfade: int) -> void:
	# A brief equal-power taper on both ends makes the noise loop click-free.
	# The surf's natural breathing masks the short soft trough.
	var size: int = samples.size()
	for i: int in range(crossfade):
		var weight: float = sin(float(i) / float(crossfade) * PI * 0.5)
		samples[i] *= weight
		samples[size - 1 - i] *= weight


func _build_cues() -> void:
	_clips["attack"] = _make_noise_cue(0.22, 1050.0, 170.0, 0.50, 2)
	_clips["dodge"] = _make_noise_cue(0.28, 380.0, 120.0, 0.40, 3)
	_clips["hit"] = _make_noise_cue(0.24, 120.0, 46.0, 0.65, 5)
	_clips["power"] = _make_chime([293.66, 440.0, 587.33], 1.1, 0.065, 0.26)
	_clips["clue"] = _make_chime([587.33, 698.46, 880.0], 1.8, 0.14, 0.22)
	_clips["interact"] = _make_chime([440.0, 587.33], 0.6, 0.055, 0.14)
	_clips["win"] = _make_chime([293.66, 440.0, 587.33, 698.46, 880.0], 3.0, 0.27, 0.22)
	_clips["death"] = _make_chime([293.66, 220.0, 146.83], 2.5, 0.32, 0.20)


func _make_chime(notes: Array, seconds: float, spacing: float, strength: float) -> AudioStreamWAV:
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	for i: int in range(notes.size()):
		_add_bell(samples, float(i) * spacing, float(notes[i]), maxf(0.1, seconds - float(i) * spacing), strength)
	return _pcm(samples)


func _make_noise_cue(seconds: float, high: float, low_frequency: float, strength: float, random_seed: int) -> AudioStreamWAV:
	var samples: PackedFloat32Array = PackedFloat32Array()
	var size: int = int(seconds * RATE)
	samples.resize(size)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed
	var smoothed: float = 0.0
	var phase: float = 0.0
	for i: int in range(size):
		var t: float = float(i) / float(RATE)
		var progress: float = t / seconds
		var env: float = sin(PI * progress) * exp(-progress * 3.0)
		var frequency: float = lerpf(high, low_frequency, progress)
		phase += TWO_PI * frequency / float(RATE)
		smoothed = lerpf(smoothed, random.randf_range(-1.0, 1.0), 0.15 + progress * 0.35)
		var value: float = smoothed * 0.7 + sin(phase) * 0.3
		samples[i] = value * env * strength
	return _pcm(samples)

func shutdown() -> void:
	_started = false
	for player: AudioStreamPlayer in [_score, _surf, _threat]:
		if is_instance_valid(player):
			player.stream_paused = false
			player.stop()
			player.stream = null
	for player: AudioStreamPlayer in _voices:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_clips.clear()

func _exit_tree() -> void:
	shutdown()
