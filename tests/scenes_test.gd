extends SceneTree
## Every directed moment must leave the same world whether watched or skipped,
## never trap the player, and be there again when a finished save is opened.
const Main = preload("res://scripts/main.gd")
const Topography = preload("res://content/topography.gd")
const Island = preload("res://content/island.gd")
const STEP := 1.0 / 20.0
var game: Node3D
var passed := 0
var failed := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String, detail := "") -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label, "" if detail.is_empty() else " — " + detail)

## Plays the current scene to its end and reports where the lens went.
func watch(label: String) -> void:
	var buried := 0
	var broken := false
	for i in int(game.scene.length / STEP) + 4:
		if game.mode != "scene": break
		var eye: Vector3 = game.camera.global_position
		if eye.y < maxf(Topography.surface(eye.x, eye.z), Topography.SEA_LEVEL + game.world.aftermath.level) + .15: buried += 1
		broken = broken or not eye.is_finite() or game.camera.fov < 20.0 or game.camera.fov > 80.0
		game._process(STEP)
		if i % 20 == 0: await process_frame
	check(game.mode != "scene", label + " ends by itself")
	check(buried == 0 and not broken, label + " keeps the lens above ground and water", "%d bad frames" % buried)

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._unhandled_input(event)

func fresh() -> void:
	game.start_new(game._default_profile())

func to_guardian() -> void:
	fresh()
	game.skip_scene()
	game._on_choice("leave")
	game.flags.merge({"contract":true, "truth":true, "clue_net":true, "clue_bell":true, "clue_memorial":true}, true)
	game.hero.position = Main.MOONWELL_CHECKPOINT
	game.checkpoint = Main.MOONWELL_CHECKPOINT
	game._show_dialogue("guardian")

func signature() -> Array:
	return [game.mode, game.hero.position.snapped(Vector3.ONE * .01), game.world.mood.current, snappedf(game.world.aftermath.level, .01), game.world.aftermath.kind, is_instance_valid(game.boss), game.world.tethers.intact() if is_instance_valid(game.world.tethers) else -1, game.hero.visual.sword.visible]

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/scenes")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game.set_process(false)
	game._on_settings({"muted":true, "voice_enabled":false})
	await physics_frame

	# Arrival
	DirAccess.remove_absolute(game.save_path)
	game._set_mode("creator")
	fresh()
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(game.save_path)) if FileAccess.file_exists(game.save_path) else null
	check(kept is Dictionary and is_equal_approx(float(kept.position[2]), Island.ARRIVAL.z), "a new story is saved before its first scene")
	check(game.mode == "scene" and game.scene.id == "arrival" and not game.hero.enabled, "a new story opens on the harbor")
	press("ui_accept")
	check(game.mode == "scene", "the press that began the story does not skip it")
	await watch("the arrival")
	var watched := signature()
	check(game.current_dialogue == "arrival" and game.hero.position.distance_to(game._surface_position(Island.ARRIVAL)) < .01, "the walk ends where the conversation begins")
	fresh()
	game.scene.update(.5)
	press("ui_accept")
	check(game.mode == "dialogue" and signature() == watched, "skipping the arrival changes nothing", str(signature()) + str(watched))

	# Awakening
	to_guardian()
	check(is_instance_valid(game.boss) and game.boss.dormant and not game.boss.enabled and game.world.tethers.intact() == 4, "Thessa kneels in four chains while she is spoken to")
	game.begin_hunt()
	game.begin_hunt()
	check(game.scene.id == "awakening" and game.enemies.size() == 1, "asking twice wakes one guardian")
	await watch("the awakening")
	watched = signature()
	check(game.mode == "play" and game.hero.enabled and game.boss.enabled and not game.boss.dormant and game.world.mood.current == "storm", "she wakes into a storm and a fight")
	to_guardian()
	game.begin_hunt()
	game.skip_scene()
	check(signature() == watched, "skipping the awakening changes nothing", str(signature()) + str(watched))

	# Second phase
	game.boss.receive_hit(game.boss.max_health * .51, game.hero.position, .1)
	await physics_frame
	await physics_frame
	check(game.mode == "scene" and game.scene.id == "unbound" and not game.hero.enabled, "half her strength breaks three chains")
	var wounded: float = game.boss.health
	await watch("the breaking")
	check(game.mode == "play" and game.boss.phase == 2 and game.world.tethers.intact() == 1 and game.world.mood.current == "unbound", "one chain and a burning sky remain")
	check(game.boss.health == wounded and game.hero.health > 0.0 and not game.boss.staged, "nobody is hurt during it")
	game.hero.take_damage(9999.0, game.boss.position)
	game.retry()
	check(game.mode == "play" and game.boss.phase == 1 and game.world.tethers.intact() == 4 and game.world.mood.current == "storm", "a retry restores the chains and the storm without a scene")

	# Endings
	for spared: bool in [true, false]:
		var name := "spared" if spared else "severed"
		var results: Array = []
		for skip: bool in [false, true]:
			to_guardian()
			game.begin_hunt()
			game.skip_scene()
			game.flags.boss_defeated = true
			game.boss.restore_defeated()
			game._show_dialogue("guardian_choice")
			game._on_choice("spare" if spared else "sever")
			check(game.mode == "scene" and game.scene.id == name and game.flags.spared == spared, name + " is remembered before its scene plays")
			if skip: game.skip_scene()
			else: await watch(name)
			results.append(signature())
		check(results[0] == results[1] and game.mode == "ending", name + " ends the same watched or skipped", str(results))
		var level: float = game.world.aftermath.level
		check((level > 1.4 and level < 1.8) if spared else level == 0.0, name + (" leaves the sea in the streets" if spared else " leaves the sea in its bed"), "%.2f m" % level)
		if not spared:
			var tips := 0
			for bed: Dictionary in game.world.aftermath._reef: tips += bed.places.size()
			check(tips >= 40, "her strength stands as a reef", "%d heads" % tips)
		game.return_title()
		check(game.world.aftermath.level == 0.0 and game.world.mood.current == "evening", "the title returns to the first evening")
		game.load_game()
		check(game.mode == "ending" and is_equal_approx(game.world.aftermath.level, level) and game.world.mood.current == "dawn", "a finished save opens on the same morning")
		game._on_choice("farewell")
		check(game.mode == "dialogue" and is_equal_approx(game.world.aftermath.level, level), "Ione speaks in the changed harbor")
		var eye_ok := true
		for i in 60:
			game._update_dialogue_camera(STEP)
			eye_ok = eye_ok and game.camera.global_position.y > Topography.SEA_LEVEL + level + .2
		check(eye_ok, "her camera stays above the water")

	# Reduced motion holds each picture still
	game._on_settings({"reduced_motion":true})
	fresh()
	game._process(STEP)
	var still: Transform3D = game.camera.global_transform
	for i in 20: game._process(STEP)
	check(still.is_equal_approx(game.camera.global_transform), "reduced motion cuts instead of drifting")
	game.skip_scene()
	game._on_choice("leave")
	check(game.world.aftermath.kind == "" and game.world.aftermath.level == 0.0, "a new story starts dry")

	print("SALTBOUND_SCENES ", JSON.stringify({"passed":passed, "failed":failed}))
	game.sound.shutdown()
	game.queue_free()
	await create_timer(.15).timeout
	quit(1 if failed else 0)
