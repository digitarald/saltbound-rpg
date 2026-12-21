extends "res://scripts/main.gd"
## Visual inspection fixtures, separate from the playable main scene.
## Press ] to cycle character, harbor, keeper, guardian, and combat fixtures.
## Press [ to orbit the inspection camera; P exports the rendered frame.
## This gallery uses teleports/invulnerability and is NOT route-test evidence.
var gallery_stage := 0
var _sample_seconds := 0.0
var _sample_frames := 0
var _sample_printed := false

func _ready() -> void:
	save_path = "user://saltbound-gallery-save.json"
	settings_path = "user://saltbound-gallery-settings.json"
	super._ready()
	call_deferred("_gallery_show")

func _process(delta: float) -> void:
	super._process(delta)
	if mode == "play" and not _sample_printed:
		_sample_seconds += delta
		_sample_frames += 1
		if _sample_seconds >= 8.0:
			print("SALTBOUND_RENDER_SAMPLE ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"frames":_sample_frames,"seconds":_sample_seconds,"average_fps":float(_sample_frames)/_sample_seconds,"scope":"Browser visual fixture; includes first-frame shader work; not a native Metal benchmark."}))
			_sample_printed = true

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_BRACKETRIGHT:
		gallery_stage = (gallery_stage+1)%5
		_gallery_show()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_BRACKETLEFT and mode == "play":
		camera_rig.yaw += PI/6.0
		_update_camera(.01,true)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_P:
		var frame := get_viewport().get_texture().get_image()
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(frame.save_png_to_buffer(),"saltbound-view-%d.png" % gallery_stage,"image/png")
		else:
			frame.save_png("user://saltbound-view-%d.png" % gallery_stage)
		get_viewport().set_input_as_handled()

func _gallery_show() -> void:
	if gallery_stage == 0:
		ui.show_creator()
		return
	start_new(_default_profile())
	hero.invulnerable = true
	_on_choice("leave")
	if gallery_stage == 1:
		hero.position = Vector3(0,0,12)
		_update_camera(.01,true)
	elif gallery_stage == 2:
		hero.position = World.POINTS.keeper+Vector3(1.8,0,1.6)
		_show_dialogue("keeper_truth")
	elif gallery_stage == 3:
		boss = _spawn_enemy("guardian",Vector3(0,0,-45))
		hero.position = Vector3(0,0,-41)
		hero.visible = false
		_set_mode("inspection")
		ui.show_hud(profile)
		camera.fov = 45
		camera.position = Vector3(5,4.0,-35.8)
		camera.look_at(Vector3(0,2.5,-47.4))
	else:
		flags.contract = true
		flags.hunt_started = true
		hero.position = Vector3(0,0,-40)
		boss = _spawn_enemy("guardian",Vector3(0,0,-45))
		_update_camera(.01,true)
