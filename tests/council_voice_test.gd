extends SceneTree
## Walk the cast at the fire, both successful and missed connections, and
## every distinct dawn. Release streams manually to test transitions on CI.
const Main = preload("res://scripts/main.gd")
const Voice = preload("res://scripts/dialogue_voice.gd")
const Council = preload("res://content/council.gd")
const Nights = preload("res://content/nights.gd")
var game: Main
var voice: Voice
var passed := 0
var failed := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		print("FAIL ", what)
		failed += 1

func advance() -> void:
	voice._player.stop()
	voice._next()

func run() -> void:
	if not FileAccess.file_exists(Voice.MANIFEST):
		print("No cast installed. Skipping recorded Council.")
		quit()
		return
	var folder := ProjectSettings.globalize_path("res://.build/test-results/council-voice")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game.set_process(false)
	game._on_settings({"subtitles":false,"voice_enabled":true,"muted":false,"voice_volume":.85})
	var profile := game._default_profile()
	profile.name = "Juniper"
	game.start_new(profile)
	game.skip_scene()
	game._on_choice("leave")
	game.flags.merge({"truth":true,"night_low":true,"night_chain":true}, true)
	voice = game.dialogue_voice
	neighbors()
	elders()
	battle()
	dawn()
	game.return_title()
	check(not voice.speaking and not game.ui.caption_pending(), "title releases speech")
	game.sound.shutdown()
	game.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("SALTBOUND_COUNCIL_VOICE ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(1 if failed else 0)

func neighbors() -> void:
	for who: String in Council.VOICES:
		var words: Dictionary = Council.VOICES[who]
		for choice: String in ["other","win"]:
			game._hear(who)
			check(voice.speaking and voice.current_key == words.body.sha256_text(), who + " introduction")
			game._on_choice(choice)
			check(voice.actor == "Hero" and voice.current_key == words[choice][0].sha256_text(), who + " chosen response")
			check(not game.ui.has_caption() and game.ui.caption_pending(), "hidden reply still reserves the floor")
			advance()
			var result: String = words.won if choice == "win" else words.lost
			check(voice.speaking and voice.actor == who.capitalize() and voice.segment == result, who + " voiced " + choice)
			game._on_settings({"subtitles":true})
			check(game.ui.has_caption() and game.ui._caption_line.text == result, "CC can be restored mid-answer")
			game._on_settings({"subtitles":false})
			game.hush_caption()
	game._hear("thea")
	game._on_choice("win")
	game.pause_game()
	game._on_settings({"voice_enabled":false})
	game.resume_game()
	check(not voice.speaking and game.ui.has_caption() and game.ui._caption_line.text == Council.VOICES.thea.won,
		"muting during the chosen reply keeps the answer readable")
	game._on_settings({"voice_enabled":true})
	check(not voice.speaking and game.ui.has_caption(), "unmuting cannot resurrect a previous reply")

func elders() -> void:
	for opening: String in Council.OPENED:
		game._hear("kyra")
		game._on_choice(opening)
		check(voice.speaking and voice.actor == ("Narrator" if opening == "receipt" else "Hero"), opening + " lead in")
		var positions := []
		for i in voice._clips.size():
			if voice.segment.begins_with("We could have moved"): positions.append(game.ui._active_paragraph)
			check(game.ui._active_paragraph >= 0, "attribution follows " + voice.segment)
			advance()
		if opening == "fear": check(positions == [3,4], "each elder has a separate admission")
		check(voice.completed and not game.ui._prose.visible, "finish with CC off")
		voice.replay()
		var key := voice.current_key
		game.open_journal()
		game.resume_game()
		check(voice.speaking and voice.current_key == key, "journal returns to the chosen line")
		voice.skip()
		check(game.ui._prose.visible, "skip restores text")
		game._on_choice("later")
		check(voice.speaking and voice.actor == "Hero", "deferred decision")
	for answer: String in Council.ELDERS:
		game._hear("leandros")
		game._on_choice("receipt")
		game._on_choice(answer)
		check(voice.actor == "Hero", answer + " request")
		advance()
		check(voice.speaking and voice.current_key == Council.ANSWERED[answer][1].sha256_text(), answer + " consequence")
		game.flags.erase(answer)
	game.hush_caption()

func battle() -> void:
	game.flags.hunt_started = true
	game.flags.elders_help = true
	game._resume_hunt()
	game._set_mode("play")
	var boss := game.boss
	boss.health = boss.max_health * .12
	for who: String in Council.VOICES:
		boss.state = "chase"
		game._hear_the_ridge()
		game._play_ridge_line()
		check(boss.state == "stagger" and voice.actor == "Petra", "rapid hits preserve both stagger and the first speaker")
	game._say_her_name()
	boss._unbind()
	check(game.mode == "scene" and voice.actor == "Petra", "the phase change preserves a live rescue")
	game.skip_scene()
	for who: String in ["petra","kyra","hero","thea","yanni","dimos","orestis"]:
		game._play_ridge_line()
		var line: String = Council.HAUL if who == "kyra" else Nights.NAME_CALL if who == "hero" else Council.VOICES[who].shout
		check(voice.speaking and voice.current_key == line.sha256_text() and voice.actor == who.capitalize(), who + " call")
		advance()
		game.ui.hush()
	game._play_ridge_line()
	check(not voice.speaking and game.ui.has_caption() and game.ui._caption_line.text == Council.VOICES.lia.shout, "silent mitten with CC off")
	game._clear_enemies()

func dawn() -> void:
	var paragraphs := {}
	var names := Council.VOICES.keys()
	for ending: String in Council.ELDERS + [""]:
		for spared: bool in [false,true]:
			for mask in (1 << names.size()):
				var flags := {"night_low":true}
				flags[ending] = true
				for i in names.size(): flags["voice_"+names[i]] = bool(mask & (1 << i))
				for part: String in Council.epilogue(spared,flags).split("\n\n"):
					paragraphs[part] = true
	for part: String in paragraphs:
		voice.present(part.sha256_text())
		check(voice.speaking and voice.actor == "Narrator" and voice.segment == part, "dawn " + part)
	for spared: bool in [false,true]:
		game.flags.spared = spared
		game.show_ending()
		game._on_choice("epilogue")
		var parts := Council.epilogue(spared,game.flags).split("\n\n")
		for part: String in parts:
			check(voice.speaking and voice.segment == part, "dawn in order " + part)
			advance()
		check(voice.completed and not voice.speaking, "ending stops once")
		voice.replay()
		check(voice.speaking and voice.segment == parts[0], "replay the full morning")
		var key := parts[-1].sha256_text()
		var saved: Array = voice._catalogue[key]
		voice._catalogue.erase(key)
		game._on_choice("epilogue")
		check(not voice.speaking and not voice.available and game.ui._prose.visible, "a missing ending paragraph falls back to text")
		voice._catalogue[key] = saved
