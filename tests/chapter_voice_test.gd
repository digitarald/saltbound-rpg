extends SceneTree
## The mixed audio clock is independent of the scene clock. Drive the real
## chapter scripts and release each recording explicitly, even on fast CI.
const Main = preload("res://scripts/main.gd")
const Voice = preload("res://scripts/dialogue_voice.gd")
const Nights = preload("res://content/nights.gd")
const Road = preload("res://content/low_road.gd")
var game: Main
var voice: Voice
var passed := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else:
		failures += 1
		print("FAIL ", what)

func run() -> void:
	if not FileAccess.file_exists(Voice.MANIFEST):
		print("No cast installed. Skipping recorded chapters.")
		quit()
		return
	var folder := ProjectSettings.globalize_path("res://.build/test-results/chapter-voice")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game.set_process(false)
	game._on_settings({"subtitles":false, "voice_enabled":true, "voice_volume":.85, "muted":false})
	var profile := game._default_profile()
	profile.affinity = 2
	profile.name = "Juniper"
	game.start_new(profile)
	game.skip_scene()
	game._on_choice("leave")
	voice = game.dialogue_voice
	for book: Dictionary in Nights.NIGHTS.values() + [Road.TEXT]:
		for id: String in book.lines:
			var words: Variant = book.lines[id][1]
			for line: String in (words if words is Array else [words]):
				recorded(line)
		if book.has("question"):
			recorded(book.question.body)
			for choice: Dictionary in book.question.choices:
				if choice.text.begins_with("“"): recorded(choice.text)
	net()
	bell()
	chain()
	low()
	game.hush_caption()
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	# Give the mixer a block to release the last MP3, even with fixed FPS.
	OS.delay_msec(250)
	await process_frame
	print("SALTBOUND_CHAPTER_VOICE ", JSON.stringify({"passed":passed,"failed":failures}))
	quit(1 if failures else 0)

func recorded(line: String) -> void:
	var clips: Array = voice._catalogue.get(line.sha256_text(), [])
	check(not clips.is_empty() and clips.all(func(path: String) -> bool:
		return ResourceLoader.exists(path) and voice._cues.get(path, {}).get("seconds", 0) > 0), line)

func heard(id: String) -> bool:
	var line: Array = Nights.line(game.night.text, id, game.profile)
	return voice.speaking and voice.current_key == str(line[1]).sha256_text()

func finish() -> void:
	for i in voice._clips.size():
		if not voice.speaking: break
		voice._player.stop()
		voice._next()
	game.night.update(.25)

func net() -> void:
	game.enter_night("net")
	var n := game.night
	game.scene.update(4.6)
	n.update(.02)
	check(heard("legs") and not game.ui.has_caption(), "subtitles optional in the opening")
	game.scene.update(8.0)
	check(game.scene.elapsed < 6.2 and heard("legs"), "a slow frame cannot jump past the voice")
	game.skip_scene()
	check(not voice.speaking and not game.ui.caption_pending(), "skip clears pending cuts and sound")
	n.update(.1)
	check(heard("gift"), "Veil branch starts fresh")
	game.pause_game()
	check(not voice.speaking and voice._player.stream_paused, "pause holds the walking exchange")
	game.resume_game()
	check(heard("gift"), "same line resumes")
	n._send("dimos")
	n.update(.05)
	check(heard("gift") and not n.aim.title.is_empty(), "rescue keeps current line and objective")
	finish()
	check(heard("dimos"), "new interaction supersedes queued chatter")
	game.close_night()
	game.scene.update(.9)
	n.update(.1)
	for line in ["coming", "finished", "lot"]:
		for frame in 50:
			n.update(.1)
			game.scene.update(.1)
		check(heard(line) and game.scene.elapsed < 5.6, "Lia's wave waits for " + line)
		finish()
	game.scene.update(6.65 - game.scene.elapsed)
	n.update(.1)
	check(heard("wave"), "the wave follows the exchange")
	game.leave_night(false)
	check(not voice.speaking, "letting go releases the voice")

func bell() -> void:
	game.enter_night("bell")
	game.skip_scene()
	var n := game.night
	n._talk()
	n.update(.1)
	n.update(7.0)
	check(heard("cake") and game.mode == "play", "the question waits for the end of the joke")
	finish()
	check(game.mode == "dialogue" and voice.speaking and voice.current_key == n.text.question.body.sha256_text(), "guest of honor speaks the question")
	game._on_choice("night_stay")
	n.update(.1)
	n._witness()
	check(game.mode == "play" and voice.current_key == n.text.question.choices[2].text.sha256_text(), "early witness keeps the selected reply")
	check(game.ui._caption_name.text == "Juniper", "reply uses the player's own name")
	for line in ["stay","stay_1","stay_2","start"]:
		finish()
		check(heard(line), "the guest exchange reaches " + line)
	finish()
	check(game.mode == "scene" and game.night_part == "oath", "witness accepted exactly once")
	game.skip_scene()
	for line in ["night_3","night_5","night_7","tongue_0","tongue_1","tongue_2"]:
		for frame in 60:
			game.scene.update(.1)
			n.update(.1)
			if voice.speaking: break
		check(heard(line), "montage reaches " + line)
		if line == "tongue_2":
			for frame in 100:
				n.update(.1)
				game.scene.update(.1)
			check(n.tongue.visible and heard(line), "clapper waits for the final word")
		finish()
	game.scene.update(1.0)
	check(not n.tongue.visible and not voice.speaking, "clapper falls into silence")
	game.skip_scene()
	check(voice.speaking and voice.current_key == n.text.lines.after[1].sha256_text(), "return to the present is voiced")

func chain() -> void:
	game.enter_night("chain")
	game.skip_scene()
	var n := game.night
	n.update(.1)
	check(heard("walk_0"), "the elders speak on the march")
	game._on_settings({"muted":true})
	check(game.ui.has_caption() and not voice.speaking, "mute restores words when subtitles are off")
	game._on_settings({"muted":false})
	check(game.ui.has_caption() and not voice.speaking, "unmuting never revives a stale line")
	game._on_settings({"muted":true})
	n.hush()
	n.say("hold_3c")
	n.update(.1)
	check(not voice.speaking and game.ui.has_caption(), "silent story still readable")
	game._on_settings({"muted":false})
	check(not voice.speaking, "silent lines never start late")
	game.leave_night(false)

func low() -> void:
	game.enter_night("low")
	var n := game.night
	game.scene.update(3.5)
	for frame in 85:
		n.update(.1)
		game.scene.update(.1)
	check(heard("open") and not game.scene.finished, "the longer Veil opening survives the camera cut")
	game.skip_scene()
	n.hush()
	n.say("risen")
	n.update(.1)
	n._read()
	check(heard("risen"), "an early rubbing waits for the preceding line")
	finish()
	check(voice.speaking and voice.current_key == n.text.question.body.sha256_text(), "the receipt speaks")
	game._on_choice("night_take")
	n._board()
	check(game.mode == "play" and heard("parent"), "boarding immediately preserves the parent's note")
	finish()
	check(game.mode == "scene" and game.night_part == "close", "boarding starts without stale prompts")
	game.skip_scene()
