extends SceneTree
## Exercise actor events with a silent mixer. Hold simulation between tests so
## every tick below is an intentional strike, step or projectile movement.
const Hero = preload("res://scripts/hero.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Controls = preload("res://content/controls.gd")
const Acoustics = preload("res://scripts/nacre/acoustics.gd")
const CourtTide = preload("res://scripts/nacre/court_tide.gd")
const Spout = preload("res://scripts/spout.gd")
const Bank = preload("res://content/sound_bank.gd")

class Listener extends Node:
	var events: Array[String] = []
	var loops: Dictionary = {}
	var strengths: Dictionary = {}
	var last_at: Vector3
	func emit_at(key: String, at: Vector3, strength := 1.0) -> void:
		events.append(key)
		last_at = at
		strengths[key] = strength
	func cue(key: String) -> void: events.append(key)
	func follow(actor: Node3D, key: String, at: Vector3, gain := 1.0) -> void:
		loops[actor] = {"key":key, "at":at, "gain":gain}
	func unfollow(actor: Node3D) -> void:
		loops.erase(actor)

var mic := Listener.new()
var stage := Node3D.new()
var hero := Hero.new()
var passed := 0
var failed := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL ", label, " ", mic.events)

func actor(kind: String, gap := 2.0, twist := "") -> Enemy:
	var enemy := Enemy.new()
	enemy.configure(kind, Vector3.FORWARD * gap, twist)
	enemy.target = hero
	stage.add_child(enemy)
	return enemy

func windup(enemy: Enemy, attack: String, key: String) -> void:
	enemy._chain = [attack]
	mic.events.clear()
	enemy._begin_attack(Vector3.BACK)
	check(mic.events == [key] and mic.strengths[key] == enemy._windup_duration(), "timed warning for " + attack)

func run() -> void:
	Controls.install()
	root.add_child(mic)
	mic.add_to_group("soundscape")
	root.add_child(stage)
	stage.add_child(hero)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(60, 1, 60)
	collision.shape = slab
	collision.position.y = -.5
	floor_body.add_child(collision)
	root.add_child(floor_body)
	await physics_frame
	test_steps()
	test_answers()
	test_undertow()
	test_encounters()
	test_flood()
	test_spouts()
	test_note()
	await process_frame
	check(mic.loops.is_empty(), "no combat loops after removal")
	stage.free()
	floor_body.free()
	mic.free()
	print("SALTBOUND_COMBAT_SOUND ", JSON.stringify({"passed":passed, "failed":failed}))
	quit(1 if failed else 0)

func test_steps() -> void:
	hero.position.z = 26.0
	hero.stage_speed = 1.7
	for i in 80: hero._process(1.0 / 60)
	check(mic.events.count("step") == 2 and Acoustics.surface(mic.last_at) == "wood", "disabled hero still walks on the pier")
	hero.stage_speed = 0.0
	hero._on_footstep(1.0)
	check(mic.events.count("step") == 2, "no step after settling")
	hero.position = Vector3.ZERO
	hero.enabled = true
	for kind in ["wraith", "lancer", "cantor", "guardian"]:
		mic.events.clear()
		var enemy := actor(kind, 13.0)
		for i in 4: enemy._physics_process(1.0 / 60)
		for i in 70: enemy._process(1.0 / 60)
		check(mic.events.has("guardian_step" if kind == "guardian" else "enemy_step"), kind + " gait produces footsteps")
		enemy.free()

func test_answers() -> void:
	mic.events.clear()
	hero.toggle_lock()
	check(mic.events.is_empty(), "an empty lock request does not pretend to succeed")
	var enemy := actor("wraith")
	hero.toggle_lock()
	hero.toggle_lock()
	check(mic.events == ["lock_on","lock_off"], "two distinct lock states")
	windup(enemy, "cut", "wraith_windup")
	windup(enemy, "backhand", "wraith_backhand")
	hero.perform_parry()
	hero.perform_parry()
	check(mic.events.count("parry_attempt") == 1 and not mic.events.has("parry"), "only accepted input raises the blade")
	enemy._resolve_attack()
	check(mic.events.count("parry") == 1 and not mic.events.has("guardian_hit"), "parry only at contact")
	hero.perform_attack()
	check(not mic.events.has("riposte"), "riposte waits for contact")
	hero._resolve_attack()
	check(mic.events.count("riposte") == 1, "answered opening rings")
	hero.perform_dodge()
	hero.take_damage(1, enemy.position, enemy)
	hero.dodge_invulnerability_timer = .02
	hero.take_damage(1, enemy.position, enemy)
	check(mic.events.count("perfect") == 1, "only a last-moment dodge rings")
	enemy.free()
	hero.restore()
	enemy = actor("lancer", 4.8)
	windup(enemy, "thrust", "lancer_windup")
	enemy._resolve_attack()
	check(mic.events.has("lancer_strike"), "the spear has its own voice")
	enemy.free()

func test_undertow() -> void:
	var enemy := actor("guardian", 6.0)
	windup(enemy, "sweep", "guardian_windup")
	windup(enemy, "lance", "guardian_windup")
	enemy.phase = 2
	windup(enemy, "backsweep", "guardian_backhand")
	windup(enemy, "slam", "guardian_strain")
	enemy._resolve_attack()
	check(mic.events.has("guardian_slam"), "chain and impact for a slam")
	windup(enemy, "undertow", "guardian_wave")
	enemy._resolve_attack()
	var wave := get_first_node_in_group("waves")
	check(mic.loops.has(wave) and mic.loops[wave].key == "crest" and not mic.events.has("guardian_slam"), "wave starts without a false slam")
	var first: Dictionary = mic.loops[wave]
	wave._physics_process(.6)
	var near: Dictionary = mic.loops[wave]
	check(near.gain > first.gain and is_equal_approx(near.at.z - first.at.z, wave.speed * .6), "crest rises and travels at the damaging front")
	hero.invulnerable = true
	wave._physics_process(.28)
	check(mic.loops[wave].gain < near.gain and wave.spent, "the wash recedes after the crossing")
	hero.invulnerable = false
	wave.free()
	check(mic.loops.is_empty(), "interrupting the fight cancels the wave")
	enemy.free()

func test_encounters() -> void:
	mic.events.clear()
	var ambusher := actor("wraith", 6.0, "ambush")
	ambusher._physics_process(.1)
	check(ambusher.lurking and mic.events.is_empty(), "nothing gives away a hidden ambusher")
	ambusher.position.z = -4.0
	ambusher._physics_process(.1)
	ambusher._physics_process(.1)
	check(mic.events == ["ambush"], "one burst of earth on rising")
	ambusher.free()
	var captain := actor("lancer", 3.0, "captain")
	windup(captain, "backhand", "lancer_backhand")
	check(Bank.WARNINGS.has("lancer_backhand") and Bank.CUES.has("lancer_backhand"), "captain backhand stays audible")
	captain.free()
	var guard := actor("wraith", 2.0, "shield")
	guard.visual.rotation.y = PI
	mic.events.clear()
	guard.receive_hit(20.0, hero.position, .2)
	check(mic.events == ["shield"], "a blocked cut rings instead of cutting")
	guard.receive_hit(20.0, guard.position + Vector3.FORWARD, .2)
	check(mic.events == ["shield", "wraith_hit"], "a cut behind the shield gets through")
	var singer := actor("cantor", 7.0, "mend")
	var friend := actor("wraith", 3.0)
	friend.health -= 10.0
	mic.events.clear()
	singer._sing(.05)
	check(mic.events == ["mend_song"] and mic.last_at == singer._light.global_position, "a single healing note identifies the singer")
	check(friend.health == friend.max_health - 3.0 and guard.health == guard.max_health - 17.0, "everyone healed on the same beat")
	singer._sing(.5)
	singer.state = "stagger"
	singer._sing(1.0)
	check(mic.events.size() == 1, "stagger silences healing and notes respect the cooldown")
	singer.state = "chase"
	guard.health = guard.max_health
	friend.health = friend.max_health
	singer._sing(1.0)
	check(mic.events.size() == 1, "no note for full-health allies")
	singer.free()
	friend.free()
	guard.free()

func test_flood() -> void:
	var water := CourtTide.new()
	stage.add_child(water)
	mic.events.clear()
	water.rise(1.8)
	water._process(.2)
	water.rise(1.8)
	water.rise(0.0)
	check(mic.events == ["court_fill"] and mic.last_at.z == water.CENTER.y, "one surge for the court, including early settlement")
	water.drain(3.5)
	water._process(1.0)
	water.drain(0.0)
	water.rise(0.0)
	water.drain(0.0)
	check(mic.events == ["court_fill","court_drain"], "drain plays once and instant resets are silent")
	water.free()

func test_spouts() -> void:
	var boss := actor("guardian", 9.0)
	boss.phase = 2
	hero.restore()
	windup(boss, "geyser", "guardian_geyser")
	check(boss.position.distance_to(hero.position) < boss.attack.reach, "the hero is inside the cast's full reach")
	boss._resolve_attack()
	var marks := get_nodes_in_group("waves")
	check(hero.health == 100.0 and marks.size() == Spout.COUNT and mic.events == ["guardian_geyser"], "the cast sets three traps without an instant hit")
	check(Bank.WARNINGS.has("guardian_geyser") and Bank.CUES.has("guardian_geyser"), "the cast has a distinct timed warning")
	if marks.is_empty():
		boss.free()
		return
	mic.events.clear()
	hero.velocity = Vector3.ZERO
	for i in marks.size():
		var mark: Spout = marks[i]
		hero.position.x = i * 3.0
		check(is_equal_approx(mark.wait, Spout.APART * i), "warning offset matches the chase")
		if mark.wait > 0.0: mark._physics_process(mark.wait)
		check(mic.events.count("spout_warn") == i, "queued marks stay silent")
		mark._physics_process(.1)
		check(mic.events.count("spout_warn") == i + 1 and mic.last_at.x == hero.position.x and mic.strengths.spout_warn == Spout.WARNING,
			"gurgle comes from the new ring for its whole warning")
		hero.enabled = false
		mark._physics_process(2.0)
		check(not mark.spent and is_equal_approx(mark.arrives_in(hero.position), .9), "pause holds each warning")
		hero.enabled = true
	check(Bank.WARNINGS.has("spout_warn") and Bank.CUES.has("spout_warn"), "gurgles retain priority and fit the warning")
	# Move out of the first two circles, stand still in the last one.
	hero.position = marks.back().global_position
	for i in marks.size():
		var mark: Spout = marks[i]
		mark._physics_process(.88)
		check(hero.health == 100.0 and mic.events.count("spout_burst") == i, "no early burst or unmarked damage")
		mark._physics_process(.03)
		mark._physics_process(.03)
		check(mic.events.count("spout_burst") == i+1 and mic.last_at.x == i*3.0, "one burst from each marked spot")
		mark.free()
	check(hero.health == 100.0 - boss.attack.damage and mic.events.slice(-2) == ["spout_burst", "hurt"], "a stationary hero is hurt once on the final burst")
	hero.position = Vector3.ZERO
	hero.restore()
	boss.free()

func test_note() -> void:
	var singer := actor("cantor", 18.0)
	singer._physics_process(.016)
	check(mic.loops.has(singer) and mic.loops[singer].key == "hum", "the singer is audible before aggro")
	singer.hide()
	check(not mic.loops.has(singer), "hiding the present for a memory releases the hum immediately")
	singer.show()
	singer._physics_process(.016)
	check(mic.loops.has(singer), "the singer resumes after the memory")
	singer.position.z = -30.0
	singer._physics_process(.016)
	check(not mic.loops.has(singer), "the distant singer releases her loop")
	singer.position.z = -7.0
	singer._physics_process(.016)
	windup(singer, "hymn", "cantor_windup")
	singer._physics_process(.016)
	check(mic.loops[singer].gain < .5, "the hum recedes for the hymn")
	singer._resolve_attack()
	var bolt := get_first_node_in_group("bolts")
	check(mic.events.has("cantor_strike") and mic.loops[bolt].key == "bolt", "sung projectile launch")
	bolt._physics_process(.1)
	check(mic.loops[bolt].at == bolt.global_position, "the sound moves with the note")
	bolt.parried(hero.position)
	check(mic.events.has("bolt_reflect") and mic.loops[bolt].key == "bolt_return", "reflected note changes direction and sound")
	bolt._break()
	bolt._break()
	check(mic.events.count("bolt_break") == 1, "the note bursts once")
	singer.receive_hit(100.0, hero.position)
	check(not mic.loops.has(singer), "the hum stops immediately upon death")
