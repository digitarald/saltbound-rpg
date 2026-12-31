extends "res://scripts/nights/night.gd"
## The first night. The sea stands up around the harbor, and a stranger holds
## it there while somebody else does the running.
const Wall = preload("res://scripts/nights/sea_wall.gd")
const Undertow = preload("res://scripts/undertow.gd")
const PIER := Vector3(-.15, -.035, 27.7)
const LOW := 1.47      # the water she allows: ankle-deep on the quay
const HIGH := 1.86
const SAFE := 6.5      # north of here a surge has run out of breath
const WARNING := 1.7
const HOMES := {"irini":Vector2(-2.3,-.6), "dimos":Vector2(.5,-.9), "yanni":Vector2(-1.0,-2.0)}
var wall: MeshInstance3D
var saved := 0
var rescuing := ""
var next_surge := 9.0
var surges := 0
var _wave: Node3D
var _judged := true
var _swell := 0.0
var _tipped := false
var _praised := false
var _net: MeshInstance3D
var _running := false
var _run_warned := false

func _stage() -> void:
	world.mood.set_mood("flood", 0.0)
	world.aftermath.hold(LOW)
	wall = keep(Wall.new())
	town.remember({
		"thessa":{"at":Vector2(PIER.x, PIER.z), "face":Vector2(PIER.x, 60), "near":"pier_end", "do":"hold"},
		"irini":{"at":Vector2(6.7,19.4), "face":Vector2(0,22), "near":"baker_door", "do":"grieve"},
		"dimos":{"at":Vector2(-7.0,22.6), "face":Vector2(-2,20), "near":"nets", "do":"cower"},
		"yanni":{"at":Vector2(-3.4,20.5), "face":Vector2(4,18), "near":"quay_west", "do":"cower"},
		"lia":{"at":Vector2(1.05,25.9), "face":Vector2(-2,22), "near":"pier_end", "do":"cower"}})
	node("thessa").set_tide(.9)
	_net = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = .62
	dome.height = 1.05
	dome.is_hemisphere = false
	dome.radial_segments = 28
	dome.rings = 14
	_net.mesh = dome
	var cord := ShaderMaterial.new()
	cord.shader = load("res://assets/shaders/net.gdshader")
	_net.material_override = cord
	_net.position = Vector3(1.05, .30, 25.9)
	_net.scale = Vector3(1.15, 1.0, 1.0)
	keep(_net)
	# Thea's boat, tied to a ring halfway up a lighthouse. It made sense at the time.
	var boat := Kit.place(world, "kit/boat", Transform3D(Basis(Vector3.UP, .35) * Basis(Vector3.BACK, .16), Vector3(-19.2, 5.7, 17.4)), [40.0])
	keep(boat)
	boat.set_meta("float", [boat.position.y - LOW, .10, .9])
	hero.position = game._surface_position(Vector3(.5, 0, 15.4))
	hero.visual.rotation.y = PI

func compose(which: String, scene: RefCounted) -> void:
	if which == "open":
		scene.length = 9.2
		scene._shot(0.0, Vector3(-2.6, 3.6, 10.6), Vector3(-1.8, 4.6, 9.2), Vector3(.6, 3.6, 30), Vector3(.8, 4.2, 30), 58)
		scene._shot(4.2, Vector3(1.6, 1.15, 23.6), Vector3(1.1, 1.25, 24.3), Vector3(-.3, 1.9, 30), Vector3(-.3, 2.5, 30), 54)
		scene._cue(.7, func() -> void: game.ui.chapter_card(text.kicker, text.title))
		scene._cue(1.6, func() -> void: _thunder(.8))
		cue_line(scene, 4.5, "legs", 6.2)
		cue_line(scene, 6.2, "task")
	else:
		scene.length = 10.8
		var arch := ground(-1.5, 2.6)
		scene._shot(0.0, arch + Vector3(1.75, 1.15, -1.9), arch + Vector3(1.45, 1.2, -1.6), arch + Vector3(-.2, 1.05, 3), arch + Vector3(-.2, 1.10, 3), 46)
		scene._shot(6.0, Vector3(-2.6, 1.0, 22.6), Vector3(-2.2, 1.15, 23.4), PIER + Vector3(0, 1.5, 0), PIER + Vector3(0, 1.7, 0), 40)
		scene._cue(.2, func() -> void:
			town.place("lia", {"at":Vector2(-1.15,2.8), "face":Vector2(PIER.x,PIER.z), "near":"arch", "do":"idle"})
			town.place("thessa", {"at":Vector2(PIER.x,PIER.z), "face":Vector2(PIER.x,60), "near":"pier_end", "do":"hold"})
			hero.position = ground(-2.75, 3.3)
			hero.visual.rotation.y = PI)
		cue_line(scene, .6, "coming", 5.6)
		cue_line(scene, .7, "finished", 5.6)
		cue_line(scene, .8, "lot", 5.6)
		scene._cue(5.6, func() -> void: node("lia").play("wave", .3))
		scene._cue(6.6, func() -> void:
			town.place("thessa", {"at":Vector2(PIER.x,PIER.z), "face":Vector2(-1.15,2.8), "near":"pier_end", "do":"wave"}))
		cue_line(scene, 6.6, "wave")

func start() -> void:
	goal("help", _next_neighbor)
	say("gift")
	say("gift_reply")
	say("gift_last")
	for who: String in HOMES: spot(who, stand(who), "Send %s uphill" % who.capitalize(), _send.bind(who), 3.0)

func _next_neighbor() -> Vector3:
	var best := Vector3(0, 0, 18)
	var span := INF
	for who: String in HOMES:
		if town.person(who).plan.near == "north": continue
		var d := stand(who).distance_to(hero.position)
		if d < span:
			span = d
			best = stand(who)
	return best

func _send(who: String) -> void:
	drop(who)
	change_subject()
	saved += 1
	game.sound.cue("interact")
	town.send(who, {"at":HOMES[who], "face":Vector2(0, 22), "near":"north", "do":"listen"}, 3.5)
	say(who)
	say(who + "_go")
	if text.lines.has(who + "_last"): say(who + "_last")
	if saved == 1: say("ione")
	if saved < HOMES.size(): return
	say("lia_call", func() -> void:
		goal("lia", Vector3(1.05, 0, 25.9))
		spot("lia", Vector3(1.05, 0, 25.9), "Cut the net", _cut, 2.6))

func _cut() -> void:
	drop("lia")
	hush()
	next_surge = INF
	hero.visual.rotation.y = atan2(-(1.05 - hero.position.x), -(25.9 - hero.position.z))
	say("lia")
	say("knife")
	say("inside", func() -> void:
		game.sound.emit_at("net_cut", _net.global_position)
		hero.visual.motion.play("attack", 0, .6)
		Effects.impact_sparks(world, Vector3(1.05, .7, 25.9), Color("ffe0a0"), 1.2)
		var gone := world.create_tween()
		gone.tween_property(_net, "scale", Vector3(1.5, .06, 1.5), .5)
		gone.parallel().tween_property(_net, "position:y", .03, .5))
	if not named():
		say("name")
		say("name_lost")
	say("cut")
	say("go", _run)
	goal("lia", Vector3(1.05, 0, 25.9))

func _run() -> void:
	_running = true
	goal("run", ground(-.9, 3.0))
	node("thessa").play("falter", .25)
	_surge(4.6)

func _surge(pace := 7.6) -> void:
	_judged = false
	# The source belongs to the town, which survives leaving this memory.
	# The wave and its moving crest must leave with the night.
	_wave = keep(Undertow.release(node("thessa"), hero, {"reach":24.0, "speed":pace}, 0.0))
	# It knocks people over; it never kills anybody she is standing in front of.
	_wave.source = null
	game.sound.emit_at("surge", PIER)
	_thunder(.5)

func _thunder(strength: float) -> void: world.mood.flash(strength * (.25 if game.settings.get("reduced_motion", false) else 1.0))

func _tick(delta: float) -> void:
	next_surge -= delta if game.mode == "play" else 0.0
	var slipping: bool = _running or next_surge < WARNING or is_instance_valid(_wave)
	wall.strength = move_toward(wall.strength, .12 if _running else .45 if slipping else 1.0, delta * (.35 if _running else .8))
	_swell = move_toward(_swell, 1.0 if is_instance_valid(_wave) else 0.0, delta * .55)
	world.aftermath.hold(lerpf(LOW + minf(surges, 5) * .025, HIGH, _swell))
	wall.rise = world.aftermath.level
	if not _running and node("thessa").clip in ["hold", "falter"]: node("thessa").play("falter" if slipping and next_surge < 1.0 else "hold", .35)
	# A busy caption track must never swallow a dodge warning. The last
	# surge is timed to the end of Thessa's "Now run" line instead.
	var warn := next_surge < WARNING and next_surge + delta >= WARNING
	# Audio samples arrive in blocks and can cross the threshold between frames.
	var last_warn := _then == _run and not _run_warned and _quiet < WARNING
	if game.mode == "play" and (warn or last_warn):
		if last_warn: _run_warned = true
		game.sound.emit_at("surge_warn", PIER)
		if warn and not speaking(): say("surge_%d" % (surges % 4))
	if next_surge <= 0.0:
		next_surge = 10.5
		surges += 1
		_surge()
	_judge()
	if not _running: return
	follow("lia", 1.15)
	if hero.position.z < 4.4 and hero.position.x > -4.0 and hero.position.x < 2.4:
		_running = false
		game.close_night()

## The crest has passed the hero: over them, or with them.
func _judge() -> void:
	if _judged or not is_instance_valid(_wave) or not _wave.spent: return
	_judged = true
	if hero.dodge_invulnerability_timer > 0.0:
		if not _praised and not _running: say("dodged")
		_praised = true
	elif hero.position.z > SAFE:
		hero.velocity += Vector3(0, 0, -6.5)
		hero.recovery_timer = .45
		hero._visual_action("hit", 0)
		Effects.burst(world, hero.position + Vector3.UP, Color("bff6ea"), 26)
		Haptics.play("hurt", .7)
		if _tipped or _running: return
		_tipped = true
		say("hit")
		say("tip")
