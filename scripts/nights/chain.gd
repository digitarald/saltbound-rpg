extends "res://scripts/nights/night.gd"
## The ninth night. Everything here has already happened, and the player is
## asked to try to stop it anyway.
const Tethers = preload("res://scripts/nacre/tethers.gd")
const HER := Vector2(0, -45)
const CRAWL := 5.0     # seconds a chain needs to cross the court
const GRIP := 2.1      # and how long bare hands can stop one
var tethers: Node3D
var floor_y := 0.0
var link := -1         # the chain now closing
var way := 0.0
var gripped := -1.0
var slipped := false
var _lamp: OmniLight3D

func _stage() -> void:
	world.mood.set_mood("night", 0.0)
	world.aftermath.hold(0.0)
	floor_y = Topography.surface(0, -45)
	town.remember({
		"nikos":{"at":Vector2(-2.0,-20.6), "face":Vector2(-3.4,-26), "near":"stairhead", "do":"lantern_idle", "light":true},
		"leandros":{"at":Vector2(-1.2,-19.4), "face":Vector2(-3.4,-26), "near":"stairhead", "do":"idle"},
		"kyra":{"at":Vector2(-2.5,-18.9), "face":Vector2(-3.4,-26), "near":"stairhead", "do":"staff_idle"},
		"orestis":{"at":Vector2(-1.7,-17.7), "face":Vector2(-3.4,-26), "near":"stairhead", "do":"idle"},
		"thessa":{"at":HER, "face":Vector2(0,-38), "near":"court", "do":"idle"}})
	node("thessa").set_tide(.2)
	# She packed light: a blanket, a basket and the last of the cake.
	keep(Kit.place(world, "kit/campkit", Kit.ground(1.7, -45.9, .03, 2.6, .8), [30.0]))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("9fe8e0")
	_lamp.light_energy = 1.4
	_lamp.omni_range = 7.0
	_lamp.position = Vector3(1.2, floor_y + 2.7, -42.6)
	keep(_lamp)
	hero.position = ground(-5.6, -20.0)
	hero.visual.rotation.y = -PI * .5

func compose(which: String, scene: RefCounted) -> void:
	var at := ground(HER.x, HER.y)
	if which == "open":
		scene.length = 7.0
		scene._shot(0.0, ground(-3.6, -15.0) + Vector3.UP * 1.2, ground(-3.4, -15.9) + Vector3.UP * 1.45, ground(-2, -19.6) + Vector3.UP * 1.3, ground(-2, -20.6) + Vector3.UP * 1.6, 46)
		scene._cue(.5, func() -> void: game.ui.chapter_card(text.kicker, text.title))
		scene._cue(2.6, func() -> void: say("open"))
		scene._settle = func() -> void: _march()
	else:
		scene.length = 15.0
		scene._cue(0.0, func() -> void:
			hero.position = ground(4.6, -40.6)
			_bind())
		scene._shot(0.0, at + Vector3(4.4, 1.5, 7.4), at + Vector3(3.7, 1.5, 6.6), at + Vector3(-.6, 1.3, 1.8), at + Vector3(-.5, 1.2, 1.4), 44)
		scene._shot(5.6, at + Vector3(.75, 1.05, 2.5), at + Vector3(.45, 1.12, 1.65), at + Vector3(0, 1.14, .1), at + Vector3(0, 1.18, .1), 36, 30)
		scene._cue(.5, func() -> void: say("stone_0"))
		scene._cue(3.4, func() -> void: game.sound.emit_at("marble", at + Vector3.UP * .8))
		scene._ramp(3.4, 12.6, func(t: float) -> void: node("thessa").set_stone(at.y - .1 + 1.62 * smoothstep(0.0, 1.0, t)))
		scene._cue(7.0, func() -> void:
			town.person("thessa").node.play("strain", .9)
			say("stone_1"))
		scene._ramp(6.0, 9.0, func(t: float) -> void: node("thessa").look = Vector2(-.18, -.10) * t)
		scene._ramp(12.0, 12.9, func(t: float) -> void: node("thessa").set_tide(.8 * (1.0 - t)))
		scene._cue(12.7, func() -> void: Haptics.play("finisher"))
		scene._settle = func() -> void: hush()

## Up the steps in single file, the way people carry something shameful.
func _march() -> void:
	hush()
	var places := {"nikos":[Vector2(2.6,-39.8),"lantern_idle","lantern_walk"], "leandros":[Vector2(.7,-40.6),"idle","walk"], "kyra":[Vector2(-1.0,-40.2),"staff_idle","staff_walk"], "orestis":[Vector2(-2.6,-40.9),"idle","walk"]}
	for who: String in places: town.send(who, {"at":places[who][0], "face":HER, "near":"court", "do":places[who][1], "walk":places[who][2], "light":who == "nikos"}, 1.55)

func start() -> void:
	goal("walk", func() -> Vector3: return ground(HER.x, HER.y) if hero.position.z < -36.5 else stand("kyra"))
	for i in 4: say("walk_%d" % i)
	spot("party", ground(HER.x, HER.y), "Say goodbye", _party, 3.0)

func _party() -> void:
	drop("party")
	hush()
	goal("party", ground(HER.x, HER.y))
	node("thessa").play("beckon", .3)
	_march()
	# Nobody makes the player wait for four slow walkers.
	for who in ["nikos", "leandros", "kyra", "orestis"]:
		if stand(who).z > -36.0: _hurry(who)
	say("party_0", func() -> void: node("thessa").play("laugh", .4))
	say("party_1", func() -> void: node("thessa").play("idle", .4))
	say("party_2")
	say("forgive")
	say("what", _begin)

func _hurry(who: String) -> void:
	var p: RefCounted = town.person(who)
	town.place(who, p.plan)

func _begin() -> void:
	goal("hold", func() -> Vector3: return _grip_point())
	tethers = keep(Tethers.bind_points(world, floor_y, _ends))
	_next()

func _ends(bone: String) -> Vector3:
	var her := node("thessa")
	return her.to_global({"lowerarm_l":Vector3(.52,1.17,-.12), "lowerarm_r":Vector3(-.52,1.15,-.12), "pelvis":Vector3(-.12,.92,-.14), "spine_02":Vector3(.10,1.22,-.16)}[bone])

func _grip_point() -> Vector3:
	if link < 0 or link > 3: return ground(HER.x, HER.y)
	var p: Vector3 = tethers.along(link, .62)
	return ground(p.x, p.z)

func _next() -> void:
	link += 1
	way = 0.0
	gripped = -1.0
	slipped = false
	spots.clear()
	if link > 3:
		after(1.2, func() -> void: game.close_night())
		return
	spot("grip", _grip_point(), "Hold the chain", _grab, 2.5)

func _grab() -> void:
	drop("grip")
	gripped = GRIP
	var p := _grip_point()
	hero.position = p + Vector3(0, 0, .55)
	hero.visual.rotation.y = 0.0
	hero.visual.motion.play("power", 0, GRIP)
	hero.recovery_timer = GRIP
	Haptics.play("windup", .8)

func _tick(delta: float) -> void:
	if tethers == null or link > 3 or slipped: return
	if gripped > 0.0:
		gripped -= delta
		tethers.set_strain(1.0)
		hero.velocity = Vector3.ZERO
		if fposmod(gripped, .3) < delta: Effects.impact_sparks(world, _grip_point() + Vector3.UP * 1.1, Color("ffb066"), .5)
		if gripped > 0.0:
			game.sound.follow(tethers, "link_hold", _grip_point() + Vector3.UP * 1.1, 1.0 - .22 * gripped / GRIP)
			return
		way = maxf(way, .8)
	way = minf(1.0, way + delta / CRAWL)
	tethers.set_strain(way * .6)
	var share := smoothstep(0.0, 1.0, way)
	tethers.reach(link, share)
	if way >= 1.0: _close_link()
	else: game.sound.follow(tethers, "link_drag", tethers.along(link, share), .62 + .38 * way)

func _close_link() -> void:
	slipped = true
	drop("grip")
	game.sound.unfollow(tethers)
	var at: Vector3 = tethers.along(link, 1.0)
	game.sound.emit_at("link_lock", at)
	Effects.burst(world, at, Color("ffb066"), 22)
	Haptics.play("finisher")
	node("thessa").play("bound" if link >= 2 else "strain", .25)
	var closed := link
	match closed:
		0: say("hold_0", _next)
		1:
			say("hold_1")
			say("hold_1b", _next)
		2:
			say("hold_2")
			say("hold_2b", _next)
		3:
			say("hold_3")
			say("hold_3b")
			say("hold_3c", _next)

func _bind() -> void:
	if tethers == null: tethers = keep(Tethers.bind_points(world, floor_y, _ends))
	for i in 4: tethers.reach(i, 1.0)
	tethers.set_strain(.5)
	town.place("thessa", {"at":HER, "face":Vector2(.35,-38), "near":"court", "do":"bound"})
	node("thessa").set_tide(.8)
