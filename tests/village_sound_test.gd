extends SceneTree
## Run the actual town animation clips and the HUD against a recording mixer.
const Village = preload("res://scripts/nacre/villagers.gd")
const Interface = preload("res://scripts/interface.gd")
const Cast = preload("res://content/villagers.gd")
const Council = preload("res://content/council.gd")
const Villager = preload("res://scripts/nacre/villager.gd")
const Audio = preload("res://scripts/nacre/village_audio.gd")

class Stage extends Node3D:
	const PIER_Y := -.035
	var aftermath := {"level":0.0}
	func campfire(_parent: Node3D, _at: Vector3) -> void: pass

class Walker extends CharacterBody3D:
	var attack_timer := 0.0

class Probe extends Node:
	var cues: Array[String] = []
	var points: Array[Vector3] = []
	var remarks: Array = []
	var duration := 7.5

	func emit_at(key: String, point: Vector3, _gain: float) -> void:
		cues.append(key)
		points.append(point)

	func remark(who: Node3D, speaker: String, line: String) -> float:
		remarks.append([who, speaker, line])
		return duration

	func clear() -> void:
		cues.clear()
		points.clear()

var checked := 0
var failed := 0
var probe := Probe.new()
var audio := Audio.new()
var town := Village.new()
var ui := Interface.new()

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: checked += 1
	else:
		failed += 1
		print("FAIL ", label, " ", probe.cues)

func cycle(node: Villager, clip: String, act := "evening", boat := false) -> void:
	probe.clear()
	audio.reset()
	node.play(clip)
	node.clock = 0.0
	# A whole loop with variable speed, changing mid-animation.
	for i in 60:
		node.speed = .7 if i < 30 else 1.3
		var dt := node.length() / 60.0
		var before := node.clock
		node.advance(dt)
		audio.begin(dt, Vector3.ZERO)
		audio.consider(node, before, act, true, boat)
		audio.play(probe)

func test_street() -> void:
	var stage := Stage.new()
	var crowd := Village.new()
	var hero := Walker.new()
	var camera := Camera3D.new()
	root.add_child(stage)
	stage.add_child(crowd)
	stage.add_child(hero)
	stage.add_child(camera)
	crowd.setup(stage)
	hero.position = Vector3(-11, 0, 10)
	camera.position = hero.position + Vector3(0, 1.5, 4)
	probe.clear()
	for tick in 240: crowd.update(.05, hero, camera, [], true)
	check(probe.cues.has("basket"), "the first twelve seconds at the market include Irini at work")
	probe.clear()
	crowd.stage("leaving", false)
	for tick in 140: crowd.update(.05, hero, camera, [], true)
	check(probe.cues.has("village_step"), "the market clears with footsteps")
	check(not probe.cues.has("haul") and not probe.cues.has("sweep"), "no tools during evacuation")
	probe.clear()
	hero.position = Vector3(0, 7, -45)
	camera.position = Vector3(2.3, .88, 22.8)
	crowd.stage("spared", true)
	for tick in 120: crowd.update(.05, hero, camera, [], false, true)
	check(probe.cues.has("mallet"), "the ending hears the builders from the shot rather than the hero")
	probe.clear()
	for tick in 120: crowd.update(.05, hero, camera, [], false)
	check(probe.cues.is_empty(), "no village foley behind menus")
	var thessa := crowd.person("thessa")
	crowd.recalls = Council.recalls("spared", {"night_low":true})
	hero.position = thessa.node.position
	var before := probe.remarks.size()
	ui.caption("Petra", Council.VOICES.petra.shout, 4.6)
	check(ui.has_caption() and ui._caption_line.text == Council.VOICES.petra.shout, "unvoiced ridge calls remain legible with subtitles off")
	for tick in 30: crowd.update(.05, hero, camera, [], true, false, ui.has_caption())
	check(probe.remarks.size() == before and not thessa.greeted, "a story caption delays automatic street speech")
	check(probe.cues.has("mallet"), "a story caption leaves the boat builders at work")
	crowd.talk(thessa)
	check(probe.remarks[-1] == [thessa.node, "Thessa", crowd.recalls.thessa[0]], "interacting still plays the receipt recall first")
	ui.hush()
	check(not ui.has_caption(), "dismissing a caption releases street greetings")
	crowd.talk(thessa)
	check(probe.remarks[-1][2] == Cast.THESSA_FREE[0], "the next line comes from Thessa's ordinary remarks")
	crowd.remember({"thessa":Cast.entry("spared", "thessa")})
	before = probe.remarks.size()
	crowd.talk(thessa)
	crowd.talk(crowd.person("irini"))
	check(probe.remarks.size() == before and crowd.recalls.is_empty() and crowd.last_duration == 0, "no street chatter or recalls in a memory")
	crowd.stage("leaving", true)
	var petra := crowd.person("petra")
	crowd.talk(petra)
	crowd.recalls = Council.recalls("leaving", {"voice_petra":true})
	crowd.talk(petra)
	check(probe.remarks[-1][2] == Council.VOICES.petra.won, "the next Talk after a council win starts with the new recall")
	crowd.recalls = Council.recalls("leaving", {"voice_petra":true,"voice_thea":true})
	crowd.talk(petra)
	check(probe.remarks[-1][2] == petra.plan.lines[0], "another resident's decision does not restart Petra's remarks")
	var kyra := crowd.person("kyra")
	crowd.place("kyra", Council.recast("leaving", {"elders_help":true}).kyra)
	crowd.talk(kyra)
	check(probe.remarks[-1] == [kyra.node, "Kyra", kyra.plan.lines[0]], "a recast elder speaks her changed line")
	stage.free()

func run() -> void:
	root.add_child(probe)
	probe.add_to_group("soundscape")
	root.add_child(town)
	root.add_child(ui)
	ui.show_hud({})
	town.spoke.connect(func(who: String, line: String) -> void: ui.overheard(who, line, town.last_duration))
	for id: String in ["markos", "petra", "yanni", "lia", "irini"]:
		var resident := Village.Person.new()
		resident.id = id
		resident.plan = Cast.entry("evening", id)
		resident.node = Villager.new()
		town.add_child(resident.node)
		resident.node.setup(id)
		town.people.append(resident)

	var node := town.people[0].node
	for clip: String in ["sweep", "haul", "mend", "staff_idle", "tend"]:
		cycle(node, clip)
		var expected: String = {"staff_idle":"staff", "tend":"basket"}.get(clip, clip)
		check(probe.cues.has(expected), clip + " has a synchronized work sound")
		cycle(node, clip, "leaving")
		check(probe.cues.is_empty(), clip + " stops on evacuation")
	cycle(node, "tend", "spared", true)
	check(probe.cues == ["mallet", "mallet"], "boat builders strike the hull twice")
	cycle(node, "tend", "spared", false)
	check(probe.cues == ["basket", "basket"], "Irini still handles produce")
	for gait: String in ["walk", "run", "crate_walk", "basket_walk", "jar_walk", "lantern_walk"]:
		cycle(node, gait)
		check(probe.cues.count("village_step") == 2, gait + " contacts both feet at changed playback speed")
		if gait.ends_with("_walk"):
			check(probe.cues.count(gait.trim_suffix("_walk")) == 1, gait + " shifts its cargo once")

	probe.clear()
	audio.begin(.2, Vector3.ZERO)
	for i in town.people.size():
		node = town.people[i].node
		node.position = Vector3(6 - i, 0, 0)
		node.play("sweep")
		node.clock = .2
		audio.consider(node, 0.0, "evening", false, false)
	audio.play(probe)
	check(probe.cues.size() == 3 and probe.points.all(func(p: Vector3) -> bool: return p.x <= 4.0), "only the three nearest workers sound")
	probe.clear()
	audio.begin(.2, Vector3(30,0,0))
	audio.consider(node, 0.0, "evening", false, false)
	audio.play(probe)
	check(probe.cues.is_empty(), "distant jobs stay quiet")

	var person := town.people[0]
	town.talk(person)
	check(probe.remarks[0] == [person.node, "Markos", person.plan.lines[0]], "speech follows the speaker")
	check(town._hush > probe.duration and person.chat >= probe.duration and town.last_duration == probe.duration, "a walker can finish the line before moving or yielding to the next speaker")
	ui._overheard_tween.custom_step(7.2)
	check(ui._overheard_panel.visible and ui._overheard_panel.modulate.a == 1.0, "a longer take keeps the caption visible")
	ui.settings.subtitles = false
	town.talk(person)
	check(not ui._overheard_panel.visible, "subtitles off hides a spoken line")
	ui._overheard_tween.custom_step(1.5)
	ui.show_pause()
	check(not ui._overheard_tween.is_running(), "a pause holds the street caption timer")
	ui.settings.subtitles = true
	ui.close_dialogue()
	ui.show_hud({}, true)
	check(ui._overheard_panel.visible and ui._overheard_line.text == person.plan.lines[1] and is_equal_approx(ui._overheard_tween.get_total_elapsed_time(), 1.5), "resume restores the same line and reading position with newly enabled captions")
	ui.show_journal({})
	check(not ui._overheard_tween.is_running() and not ui._overheard_panel.visible, "the journal also suspends street captions")
	ui.settings.subtitles = false
	ui.settings.muted = true
	ui.close_dialogue()
	ui.show_hud({}, true)
	check(ui._overheard_panel.visible, "muting while paused restores the caption")
	ui.settings.muted = false
	probe.duration = 0.0
	town.talk(person)
	check(ui._overheard_panel.visible and ui._overheard_line.text == person.plan.lines[0], "missing or muted audio restores the line")
	for i in 3:
		town._hush = 0.0
		town._mind(town.people[i], .01, Vector3.ZERO, 2.0, [], true, true)
		check(probe.remarks[-1][2] == Cast.STARTLED[i], "alarm voice " + str(i))
	town._hush = 0.0
	var lia := town.people[3]
	var count := probe.remarks.size()
	town._mind(lia, .01, Vector3.ZERO, 2.0, [], true, true)
	cycle(lia.node, "cower")
	check(count == probe.remarks.size() and probe.cues == ["gasp"], "Lia gasps once without an adult voice")
	test_street()
	ui.free()
	town.free()
	probe.free()
	await process_frame
	print("SALTBOUND_VILLAGE_SOUND ", JSON.stringify({"passed":checked, "failed":failed}))
	quit(0 if failed == 0 else 1)
