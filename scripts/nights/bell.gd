extends "res://scripts/nights/night.gd"
## The second night. A village that is still damp swears to let somebody go, on
## the one river nobody swears by twice.
const Wall = preload("res://scripts/nights/sea_wall.gd")
const BELL := Vector2(14, -7.4)
const SEAT := Vector2(8.3, -8.7)
## Who comes at the first, second and third ring, and where they end up.
const CROWD := [
	{"stavros":[Vector2(9.9,-5.0),"listen"], "petra":[Vector2(10.8,-3.7),"talk"]},
	{"nikos":[Vector2(12.2,-2.9),"lantern_idle"], "yanni":[Vector2(15.3,-3.3),"listen"], "irini":[Vector2(13.7,-2.6),"listen"]},
	{"leandros":[Vector2(13.0,-6.7),"idle"], "kyra":[Vector2(15.0,-6.6),"staff_idle"], "dimos":[Vector2(16.6,-4.6),"listen"], "thea":[Vector2(9.3,-6.3),"basket_idle"]}]
const FROM := ["field", "north", "field", "steps"]
var rings := 0
var wall: MeshInstance3D
var tongue: Node3D
var _swing := 0.0
var _beat := 0.0
var _answering := false
var _witness_ready := false

func _stage() -> void:
	world.mood.set_mood("night", 0.0)
	world.aftermath.hold(0.0)
	var bench := Kit.place(world, "kit/drywall", Kit.ground(SEAT.x, SEAT.y, .10, 1.05, .82), [30.0])
	keep(bench)
	tongue = keep(Kit.place(world, "kit/clapper", Transform3D(Basis.IDENTITY, ground(14, -9) + Vector3.UP * 4.42), [40.0]))
	wall = keep(Wall.new())
	wall.visible = false
	town.remember({
		"thessa":{"at":SEAT, "face":Vector2(11.5,-5.6), "near":"field", "do":"dangle", "lift":.72, "chin":.38},
		"daphne":{"at":Vector2(7.3,-6.6), "face":SEAT, "near":"field", "do":"laugh"},
		"lia":{"at":Vector2(9.2,-7.6), "face":SEAT, "near":"field", "do":"idle"}})
	node("thessa").set_tide(.25)
	hero.position = ground(11.3, -4.4)
	hero.visual.rotation.y = -.75

func compose(which: String, scene: RefCounted) -> void:
	var bell := ground(BELL.x, BELL.y)
	match which:
		"open":
			scene.length = 6.4
			scene._shot(0.0, ground(4.2, -1.6) + Vector3.UP * 2.6, ground(5.0, -2.2) + Vector3.UP * 2.3, bell + Vector3(-.5, 2.2, 0), bell + Vector3(-.8, 2.5, 0), 48)
			scene._cue(.5, func() -> void: game.ui.chapter_card(text.kicker, text.title))
			cue_line(scene, 3.0, "open")
		"oath":
			scene.length = 20.5
			_gather()
			scene._shot(0.0, bell + Vector3(-3.4, 1.7, 5.4), bell + Vector3(-2.5, 1.75, 4.8), bell + Vector3(0, 1.55, .6), bell + Vector3(0, 1.65, .6), 46)
			scene._shot(4.3, bell + Vector3(-.6, 1.55, 3.5), bell + Vector3(-.4, 1.55, 3.0), bell + Vector3(1.0, 1.45, .8), bell + Vector3(1.0, 1.5, .8), 36)
			scene._shot(8.4, bell + Vector3(.3, 1.5, 3.6), bell + Vector3(.1, 1.55, 3.3), bell + Vector3(-1.9, 1.5, 1.9), bell + Vector3(-1.9, 1.55, 1.9), 34)
			scene._shot(11.3, bell + Vector3(-2.6, .75, 4.6), bell + Vector3(-2.2, .85, 4.1), bell + Vector3(-.4, 2.3, .4), bell + Vector3(-.4, 2.5, .4), 50)
			scene._shot(15.0, bell + Vector3(-2.2, 1.9, -1.6), bell + Vector3(-2.7, 2.0, -2.0), bell + Vector3(0, 1.4, 4.0), bell + Vector3(0, 1.5, 4.0), 50)
			cue_line(scene, .3, "oath_0", 4.3)
			cue_line(scene, 4.4, "oath_1", 8.4)
			cue_line(scene, 8.6, "oath_2", 11.3)
			cue_line(scene, 11.5, "oath_3", 14.4)
			scene._cue(11.3, func() -> void:
				node("leandros").play("swear", .4)
				node("kyra").play("swear", .5))
			scene._cue(14.4, func() -> void:
				world.mood.flash(.3 if scene.still else 1.0)
				Haptics.play("awaken")
				for who in ["yanni", "irini", "petra", "dimos"]: node(who).play("cower", .12))
			cue_line(scene, 15.6, "thunder", 17.6)
			cue_line(scene, 17.6, "receipt")
		"close":
			scene.length = 25.0
			scene._cue(0.0, _hold_the_sea)
			scene._shot(0.0, Vector3(-1.5, .95, 21.4), Vector3(-2.3, 1.25, 20.0), Vector3(.2, 3.1, 30), Vector3(.3, 4.0, 30), 60)
			# Nine nights in twelve seconds: the moon goes over once for each.
			scene._ramp(0.0, 12.4, func(t: float) -> void:
				RenderingServer.global_shader_parameter_set("star_turn", t * (.5 if scene.still else 5.6))
				if scene.still: return
				var arc := fposmod(t * 9.0, 1.0) * PI
				world.mood.aim(Vector3(-cos(arc) * .85, .22 + .5 * sin(arc), .74)))
			for i in 3: cue_line(scene, .6 + i * 4.0, "night_%d" % (3 + i * 2), 4.5 + i * 4.0)
			scene._cue(8.4, func() -> void: node("thessa").play("falter", .6))
			scene._cue(12.5, _after_dark)
			scene._shot(12.5, bell + Vector3(2.7, 1.25, 4.0), bell + Vector3(2.2, 1.3, 3.4), bell + Vector3(-.2, 1.7, .4), bell + Vector3(-.2, 1.75, .4), 40)
			scene._shot(20.6, bell + Vector3(-.5, 1.1, 2.5), bell + Vector3(-.4, 1.0, 2.2), bell + Vector3(0, 3.1, -1.2), bell + Vector3(0, 3.2, -1.2), 42)
			cue_line(scene, 12.9, "tongue_0", 16.8)
			cue_line(scene, 16.8, "tongue_1", 20.6)
			# Let the last word land before the clapper falls silent.
			cue_line(scene, 20.7, "tongue_2", 21.6)
			scene._cue(21.6, func() -> void:
				tongue.visible = false
				game.sound.emit_at("clapper", tongue.global_position))

func start() -> void:
	goal("ring", Vector3(14, ground(14, -8).y, -7.6))
	_offer_rope()

func _offer_rope() -> void: spot("ring", ground(14, -7.6), "Ring the bell", _ring, 2.6)

func _ring() -> void:
	drop("ring")
	var bell := ground(14, -9) + Vector3.UP * 3.0
	game.sound.emit_at("bell_full", bell)
	Haptics.play("parry")
	_swing = 1.0
	_beat = 0.0
	hero.visual.motion.play("attack", 1, .7)
	Effects.gift(world, ground(14, -9) + Vector3.UP * .1, 0, 3.0 + rings * 1.5)
	Effects.flash(world, bell, Color("ffd9a0"), 1.6)
	var i := 0
	for who: String in CROWD[rings]:
		var spot_: Array = CROWD[rings][who]
		var plan := {"at":spot_[0], "face":BELL, "near":"field", "do":spot_[1]}
		if who in ["thea", "kyra", "nikos"]: plan.walk = {"thea":"basket_walk", "kyra":"staff_walk", "nikos":"lantern_walk"}[who]
		if who == "nikos": plan.light = true
		town.place(who, {"at":Vector2(2.0 + i * 1.1, -6.0 - i * .9), "face":BELL, "near":"field", "do":"idle"})
		town.send(who, plan, 2.0)
		i += 1
	say("ring_%d" % rings)
	rings += 1
	if rings < CROWD.size(): after(1.9, _offer_rope)
	else:
		goal("talk", stand("thessa"))
		spot("talk", ground(9.0, -7.6), "Talk to the guest of honor", _talk, 2.7)

func _tick(delta: float) -> void:
	_swing = move_toward(_swing, 0.0, delta * .22)
	_beat += delta
	tongue.rotation.z = sin(_beat * 4.6) * .30 * _swing * _swing

func _talk() -> void:
	drop("talk")
	change_subject()
	town.person("lia").plan = {"at":Vector2(10.6,-8.3), "face":BELL, "near":"field", "do":"idle"}
	var face := stand("thessa") + Vector3(0, .80, 0)
	hero.position = ground(8.9, -6.7)
	hero.visual.rotation.y = atan2(-(SEAT.x - 8.9), -(SEAT.y + 6.7))
	say("cake", func() -> void:
		hush()
		ask(text.question, face + Vector3(1.55, .08, .72), face + Vector3(.16, -.22, -.34), 38))

func answer(choice: String) -> void:
	var word := choice.trim_prefix("night_") if choice.begins_with("night_") else "trust"
	for old in ["trust", "paper", "stay"]: game.flags.erase("said_" + old)
	game.flags["said_" + word] = true
	portrait = []
	var reaction := func() -> void: node("thessa").play("laugh" if word == "paper" else "dangle", .4)
	_answering = say_choice(choice, reaction)
	if not _answering: reaction.call()
	if word == "stay":
		say("stay")
		say("stay_1")
		say("stay_2")
	else: say(word)
	say("start", func() -> void:
		town.send("thessa", {"at":Vector2(12.1,-5.5), "face":BELL, "near":"field", "do":"idle"}, 1.6)
		town.send("daphne", {"at":Vector2(8.5,-4.6), "face":BELL, "near":"field", "do":"listen"}, 1.4)
		_answering = false
		if _witness_ready: _witness())
	goal("witness", ground(11.4, -4.7))
	spot("witness", ground(11.4, -4.7), "Stand witness", _witness, 2.0)

func _witness() -> void:
	drop("witness")
	if _answering:
		game.sound.cue("interact")
		_witness_ready = true
		return
	game.play_night("oath", func() -> void: game.close_night())

func _gather() -> void:
	for ring: Dictionary in CROWD:
		for who: String in ring: town.place(who, {"at":ring[who][0], "face":BELL, "near":"field", "do":ring[who][1], "light":who == "nikos"})
	for who in ["leandros", "kyra"]: town.person(who).plan.face = Vector2(12.6, -2.0)
	town.place("thessa", {"at":Vector2(12.1,-5.5), "face":Vector2(14.2,-3.4), "near":"field", "do":"idle"})
	town.place("daphne", {"at":Vector2(8.5,-4.6), "face":BELL, "near":"field", "do":"listen"})
	town.place("lia", {"at":Vector2(11.2,-6.3), "face":BELL, "near":"field", "do":"idle"})
	hero.position = ground(11.2, -4.3)
	hero.visual.rotation.y = atan2(-(BELL.x - 11.2), -(BELL.y + 4.3))

func _hold_the_sea() -> void:
	wall.visible = true
	world.aftermath.hold(1.45)
	wall.rise = 1.45
	town.remember({"thessa":{"at":Vector2(-.15,27.7), "face":Vector2(-.15,60), "near":"pier_end", "do":"hold"}})
	node("thessa").set_tide(.9)
	hero.position = ground(3.0, 12.0)

func _after_dark() -> void:
	wall.visible = false
	world.aftermath.hold(0.0)
	world.mood.set_mood("night", 0.0)
	town.remember({
		"leandros":{"at":Vector2(13.7,-7.6), "face":Vector2(14,-9.4), "near":"field", "do":"tend"},
		"kyra":{"at":Vector2(15.2,-6.4), "face":Vector2(13.9,-7.6), "near":"field", "do":"staff_idle"}})
