extends SceneTree
## Answering for it: only real evidence can be used, every answer sticks, and
## each one is felt in the court and seen on the morning after.
const Main = preload("res://scripts/main.gd")
const Council = preload("res://content/council.gd")
const Story = preload("res://content/story.gd")
const SAVE := "res://.build/test-results/council/save.json"
const SETTINGS := "res://.build/test-results/council/settings.json"
var game: Node
var passed := 0
var failures: Array[String] = []

func _initialize() -> void: _run()

func _check(ok: bool, what: String, detail := "") -> void:
	if ok: passed += 1
	else:
		failures.append(what)
		print("  FAIL ", what, " — ", detail)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE.get_base_dir()))
	game = Main.new()
	game.save_path = ProjectSettings.globalize_path(SAVE)
	game.settings_path = ProjectSettings.globalize_path(SETTINGS)
	root.add_child(game)
	await _frames(3)
	game.settings.merge({"voice_enabled":false, "muted":true, "reduced_motion":true}, true)
	game._on_settings(game.settings)
	await _evidence()
	for outcome: String in Council.ELDERS: await _elders(outcome)
	await _neighbours()
	await _court()
	_mornings()
	for path: String in [SAVE, SAVE + ".tmp", SETTINGS]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Council: %d passed, %d failed" % [passed, failures.size()])
	game.sound.shutdown()
	game.queue_free()
	await _frames(3)
	OS.delay_msec(250)
	await _frames(3)
	quit(1 if failures else 0)

func _begin(extra := {}) -> void:
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	game.flags.merge({"arrival_done":true, "contract":true, "clue_net":true, "clue_bell":true, "clue_memorial":true, "truth":true}, true)
	game.flags.merge(extra, true)
	game._clear_enemies()
	for id in ["wraith_0", "wraith_1", "wraith_2", "wraith_3", "echo_4", "echo_5"]: game.flags[id] = true
	game.world.villagers.act = ""
	await _frames(4)

func _approach(who: String) -> void:
	# From whichever side is open, as anybody would.
	for i in 8:
		var a := TAU * i / 8.0
		game.hero.position = game._surface_position(game.world.villagers.person(who).node.position + Vector3(sin(a), 0, cos(a)) * 1.1)
		game.hero.velocity = Vector3.ZERO
		await _frames(6)
		var near: RefCounted = game.world.villagers.near(game.hero.position, 2.2)
		if near != null and near.id == who: return

func _ids() -> Array: return game._dialogue_data.get("choices", []).map(func(c: Dictionary) -> String: return c.id)

func _evidence() -> void:
	for case: Array in [[{}, ["fear", "later"]], [{"night_net":true}, ["witness", "fear", "later"]], [{"night_low":true}, ["receipt", "fear", "later"]]]:
		_check(Council.elders(case[0]).choices.map(func(c: Dictionary) -> String: return c.id) == case[1], "only what was found can be used: " + str(case[0]))
	_check(not Council.demand("fear", {}).choices.any(func(c: Dictionary) -> bool: return c.id == "elders_confess"), "kindness alone does not make them confess")
	_check(Council.demand("receipt", {}).choices.size() == 4, "the receipt leaves them no way out")
	_check(not Council.open_to("kyra", {"contract":true}), "nobody is accused before the truth")
	_check(not Council.open_to("orestis", {"truth":true}) and Council.open_to("orestis", {"truth":true, "night_chain":true}), "Orestis needs somebody who was there")

func _elders(outcome: String) -> void:
	await _begin({"night_low":true, "night_chain":true})
	await _approach("kyra")
	_check(game.nearest_id == "villager", outcome + ": Kyra can be reached", game.nearest_id)
	game.interact()
	_check(game.mode == "dialogue" and game.current_dialogue == "council", outcome + ": and confronted", game.mode)
	game._on_choice("later")
	_check(game.mode == "play" and not Council.elders_settled(game.flags), outcome + ": or left for later")
	game.interact()
	game._on_choice("receipt")
	_check(outcome in _ids(), outcome + ": can be asked for")
	var focus: Array = game._talk_view.duplicate()
	game.open_journal()
	game.resume_game()
	_check(game.mode == "dialogue" and outcome in _ids() and game._talk_view == focus, outcome + ": the journal does not lose the thread")
	game._on_choice(outcome)
	_check(game.mode == "play" and game.flags.get(outcome, false) == true, outcome + ": is decided")
	_check(FileAccess.get_file_as_string(SAVE).contains(outcome), outcome + ": and saved")
	await _frames(30)
	_check(not Council.open_to("leandros", game.flags), outcome + ": once")
	_check(game.hero.potions == (5 if outcome == "elders_exile" else 3), outcome + ": supplies", str(game.hero.potions))
	game.load_game()
	await _frames(4)
	var kyra: RefCounted = game.world.villagers.person("kyra")
	_check((kyra.state == "away") == (outcome == "elders_exile"), outcome + ": Kyra is where she should be after loading", kyra.state)
	_check(game.flags.get(outcome, false) == true, outcome + ": survives loading")
	var lia: RefCounted = game.world.villagers.person("lia")
	_check(lia.state == "post" and lia.node.position.z < -25.0, outcome + ": and the village is already by the fire", str(lia.node.position))
	_check(Story.journal_entries(game.flags, game.profile).any(func(e: String) -> bool: return e.begins_with("THE ELDERS")), outcome + ": is in the journal")

func _neighbours() -> void:
	await _begin({"night_net":true, "night_chain":true})
	for who: String in Council.VOICES:
		await _approach(who)
		var near: RefCounted = game.world.villagers.near(game.hero.position, 2.2)
		_check(near != null and near.id == who, who + " can be reached", str(near.id if near else null))
		if near == null or near.id != who: continue
		game.interact()
		game._on_choice("other")
		_check(not game.flags.get("voice_" + who, false) and Council.open_to(who, game.flags), who + ": the wrong thing to say is not the end of it")
		game.interact()
		game._on_choice("win")
		_check(game.flags.get("voice_" + who, false) == true, who + ": is won over")
		game.interact()
		_check(game.mode == "play", who + ": and then just talks")
	_check(Council.voices(game.flags).size() == 6, "all six can be won")

func _court() -> void:
	await _begin({"elders_confess":true, "voice_thea":true, "voice_lia":true, "voice_petra":true, "hunt_started":true})
	game._resume_hunt()
	game._set_mode("play")
	var boss: CharacterBody3D = game.boss
	game.hero.position = game._surface_position(boss.position + Vector3(0, 0, 9))
	game.hero.invulnerable = true
	await _frames(4)
	_check(is_equal_approx(boss.health, boss.max_health * .88), "a confession weakens the binding", str(boss.health))
	var called := 0
	for share: float in [.77, .55, .33]:
		boss.state = "chase"
		boss.phase = 2
		boss.health = boss.max_health * share
		var before: int = game._voices.size()
		await _frames(3)
		if game._voices.size() == before - 1 and boss.state == "stagger": called += 1
	_check(called == 3, "each voice from the ridge gives an opening, once", str(called))
	boss.state = "chase"
	boss.health = 20.0
	await _frames(3)
	_check(boss.state != "stagger", "and then they have said it")
	game.retry()
	await _frames(3)
	_check(game._voices.size() == 3 and game._voice_count == 3, "a new attempt hears them again")
	game.hero.invulnerable = false

## Every combination has something true to say, and it differs.
func _mornings() -> void:
	var seen := {}
	for elder: String in Council.ELDERS + [""]:
		for spared: bool in [true, false]:
			for count: int in [0, 1, 3, 6]:
				var flags := {"spared":spared}
				if elder: flags[elder] = true
				for who: String in Council.VOICES.keys().slice(0, count): flags["voice_" + who] = true
				var text := Council.epilogue(spared, flags)
				seen[text] = true
				_check(text.length() > 80, "an ending for " + str(flags))
				for who: String in Council.recast("spared" if spared else "severed", flags):
					_check(who in ["kyra", "leandros"], "only the elders move")
	_check(seen.size() == 32, "thirty-two different mornings", str(seen.size()))
	game.show_ending()
	game._on_choice("epilogue")
	_check(game.mode == "ending", "what became of everyone can be read")
