extends SceneTree
## Exercise the real director, camera projection and terrain in a headless run.
const Main = preload("res://scripts/main.gd")
const Topography = preload("res://content/topography.gd")
var game: Main
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func onscreen(point: Vector3) -> Vector2:
	if game.camera.is_position_behind(point): return Vector2(-1, -1)
	return game.camera.unproject_position(point) / root.get_visible_rect().size

func test_homecoming() -> void:
	var voice: Node = game.dialogue_voice
	var beacon: OmniLight3D = game.world._beam
	var lamp: StandardMaterial3D = game.world.Kit.material("lamp")
	var normal := beacon.light_energy
	var village_light := lamp.emission_energy_multiplier
	var paragraphs: PackedStringArray = game._dialogue_data.body.split("\n\n")
	var point: Vector3 = game.world.lighthouse_position()
	game._update_dialogue_camera(11.0)
	game._update_dialogue_camera(.1)
	check(onscreen(point).distance_to(Vector2(.39,.28)) < .04, "silent arrival still reveals the lighthouse")
	voice.speaking = true
	voice.segment = paragraphs[0]
	voice.segment_duration = 6.0
	game._update_dialogue_camera(.01)
	check(game.camera.global_position.distance_to(game.hero.position) < 5.0, "replay cuts back to the landing")
	voice.segment = paragraphs[-1]
	var calls: Array[float] = []
	game._dialogue_camera.homecoming.connect(func(): calls.append(voice.segment_time))
	var count := 0
	var active := false
	for i in range(360):
		voice.segment_time = i / 60.0
		game._update_dialogue_camera(1.0 / 60)
		var lit := beacon.light_energy > normal + 1.0
		if lit and not active:
			count += 1
			if count == 2:
				var light := beacon.light_energy
				var shot := game.camera.global_transform
				game.open_journal()
				game._process(.8)
				game.resume_game()
				check(is_equal_approx(light, beacon.light_energy) and shot.is_equal_approx(game.camera.global_transform), "journal holds the lighthouse on the same exposure and framing")
				voice.speaking = true
		active = lit
	check(count == 3 and is_equal_approx(normal,beacon.light_energy), "three distinct pulses track the last narrated paragraph")
	check(calls.size() == 1 and calls[0] >= 1.68 and calls[0] < 1.94, "one musical phrase starts during the first flash and survives the journal")
	check(is_equal_approx(lamp.emission_energy_multiplier,village_light) and lamp != game.world._lens, "the signal uses only the lighthouse lens")
	game.settings.reduced_motion = true
	voice.segment_time = 1.9
	game._update_dialogue_camera(.25)
	var soft := beacon.light_energy
	var still := game.camera.global_transform
	voice.segment_time = 4.1
	game._update_dialogue_camera(2.2)
	check(soft > normal and is_equal_approx(soft,beacon.light_energy) and still.is_equal_approx(game.camera.global_transform), "reduced motion holds a steady warm beacon")
	voice.skip()
	game._update_dialogue_camera(.01)
	check(is_equal_approx(normal,beacon.light_energy), "skipping a signal restores normal harbor lighting")
	game.settings.reduced_motion = false

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/dialogue-camera")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game.set_process(false)
	game.sound.set_muted(true)
	game.dialogue_voice.configure({"muted":true})
	await physics_frame
	game.start_new(game._default_profile())
	game.skip_scene()
	game._update_dialogue_camera(1.0)
	var arrival := onscreen(game.hero.position + Vector3.UP * 1.7)
	check(arrival.x > .24 and arrival.x < .4 and arrival.y < .48, "arrival frames the created hero above the transcript")
	test_homecoming()
	game._on_choice("leave")
	game.hero.position = game.keeper.position + Vector3(.6, 0, 1.8)
	game.camera_rig.yaw = .2
	game.camera_rig.pitch = -.3
	game._update_camera(.01, true)
	var gameplay := game.camera.global_transform
	var lens := game.camera.fov
	game._show_dialogue("keeper")
	game._update_dialogue_camera(1.0)
	var opening := game.camera.global_transform
	game._show_dialogue("keeper_truth")
	check(opening.is_equal_approx(game.camera.global_transform), "a confessional starts from the previous shot")
	game._update_dialogue_camera(.27)
	var midway := game.camera.global_transform
	game.open_journal()
	game.resume_game()
	check(game.mode == "dialogue" and midway.is_equal_approx(game.camera.global_transform), "journal return preserves the current shot")
	game._update_dialogue_camera(.6)
	var end := game.camera.global_transform
	check(midway.origin.distance_to(opening.origin) > .05 and midway.origin.distance_to(end.origin) > .05, "the dolly continues smoothly after journal return")
	game._update_dialogue_camera(12.0)
	var settled := game.camera.global_transform
	game._update_dialogue_camera(12.0)
	check(settled.is_equal_approx(game.camera.global_transform), "a held choice has no residual camera drift")
	game._on_choice("leave")
	game._update_camera(.01)
	check(gameplay.is_equal_approx(game.camera.global_transform) and is_equal_approx(lens,game.camera.fov), "exit restores gameplay yaw, pitch, lens and position")
	check(game.hero.visual._camera_visibility == 1.0 and game.camera_rig.enabled, "exit returns the player model and orbit controls")

	game.settings.reduced_motion = true
	for window: Vector2i in [Vector2i(1024,768), Vector2i(1440,900), Vector2i(2560,1080)]:
		root.size = window
		await process_frame
		var readable := true
		for i in 32:
			var facing := Vector3.BACK.rotated(Vector3.UP, i * TAU / 32.0)
			game.hero.position = game.keeper.position + facing * 2.4
			game._show_dialogue("companion")
			var gaze := onscreen(game.keeper.position + Vector3.UP * 1.74 + facing * .10)
			readable = readable and gaze.x > .35 and gaze.x < .65 and gaze.y > .17 and gaze.y < .31
			readable = readable and -game.keeper.global_basis.z.dot(facing) > .99
			var post := Vector3(-3.7, game.camera.global_position.y, 9.6)
			var near := Geometry3D.get_closest_point_to_segment(post,game.camera.global_position,game.keeper.position + Vector3.UP * 1.74)
			readable = readable and near.distance_to(post) > .24
		check(readable, "Ione faces the listener and stays above the choices from all approaches at %s" % window)
	var still := game.camera.global_transform
	game._update_dialogue_camera(8.0)
	check(still.is_equal_approx(game.camera.global_transform), "reduced motion omits camera drift")
	game.settings.reduced_motion = false
	game.discover_clue("clue_bell")
	var bell := onscreen(Vector3(14, Topography.surface(14,-9)+3.67, -9))
	check(bell.distance_to(Vector2(.5,.3)) < .04, "an inspection cuts to its actual clue without crossing the island")
	game._show_dialogue("guardian")
	var mural := onscreen(game.world.get_node("Mural").global_position)
	check(mural.x > .25 and mural.x < .75 and mural.y < .55, "the voice before the fight is tied to Thessa’s mural")
	game.boss = game._spawn_enemy("guardian", Vector3(4, 0, -43))
	game.boss.restore_defeated()
	game.boss.visual.rotation.y = -PI * .5
	game._show_dialogue("guardian_choice")
	var rig: Skeleton3D = game.boss._body.skeleton
	var head := rig.find_bone("Head")
	var pose := rig.global_transform * rig.get_bone_global_pose(head) * rig.get_bone_global_rest(head).affine_inverse()
	var eyes := onscreen(pose * Vector3(0,1.656,.059))
	check(eyes.x > .42 and eyes.x < .7 and eyes.y > .16 and eyes.y < .41, "the final choice follows the guardian’s actual fall")
	game.boss.position = Vector3(0, 7.38, -50)
	game.boss.visual.rotation.y = 0.0
	game._show_dialogue("guardian_choice")
	check(game.camera.global_position.z >= -53, "the temple façade stays behind the camera when Thessa falls beside it")
	game.dialogue_voice.stop()
	game.sound.shutdown()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await process_frame
	print("SALTBOUND_DIALOGUE_CAMERA_RESULT ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(0 if failed == 0 else 1)
