extends RefCounted
## Dresses heightfield faces with sculpted limestone, so cliffs overhang and
## fracture instead of stretching, and beaches collect boulders.
const Topography = preload("res://content/topography.gd")
const Kit = preload("res://scripts/nacre/kit.gd")
const Flora = preload("res://scripts/nacre/flora.gd")

static func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Geology"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5107
	_cliffs(root, rng)
	_boulders(root, rng)

static func _cliffs(root: Node3D, rng: RandomNumberGenerator) -> void:
	var taken: Array[Vector2] = []
	var groups: Dictionary = {}
	for attempt in 16000:
		var p := Vector2(rng.randf_range(-75, 60), rng.randf_range(-84, 40))
		var edge := Vector2(p.x / 27.8, (p.y + 13.0) / 41.5).length()
		if edge < 1.045 or (absf(p.x) < 11.5 and p.y > -66.0 and p.y < -48.0): continue
		var y := Topography.surface(p.x, p.y)
		if y < -3.2 or y > 15.0: continue
		var n := Topography.normal_at(p.x, p.y, 1.0)
		if n.y > .70 or (edge > 1.6 and y > 3.0): continue
		var spacing := 3.1 if edge < 1.6 else 4.6
		var free := true
		for q in taken:
			if q.distance_squared_to(p) < spacing * spacing: free = false; break
		if not free: continue
		taken.append(p)
		var out := Vector2(n.x, n.z).normalized()
		var scale := rng.randf_range(.55, .95) * (1.0 if edge < 1.6 else 1.3)
		var kind: String = ["cliff_a", "cliff_b", "cliff_c"][rng.randi() % 3]
		# Stay below the rim: pieces lean into the slope they cover.
		var head := Topography.surface(p.x - out.x * 3.0, p.y - out.y * 3.0)
		var tall: float = {"cliff_a": 8.5, "cliff_b": 6.5, "cliff_c": 10.5}[kind] * scale
		var foot := minf(y - 2.0, head - tall * .82)
		var basis := Basis(Vector3.UP, atan2(out.x, out.y) + rng.randf_range(-.45, .45)) * Basis(Vector3.RIGHT, rng.randf_range(-.14, .06))
		var cell := "%s:%d:%d" % [kind, floori(p.x / 40.0), floori(p.y / 40.0)]
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(Transform3D(basis.scaled(Vector3(scale, scale * rng.randf_range(.9, 1.15), scale)), Vector3(p.x - out.x * 1.2, foot, p.y - out.y * 1.2)))
	for cell: String in groups:
		var kind := cell.get_slice(":", 0)
		Kit.scatter(root, "rocks/%s_lod0" % kind, groups[cell], 0.0, 42.0, true)
		Kit.scatter(root, "rocks/%s_lod1" % kind, groups[cell], 42.0, 0.0, false)

static func _boulders(root: Node3D, rng: RandomNumberGenerator) -> void:
	var groups: Dictionary = {}
	var blocks := 0
	for attempt in 7000:
		var p := Vector2(rng.randf_range(-44, 44), rng.randf_range(-62, 44))
		var y := Topography.surface(p.x, p.y)
		if y < -2.9 or y > 14.0: continue
		var edge := Vector2(p.x / 27.8, (p.y + 13.0) / 41.5).length()
		var f := Flora.field(p.x, p.y)
		var shore := absf(y - Topography.SEA_LEVEL) < .8
		var chance := .16 if shore else (.10 if edge > .93 else .022)
		if f.b > .4: chance += .06
		if absf(p.x) < 7.0 and p.y > 19.0: chance = 0.0
		if rng.randf() > chance or f.g > .02 or not Flora.clear_of_landmarks(p, .9): continue
		var size := rng.randf_range(.35, 1.0) * (1.25 if edge > .95 else .85)
		if edge < .93:
			var blocked := false
			for k in 8:
				var a := k * TAU / 8.0
				if Flora.field(p.x + cos(a) * 2.6, p.y + sin(a) * 2.6).g > .2: blocked = true; break
			if blocked: size = minf(size, .42)
		var kind: String = ["boulder_a", "boulder_b", "boulder_c", "slab"][rng.randi() % 4]
		var up := Vector3.UP.lerp(Topography.normal_at(p.x, p.y), .6).normalized()
		var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
		var at := Vector3(p.x, y - .32 * size, p.y)
		var cell := "%s:%d:%d" % [kind, floori(p.x / 30.0), floori(p.y / 30.0)]
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(Transform3D(basis.scaled(Vector3.ONE * size), at))
		if edge < 1.0 and size > .5:
			var body := StaticBody3D.new()
			body.name = "Boulder%d" % blocks
			body.collision_mask = 0
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = .92 * size
			collision.shape = shape
			body.position = at + Vector3(0, .5 * size, 0)
			body.add_child(collision)
			root.add_child(body)
			blocks += 1
		for k in rng.randi_range(1, 4):
			var a := rng.randf() * TAU
			var r := size * rng.randf_range(1.1, 2.1)
			var q := p + Vector2(cos(a), sin(a)) * r
			var small := "stone:%d:%d" % [floori(q.x / 22.0), floori(q.y / 22.0)]
			if not groups.has(small): groups[small] = []
			groups[small].append(Kit.ground(q.x, q.y, .06, rng.randf() * TAU, rng.randf_range(.4, 1.3)))
	for cell: String in groups:
		var kind := cell.get_slice(":", 0)
		if kind == "stone":
			Kit.scatter(root, "rocks/stone_lod0", groups[cell], 0.0, 16.0)
			Kit.scatter(root, "rocks/stone_lod1", groups[cell], 16.0, 48.0)
		else:
			Kit.scatter(root, "rocks/%s_lod0" % kind, groups[cell], 0.0, 22.0, true)
			Kit.scatter(root, "rocks/%s_lod1" % kind, groups[cell], 22.0, 0.0, true)
