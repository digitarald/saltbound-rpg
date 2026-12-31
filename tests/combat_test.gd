extends SceneTree
## The rules of a duel, played through the real director: what is drawn is what
## hurts, what is coral can be parried, what is gold cannot.
const Main = preload("res://scripts/main.gd")
const Attacks = preload("res://content/attacks.gd")
const Haptics = preload("res://scripts/haptics.gd")
const PIT := Vector3(0, 0, -6)
var game: Node3D
var hero: CharacterBody3D
var impacts: Array[String] = []
var passed := 0
var failed := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String, detail := "") -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label, "" if detail.is_empty() else " — " + detail)

func ticks(count: int) -> void:
	for i in count: await physics_frame

func reset(gap: float, kind := "wraith") -> CharacterBody3D:
	game._clear_enemies()
	await ticks(2)
	hero.restore()
	hero.enabled = true
	hero.hurt_timer = 0.0
	hero.attack_timer = 0.0
	hero.dodge_timer = 0.0
	hero.dodge_invulnerability_timer = 0.0
	hero.recovery_timer = 0.0
	hero.velocity = Vector3.ZERO
	hero.position = game._surface_position(PIT + Vector3(0, 0, gap))
	hero.visual.rotation.y = 0.0
	game.camera_rig.reset_behind_character()
	var enemy: CharacterBody3D = game._spawn_enemy(kind, PIT)
	enemy.enabled = true
	enemy.target = hero
	await ticks(1)
	impacts.clear()
	return enemy

func begin(enemy: Node3D, move: String) -> void:
	enemy._chain = [move]
	enemy._begin_attack(((hero.global_position - enemy.global_position) * Vector3(1, 0, 1)).normalized())

func until(ready: Callable, limit := 240) -> bool:
	for i in limit:
		if ready.call(): return true
		await physics_frame
	return false

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/combat")
	DirAccess.make_dir_recursive_absolute(folder)
	game = Main.new()
	game.save_path = folder.path_join("save.json")
	game.settings_path = folder.path_join("settings.json")
	root.add_child(game)
	game._on_settings({"muted":true, "voice_enabled":false, "reduced_motion":true})
	await physics_frame
	game.start_new(game._default_profile())
	game.skip_scene()
	game._on_choice("leave")
	hero = game.hero
	hero.impact.connect(func(kind: String, _s: float, _p: Vector3) -> void: impacts.append(kind))

	await test_parry()
	await test_dodge()
	await test_telegraphs()
	await test_projectiles()
	await test_lock()
	await test_reactions()
	await test_turns()
	await test_ideas()
	await test_flood()
	test_vibration()

	game._clear_enemies()
	print("SALTBOUND_COMBAT ", JSON.stringify({"passed":passed, "failed":failed}))
	game.sound.shutdown()
	game.queue_free()
	await create_timer(.15).timeout
	quit(1 if failed else 0)

func test_parry() -> void:
	var enemy := await reset(2.0)
	begin(enemy, "cut")
	await until(func() -> bool: return enemy._state_time <= .10)
	hero.perform_parry()
	await until(func() -> bool: return enemy.state != "windup")
	check(impacts.has("parry") and hero.health == 100.0, "a parry in time costs nothing", str(impacts))
	check(enemy.state == "stagger" and hero.opening == enemy and hero.opening_timer > 0.0, "a turned blade leaves its owner open")
	var before: float = enemy.health
	hero.perform_attack()
	check(hero.riposting, "the next strike becomes a riposte")
	await until(func() -> bool: return not hero.attack_pending)
	check(before - enemy.health >= 40.0 or enemy.dead, "a riposte lands hard", "%.0f" % (before - enemy.health))

	enemy = await reset(2.0)
	begin(enemy, "cut")
	hero.perform_parry()
	await until(func() -> bool: return enemy.state != "windup")
	check(hero.health < 100.0 and not impacts.has("parry"), "an early parry is punished")

	enemy = await reset(2.0)
	begin(enemy, "cut")
	hero.visual.rotation.y = PI
	await until(func() -> bool: return enemy._state_time <= .10)
	hero.visual.rotation.y = PI
	hero.parry_timer = .46
	check(hero.take_damage(5.0, hero.global_position - hero.visual.global_basis.z * -2.0, enemy, true) != "parried", "nobody parries behind their back")

	enemy = await reset(3.4, "guardian")
	begin(enemy, "slam")
	await until(func() -> bool: return enemy._state_time <= .10)
	hero.perform_parry()
	await until(func() -> bool: return enemy.state != "windup")
	check(hero.health < 100.0 and not impacts.has("parry"), "gold marks cannot be parried")

func test_dodge() -> void:
	var enemy := await reset(2.0)
	begin(enemy, "cut")
	await until(func() -> bool: return enemy._state_time <= .07)
	hero.perform_dodge()
	var answer: String = hero.take_damage(12.0, enemy.global_position, enemy, true)
	check(answer == "evaded" and impacts.has("perfect") and hero.opening == enemy, "a last-moment dodge opens the attacker", str(impacts))
	impacts.clear()
	hero.dodge_invulnerability_timer = .03
	check(hero.take_damage(12.0, enemy.global_position, enemy, true) == "evaded" and not impacts.has("perfect"), "a lazy dodge is safe but earns nothing")

## Each encounter's own rule, and the honest way around it.
func test_ideas() -> void:
	var shield := await reset(1.8)
	shield.twist = "shield"
	shield.state = "chase"
	shield.visual.rotation.y = PI
	var whole: float = shield.health
	shield.receive_hit(20.0, hero.global_position, .2)
	check(is_equal_approx(whole - shield.health, 4.0), "a raised shield turns most of a light cut", str(whole - shield.health))
	shield.receive_hit(20.0, shield.global_position - Vector3(0, 0, 2), .2)
	check(whole - shield.health >= 24.0, "but not one from behind")
	shield.state = "recover"
	shield.receive_hit(20.0, hero.global_position, .2)
	check(whole - shield.health >= 44.0, "nor one that lands after its own swing")
	shield.state = "chase"
	shield.receive_hit(10.0, hero.global_position, .5)
	check(shield.state == "stagger", "and weight opens it")

	var singer := await reset(8.0, "cantor")
	singer.twist = "mend"
	var friend: CharacterBody3D = game._spawn_enemy("wraith", PIT + Vector3(2, 0, 0))
	friend.health = 40.0
	singer._sing(2.0)
	check(is_equal_approx(friend.health, 40.0 + singer.MEND), "a singer mends her friends")
	singer.state = "stagger"
	singer._sing(2.0)
	check(is_equal_approx(friend.health, 40.0 + singer.MEND), "until somebody interrupts")

	await reset(12.0)
	game._clear_enemies()
	await ticks(2)
	var hidden: CharacterBody3D = game._spawn_enemy("wraith", PIT, "ambush")
	hidden.enabled = true
	await ticks(3)
	check(hidden.lurking and not hidden.visible and not hidden.is_in_group("enemies"), "an ambusher cannot be seen or locked onto")
	hidden.receive_hit(50.0, hero.global_position)
	check(is_equal_approx(hidden.health, hidden.max_health), "nor struck through the ground")
	hero.position = game._surface_position(PIT + Vector3(0, 0, 4.5))
	await ticks(3)
	check(not hidden.lurking and hidden.visible and hidden.is_in_group("enemies"), "walking over it wakes it")
	check(hidden.state != "windup" and hidden._state_time > .8, "and it gives a moment to react", hidden.state)

	var captain: CharacterBody3D = game._spawn_enemy("lancer", PIT + Vector3(3, 0, 0), "captain")
	check(captain.max_health > 180.0 and captain._plan() == Attacks.PATTERNS.captain[0], "a captain fights to his own pattern")

func test_flood() -> void:
	game._clear_enemies()
	await ticks(2)
	var tide: MeshInstance3D = game.world.court_tide
	game.flags.hunt_started = true   # the road into the court is open
	var middle: Vector3 = game._surface_position(Vector3(0, 0, -45))
	check(tide.depth(middle) == 0.0 and not tide.visible, "the court starts dry")
	tide.rise(0.0)
	check(tide.depth(middle) > .3 and tide.depth(Vector3(0, 0, 10)) == 0.0, "the flood fills the court and nothing else")
	var boss: CharacterBody3D = game._spawn_enemy("guardian", Vector3(0, 0, -45))
	boss.enabled = true
	hero.restore()
	hero.hurt_timer = 0.0
	hero.position = game._surface_position(Vector3(0, 0, -39))
	hero.enabled = true
	hero.velocity = Vector3.ZERO
	boss.enabled = false
	preload("res://scripts/spout.gd").chase(boss, hero, 15.0)
	await until(func() -> bool: return get_nodes_in_group("waves").any(func(w: Node) -> bool: return w._age > .7), 400)
	check(hero.health == 100.0, "a spout shows its circle before it breaks")
	await until(func() -> bool: return hero.health < 100.0, 200)
	check(hero.health < 100.0, "and hurts whoever stayed in it", str(hero.health))
	await until(func() -> bool: return get_nodes_in_group("waves").is_empty(), 600)
	hero.restore()
	hero.hurt_timer = 0.0
	preload("res://scripts/spout.gd").chase(boss, hero, 15.0)
	for i in 200:
		hero.position += Vector3(sin(i * .02), 0, cos(i * .02)) * .055
		await physics_frame
	check(hero.health == 100.0, "walking away beats every one of them", str(hero.health))
	game.flags.erase("hunt_started")
	game.world.unbind_guardian()
	check(tide.depth(middle) == 0.0, "a new attempt starts dry")

func test_telegraphs() -> void:
	for id: String in Attacks.ATTACKS:
		var move: Dictionary = Attacks.ATTACKS[id]
		if move.shape in ["wave", "spout"] or move.get("bolt", false): continue
		var big: bool = id in ["sweep", "backsweep", "lance", "slam"]
		var enemy := await reset(2.0, "guardian" if big else "wraith")
		begin(enemy, id)
		var surface: PackedVector3Array = enemy._telegraph.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var furthest := 0.0
		for p in surface: furthest = maxf(furthest, -p.z)
		check(absf(furthest - float(move.reach)) < .02, id + " is drawn exactly as long as it reaches", "%.2f / %.2f m" % [furthest, move.reach])
		hero.position = enemy.position + enemy._facing * (float(move.reach) - .10)
		var inside: bool = enemy._reaches(hero)
		hero.position = enemy.position + enemy._facing * (float(move.reach) + .45)
		check(inside and not enemy._reaches(hero), id + " hurts inside its mark and not beyond it")
		var tint: Color = enemy._tell.get_shader_parameter("tint")
		check((tint == enemy.TURNABLE) == bool(move.parry), id + " wears the right colour")

## Lambdas may not capture a node that frees itself, so ask by id.
func alive(id: int) -> Node3D: return instance_from_id(id) as Node3D if is_instance_id_valid(id) else null

func test_projectiles() -> void:
	var singer := await reset(7.0, "cantor")
	begin(singer, "hymn")
	await until(func() -> bool: return not get_nodes_in_group("bolts").is_empty())
	var bolt: Node3D = get_nodes_in_group("bolts").front()
	var note := bolt.get_instance_id()
	check(bolt != null, "a cantor sings a visible note")
	await until(func() -> bool: return alive(note) == null or alive(note).global_position.distance_to(hero.global_position + Vector3.UP) < 1.9)
	hero.perform_parry()
	await until(func() -> bool: return alive(note) == null or alive(note).returned, 60)
	check(hero.health == 100.0 and alive(note) != null and alive(note).returned, "a parried note turns around")
	await until(func() -> bool: return alive(note) == null, 200)
	check(not is_instance_valid(singer) or singer.dead, "and it finds the singer")

	var tide := await reset(6.0, "guardian")
	begin(tide, "undertow")
	await until(func() -> bool: return not get_nodes_in_group("waves").is_empty())
	var wave: Node3D = get_nodes_in_group("waves").front()
	var crest := wave.get_instance_id()
	var eta: float = wave.arrives_in(hero.global_position)
	check(hero.health == 100.0 and eta > .3, "the undertow travels before it hurts", "%.2f s away" % eta)
	await until(func() -> bool: return alive(crest) == null or alive(crest).arrives_in(hero.global_position) < .08)
	hero.perform_dodge()
	await until(func() -> bool: return alive(crest) == null or alive(crest).spent)
	check(hero.health == 100.0, "a wave can be dived through")
	game._still_the_field()
	await ticks(2)
	check(get_nodes_in_group("waves").is_empty(), "no wave outlives its fight")

func test_lock() -> void:
	var first := await reset(5.0)
	var second: CharacterBody3D = game._spawn_enemy("lancer", PIT + Vector3(3.5, 0, 0))
	first.enabled = false
	second.enabled = false
	await ticks(2)
	hero.toggle_lock()
	check(hero.lock_target == first, "lock-on takes the enemy ahead")
	hero.shift_lock(1.0)
	var shifted: Node3D = hero.lock_target
	hero.shift_lock(-1.0)
	check(shifted == second and hero.lock_target == first, "a flick changes target and back again")
	first.enabled = true
	first.receive_hit(999.0, hero.global_position)
	await ticks(3)
	check(hero.lock_target != first, "a fallen enemy releases the lock")
	hero.lock_target = second
	second.free()
	await ticks(2)
	check(hero.lock_target == null and game.camera_rig.focus == null, "a vanished enemy leaves nothing behind")
	var sleeper := await reset(5.0, "guardian")
	sleeper.lie_dormant()
	hero.toggle_lock()
	check(hero.lock_target == null, "the sleeping guardian is not a target")
	# The hunt begins below the court, with Thessa a flight of steps above.
	sleeper.position = game._surface_position(Vector3(0, 0, -45))
	sleeper.wake()
	hero.position = game._surface_position(Vector3(0, 0, -36))
	await ticks(2)
	hero.toggle_lock()
	check(hero.lock_target == sleeper, "lock-on looks uphill")

func test_reactions() -> void:
	var enemy := await reset(2.0)
	enemy.enabled = false
	for side: Array in [[Vector3.FORWARD, 0], [Vector3.BACK, 1], [Vector3.LEFT, 2], [Vector3.RIGHT, 3]]:
		hero.visual.rotation.y = 0.0
		check(hero.MeleeContact.struck_side(hero.visual.global_basis, Vector3.ZERO, side[0]) == side[1], "a blow from %s bends the body that way" % str(side[0]))

func test_turns() -> void:
	var first := await reset(2.0)
	var second: CharacterBody3D = game._spawn_enemy("wraith", PIT + Vector3(2, 0, 0))
	second.enabled = true
	begin(first, "cut")
	check(not second._may_strike(Attacks.ATTACKS.cut), "blades take turns")
	check(second._may_strike(Attacks.ATTACKS.hymn), "a singer may join in")

func test_vibration() -> void:
	check(Haptics.enabled, "vibration starts on")
	game._on_settings({"vibration":false})
	check(not Haptics.enabled, "and can be turned off")
	game._on_settings({"vibration":true})
