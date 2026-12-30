extends RefCounted
## Plants the island from the forged density fields: hero trees with collision,
## maquis, wildflower drifts, three-density grass and forests on far slopes.
const Topography = preload("res://content/topography.gd")
const Kit = preload("res://scripts/nacre/kit.gd")
const Island = preload("res://content/island.gd")
# Trees the player can walk up to: species, x, z, scale.
const TREES := [
	["olive_a", -7, -13, 1.12], ["olive_b", -15.5, -16.5, 1.25], ["olive_a", 12.5, -18, 1.05], ["olive_b", 7.8, .2, .95],
	["olive_a", -8.5, 23.2, 1.0], ["olive_b", 21, 12.6, 1.1], ["olive_a", -23, 1, 1.2], ["olive_b", 20.5, -13.5, 1.15], ["olive_a", -13, -9, 1.0],
	["cypress_a", -21, -8, 1.0], ["cypress_b", -23, -17, 1.15], ["cypress_a", -17, -25, 1.05], ["cypress_b", -13.6, -28.5, 1.1],
	["cypress_a", 22, -1.5, 1.05], ["cypress_b", 24, -10, 1.0], ["cypress_a", 20.4, -26.5, 1.1], ["cypress_b", 13.6, -31, 1.1],
	["pine_a", -14.6, 21.4, .95], ["pine_b", 17.6, 20, .92], ["pine_a", 10.5, -36.5, 1.0], ["pine_b", -12.5, -37.5, 1.05]
]
const FOOTPRINTS := [[-11, 16, 3.9, 3.6], [9, 15, 3.9, 4.0], [17, 8, 3.4, 3.7], [-18, 7, 3.3, 3.3], [-23, 15, 3.6, 3.6], [0, -45, 10.4, 10.6], [-11.7, 8.7, 2.7, 2.1], [0, 26, 2.8, 7.0]]
static var fields: Image

static func field(x: float, z: float) -> Color:
	if fields == null: fields = load("res://assets/nacre/fields.res")
	var i := int((x - Topography.ORIGIN.x) / Topography.CELL + .5)
	var j := int((z - Topography.ORIGIN.y) / Topography.CELL + .5)
	if i < 0 or j < 0 or i >= Topography.SIZE or j >= Topography.SIZE: return Color(0, 0, 0, 0)
	return fields.get_pixel(i, j)

static func clear_of_landmarks(p: Vector2, margin := 0.0) -> bool:
	for f in FOOTPRINTS:
		if absf(p.x - f[0]) < f[2] + margin and absf(p.y - f[1]) < f[3] + margin: return false
	for id in Island.POINTS:
		var at: Vector3 = Island.POINTS[id]
		if p.distance_to(Vector2(at.x, at.z)) < 1.3 + margin: return false
	return true

static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Flora"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 431905
	for t in TREES: _tree(root, t, rng)
	var batches: Array = []
	_grass(root, rng, batches)
	_maquis(root, rng)
	_forest(root, rng)
	return {"root": root, "batches": batches}

static func _tree(root: Node3D, t: Array, rng: RandomNumberGenerator) -> void:
	var at := Kit.ground(t[1], t[2], .06, rng.randf() * TAU, t[3])
	Kit.place(root, "flora/" + t[0], at, [20.0, 52.0])
	var body := StaticBody3D.new()
	body.name = "TreeTrunkObstacle"
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = .30 * t[3]
	shape.height = 2.8
	collision.shape = shape
	body.add_child(collision)
	body.position = at.origin + Vector3(0, 1.3, 0)
	root.add_child(body, true)

static func _grass(root: Node3D, rng: RandomNumberGenerator, batches: Array) -> void:
	const STEP := .27
	const CHUNK := 7.0
	var chunks: Dictionary = {}
	var x := -32.0
	while x < 32.0:
		var z := -59.0
		while z < 29.0:
			var px := x + rng.randf() * STEP
			var pz := z + rng.randf() * STEP
			z += STEP
			var f := field(px, pz)
			if rng.randf() > f.r * 1.15 or f.g > .45: continue
			var y := Topography.surface(px, pz)
			if y < Topography.SEA_LEVEL + 1.0: continue
			var p := Vector2(px, pz)
			if not clear_of_landmarks(p): continue
			var height := (.20 + .34 * f.r) * rng.randf_range(.65, 1.2)
			var up := Topography.normal_at(px, pz)
			var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
			basis = basis * Basis.from_scale(Vector3(rng.randf_range(.85, 1.25), height, rng.randf_range(.85, 1.25)))
			var cell := Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
			if not chunks.has(cell): chunks[cell] = [[], []]
			chunks[cell][0].append(Transform3D(basis, Vector3(px, y, pz)))
			chunks[cell][1].append(Color(rng.randf(), rng.randf(), f.r, 1))
		x += STEP
	for cell in chunks:
		var c: Array = chunks[cell]
		batches.append(Kit.scatter(root, "flora/grass_near", c[0], 0.0, 15.0, false, {}, c[1]))
		batches.append(Kit.scatter(root, "flora/grass_mid", c[0], 15.0, 34.0, false, {}, c[1]))
		batches.append(Kit.scatter(root, "flora/grass_far", c[0], 34.0, 84.0, false, {}, c[1]))
	for b: MultiMeshInstance3D in batches: b.set_meta("vegetation_kind", "grass")

static func _maquis(root: Node3D, rng: RandomNumberGenerator) -> void:
	var drift := FastNoiseLite.new()
	drift.seed = 77
	drift.frequency = .085
	var groups: Dictionary = {}
	for attempt in 5200:
		var p := Vector2(rng.randf_range(-33, 33), rng.randf_range(-60, 27))
		var f := field(p.x, p.y)
		if f.g > .12 or f.a > .5: continue
		if not clear_of_landmarks(p, .5): continue
		var y := Topography.surface(p.x, p.y)
		if y < Topography.SEA_LEVEL + 1.15: continue
		var n := drift.get_noise_2d(p.x, p.y)
		var m := drift.get_noise_2d(p.y + 300.0, p.x - 90.0)
		var edge := Vector2(p.x / 27.8, (p.y + 13.0) / 41.5).length()
		var kind := ""
		var size := rng.randf_range(.75, 1.25)
		if edge > .90 and rng.randf() < .42: kind = ["mastic", "broom", "mastic", "rosemary"][rng.randi() % 4]
		elif f.b > .35 and rng.randf() < .35: kind = "rosemary"
		elif n > .22 and rng.randf() < .62: kind = "lavender" if m > 0.0 else "poppy"
		elif n < -.24 and rng.randf() < .55: kind = "daisy" if m > -.05 else "seedgrass"
		elif m > .33 and rng.randf() < .22: kind = "mastic"; size *= .8
		elif rng.randf() < .10: kind = "seedgrass"
		if kind.is_empty(): continue
		if edge < .85 and kind in ["mastic", "broom"] and _near_route(p): continue
		var cell := "%s:%d:%d" % [kind, floori(p.x / 20.0), floori(p.y / 20.0)]
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(Kit.ground(p.x, p.y, .03, rng.randf() * TAU, size))
	for cell: String in groups:
		var kind := cell.get_slice(":", 0)
		var woody := kind in ["mastic", "broom", "rosemary", "lavender"]
		Kit.scatter(root, "flora/%s_lod0" % kind, groups[cell], 0.0, 26.0, woody, {"foliage": "undergrowth"})
		Kit.scatter(root, "flora/%s_lod1" % kind, groups[cell], 26.0, 130.0 if woody else 62.0, false, {"foliage": "undergrowth"})

static func _near_route(p: Vector2) -> bool:
	for offset: Vector2 in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
		if field(p.x + offset.x, p.y + offset.y).g > .3: return true
	return false

static func _forest(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Unreachable slopes: clumped evergreen woodland that thins with altitude.
	var stand := FastNoiseLite.new()
	stand.seed = 909
	stand.frequency = .026
	var groups: Dictionary = {}
	for attempt in 15000:
		var p := Vector2(rng.randf_range(-155, 62), rng.randf_range(-190, 34))
		var edge := Vector2(p.x / 27.8, (p.y + 13.0) / 41.5).length()
		if edge < 1.07: continue
		var y := Topography.surface(p.x, p.y)
		if y < 1.2 or y > 46.0: continue
		var slope := Topography.normal_at(p.x, p.y, 1.0).y
		if slope < .66: continue
		var density := stand.get_noise_2d(p.x, p.y) + .30 - y * .009
		if rng.randf() > density * 1.5: continue
		var pick := rng.randf()
		var kind := "pine_a" if pick < .26 else ("pine_b" if pick < .44 else ("cypress_a" if pick < .62 else ("olive_a" if pick < .78 else "mastic")))
		var size := rng.randf_range(.7, 1.15) * (1.9 if kind == "mastic" else 1.0)
		var near := edge < 1.5
		var cell := "%s:%d:%d:%d" % [kind, int(near), floori(p.x / 44.0), floori(p.y / 44.0)]
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(Kit.ground(p.x, p.y, .15, rng.randf() * TAU, size))
	for cell: String in groups:
		var kind := cell.get_slice(":", 0)
		var near := cell.get_slice(":", 1) == "1"
		Kit.scatter(root, "flora/%s_lod%d" % [kind, 1 if near or kind == "mastic" else 2], groups[cell], 0.0, 0.0, near)
