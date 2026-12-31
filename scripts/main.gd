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
const Effects = preload("res://scripts/fx.gd")
const Nights = preload("res://content/nights.gd")
const Council = preload("res://content/council.gd")
const LowRoad = preload("res://content/low_road.gd")
const Wit = preload("res://content/wit.gd")
const NIGHTS := {"net":preload("res://scripts/nights/net.gd"),"bell":preload("res://scripts/nights/bell.gd"),"chain":preload("res://scripts/nights/chain.gd"),"low":preload("res://scripts/nights/low_road.gd")}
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
var _caption_reply := {}
var _caption_playback := false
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
## The memory being lived through, if any, and the present waiting behind it.
var night: RefCounted
var night_part := ""
## A talk with a neighbor: who, how it was opened, and where the lens stands.
var _hearing := {}
var _talk_view: Array = []
var _voices: Array = []
var _voice_count := 0
var _ridge_lines: Array[String] = []
var _talk_light: OmniLight3D
var _cast_stamp := ""
var _present: Dictionary = {}
var _quips := {}
var _quip_after := 0.0
var _name_said := false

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
	hero.caught.connect(_on_caught)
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
	_talk_light = OmniLight3D.new()
	_talk_light.light_color = Color("ffcf9a")
	_talk_light.light_energy = 1.5
	_talk_light.omni_range = 3.6
	_talk_light.visible = false
	add_child(_talk_light)
	ui.wake_requested.connect(func() -> void: leave_night(false))
	ui.settings_changed.connect(_on_settings)
	sound = Soundscape.new()
	add_child(sound)
	sound.add_to_group("soundscape")
	_dialogue_camera.homecoming.connect(func(): sound.cue("signal"))
	world.mood.lightning.connect(sound.flash)
	sound.court_tide = world.court_tide
	sound.start()
	dialogue_voice = DialogueVoice.new()
	add_child(dialogue_voice)
	ui.has_recordings = dialogue_voice.has_recordings()
	dialogue_voice.speaking_changed.connect(sound.set_dialogue_active)
	dialogue_voice.state_changed.connect(_update_voice_controls)
	ui.voice_replay_requested.connect(dialogue_voice.replay)
	ui.voice_skip_requested.connect(dialogue_voice.skip)
	world.villagers.spoke.connect(func(who: String, line: String) -> void:
		hush_caption()
		ui.overheard(who, line, world.villagers.last_duration))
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
		# Compiling the first WebGL frames stalls the single-threaded mixer.
		# Bring up the title mix only once the player can see the island.
		sound.set_process(false)
		warmup.tree_exited.connect(sound.set_process.bind(true), CONNECT_ONE_SHOT)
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
		if night != null and night.waking: hero.position = night.bounds(p)
		elif ellipse.length()>1:
			ellipse = ellipse.normalized()
			hero.position.x = ellipse.x*27.8
			hero.position.z = ellipse.y*41.5-13
			boundary_moved = true
		if night == null and not flags.get("hunt_started",false) and hero.position.z < -34.5:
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
		if night == null and autosave_timer>25 and not _near_enemy():
			save_game()
			autosave_timer = 0
		if settings.story_mode:
			hero.health = minf(100,hero.health+delta*3)
			hero.stamina = minf(100,hero.stamina+delta*6)
		camera_rig.focus = hero.lock_target if is_instance_valid(hero.lock_target) else null
		_update_camera(delta)
		_update_interactions()
		ui.set_combat_marks(_chest(hero.lock_target),_chest(hero.opening if hero.opening_timer > 0.0 else null))
		hero.wading = world.court_tide.depth(hero.position)
		hero.gift_cost = 25.0 if flags.get("night_low",false) else 35.0
		if is_instance_valid(boss): boss.set_meta("water",world.court_tide.level)
		_hear_the_ridge()
		_play_ridge_line()
		if night == null and not flags.get("council_hint",false) and hero.position.z < -19.0 and Council.open_to("kyra",flags):
			flags.council_hint = true
			ui.toast("Everyone's up by the fire, west of the Moonwell\nThe elders too. You could have a word. Thessa could use some friends.")
		if night != null: night.update(delta)
		elif hero.position.z < -30 and flags.get("truth",false) and not flags.get("banter_northgate",false):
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
		if night != null: night.update(delta)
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
	_direct_sound()
	_direct_villagers(delta)
	if hud_timer>.10 and mode not in ["title","creator","scene"]:
		hud_timer=0
		_refresh_hud()

func _direct_sound() -> void:
	# The camera goes back to the harbor while the hero stays in the court.
	var ear := camera.global_position if mode in ["scene","ending"] else hero.global_position
	var score := _score_mode()
	var exchange := "guardian" if mode == "scene" and score == "dialogue" else current_dialogue
	sound.set_environment(world.aftermath.level, world.mood.wind, _village_act(),
		scene.id if mode == "scene" else "", scene.elapsed if mode == "scene" else 0.0,
		night.id if night != null else "", night_part if night != null and mode == "scene" else "")
	sound.direct(score, ear, exchange, flags, mode == "play" and _near_enemy(10, true))

func _village_act() -> String:
	# Nobody stands in the harbor while the sea comes back or the reef rises.
	if mode == "scene" and scene.id in ["spared","severed"] and scene.elapsed < scene.morning: return "hunt"
	return "evening" if mode in ["title","creator"] else Townsfolk.act_for(flags)

## People walk to a new chapter only while the story runs on without a cut.
func _direct_villagers(delta: float) -> void:
	# Preserve the speaker, their position and the pause before the next line.
	if mode in ["pause", "journal"]: return
	var act := _village_act()
	if night == null:
		world.villagers.stage(act,not (act == "leaving" and mode in ["dialogue","play"] and world.villagers.act == "evening"))
		_recast(act)
	world.villagers.foreground = .6 if (night != null or not _talk_view.is_empty()) and mode == "dialogue" else {"creator":5.2,"dialogue":2.6}.get(mode,.95)
	world.villagers.update(delta,hero,camera,enemies,mode == "play" and night == null,
		mode in ["scene","ending"] or (mode == "play" and night != null and not night.waking),ui.caption_pending() or dialogue_voice.speaking)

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
	_set_mode("scene", id == "unbound")
	ui.show_scene()
	scene.play(id,self,settings.get("reduced_motion",false))
	_direct_sound()

func skip_scene() -> void:
	if mode != "scene": return
	scene.skip()
	_close_scene()
	_direct_sound()

func _close_scene() -> void:
	var then := _after_scene
	_after_scene = Callable()
	if then.is_valid(): then.call()

## What the hero decided shows in who stands where, and what they say first.
func _recast(act: String) -> void:
	if act == "leaving" and flags.get("elders_exile",false):
		for who: String in ["kyra","leandros"]:
			var leaver: RefCounted = world.villagers.person(who)
			if leaver.state == "post" and leaver.plan.get("near","") == "steps": world.villagers.dismiss(who)
	var stamp := "%d %d" % [world.villagers.stagings,flags.hash()]
	if stamp == _cast_stamp: return
	var turned := _cast_stamp.get_slice(" ",0) == str(world.villagers.stagings)
	_cast_stamp = stamp
	var said := Council.recalls(act,flags)
	for word: String in Townsfolk.THESSA_REMEMBERS:
		if act == "spared" and flags.get(word,false): said.thessa = [Townsfolk.THESSA_REMEMBERS[word]] + (said.get("thessa",[]) as Array)
	world.villagers.recalls = said
	var plans := Council.recast(act,flags)
	for who: String in plans:
		var plan: Dictionary = plans[who]
		if turned and world.villagers.person(who).plan == plan: continue
		if plan.is_empty():
			# Off down the road, if anybody is there to see them go.
			if turned and mode in ["dialogue","play"]:
				if world.villagers.person(who).plan.get("near","") != "steps": world.villagers.send(who,{"at":Vector2(-.6,-14.0),"face":Vector2(0,20),"near":"steps","do":"idle"},1.1)
			else: world.villagers.dismiss(who)
		elif turned and mode in ["dialogue","play"]: world.villagers.send(who,plan,1.1)
		else: world.villagers.place(who,plan)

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
	if not _talk_view.is_empty():
		camera.global_position = _talk_view[0]
		camera.look_at(_talk_view[1])
		camera.fov = _talk_view[2]
		return
	if night != null and not night.portrait.is_empty():
		camera.global_position = night.portrait[0]
		camera.look_at(night.portrait[1])
		camera.fov = night.portrait[2]
		return
	if current_dialogue == "arrival":
		_dialogue_camera.cue(world, dialogue_voice.segment, dialogue_voice.segment_time, dialogue_voice.segment_duration,
			dialogue_voice.speaking, settings.get("reduced_motion", false))
	_dialogue_camera.update(delta, camera, keeper, settings.get("reduced_motion", false))

func _on_impact(kind: String, strength: float, _at: Vector3) -> void:
	if not is_instance_valid(ui) or mode != "play": return
	if kind == "power" and not flags.get("gift_used",false):
		flags.gift_used = true
		ui.toast(Wit.pick(Wit.GIFTS,profile))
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

func _set_mode(value: String, keep_ridge := false) -> void:
	var returning := mode in ["pause","journal"] and value == "play"
	Engine.time_scale = 1.0
	hitstop_until = 0
	mode=value
	if mode not in ["dialogue", "journal"]:
		_dialogue_camera.close(hero)
	if is_instance_valid(dialogue_voice):
		if mode in ["pause", "journal"]:
			dialogue_voice.set_paused(true)
			ui.sync_caption(true)
		elif returning:
			dialogue_voice.set_paused(false)
			ui.sync_caption(false)
		elif not keep_ridge:
			_ridge_lines.clear()
			if mode != "dialogue" or _caption_playback: dialogue_voice.stop()
			_clear_caption()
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
	hero.potions=_rations()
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
	if mode not in ["title","creator"] and not profile.is_empty():
		_wake()
		save_game()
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
	ui.show_hud(profile, mode in ["pause", "journal"])
	_set_mode("play")
	_refresh_hud()

func pause_game() -> void:
	if mode!="play": return
	_set_mode("pause")
	save_game()
	ui.show_pause("" if night == null else "Ask the sea to put you back" if night.waking else "Let go of the memory")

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
	if id != "council":
		_talk_view = []
		_talk_light.visible = false
	if not resume_voice and night == null and _talk_view.is_empty():
		var shot: String = "companion" if id == "keeper" and flags.get("truth", false) else data.get("shot", id)
		_dialogue_camera.begin(shot, camera, hero, keeper, boss, settings.get("reduced_motion", false))
	var body: String = data.body
	var keys := [str(data.get("voice_key", body.sha256_text() if id == "council" else ""))]
	if data.has("preface"):
		body = data.preface + "\n\n" + body
		keys.push_front(data.preface.sha256_text())
	ui.show_dialogue(data.speaker,body,data.choices)
	dialogue_voice.present_parts(keys, resume_voice)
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
	_talk_view = []
	_talk_light.visible = false
	camera_impulse = 0.0
	autosave_timer = 0.0
	sight = false
	world.set_sight(false)

func _on_choice(id: String) -> void:
	var previous := current_dialogue
	if night != null:
		resume_game()
		night.answer(id)
		return
	if previous == "council":
		_answer_council(id)
		return
	match id:
		"remember":
			enter_night(Nights.OF[str(_dialogue_data.get("shot","clue_net"))])
			return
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
			Wit.card(ui,"contract")
			ui.toast("Q reveals traces. E investigates. Tab opens your journal.\nThe stabbing is optional. Everyone will tell you otherwise.")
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
				Wit.card(ui,"truth")
				ui.toast("Ione's lantern, no strings attached\nWhich, on this island, makes it unique.")
				save_game()
		"vow_friendship","vow_flirt":
			flags.charm=true
			flags.companion=true
			flags.romance=id=="vow_flirt"
			resume_game()
			Wit.card(ui,"promise")
			ui.toast("Ione's lantern\nLike a phone, but it works, and monsters can't hear it ring.")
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
		"epilogue":
			var body := Council.epilogue(flags.get("spared",false),flags)
			var keys := []
			for paragraph: String in body.split("\n\n", false): keys.append(paragraph.sha256_text())
			ui.show_ending("What became of everyone",body,"")
			dialogue_voice.present_parts(keys)
			return
		"finish":
			# The dawn scene follows the credits. Don't restart the entire
			# ending narration when the player closes the chapter.
			return_title()
			return
		_:
			resume_game()
			if previous in ["arrival","camp_letter"] and not flags.get("arrival_done",false) and not flags.get("contract",false):
				flags.arrival_done = true
				Wit.card(ui,"arrival")
				ui.toast("WASD move · E talk · Q divine sight\nChiron's letter is beside your travel bag on the dock.")
			if previous=="clues_complete": _road_banter("third_clue")
	_refresh_hud()

func _update_interactions() -> void:
	nearest_id=""
	nearest_distance=INF
	if night != null:
		ui.set_prompt(night.hint())
		return
	if _can_say_her_name():
		ui.set_prompt("E  ·  Say her name")
		return
	for id in World.POINTS:
		if str(id).begins_with("clue") and (not flags.get("contract",false) or flags.get(id,false)) and not _still_humming(id): continue
		if str(id).begins_with("herb") and flags.get(id,false): continue
		if id=="gate" or id=="tide_ring" and (not flags.get("contract",false) or flags.get("night_low",false)): continue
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
		ui.set_prompt("E  ·  "+("Confront " if neighbour.id in ["kyra","leandros"] and Council.open_to(neighbour.id,flags) else "Talk to ")+str(neighbour.id).capitalize())
	elif nearest_distance<3.2:
		var names := {"keeper":"Talk to Ione","clue_net":"Examine the salt-stiff net","clue_bell":"Read the drowned bell","clue_memorial":"Uncover the memorial","altar":"Rest at the Moonwell","guardian":"Decide the last promise","herb_a":"Gather moonwort","herb_b":"Gather moonwort","herb_c":"Gather moonwort","camp_letter":"Read Chiron's letter","iris_message":"Offer a drachma to Iris","prophecy":"Read the oracle's prophecy","tide_ring":"Ask the sea to step back" if tide_ready() else "Touch the mooring ring"}
		ui.set_prompt("E  ·  "+(str(Nights.NIGHTS[Nights.OF[nearest_id]]["take"][0]) if _still_humming(nearest_id) else str(names.get(nearest_id,"Investigate"))))
	else:
		ui.set_prompt("Q  ·  Divine sight active" if sight else "")
	world.sea_listens = tide_ready()
	world.update_markers(hero.position,flags.get("contract",false),clue_count()==3)

func interact() -> void:
	if night != null and mode=="play":
		night.interact()
		return
	if mode=="play" and _can_say_her_name():
		_say_her_name()
		return
	if mode!="play" or nearest_distance>3.2: return
	if _near_enemy(4.5):
		ui.toast("Something with a sword would like a word first.")
		return
	match nearest_id:
		"villager":
			var neighbour: RefCounted = world.villagers.near(hero.position,2.6)
			if neighbour == null: return
			if Council.open_to(neighbour.id,flags): _hear(neighbour.id)
			else:
				hush_caption()
				world.villagers.talk(neighbour)
		"camp_letter","iris_message","prophecy":
			_read_lore(nearest_id)
		"keeper":
			if flags.has("spared"): _show_dialogue("farewell")
			elif clue_count()==3 and not flags.get("truth",false): _show_dialogue("keeper_truth")
			else: _show_dialogue("keeper")
		"clue_net","clue_bell","clue_memorial":
			if _still_humming(nearest_id): enter_night(Nights.OF[nearest_id])
			else: discover_clue(nearest_id)
		"tide_ring":
			if tide_ready(): enter_night("low")
			else: ui.toast(LowRoad.TEXT.late if flags.get("hunt_started",false) else LowRoad.TEXT.early)
		"herb_a","herb_b","herb_c":
			flags[nearest_id]=true
			herbs+=1
			world.mark_collected(nearest_id)
			sound.cue("herb")
			ui.toast("Moonwort gathered · "+str(herbs)+" sprigs\nTwo make a binding oil. None make a salad. You checked.")
			save_game()
		"altar":
			hero.restore()
			hero.potions=_rations()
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

## Somebody by the fire has something on their mind.
func _hear(who: String) -> void:
	_hearing = {"who":who}
	var face: Vector3 = world.villagers.person(who).node.position + Vector3.UP * (.95 if who == "lia" else 1.5)
	var toward: Vector3 = (hero.position - face) * Vector3(1,0,1)
	toward = toward.normalized() if toward.length() > .3 else Vector3.BACK
	var side := toward.cross(Vector3.UP)
	# Look past the hero's shoulder, with room below for what is being said.
	_talk_view = [face + toward*1.75 + side*.62 + Vector3.UP*.10, face + side*.12 - Vector3.UP*.26, 42.0]
	world.villagers.attend(who,hero.position)
	_talk_light.position = face + toward*1.3 - side*.8 + Vector3.UP*.45
	_talk_light.visible = true
	_present_dialogue("council",Council.ask(who,flags))
	sound.cue("interact")

func _answer_council(id: String) -> void:
	var who: String = _hearing.get("who","")
	var chosen := ""
	for option: Dictionary in _dialogue_data.choices:
		if option.id == id and option.text.begins_with("“"): chosen = option.text
	if who in ["kyra","leandros"] and Council.OPENED.has(id):
		var answer := Council.demand(id,flags)
		if not chosen.is_empty(): answer.preface = chosen
		_present_dialogue("council",answer)
		return
	resume_game()
	_talk_view = []
	_talk_light.visible = false
	if Council.ANSWERED.has(id):
		flags[id] = true
		if id == "elders_exile": hero.potions = maxi(hero.potions,_rations())
		var said: Array = Council.ANSWERED[id]
		speak_caption(said[0],said[1],7.0,chosen)
		ui.toast(said[2])
		sound.cue("clue_bell" if id == "elders_confess" else "journal")
		save_game()
	elif Council.VOICES.has(who):
		var voice: Dictionary = Council.VOICES[who]
		if id == "win":
			flags["voice_"+who] = true
			speak_caption(who.capitalize(),voice.won,3.0+voice.won.length()*.045,chosen)
			ui.toast("Lia's left mitten\nDry-clean only. Do not lose." if who == "lia" else who.capitalize()+" will speak up\nWhen Thessa needs to hear it, she will.")
			sound.cue("journal")
			save_game()
		elif id == "other": speak_caption(who.capitalize(),voice.lost,3.0+voice.lost.length()*.045,chosen)
	elif id == "later" and not chosen.is_empty():
		speak_caption(profile.name,chosen,2.5)
	_refresh_hud()

## The elders packed for a long night, and then didn't need it.
func _rations() -> int: return 5 if flags.get("elders_exile",false) else 3

## People on the ridge, each with one thing to say and the lungs to say it.
func _hear_the_ridge() -> void:
	if _voices.is_empty() or not is_instance_valid(boss) or boss.dead or boss.dormant or not boss.enabled or boss.state == "stagger": return
	var said: int = _voice_count - _voices.size()
	if boss.health/boss.max_health > 1.0-.88*(said+1)/(_voice_count+1.0): return
	var who: String = _voices.pop_front()
	boss.hear_name(hero.position,1.7)
	Effects.gift(self,boss.position,0,3.4)
	_ridge_lines.append(who)

## Damage can cross several thresholds during one sentence. Give the player
## every opening on time, but let one neighbor finish before the next calls.
func _play_ridge_line() -> void:
	if _ridge_lines.is_empty() or dialogue_voice.speaking or ui.caption_pending(): return
	var who: String = _ridge_lines.pop_front()
	if who == "lia":
		ui.caption("", Council.VOICES.lia.shout, 4.6)
		sound.cue("name_answer")
	elif who == "hero":
		speak_caption(str(profile.get("name","Rowan")), Nights.NAME_CALL, 2.5)
	else:
		var line: String = Council.HAUL if who == "kyra" else Council.VOICES[who].shout
		speak_caption(who.capitalize()+", from the ridge", line, 4.6)
		sound.emit_at("ridge", world.villagers.person(who).node.global_position + Vector3.UP)

## The sea will move for somebody it knows, and only before the court wakes.
func tide_ready() -> bool:
	return clue_count() > 0 and not flags.get("night_low",false) and not flags.get("hunt_started",false) and not flags.get("boss_defeated",false)

func discover_clue(id: String) -> void:
	if flags.get(id,false): return
	flags[id]=true
	_set_the_hour(9.0)
	sound.cue("clue_bell" if id == "clue_bell" else "clue")
	save_game()
	for item: Dictionary in Story.CLUES:
		if item.id==id:
			var choices: Array = [{"id":"leave","text":"Remember this","detail":str(clue_count())+" / 3 traces recovered · recorded in your journal."}]
			if clue_count()==3:
				choices=[{"id":"clues_reveal","text":"Put the pieces together","detail":"The hunt is about to change."}]
			elif clue_count()==2:
				choices.append({"id":"hear_echo","text":"Listen to the water","detail":"Someone is trying to speak through the waves."})
			var take: Array = Nights.NIGHTS[Nights.OF[id]]["take"]
			choices.push_front({"id":"remember","text":take[0],"detail":take[1]})
			_present_dialogue("clue",{"shot":id,"speaker":"TRACE "+str(clue_count())+" OF 3 · "+str(item.title).to_upper(),"body":item.body,"choices":choices,"voice_key":str(item.body).sha256_text()})
			break

func _still_humming(id: String) -> bool:
	return Nights.OF.has(id) and flags.get(id,false) and not flags.get("night_"+Nights.OF[id],false) and not flags.get("hunt_started",false) and not flags.get("boss_defeated",false)

## Evening goes on without anybody noticing: every trace costs an hour of it.
func hour() -> String:
	return ["evening","gloaming","nightfall","night"][clue_count()]

func _set_the_hour(seconds: float) -> void:
	if night == null and not flags.get("hunt_started",false) and not flags.has("spared"): world.mood.set_mood(hour(),seconds)

# ------------------------------------------------------- nights the sea kept
func enter_night(id: String) -> void:
	if night != null or mode == "scene": return
	current_dialogue = ""
	_dialogue_data.clear()
	ui.close_dialogue()
	_set_mode("scene")
	save_game()
	_present = {"position":hero.position,"yaw":hero.visual.rotation.y,"stamina":hero.stamina}
	sight = false
	world.set_sight(false)
	_still_the_field()
	for e in enemies:
		if not is_instance_valid(e): continue
		e.visible = false
		e.remove_from_group("enemies")
		e.process_mode = Node.PROCESS_MODE_DISABLED
	hero.lock_target = null
	night = NIGHTS[id].new()
	if not night.waking:
		hero.pacified = true
		hero.invulnerable = true
		hero.visual.set_weapon_visible(false)
		keeper.visible = false
	night.open(id,self)
	for marker in world.markers.values(): marker.visible = false
	sound.cue("sight")
	play_night("open",func() -> void:
		camera_rig.reset_behind_character()
		_enter_fight()
		night.start())

## One of the open night's own short cuts.
func play_night(part: String, then: Callable) -> void:
	night_part = part
	play_scene("night",then)

## The night has said what it came to say.
func close_night() -> void:
	play_night("close",func() -> void: leave_night(true))

## The present, exactly as it was left. Safe to call when there is no night.
func _wake() -> void:
	if night == null: return
	scene.release()
	night.close()
	night = null
	for e in enemies:
		if not is_instance_valid(e): continue
		# Whoever was hiding is still hiding.
		e.visible = not e.lurking
		if not e.lurking: e.add_to_group("enemies")
		e.process_mode = Node.PROCESS_MODE_INHERIT
	world.aftermath.clear()
	world.villagers.act = ""
	world.villagers.stage(Townsfolk.act_for(flags),true)
	_set_the_hour(0.0)
	hero.pacified = false
	hero.invulnerable = false
	hero.velocity = Vector3.ZERO
	hero.visual.set_weapon_visible(true)
	keeper.visible = true
	hero.position = _surface_position(_present.position)
	hero.visual.rotation.y = _present.yaw
	hero.stamina = _present.stamina
	camera_rig.reset_behind_character()

func leave_night(finished: bool) -> void:
	if night == null: return
	var id: String = night.id
	var told: Dictionary = night.text
	_wake()
	if finished:
		flags["night_"+id] = true
		world.mark_collected("tide_ring" if id == "low" else Nights.OF.find_key(id))
	_enter_fight()
	_direct_sound()
	save_game()
	if not finished: return
	var duration := speak_caption("",str(told.lines.after[1]),5.5)
	ui.toast(str(told.boon))
	if clue_count() == 3 and not flags.get("truth",false) and not flags.get("clues_told",false):
		flags.clues_told = true
		var generation := _adventure_generation
		var wait := maxf(5.6, duration + .1)
		while generation == _adventure_generation and mode in ["pause","journal","play"] and (wait > 0.0 or dialogue_voice.speaking):
			await get_tree().process_frame
			if mode == "play": wait -= get_process_delta_time()
		if generation == _adventure_generation and mode == "play" and night == null: _show_dialogue("clues_complete")

func clue_count() -> int:
	var count:=0
	for id in ["clue_net","clue_bell","clue_memorial"]:
		if flags.get(id,false): count+=1
	return count

func craft_oil() -> void:
	if flags.get("oil",false):
		ui.toast("Your blade is as oily as it gets.")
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
	ui.toast("Moonwort oil applied\nYour blade bites deeper into chains. It also smells of mint.")

func begin_hunt() -> void:
	if flags.get("boss_defeated",false):
		_show_dialogue("guardian_choice")
		return
	flags.hunt_started=true
	checkpoint=_surface_position(Island.HUNT_CHECKPOINT)
	hero.position=checkpoint
	hero.restore()
	hero.potions=_rations()
	# Asking twice must not restart the scene that is already playing.
	if mode == "scene": return
	if not is_instance_valid(boss) or boss.dead: _chain_guardian()
	hero.visual.rotation.y = 0.0
	camera_rig.reset_behind_character()
	save_game()
	_collect_favors()
	play_scene("awakening",_face_guardian)

func _face_guardian() -> void:
	_enter_fight()
	ui.toast("THESSA, THE TIDEBOUND\nX turns aside coral marks. Dodge the gold ones. T locks on.")

func _enter_fight(keep_ridge := false) -> void:
	current_dialogue = ""
	_dialogue_data.clear()
	ui.show_hud(profile)
	_set_mode("play", keep_ridge)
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
	_collect_favors()
	boss.wake()
	world.mood.set_mood("storm",0.0)

func _on_unbound(_guardian: Node) -> void:
	if mode != "play":
		world.tethers.snap_all()
		world.court_tide.rise(1.5)
		return
	var held: Node3D = hero.lock_target
	boss.staged = true
	play_scene("unbound",func() -> void:
		_enter_fight(true)
		hero.lock_target = held if is_instance_valid(held) else null
		if flags.get("elders_help",false):
			boss.hear_name(hero.position,4.5)
			_ridge_lines.push_front("kyra")
			_play_ridge_line()
			ui.toast("The elders have the anchor\nShe's held, for a moment. By people, this time."))

func _spawn_enemy(kind: String, at: Vector3, twist: String = "") -> CharacterBody3D:
	var e := Enemy.new()
	# Set the actual role before _ready builds the rig. Constructing a wraith
	# and immediately rebuilding it as Thessa can starve browser audio.
	e.configure(kind,_surface_position(at),twist)
	add_child(e)
	e.target=hero
	e.enabled=mode=="play"
	e.defeated.connect(_on_enemy_defeated)
	e.noticed.connect(_on_noticed)
	e.blocked.connect(_explain.bind("shield"))
	e.mended.connect(_explain.bind("mend"))
	enemies.append(e)
	return e

func _spawn_wraiths() -> void:
	if not enemies.is_empty(): return
	for encounter: Dictionary in Island.ENCOUNTERS:
		if not flags.get(encounter.id,false):
			var e := _spawn_enemy(encounter.kind,encounter.position,encounter.get("twist",""))
			e.set_meta("quest_id",encounter.id)
			for friend: Array in encounter.get("with",[]):
				_spawn_enemy(friend[0],encounter.position+friend[1],friend[2] if friend.size() > 2 else "").set_meta("quest_id",encounter.id)

func _on_enemy_defeated(enemy: Node) -> void:
	if enemy==boss:
		_still_the_field()
		world.court_tide.drain(3.5)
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
		if enemy.has_meta("quest_id"):
			var id := str(enemy.get_meta("quest_id"))
			if not enemies.any(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead and str(e.get_meta("quest_id","")) == id): flags[id]=true
		hero.focus=minf(100,hero.focus+22)
		_after_the_dust()
		_road_banter("first_combat")
		save_game()

func _near_enemy(distance: float = 10, audible_only := false) -> bool:
	for e in enemies:
		if not is_instance_valid(e) or e.dead: continue
		if audible_only and (e.dormant or e.lurking or not e.visible or not e.enabled): continue
		if e.position.distance_to(hero.position)<distance: return true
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
	var by := "water"
	var nearest := 14.0
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.position.distance_to(hero.position) < nearest:
			nearest = e.position.distance_to(hero.position)
			by = e.kind
	var count: int = _quips.get("deaths",0)
	_quips["deaths"] = count + 1
	var said: Array = Wit.death(by,count,profile)
	ui.show_death(said[0],said[1])

## She lent a stranger the sea once. It turns out that goes both ways.
func _on_caught() -> void:
	Effects.gift(self,hero.position,0,6.0)
	Haptics.play("awaken")
	sound.cue("rescued")
	if is_instance_valid(boss) and not boss.dead: boss.hear_name(hero.position)
	ui.toast(Wit.SAVED.wave)

func _can_say_her_name() -> bool:
	return night == null and flags.get("night_bell",false) and not _name_said and is_instance_valid(boss) and not boss.dead and not boss.dormant and boss.enabled and boss.position.distance_to(hero.position) < 9.0

func _say_her_name() -> void:
	_name_said = true
	boss.hear_name(hero.position)
	sound.cue("name_answer")
	Effects.gift(self,boss.position,0,4.5)
	_ridge_lines.push_front("hero")
	_play_ridge_line()
	ui.toast(Wit.SAVED.name)

## What the three nights are worth once the court is awake. Fresh each attempt.
func _collect_favors() -> void:
	_ridge_lines.clear()
	_name_said = false
	hero.safety_net = flags.get("night_net",false)
	hero.knows_the_link = flags.get("night_chain",false)
	_voices = Council.voices(flags)
	_voice_count = _voices.size()
	# Half of what held her was nobody saying so.
	if flags.get("elders_confess",false) and is_instance_valid(boss) and not boss.dead: boss.health = minf(boss.health,boss.max_health*.88)

## The drowned always have something to say. So do you.
func _on_noticed(enemy: Node) -> void:
	if mode != "play" or not Wit.BANTER.has(enemy.kind) or Time.get_ticks_msec()*.001 < _quip_after: return
	_quip_after = Time.get_ticks_msec()*.001 + 18.0
	var voice: String = "captain" if enemy.twist == "captain" else enemy.kind
	var turn: int = _quips.get(voice,0)
	_quips[voice] = turn + 1
	var pair: Array = Wit.BANTER[voice][turn % Wit.BANTER[voice].size()]
	ui.overheard(enemy.display_name,pair[0])
	var generation := _adventure_generation
	await get_tree().create_timer(2.5).timeout
	if generation == _adventure_generation and mode == "play": ui.overheard(str(profile.get("name","Rowan")),Wit.pick(pair[1],profile))

## A new idea in a fight gets one plain sentence, the first time it matters.
func _explain(_enemy: Node, lesson: String) -> void:
	if flags.get("lesson_"+lesson,false): return
	flags["lesson_"+lesson] = true
	ui.toast(Wit.LESSONS[lesson])

func _after_the_dust() -> void:
	var turn: int = _quips.get("dust",0)
	_quips["dust"] = turn + 1
	ui.toast("Divine focus restored\n" + Wit.DUST[turn % Wit.DUST.size()])

func retry() -> void:
	hero.restore()
	hero.potions=_rations()
	if night != null:
		# Beaten on the harbor floor: the sea returns you to the ring.
		_wake()
		resume_game_from_death()
		_update_camera(.01,true)
		ui.toast("Returned to sender\nThe ring still hums. You can ask again.")
		return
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
	ui.toast("The tide spits you out\nYour discoveries, and most of your dignity, remain.")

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
	StoryScene.hold_ending(camera,flags.get("spared",false),_ending_clock,settings.get("reduced_motion",false))
	_direct_sound()
	var ending: Dictionary=Story.ending(flags.get("spared",false),profile,flags)
	ui.show_ending(ending.title,ending.body,"What became of everyone")
	dialogue_voice.present(ending.voice_key)

## Timed lines play while the player can move. A silent line must always be
## readable, and must never start unexpectedly if voices are enabled later.
func speak_caption(speaker: String, line: String, fallback_seconds: float, chosen := "") -> float:
	hush_caption()
	var key := line.sha256_text()
	if dialogue_voice.audible(key):
		var keys := [key]
		if not chosen.is_empty(): keys.push_front(chosen.sha256_text())
		dialogue_voice.present_parts(keys)
		if dialogue_voice.speaking:
			_caption_playback = true
			var seconds: float = dialogue_voice.duration()
			if not chosen.is_empty():
				_caption_reply = {"key":key, "speaker":speaker, "line":line, "duration":seconds - dialogue_voice.segment_duration}
				ui.caption(profile.name, chosen, dialogue_voice.segment_duration + .25, true)
			else:
				ui.caption(speaker, line, seconds + .25, true)
			return seconds
	ui.caption(speaker, line, fallback_seconds + .25)
	return fallback_seconds

func hush_caption() -> void:
	if _caption_playback: dialogue_voice.stop()
	_clear_caption()

func _clear_caption() -> void:
	_caption_playback = false
	_caption_reply.clear()
	ui.hush()

func _update_voice_controls() -> void:
	if not _caption_reply.is_empty() and dialogue_voice.current_key == _caption_reply.key:
		ui.caption(_caption_reply.speaker, _caption_reply.line, _caption_reply.duration + .25, true)
		_caption_reply.clear()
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
	if speaker == "Hero": speaker = str(profile.get("name","Rowan"))
	if current_dialogue in ["echo","night"] and speaker == "Thessa" and not flags.get("clue_memorial", false):
		speaker = "Echo" if current_dialogue == "echo" else "Guest of honor"
	ui.set_voice_progress(speaker, dialogue_voice.progress, dialogue_voice.segment, dialogue_voice.occurrence)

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
	if mode in ["play","pause","journal","scene"]:
		if _caption_playback and not dialogue_voice.audible(dialogue_voice.current_key):
			_caption_playback = false
			dialogue_voice.stop()
			if not _caption_reply.is_empty():
				ui.caption(_caption_reply.speaker, _caption_reply.line, _caption_reply.duration + .25)
				_caption_reply.clear()
			else: ui.caption_text_only()
		ui.sync_caption(mode in ["pause","journal"])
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
	# A memory is never saved: the file keeps the moment before it began.
	if night != null or profile.is_empty() or mode in ["title","creator"]: return
	var p:Vector3=hero.position
	if hero.health<=0: p=checkpoint
	p=_surface_position(p)
	checkpoint=_surface_position(checkpoint)
	var data:Dictionary={"version":1,"profile":profile,"flags":flags,"herbs":herbs,"elapsed":elapsed,"position":[p.x,p.y,p.z],"checkpoint":[checkpoint.x,checkpoint.y,checkpoint.z],"health":100.0 if hero.health<=0 else hero.health,"potions":_rations() if hero.health<=0 else hero.potions}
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
	# They made that walk before the save: whoever comes back finds them there.
	world.villagers.stage(Townsfolk.act_for(flags),true)
	if flags.get("night_low",false): world.mark_collected("tide_ring")
	for id in flags:
		if flags[id] and world.markers.has(id) and not _still_humming(id): world.mark_collected(id)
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
		hero.potions=_rations()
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
	if not is_instance_valid(boss): _set_the_hour(0.0)
	_set_mode("play")
	_update_camera(.01,true)
	ui.show_hud(profile)
	if flags.has("spared"): show_ending()
	elif restarted_hunt: ui.toast("Hunt restored at the checkpoint · health and ambrosia replenished")
	else: ui.toast("Welcome back · the lighthouse is still lit")

func objective() -> Dictionary:
	if night != null: return {"title":night.aim.title,"detail":night.aim.detail,"target":night.target()}
	if flags.has("spared"): return {"title":"The tenth morning","detail":"Your promise is fulfilled.","target":World.POINTS.keeper}
	if flags.get("boss_defeated",false):
		if not flags.get("truth",false):
			return {"title":"You skipped a page","detail":"Thessa can wait. Bring the evidence back to Ione.","target":World.POINTS.keeper}
		return {"title":"The last promise","detail":"Return to Thessa in the sanctuary.","target":Island.GUARDIAN+Vector3(0,0,1)}
	if flags.get("hunt_started",false): return {"title":"Break the guardian's strength","detail":"Parry coral marks, dodge gold ones, then answer.","target":Island.GUARDIAN+Vector3(0,0,1)}
	if not flags.get("contract",false): return {"title":"Somebody left the light on","detail":"Speak to Ione, the lighthouse keeper.","target":World.POINTS.keeper}
	if clue_count()<3:
		var available:Array[String]=[]
		for id in ["clue_net","clue_bell","clue_memorial"]:
			if not flags.get(id,false): available.append(id)
		available.sort_custom(func(a:String,b:String)->bool:return hero.position.distance_to(World.POINTS[a])<hero.position.distance_to(World.POINTS[b]))
		var names:Dictionary={"clue_net":"the nets west of the harbor","clue_bell":"the bell to the east","clue_memorial":"the northern memorial"}
		return {"title":"What the tide remembers","detail":str(clue_count())+"/3 traces · investigate "+str(names[available[0]])+".","target":World.POINTS[available[0]]}
	if not flags.get("truth",false): return {"title":"Awkward family questions","detail":"Bring the evidence back to Ione.","target":World.POINTS.keeper}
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
	if night != null: location = night.text.place
	var points:Array=[]
	for id in [] if night != null else ["keeper","clue_net","clue_bell","clue_memorial","altar"]:
		points.append({"position":World.POINTS[id],"kind":"clue" if str(id).begins_with("clue") else id,"done":flags.get(id,false)})
	ui.update_hud({"health":hero.health,"stamina":hero.stamina,"focus":hero.focus,"potions":hero.potions,"objective":obj.title,"objective_detail":obj.detail+"  ·  "+str(int(hero.position.distance_to(target)))+"m","location":location,"clues":clue_count(),"herbs":herbs,"oil":flags.get("oil",false),"boss_name":boss.display_name if is_instance_valid(boss) and not boss.dead and not boss.dormant else "","boss_health":boss.health if is_instance_valid(boss) else 0,"boss_max":boss.max_health if is_instance_valid(boss) else 1,"time":elapsed,"player_position":hero.position,"target_position":target,"map_points":points})

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(ui) and mode == "play":
		pause_game()

func _exit_tree() -> void:
	scene.release()
	if night != null: night.release()
