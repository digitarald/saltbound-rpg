extends Node3D
## Keeps Nacre lived in. Everyone has work, walks the footpaths, notices the
## hero, runs from a fight, and follows the story from chapter to chapter.
## Who does what is content/villagers.gd; this file only makes them do it.
const Cast = preload("res://content/villagers.gd")
const Villager = preload("res://scripts/nacre/villager.gd")
const VillageAudio = preload("res://scripts/nacre/village_audio.gd")
const Acoustics = preload("res://scripts/nacre/acoustics.gd")
const Topography = preload("res://content/topography.gd")
const Kit = preload("res://scripts/nacre/kit.gd")
## Whoever sits is solid, and to the hero only: cameras and sightlines pass.
## Anyone on their feet steps aside instead, so nobody can block a lane.
const LAYER := 8
const SEATED := ["mend", "brood", "dangle"]
const ROOM := .82
## How close to the lens anyone may come. Portraits need a clear foreground.
var foreground := .95
const STRIDE := 1.45    # metres in one cycle of the walk
const BOUND := 4.05     # and of the run
const FLEE := 3.7
signal spoke(speaker: String, line: String)

class Person:
	var id := ""
	var node: Villager
	var body: AnimatableBody3D
	var plan: Dictionary = {}
	var stop := 0
	var rest := 0.0
	var path: PackedVector2Array = []
	var state := "post"      # post, walk, flee, cower
	var place := Vector2.ZERO
	var anchor := ""         # the footpath their spot belongs to
	var yaw := 0.0
	var fear := 0.0
	var chat := 0.0
	var line := 0
	var greeted := false
	var debt := 0.0
	var delay := 0.0
	var waited := 0.0
	var pace := 0.0          # overrides the plan while they are being sent

var act := ""
var people: Array[Person] = []
var world: Node3D
var _graph := AStar2D.new()
var _ids: Array = []
var _lamp: OmniLight3D
var _camp: Node3D
var _hull: Node3D
var _hush := 0.0
var _speaker: Person
var last_duration := 0.0
var _foley := VillageAudio.new()
## Things a person only says because of what the hero once told them.
var recalls := {}:
	set(value):
		# A greeting before the council mustn't skip a newly earned reply.
		for p in people:
			if value.get(p.id) != recalls.get(p.id): p.line = 0
		recalls = value
## How often the whole village has been put in its places.
var stagings := 0

func setup(place: Node3D) -> void:
	world = place
	name = "Villagers"
	_ids = Cast.NODES.keys()
	for i in _ids.size(): _graph.add_point(i, Cast.NODES[_ids[i]])
	for link: Array in Cast.LINKS: _graph.connect_points(_ids.find(link[0]), _ids.find(link[1]))
	for id: String in Cast.PEOPLE:
		var p := Person.new()
		p.id = id
		p.node = Villager.new()
		add_child(p.node)
		p.node.setup(id)
		p.body = AnimatableBody3D.new()
		p.body.sync_to_physics = false
		p.body.collision_layer = LAYER
		p.body.collision_mask = 0
		var shape := CapsuleShape3D.new()
		var tall := float(Cast.PEOPLE[id].scale)
		shape.radius = .29 * sqrt(tall)
		shape.height = 1.72 * tall
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = shape.height * .5
		p.body.add_child(collision)
		add_child(p.body)
		people.append(p)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffb867")
	_lamp.light_energy = .9
	_lamp.omni_range = 4.2
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 26.0
	_lamp.distance_fade_length = 8.0
	add_child(_lamp)
	_camp = Node3D.new()
	add_child(_camp)
	Kit.place(_camp, "kit/campkit", Kit.ground(-14.3, -32.0, .03, 1.9), [26.0])
	Kit.place(_camp, "kit/crates", Kit.ground(-13.0, -34.2, .03, .3), [26.0])
	Kit.place(_camp, "kit/jars", Kit.ground(-10.2, -34.0, .03, 1.2), [26.0])
	world.campfire(_camp, Acoustics.campfire())
	# Keel and ribs on the stones of the square, for the morning she is free.
	_hull = Kit.place(self, "kit/boat", Transform3D(Basis(Vector3.UP, 1.15) * Basis(Vector3.BACK, .05), Vector3(-3.1, Topography.surface(-3.1, 12.4) + .10, 12.4)), [30.0])
	stage("evening", true)

func _reset_street() -> void:
	recalls = {}
	_hush = 0.0
	_speaker = null
	last_duration = 0.0
	_foley.reset()

## Moves everyone to a chapter: on foot when the story simply went on, at once
## when time has passed or a saved game was opened.
func stage(next: String, at_once: bool) -> void:
	if next == act: return
	act = next
	stagings += 1
	_reset_street()
	_camp.visible = act in ["leaving", "hunt"]
	_hull.visible = act == "spared"
	for i in people.size():
		var p := people[i]
		p.plan = Cast.entry(act, p.id)
		p.stop = 0
		p.line = 0
		p.chat = 0.0
		p.fear = 0.0
		p.greeted = false
		p.rest = 0.0
		p.pace = 0.0
		if p.plan.is_empty():
			_leave(p)
		elif at_once or p.state == "away":
			_settle(p, i)
		else:
			p.delay = fmod(i * 1.7, 6.0)
			_walk_to_stop(p)

## Somebody this chapter has no place for.
func _leave(p: Person) -> void:
	p.state = "away"
	p.path = []
	p.node.visible = false
	p.body.collision_layer = 0
	p.body.position = Vector3(0, -40, 0)

func person(id: String) -> Person:
	for p in people:
		if p.id == id: return p
	return null

## A night that has already happened: only those who were there, where they were.
func remember(plans: Dictionary) -> void:
	act = "memory"
	_reset_street()
	_camp.visible = false
	_hull.visible = false
	for i in people.size():
		people[i].plan = {}
		_leave(people[i])
	for id: String in plans: place(id, plans[id])

func place(id: String, plan: Dictionary) -> void:
	var p := person(id)
	p.plan = plan
	p.stop = 0
	p.line = 0
	p.fear = 0.0
	p.chat = 0.0
	p.greeted = true
	_settle(p, people.find(p))

## Sends somebody along the footpaths to a new spot; `pace` over 2.4 is a run.
func send(id: String, plan: Dictionary, pace := 1.3) -> void:
	var p := person(id)
	p.plan = plan
	p.stop = 0
	p.pace = pace
	p.delay = 0.0
	_walk_to_stop(p)

func dismiss(id: String) -> void:
	person(id).plan = {}
	_leave(person(id))

## Turns to whoever is speaking to them, and stays turned.
func attend(id: String, where: Vector3) -> void:
	var p := person(id)
	p.yaw = _bearing(Vector2(where.x, where.z) - Vector2(p.node.position.x, p.node.position.z))
	p.greeted = true
	p.chat = 6.0

func clear() -> void:
	act = ""
	stage("evening", true)

func _settle(p: Person, i: int) -> void:
	var goal := _goal(p)
	p.path = []
	p.delay = 0.0
	p.place = goal.at
	p.yaw = _bearing(goal.face - goal.at)
	p.state = "post"
	p.anchor = goal.near
	p.rest = float(goal.get("rest", 0.0)) * fmod(i * .37 + .3, 1.0)
	p.node.play(goal.do, 0.0, i * 1.37)
	_stand(p, 0.0)
	p.node.advance(0.0)

func _goal(p: Person) -> Dictionary: return p.plan.round[p.stop] if p.plan.has("round") else p.plan

func _walk_to_stop(p: Person) -> void:
	var goal := _goal(p)
	# Frightened on the spot: they are already where they belong.
	if p.place.distance_to(goal.at) < .4:
		p.state = "post"
		return
	p.path = route(p.place, goal.near, goal.at, p.anchor)
	p.anchor = ""
	p.state = "walk"

## Along the footpaths from wherever somebody stands to a stop beside one.
func route(from: Vector2, near: String, to: Vector2, anchor := "") -> PackedVector2Array:
	var points := _graph.get_point_path(_ids.find(anchor) if anchor != "" else _graph.get_closest_point(from), _ids.find(near))
	# Whoever stands between two path stones need not walk back to the first.
	if anchor == "" and points.size() > 1 and from.distance_to(points[1]) < points[0].distance_to(points[1]) and _along(from, points[0], points[1]) < .4: points.remove_at(0)
	points.append(to)
	return points

func _along(p: Vector2, a: Vector2, b: Vector2) -> float: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
func _bearing(d: Vector2) -> float: return atan2(d.x, d.y)

## The nearest person who has something to say.
func near(where: Vector3, reach: float) -> Person:
	var best: Person = null
	for p in people:
		var d := p.node.position.distance_to(where)
		if p.state != "away" and d < reach and p.fear <= 0.0 and p.plan.has("lines"):
			reach = d
			best = p
	return best

func talk(p: Person) -> void:
	if act == "memory" or p.state == "away" or not p.plan.has("lines"): return
	var lines: Array = (recalls.get(p.id, []) as Array) + (p.plan.lines as Array)
	_say(p, lines[p.line % lines.size()], 6.0)
	p.line += 1
	p.greeted = true
	p.chat = maxf(5.0, last_duration)

func _say(p: Person, line: String, gap: float) -> void:
	var sound := get_tree().get_first_node_in_group("soundscape")
	var who := p.id.capitalize()
	last_duration = sound.remark(p.node, who, line) if sound != null else 0.0
	_speaker = p
	_hush = maxf(gap, last_duration + .45)
	spoke.emit(who, line)

func update(delta: float, hero: CharacterBody3D, camera: Camera3D, enemies: Array, live: bool, cinematic := false, caption_active := false) -> void:
	# Give a council reply or call from the ridge room to finish. Deliberately
	# talking to someone still works, and feet and tools keep their timing.
	_hush = maxf(.2 if caption_active else 0.0, _hush - delta)
	var here := hero.position
	_foley.begin(delta, camera.global_position if cinematic else here)
	var threats: Array[Vector3] = []
	if live:
		for e: Variant in enemies:
			if is_instance_valid(e) and not e.dead and not e.dormant and e.position.distance_to(here) < 13.0: threats.append(e.position)
	var swinging: bool = live and hero.attack_timer > 0.0
	var water: float = Topography.SEA_LEVEL + world.aftermath.level
	_lamp.visible = false
	for p in people:
		if p.state == "away": continue
		var away := p.node.position.distance_to(here) if hero.visible else INF
		_mind(p, delta, here, away, threats, swinging, live)
		_act(p, delta, here, away)
		_stand(p, delta)
		if p.plan.get("light", false) and p.state in ["post", "walk"]:
			_lamp.visible = true
			_lamp.position = p.node.position + Basis(Vector3.UP, p.yaw) * Vector3(-.30, 1.15, .45)
		# Nobody can read a breathing cycle across the island.
		var span := camera.global_position.distance_to(p.node.position + Vector3.UP) * camera.fov / 47.0
		p.debt += delta
		p.node.visible = span < 110.0
		p.node.set_level(0 if span < 7.5 else 1 if span < 24.0 else 2)
		if not p.node.visible or (span > 28.0 and p.debt < .05): continue
		_watch(p, p.debt, here + Vector3.UP * 1.62, away)
		p.node.wet_line = water if water > -1.0 else -99.0
		var close := camera.global_position - p.node.position
		p.node.visibility = smoothstep(foreground * .45, foreground, Vector2(close.x, close.z).length()) if close.y < 2.1 else 1.0
		p.node.visible = p.node.visibility > .01
		var before := p.node.clock
		p.node.advance(p.debt)
		if (live or cinematic) and p.delay <= 0.0:
			var startled := p.fear > 0.0 and (p != _speaker or _hush <= 0.0)
			_foley.consider(p.node, before, act, startled, p.plan.get("near") == "square")
		p.debt = 0.0
	if live or cinematic: _foley.play(get_tree().get_first_node_in_group("soundscape"))

func _mind(p: Person, delta: float, here: Vector3, away: float, threats: Array[Vector3], swinging: bool, live: bool) -> void:
	for threat in threats:
		if threat.distance_to(p.node.position) > 11.0: continue
		if p.fear <= 0.0 and p.state != "flee": _flee(p, Vector2(threat.x, threat.z))
		p.fear = 4.0
	if swinging and away < 3.0 and p.fear <= 0.0:
		p.fear = 2.4
		p.state = "cower"
		if _hush <= 0.0 and p.id not in ["lia", "thessa"]:
			# The three alarms are Markos, Petra and the young deckhand.
			# Lia and Thessa react with a wordless gasp.
			var shout := 2 if p.id == "yanni" else int(Cast.PEOPLE[p.id].body)
			_say(p, Cast.STARTLED[shout], 5.0)
	if p.fear > 0.0:
		p.fear -= delta
		if p.fear <= 0.0: _walk_to_stop(p)
	p.chat = maxf(0.0, p.chat - delta)
	if live and p.fear <= 0.0 and not p.greeted and away < 2.7 and _hush <= 0.0 and p.plan.has("lines"): talk(p)

## To the doorway that puts the most distance between them and the trouble.
func _flee(p: Person, threat: Vector2) -> void:
	var best := ""
	var score := -INF
	for id: String in Cast.COVER:
		var at: Vector2 = Cast.NODES[id]
		var worth := minf(at.distance_to(threat), 16.0) - at.distance_to(p.place) * .8
		if worth > score:
			score = worth
			best = id
	p.state = "cower"
	if act != "evening" or p.place.distance_to(Cast.NODES[best]) < 1.5: return
	p.path = route(p.place, best, Cast.NODES[best] + Vector2(fmod(p.place.x, .8), fmod(p.place.y, .6)), p.anchor)
	p.anchor = ""
	p.state = "flee"

func _act(p: Person, delta: float, here: Vector3, away: float) -> void:
	var goal := _goal(p)
	var seated: bool = p.state == "post" and goal.do in SEATED
	p.body.collision_layer = LAYER if seated else 0
	var beside := p.place - Vector2(here.x, here.z)
	if not seated and away < ROOM + .6 and beside.length() < ROOM:
		# Give way sideways: straight back would only keep both of them walking.
		var out := (beside.normalized() if beside.length() > .02 else Vector2.RIGHT).rotated(.6)
		p.place += out * (ROOM - beside.length()) * minf(1.0, delta * 9.0)
	match p.state:
		"cower": p.node.play("cower", .18)
		"walk", "flee":
			if p.delay > 0.0:
				p.delay -= delta
				return
			var fleeing := p.state == "flee"
			var pace := FLEE if fleeing else p.pace if p.pace > 0.0 else float(p.plan.get("pace", 1.3))
			var running := fleeing or pace > 2.4
			var tall := p.node.scale.x
			var ahead := Vector2(here.x, here.z) - p.place
			var heading := Vector2(sin(p.yaw), cos(p.yaw))
			# Manners: wait for the hero to pass instead of walking into them.
			p.waited = p.waited + delta if away < 1.7 else 0.0
			if not running and (p.chat > 0.0 or (away < 1.35 and p.waited < 1.6 and ahead.dot(heading) > -.1)):
				p.node.play(goal.do if p.plan.has("round") else "idle", .25)
				p.node.speed = 1.0
				if p.chat > 0.0: p.yaw = lerp_angle(p.yaw, _bearing(ahead), 1.0 - exp(-delta * 5.0))
				return
			var last := p.path.size() == 1
			var to := p.path[0] - p.place
			# Near enough counts when the hero is standing on the spot itself.
			if to.length() < (1.15 if away < 1.5 and p.waited > 1.6 else .12 if last else .5):
				p.path.remove_at(0)
				if last:
					p.state = "cower" if fleeing else "post"
					p.rest = float(goal.get("rest", 0.0))
					if not fleeing: p.anchor = goal.near
				return
			var turn := _bearing(to)
			p.yaw = lerp_angle(p.yaw, turn, 1.0 - exp(-delta * 7.0))
			p.place += to.normalized() * minf(pace * delta, to.length()) * clampf(1.2 - absf(angle_difference(p.yaw, turn)), .25, 1.0)
			p.node.play("run" if running else p.plan.get("walk", "walk"), .25)
			p.node.speed = pace / (tall * (BOUND / .9333 if running else STRIDE / 1.3333))
		"post":
			p.node.speed = 1.0
			var greeting := p.plan.has("greet") and away < 8.0 and away > 2.2
			p.node.play(p.plan.greet if greeting else goal.do, .35)
			if away > ROOM + .25: p.place = p.place.lerp(goal.at, 1.0 - exp(-delta * 2.5))
			var free: bool = goal.do in ["idle", "listen", "talk", "grieve", "wave"] or str(goal.do).ends_with("_idle")
			var turned: Vector2 = Vector2(here.x, here.z) if free and (p.chat > 0.0 or (greeting and away < 5.0)) else goal.face
			p.yaw = lerp_angle(p.yaw, _bearing(turned - p.place), 1.0 - exp(-delta * 4.0))
			if p.plan.has("round") and p.chat <= 0.0:
				p.rest -= delta
				if p.rest <= 0.0:
					p.stop = (p.stop + 1) % p.plan.round.size()
					_walk_to_stop(p)

func _stand(p: Person, _delta: float) -> void:
	var y := Topography.surface(p.place.x, p.place.y)
	if absf(p.place.x) < 2.3 and p.place.y > 21.8 and p.place.y < 34.0: y = maxf(y, world.PIER_Y)
	p.node.position = Vector3(p.place.x, y + float(p.plan.get("lift", 0.0)), p.place.y)
	p.node.rotation.y = p.yaw
	p.body.position = p.node.position

## Eyes follow whoever comes close, as far as a neck allows.
func _watch(p: Person, delta: float, eyes: Vector3, away: float) -> void:
	var want := Vector2.ZERO
	if away < 6.5 and p.state != "cower":
		var from := p.node.position + Vector3.UP * 1.6 * p.node.scale.y
		var to := eyes - from
		var side := angle_difference(p.yaw, atan2(to.x, to.z))
		var shy := .45 if p.node.clip in ["mend", "sweep", "tend", "haul"] and p.chat <= 0.0 else .9
		if absf(side) < 1.7: want = Vector2(clampf(side, -1.05, 1.05), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -.5, .4)) * shy
	want.y -= float(p.plan.get("chin", 0.0))
	p.node.look = p.node.look.lerp(want, 1.0 - exp(-delta * 4.5))
