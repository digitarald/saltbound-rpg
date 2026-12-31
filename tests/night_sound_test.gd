extends SceneTree
## Exercise the real chapter scripts and cameras with a silent event recorder.
const Main = preload("res://scripts/main.gd")
const Mixer = preload("res://scripts/soundscape.gd")

class Listener extends Mixer:
	var events: Array[String] = []
	var loops: Dictionary = {}
	var position: Vector3
	func emit_at(key: String, at: Vector3, _strength := 1.0) -> void:
		events.append(key)
		position = at
	func cue(key: String) -> void: events.append(key)
	func follow(owner_node: Node3D, key: String, at: Vector3, gain := 1.0) -> void:
		loops[owner_node] = {"key":key, "at":at, "gain":gain}
	func unfollow(owner_node: Node3D) -> void: loops.erase(owner_node)

var game: Main
var ear := Listener.new()
var passed := 0
var failed := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL ", what, " ", ear.events)

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/night-sound")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game._on_settings({"muted":true,"voice_enabled":false})
	game.set_process(false)
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	game.sound.remove_from_group("soundscape")
	game.sound.shutdown()
	game.sound = ear
	game.add_child(ear)
	ear.add_to_group("soundscape")
	net()
	bell()
	chain()
	low_road()
	game.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(250)
	print("SALTBOUND_NIGHT_SOUND ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(1 if failed else 0)

func net() -> void:
	game.enter_night("net")
	var n := game.night
	var wall: Node3D = n.wall
	game.camera.position = Vector3(0, 1, 26)
	wall._process(.1)
	var first: Dictionary = ear.loops.get(wall, {})
	check(first.get("key") == "wall" and absf(first.at.z - 39.0) < .1, "wall sounds on the harbor arc")
	game.camera.position.x = 12
	wall.strength = .35
	wall._process(.1)
	check(ear.loops.has(wall) and ear.loops[wall].at.x > 10 and ear.loops[wall].gain > first.gain,
		"pressure grows as the wall slips and follows the camera")
	game.skip_scene()
	ear.events.clear()
	n.update(.1)
	n.next_surge = 1.75
	n.update(.1)
	check(n.speaking() and ear.events == ["surge_warn"], "surge warns even while a line is on screen")
	n.update(1.6)
	check(ear.events == ["surge_warn"], "no early or repeated impact")
	n.update(.1)
	check(ear.events == ["surge_warn","surge"] and ear.loops.has(n._wave), "the crest takes over after launch")
	n._cut()
	for i in 400:
		n.update(.1)
		if n._running: break
	check(ear.events == ["surge_warn","surge","net_cut","surge_warn","surge"], "rope breaks, then one warning for the run")
	game.leave_night(false)
	check(n._wave.is_queued_for_deletion(), "abandoning a rescue clears its wave")
	wall._process(.1)
	check(not ear.loops.has(wall), "abandoning a rescue clears wall pressure")

func bell() -> void:
	game.enter_night("bell")
	var n := game.night
	game.skip_scene()
	n.wall._process(.1)
	check(not ear.loops.has(n.wall), "the sea is absent before the oath")
	ear.events.clear()
	for i in 3: n._ring()
	check(ear.events == ["bell_full","bell_full","bell_full"], "three bright strikes with the clapper")
	n._witness()
	ear.events.clear()
	game.scene.update(14.5)
	check(ear.events.is_empty(), "the flash leaves space for delayed thunder")
	game.skip_scene()
	n.wall._process(.1)
	check(ear.loops.has(n.wall), "the wall returns for nine nights")
	game.scene.update(12.6)
	n.wall._process(.1)
	check(not ear.loops.has(n.wall), "the wall stops on the cut to the bell")
	game.scene.update(9.1)
	check(ear.events == ["clapper"] and not n.tongue.visible, "clapper goes quiet in the same frame that it vanishes")
	game.skip_scene()

func chain() -> void:
	game.enter_night("chain")
	game.skip_scene()
	var n := game.night
	ear.events.clear()
	n._begin()
	n._tick(.2)
	check(ear.loops.get(n.tethers, {}).get("key") == "link_drag", "links drag from the first pillar")
	n._grab()
	n._tick(.1)
	check(ear.loops.get(n.tethers, {}).get("key") == "link_hold", "the held chain strains")
	for i in 21: n._tick(.1)
	check(ear.loops.get(n.tethers, {}).get("key") == "link_drag", "links crawl again as the grip slips")
	for i in 11: n._tick(.1)
	check(not ear.loops.has(n.tethers) and ear.events == ["link_lock"], "drag stops at the lock")
	check(ear.position.is_equal_approx(n._ends("lowerarm_l")), "the lock sounds at the correct wrist")
	game.close_night()
	game.scene.update(3.5)
	check(ear.events == ["link_lock","marble"], "the stone begins at the first visible change")
	game.scene.update(9.3)
	check(ear.events.size() == 2, "no borrowed combat slam at the end")
	game.skip_scene()

func low_road() -> void:
	game.enter_night("low")
	var n := game.night
	ear.events.clear()
	game.scene.update(.7)
	check(ear.events == ["drain"], "water draws away from the quay")
	game.skip_scene()
	n.wall._process(.1)
	check(ear.loops.has(n.wall) and ear.loops[n.wall].gain < .25, "the wall recedes behind the exposed floor")
	for gift in 3: n._gift_wreck(gift)
	check(ear.events == ["drain","drag","burn","mist"], "the gifts change the wreck in three audible ways")
	n.true_post = 2
	n._loose("cross")
	n._loose("cross")
	check(ear.events.count("mooring") == 1 and absf(ear.position.x - n.POSTS[2].x) < .01,
		"one release at the selected post")
	game.close_night()
	game.scene.update(2.59)
	check(not ear.events.has("refill"), "water waits for the boat")
	game.scene.update(.02)
	check(ear.events.count("refill") == 1, "water returns with the rise")
	game.scene.update(6.2)
	n.wall._process(.1)
	check(not ear.loops.has(n.wall), "pressure falls away when the harbor refills")
	game.skip_scene()
