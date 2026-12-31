extends RefCounted
## The five moments the story turns on, each a short cut of authored shots.
## A scene owns camera and bodies for a few seconds, can always be skipped, and
## leaves exactly the same world behind whether it was watched or not.
const Island = preload("res://content/island.gd")
const Topography = preload("res://content/topography.gd")
const Effects = preload("res://scripts/fx.gd")
const Haptics = preload("res://scripts/haptics.gd")
const WALK := 1.7

var game: Node3D
var id := ""
var length := 0.0
var elapsed := 0.0
var still := false
var finished := true
## When an ending has cut to the morning after, and people may stand in it.
var morning := 0.0
## [start, eye from, eye to, look from, look to, lens from, lens to]
var _shots: Array = []
## [seconds, what happens]
var _cues: Array = []
## [from, until, what changes with 0..1]
var _ramps: Array = []
var _follow := Callable()
var _settle := Callable()
var _next_cue := 0
## A reflector held beside the lens, as any film crew would.
var _fill: OmniLight3D

func play(which: String, director: Node3D, quiet: bool) -> void:
	game = director
	id = which
	still = quiet
	elapsed = 0.0
	finished = false
	_next_cue = 0
	_shots = []
	_cues = []
	_ramps = []
	_follow = Callable()
	_settle = Callable()
	game.hero.visual.set_camera_visibility(1.0)
	_fill = OmniLight3D.new()
	_fill.light_color = Color("ffe6cc")
	_fill.light_energy = .85
	_fill.omni_range = 7.0
	_fill.omni_attenuation = .8
	_fill.light_specular = .3
	game.add_child(_fill)
	match which:
		"arrival": _arrival()
		"awakening": _awakening()
		"unbound": _unbound()
		"spared": _spared()
		"severed": _severed()
		"night":
			game.night.hush()
			game.night.compose(game.night_part, self)
	_cues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	update(0.0)

func update(delta: float) -> void:
	if finished: return
	if id == "night": delta = game.night.scene_step(elapsed, delta)
	elapsed += delta
	while _next_cue < _cues.size() and _cues[_next_cue][0] <= elapsed:
		(_cues[_next_cue][1] as Callable).call()
		_next_cue += 1
	for ramp: Array in _ramps:
		if elapsed >= ramp[0] and elapsed - delta <= ramp[1]: (ramp[2] as Callable).call(clampf((elapsed - ramp[0]) / (ramp[1] - ramp[0]), 0.0, 1.0))
	if _follow.is_valid(): _follow.call(delta)
	_frame()
	if elapsed >= length: _end()

func skip() -> void:
	if not finished: _end()

func _end() -> void:
	finished = true
	if id == "night": game.night.hush()
	if is_instance_valid(_fill): _fill.queue_free()
	var settle := _settle
	release()
	if settle.is_valid(): settle.call()

## Shots and cues are closures over this scene; letting go of them frees it.
func release() -> void:
	_shots = []
	_cues = []
	_ramps = []
	_follow = Callable()
	_settle = Callable()

func _frame() -> void:
	if _shots.is_empty(): return
	var i := 0
	while i < _shots.size() - 1 and _shots[i + 1][0] <= elapsed: i += 1
	var shot: Array = _shots[i]
	var until: float = _shots[i + 1][0] if i < _shots.size() - 1 else length
	# Slow in, never slow out: the cut itself carries the energy forward.
	var t := .55 if still else clampf((elapsed - shot[0]) / maxf(until - shot[0], .01), 0.0, 1.0)
	t = lerpf(t, sin(t * PI * .5), .6)
	var eye := _at(shot[1]).lerp(_at(shot[2]), t)
	var look := _at(shot[3]).lerp(_at(shot[4]), t)
	game.camera.global_position = eye
	_fill.global_position = eye + (look - eye).normalized() * 1.2 + Vector3.UP * .7
	game.camera.look_at(look)
	game.camera.fov = lerpf(shot[5], shot[6], t)

## A shot may name a place, or a function that keeps up with somebody walking.
func _at(point: Variant) -> Vector3: return (point as Callable).call() if point is Callable else point

func _shot(at: float, eye: Variant, eye_to: Variant, look: Variant, look_to: Variant, lens: float, lens_to := 0.0) -> void:
	_shots.append([at, eye, eye_to, look, look_to, lens, lens_to if lens_to > 0.0 else lens])

func _cue(at: float, what: Callable) -> void: _cues.append([at, what])
func _ramp(from: float, until: float, what: Callable) -> void: _ramps.append([from, until, what])

func _ground(x: float, z: float) -> Vector3: return Vector3(x, Topography.surface(x, z), z)

# --------------------------------------------------------------- the arrival
func _arrival() -> void:
	length = 10.2
	var hero: CharacterBody3D = game.hero
	var deck := -.035
	hero.position = Vector3(0, deck, 28.1)
	hero.visual.rotation.y = 0.0
	hero.visual.set_weapon_visible(false)
	_follow = func(delta: float) -> void:
		var walking := elapsed > 2.4 and hero.position.z > Island.ARRIVAL.z
		if walking: hero.position.z = maxf(Island.ARRIVAL.z, hero.position.z - WALK * delta)
		hero.position.y = maxf(deck if hero.position.z > 21.9 else -10.0, Topography.surface(0, hero.position.z)) + .02
		hero.stage_speed = WALK if walking else 0.0
	var near := func(offset: Vector3) -> Callable: return func() -> Vector3: return Vector3(offset.x, offset.y, hero.position.z + offset.z)
	_shot(0.0, Vector3(25, .9, 50), Vector3(21, 1.5, 47), Vector3(-1, 5.2, 0), Vector3(-1, 5.6, 0), 46)
	_shot(3.3, near.call(Vector3(-1.35, .92, -3.1)), near.call(Vector3(-1.15, 1.16, -2.7)), near.call(Vector3(.25, 1.30, 0)), near.call(Vector3(.20, 1.42, 0)), 40)
	_shot(6.3, near.call(Vector3(1.25, 1.85, 2.9)), near.call(Vector3(1.0, 3.7, 5.2)), Vector3(-1.0, 1.9, 0), Vector3(-1.2, 3.3, -8), 54, 52)
	# The camera has come down beside the moored ship.
	_cue(3.4, func() -> void: game.sound.emit_at("hull", Vector3(5.6, .4, 30.0)))
	_cue(6.8, func() -> void: game.ui.chapter_card("Saltbound", "The Ninth Tide"))
	_settle = func() -> void:
		hero.stage_speed = 0.0
		hero.position = game._surface_position(Island.ARRIVAL)
		hero.visual.set_weapon_visible(true)

# ------------------------------------------------------------- the awakening
func _awakening() -> void:
	length = 9.4
	var boss: CharacterBody3D = game.boss
	var at := boss.global_position
	var hero: CharacterBody3D = game.hero
	hero.visual.rotation.y = 0.0
	_shot(0.0, hero.global_position + Vector3(1.15, 1.75, 3.9), hero.global_position + Vector3(1.0, 1.70, 3.3), at + Vector3(0, 1.7, 0), at + Vector3(0, 1.8, 0), 46)
	_shot(2.6, at + Vector3(1.75, 1.45, 4.1), at + Vector3(1.35, 1.55, 3.5), at + Vector3(0, 2.35, .4), at + Vector3(0, 2.75, .3), 40)
	_shot(4.7, at + Vector3(6.6, 1.5, 4.6), at + Vector3(6.0, 2.1, 5.2), at + Vector3(-.9, 2.5, -.6), at + Vector3(-.6, 2.9, -.4), 50)
	_shot(6.3, at + Vector3(-1.5, .60, 7.6), at + Vector3(-1.1, .85, 9.0), at + Vector3(0, 3.0, 0), at + Vector3(0, 3.2, 0), 56)
	_cue(3.0, func() -> void: game.sound.emit_at("guardian_windup", at + Vector3.UP * 2.4, 1.7))
	_cue(2.6, func() -> void:
		boss.perform("awaken", 5.6)
		game.world.mood.set_mood("storm", 4.2))
	_ramp(2.6, 6.6, func(t: float) -> void:
		if is_instance_valid(game.world.tethers): game.world.tethers.set_strain(sin(t * PI)))
	_ramp(3.4, 5.2, func(t: float) -> void: boss.regalia.set_flash(sin(t * PI) * .8))
	_cue(6.75, func() -> void:
		game.sound.emit_at("guardian_slam", at)
		Effects.gift(game, at, 0, 7.5)
		Effects.burst(game, at + Vector3.UP * 2.6, Color("8ff0e0"), 30)
		_flash(1.0)
		Haptics.play("awaken"))
	_cue(6.95, func() -> void: game.ui.chapter_card("III · The last promise", "Thessa, the Tidebound"))
	_settle = func() -> void:
		game.world.mood.set_mood("storm", 0.0)
		boss.regalia.set_flash(0.0)
		if is_instance_valid(game.world.tethers): game.world.tethers.set_strain(.12)
		boss.wake()

# ------------------------------------------------------- the binding breaks
func _unbound() -> void:
	length = 5.6
	var boss: CharacterBody3D = game.boss
	var at := boss.global_position
	var front: Vector3 = (game.hero.global_position - at) * Vector3(1, 0, 1)
	front = front.normalized() if front.length() > .5 else Vector3.BACK
	boss.visual.rotation.y = atan2(-front.x, -front.z)
	var side := front.cross(Vector3.UP)
	_shot(0.0, _clear(at, front * 4.4 + side * 3.0 + Vector3.UP * 1.7), _clear(at, front * 3.9 + side * 2.4 + Vector3.UP * 1.9), at + Vector3.UP * 2.5, at + Vector3.UP * 2.9, 46)
	_shot(1.9, _clear(at, front * 7.6 - side * 1.3 + Vector3.UP * .7), _clear(at, front * 8.8 - side * .9 + Vector3.UP * 1.0), at + Vector3.UP * 2.9, at + Vector3.UP * 3.1, 58)
	_cue(0.0, func() -> void: boss.perform("hurt", 1.8))
	for i in 3:
		_cue(.35 + i * .45, func() -> void:
			if is_instance_valid(game.world.tethers):
				game.sound.emit_at("snap", game.world.tethers.attachment(i))
				game.world.tethers.snap(i)
			Haptics.play("finisher"))
	_cue(1.7, func() -> void:
		game.sound.cue("phase")
		boss.perform("undertow", 3.6)
		game.world.mood.set_mood("unbound", 1.4))
	_cue(3.28, func() -> void:
		game.world.court_tide.rise(1.8)
		Effects.gift(game, at, 0, 5.4)
		Effects.burst(game, at + Vector3.UP * 1.2, Color("ffb066"), 34)
		_flash(1.0)
		Haptics.play("awaken")
		game.ui.chapter_card("Three chains broken", "One remains"))
	_ramp(0.0, 1.6, func(t: float) -> void: boss.regalia.set_flash((1.0 - t) * .35))
	_settle = func() -> void:
		boss.regalia.set_flash(0.0)
		if is_instance_valid(game.world.tethers): game.world.tethers.snap_all()
		game.world.mood.set_mood("unbound", 0.0)
		game.world.court_tide.rise(0.0)
		boss.staged = false

# --------------------------------------------------------------- the endings
func _meet() -> Vector3:
	var boss: CharacterBody3D = game.boss
	var at := _ground(Island.GUARDIAN.x, Island.GUARDIAN.z)
	boss.global_position = at
	boss.visual.rotation.y = PI
	boss.staged = true
	game.hero.position = _ground(at.x + .35, at.z + 3.5)
	game.hero.visual.rotation.y = 0.0
	if not is_instance_valid(game.world.tethers): game.world.bind_guardian(boss._body, true)
	return at

func _spared() -> void:
	length = 17.2
	morning = 14.2
	var boss: CharacterBody3D = game.boss
	var at := _meet()
	_shot(0.0, at + Vector3(5.3, 1.45, 1.7), at + Vector3(4.7, 1.55, 1.9), at + Vector3(.1, 1.65, 1.6), at + Vector3(.1, 1.75, 1.6), 44)
	_shot(3.5, at + Vector3(-1.9, 1.7, 6.6), at + Vector3(-1.5, 2.3, 7.4), at + Vector3(.2, 2.2, 0), at + Vector3(.1, 3.0, 0), 46)
	_shot(9.0, Vector3(17, 7.5, 38), Vector3(12.5, 9.0, 40), Vector3(-6, .4, 12), Vector3(-6.5, .6, 11), 52)
	_shot(14.2, Vector3(2.9, .82, 24.6), Vector3(2.3, .88, 22.8), Vector3(-5, 2.0, 8), Vector3(-5.4, 2.2, 7), 50)
	_cue(.7, func() -> void: game.hero.visual.motion.play("power", 0, 3.2))
	_cue(.8, func() -> void:
		if is_instance_valid(game.world.tethers): game.sound.emit_at("tighten", game.world.tethers.attachment()))
	_ramp(.8, 2.5, func(t: float) -> void:
		if is_instance_valid(game.world.tethers): game.world.tethers.set_strain(t))
	_cue(2.5, func() -> void:
		if is_instance_valid(game.world.tethers):
			game.sound.emit_at("release", game.world.tethers.attachment())
			game.world.tethers.snap_all(true)
		boss.set_weapon_visible(false)
		Effects.burst(game, at + Vector3(-.9, 2.4, .9), Color("ffd9a0"), 26)
		Haptics.play("parry"))
	_cue(2.9, func() -> void: boss.perform("unbound", 5.8))
	_cue(3.6, func() -> void: game.world.mood.set_mood("dawn", 5.0))
	_ramp(3.4, 6.4, func(t: float) -> void: boss.regalia.set_glow(Color("ff9a4a").lerp(Color("fff0d6"), t)))
	_cue(8.8, func() -> void: game.sound.emit_at("flood", Vector3(0, 0, 21.5)))
	_ramp(8.8, 15.6, func(t: float) -> void: game.world.aftermath.apply("flood", t))
	# The lighthouse answers, in time with its own three notes.
	_cue(10.2, func() -> void: game.sound.cue("win"))
	for i in 3: _ramp(10.2 + i * .8, 10.95 + i * .8, func(t: float) -> void: game.world.set_lighthouse_signal(.34 if still else sin(t * PI)))
	_settle = func() -> void: settle_ending(game, true)

func _severed() -> void:
	length = 17.0
	morning = 9.2
	var boss: CharacterBody3D = game.boss
	var at := _meet()
	_shot(0.0, at + Vector3(-5.3, 1.40, 1.8), at + Vector3(-4.6, 1.55, 2.0), at + Vector3(0, 1.65, 1.6), at + Vector3(0, 1.75, 1.6), 44)
	_shot(3.3, at + Vector3(2.7, 1.8, 5.2), at + Vector3(2.0, 2.2, 4.5), at + Vector3(0, 2.4, .2), at + Vector3(0, 2.9, .1), 42)
	_shot(9.2, Vector3(-25, 5.5, 55), Vector3(-20, 9.0, 57), Vector3(4, .5, 24), Vector3(5, -.2, 26), 52)
	_shot(14.0, Vector3(6.5, .55, 41), Vector3(8.2, .75, 42), Vector3(27, .2, 26), Vector3(25, .3, 25), 46)
	_cue(.6, func() -> void: game.hero.visual.motion.play("attack", 2, 2.2))
	_ramp(.2, 1.2, func(t: float) -> void:
		if is_instance_valid(game.world.tethers): game.world.tethers.set_strain(t))
	_cue(1.22, func() -> void:
		if is_instance_valid(game.world.tethers):
			game.sound.emit_at("sever", game.world.tethers.attachment())
			game.world.tethers.snap_all(true)
		Effects.impact_sparks(game, at + Vector3(.3, 1.4, 2.2), Color("ffd9a0"), 1.6)
		_flash(.6)
		Haptics.play("finisher"))
	_cue(2.4, func() -> void: boss.perform("farewell", 6.0))
	_cue(3.2, func() -> void: game.world.mood.set_mood("dawn", 6.0))
	_ramp(3.0, 5.4, func(t: float) -> void: boss.regalia.set_glow(Color("ff9a4a").lerp(Color("bff6ea"), t)))
	_cue(6.0, func() -> void: game.sound.emit_at("dissolve_thessa", at + Vector3.UP * 2.0))
	_ramp(6.0, 9.0, func(t: float) -> void: boss.regalia.dissolve(t))
	for i in 7: _cue(6.0 + i * .42, func() -> void: Effects.burst(game, at + Vector3(sin(i * 2.4) * .8, 1.0 + i * .5, cos(i * 2.4) * .8), Color("d6fff4"), 14))
	_cue(9.0, func() -> void: game.sound.emit_at("reef", Vector3(-3, 0, 43)))
	_ramp(9.0, 14.6, func(t: float) -> void: game.world.aftermath.apply("reef", t))
	_settle = func() -> void: settle_ending(game, false)

## The morning after, however the player arrived at it: watched, skipped, loaded.
static func settle_ending(director: Node3D, was_spared: bool) -> void:
	director.world.mood.set_mood("dawn", 0.0)
	director.world.aftermath.apply("flood" if was_spared else "reef", 1.0)
	director.world.set_lighthouse_signal(0.0)
	director.world.unbind_guardian()
	director._clear_enemies()

## The view behind the closing words drifts almost imperceptibly.
static func hold_ending(camera: Camera3D, was_spared: bool, seconds: float, quiet: bool) -> void:
	var t := 0.0 if quiet else sin(minf(seconds * .02, PI * .5))
	if was_spared:
		camera.position = Vector3(2.3, .88, 22.8).lerp(Vector3(-.4, 1.25, 19.6), t)
		camera.look_at(Vector3(-5.4, 2.2, 7).lerp(Vector3(-7.4, 3.0, 5), t))
		camera.fov = 50.0
	else:
		camera.position = Vector3(8.2, .75, 42).lerp(Vector3(10.6, 1.6, 44), t)
		camera.look_at(Vector3(25, .3, 25).lerp(Vector3(20, .8, 22), t))
		camera.fov = 46.0

func _flash(strength: float) -> void: game.world.mood.flash(strength * (.25 if still else 1.0))

## Keep the lens on this side of any column between it and the subject.
func _clear(at: Vector3, offset: Vector3) -> Vector3:
	var from := at + Vector3.UP * 2.2
	var to := at + offset
	to.y = maxf(to.y, Topography.surface(to.x, to.z) + .45)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return to if hit.is_empty() else from.lerp(to, maxf(from.distance_to(hit.position) - .6, 1.5) / from.distance_to(to))
