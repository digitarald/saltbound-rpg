extends SceneTree
## Existing version-1 adventures must remain playable after raising the terrain.
const Main = preload("res://scripts/main.gd")
const Topography = preload("res://content/topography.gd")
const Island = preload("res://content/island.gd")
var checks: Array = []
var backups: Dictionary = {}
var game: Node3D
var folder: String

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"label":label})
	if not ok: push_error(label)

func surface_y(at: Vector3) -> float:
	return Topography.BASE_Y + Topography.height_at(at.x,at.z)

func write_fixture(position: Vector3, checkpoint: Vector3, flags: Dictionary = {}) -> void:
	var identity: Dictionary = game._default_profile()
	identity.name = "Terrace fixture"
	identity.pronouns = "ze/zir"
	var data := {"version":1,"profile":identity,"flags":flags,"herbs":2,"elapsed":123.0,
		"position":[position.x,position.y,position.z],"checkpoint":[checkpoint.x,checkpoint.y,checkpoint.z],
		"health":43.0,"potions":1}
	var file := FileAccess.open(game.save_path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func run() -> void:
	folder = ProjectSettings.globalize_path("res://.build/test-results/topography")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("restore-save.json")
	game.settings_path = folder.path_join("restore-settings.json")
	for path: String in [game.save_path,game.save_path+".tmp",game.settings_path]:
		backups[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	root.add_child(game)
	# This fixture tests director placement before gravity settles the body.
	# World physics and traversal are covered by the route/world suites.
	game.set_process(false)
	game.hero.set_physics_process(false)

	for at in [Vector3(-5,0,-24.5),Vector3(7,0,-30),Vector3(0,0,-44)]:
		var old_checkpoint := Vector3(2,0,-26.5)
		write_fixture(at,old_checkpoint)
		game.load_game()
		check(is_equal_approx(game.hero.position.x,at.x) and is_equal_approx(game.hero.position.z,at.z),"legacy horizontal progress preserved at z "+str(at.z))
		check(game.hero.position.y>surface_y(at) and game.hero.position.y<surface_y(at)+.1,"legacy position clears the new surface at z "+str(at.z))
		check(game.checkpoint.x==old_checkpoint.x and game.checkpoint.z==old_checkpoint.z and game.checkpoint.y>surface_y(old_checkpoint),"legacy checkpoint raised without horizontal migration")
		check(game.hero.health==43 and game.hero.potions==1 and game.herbs==2 and game.elapsed==123,"terrain migration preserves exploration resources")
		check(game.profile.name=="Terrace fixture" and game.profile.pronouns=="ze/zir","terrain migration preserves identity")

	var high_position := Vector3(3,9.2,-44)
	var high_checkpoint := Vector3(0,8.6,-40)
	write_fixture(high_position,high_checkpoint)
	game.load_game()
	check(game.hero.position.is_equal_approx(high_position) and game.checkpoint.is_equal_approx(high_checkpoint),"modern elevated save retains valid height above terrain")
	game.save_game()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	check(saved.version==1 and is_equal_approx(saved.position[1],9.2),"save schema stays version 1 and retains elevated Y")
	game.load_game()
	check(game.hero.position.is_equal_approx(high_position),"modern elevated save round-trips without sinking")

	write_fixture(Vector3(2,0,-27),Vector3(2,0,-27))
	game.load_game()
	check(game.hero.position.is_equal_approx(Main.MOONWELL_CHECKPOINT) and game.checkpoint.is_equal_approx(Main.MOONWELL_CHECKPOINT),"earlier Moonwell-rim migration still applies")

	game.start_new(game._default_profile())
	game.skip_scene()
	check(game.hero.position.is_equal_approx(Island.ARRIVAL) and game.checkpoint.is_equal_approx(Island.ARRIVAL),"fresh arrival stays in the harbor")
	game._on_choice("leave")
	game.checkpoint = Vector3(2,0,-26.5)
	game.retry()
	check(game.hero.position==game.checkpoint and game.hero.position.y>surface_y(game.hero.position),"retry repairs a buried checkpoint before placing the hero")
	var echo: CharacterBody3D = game._spawn_enemy("wraith",Vector3(8,0,-25))
	check(echo.position.y>surface_y(echo.position) and echo.position.x==8 and echo.position.z== -25,"encounter spawn lifts a legacy ground-level coordinate")
	game._clear_enemies()
	game.begin_hunt()
	game.skip_scene()
	check(game.hero.position==game.checkpoint and game.hero.position.y>=surface_y(game.hero.position),"hunt begins above its elevated checkpoint")
	check(game.boss.position.y>=surface_y(game.boss.position),"guardian spawns above the sanctuary plateau")
	game.hero.position = Vector3(0,1,-45)
	game._process(0.0)
	check(game.hero.position==game.checkpoint,"fall recovery measures height relative to the terrace")
	game.hero.position = Vector3(40,0,-42)
	game._process(0.0)
	check(game.hero.position.y>=surface_y(game.hero.position),"shore boundary correction cannot put the hero inside a terrace")

	game.flags.boss_defeated = true
	game.flags.truth = true
	game.hero.position = Island.GUARDIAN+Vector3(0,0,1)
	game._update_interactions()
	check(game.nearest_id=="guardian" and game.nearest_distance<.1,"final choice remains reachable on the sanctuary plateau")
	check(game.objective().target==Island.GUARDIAN+Vector3(0,0,1),"final objective uses the guardian's elevated location")

	var before_position: Vector3 = game.hero.position
	var file := FileAccess.open(game.save_path,FileAccess.WRITE)
	file.store_string('{"version":1,"position":["invalid",0,-44]}')
	file.close()
	game.load_game()
	check(game.hero.position==before_position and game.flags.boss_defeated,"corrupt save rejection leaves the current adventure intact")

	var failed := 0
	for item in checks:
		if not item.passed: failed+=1
	var report := {"checks":checks.size(),"passed":checks.size()-failed,"failed":failed,"assertions":checks}
	var output := FileAccess.open(folder.path_join("report.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	output.close()
	restore_files()
	game.sound.shutdown()
	await create_timer(.16).timeout
	game.queue_free()
	await process_frame
	await process_frame
	print("SALTBOUND_TOPOGRAPHY_RESTORE ",JSON.stringify({"passed":checks.size()-failed,"failed":failed}))
	quit(0 if failed==0 else 1)

func restore_files() -> void:
	for path: String in backups:
		if backups[path]==null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		else:
			var file := FileAccess.open(path,FileAccess.WRITE)
			file.store_buffer(backups[path])
			file.close()

func _finalize() -> void: restore_files()
