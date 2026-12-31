extends SceneTree
## The harbor floor, walked for real with each gift: it can always be finished,
## each gift does it differently, and the sea is back where it was afterwards.
const Main = preload("res://scripts/main.gd")
const Words = preload("res://content/low_road.gd")
const Nights = preload("res://content/nights.gd")
const SAVE := "res://.build/test-results/low-road/save.json"
const SETTINGS := "res://.build/test-results/low-road/settings.json"
const GIFTS := ["tide", "ember", "veil"]
var game: Node
var hero: CharacterBody3D
var passed := 0
var failures: Array[String] = []
var _was := Vector3.ZERO
var _side := 0

func _initialize() -> void: _run()

func _check(ok: bool, what: String, detail := "") -> void:
	if ok: passed += 1
	else:
		failures.append(what)
		print("  FAIL ", what, " — ", detail)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE.get_base_dir()))
	game = Main.new()
	game.save_path = ProjectSettings.globalize_path(SAVE)
	game.settings_path = ProjectSettings.globalize_path(SETTINGS)
	root.add_child(game)
	await _frames(3)
	hero = game.hero
	game.settings.merge({"voice_enabled":false, "muted":true, "reduced_motion":true}, true)
	game._on_settings(game.settings)
	for line: String in Words.TEXT.lines:
		for gift in 3: _check(not str(Nights.line(Words.TEXT, line, {"affinity":gift, "name":"Rowan"})[1]).is_empty(), "words for " + line)
	await _begin(0)
	_check(not game.tide_ready(), "the ring is quiet before the first trace")
	for gift in 3: await _walk_it(gift)
	await _wrong_turns()
	for path: String in [SAVE, SAVE + ".tmp", SETTINGS]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Low road: %d passed, %d failed" % [passed, failures.size()])
	game.sound.shutdown()
	game.queue_free()
	await _frames(3)
	OS.delay_msec(250)
	await _frames(3)
	quit(1 if failures else 0)

func _begin(gift: int, trace := false) -> void:
	var who: Dictionary = game._default_profile()
	who.affinity = gift
	game.start_new(who)
	game.skip_scene()
	game._on_choice("leave")
	game.flags.merge({"arrival_done":true, "contract":true}, true)
	if trace: game.flags.clue_net = true
	game._set_the_hour(0.0)
	game._clear_enemies()
	game._spawn_wraiths()
	await _frames(2)

func _press(less: String, more: String, amount: float) -> void:
	Input.action_release(less)
	Input.action_release(more)
	if absf(amount) > .1: Input.action_press(more if amount > 0.0 else less, absf(amount))

## On foot, round whatever is in the way.
func _walk(to: Vector3, near := 1.1, limit := 1500) -> bool:
	for i in limit:
		var d := (to - hero.position) * Vector3(1, 0, 1)
		if d.length() < near or game.mode != "play":
			_press("move_left", "move_right", 0.0)
			_press("move_forward", "move_back", 0.0)
			return d.length() < near
		d = d.normalized()
		if _side <= 0 and hero.position.distance_to(_was) < .02: _side = 55
		_was = hero.position
		if _side > 0:
			_side -= 1
			d = (d * .3 + d.cross(Vector3.UP) * (1 if (i / 300) % 2 == 0 else -1)).normalized()
		var b: Basis = game.camera_rig.movement_basis()
		_press("move_left", "move_right", d.dot(b.x * Vector3(1, 0, 1)))
		_press("move_forward", "move_back", d.dot(b.z * Vector3(1, 0, 1)))
		await physics_frame
	_press("move_left", "move_right", 0.0)
	_press("move_forward", "move_back", 0.0)
	return false

func _cast() -> void:
	hero.focus = 100.0
	hero.power_timer = 0.0
	hero.recovery_timer = 0.0
	hero.attack_timer = 0.0
	hero.cast_power()

func _descend() -> void:
	hero.position = game._surface_position(game.World.POINTS.tide_ring + Vector3(.9, 0, -.9))
	hero.velocity = Vector3.ZERO
	await _frames(3)
	_check(game.nearest_id == "tide_ring" and game.tide_ready(), "the ring answers")
	game.interact()
	game.skip_scene()
	await _frames(12)

func _hiding() -> int: return game.enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.lurking).size()

func _fight() -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and e.enabled and not e.dead: e.receive_hit(999.0, hero.position, 1.0)
	await _frames(3)

func _walk_it(gift: int) -> void:
	var by: String = GIFTS[gift] + ": "
	await _begin(gift, true)
	hero.damage_received_multiplier = 0.0
	var home: Vector3 = game._surface_position(game.World.POINTS.tide_ring + Vector3(.9, 0, -.9))
	var hour: String = game.world.mood.current
	await _descend()
	var road: RefCounted = game.night
	_check(road != null and road.waking and game.mode == "play", by + "the floor is open")
	_check(not hero.pacified and game.world.aftermath.level < -3.0, by + "armed, on dry sand")
	# The wreck.
	_check(await _walk(road.ground(road.WRECK.x, road.WRECK.y - 4.6)), by + "walks to the wreck", str(hero.position))
	await _walk(road.ground(road.WRECK.x, road.WRECK.y), .6, 200)
	_check(not "wreck" in road.loosed and hero.position.distance_to(road._place_of("wreck")) > 1.1, by + "the hull is in the way")
	_cast()
	await _frames(200 if gift == 1 else 90)
	_check([road.hull.position.distance_to(road._place_of("wreck")) > 3.0, not road.hull.visible, road.fog > 0.0][gift], by + "the wreck gives way in its own fashion")
	_check(await _walk(road.ground(road.WRECK.x, road.WRECK.y), 1.0, 300), by + "and lets the hero through", str(hero.position))
	game.interact()
	_check("wreck" in road.loosed, by + "first mooring")
	if gift == 2:
		await _walk(road.ground(road.WRECK.x + 4.5, road.WRECK.y - 1.0))
		await _frames(460)
		_check(road.hull_body.collision_layer == 0 or road.fog <= 0.0, by + "the fog lifts")
	# The night shift.
	_check(await _walk(road.ground(0.0, 36.6), 1.6), by + "crosses the channel", str(hero.position))
	_check(await _walk(road.ground(10.6, 42.6) if hero.position.z > 41.5 else road.ground(0.4, 45.0), 2.4), by + "goes round the ship", str(hero.position))
	_check(await _walk(road.ground(9.0, 42.4), 1.4), by + "reaches the far bed", str(hero.position))
	await _walk(road.ground(road.CREW.x - 2.2, road.CREW.y + 3.2), 1.0)
	_check(road.crew.all(func(e: Node) -> bool: return e.dormant), by + "they sleep through footsteps")
	_cast()
	await _frames(110)
	var asleep: int = road.crew.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.dormant).size()
	_check(asleep == [3, 0, 3][gift], by + "sleepers after the gift", str(asleep))
	if gift == 1: await _fight()
	_check(await _walk(road._place_of("crew"), 1.4, 500), by + "reaches the second mooring", str(hero.position))
	game.interact()
	_check("crew" in road.loosed, by + "second mooring")
	_check(gift == 1 or road.crew.all(func(e: Node) -> bool: return e.dormant), by + "nobody woke who did not have to")
	# The crossroads.
	_check(await _walk(road.ground(9.0, 43.2), 1.6), by + "back round the ship", str(hero.position))
	_check(await _walk(road.ground(1.6, 43.6), 1.0), by + "reaches the posts", str(hero.position))
	_cast()
	await _frames(100)
	var pick: int = 0 if gift == 2 else road.true_post
	_check(gift != 1 or road.posts.filter(func(p: Node) -> bool: return p.visible).size() == 1, by + "ember burns the liars")
	_check(await _walk(road.ground(road.POSTS[pick].x, road.POSTS[pick].y - 1.1), .6, 500), by + "reaches the post", str(hero.position))
	await _frames(2)
	game.interact()
	_check(road.loosed.size() == 3, by + "third mooring", str(road.loosed))
	# The stone, and the way home.
	_check(await _walk(road.ground(1.6, 38.0), 1.0), by + "walks into the shrine", str(hero.position))
	await _frames(160)
	game.interact()
	_check(game.mode == "dialogue", by + "the stone can be read", game.mode)
	game._on_choice("night_take")
	await _frames(3)
	_check(road.patience > 0.0 and game.mode == "play", by + "the sea is on the clock")
	_check(await _walk(road.ground(road.BOAT.x, road.BOAT.y), 2.4, 900), by + "makes the boat", str(hero.position))
	_check(road.patience > 20.0, by + "with time to spare", str(road.patience))
	game.interact()
	_check(game.mode == "scene", by + "the ride begins")
	game.skip_scene()
	await _frames(4)
	_check(game.night == null and game.flags.get("night_low", false), by + "it is done")
	_check(hero.position.distance_to(home) < .6 and game.world.aftermath.level == 0.0 and game.world.mood.current == hour, by + "home, dry, same evening", str(hero.position))
	_check(game.enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e)).size() == get_nodes_in_group("enemies").size() + _hiding(), by + "nobody followed")
	await _frames(3)
	_check(hero.gift_cost == 25.0 and not game.tide_ready(), by + "the sea pays its debts once")
	_check(FileAccess.get_file_as_string(SAVE).contains("night_low"), by + "and that is saved")

func _wrong_turns() -> void:
	await _begin(0, true)
	hero.damage_received_multiplier = 1.0
	await _descend()
	var road: RefCounted = game.night
	hero.position = road._place_of("crew") + Vector3(0, .05, -.8)
	await _frames(3)
	game.interact()
	_check(not "crew" in road.loosed and road.crew.all(func(e: Node) -> bool: return not e.dormant and e.enabled), "loud hands wake the night shift")
	await _fight()
	game.interact()
	_check("crew" in road.loosed, "and beating them works too")
	var wrong := (int(road.true_post) + 1) % 3
	hero.position = road.ground(road.POSTS[wrong].x, road.POSTS[wrong].y - 1.2)
	await _frames(3)
	var foes: int = road.crew.size()
	game.interact()
	_check(road.crew.size() == foes + 1 and not "cross" in road.loosed, "a wrong post sings")
	hero.hurt_timer = 0.0
	hero.dodge_invulnerability_timer = 0.0
	hero.take_damage(500.0, hero.position + Vector3(0, 0, 1), null, false)
	await _frames(3)
	_check(game.mode == "dead", "the floor can kill", game.mode)
	game.retry()
	await _frames(4)
	_check(game.night == null and game.mode == "play" and hero.health > 99.0, "and gives the hero back")
	_check(game.world.aftermath.level == 0.0 and game.tide_ready(), "to try again with the sea in")
	await _descend()
	game.leave_night(false)
	await _frames(3)
	_check(game.night == null and game.tide_ready() and not game.flags.get("night_low", false), "leaving early leaves it for later")
	await _descend()
	road = game.night
	for which: String in ["wreck", "crew", "cross"]: road._loose(which)
	road.answer("night_take")
	hero.position = road.ground(-3.0, 33.0)
	road.patience = .05
	await _frames(4)
	_check(game.mode == "scene" and road.met.has("late"), "miss the boat and the boat comes for you")
	game.skip_scene()
	await _frames(3)
	_check(game.flags.get("night_low", false) and game.night == null, "with the receipt in hand")
	await _begin(0, true)
	await _descend()
	game.return_title()
	await _frames(3)
	_check(game.night == null and game.mode == "title" and game.world.aftermath.level == 0.0, "the title can be reached from the bottom of the sea")
