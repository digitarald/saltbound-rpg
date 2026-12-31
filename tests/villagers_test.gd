extends SceneTree
## Nobody in Nacre may stand in a wall, block the story, miss a chapter, or be
## in a different place because a scene was skipped or a save was opened.
const Main = preload("res://scripts/main.gd")
const Cast = preload("res://content/villagers.gd")
const Island = preload("res://content/island.gd")
const Topography = preload("res://content/topography.gd")
const STEP := 1.0 / 20.0
var game: Node3D
var town: Node3D
var passed := 0
var failed := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String, detail := "") -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label, "" if detail.is_empty() else " — " + detail)

func blocked(at: Vector2, radius := .26) -> String:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	for up: float in [.75, 1.35]:
		query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, maxf(Topography.surface(at.x, at.y), -.035 if absf(at.x) < 2.3 and at.y > 21.8 else -99.0) + up, at.y))
		for hit: Dictionary in game.get_world_3d().direct_space_state.intersect_shape(query, 4): return str(hit.collider.name)
	return ""

func leg(a: Vector2, b: Vector2) -> String:
	for i in int(a.distance_to(b) / .2) + 1:
		var p := a.move_toward(b, i * .2)
		var hit := blocked(p)
		if hit != "": return "%s at %.1f, %.1f" % [hit, p.x, p.y]
	return ""

func stops(plan: Dictionary) -> Array: return plan.get("round", [plan])
func places() -> Array: return town.people.map(func(p: RefCounted) -> Vector3: return p.node.position.snapped(Vector3.ONE * .02))
func pass_time(seconds: float) -> void:
	for i in int(seconds / STEP): town.update(STEP, game.hero, game.camera, game.enemies, game.mode == "play")

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/villagers")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	town = game.world.villagers
	game.set_process(false)
	await physics_frame
	await physics_frame

	# Where people stand and walk
	for link: Array in Cast.LINKS:
		var hit := leg(Cast.NODES[link[0]], Cast.NODES[link[1]])
		check(hit == "", "footpath %s–%s is clear" % link, hit)
	for act: String in Cast.ACTS:
		var taken: Array = []
		for who: String in Cast.PEOPLE:
			var plan := Cast.entry(act, who)
			if who == "thessa": check(plan.is_empty() == (act != "spared"), act + ": Thessa is a neighbour only once she is free")
			if plan.is_empty() and who == "thessa": continue
			var faults: Array[String] = []
			for stop: Dictionary in stops(plan):
				var hit := blocked(stop.at, .20)
				if hit != "": faults.append("stands in " + hit)
				hit = leg(Cast.NODES[stop.near], stop.at)
				if hit != "": faults.append("cannot get there: " + hit)
				if not town.people[0].node.has_clip(stop.do): faults.append("no clip " + stop.do)
				for id: String in Island.POINTS:
					var mark: Vector3 = Island.POINTS[id]
					if Vector2(mark.x, mark.z).distance_to(stop.at) < .7: faults.append("stands on " + id)
				for spot: Vector3 in [Island.ARRIVAL, Island.MOONWELL_CHECKPOINT, Island.HUNT_CHECKPOINT]:
					if Vector2(spot.x, spot.z).distance_to(stop.at) < 1.2: faults.append("blocks a checkpoint")
				for other: Array in taken:
					if other[1].distance_to(stop.at) < .62: faults.append("overlaps " + other[0])
			for stop: Dictionary in stops(plan): taken.append([who, stop.at])
			for line: String in plan.get("lines", []):
				if line.length() > 150: faults.append("line too long to read in passing")
			check(faults.is_empty(), "%s: %s has a place" % [act, who], ", ".join(faults))

	# A new story begins with everyone at work
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	game._process(STEP)
	check(town.act == "evening", "a new story opens on an ordinary evening", town.act)
	var home := places()
	game.hero.position = game._surface_position(Vector3(20, 0, 0))
	var moved := 0
	pass_time(24.0)
	for i in home.size():
		if home[i].distance_to(places()[i]) > 1.0: moved += 1
	check(moved >= 3, "people walk their rounds", "%d moved" % moved)
	var worst := ""
	for i in 40:
		pass_time(2.0)
		for p: RefCounted in town.people:
			var hit := blocked(p.place, .16)
			if hit != "": worst = "%s in %s" % [p.id, hit]
	check(worst == "", "nobody walks through a wall in eighty seconds", worst)

	# Talking
	var heard: Array = []
	town.spoke.connect(func(who: String, line: String) -> void: heard.append([who, line]))
	var dimos: RefCounted = town.people.filter(func(p: RefCounted) -> bool: return p.id == "dimos")[0]
	game.hero.position = dimos.node.position + Vector3(1.5, 0, -1.0)
	pass_time(1.0)
	check(heard.size() == 1 and heard[0][0] == "Dimos", "a neighbour speaks first when the hero comes close", str(heard))
	check(absf(dimos.node.look.x) > .1, "and looks at them")
	game._update_interactions()
	check(game.nearest_id == "villager", "talking is offered", game.nearest_id)
	game.interact()
	check(heard.size() == 2 and heard[1][1] != heard[0][1], "and brings something new")
	pass_time(1.0)
	check(heard.size() == 2, "nobody repeats themselves unasked")
	check(game.ui._overheard_panel.visible and game.ui._overheard_line.text == heard[1][1], "their words are shown")

	# Nobody walks through a portrait
	var lens: Vector3 = game.camera.position
	game.camera.global_position = dimos.node.position + Vector3(1.8, 1.5, 0)
	var seen: Array = []
	for scene_mode: String in ["play", "dialogue", "creator"]:
		game.mode = scene_mode
		game._direct_villagers(0.0)
		seen.append(dimos.node.visible and dimos.node.visibility > .9)
	game.mode = "play"
	game.camera.position = lens
	check(seen == [true, false, false], "nobody crosses in front of a portrait", str(seen))

	# Manners and fear
	game.hero.attack_timer = .3
	pass_time(.3)
	check(dimos.state == "cower", "a swung sword frightens whoever stands beside it", dimos.state)
	game.hero.attack_timer = 0.0
	pass_time(6.0)
	check(dimos.state == "post" and dimos.node.clip == "mend", "and they go back to work", dimos.state + " " + dimos.node.clip)
	var thing: Node = game._spawn_enemy("wraith", Vector3(-9.0, 0, 6.5))
	game.hero.position = game._surface_position(Vector3(-7, 0, 6))
	pass_time(3.0)
	var afraid: int = town.people.filter(func(p: RefCounted) -> bool: return p.fear > 0.0).size()
	var calm: int = town.people.filter(func(p: RefCounted) -> bool: return p.fear <= 0.0).size()
	check(afraid >= 3 and calm >= 3, "a fight clears that lane and not the whole village", "%d afraid, %d calm" % [afraid, calm])
	thing.dead = true
	pass_time(40.0)
	check(town.people.all(func(p: RefCounted) -> bool: return p.fear <= 0.0), "and life resumes when it is over")
	game._clear_enemies()

	# The hero can always get past
	pass_time(30.0)
	var standing: Array = town.people.filter(func(p: RefCounted) -> bool: return p.body.collision_layer != 0).map(func(p: RefCounted) -> String: return p.id)
	standing.sort()
	check(game.hero.collision_mask & town.LAYER != 0 and standing == ["dimos", "orestis", "yanni"], "only people who sit are solid, and only to the hero", str(standing))
	for who: String in ["markos", "thea", "daphne", "nikos"]:
		var walker: RefCounted = town.people.filter(func(p: RefCounted) -> bool: return p.id == who)[0]
		var spent := 0.0
		while spent < 60.0 and (walker.state != "walk" or walker.path.size() < 2):
			pass_time(.5)
			spent += .5
		var ahead: Vector2 = walker.place.move_toward(walker.path[0], 1.6)
		game.hero.position = game._surface_position(Vector3(ahead.x, 0, ahead.y))
		var toward: Vector2 = walker.path[-1]
		var before: float = walker.place.distance_to(toward)
		pass_time(9.0)
		check(walker.state == "post" or walker.place.distance_to(toward) < before - 1.5, "%s walks around a hero who will not move" % who, "%s %.1f → %.1f" % [walker.state, before, walker.place.distance_to(toward)])

	# On foot to the refuge
	game.hero.position = game._surface_position(Vector3(20, 0, 0))
	game.flags.truth = true
	game._process(STEP)
	check(town.act == "leaving" and town.people.any(func(p: RefCounted) -> bool: return p.node.position.z > 10.0), "the truth sends people uphill on foot", town.act)
	var arrived := 0.0
	while arrived < 140.0 and town.people.any(func(p: RefCounted) -> bool: return p.state != "away" and p.node.position.z > -21.0):
		pass_time(2.0)
		arrived += 2.0
	check(arrived < 140.0, "and the lower village is empty in good time", "%.0f s" % arrived)
	pass_time(20.0)
	var walked := places()
	town.clear()
	town.stage("leaving", true)
	var off: Array = []
	for i in town.people.size():
		if not town.people[i].plan.has("round") and walked[i].distance_to(places()[i]) > .25: off.append(town.people[i].id)
	check(off.is_empty(), "walking there and loading there end the same", ", ".join(off))
	check(town._camp.visible and not town._hull.visible, "a fire is lit at the refuge")

	# Endings, watched and skipped
	for spared: bool in [true, false]:
		var ends: Array = []
		for skipped: bool in [true, false]:
			game.start_new(game._default_profile())
			game.skip_scene()
			game._on_choice("leave")
			game.flags.merge({"contract":true, "truth":true, "hunt_started":true, "boss_defeated":true}, true)
			game._process(STEP)
			check(town.act == "hunt", "everyone is at the refuge while the guardian stands", town.act)
			game.complete_story(spared)
			game._process(STEP)
			check(town.act == "hunt" and town.people.all(func(p: RefCounted) -> bool: return p.state == "away" or p.node.position.z < -20.0), "nobody stands in the harbor as it changes")
			if skipped: game.skip_scene()
			else:
				for i in 400:
					if game.mode != "scene": break
					game._process(STEP)
			game._process(STEP)
			ends.append([town.act, town._hull.visible])
		check(ends[0] == ends[1] and ends[0][0] == ("spared" if spared else "severed"), "the morning after is peopled the same way", str(ends))
		check(town._hull.visible == spared, "the boat is only built for someone who can sail it")
	game.load_game()
	game._process(STEP)
	check(town.act == "severed", "a finished save opens on the same morning", town.act)
	game.return_title()
	game._process(STEP)
	check(town.act == "evening" and not town._camp.visible and not town._hull.visible, "the title shows an ordinary evening")
	print("SALTBOUND_VILLAGERS ", JSON.stringify({"passed":passed, "failed":failed}))
	game.sound.shutdown()
	game.queue_free()
	await create_timer(.15).timeout
	quit(1 if failed else 0)
