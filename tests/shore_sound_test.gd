extends SceneTree
## Run real story cuts against the mixer with isolated settings and save data.
const Main = preload("res://scripts/main.gd")
var game: Main
var passed := 0
var failed := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL ", label)

func advance(seconds: float) -> void:
	game._process(seconds)
	game.sound._process(seconds)

func at_harbor() -> bool:
	var gains: Dictionary = game.sound._gains
	return gains.harbor > .8 and gains.surf > .72 and gains.temple < .05

func sounding(prefix: String) -> bool:
	for point: AudioStreamPlayer3D in game.sound._points:
		if point.playing and point.stream.resource_path.get_file().begins_with(prefix):
			return true
	return false

func square_step_splashes() -> bool:
	for point: AudioStreamPlayer3D in game.sound._points: point.stop()
	game.sound.emit_at("step", Vector3(.9, 0, 12), 1.7)
	return sounding("water_")

func arrival() -> void:
	game.start_new(game._default_profile())
	check(not square_step_splashes(), "the first evening starts dry")
	advance(2.35)
	var deck := false
	var paved := false
	var hull := false
	for i in 135:
		advance(.05)
		game.hero._process(.05)
		hull = hull or sounding("hull")
		for point: AudioStreamPlayer3D in game.sound._points:
			if not point.playing or point.global_position.distance_to(game.hero.position) > .3: continue
			var clip := point.stream.resource_path.get_file()
			deck = deck or clip.begins_with("wood_")
			paved = paved or clip.begins_with("stone_")
	check(deck and paved and not game.hero.enabled, "the staged walk sounds wood then stone before gameplay")
	check(hull, "a ship creaks in the arrival shot")
	game.skip_scene()
	game._on_choice("leave")

func to_choice(spared: bool) -> void:
	game.flags.truth = true
	game.complete_story(spared)
	advance(.6)
	check(game.sound._gains.temple > .9 and game.sound._gains.harbor < .05, "first shot stays in the court")

func ending(spared: bool) -> void:
	var id := "spared" if spared else "severed"
	var cut := 9.0 if spared else 9.2
	var surge := "flood" if spared else "reef"
	to_choice(spared)
	advance(.3)
	if spared: check(sounding("tighten"), "the final chain tightens")
	advance(1.7)
	check(sounding("release" if spared else "sever"), id + " has its own chain break")
	advance(3.5)
	if not spared: check(sounding("dissolve_thessa"), "the farewell dissolves")
	advance(cut - game.scene.elapsed - .05)
	check(sounding(surge) and game.sound._gains.temple > .9, id + " begins under the last shot of Thessa")
	advance(.1)
	advance(.45)
	check(at_harbor() and game.hero.position.z < -35, id + " cuts to sea and harbor within half a second")
	advance(game.scene.length - game.scene.elapsed + .05)
	advance(15.0)
	check(game.mode == "ending" and at_harbor(), id + " holds the shore through closing words")

	game.start_new(game._default_profile())
	game.skip_scene()
	to_choice(spared)
	advance(cut - game.scene.elapsed + .5)
	check(sounding(surge), id + " surge is active before skip")
	game.skip_scene()
	advance(.5)
	check(at_harbor() and not sounding(surge), id + " skip silences the surge and opens on the shore")
	check(square_step_splashes() == spared, id + " leaves the correct street sounds")
	game.return_title()
	game.load_game()
	advance(.5)
	check(game.mode == "ending" and at_harbor(), id + " finished save opens with harbor ambience")
	check(square_step_splashes() == spared, id + " restores wet or dry streets on load")
	game.return_title()

func run() -> void:
	Engine.max_fps = 100
	var folder := ProjectSettings.globalize_path("res://.build/test-results/shore-sound")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game.set_process(false)
	game.sound.set_process(false)
	game.hero.set_process(false)
	game._on_settings({"muted":false,"voice_enabled":false})
	await physics_frame
	for spared in [true,false]:
		arrival()
		ending(spared)
		await process_frame
	# Quit with a live wall, a populated list of mooring callbacks and no
	# normal return to the island. Neither the night nor its mixer may leak.
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	game.enter_night("low")
	advance(.7)
	check(sounding("drain"), "the harbor empties before a skip")
	game.skip_scene()
	game.night.wall._process(.1)
	var chapter := weakref(game.night) as WeakRef
	check(not sounding("drain") and not game.sound._world.moving.is_empty(), "skipping the ebb leaves only the water wall")
	game.queue_free()
	await process_frame
	await process_frame
	check(chapter.get_ref() == null, "closing a live harbor releases the chapter")
	var until := Time.get_ticks_msec() + 280
	while Time.get_ticks_msec() < until: await process_frame
	print("SALTBOUND_SHORE_SOUND ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(1 if failed else 0)
