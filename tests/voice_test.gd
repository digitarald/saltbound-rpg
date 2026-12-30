extends SceneTree
## Real AudioStreamPlayer lifecycle with in-memory fixtures; no API or saved audio.
const Voice = preload("res://scripts/dialogue_voice.gd")
const Story = preload("res://content/story.gd")
const Soundscape = preload("res://scripts/soundscape.gd")
const Main = preload("res://scripts/main.gd")
var checks: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok, "label":label})
	print("PASS " if ok else "FAIL ", label)

func _drain_audio() -> void:
	# The mixer runs on a real-time thread independent of simulation time.
	var end := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < end: await process_frame

func run() -> void:
	Engine.max_fps = 120
	var fixture := AudioStreamWAV.new()
	fixture.mix_rate = 24000
	fixture.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(24000 * 2 / 2)
	for i: int in range(bytes.size() / 2):
		bytes.encode_s16(i * 2, int(sin(float(i) * TAU * 220.0 / 24000.0) * 1200.0))
	fixture.data = bytes
	var path := "res://assets/voice/__in_memory_test.wav"
	fixture.take_over_path(path)
	check(ResourceLoader.exists(path), "audio fixture stays in memory, outside shipped assets")
	var voice := Voice.new()
	root.add_child(voice)
	var jaw := PackedByteArray()
	jaw.resize(25)
	jaw.fill(178)
	voice._cues[path] = {"actor":"ione", "text":"Test speech.", "seconds":.5, "jaw":Marshalls.raw_to_base64(jaw)}
	voice._catalogue = {"first":[path, path], "second":[path], "missing":["res://assets/voice/absent.mp3"], "unsafe":["res://project.godot"]}
	voice.present("first")
	check(voice.available and voice.speaking and voice._index == 1, "first take starts immediately")
	await create_timer(0.12).timeout
	voice.sample()
	check(voice.actor == "Ione" and voice.segment == "Test speech." and voice.intensity > .65 and voice.intensity < .75, "speaker and jaw cues follow the audio clock")
	check(voice.progress >= 0.0 and voice.progress < .5, "progress accounts for the full sequence")
	voice.set_paused(true)
	voice.sample()
	check(voice.intensity == 0.0 and voice.actor == "Ione", "paused voice rests the face without dropping speaker context")
	var position: float = voice._player.get_playback_position()
	await create_timer(0.15).timeout
	check(not voice.speaking and absf(voice._player.get_playback_position() - position) < 0.06, "journal pause preserves the audio playhead")
	voice.present("first", true)
	check(voice.speaking and voice._index == 1 and voice._player.get_playback_position() >= position - 0.06, "journal return resumes the existing take")
	var deadline := Time.get_ticks_msec() + 3000
	while voice.speaking and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not voice.speaking and voice._index == 2 and voice.available, "both queued takes finish and remain replayable")
	voice.replay()
	check(voice.speaking and voice._index == 1, "replay restarts the first take")
	voice.skip()
	check(voice.actor == "" and voice.intensity == 0, "skip clears performance cues immediately")
	check(not voice.speaking and not voice._player.playing and voice.available, "skip stops audio without discarding replay")
	voice.replay()
	voice.present("second")
	check(voice.current_key == "second" and voice._index == 1 and voice._clips.size() == 1, "new dialogue replaces the old queue")
	voice.configure({"muted":true})
	check(not voice.speaking and voice._player.stream_paused, "master mute pauses speech and releases music ducking")
	voice.configure({"voice_enabled":false})
	check(not voice.speaking and voice._player.stream_paused, "voice-only mute leaves the take suspended")
	voice.configure({"voice_volume":0.0})
	check(not voice.speaking, "zero voice volume never ducks the soundtrack")
	voice.configure({"voice_volume":"invalid"})
	check(is_equal_approx(voice.volume, 0.85) and voice.speaking, "malformed saved volume falls back safely")
	voice.configure({"voice_volume":99.0})
	check(is_equal_approx(voice.volume, 1.0), "voice volume is bounded")
	voice.present("missing")
	check(not voice.available and not voice.speaking, "missing asset falls back to text without an audio load error")
	voice.present("unsafe")
	check(not voice.available, "manifest only accepts voice asset paths")
	voice.present("not-recorded")
	check(not voice.available and not voice.speaking, "unrecorded branches remain fully readable")
	voice.present("first")
	voice.stop()
	await create_timer(0.6).timeout
	check(not voice.speaking and voice.current_key.is_empty() and voice._clips.is_empty(), "leaving a scene cancels every remaining take")
	var a := Story.dialogue("keeper", {"name":"I", "affinity":0}, {})
	var b := Story.dialogue("keeper", {"name":"Athena", "affinity":0}, {})
	check(a.voice_key == b.voice_key and a.body != b.body, "custom names change subtitles without corrupting recording lookup")
	check(a.voice_key != Story.dialogue("keeper", {"affinity":1}, {}).voice_key, "divine parentage selects the corresponding performance")
	check(Story.ending(true, {"name":"I"}, {}).voice_key == Story.ending(true, {"name":"Zoe"}, {}).voice_key, "ending recordings support arbitrary player names")
	check(Story.ending(true, {}, {}).voice_key != Story.ending(false, {}, {}).voice_key, "opposite endings never reuse a performance")
	var sound := Soundscape.new()
	root.add_child(sound)
	sound.start()
	sound.set_dialogue_active(true)
	await create_timer(0.25).timeout
	check(sound._dialogue_duck < -8.9, "music and surf duck smoothly under speech")
	sound.set_dialogue_active(false)
	await create_timer(0.6).timeout
	check(is_zero_approx(sound._dialogue_duck), "music returns after interruption or completion")
	sound.shutdown()
	await _drain_audio()
	sound.free()
	voice.free()
	var game := Main.new()
	var folder := "res://.build/test-results/voice"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game.save_path = ProjectSettings.globalize_path(folder.path_join("voice-save.json"))
	game.settings_path = ProjectSettings.globalize_path(folder.path_join("voice-settings.json"))
	root.add_child(game)
	game.dialogue_voice.configure({})
	var profile: Dictionary = game._default_profile()
	var arrival: String = Story.dialogue("arrival", profile, {}).voice_key
	game.dialogue_voice._catalogue[arrival] = [path, path]
	game.dialogue_voice._cues[path] = {"actor":"narrator", "text":str(Story.intro(profile).body).get_slice("\n\n",0), "seconds":.5}
	game.start_new(profile)
	check(game.mode == "scene" and not game.dialogue_voice.speaking, "the arrival plays before anybody speaks")
	game.skip_scene()
	await process_frame
	check(game.ui._active_paragraph == 0 and game.ui._voice_speaker.text == "Narrator", "the current speaker and highlighted paragraph match the take")
	check(game.dialogue_voice.speaking and game.ui._voice_row.visible, "new adventure starts narration with accessible controls")
	game.open_journal()
	check(game.mode == "journal" and not game.dialogue_voice.speaking, "director pauses speech when opening the journal")
	game.resume_game()
	check(game.mode == "dialogue" and game.dialogue_voice.current_key == arrival and game.dialogue_voice.speaking, "director restores the conversation and its performance together")
	game.ui.voice_skip_requested.emit()
	check(not game.dialogue_voice.speaking and game.mode == "dialogue", "skip voice leaves every story choice intact")
	game.ui.voice_replay_requested.emit()
	check(game.dialogue_voice.speaking, "replay button reaches the audio player")
	game._on_choice("leave")
	check(not game.dialogue_voice.speaking and game.mode == "play", "a story choice cancels the previous performance")
	game.discover_clue("clue_net")
	game._on_choice("leave")
	game.discover_clue("clue_bell")
	check(game._dialogue_data.choices.back().id == "hear_echo", "second trace offers Thessa's memory without forcing a detour")
	var echo_scene := Story.dialogue("echo", profile, game.flags)
	game.dialogue_voice._catalogue[echo_scene.voice_key] = [path]
	game.dialogue_voice._cues[path] = {"actor":"thessa", "text":str(echo_scene.body).get_slice("\n\n",1), "seconds":.5}
	game._on_choice("hear_echo")
	check(game.current_dialogue == "echo" and game.clue_count() == 2, "hearing Thessa preserves the hunt state")
	check(game.ui._voice_speaker.text == "Echo" and game.dialogue_voice.actor == "Thessa", "an unidentified voice does not spoil the memorial clue")
	game.flags.clue_memorial = true
	game.ui.voice_replay_requested.emit()
	check(game.ui._voice_speaker.text == "Thessa", "reading the memorial reveals the speaker's name")
	game.flags.spared = true
	game.show_ending()
	game._on_choice("farewell")
	check(game.current_dialogue == "farewell" and game.mode == "dialogue" and game.ui.current_screen == "dialogue", "epilogue opens Ione's farewell at the harbor")
	game._on_choice("leave")
	check(game.mode == "play" and game.flags.spared and game.hero.position.distance_to(game.keeper.position) < 3.2, "postscript returns to the quay without losing the chosen ending")
	game.flags.spared = false
	game.show_ending()
	game._on_choice("farewell")
	game._on_choice("finish")
	check(game.mode == "title" and not game.dialogue_voice.speaking, "closing the dawn scene does not repeat the ending or its narration")
	game._show_dialogue("arrival")
	game.return_title()
	check(not game.dialogue_voice.speaking and game.dialogue_voice.current_key.is_empty(), "return to title clears speech and queued clips")
	game.sound.shutdown()
	await _drain_audio()
	game.queue_free()
	await process_frame
	await process_frame
	var failed := 0
	for item: Dictionary in checks:
		if not item.passed: failed += 1
	var report := FileAccess.open(folder.path_join("report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"passed":checks.size()-failed,"failed":failed,"checks":checks}, "  "))
	report.close()
	print("SALTBOUND_VOICE_RESULT ", JSON.stringify({"passed":checks.size()-failed,"failed":failed}))
	quit(0 if failed == 0 else 1)
