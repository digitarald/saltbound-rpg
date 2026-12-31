extends Node3D
## Owns the adventure's state, never the UI's presentation or actor behavior.
const World = preload("res://scripts/world.gd")
const Hero = preload("res://scripts/hero.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Visual = preload("res://scripts/character_visual.gd")
const Interface = preload("res://scripts/interface.gd")
const Story = preload("res://content/story.gd")
const Soundscape = preload("res://scripts/soundscape.gd")
const DialogueVoice = preload("res://scripts/dialogue_voice.gd")
const SaveData = preload("res://scripts/save_data.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const DialogueCamera = preload("res://scripts/dialogue_camera.gd")
const Island = preload("res://content/island.gd")
const Defaults = preload("res://content/defaults.gd")
const Controls = preload("res://content/controls.gd")
const BrowserSession = preload("res://scripts/browser_session.gd")
const Warmup = preload("res://scripts/nacre/warmup.gd")
const Topography = preload("res://content/topography.gd")
const StoryScene = preload("res://scripts/story_scene.gd")
const Townsfolk = preload("res://content/villagers.gd")
const Haptics = preload("res://scripts/haptics.gd")
const MOONWELL_CHECKPOINT = Island.MOONWELL_CHECKPOINT
var save_path := "user://saltbound-save.json"
var settings_path := "user://saltbound-settings.json"

var world: Node3D
var hero: CharacterBody3D
## Creation portrait: the landing at golden hour, village and temple behind.
const PORTRAIT := Vector3(.35,-.035,23.4)
var camera: Camera3D
var camera_rig: Node
var _dialogue_camera := DialogueCamera.new()
var ui: CanvasLayer
var sound: Node
var dialogue_voice: Node
var keeper: Node3D
var preview: Node3D
var boss: CharacterBody3D
var enemies: Array[Node] = []
var profile: Dictionary = {}
var flags: Dictionary = {}
var settings: Dictionary = Defaults.SETTINGS.duplicate(true)
var mode := "title"
var current_dialogue := ""
var herbs := 0
var elapsed := 0.0
var hud_timer := 0.0
var nearest_id := ""
var nearest_distance := INF
var sight := false
var checkpoint := Island.ARRIVAL
var toast_cooldown := 0.0
var autosave_timer := 0.0
var transition_busy := false
var camera_impulse := 0.0
var _keeper_debt := 0.0
var _portrait_seen: Dictionary = {}
var _portrait_close := 0.0
var _portrait_zoom := 0.0
var _portrait_clock := 0.0
var impact_clock := 0.0
var hitstop_until := 0
var last_hitstop := 0
var _dialogue_data: Dictionary = {}
var _journal_return: Dictionary = {}
var _adventure_generation := 0
var _web_orbit_drag := false
var scene := StoryScene.new()
var _after_scene := Callable()
var _ending_clock := 0.0

func _ready() -> void:
	if "--smoketest" in OS.get_cmdline_user_args():
		var test_output := ProjectSettings.globalize_path("res://.build/test-results/v1.3/smoke")
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--test-output="):
				var requested := argument.trim_prefix("--test-output=")
				if requested.is_absolute_path(): test_output = requested
		DirAccess.make_dir_recursive_absolute(test_output)
		save_path = test_output.path_join("smoke-save.json")
		settings_path = test_output.path_join("smoke-settings.json")
	if "--autotest" in OS.get_cmdline_user_args() or "--routetest" in OS.get_cmdline_user_args():
		save_path = ProjectSettings.globalize_path("res://.build/test-results/test-save.json")
		settings_path = ProjectSettings.globalize_path("res://.build/test-results/test-settings.json")
	if "--routetest" in OS.get_cmdline_user_args():
		save_path = ProjectSettings.globalize_path("res://.build/test-results/route-test-save.json")
		settings_path = ProjectSettings.globalize_path("res://.build/test-results/route-test-settings.json")
	if "--autotest" in OS.get_cmdline_user_args() or "--routetest" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	_setup_input()
	world = World.new()
	add_child(world)
	hero = Hero.new()
	add_child(hero)
	hero.position = _surface_position(Island.ARRIVAL)
	hero.configure(_default_profile())
	hero.enabled = false
	hero.visible = false
	hero.died.connect(_on_death)
	hero.feedback.connect(_on_feedback)
	hero.impact.connect(_on_impact)
	camera = Camera3D.new()
	camera.fov = 47
	camera.near = .15
	camera.far = 3200
	camera.current = true
	add_child(camera)
	hero.camera = camera
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.configure(camera,hero)
	hero.camera_rig = camera_rig
	camera_rig.focus_flicked.connect(hero.shift_lock)
	keeper = Visual.new()
	add_child(keeper)
	keeper.configure({"skin":3,"hair":2,"cloak":2,"style":2,"body":1})
	keeper.set_weapon_visible(false)
	keeper.position = _surface_position(World.POINTS.keeper + Vector3(0,0,.7))
	keeper.rotation.y = PI + .45
	preview = Visual.new()
	add_child(preview)
	preview.configure(_default_profile())
	preview.set_weapon_visible(false)
	preview.position = PORTRAIT
	preview.visible = false
	# A soft portrait key keeps every complexion readable against the sea.
	var portrait_key := OmniLight3D.new()
	portrait_key.position = PORTRAIT + Vector3(-1.6,2.6,3.2)
	portrait_key.light_color = Color("#ffe4c4")
	portrait_key.light_energy = .55
	portrait_key.omni_range = 6.0
	add_child(portrait_key)
	var portrait_rim := OmniLight3D.new()
	portrait_rim.position = PORTRAIT + Vector3(1.8,2.4,-1.6)
	portrait_rim.light_color = Color("#96d5df")
	portrait_rim.light_energy = .6
	portrait_rim.omni_range = 5.0
	add_child(portrait_rim)
	ui = Interface.new()
	add_child(ui)
	ui.new_game.connect(start_new)
	ui.continue_game.connect(load_game)
	ui.preview_changed.connect(_on_preview)
	ui.choice_selected.connect(_on_choice)
	ui.pause_requested.connect(pause_game)
	ui.resume_requested.connect(resume_game)
	ui.journal_requested.connect(open_journal)
	ui.craft_requested.connect(craft_oil)
	ui.retry_requested.connect(retry)
	ui.title_requested.connect(return_title)
	ui.settings_changed.connect(_on_settings)
	sound = Soundscape.new()
	add_child(sound)
	sound.add_to_group("soundscape")
	_dialogue_camera.homecoming.connect(func(): sound.cue("signal"))
	sound.start()
	dialogue_voice = DialogueVoice.new()
	add_child(dialogue_voice)
	ui.has_recordings = dialogue_voice.has_recordings()
	dialogue_voice.speaking_changed.connect(sound.set_dialogue_active)
	dialogue_voice.state_changed.connect(_update_voice_controls)
	ui.voice_replay_requested.connect(dialogue_voice.replay)
	ui.voice_skip_requested.connect(dialogue_voice.skip)
	world.villagers.spoke.connect(ui.overheard)
	_load_settings()
	return_title()
	var browser_session := BrowserSession.new()
	browser_session.capture_released.connect(pause_game)
	browser_session.storage_unavailable.connect(func(): ui.toast("This browser cannot keep saves after closing. Keep this tab open to finish.",true))
	add_child(browser_session)
	_fit_resolution()
	get_window().size_changed.connect(_fit_resolution)
	if OS.has_feature("web") or "--warmup" in OS.get_cmdline_user_args():
		var warmup := Warmup.new()
		add_child(warmup)
		warmup.progressed.connect(browser_session.report_loading)
		browser_session.report_loading(0.0)
		warmup.run(self,camera,world.sun)
	if "--autotest" in OS.get_cmdline_user_args():
		var runner = load("res://tests/adventure_test.gd").new()
		add_child(runner)
		runner.call_deferred("run",self)
	elif "--routetest" in OS.get_cmdline_user_args():
		var runner = load("res://tests/route_test.gd").new()
		add_child(runner)
		runner.call_deferred("run",self)

func _default_profile() -> Dictionary:
	return Defaults.PROFILE.duplicate(true)

func _surface_position(at: Vector3) -> Vector3:
	# Version-1 saves predate the northern terraces. Raise only buried points;
	# preserve horizontal progress and any valid height above the surface.
	var floor_y := Topography.BASE_Y + Topography.height_at(at.x,at.z)
	if at.y < floor_y:
		at.y = floor_y + .04
	return at

func _setup_input() -> void:
	Controls.install()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(ui): return
	if event is InputEventJoypadButton and event.pressed:
		Haptics.active = true
		ui.set_input_device(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > .3:
		ui.set_input_device(true)
	elif event is InputEventKey and event.pressed and not event.echo:
		Haptics.active = false
		ui.set_input_device(false)
	elif event is InputEventMouseButton and event.pressed:
		ui.set_input_device(false)
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
		ui.set_input_device(false)

func _unhandled_input(event: InputEvent) -> void:
	if mode == "scene":
		# The press that opened a scene must not also close it.
		if scene.elapsed < .45 or not event.is_pressed() or event.is_echo(): return
		for action: String in ["ui_accept","ui_cancel","interact","attack","dodge","pause"]:
			if event.is_action_pressed(action):
				get_viewport().set_input_as_handled()
				skip_scene()
				return
		return
	var modal_cancel := mode != "play" and event.is_action_pressed("ui_cancel")
	if event.is_action_pressed("pause") or modal_cancel:
		if ui.handle_cancel(): pass
		elif mode=="play": pause_game()
		elif mode in ["pause","journal"]: resume_game()
		elif mode=="dialogue":
			_on_choice("leave")
		get_viewport().set_input_as_handled()
		# Controller B is also Interact during play. Closing a modal must never
		# reuse that same press to reopen a conversation or gather a resource.
		return
	if mode != "play": return
	# Middle-drag provides orbit when an embedded browser refuses pointer lock.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_web_orbit_drag = event.pressed
	var pointer_owned := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _web_orbit_drag or Input.is_physical_key_pressed(KEY_ALT)
	if event is InputEventJoypadMotion or ((event is InputEventMouseMotion or event is InputEventMouseButton) and pointer_owned):
		camera_rig.handle_input(event)
	if event.is_action_pressed("lock_on"): hero.toggle_lock()
	if event.is_action_pressed("journal"):
		open_journal()
	elif event.is_action_pressed("sight"):
		sight = not sight
		world.set_sight(sight)
		sound.cue("sight" if sight else "interact")
		ui.toast("Divine sight · traces revealed" if sight else "Divine sight faded")
	elif event.is_action_pressed("interact"):
		interact()

func _process(delta: float) -> void:
	dialogue_voice.sample()
	_update_voice_progress()
	if hitstop_until > 0 and Time.get_ticks_msec() >= hitstop_until:
		Engine.time_scale = 1.0
		hitstop_until = 0
	impact_clock += delta
	camera_impulse = move_toward(camera_impulse,0.0,delta*.8)
	hud_timer += delta
	toast_cooldown = maxf(0,toast_cooldown-delta)
	if mode=="play":
		elapsed += delta
		autosave_timer += delta
		# The playable shoreline stays on the upper surface of the island.
		var p: Vector3 = hero.position
		var ellipse := Vector2(p.x/27.8,(p.z+13)/41.5)
		var boundary_moved := false
		if ellipse.length()>1:
			ellipse = ellipse.normalized()
			hero.position.x = ellipse.x*27.8
			hero.position.z = ellipse.y*41.5-13
			boundary_moved = true
		if not flags.get("hunt_started",false) and hero.position.z < -34.5:
			hero.position.z = -34.5
			boundary_moved = true
			if toast_cooldown<=0:
				ui.toast("The sanctuary waits. Approach the Moonwell to enter.")
				toast_cooldown=4
		if boundary_moved:
			hero.position = _surface_position(hero.position)
		if hero.position.y < Topography.BASE_Y+Topography.height_at(hero.position.x,hero.position.z)-1.0:
			checkpoint = _surface_position(checkpoint)
			hero.position = checkpoint
			hero.velocity = Vector3.ZERO
		if autosave_timer>25 and not _near_enemy():
			save_game()
			autosave_timer = 0
		if settings.story_mode:
			hero.health = minf(100,hero.health+delta*3)
			hero.stamina = minf(100,hero.stamina+delta*6)
		camera_rig.focus = hero.lock_target if is_instance_valid(hero.lock_target) else null
		_update_camera(delta)
		_update_interactions()
		ui.set_combat_marks(_chest(hero.lock_target),_chest(hero.opening if hero.opening_timer > 0.0 else null))
		if hero.position.z < -30 and flags.get("truth",false) and not flags.get("banter_northgate",false):
			_road_banter("northgate")
	elif mode=="title":
		var t := float(Time.get_ticks_msec())*.00005
		var drift := 0.0 if settings.get("reduced_motion",false) else sin(t)*.75
		camera.position = Vector3(13.5+drift,6.2,41)
		camera.look_at(Vector3(-7,8.4,-22))
	elif mode=="creator":
		_update_portrait(delta)
		preview.animate(delta,0)
	elif mode=="dialogue":
		_update_dialogue_camera(delta)
	elif mode=="scene":
		scene.update(delta)
		if scene.finished: _close_scene()
	elif mode=="ending":
		_ending_clock += delta
		StoryScene.hold_ending(camera,flags.get("spared",false),_ending_clock,settings.get("reduced_motion",false))
	if keeper and keeper.has_method("animate"):
		var exchange := mode in ["dialogue", "journal"] and current_dialogue in DialogueCamera.IONE
		var scene := "companion" if current_dialogue == "keeper" and flags.get("truth", false) else current_dialogue
		keeper.set_dialogue_performance(exchange, dialogue_voice.speaking and dialogue_voice.actor == "Ione",
			dialogue_voice.intensity, scene)
		# Nobody can read a breathing cycle across the island.
		_keeper_debt += delta
		var span := camera.position.distance_to(keeper.position)
		if span < 12.0 or (span < 45.0 and _keeper_debt > .066):
			keeper.animate(_keeper_debt,0)
			_keeper_debt = 0.0
	_direct_villagers(delta)
	if hud_timer>.10 and mode not in ["title","creator","scene"]:
		hud_timer=0
		_refresh_hud()
	sound.direct(_score_mode(), hero.position, "guardian" if _score_mode() == "dialogue" and mode == "scene" else current_dialogue, flags, mode == "play" and _near_enemy())

## People walk to a new chapter only while the story runs on without a cut.
func _direct_villagers(delta: float) -> void:
	var act := "evening" if mode in ["title","creator"] else Townsfolk.act_for(flags)
	# Nobody stands in the harbor while the sea comes back or the reef rises.
	if mode == "scene" and scene.id in ["spared","severed"] and scene.elapsed < scene.morning: act = "hunt"
	world.villagers.stage(act,not (act == "leaving" and mode in ["dialogue","play"] and world.villagers.act == "evening"))
	world.villagers.foreground = {"creator":5.2,"dialogue":2.6}.get(mode,.95)
	world.villagers.update(delta,hero,camera,enemies,mode == "play")

## The score follows a scene as if it were the conversation or fight around it.
func _score_mode() -> String:
	if mode != "scene": return mode
	if scene.id == "awakening" and scene.elapsed < 6.7: return "dialogue"
	return "play" if scene.id in ["awakening","unbound"] else mode

func _chest(body: Variant) -> Variant:
	if not is_instance_valid(body) or bool(body.get("dead")): return null
	return body.global_position+Vector3.UP*(2.7 if body.get("kind")=="guardian" else 1.25)

func play_scene(id: String, then: Callable) -> void:
	_after_scene = then
	_still_the_field()
	for number: Node in get_tree().get_nodes_in_group("damage_numbers"): number.queue_free()
	_set_mode("scene")
	ui.show_scene()
	scene.play(id,self,settings.get("reduced_motion",false))

func skip_scene() -> void:
	if mode != "scene": return
	scene.skip()
	_close_scene()

func _close_scene() -> void:
	var then := _after_scene
	_after_scene = Callable()
	if then.is_valid(): then.call()

func _update_camera(delta: float, snap: bool = false) -> void:
	camera_rig.update(delta,snap)
	if not settings.get("reduced_motion",false) and camera_impulse > .001:
		camera.position += camera.basis.x*sin(impact_clock*82.0)*camera_impulse + camera.basis.y*cos(impact_clock*67.0)*camera_impulse*.55

func _update_portrait(delta: float) -> void:
	var still: bool = settings.get("reduced_motion",false)
	_portrait_clock += 0.0 if still else delta
	_portrait_zoom = _portrait_close if still else lerpf(_portrait_zoom,_portrait_close,1.0-exp(-delta*3.6))
	var near := smoothstep(0.0,1.0,_portrait_zoom)
	preview.rotation.y = PI - .22 + sin(_portrait_clock*.45)*lerpf(.42,.30,near)
	var head := 1.70 if int(_portrait_seen.get("body",0))==0 else 1.655
	camera.fov = lerpf(35.0,29.0,near)
	camera.position = PORTRAIT+Vector3(-.5,1.50,4.1).lerp(Vector3(-.20,head-.01,1.62),near)
	camera.look_at(PORTRAIT+Vector3(-.98,1.10,0).lerp(Vector3(-.39,head-.075,0),near))

func _update_dialogue_camera(delta: float) -> void:
	if current_dialogue == "arrival":
		_dialogue_camera.cue(world, dialogue_voice.segment, dialogue_voice.segment_time, dialogue_voice.segment_duration,
			dialogue_voice.speaking, settings.get("reduced_motion", false))
	_dialogue_camera.update(delta, camera, keeper, settings.get("reduced_motion", false))

func _on_impact(kind: String, strength: float, _at: Vector3) -> void:
	if not is_instance_valid(ui) or mode != "play": return
	ui.impact_feedback(kind,strength)
	Haptics.play(kind,clampf(strength*1.2,.4,1.0))
	if settings.get("reduced_motion",false): return
	camera_impulse = maxf(camera_impulse,clampf(strength*.045,0,.13))
	var now := Time.get_ticks_msec()
	# Weight: a light cut barely catches, a finisher bites, a parry rings, and a
	# perfect dodge lets the player see how close it was.
	var hold: Array = {"hit":[38,.18],"finisher":[74,.10],"parry":[120,.08],"perfect":[260,.32]}.get(kind,[])
	if not hold.is_empty() and (now-last_hitstop > 180 or kind != "hit"):
		last_hitstop = now
		hitstop_until = now+int(hold[0])
		Engine.time_scale = hold[1]

func _road_banter(stage: String) -> void:
	var key := "banter_"+stage
	if flags.get(key,false): return
	flags[key] = true
	var line := Story.road_banter(stage,profile,flags)
	if not line.is_empty(): ui.toast(line)

func _set_mode(value: String) -> void:
	Engine.time_scale = 1.0
	hitstop_until = 0
	mode=value
	if mode not in ["dialogue", "journal"]:
		_dialogue_camera.close(hero)
	if is_instance_valid(dialogue_voice):
		if mode in ["pause", "journal"]:
			dialogue_voice.set_paused(true)
		elif mode != "dialogue":
			dialogue_voice.stop()
	if mode in ["dialogue","title","creator","scene","ending"]:
		for marker in world.markers.values(): marker.visible = false
	var active := mode=="play"
	_web_orbit_drag = false
	hero.enabled=active
	camera_rig.set_active(active)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active or mode=="scene" else Input.MOUSE_MODE_VISIBLE
	for e in enemies:
		if is_instance_valid(e): e.enabled=active and not e.dead and not e.dormant
	hero.velocity=Vector3.ZERO
	if not active: ui.set_combat_marks(null,null)

func _on_preview(value: Dictionary) -> void:
	profile=value.duplicate(true)
	_set_mode("creator")
	hero.visible=false
	preview.visible=true
	preview.configure(profile)
	# Choosing skin or hair brings the camera to the face; clothes step it back.
	var arriving := _portrait_seen.is_empty()
	for key: String in ["skin","hair","style"]:
		if not arriving and _portrait_seen.get(key)!=value.get(key): _portrait_close = 1.0
	for key: String in ["cloak","body"]:
		if arriving or _portrait_seen.get(key)!=value.get(key): _portrait_close = 0.0
	_portrait_seen = value.duplicate()
	if arriving:
		_portrait_clock = 0.0
		_portrait_zoom = 0.0
	_update_portrait(0.0)

func start_new(value: Dictionary) -> void:
	_reset_transients()
	profile=value.duplicate(true)
	profile.name=str(profile.get("name","Rowan")).strip_edges().left(28)
	if str(profile.name).is_empty(): profile.name="Rowan"
	flags.clear()
	herbs=0
	elapsed=0
	sight=false
	checkpoint=_surface_position(Island.ARRIVAL)
	_clear_enemies()
	world.reset_markers()
	world.reset_story()
	preview.visible=false
	_portrait_seen = {}
	hero.visible=true
	hero.configure(profile)
	hero.restore()
	hero.oil_active=false
	hero.potions=3
	hero.position=checkpoint
	hero.visual.rotation.y = 0.0
	camera_rig.reset_behind_character()
	camera_rig.set_active(true)
	_update_camera(.01,true)
	# The creator never saves, so leave it first. The scene then moves the hero.
	_set_mode("scene")
	save_game()
	play_scene("arrival",_land)

func _land() -> void:
	camera_rig.reset_behind_character()
	camera_rig.update(.01,true)
	ui.show_hud(profile)
	_show_dialogue("arrival")

## High-density screens would shade four times the pixels for little visible
## gain. Scale only the 3D view to a budget; text and HUD stay at full density.
func _fit_resolution() -> void:
	if not is_inside_tree(): return
	var pixels := Vector2(get_window().size)
	var budget := 2300000.0 if bool(settings.get("showcase_environment",true)) else 1250000.0
	get_viewport().scaling_3d_scale = clampf(sqrt(budget/maxf(pixels.x*pixels.y,1.0)),.5,1.0)

func return_title() -> void:
	if mode not in ["title","creator"] and not profile.is_empty(): save_game()
	_reset_transients()
	world.reset_story()
	_clear_enemies()
	_set_mode("title")
	hero.visible=false
	preview.visible=false
	_portrait_seen = {}
	camera.fov=47
	ui.show_title(FileAccess.file_exists(save_path))
	if sound: sound.reset_scene()

func resume_game() -> void:
	if mode in ["title","creator","ending","dead"]: return
	if mode == "journal" and not _journal_return.is_empty():
		var context := _journal_return.duplicate(true)
		_present_dialogue(context.id,context.data,true)
		return
	_journal_return.clear()
	current_dialogue = ""
	_dialogue_data.clear()
	ui.close_dialogue()
	ui.show_hud(profile)
	_set_mode("play")
	_refresh_hud()

func pause_game() -> void:
	if mode!="play": return
	_set_mode("pause")
	save_game()
	ui.show_pause()

func open_journal() -> void:
	if mode in ["title","creator","ending","dead"]: return
	if mode != "journal": sound.cue("journal")
	if mode == "dialogue":
		_journal_return = {"id":current_dialogue,"data":_dialogue_data.duplicate(true)}
	elif mode != "journal":
		_journal_return.clear()
	_set_mode("journal")
	var clues: Array[String] = []
	for item: Dictionary in Story.CLUES:
		if flags.get(item.id,false): clues.append(item.title+"\n"+item.body)
	ui.show_journal({"entries":Story.journal_entries(flags,profile),"clues":clues,"recipe_available":clue_count()==3,"oil":flags.get("oil",false),"herbs":herbs,"profile":profile,"return_to_dialogue":not _journal_return.is_empty()})

func _show_dialogue(id: String) -> void:
	if id == "guardian" and not is_instance_valid(boss): _chain_guardian()
	_present_dialogue(id,Story.dialogue(id,profile,flags))

func _present_dialogue(id: String, data: Dictionary, resume_voice: bool = false) -> void:
	current_dialogue=id
	_dialogue_data = data.duplicate(true)
	_journal_return.clear()
	_set_mode("dialogue")
	if not resume_voice:
		var shot: String = "companion" if id == "keeper" and flags.get("truth", false) else data.get("shot", id)
		_dialogue_camera.begin(shot, camera, hero, keeper, boss, settings.get("reduced_motion", false))
	ui.show_dialogue(data.speaker,data.body,data.choices)
	dialogue_voice.present(str(data.get("voice_key", "")), resume_voice)
	if not resume_voice and id in ["keeper", "companion"]: sound.cue("interact")

func _read_lore(id: String) -> void:
	flags["lore_"+id] = true
	if id == "iris_message" and flags.get("truth",false):
		flags.lore_iris_after_truth = true
	world.mark_collected(id)
	_present_dialogue(id,Story.lore(id,profile,flags))
	sound.cue(id)
	save_game()

func _reset_transients() -> void:
	if is_instance_valid(dialogue_voice): dialogue_voice.stop()
	_adventure_generation += 1
	transition_busy = false
	_journal_return.clear()
	_dialogue_data.clear()
	current_dialogue = ""
	camera_impulse = 0.0
	autosave_timer = 0.0
	sight = false
	world.set_sight(false)

func _on_choice(id: String) -> void:
	var previous := current_dialogue
	match id:
		"read_letter":
			_read_lore("camp_letter")
		"hear_echo":
			_show_dialogue("echo")
		"farewell":
			if mode == "ending" and flags.has("spared"):
				hero.position = _surface_position(World.POINTS.keeper + Vector3(1.8,0,1.6))
				hero.visual.set_weapon_visible(true)
				ui.show_hud(profile)
				_show_dialogue("farewell")
		"clues_reveal":
			_show_dialogue("clues_complete")
		"accept_contract":
			flags.contract=true
			_spawn_wraiths()
			resume_game()
			ui.chapter_card("I · THE CONTRACT","What the tide remembers")
			ui.toast("Hunt accepted · The Ninth Tide\nQ reveals traces. E investigates. Tab opens your journal.")
			save_game()
		"ask_keeper":
			if clue_count()==3:
				_show_dialogue("keeper_truth")
			else:
				_show_dialogue("keeper_guidance" if flags.get("contract",false) else "keeper_bargain")
		"keeper_truth":
			flags.truth=true
			save_game()
			_show_dialogue("companion")
		"take_charm":
			flags.truth=true
			if previous=="keeper_truth":
				save_game()
				_show_dialogue("companion")
			else:
				flags.charm=true
				resume_game()
				ui.chapter_card("II · THE NAME BENEATH THE MONSTER","A name returned")
				ui.toast("Ione's lantern · a gift without a promise")
				save_game()
		"vow_friendship","vow_flirt":
			flags.charm=true
			flags.companion=true
			flags.romance=id=="vow_flirt"
			resume_game()
			ui.chapter_card("II · THE NAME BENEATH THE MONSTER","A promise freely given")
			ui.toast("A small promise remembered")
			save_game()
		"prepare":
			open_journal()
		"begin_hunt":
			if previous!="guardian" and not flags.get("hunt_started",false):
				_show_dialogue("guardian")
			else:
				begin_hunt()
		"spare","sever":
			complete_story(id=="spare")
		"finish":
			# The dawn scene follows the credits. Don't restart the entire
			# ending narration when the player closes the chapter.
			return_title()
			return
		_:
			resume_game()
			if previous in ["arrival","camp_letter"] and not flags.get("arrival_done",false) and not flags.get("contract",false):
				flags.arrival_done = true
				ui.chapter_card("AN UNOFFICIAL CAMP HALF-BLOOD ADVENTURE","Nacre · The borrowed shore")
				ui.toast("WASD move · E talk · Q divine sight\nChiron's letter is beside your travel bag on the dock.")
			if previous=="clues_complete": _road_banter("third_clue")
	_refresh_hud()

func _update_interactions() -> void:
	nearest_id=""
	nearest_distance=INF
	for id in World.POINTS:
		if str(id).begins_with("clue") and (not flags.get("contract",false) or flags.get(id,false)): continue
		if str(id).begins_with("herb") and flags.get(id,false): continue
		if id=="gate": continue
		var distance: float = hero.position.distance_to(World.POINTS[id])
		if distance<nearest_distance:
			nearest_distance=distance
			nearest_id=id
	if flags.get("boss_defeated",false) and not flags.has("spared"):
		var distance := hero.position.distance_to(Island.GUARDIAN+Vector3(0,0,1))
		if distance<4:
			nearest_id="guardian"
			nearest_distance=distance
	var neighbour: RefCounted = world.villagers.near(hero.position,2.2) if nearest_distance >= 3.2 else null
	if neighbour != null:
		nearest_id = "villager"
		nearest_distance = hero.position.distance_to(neighbour.node.position)
		ui.set_prompt("E  ·  Talk to "+str(neighbour.id).capitalize())
	elif nearest_distance<3.2:
		var names := {"keeper":"Talk to Ione","clue_net":"Examine the salt-stiff net","clue_bell":"Read the drowned bell","clue_memorial":"Uncover the memorial","altar":"Rest at the Moonwell","guardian":"Decide the last promise","herb_a":"Gather moonwort","herb_b":"Gather moonwort","herb_c":"Gather moonwort","camp_letter":"Read Chiron's letter","iris_message":"Offer a drachma to Iris","prophecy":"Read the oracle's prophecy"}
		ui.set_prompt("E  ·  "+str(names.get(nearest_id,"Investigate")))
	else:
		ui.set_prompt("Q  ·  Divine sight active" if sight else "")
	world.update_markers(hero.position,flags.get("contract",false),clue_count()==3)

func interact() -> void:
	if mode!="play" or nearest_distance>3.2: return
	if _near_enemy(4.5):
		ui.toast("Create some distance before investigating.")
		return
	match nearest_id:
		"villager":
			var neighbour: RefCounted = world.villagers.near(hero.position,2.6)
			if neighbour != null: world.villagers.talk(neighbour)
		"camp_letter","iris_message","prophecy":
			_read_lore(nearest_id)
		"keeper":
			if flags.has("spared"): _show_dialogue("farewell")
			elif clue_count()==3 and not flags.get("truth",false): _show_dialogue("keeper_truth")
			else: _show_dialogue("keeper")
		"clue_net","clue_bell","clue_memorial":
			discover_clue(nearest_id)
		"herb_a","herb_b","herb_c":
			flags[nearest_id]=true
			herbs+=1
			world.mark_collected(nearest_id)
			sound.cue("herb")
			ui.toast("Moonwort gathered · "+str(herbs)+" sprigs\nTwo sprigs make a binding oil.")
			save_game()
		"altar":
			hero.restore()
			hero.potions=3
			checkpoint=_surface_position(MOONWELL_CHECKPOINT)
			save_game()
			if flags.get("boss_defeated",false):
				if flags.has("spared"): _show_dialogue("farewell")
				else: _show_dialogue("guardian_choice")
			elif clue_count()<3:
				_show_dialogue("moonwell_unready")
			else: _show_dialogue("altar")
		"guardian":
			_show_dialogue("guardian_choice")

func discover_clue(id: String) -> void:
	if flags.get(id,false): return
	flags[id]=true
	world.mark_collected(id)
	sound.cue("clue_bell" if id == "clue_bell" else "clue")
	save_game()
	for item: Dictionary in Story.CLUES:
		if item.id==id:
			var choices: Array = [{"id":"leave","text":"Remember this","detail":str(clue_count())+" / 3 traces recovered · recorded in your journal."}]
			if clue_count()==3:
				choices=[{"id":"clues_reveal","text":"Put the pieces together","detail":"The hunt is about to change."}]
			elif clue_count()==2:
				choices.append({"id":"hear_echo","text":"Listen to the water","detail":"Someone is trying to speak through the waves."})
			_present_dialogue("clue",{"shot":id,"speaker":"TRACE "+str(clue_count())+" OF 3 · "+str(item.title).to_upper(),"body":item.body,"choices":choices,"voice_key":str(item.body).sha256_text()})
			break

func clue_count() -> int:
	var count:=0
	for id in ["clue_net","clue_bell","clue_memorial"]:
		if flags.get(id,false): count+=1
	return count

func craft_oil() -> void:
	if flags.get("oil",false):
		ui.toast("Your blade is already prepared.")
		return
	if clue_count()<3 or herbs<2:
		ui.toast("Moonwort oil requires all three traces and two sprigs.")
		return
	herbs-=2
	flags.oil=true
	hero.oil_active=true
	sound.cue("oil")
	save_game()
	open_journal()
	ui.toast("Moonwort oil applied\nYour blade deals greater damage to the bound.")

func begin_hunt() -> void:
	if flags.get("boss_defeated",false):
		_show_dialogue("guardian_choice")
		return
	flags.hunt_started=true
	checkpoint=_surface_position(Island.HUNT_CHECKPOINT)
	hero.position=checkpoint
	hero.restore()
	# Asking twice must not restart the scene that is already playing.
	if mode == "scene": return
	if not is_instance_valid(boss) or boss.dead: _chain_guardian()
	hero.visual.rotation.y = 0.0
	camera_rig.reset_behind_character()
	save_game()
	play_scene("awakening",_face_guardian)

func _face_guardian() -> void:
	_enter_fight()
	ui.toast("THESSA, THE TIDEBOUND\nX turns aside coral marks. Dodge the gold ones. T locks on.")

func _enter_fight() -> void:
	current_dialogue = ""
	_dialogue_data.clear()
	ui.show_hud(profile)
	_set_mode("play")
	_update_camera(.01,true)
	_refresh_hud()

## Kneeling in the court, held by four chains, until someone answers her.
func _chain_guardian() -> void:
	boss = _spawn_enemy("guardian",Island.GUARDIAN)
	boss.lie_dormant()
	boss.unbound.connect(_on_unbound)
	world.bind_guardian(boss._body)

## Back into a fight already begun: no scene, the same storm.
func _resume_hunt() -> void:
	_chain_guardian()
	boss.wake()
	world.mood.set_mood("storm",0.0)

func _on_unbound(_guardian: Node) -> void:
	if mode != "play":
		world.tethers.snap_all()
		return
	var held: Node3D = hero.lock_target
	boss.staged = true
	play_scene("unbound",func() -> void:
		_enter_fight()
		hero.lock_target = held if is_instance_valid(held) else null)

func _spawn_enemy(kind: String, at: Vector3) -> CharacterBody3D:
	var e := Enemy.new()
	add_child(e)
	e.configure(kind,_surface_position(at))
	e.target=hero
	e.enabled=mode=="play"
	e.defeated.connect(_on_enemy_defeated)
	enemies.append(e)
	return e

func _spawn_wraiths() -> void:
	if not enemies.is_empty(): return
	for encounter: Dictionary in Island.ENCOUNTERS:
		if not flags.get(encounter.id,false):
			var e := _spawn_enemy(encounter.kind,encounter.position)
			e.set_meta("quest_id",encounter.id)

func _on_enemy_defeated(enemy: Node) -> void:
	if enemy==boss:
		_still_the_field()
		flags.boss_defeated=true
		hero.health=maxf(hero.health,55)
		save_game()
		# Let the fall animation settle, then reveal the final decision.
		transition_busy=true
		var generation := _adventure_generation
		await get_tree().create_timer(1.8).timeout
		if generation != _adventure_generation: return
		transition_busy=false
		if mode=="play": _show_dialogue("guardian_choice")
	else:
		if enemy.has_meta("quest_id"): flags[str(enemy.get_meta("quest_id"))]=true
		hero.focus=minf(100,hero.focus+22)
		ui.toast("A drowned echo released · divine focus restored")
		_road_banter("first_combat")
		save_game()

func _near_enemy(distance: float = 10) -> bool:
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.position.distance_to(hero.position)<distance: return true
	return false

## Waves and notes belong to the fight that made them.
func _still_the_field() -> void:
	for group: String in ["waves","bolts"]:
		for thing: Node in get_tree().get_nodes_in_group(group): thing.queue_free()

func _clear_enemies() -> void:
	_still_the_field()
	for e in enemies:
		if is_instance_valid(e):
			e.enabled=false
			e.queue_free()
	enemies.clear()
	boss=null

func _on_death() -> void:
	if mode=="dead": return
	_set_mode("dead")
	ui.show_death()

func retry() -> void:
	hero.restore()
	hero.potions=3
	checkpoint=_surface_position(checkpoint)
	hero.position=checkpoint
	hero.visual.rotation.y = 0.0
	camera_rig.reset_behind_character()
	if flags.get("hunt_started",false) and not flags.get("boss_defeated",false):
		if is_instance_valid(boss):
			enemies.erase(boss)
			boss.queue_free()
		_resume_hunt()
	resume_game_from_death()
	_update_camera(.01,true)
	ui.toast("The tide returns you · your discoveries remain")

func resume_game_from_death() -> void:
	ui.show_hud(profile)
	_set_mode("play")

func complete_story(spared: bool) -> void:
	if spared and not flags.get("truth",false): return
	flags.boss_defeated=true
	flags.spared=spared
	hero.restore()
	save_game()
	if not is_instance_valid(boss):
		boss=_spawn_enemy("guardian",Island.GUARDIAN)
		boss.restore_defeated()
	play_scene("spared" if spared else "severed",show_ending)

func show_ending() -> void:
	StoryScene.settle_ending(self,flags.get("spared",false))
	_ending_clock = 0.0
	_set_mode("ending")
	var ending: Dictionary=Story.ending(flags.get("spared",false),profile,flags)
	ui.show_ending(ending.title,ending.body)
	dialogue_voice.present(ending.voice_key)

func _update_voice_controls() -> void:
	if current_dialogue == "arrival" and (dialogue_voice.segment.is_empty() or dialogue_voice.progress == 0):
		sound.stop_signal()
	ui.set_voice_state(dialogue_voice.available, dialogue_voice.speaking,
		dialogue_voice.enabled and not dialogue_voice.muted and dialogue_voice.volume > 0.0,
		dialogue_voice.completed)
	_update_voice_progress()

func _update_voice_progress() -> void:
	if not dialogue_voice.speaking:
		return
	var speaker: String = dialogue_voice.actor
	# The second trace can precede the memorial that reveals her name.
	if current_dialogue == "echo" and speaker == "Thessa" and not flags.get("clue_memorial", false):
		speaker = "Echo"
	ui.set_voice_progress(speaker, dialogue_voice.progress, dialogue_voice.segment)

func _on_feedback(message: String) -> void:
	if mode=="play":
		ui.toast(message)
	# Actors emit action sounds themselves. A failed-action hint is not a cast.

func _on_settings(value: Dictionary) -> void:
	settings.merge(value,true)
	ui.settings.merge(settings,true)
	Haptics.enabled = bool(settings.get("vibration",true))
	hero.damage_received_multiplier = .45 if settings.get("story_mode",false) else 1.0
	sound.configure(settings)
	dialogue_voice.configure(settings)
	_apply_camera_settings()
	var f:=FileAccess.open(settings_path,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))

func _load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var value=JSON.parse_string(FileAccess.get_file_as_string(settings_path))
		if value is Dictionary: settings.merge(value,true)
	ui.settings.merge(settings,true)
	Haptics.enabled = bool(settings.get("vibration",true))
	hero.damage_received_multiplier = .45 if settings.get("story_mode",false) else 1.0
	sound.configure(settings)
	dialogue_voice.configure(settings)
	_apply_camera_settings()

func _apply_camera_settings() -> void:
	var sensitivity: Variant = settings.get("look_sensitivity",1.0)
	if not (sensitivity is float or sensitivity is int) or not is_finite(float(sensitivity)):
		sensitivity = 1.0
	settings.look_sensitivity = clampf(float(sensitivity),.35,2.0)
	camera_rig.sensitivity = .0025 * float(settings.look_sensitivity)
	camera_rig.invert_y = bool(settings.get("invert_y",false))
	camera_rig.reduced_motion = bool(settings.get("reduced_motion",false))
	if world.has_method("set_environment_detail"):
		world.set_environment_detail(bool(settings.get("showcase_environment",Defaults.SETTINGS.showcase_environment)))
		_fit_resolution()

func save_game() -> void:
	if profile.is_empty() or mode in ["title","creator"]: return
	var p:Vector3=hero.position
	if hero.health<=0: p=checkpoint
	p=_surface_position(p)
	checkpoint=_surface_position(checkpoint)
	var data:Dictionary={"version":1,"profile":profile,"flags":flags,"herbs":herbs,"elapsed":elapsed,"position":[p.x,p.y,p.z],"checkpoint":[checkpoint.x,checkpoint.y,checkpoint.z],"health":100.0 if hero.health<=0 else hero.health,"potions":3 if hero.health<=0 else hero.potions}
	# Write a temporary file first; replace only when the complete JSON is flushed.
	var f:=FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()
		DirAccess.rename_absolute(save_path+".tmp",save_path)

func load_game() -> void:
	if not FileAccess.file_exists(save_path): return
	var data := SaveData.read_text(FileAccess.get_file_as_string(save_path),_default_profile())
	if data.is_empty():
		ui.toast("This save could not be read. Begin a new journey.",true)
		return
	_reset_transients()
	profile=data.get("profile",_default_profile())
	flags=data.get("flags",{})
	herbs=int(data.get("herbs",0))
	elapsed=float(data.get("elapsed",0))
	_clear_enemies()
	world.reset_markers()
	world.reset_story()
	for id in flags:
		if flags[id] and world.markers.has(id): world.mark_collected(id)
		if str(id).begins_with("lore_") and flags[id]: world.mark_collected(str(id).trim_prefix("lore_"))
	var p:Array=data.get("position",[0,0,18])
	var cp:Array=data.get("checkpoint",[0,0,18])
	checkpoint=Vector3(float(cp[0]),float(cp[1]),float(cp[2]))
	var saved_position := Vector3(float(p[0]),float(p[1]),float(p[2]))
	# Version-1 saves used a point now inside the Moonwell's physical rim.
	var old_moonwell := Vector3(2,0,-27)
	if checkpoint.is_equal_approx(old_moonwell): checkpoint = MOONWELL_CHECKPOINT
	if saved_position.is_equal_approx(old_moonwell): saved_position = MOONWELL_CHECKPOINT
	checkpoint = _surface_position(checkpoint)
	saved_position = _surface_position(saved_position)
	hero.configure(profile)
	hero.restore()
	hero.health=float(data.get("health",100))
	hero.potions=int(data.get("potions",3))
	hero.oil_active=flags.get("oil",false)
	hero.position=saved_position
	hero.visible=true
	preview.visible=false
	_portrait_seen = {}
	hero.visual.rotation.y = 0.0
	camera_rig.reset_behind_character()
	if flags.get("contract",false): _spawn_wraiths()
	var restarted_hunt := false
	if flags.get("hunt_started",false) and not flags.get("boss_defeated",false):
		# An interrupted hunt restarts the encounter, just like Retry. Restore
		# both combatants rather than keeping only the player's spent resources.
		hero.restore()
		hero.position=checkpoint
		_resume_hunt()
		restarted_hunt = true
	elif flags.get("boss_defeated",false) and not flags.has("spared"):
		# Reconstruct the person awaiting a decision without replaying victory
		# signals, rewards, effects, or the delayed dialogue callback.
		boss=_spawn_enemy("guardian",Island.GUARDIAN)
		boss.visual.rotation.y = PI
		boss.restore_defeated()
		world.bind_guardian(boss._body,true)
		world.mood.set_mood("storm",0.0)
	_set_mode("play")
	_update_camera(.01,true)
	ui.show_hud(profile)
	if flags.has("spared"): show_ending()
	elif restarted_hunt: ui.toast("Hunt restored at the checkpoint · health and ambrosia replenished")
	else: ui.toast("Journey restored · the lighthouse is still lit")

func objective() -> Dictionary:
	if flags.has("spared"): return {"title":"The tenth morning","detail":"Your promise is fulfilled.","target":World.POINTS.keeper}
	if flags.get("boss_defeated",false):
		if not flags.get("truth",false):
			return {"title":"One truth still missing","detail":"Thessa can wait. Bring the evidence back to Ione.","target":World.POINTS.keeper}
		return {"title":"The last promise","detail":"Return to Thessa in the sanctuary.","target":Island.GUARDIAN+Vector3(0,0,1)}
	if flags.get("hunt_started",false): return {"title":"Break the guardian's strength","detail":"Parry coral marks, dodge gold ones, then answer.","target":Island.GUARDIAN+Vector3(0,0,1)}
	if not flags.get("contract",false): return {"title":"A light in the harbor","detail":"Speak to Ione, the lighthouse keeper.","target":World.POINTS.keeper}
	if clue_count()<3:
		var available:Array[String]=[]
		for id in ["clue_net","clue_bell","clue_memorial"]:
			if not flags.get(id,false): available.append(id)
		available.sort_custom(func(a:String,b:String)->bool:return hero.position.distance_to(World.POINTS[a])<hero.position.distance_to(World.POINTS[b]))
		var names:Dictionary={"clue_net":"the nets west of the harbor","clue_bell":"the bell to the east","clue_memorial":"the northern memorial"}
		return {"title":"What the tide remembers","detail":str(clue_count())+"/3 traces · investigate "+str(names[available[0]])+".","target":World.POINTS[available[0]]}
	if not flags.get("truth",false): return {"title":"A name they tried to bury","detail":"Bring the evidence back to Ione.","target":World.POINTS.keeper}
	if not flags.get("oil",false):
		if herbs < 2:
			var available_herbs: Array[String] = []
			for id in ["herb_a","herb_b","herb_c"]:
				if not flags.get(id,false): available_herbs.append(id)
			available_herbs.sort_custom(func(a:String,b:String)->bool:return hero.position.distance_to(World.POINTS[a])<hero.position.distance_to(World.POINTS[b]))
			if not available_herbs.is_empty():
				return {"title":"Prepare for the binding","detail":"Optional · gather moonwort, "+str(herbs)+"/2. Or rest at the Moonwell to enter.","target":World.POINTS[available_herbs[0]]}
		else:
			return {"title":"Your blade can be prepared","detail":"Optional · Tab: craft moonwort oil. Moonwell: rest and enter.","target":World.POINTS.altar}
	return {"title":"The promise court","detail":"Oil applied · rest at the Moonwell, then enter the sanctuary.","target":World.POINTS.altar}

func _refresh_hud() -> void:
	var obj:=objective()
	var target:Vector3=obj.target
	var location:="NACRE HARBOR"
	if hero.position.z < -33: location="THE PROMISE COURT"
	elif hero.position.z < -17: location="THE WITNESS GROVE"
	elif hero.position.z < 2: location="THE SALT MARSH"
	var points:Array=[]
	for id in ["keeper","clue_net","clue_bell","clue_memorial","altar"]:
		points.append({"position":World.POINTS[id],"kind":"clue" if str(id).begins_with("clue") else id,"done":flags.get(id,false)})
	ui.update_hud({"health":hero.health,"stamina":hero.stamina,"focus":hero.focus,"potions":hero.potions,"objective":obj.title,"objective_detail":obj.detail+"  ·  "+str(int(hero.position.distance_to(target)))+"m","location":location,"clues":clue_count(),"herbs":herbs,"oil":flags.get("oil",false),"boss_name":boss.display_name if is_instance_valid(boss) and not boss.dead and not boss.dormant else "","boss_health":boss.health if is_instance_valid(boss) else 0,"boss_max":boss.max_health if is_instance_valid(boss) else 1,"time":elapsed,"player_position":hero.position,"target_position":target,"map_points":points})

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(ui) and mode == "play":
		pause_game()

func _exit_tree() -> void: scene.release()
