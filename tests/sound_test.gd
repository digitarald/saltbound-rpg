extends SceneTree
## Exercise the real bus layout, imported resources and playback state machine.
const Mix = preload("res://scripts/soundscape.gd")
const Bank = preload("res://content/sound_bank.gd")
const Island = preload("res://content/island.gd")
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
	check(mix._clips.size()==59, "every shipping effect is reachable")
	for player: AudioStreamPlayer in mix._score.values() + mix._beds.values():
		check(player.stream is AudioStreamOggVorbis and player.stream.loop and player.stream.get_length()>30.0, "long stereo loop " + player.name)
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
	for tell in ["guardian_windup", "guardian_strain"]:
		var duration := (.95 if tell=="guardian_windup" else 1.35) * .86
		mix.emit_at(tell, Island.GUARDIAN, duration)
		var p := mix._points[0]
		var length := p.stream.get_length() / p.pitch_scale
		check(length <= duration and length >= duration * .90, tell + " fits phase two")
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
	check(mix._score.after.playing, "epilogue supersedes the previous conversation")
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
	mix.shutdown()
	await create_timer(.25).timeout
	mix.free()
	print("SALTBOUND_SOUND_RESULT ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(0 if failed==0 else 1)
