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
