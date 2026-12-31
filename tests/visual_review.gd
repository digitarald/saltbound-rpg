extends "res://scripts/main.gd"
## Renders named camera stations to PNG for art review. Needs a GPU window:
##   godot --path . res://tests/visual_review.tscn -- --shots=harbor,title --out=/abs/dir
## Uses isolated saves and teleports; it is not gameplay evidence.
var out_dir := ""
var wanted: PackedStringArray = []

func _ready() -> void:
	save_path = "user://saltbound-review-save.json"
	settings_path = "user://saltbound-review-settings.json"
	out_dir = ProjectSettings.globalize_path("res://.build/shots")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="): out_dir = argument.trim_prefix("--out=")
		if argument.begins_with("--shots="): wanted = argument.trim_prefix("--shots=").split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	super._ready()
	call_deferred("_run_review")

func _stations() -> Dictionary:
	# name: [hero position, hero yaw (camera orbit), optional fixed camera, look target]
	return {
		"dock": [Vector3(0,0,20),0.0],
		"harbor": [Vector3(-3,0,9),0.6],
		"village": [Vector3(-2,0,14),2.6],
		"road": [Vector3(-1,0,-8),0.0],
		"grove": [Vector3(-12,0,-14),1.3],
		"bell": [Vector3(11,0,-4),-0.5],
		"moonwell": [Vector3(0,0,-24),0.0],
		"sanctuary": [Vector3(0,0,-39),0.0],
		"coast": [Vector3(20,0,2),-1.5],
		"back": [Vector3(0,0,-36),3.14159]
	}

func _run_review() -> void:
	var names: Array = wanted if not wanted.is_empty() else ["title","creator"]+_stations().keys()+["dialogue","boss"]
	await _draw(10)
	for id: String in names:
		await _shoot(id)
	print("REVIEW_DONE")
	get_tree().quit()

func _shoot(id: String) -> void:
	if id == "title":
		return_title()
	elif id == "creator":
		ui.show_creator()
	else:
		start_new(_default_profile())
		skip_scene()
		_on_choice("leave")
		hero.invulnerable = true
		if id == "dialogue":
			hero.position = _surface_position(World.POINTS.keeper+Vector3(1.8,0,1.6))
			_show_dialogue("keeper_truth")
		elif id == "boss":
			flags.contract = true
			flags.hunt_started = true
			hero.position = _surface_position(Vector3(0,0,-39.5))
			boss = _spawn_enemy("guardian",Island.GUARDIAN)
			camera_rig.yaw = 0.25
		else:
			var station: Array = _stations()[id]
			hero.position = _surface_position(station[0])
			camera_rig.yaw = station[1]
			hero.visual.rotation.y = station[1]
		_update_camera(.01,true)
	if "--clean" in OS.get_cmdline_user_args(): ui.visible = false
	await _draw(30)
	var started := Time.get_ticks_usec()
	# Real frames: _draw() renders twice per frame and would double the figure.
	for frame in 90: await get_tree().process_frame
	var ms := float(Time.get_ticks_usec()-started)/90000.0
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(id+".png"))
	print("SHOT %s %.2fms draws=%d prims=%d" % [id,ms,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func _draw(count: int) -> void:
	# Explicit draws keep working while the review window is covered.
	for i in count:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
