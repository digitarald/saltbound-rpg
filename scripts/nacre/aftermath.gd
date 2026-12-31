extends Node3D
## What the last promise does to the harbor. Freed, Thessa stops holding the sea
## and it takes the low streets. Severed, her strength stands up as a reef.
const Topography = preload("res://content/topography.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
const CREST := 2.35      # the returning tide at its height, above the old sea
const STANDING := 1.60   # what remains by morning: ankle-deep over the quay
const REEF := 58
var world: Node3D
var kind := ""
var progress := 0.0
var level := 0.0
## [node, resting transform, how it meets the water]
var _belongings: Array = []
var _reef: Array[Dictionary] = []
var _clock := 0.0

func adopt(node: Node3D, fate: String) -> Node3D:
	_belongings.append([node, node.transform, fate])
	return node

func clear() -> void: apply("", 0.0)

## progress 0..1 plays the change; 1 is the morning after.
func apply(what: String, amount: float) -> void:
	kind = what
	progress = amount
	if kind == "reef" and _reef.is_empty(): _grow()
	_shape()

## A sea held at a height nobody chose: the first night. `level` follows at once.
var held := 0.0
func hold(rise: float) -> void:
	held = rise
	kind = "held" if rise != 0.0 else ""
	progress = 1.0
	_shape()

func _process(delta: float) -> void:
	_clock += delta
	if kind in ["flood", "held"]: _shape()

func _shape() -> void:
	level = 0.0
	if kind == "flood":
		# In fast, over the top, and slowly back to where it means to stay.
		level = CREST * smoothstep(0.0, .55, progress) - (CREST - STANDING) * smoothstep(.62, 1.0, progress)
	elif kind == "held": level = held
	RenderingServer.global_shader_parameter_set("sea_level", Topography.SEA_LEVEL + level)
	var surface := Topography.SEA_LEVEL + level
	for i in _belongings.size():
		var node: Node3D = _belongings[i][0]
		var home: Transform3D = _belongings[i][1]
		var reach := clampf((surface - home.origin.y) / .30, 0.0, 1.0) if kind in ["flood", "held"] else 0.0
		# The first night only sets things afloat; the last one breaks them.
		if kind == "held" and str(_belongings[i][2]) != "float": reach = 0.0
		var settled := smoothstep(0.0, 1.0, progress) * reach
		node.transform = home
		if reach <= 0.0: continue
		var turn := i * 2.399
		match str(_belongings[i][2]):
			"float":
				var drift := Vector3(sin(turn), 0, cos(turn)) * (1.1 + fmod(turn, 1.3)) * settled
				node.position = home.origin + drift
				node.position.y = maxf(home.origin.y, surface - .22 + sin(_clock * 1.1 + turn) * .035)
				node.basis = Basis(Vector3.UP, sin(turn) * 1.4 * settled + sin(_clock * .23 + turn) * .1) * Basis(Vector3(cos(turn), 0, sin(turn)), (.95 + sin(_clock * .8 + turn) * .06) * settled) * home.basis
			"lean":
				node.basis = Basis(Vector3(cos(turn), 0, sin(turn)), .085 * settled) * home.basis
				node.position.y = home.origin.y - .42 * settled
			"wreck":
				node.basis = Basis(Vector3(1, 0, .4).normalized(), .62 * settled) * home.basis
				node.position.y = home.origin.y - .30 * settled
	for bed in _reef:
		var node: MultiMeshInstance3D = bed.node
		node.visible = kind == "reef" and progress > 0.0
		if not node.visible: continue
		for i in bed.places.size():
			var place: Transform3D = bed.places[i]
			var t := smoothstep(0.0, 1.0, clampf(progress * 1.9 - float(bed.delays[i]) * .9, 0.0, 1.0))
			var grown := place
			grown.origin.y -= (1.0 - t) * 6.0
			grown.basis = place.basis * Basis.from_scale(Vector3(1, .35 + .65 * t, 1))
			node.multimesh.set_instance_transform(i, grown)

func _grow() -> void:
	var forge := Regalia.new()
	forge.glow = Color("8ff0da")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	var beds: Array = [[], []]
	var delays: Array = [[], []]
	var taken: Array[Vector2] = []
	for attempt in 6000:
		if taken.size() >= REEF: break
		# A crescent off the harbor mouth with one safe channel for the boats.
		var a := rng.randf_range(-.18, PI + .30)
		var radius := rng.randf_range(27.0, 45.0)
		var p := Vector2(cos(a) * radius * 1.06, 8.0 + sin(a) * radius)
		var bed := Topography.surface(p.x, p.y)
		if bed > -2.2 or bed < -5.8 or (absf(p.x - 3.0) < 6.5 and p.y > 16.0): continue
		var size := rng.randf_range(2.6, 4.6)
		if taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < size * .80): continue
		taken.append(p)
		var which := rng.randi() % 2
		# Tall enough to break the surface wherever it stands.
		var tall: float = (Topography.SEA_LEVEL + rng.randf_range(.5, 2.1) - bed) / [.75, .45][which]
		size = maxf(size, tall * .55)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, tall, size))
		beds[which].append(Transform3D(basis, Vector3(p.x, bed - .1, p.y)))
		delays[which].append(clampf(absf(a - PI * .5) / (PI * .6), 0.0, 1.0))
	for which in 2:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = load(Regalia.FOLDER + ["reef_a", "reef_b"][which] + ".res").duplicate()
		for s in batch.mesh.get_surface_count():
			batch.mesh.surface_set_material(s, forge.material((batch.mesh as ArrayMesh).surface_get_name(s)))
		batch.instance_count = beds[which].size()
		var node := MultiMeshInstance3D.new()
		node.name = "Reef%d" % which
		node.multimesh = batch
		node.custom_aabb = AABB(Vector3(-70, -14, -40), Vector3(140, 24, 120))
		node.set_meta("retained", forge.materials.duplicate())
		add_child(node)
		_reef.append({"node":node, "places":beds[which], "delays":delays[which]})
