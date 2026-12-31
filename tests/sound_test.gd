extends SceneTree
## Exercise the real bus layout, imported resources and playback state machine.
const Mix = preload("res://scripts/soundscape.gd")
const Bank = preload("res://content/sound_bank.gd")
const Island = preload("res://content/island.gd")
const Map = preload("res://scripts/nacre/acoustics.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL ", why)

func run() -> void:
	Engine.max_fps = 100
	var mix := Mix.new()
	root.add_child(mix)
	mix.start()
	mix.set_process(false)
	for bus: String in ["Master", "Music", "Ambience", "Effects", "Sanctuary", "Dialogue"]:
		check(AudioServer.get_bus_index(bus)>=0, "bus " + bus)
	check(AudioServer.get_bus_send(AudioServer.get_bus_index("Sanctuary")) == &"Effects", "stone reverb respects effects mute")
	for stream: AudioStream in mix._clips.values():
		check(stream is AudioStreamWAV and stream.get_length()>.05 and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED, "one-shot imported and finite")
	check(mix._clips.size()==125, "every shipping effect is reachable")
	for player: AudioStreamPlayer in mix._score.values() + mix._beds.values():
		check(player.stream is AudioStreamOggVorbis and player.stream.loop and player.stream.get_length()>20.0, "long stereo loop " + player.name)
	for loop: AudioStream in mix._world.loops.values():
		check(loop is AudioStreamOggVorbis and loop.loop and loop.get_length()>2, "looping spatial resource")
	mix.configure({"music_volume":0,"effects_volume":-20,"ambience_volume":"invalid"})
	check(AudioServer.is_bus_mute(1) and AudioServer.is_bus_mute(3) and not AudioServer.is_bus_mute(2), "zero mutes only the selected channels")
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(2))-.8)<.01, "invalid volume uses default")
	mix.configure({})
	mix.direct("title", Vector3.ZERO, "", {}, false)
	mix._process(3)
	check(mix._score.beacon.playing and mix._beds.harbor.playing and not mix._beds.temple.playing, "title opens on harbor")
	mix.direct("play", Vector3(0,0,-10), "", {}, true)
	mix._process(.4)
	check(mix._score.beacon.playing and mix._score.undertow.playing, "combat crossfade overlaps")
	mix.direct("play", Vector3(0,0,-10), "", {}, false)
	check(mix._track == "undertow", "brief movement beyond aggro does not flap the music")
	mix._process(4)
	mix.direct("play", Vector3(0,0,-10), "", {}, false)
	check(mix._track == "beacon", "exploration returns")
	mix.direct("play", Island.GUARDIAN, "", {"hunt_started":true}, true)
	mix._process(2)
	check(mix._score.oath.playing and not mix._score.beacon.playing and mix._beds.temple.playing, "guardian score and court acoustics")
	for player in mix._points: player.stop()
	mix.set_dialogue_active(true)
	mix.emit_at("refill", Island.GUARDIAN)
	var boat := mix._points[0]
	check(boat.max_db == -9.0 and boat.volume_db == -13.0, "the close boat camera preserves the last words")
	boat.stop()
	mix.emit_at("ridge", Island.GUARDIAN)
	check(boat.max_db == 0.0 and boat.volume_db == -15.0, "crowd supports a solo voice and resets the boat cap")
	boat.stop()
	mix.set_dialogue_active(false)
	mix.emit_at("refill", Island.GUARDIAN)
	check(boat.max_db == 0.0 and boat.volume_db == -4.0, "the water rises at full level with speech disabled")
	boat.stop()
	var lengths := {"guardian_windup":.84, "guardian_strain":1.188, "guardian_wave":1.276, "guardian_backhand":.546,
		"wraith_windup":.82, "wraith_backhand":.56, "lancer_windup":.92, "cantor_windup":1.1,
		"lancer_backhand":.56, "guardian_geyser":.95 * .88, "spout_warn":1.0}
	for tell in Bank.WARNINGS:
		var duration: float = lengths[tell]
		mix.emit_at(tell, Island.GUARDIAN, duration)
		var p := mix._points[0]
		var length := p.stream.get_length() / p.pitch_scale
		check(length <= duration and length >= duration * .90, tell + " fits phase two")
		check(p.pitch_scale < 1.28 and p.pitch_scale > .75, tell + " keeps natural pitch")
		p.stop()
	mix.emit_at("guardian_slam", Island.GUARDIAN)
	await physics_frame
	await physics_frame
	check(mix._points[0].playing and mix._points[0].bus==&"Sanctuary", "guardian in 3D court")
	mix.direct("pause", Island.GUARDIAN, "", {}, false)
	check(mix._points[0].stream_paused and mix._track=="oath", "pause holds impact and score selection")
	mix.direct("play", Island.GUARDIAN, "", {"hunt_started":true}, true)
	check(not mix._points[0].stream_paused, "resume attack")
	mix.direct("dialogue", Island.GUARDIAN, "guardian_choice", {"boss_defeated": true}, false)
	mix._process(.65)
	check(not mix._score.oath.playing and not mix._beds.temple.playing and mix._beds.surf.playing, "unbound scene leaves only surf")
	mix.direct("ending", Island.GUARDIAN, "guardian_choice", {"spared":false}, false)
	mix._process(2)
	check(mix._score.lament.playing, "reef has its own elegy")
	mix.direct("ending", Island.ARRIVAL, "", {"spared":true}, false)
	mix._process(2)
	check(mix._score.after.playing and not mix._score.lament.playing, "a different morning for the boat builders")
	for group: String in Bank.VARIANTS:
		var last := ""
		var repeated := false
		for i in 50:
			var sample := mix._variant(group)
			repeated = repeated or sample==last or not mix._clips.has(sample)
			last = sample
		check(not repeated,"no immediate repeats for " + group)
	mix.reset_scene()
	mix.cue("signal")
	mix.cue("ui_focus")
	check(mix._signal_player.playing and mix._accents[0].playing, "UI cannot steal lighthouse call")
	mix.direct("play", Island.ARRIVAL, "", {}, false)
	check(not mix._signal_player.playing, "leaving the opener cancels the call")
	mix.cue("clue_bell")
	check(mix._points[0].global_position == mix._spot_at.bell, "the trace rings at the bell")
	mix._points[0].stop()
	mix.emit_at("step",Vector3(0,0,25),1.4)
	check(mix._points[0].stream.resource_path.contains("wood_"),"steps select deck variant")
	for key: String in Bank.CUES:
		mix.emit_at(key, Island.ARRIVAL)
		await physics_frame
	for key: String in Bank.ACCENTS: mix.cue(key)
	mix.set_muted(true)
	mix.emit_at("attack_1", Island.ARRIVAL)
	mix.cue("ui_confirm")
	check(not mix._points.any(func(p):return p.playing) and not mix._accents.any(func(p):return p.playing), "mute cancels effects")
	check(mix._score.after.stream_paused, "mute holds music")
	mix.set_muted(false)
	check(not mix._score.after.stream_paused, "unmute restores loop")
	await spatial(mix)
	await memories(mix)
	court(mix)
	mix.shutdown()
	await create_timer(.25).timeout
	mix.free()
	print("SALTBOUND_SOUND_RESULT ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(0 if failed==0 else 1)

func spatial(mix: Mix) -> void:
	var here := Map.campfire()
	mix.reset_scene()
	mix.set_environment(0,1,"leaving","",0)
	mix.direct("play",here,"",{},false)
	mix._process(2)
	var world := mix._world
	check(mix._track=="depart" and world.fire.playing and world.fire.bus==&"Ambience", "refuge crackles during evacuation")
	var quiet: float = mix._gains.wind
	mix.set_environment(0,2.5,"hunt","",0)
	mix.direct("play",here,"",{"hunt_started":true},false)
	mix._process(2)
	check(quiet < .2 and mix._gains.wind > .9, "storm rises with the wind")
	mix.flash()
	mix._process(.4)
	check(mix._thunder_in > 0, "light reaches us before thunder")
	mix._process(.5)
	check(mix._points.any(func(p): return p.playing and "thunder" in p.stream.resource_path), "thunder arrives")
	var body := Node3D.new()
	root.add_child(body)
	body.global_position = here
	mix.follow(body,"bolt",here)
	var p: AudioStreamPlayer3D = world.moving[body.get_instance_id()]
	mix.follow(body,"bolt_return",here+Vector3.RIGHT)
	check(p.pitch_scale > 1.2 and p.global_position==here+Vector3.RIGHT and world.moving.size()==1, "reflected bolt changes in place")
	# 3D playback enters the audio server at the next physics tick.
	await physics_frame
	await physics_frame
	mix.direct("journal",here,"",{},false)
	mix._process(.5)
	check(mix._beds.wind.stream_paused, "journal holds the storm")
	check(p.stream_paused and world.fire.stream_paused, "journal suspends moving sound and fire")
	mix.direct("play",here,"",{},false)
	mix.set_muted(true)
	check(mix._beds.wind.stream_paused, "mute holds the storm")
	check(p.stream_paused and world.fire.stream_paused, "mute suspends moving sound and fire")
	mix.set_muted(false)
	check(not p.stream_paused and not world.fire.stream_paused, "resume spatial channels")
	mix.unfollow(body)
	check(world.moving.is_empty(), "projectile releases player")
	mix.follow(body,"crest",here)
	body.free()
	check(world.moving.is_empty(), "early deletion releases the wave")
	var speaker := Node3D.new()
	root.add_child(speaker)
	speaker.global_position = here
	var line: String = preload("res://content/villagers.gd").ACTS.evening.dimos.lines[0]
	if FileAccess.file_exists(world.MANIFEST):
		check(mix.remark(speaker,"Dimos",line)>1.0, "actual villager recording resolves by script")
		speaker.position += Vector3.LEFT
		mix._process(.2)
		check(world.speech.bus==&"Dialogue" and world.speech.position.x==speaker.position.x and not mix._dialogue_active,
			"moving street voices stay on dialogue bus without ducking score")
		mix.configure({"voice_volume":0.0})
		check(not world.speech.playing and mix.remark(speaker,"Dimos",line)==0.0, "muted voices return captions")
		mix.configure({})
		mix.remark(speaker,"Dimos",line)
		mix.direct("pause",here,"",{},false)
		mix.set_muted(true)
		mix.direct("play",here,"",{},false)
		mix.set_muted(false)
		check(world.speech.stream == null, "unmute never replays a stale remark")
	mix.follow(speaker,"hum",here)
	mix.flash()
	mix.reset_scene()
	check(not mix._beds.wind.playing and mix._gains.wind == 0.0, "reset clears the storm")
	check(world.moving.is_empty() and not world.fire.playing and mix._thunder_in<0, "reset clears weather, fire and singers")
	speaker.free()

func memories(mix: Mix) -> void:
	mix.reset_scene()
	var at := Island.ARRIVAL
	var owner := Node3D.new()
	root.add_child(owner)
	var world := mix._world
	mix.set_environment(0,1,"evening","night",0,"net","open")
	mix.direct("scene",at,"",{},false)
	mix._process(2)
	mix.follow(owner,"wall",at,.5)
	await physics_frame
	await physics_frame
	var wall: AudioStreamPlayer3D = world.moving[owner.get_instance_id()]
	check(mix._score.breakwater.playing and mix._gains.harbor < .33 and wall.bus == &"Ambience", "the wall replaces the present harbor")
	mix.set_environment(0,1,"evening","",0,"net")
	for mode in ["play","dialogue","journal","play"]:
		mix.direct(mode,at,"",{},true)
		mix._process(.2)
		check(mix._track == "breakwater" and world.moving.get(owner.get_instance_id()) == wall and wall.stream_paused == (mode == "journal"),
			"same wall and score across " + mode)
	mix.emit_at("surge_warn",at)
	mix.flash()
	mix.set_environment(0,1,"evening","",0)
	check(world.moving.is_empty() and mix._thunder_in < 0 and not mix._points.any(func(p): return p.playing),
		"walking out cancels the rush, pressure and thunder")
	mix.set_environment(0,2.5,"evening","night",0,"bell","oath")
	mix.direct("scene",at,"",{},false)
	mix.flash()
	mix._process(.99)
	check(mix._track == "promise" and mix._thunder_in > 0, "Styx flash leads by a full second")
	mix._process(.02)
	check(mix._points.any(func(p): return p.playing and "thunder" in p.stream.resource_path), "the oath is answered")
	mix.set_environment(0,1,"evening","night",0,"bell","close")
	check(not mix._points.any(func(p):return p.playing), "skipping the oath cuts a sounding thunderclap")
	mix.emit_at("clapper",at)
	mix.set_environment(0,1,"evening","night",22,"bell","close")
	mix.direct("scene",at,"",{},false)
	mix._process(.5)
	mix.emit_at("step",at)
	check(mix._track.is_empty() and not mix._gains.values().any(func(g):return g>0) and mix._points[0].playing and not mix._points[1].playing,
		"the last iron sound dies into silence")
	mix.set_environment(0,1,"evening","",0,"chain")
	mix.direct("play",at,"",{},false)
	mix.follow(owner,"link_drag",at)
	mix.follow(owner,"link_hold",at)
	check(mix._track == "bonds" and world.moving.size() == 1 and world.moving[owner.get_instance_id()].stream == world.loops.link_hold,
		"hands on the chain replace dragging with strain")
	mix.set_environment(-3.25,1,"evening","",0,"low")
	mix.direct("play",at,"",{},false)
	mix._process(8)
	check(mix._track.is_empty() and world.moving.is_empty() and mix._gains.surf < .01 and not mix._points.any(func(p):return p.playing),
		"no chains, market or score on the exposed floor")
	mix.direct("play",at,"",{},true)
	check(mix._track == "undertow", "the waking crew brings in combat")
	owner.free()

func court(mix: Mix) -> void:
	mix.reset_scene()
	var tide := preload("res://scripts/nacre/court_tide.gd").new()
	root.add_child(tide)
	mix.court_tide = tide
	var at := Vector3(0, tide.Topography.surface(0,-45), -45)
	mix.direct("play",at,"",{"hunt_started":true},true)
	tide.rise(0)
	for kind in ["step","enemy_step"]:
		mix.emit_at(kind,at)
		check("water_" in mix._points[0].stream.resource_path, kind + " splashes across the court")
		mix._points[0].stop()
	tide.drain(0)
	mix.emit_at("step",at)
	check("stone_" in mix._points[0].stream.resource_path, "kneeling restores stone underfoot")
	for i in 3: mix.emit_at("spout_warn",at+Vector3.RIGHT*i,1.0)
	for i in 32: mix.emit_at("enemy_step",at)
	check(mix._points.filter(func(p):return p.playing and p.stream == mix._clips.spout_warn).size() == 3,
		"three warnings survive a crowded fight")
	mix.direct("dead",at,"",{},false)
	check(not mix._points.any(func(p):return p.playing and p.stream == mix._clips.spout_warn), "defeat clears all warnings")
	tide.free()
