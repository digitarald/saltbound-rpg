extends SceneTree
## Run from outside the source project against the exported PCK.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		push_error("Packaged main scene could not load")
		quit(1)
		return
	var game = scene.instantiate()
	# The pack is read-only; this probe must never load a player's save.
	game.save_path = ProjectSettings.globalize_path("res://probe-save.json")
	game.settings_path = ProjectSettings.globalize_path("res://probe-settings.json")
	root.add_child(game)
	await process_frame
	await process_frame
	var valid: bool = game.mode == "title" and is_instance_valid(game.hero) and is_instance_valid(game.ui)
	valid = valid and not str(game.save_path).begins_with("user://") and not str(game.settings_path).begins_with("user://")
	valid = valid and ResourceLoader.exists("res://content/story.gd")
	valid = valid and not FileAccess.file_exists("res://.env.local")
	valid = valid and AudioServer.get_bus_index("Sanctuary") >= 0
	valid = valid and game.sound._clips.size() == 125 and game.sound._score.size() == 9 and game.sound._beds.size() == 5
	valid = valid and game.sound._world.loops.size() == 7
	for stream: AudioStream in game.sound._world.loops.values():
		valid = valid and stream is AudioStreamOggVorbis and stream.loop and stream.get_length() > 2.0
	for loop: AudioStreamPlayer in game.sound._score.values() + game.sound._beds.values():
		valid = valid and loop.stream is AudioStreamOggVorbis and loop.stream.loop and loop.stream.get_length() > 20.0
	for clip: AudioStream in game.sound._clips.values():
		valid = valid and clip is AudioStreamWAV and clip.get_length() > 0.05
	var expect_voice := "--expect-voice" in OS.get_cmdline_user_args()
	valid = valid and game.dialogue_voice.has_recordings() == expect_voice
	if expect_voice:
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voice/manifest.json"))
		valid = valid and manifest is Dictionary and manifest.get("schema") == 1
		if manifest is Dictionary:
			var checked := {}
			for sequence: Array in manifest.get("scenes", {}).values():
				for path: String in sequence:
					if checked.has(path): continue
					checked[path] = true
					var stream := load(path) as AudioStream
					valid = valid and stream != null and stream.get_length() > 0.0
					if stream:
						var cue: Dictionary = manifest.cues[path]
						valid = valid and absf(stream.get_length() - float(cue.seconds)) < .2
			valid = valid and not checked.is_empty() and checked.size() == manifest.cues.size()
		game.dialogue_voice.configure({})
		game.start_new(game._default_profile())
		valid = valid and game.mode == "scene"
		game.skip_scene()
		await process_frame
		valid = valid and game.dialogue_voice.speaking and game.dialogue_voice.actor == "Narrator"
		game.dialogue_voice.stop()
	for folder in ["tests", "tools", "docs", "web"]:
		valid = valid and not DirAccess.dir_exists_absolute("res://" + folder)
	game.sound.shutdown()
	var drain_until: int = Time.get_ticks_msec() + 160
	while Time.get_ticks_msec() < drain_until:
		await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	print("SALTBOUND_WEB_PACK ", "PASS" if valid else "FAIL")
	quit(0 if valid else 1)
