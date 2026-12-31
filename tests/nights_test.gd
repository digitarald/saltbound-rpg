extends SceneTree
## The three memories: entering, finishing and walking away all give the present
## back exactly, nothing inside one is ever saved, and each leaves its favour.
const Main = preload("res://scripts/main.gd")
const Nights = preload("res://content/nights.gd")
const Wit = preload("res://content/wit.gd")
const SAVE := "res://.build/test-results/nights/save.json"
const SETTINGS := "res://.build/test-results/nights/settings.json"
var game: Node
var passed := 0
var failures: Array[String] = []

func _initialize() -> void: _run()

func _check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else:
		failures.append(what)
		print("  FAIL ", what)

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
	game.settings.voice_enabled = false
	game.settings.muted = true
	game._on_settings(game.settings)
	_words()
	for id: String in Nights.NIGHTS: await _remember(id)
	await _favours()
	await _old_saves()
	for path: String in [SAVE, SAVE + ".tmp", SETTINGS]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Nights: %d passed, %d failed" % [passed, failures.size()])
	game.sound.shutdown()
	game.queue_free()
	await _frames(3)
	# The audio thread lets go in its own time, not in ours.
	OS.delay_msec(250)
	await _frames(3)
	quit(1 if failures else 0)

func _begin() -> void:
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	game.flags.merge({"arrival_done":true, "contract":true}, true)
	game._clear_enemies()
	game._spawn_wraiths()
	await _frames(2)

## Every line has words for every gift, and the woman stays unnamed until the memorial.
func _words() -> void:
	for id: String in Nights.NIGHTS:
		var night: Dictionary = Nights.NIGHTS[id]
		for line: String in night.lines:
			for gift in 3:
				var said: Array = Nights.line(night, line, {"name":"Rowan","affinity":gift}, false)
				_check(not str(said[1]).is_empty() and said[1].length() < 175, "%s/%s has a line that fits (gift %d)" % [id, line, gift])
				if id != "chain": _check(not str(said[0] + said[1]).contains("Thessa"), "%s/%s does not give her name away" % [id, line])
	for by: String in Wit.DEATHS:
		for turn in 4: _check(not Wit.death(by, turn, {"affinity":2})[1].is_empty(), "death by %s has words" % by)

func _remember(id: String) -> void:
	await _begin()
	var clue: String = Nights.OF.find_key(id)
	game.hero.position = game._surface_position(game.World.POINTS[clue] + Vector3(0, 0, 1.6))
	game.hero.visual.rotation.y = .7
	await _frames(2)
	game.discover_clue(clue)
	_check(game._dialogue_data.choices[0].id == "remember", id + ": the clue offers its memory first")
	_check(game._dialogue_data.choices.any(func(c: Dictionary) -> bool: return c.id != "remember"), id + ": the memory can be left alone")
	game._on_choice("leave")
	_check(game._still_humming(clue), id + ": the memory waits if it is left alone")
	var before: Vector3 = game.hero.position
	var health: float = game.hero.health
	var foes: int = get_nodes_in_group("enemies").size()
	var hour: String = game.world.mood.current
	# In, and straight out again.
	game.enter_night(id)
	_check(game.night != null and game.mode == "scene", id + ": it opens with a scene")
	_check(get_nodes_in_group("enemies").is_empty(), id + ": the present's fighters are not in it")
	var kept := FileAccess.get_file_as_string(SAVE)
	game.skip_scene()
	await _frames(20)
	_check(game.mode == "play" and game.hero.pacified, id + ": the player is let loose in it, unarmed")
	game.hero.perform_attack()
	_check(game.hero.attack_timer <= 0.0, id + ": there is nobody to hit")
	game.save_game()
	_check(FileAccess.get_file_as_string(SAVE) == kept, id + ": nothing in a memory is saved")
	game.leave_night(false)
	await _frames(3)
	_present(id, before, health, foes, hour)
	_check(not game.flags.get("night_" + id, false) and game._still_humming(clue), id + ": leaving early leaves it unfinished")
	# In again, and to the end.
	game.enter_night(id)
	game.skip_scene()
	await _frames(5)
	game.close_night()
	_check(game.mode == "scene", id + ": it closes with a scene")
	game.skip_scene()
	await _frames(3)
	_present(id, before, health, foes, hour)
	_check(game.flags.get("night_" + id, false) and not game._still_humming(clue), id + ": once lived through, it is over")
	_check(FileAccess.get_file_as_string(SAVE).contains("night_" + id), id + ": and that is saved")
	# Going back to the title from the middle keeps the moment before.
	game.flags.erase("night_" + id)
	game.enter_night(id)
	game.skip_scene()
	await _frames(5)
	game.return_title()
	await _frames(3)
	_check(game.night == null and game.mode == "title", id + ": the title can be reached from inside")
	_check(not game.hero.pacified and not game.hero.invulnerable, id + ": nothing of it sticks to the hero")

func _present(id: String, before: Vector3, health: float, foes: int, hour: String) -> void:
	_check(game.night == null and game.mode == "play", id + ": back in the present")
	_check(game.hero.position.distance_to(before) < .4, id + ": standing where they stood")
	_check(is_equal_approx(game.hero.health, health) and not game.hero.pacified and not game.hero.invulnerable, id + ": as able as before")
	_check(get_nodes_in_group("enemies").size() == foes, id + ": and as outnumbered")
	_check(game.world.mood.current == hour and game.world.aftermath.level == 0.0, id + ": at the same hour, on dry land")
	_check(game.world.villagers.act == "evening" and game.world.villagers.person("thessa").state == "away", id + ": with the same neighbours")

func _favours() -> void:
	await _begin()
	game.flags.merge({"clue_net":true, "clue_bell":true, "clue_memorial":true, "truth":true, "night_net":true, "night_bell":true, "night_chain":true}, true)
	game._clear_enemies()
	game.flags.hunt_started = true
	game._resume_hunt()
	game.hero.position = game._surface_position(game.boss.position + Vector3(0, 0, 5))
	game.boss.enabled = true
	await _frames(3)
	_check(game._can_say_her_name(), "she can be called by her name")
	game.interact()
	_check(game.boss.state == "stagger" and not game._can_say_her_name(), "she stops to listen, once")
	game.hero.hurt_timer = 0.0
	game.hero.take_damage(500.0, game.boss.position, game.boss, false)
	_check(game.hero.health > 0.0 and game.mode == "play", "the sea gives the hero back once")
	game.hero.hurt_timer = 0.0
	game.hero.take_damage(500.0, game.boss.position, game.boss, false)
	_check(game.hero.health <= 0.0 and game.mode == "dead", "and only once")
	game.retry()
	await _frames(3)
	_check(game.hero.safety_net and not game._name_said, "a new attempt has its favours back")
	_check(game.hero.knows_the_link, "the third link is remembered")

## A journey saved before the memories existed must still open and still finish.
func _old_saves() -> void:
	await _begin()
	game.flags.merge({"clue_net":true, "clue_bell":true}, true)
	game.save_game()
	game.load_game()
	await _frames(3)
	_check(game.mode == "play" and game.world.mood.current == "nightfall", "an older journey opens at its hour")
	_check(game._still_humming("clue_net"), "and can still go back for the memory")
	game.flags.merge({"clue_memorial":true, "truth":true, "hunt_started":true, "boss_defeated":true}, true)
	_check(not game._still_humming("clue_net"), "but not once the hunt has begun")
	game._clear_enemies()
	game.complete_story(true)
	_check(game.flags.spared, "and it can end without a single memory")
	game.skip_scene()
	await _frames(3)
	_check(game.world.villagers.person("thessa").state != "away", "Thessa is there in the morning, on her own two feet")
