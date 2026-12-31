extends "res://scripts/nights/night.gd"
## Not a memory: the harbor floor, tonight, with the sea standing to one side.
## Three moorings hold a stone under the sand. Every gift frees each of them,
## and no two gifts do it the same way.
const Wall = preload("res://scripts/nights/sea_wall.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
const Words = preload("res://content/low_road.gd")
const EBB := -3.25
const SHRINE := Vector2(0, 40.5)
const WRECK := Vector2(-13.5, 36.0)
const CREW := Vector2(13.5, 37.0)
const POSTS: Array[Vector2] = [Vector2(-3.4, 45.0), Vector2(0, 45.8), Vector2(3.4, 45.0)]
const BOAT := Vector2(-5.8, 37.6)
const HULL := Vector3(2.4, 1.9, 5.6)
const FOG := 7.0
const PATIENCE := 42.0
var wall: MeshInstance3D
var boat: Node3D
var stone: Node3D
var hull: Node3D
var hull_body: StaticBody3D
var crew: Array[Node3D] = []
var posts: Array[Node3D] = []
var true_post := 1
var loosed: Array[String] = []
var met := {}
var fog := 0.0
var patience := -1.0
var riding := false
var _chains := {}
var _rise := 1.0
var _mist: StandardMaterial3D

func _init() -> void: waking = true

func _words() -> Dictionary: return Words.TEXT

static func mist_material() -> StandardMaterial3D:
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_color = Color(.55, .75, .85, .22)
	mist.emission_enabled = true
	mist.emission = Color("6a7cc8")
	mist.emission_energy_multiplier = .25
	return mist

func _stage() -> void:
	world.aftermath.hold(EBB)
	wall = keep(Wall.new())
	wall.position.z = 12.0
	wall.scale.y = .72
	# The sea retreated. Leave the exposed floor quiet enough to hear
	# the hull and chains even with the camera against the water.
	wall.sound_gain = .34
	hero.position = ground(0.0, 24.6)
	hero.position.x = -5.4
	hero.position.y = ground(-5.4, 24.6).y
	hero.visual.rotation.y = PI
	hero.impact.connect(_on_impact)
	_mist = mist_material()
	_build_shrine()
	_build_wreck()
	_build_crew()
	_build_posts()
	# Nobody ever had to walk round the ship before.
	keep(world.solid_box(Vector3(5.6, -2.4, 33.5), Vector3(3.2, 4.4, 14.4), 0.0, "ShipHull"))
	boat = keep(Kit.place(world, "kit/boat", Transform3D(Basis(Vector3.UP, 2.5), ground(BOAT.x, BOAT.y) + Vector3.UP * .66), [40.0]))

func close() -> void:
	if hero.impact.is_connected(_on_impact): hero.impact.disconnect(_on_impact)
	for e in crew:
		if is_instance_valid(e):
			game.enemies.erase(e)
			e.queue_free()
	crew.clear()
	hero.wading = 0.0
	super()

func _put(piece: String, x: float, z: float, yaw := 0.0, scale := 1.0, sink := .1) -> Node3D:
	return keep(Kit.place(world, "kit/" + piece, Kit.ground(x, z, sink, yaw, scale), [34.0]))

func _build_shrine() -> void:
	for i in 6:
		var a := TAU * (i + .5) / 6.0
		var at := SHRINE + Vector2(sin(a), cos(a)) * 4.6
		_put(["column_c", "column_b", "column_c", "column_a", "column_c", "column_b"][i], at.x, at.y, i * 1.7, .8, .3)
		keep(world.solid_cylinder(ground(at.x, at.y) + Vector3.UP, .55, 3.0, "DrownedColumn"))
	_put("fallen", 10.6, 43.0, .9, .9, .25)
	_put("jars", -7.2, 42.6, .6)
	_put("pots", 8.4, 33.6, 1.2)
	_put("jars", -9.0, 31.6, 2.2)
	_put("crates", 16.2, 32.4, .8, 1.0, .35)
	stone = keep(Kit.place(world, "kit/tablet", Kit.ground(SHRINE.x, SHRINE.y, 0.0, 0.0, 1.25), [40.0]))
	# Black as the river it was sworn on; the words are what gives light.
	var night_stone := StandardMaterial3D.new()
	night_stone.albedo_color = Color("0b1014")
	night_stone.roughness = .28
	night_stone.metallic_specular = .7
	for part in stone.find_children("*", "GeometryInstance3D", true, false): (part as GeometryInstance3D).material_override = night_stone
	for row: Array in [["ΘΕΣΣΑ", 1.42, 60], ["IX · IX", 1.18, 40], ["PAID IN FULL", .94, 34], ["ΚΥΡΑ · ΛΕΑΝΔΡΟΣ", .74, 26]]:
		var words := Label3D.new()
		words.text = row[0]
		words.font = load("res://assets/fonts/ZillaSlab-Medium.ttf") if ResourceLoader.exists("res://assets/fonts/ZillaSlab-Medium.ttf") else null
		words.font_size = row[2]
		words.pixel_size = .0036
		words.modulate = Color("8ff5de")
		words.outline_modulate = Color(.05, .5, .47, .55)
		words.outline_size = 10
		words.position = Vector3(0, row[1], -.17)
		words.rotation.y = PI
		stone.add_child(words)
	stone.position.y -= 3.4
	stone.visible = false

func _build_wreck() -> void:
	hull = keep(Kit.place(world, "kit/boat", Transform3D(Basis(Vector3.UP, .5) * Basis(Vector3.BACK, 2.55), ground(WRECK.x, WRECK.y) + Vector3.UP * 1.15).scaled_local(Vector3(1.75, 1.6, 1.45)), [44.0]))
	hull_body = keep(world.solid_box(ground(WRECK.x, WRECK.y) + Vector3.UP * .9, HULL, .5, "Wreck"))
	_mooring("wreck", WRECK)

func _build_crew() -> void:
	_mooring("crew", CREW)
	for i in 3:
		var a := TAU * i / 3.0 + .5
		var at := CREW + Vector2(sin(a), cos(a)) * 2.5
		var e: Node3D = game._spawn_enemy("lancer" if i == 0 else "wraith", ground(at.x, at.y))
		e.dormant = true
		e.enabled = false
		e.visual.rotation.y = a
		crew.append(e)

func _build_posts() -> void:
	true_post = [1, 0, 2][clampi(int(game.profile.get("affinity", 0)), 0, 2)]
	for at in POSTS:
		posts.append(_put("stele", at.x, at.y, PI, .85, .2))
		keep(world.solid_cylinder(ground(at.x, at.y) + Vector3.UP * .8, .4, 1.8, "Post"))
	_chain("cross", POSTS[true_post])

## A ring in the sand and the chain that runs from it to the shrine.
func _mooring(which: String, at: Vector2) -> void:
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = .26
	shape.outer_radius = .38
	ring.mesh = shape
	ring.material_override = Kit.material("bronze")
	ring.rotation.x = 1.15
	ring.position = ground(at.x, at.y) + Vector3.UP * .28
	keep(ring)
	_chain(which, at)

func _chain(which: String, from: Vector2) -> void:
	var forge := Regalia.new()
	forge.glow = Color("49d6c8")
	var ring := TorusMesh.new()
	ring.inner_radius = .06
	ring.outer_radius = .125
	ring.rings = 12
	ring.ring_segments = 6
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = ring
	var span := from.distance_to(SHRINE) - .8
	batch.instance_count = int(span / .31)
	var way := (SHRINE - from).normalized()
	for i in batch.instance_count:
		var p := from + way * (.4 + i * .31)
		p += Vector2(-way.y, way.x) * sin(i * .31) * .16
		var turn := Basis(Vector3(way.x, 0, way.y), PI * .5 * (i % 2)) * Basis(Vector3.UP, atan2(way.x, way.y))
		batch.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(.75, 1, 1.45)), ground(p.x, p.y) + Vector3.UP * .10))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = forge.material("chain")
	node.set_meta("retained", forge.materials.duplicate())
	keep(node)
	_chains[which] = node

# ------------------------------------------------------------------ the scenes
func compose(which: String, scene: RefCounted) -> void:
	match which:
		"open":
			scene.length = 9.4
			wall.scale.y = .05
			world.aftermath.hold(0.0)
			var quay := ground(-6.0, 21.0)
			scene._shot(0.0, quay + Vector3(2.7, 1.7, -2.2), quay + Vector3(3.2, 2.3, -1.4), Vector3(-1, -.6, 33), Vector3(0, -1.6, 38), 58)
			scene._shot(5.0, Vector3(-9.5, -1.4, 30.0), Vector3(-7.5, -1.7, 31.5), Vector3(1.5, -2.2, 44), Vector3(1.0, -1.2, 46), 62)
			scene._cue(.3, func() -> void: game.ui.chapter_card(text.kicker, text.title))
			scene._cue(.6, func() -> void:
				game.sound.emit_at("drain", Vector3(0, 0, 32))
				Haptics.play("awaken"))
			cue_line(scene, 3.4, "open")
			scene._ramp(.6, 4.6, func(t: float) -> void:
				world.aftermath.hold(EBB * smoothstep(0.0, 1.0, t))
				wall.scale.y = lerpf(.05, .72, smoothstep(.15, 1.0, t)))
			scene._settle = func() -> void:
				world.aftermath.hold(EBB)
				wall.scale.y = .72
		"close":
			scene.length = 13.5
			patience = -1.0
			riding = true
			var home := ground(BOAT.x, BOAT.y)
			scene._shot(0.0, home + Vector3(3.4, 1.5, -4.2), home + Vector3(3.0, 2.0, -3.8), home + Vector3(0, 1.1, 0), home + Vector3(0, 1.6, 0), 52)
			scene._shot(3.6, Vector3(-11.5, .4, 27.5), Vector3(-10.5, 2.6, 26.5), home + Vector3(0, .8, 1), home + Vector3(0, 3.4, 0), 54)
			scene._shot(9.0, home + Vector3(-1.4, 5.0, 4.6), home + Vector3(-1.0, 4.9, 4.2), home + Vector3(.6, 3.7, -4), home + Vector3(.6, 3.9, -6), 50)
			cue_line(scene, .2, "late" if met.has("late") else "ride", 3.6)
			scene._cue(2.6, func() -> void: game.sound.emit_at("refill", home))
			scene._cue(3.8, func() -> void: Haptics.play("awaken"))
			cue_line(scene, 3.8, "ride_1", 7.6)
			cue_line(scene, 7.6, "ride_2")
			for i in 5: scene._cue(3.2 + i * .7, func() -> void: Effects.gift(world, ground(-10.0 + i * 5.0, 43.0 - i % 2), 0, 3.4))
			scene._ramp(0.0, 13.4, func(t: float) -> void: _fill(clampf((t * 13.4 - 2.6) / 6.2, 0.0, 1.0)))

## The harbor comes home, and the boat with it.
func _fill(t: float) -> void:
	world.aftermath.hold(EBB * (1.0 - smoothstep(0.0, 1.0, t)))
	wall.scale.y = lerpf(.72, .04, smoothstep(0.0, .8, t))
	wall.strength = 1.0 - smoothstep(0.0, .4, t)
	wall.visible = t < .97
	_ride()

func _ride() -> void:
	var sea: float = Topography.SEA_LEVEL + world.aftermath.level
	var bed := ground(BOAT.x, BOAT.y).y + .66
	var afloat := smoothstep(bed - .1, bed + .5, sea)
	boat.position.y = maxf(bed, sea + .14 + sin(clock * 1.7) * .05)
	boat.rotation.z = sin(clock * 1.9) * .07 * afloat
	boat.rotation.x = cos(clock * 1.4) * .05 * afloat
	hero.position = boat.position + Vector3.DOWN * .12
	hero.velocity = Vector3.ZERO
	hero.visual.rotation.y = .25

func start() -> void:
	goal("moorings", _next_mooring)
	for i in 4: say(["hello", "hello_1", "hello_2", "hello_3"][i])
	spot("wreck", ground(WRECK.x, WRECK.y), "Free the first mooring", func() -> void: _loose("wreck"), 1.7)
	spot("crew", ground(CREW.x, CREW.y), "Free the second mooring", _pull_crew, 1.9)
	for i in 3:
		spot("post_%d" % i, ground(POSTS[i].x, POSTS[i].y - .5), "Pull this one", func() -> void: _pull_post(i), 1.7)

func _place_of(which: String) -> Vector3:
	var at: Vector2 = {"wreck":WRECK, "crew":CREW, "cross":POSTS[1]}[which]
	return ground(at.x, at.y)

func _next_mooring() -> Vector3:
	var best := ground(SHRINE.x, SHRINE.y)
	var span := INF
	for which: String in ["wreck", "crew", "cross"]:
		if which in loosed: continue
		var d := _place_of(which).distance_to(hero.position)
		if d < span:
			span = d
			best = _place_of(which)
	return best

# ------------------------------------------------------------- the three gifts
func _on_impact(kind: String, _strength: float, _at: Vector3) -> void:
	if kind != "power" or over or patience >= 0.0: return
	var gift := clampi(int(hero.profile.get("affinity", 0)), 0, 2)
	for which: String in ["wreck", "crew", "cross"]:
		if which in loosed or _place_of(which).distance_to(hero.position) > 7.0: continue
		if met.get(which + "_done", false) and gift != 2: continue
		met[which] = true
		met[which + "_done"] = true
		change_subject()
		say(which + "_do")
		say(which + "_done")
		match which:
			"wreck": _gift_wreck(gift)
			"crew": _gift_crew(gift)
			"cross": _gift_cross(gift)
		return

func _gift_wreck(gift: int) -> void:
	game.sound.emit_at(["drag", "burn", "mist"][gift], hull.global_position)
	match gift:
		0:
			hull_body.collision_layer = 0
			var away := ((WRECK - Vector2(hero.position.x, hero.position.z)).normalized()) * 4.6
			var to := ground(WRECK.x + away.x, WRECK.y + away.y) + Vector3.UP * .5
			var shove := hull.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			shove.tween_property(hull, "position", to, 1.1)
			shove.tween_property(hull, "rotation:z", 1.9, 1.1)
		1:
			for i in 4: world._flame(Vector3(-.9 + i * .6, -.5 + (i % 2) * .5, -1.2 + i * .8), 1.7, Color("ffd48a"), Color("ff7a24"), 1.5, hull)
			after(2.6, func() -> void:
				for i in 4: Effects.burst(world, ground(WRECK.x, WRECK.y) + Vector3(0, .4 + i * .4, 0), Color("ff9a4c"), 20)
				hull.visible = false
				hull_body.collision_layer = 0)
		2:
			fog = FOG
			hull_body.collision_layer = 0
			_veil(hull, true)

func _gift_crew(gift: int) -> void:
	match gift:
		0:
			for e in crew:
				if not is_instance_valid(e) or not e.dormant: continue
				# Out through the wall, still snoring.
				e.set_meta("carried", true)
				Effects.gift(world, e.position, 0, 1.6)
				var trip := e.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				trip.tween_property(e, "position", ground(e.position.x + 2.0, 50.0) + Vector3.UP * 1.2, 2.6)
				trip.tween_callback(func() -> void: e.visible = false)
		1:
			_rouse()
			for e in crew:
				if is_instance_valid(e) and not e.dead: e.receive_hit(e.max_health * .55, hero.position, 1.4)
		2: fog = FOG

func _gift_cross(gift: int) -> void:
	match gift:
		0:
			for i in 7: after(i * .12, func() -> void:
				var p := Vector2(hero.position.x, hero.position.z).lerp(POSTS[true_post], i / 6.0)
				Effects.ring(world, ground(p.x, p.y) + Vector3.UP * .1, Color("7ff0ea"), 1.1))
			met.sure = true
		1:
			for i in 3:
				if i == true_post: continue
				drop("post_%d" % i)
				world._flame(Vector3(0, .3, 0), 2.2, Color("ffd48a"), Color("ff7a24"), 1.5, posts[i])
				after(1.4, func() -> void:
					Effects.burst(world, posts[i].position + Vector3.UP, Color("ff9a4c"), 26)
					posts[i].visible = false)
		2: met.agree = true

func _veil(piece: Node3D, on: bool) -> void:
	for part in piece.find_children("*", "GeometryInstance3D", true, false): (part as GeometryInstance3D).material_override = _mist if on else null

func _rouse() -> void:
	var woke := false
	for e in crew:
		if not is_instance_valid(e) or not e.dormant or e.has_meta("carried") or e.position.distance_to(_place_of("crew")) > 5.0: continue
		e.dormant = false
		e.enabled = game.mode == "play"
		woke = true
	if woke and not met.has("awake"):
		met.awake = true
		say("crew_awake")

func _pull_crew() -> void:
	# Quiet hands need cover, or nobody left to hear them.
	if fog <= 0.0: _rouse()
	if crew.any(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead and not e.dormant):
		game.ui.toast("Awake, armed and in your way\nDeal with the night shift first.")
		return
	_loose("crew")

func _pull_post(i: int) -> void:
	if met.has("agree"): true_post = i
	if i == true_post:
		for n in 3: drop("post_%d" % n)
		_loose("cross")
		return
	drop("post_%d" % i)
	posts[i].rotation.z = .5
	say("cross_wrong")
	var e: Node3D = game._spawn_enemy("cantor", ground(POSTS[i].x * 1.6, 41.6))
	crew.append(e)
	Effects.ring(world, e.position, Color("8debd8"), 2.4)

func _loose(which: String) -> void:
	if which in loosed: return
	loosed.append(which)
	drop(which)
	var at := posts[true_post].global_position if which == "cross" else _place_of(which)
	game.sound.emit_at("mooring", at + Vector3.UP * .3)
	Haptics.play("parry")
	(_chains[which] as Node3D).visible = false
	Effects.burst(world, _place_of(which) + Vector3.UP * .4, Color("7ff0ea"), 26)
	Effects.gift(world, ground(SHRINE.x, SHRINE.y), 0, 2.0 + loosed.size())
	# A quick pull can beat Psamathe to the punchline of her gift reply.
	if not met.has(which + "_done"): change_subject()
	say("loose_%d" % loosed.size())
	if loosed.size() < 3: return
	stone.visible = true
	_rise = 0.0
	goal("receipt", ground(SHRINE.x, SHRINE.y - 1.4))
	after(2.4, func() -> void:
		say("risen")
		spot("stone", ground(SHRINE.x, SHRINE.y), "Read the stone", _read, 2.8))

func _read() -> void:
	drop("stone")
	after_line(_receipt)

func _receipt() -> void:
	hush()
	goal("receipt", ground(SHRINE.x, SHRINE.y))
	hero.position = ground(SHRINE.x - 1.5, SHRINE.y - 1.5)
	hero.visual.rotation.y = PI
	var face := ground(SHRINE.x, SHRINE.y) + Vector3.UP * 1.3
	ask(text.question, face + Vector3(-.9, .35, -2.9), face + Vector3(.15, -.45, 0), 46)

func answer(_choice: String) -> void:
	portrait = []
	say("parent")
	say("hurry")
	say("hurry_1")
	_speak(0.0)
	patience = PATIENCE
	goal("boat", ground(BOAT.x, BOAT.y))
	spot("boat", ground(BOAT.x, BOAT.y), "Get in the boat", _board, 2.8)

## A sprint from the stone can beat the last words from home. Count boarding
## immediately, let the current line finish and drop any remaining prompts.
func _board() -> void:
	drop("boat")
	patience = -1.0
	after_line(game.close_night)

func _tick(delta: float) -> void:
	if game.mode != "play": return
	for which: String in ["wreck", "crew", "cross"]:
		if not met.has(which) and not which in loosed and not speaking() and _place_of(which).distance_to(hero.position) < 8.0:
			met[which] = true
			say(which)
	if fog > 0.0:
		fog -= delta
		if fog <= 0.0: _lift_fog()
	if hero.attack_timer > 0.0 and fog <= 0.0 and hero.position.distance_to(_place_of("crew")) < 4.0: _rouse()
	if _rise < 1.0:
		_rise = minf(1.0, _rise + delta * .42)
		stone.position.y = ground(SHRINE.x, SHRINE.y).y - 3.4 * (1.0 - smoothstep(0.0, 1.0, _rise))
	if patience < 0.0: return
	patience -= delta
	var gone := 1.0 - patience / PATIENCE
	world.aftermath.hold(EBB + .75 * gone)
	wall.position.z = lerpf(12.0, 9.5, gone)
	wall.strength = 1.0 - gone * .8
	hero.wading = clampf(Topography.SEA_LEVEL + world.aftermath.level - hero.position.y, 0.0, .5)
	if patience <= 0.0:
		met.late = true
		game.close_night()

func _lift_fog() -> void:
	if not hull_body.collision_layer and hull.visible and not "wreck" in loosed:
		# Nobody gets shut inside a boat.
		if Vector2(hero.position.x, hero.position.z).distance_to(WRECK) < 3.4:
			fog = .4
			return
		hull_body.collision_layer = 1
		say("wreck_shut")
	_veil(hull, false)

## Between the quay and the standing sea.
func within(p: Vector3) -> bool: return bounds(p) == p
func bounds(p: Vector3) -> Vector3:
	if p.z > 22.0 and p.z < 31.0: p.x = clampf(p.x, -15.0, 15.0)
	elif p.z >= 31.0: p.x = clampf(p.x, -20.0, 20.0)
	else: p.x = clampf(p.x, -20.0, 20.0)
	p.z = clampf(p.z, 14.0, 47.0 - absf(p.x) * .22)
	return p
