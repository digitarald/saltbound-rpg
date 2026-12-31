extends Node3D
## Composes Nacre from forged assets. Gameplay owns landmark IDs and positions
## (content/island.gd); this file owns what stands there and what is solid.
const Topography = preload("res://content/topography.gd")
const Island = preload("res://content/island.gd")
const Defaults = preload("res://content/defaults.gd")
const Atmosphere = preload("res://scripts/nacre/atmosphere.gd")
const Terrain = preload("res://scripts/nacre/terrain.gd")
const Ocean = preload("res://scripts/nacre/ocean.gd")
const Flora = preload("res://scripts/nacre/flora.gd")
const Geology = preload("res://scripts/nacre/geology.gd")
const Kit = preload("res://scripts/nacre/kit.gd")
const Life = preload("res://scripts/nacre/life.gd")
const Mood = preload("res://scripts/nacre/mood.gd")
const Tethers = preload("res://scripts/nacre/tethers.gd")
const CourtTide = preload("res://scripts/nacre/court_tide.gd")
const Aftermath = preload("res://scripts/nacre/aftermath.gd")
const Villagers = preload("res://scripts/nacre/villagers.gd")
const POINTS = Island.POINTS
const NAMES := {"keeper":"Ione","clue_net":"Salt-stiff net","clue_bell":"The drowned bell","clue_memorial":"A name erased","altar":"Moonwell","gate":"Tidal sanctuary","camp_letter":"Camp Half-Blood letter","iris_message":"Iris fountain","tide_ring":"Mooring ring","prophecy":"The ninth prophecy","herb_a":"Moonwort","herb_b":"Moonwort","herb_c":"Moonwort"}
const PIER_Y := -0.035
# The road climbs on two flights; treads follow this centre line.
const ROAD := [Vector2(0, 21.4), Vector2(0, 12), Vector2(-1, 2), Vector2(1, -9), Vector2(-2, -21), Vector2(2, -31), Vector2(0, -44)]
const BRANCHES := [[Vector2(-1.4, 7), Vector2(-9, 4), Vector2(-14, .6)], [Vector2(1.6, -7), Vector2(8, -5), Vector2(13, -7.6)], [Vector2(-3, -17.6), Vector2(-8.4, -21.4)]]

var rng := RandomNumberGenerator.new()
var markers: Dictionary = {}
var marker_labels: Dictionary = {}
var collected: Dictionary = {}
var sight := false
var showcase_detail := false
var environment: Environment
var sun: DirectionalLight3D
var life: Node3D
var mood: Node
var aftermath: Node3D
var villagers: Node3D
var tethers: Node3D
var court_tide: MeshInstance3D
## Whether the mooring ring on the quay has anything to say tonight.
var sea_listens := false
var _ship: Node3D
var _ocean: MeshInstance3D
var _flora: Dictionary = {}
var _beacons: Dictionary = {}
var _shafts: Dictionary = {}
var _clock := 0.0
var _beam: OmniLight3D
var _lens: StandardMaterial3D
var _halo: StandardMaterial3D
var _signal_strength := -1.0
var _flame_lights: Array[OmniLight3D] = []

func _ready() -> void:
	rng.seed = 90317
	Kit.prepare()
	var light := Atmosphere.build(self)
	environment = light.environment
	sun = light.sun
	Terrain.build(self, Kit.surface_a, Kit.surface_b)
	_ocean = Ocean.new()
	add_child(_ocean)
	mood = Mood.new()
	add_child(mood)
	mood.setup(environment, sun)
	aftermath = Aftermath.new()
	aftermath.world = self
	add_child(aftermath)
	_harbor()
	_village()
	_road()
	_ruins()
	_sanctuary()
	_boundary()
	Geology.build(self)
	_flora = Flora.build(self)
	_points()
	life = Life.new()
	add_child(life)
	villagers = Villagers.new()
	add_child(villagers)
	villagers.setup(self)
	set_environment_detail(Defaults.SETTINGS.showcase_environment)

# ---------------------------------------------------------------- placement
func put(id: String, x: float, z: float, yaw := 0.0, scale := 1.0, sink := 0.03, swaps := {}, near := 26.0) -> Node3D:
	return Kit.place(self, "kit/" + id, Kit.ground(x, z, sink, yaw, scale), [near], swaps)

func solid_box(center: Vector3, size: Vector3, yaw := 0.0, label := "Solid") -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _solid(shape, center, yaw, label)

func solid_cylinder(center: Vector3, radius: float, height: float, label := "Solid") -> StaticBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return _solid(shape, center, 0.0, label)

func _solid(shape: Shape3D, center: Vector3, yaw: float, label: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation.y = yaw
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body, true)
	return body

func at(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, Topography.surface(x, z) + up, z)

func _offset(x: float, z: float, yaw: float, dx: float, dz: float) -> Vector2:
	var p := Basis(Vector3.UP, yaw) * Vector3(dx, 0, dz)
	return Vector2(x + p.x, z + p.z)

# ------------------------------------------------------------------- places
func _harbor() -> void:
	Kit.place(self, "kit/pier", Transform3D(Basis.IDENTITY, Vector3(0, PIER_Y, 21.8)), [40.0])
	solid_box(Vector3(0, PIER_Y - .25, 28.3), Vector3(4.5, .5, 13.0), 0.0, "LandingDeck")
	var rail := solid_box(Vector3(0, .5, 28.75), Vector3(4.6, 1.1, .3), 0.0, "LandingEndRail")
	rail.set_meta("deck_top", PIER_Y)
	Kit.place(self, "kit/crates", Transform3D(Basis(Vector3.UP, .2), Vector3(-1.0, PIER_Y, 29.3)), [30.0])
	Kit.place(self, "kit/jars", Transform3D(Basis(Vector3.UP, 1.2), Vector3(1.0, PIER_Y, 29.4)), [30.0])
	var ship := Kit.place(self, "kit/ship", Transform3D(Basis(Vector3.UP, PI), Vector3(5.6, -1.2, 33.5)), [60.0])
	ship.set_meta("float", [ship.position.y, .05, .7])
	_ship = ship
	var skiff := Kit.place(self, "kit/boat", Transform3D(Basis(Vector3.UP, .5), Vector3(-6.4, -1.27, 31)), [30.0])
	skiff.set_meta("float", [skiff.position.y, .07, 1.1])
	var beached := put("boat", 11.5, 26.6, 1.15, 1.0, -.42)
	beached.rotation.z = .16
	aftermath.adopt(put("netrack", -9.5, 25.0, .25), "wreck")
	aftermath.adopt(beached, "float")
	aftermath.adopt(put("crates", -5.2, 21.6, -.5), "float")
	_block("crates", -5.2, 21.6, Vector3(2.4, 1.2, 1.0), -.5)
	aftermath.adopt(put("jars", 4.6, 21.4, .4), "float")
	_mooring_ring()
	# Far anchorage gives the horizon a human scale.
	var far_ship := Kit.place(self, "kit/ship", Transform3D(Basis(Vector3.UP, 2.2), Vector3(44, -1.2, 4)), [60.0], {}, false)
	far_ship.set_meta("float", [far_ship.position.y, .06, 1.9])

## Older than the pier: a bronze ring on a stone that was here before the town.
func _mooring_ring() -> void:
	var at_ := at(POINTS.tide_ring.x, POINTS.tide_ring.z)
	var post := MeshInstance3D.new()
	var stone := CylinderMesh.new()
	stone.top_radius = .25
	stone.bottom_radius = .33
	stone.height = 1.0
	stone.radial_segments = 18
	post.mesh = stone
	post.material_override = Kit.material("limestone")
	post.position = at_ + Vector3.UP * .42
	add_child(post)
	for piece: Array in [[.27, .33, Vector3(0, .78, 0), Vector3.ZERO], [.20, .275, Vector3(0, .52, .33), Vector3(1.35, 0, 0)]]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = piece[0]
		torus.outer_radius = piece[1]
		ring.mesh = torus
		ring.material_override = Kit.material("bronze")
		ring.position = at_ + piece[2]
		ring.rotation = piece[3]
		add_child(ring)
	solid_cylinder(at_ + Vector3.UP * .5, .34, 1.0, "MooringPost")

func _block(_id: String, x: float, z: float, size: Vector3, yaw := 0.0) -> void:
	solid_box(at(x, z, size.y * .5), size, yaw, "Prop")

func _house(id: String, x: float, z: float, yaw: float, footprint: Vector3, vine := "") -> void:
	var house: Node3D = aftermath.adopt(put(id, x, z, yaw, 1.0, .08), "lean")
	solid_box(at(x, z, footprint.y * .5), footprint, yaw, "House")
	if vine.is_empty(): return
	var q := _offset(x, z, yaw, -footprint.x * .5 + .75, footprint.z * .5 + .02)
	# Climbers belong to their wall, so they lean with it.
	Kit.place(house, "flora/" + vine, house.transform.affine_inverse() * Kit.ground(q.x, q.y, .05, yaw), [22.0])
	q = _offset(x, z, yaw, footprint.x * .5 + .02, -footprint.z * .22)
	Kit.place(house, "flora/" + vine, house.transform.affine_inverse() * Kit.ground(q.x, q.y, .05, yaw + PI * .5, .9), [22.0])

func _village() -> void:
	_house("house_a", -11, 16, .15, Vector3(5.6, 3.8, 5.0), "bougainvillea")
	_house("house_b", 9.2, 15, -.12, Vector3(5.5, 5.6, 5.5), "ivy")
	_house("chapel", 17, 8, -.55, Vector3(4.4, 4.2, 4.6), "bougainvillea")
	_house("house_a", -18, 7, .75, Vector3(5.6, 3.8, 5.0), "ivy")
	var tower := put("lighthouse", -23, 15, 1.1, 1.0, .1, {}, 70.0)
	solid_cylinder(at(-23, 15, 6), 2.95, 12.0, "LighthouseObstacle")
	_lighthouse_beam(tower)
	put("arch", -.9, 4, 0.0, 1.0, .06)
	for sx in [-1, 1]:
		solid_box(at(-.9 + sx * 3.17, 4, 2.4), Vector3(1.3, 4.8, 1.3), 0.0, "ArchPier")
		solid_box(at(-.9 + sx * 5.5, 4, .6), Vector3(3.4, 1.2, .7), 0.0, "ArchWall")
	aftermath.adopt(put("stall", -11.7, 8.9, .3), "wreck")
	_block("stall", -11.55, 9.6, Vector3(3.8, 1.0, 1.0), .3)
	put("fountain", 10, 3, 0.0, 1.0, .02)
	solid_cylinder(at(10, 3, .35), 1.05, .7, "FountainObstacle")
	_pool(at(10, 3, .57), .84, Color("1c5a5c"), Color.BLACK, 0.0)
	_pool(at(10, 2.9, 1.21), .44, Color("1c5a5c"), Color.BLACK, 0.0)
	for q in [[-7.6, 18.2, .5, "jars"], [-14.5, 12.9, 2.0, "pots"], [5.8, 17.6, 1.2, "pots"], [12.8, 11.4, .2, "crates"], [14.2, 6.0, .7, "jars"], [-15.0, 5.0, 1.0, "crates"], [-20.8, 10.6, .4, "pots"], [6.0, 12.3, 2.2, "jars"], [-8.4, 7.1, .9, "jars"]]:
		aftermath.adopt(put(q[3], q[0], q[1], q[2]), "float")
		solid_cylinder(at(q[0], q[1], .5), .62, 1.0, "Prop")
	for q in [[3.6, 17.5, PI], [-3.7, 9.6, 0.0], [4.2, -8.8, PI], [-5.6, -17.2, 0.0], [5.6, -27.4, PI]]: _lantern(q[0], q[1], q[2])
	_hill_village()
	_bunting(Vector3(-8.6, 3.5, 14.2), Vector3(6.3, 3.6, 13.4))
	_bunting(Vector3(-8.7, 3.3, 17.6), Vector3(6.3, 3.4, 16.8))

func _hill_village() -> void:
	# Unreachable houses climb the western flank toward the pass.
	var placed: Array[Vector2] = []
	var seeds := RandomNumberGenerator.new()
	seeds.seed = 77
	for attempt in 900:
		if placed.size() >= 15: break
		var p := Vector2(seeds.randf_range(-72, -30), seeds.randf_range(-44, 26))
		var y := Topography.surface(p.x, p.y)
		var edge := Vector2(p.x / 27.8, (p.y + 13.0) / 41.5).length()
		if edge < 1.16 or y < 2.0 or y > 24.0 or Topography.normal_at(p.x, p.y, 2.5).y < .86: continue
		if placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < 7.6): continue
		placed.append(p)
		var id: String = ["house_a", "house_b", "house_a", "chapel", "house_b"][placed.size() % 5]
		var yaw := PI * .5 + seeds.randf_range(-.6, .6) + (PI if seeds.randf() < .2 else 0.0)
		put(id, p.x, p.y, yaw, seeds.randf_range(.95, 1.15), .5, {}, 12.0)

func _road() -> void:
	var treads: Array = []
	var slabs: Array = []
	var spacing := 0.0
	for leg in ROAD.size() - 1:
		var a: Vector2 = ROAD[leg]
		var b: Vector2 = ROAD[leg + 1]
		var length := a.distance_to(b)
		var d := (b - a) / length
		var side := Vector2(-d.y, d.x)
		var travelled := spacing
		while travelled < length:
			var p := a + d * travelled
			var grade := absf(Topography.surface(p.x, p.y - .5) - Topography.surface(p.x, p.y + .5))
			if grade > .10:
				var fall := Topography.normal_at(p.x, p.y, 1.6)
				var yaw := clampf(atan2(-fall.x, fall.z), -.5, .5)
				treads.append(Transform3D(Basis(Vector3.UP, yaw + (PI if rng.randf() < .5 else 0.0)), at(p.x, p.y, -.085)))
				travelled += .42 if grade > .3 else .56
			else:
				_flags(slabs, p, side, 1.75)
				travelled += .72
		spacing = travelled - length
	for branch: Array in BRANCHES:
		for leg in branch.size() - 1:
			var a: Vector2 = branch[leg]
			var b: Vector2 = branch[leg + 1]
			var d := (b - a).normalized()
			var t := 0.0
			while t < a.distance_to(b):
				_flags(slabs, a + d * t, Vector2(-d.y, d.x), 1.0)
				t += .78
	# Concentric paving gathers the road into the sanctuary court.
	for ring_index in 9:
		var r := .9 + ring_index * 1.02
		var count := int(TAU * r / 1.02)
		for i in count:
			if rng.randf() < .10 + ring_index * .025: continue
			var a := TAU * i / count + ring_index * .3
			var p := Vector2(sin(a) * r, -45 + cos(a) * r)
			slabs.append(_slab(p, a, Vector2(TAU * r / count * .95, .94)))
	for start in range(0, treads.size(), 14): Kit.scatter(self, "kit/stairs_lod0", treads.slice(start, start + 14), 0.0, 90.0, true, {"marble": "tread"})
	for start in range(0, slabs.size(), 90): Kit.scatter(self, "kit/flagstone_lod0", slabs.slice(start, start + 90), 0.0, 75.0, false)

func _flags(slabs: Array, p: Vector2, side: Vector2, half: float) -> void:
	var u := -half
	while u < half:
		var w := rng.randf_range(.55, 1.05)
		if rng.randf() < .80 - absf(u) / half * .22: slabs.append(_slab(p + side * (u + w * .5) + Vector2(rng.randf_range(-.05, .05), rng.randf_range(-.05, .05)), atan2(side.x, side.y) + PI * .5 + rng.randf_range(-.10, .10), Vector2(w * .94, rng.randf_range(.56, .70))))
		u += w

func _slab(p: Vector2, yaw: float, size: Vector2) -> Transform3D:
	var up := Topography.normal_at(p.x, p.y)
	var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, 1.0, size.y))
	return Transform3D(basis, at(p.x, p.y, -.052 + rng.randf_range(-.012, .010)))

func _column(id: String, x: float, z: float, yaw := 0.0, scale := 1.0) -> void:
	put(id, x, z, yaw, scale)
	solid_cylinder(at(x, z, 1.7), .58 * scale, 3.4, "ColumnObstacle")

func _ruins() -> void:
	put("netrack", -15, -1.0, 0.0)
	put("jars", -17.6, 1.4, .8)
	put("bellhouse", 14, -9, 0.0)
	for x in [12.4, 15.6]: solid_cylinder(at(x, -9, 2.8), .58, 5.6, "ColumnObstacle")
	put("stele", -9, -22.6, .28)
	solid_box(at(-9, -22.6, 1.3), Vector3(2.0, 2.6, 1.0), .28, "SteleObstacle")
	for i in 9:
		var candle := at(-10.0 + i * .25, -21.65 + sin(i * 2.1) * .12)
		_flame(candle + Vector3(0, .17, 0), .13, Color("ffd48a"), Color("ff7a24"), 1.5)
		var stick := MeshInstance3D.new()
		var wax := CylinderMesh.new()
		wax.top_radius = .035
		wax.bottom_radius = .045
		wax.height = .12 + .07 * float(i % 3)
		wax.radial_segments = 10
		stick.mesh = wax
		stick.material_override = Kit.material("paper")
		stick.position = candle + Vector3(0, .06, 0)
		add_child(stick)
	put("moonwell", 2, -29, 0.0, .92, .02)
	solid_cylinder(at(2, -29, .5), 1.78, 1.0, "MoonwellObstacle")
	_pool(at(2, -29, .83), 1.17, Color("0c3b44"), Color("52e6d6"), 2.4)
	var moon := OmniLight3D.new()
	moon.position = at(2, -29, 1.5)
	moon.light_color = Color("66e8da")
	moon.light_energy = 1.5
	moon.omni_range = 5.5
	add_child(moon)
	put("tablet", -2.4, -32.6, .18)
	solid_box(at(-2.4, -32.6, 1.0), Vector3(1.4, 2.0, .9), .18, "TabletObstacle")
	_inscription(at(-2.4, -32.6), .18)
	_column("column_b", -6.8, -28.4, .4)
	_column("column_c", 7.8, -30.2, 2.0)
	put("fallen", 9.6, -23.0, .7)
	solid_box(at(9.4, -23.0, .4), Vector3(4.6, .9, 1.1), .7, "FallenColumn")
	put("column_c", -19.5, -18.8, 1.0)
	put("fallen", -21.8, -4.5, 2.2, .9)
	put("campkit", -2.55, 20.0, .5)
	solid_box(at(-2.9, 20.1, .4), Vector3(1.9, .9, .9), .5, "CampKit")

func _sanctuary() -> void:
	var floor_y := Topography.surface(0, -45)
	court_tide = CourtTide.new()
	add_child(court_tide)
	Kit.place(self, "kit/temple", Transform3D(Basis.IDENTITY, Vector3(0, floor_y - .03, -60)), [58.0])
	var steps := solid_box(Vector3(0, floor_y + .5, -60), Vector3(19.4, 1.05, 15.4), 0.0, "MuralBacking")
	steps.set_meta("temple", true)
	var panel := QuadMesh.new()
	panel.size = Vector2(10.4, 3.47)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load("res://assets/ninth_tide_mural.png")
	paint.roughness = .9
	paint.emission_enabled = true
	paint.emission_texture = paint.albedo_texture
	paint.emission_energy_multiplier = .22
	var mural := MeshInstance3D.new()
	mural.name = "Mural"
	mural.mesh = panel
	mural.material_override = paint
	mural.position = Vector3(0, floor_y + 4.05, -62.12)
	add_child(mural)
	for i in 10:
		var a := PI * (.13 + .74 * i / 9.0)
		var x := cos(a) * 11.2
		if absf(x) < 3.9: continue
		_column(["column_a", "column_b", "column_a", "column_c"][i % 4], x, -45.0 + sin(a) * 10.3, i * 1.3)
	for q in [[-10.9, -46.5, "column_b"], [10.9, -47.0, "column_a"], [-10.4, -51.2, "column_a"], [10.3, -51.6, "column_c"]]: _column(q[2], q[0], q[1], q[0])
	put("fallen", -8.4, -41.2, .5)
	solid_box(at(-8.4, -41.2, .4), Vector3(4.4, .9, 1.1), .5, "FallenColumn")
	for q in [[-3.7, -40.6], [3.7, -40.6], [-7.2, -51.4], [7.2, -51.4]]: _brazier(q[0], q[1])

func _brazier(x: float, z: float) -> void:
	put("brazier", x, z)
	solid_cylinder(at(x, z, .7), .45, 1.4, "Brazier")
	_flame(at(x, z, 1.28), 1.25, Color("8ff5de"), Color("0c8f86"), 1.15)
	_flicker(at(x, z, 2.0), Color("8ff0dc"), .9, 6.0)

func _lantern(x: float, z: float, yaw: float) -> void:
	put("lantern", x, z, yaw)
	var head := _offset(x, z, yaw, .40, 0)
	_flicker(Vector3(head.x, Topography.surface(x, z) + 2.25, head.y), Color("ffb867"), 1.3, 6.0)

## The fire everyone gathers round once the harbor is no longer safe.
func campfire(parent: Node3D, where: Vector3) -> void:
	_flame(where + Vector3(0, .05, 0), 1.0, Color("ffd48a"), Color("ff7a24"), 1.5, parent)
	_flicker(where + Vector3(0, 1.0, 0), Color("ffa95c"), 1.7, 7.5, parent)

func _flicker(where: Vector3, color: Color, energy: float, reach: float, parent: Node3D = self) -> void:
	var light := OmniLight3D.new()
	light.position = where
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32.0
	light.distance_fade_length = 10.0
	light.set_meta("energy", energy)
	_flame_lights.append(light)
	parent.add_child(light)

func _flame(where: Vector3, size: float, core: Color, outer: Color, power: float, parent: Node3D = self) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.8, 1.0)
	quad.center_offset = Vector3(0, .5, 0)
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/flame.gdshader")
	material.set_shader_parameter("core", core)
	material.set_shader_parameter("outer", outer)
	material.set_shader_parameter("power", power)
	node.material_override = material
	node.position = where
	node.scale = Vector3.ONE * size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 60.0
	parent.add_child(node)

func _pool(where: Vector3, radius: float, tint: Color, glow: Color, energy: float) -> void:
	var node := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = .01
	disc.radial_segments = 48
	node.mesh = disc
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/still_water.gdshader")
	material.set_shader_parameter("water_detail", load("res://assets/nacre/water_detail.png"))
	material.set_shader_parameter("depth_tint", tint)
	material.set_shader_parameter("glow", glow)
	material.set_shader_parameter("energy", energy)
	node.material_override = material
	node.position = where
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _inscription(where: Vector3, yaw: float) -> void:
	for line in [["IX", 1.88, 96], ["ΜΝΗΜΗ\nΘΑΛΑΣΣΑ\nΕΛΕΥΘΕΡΙΑ", 1.36, 44]]:
		var label := Label3D.new()
		label.text = line[0]
		label.font = load("res://assets/fonts/ZillaSlab-Regular.ttf")
		label.font_size = line[2]
		label.pixel_size = .0028
		label.modulate = Color("5a4c38")
		label.outline_size = 0
		label.shaded = true
		var lean := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -.16)
		label.basis = lean
		label.position = where + Basis(Vector3.UP, yaw) * Vector3(0, line[1], .125 - (line[1] - 1.34) * .16)
		add_child(label)

func _bunting(a: Vector3, b: Vector3) -> void:
	# Sun-faded cloth pennants on a sagging line between the first houses.
	var count := int(a.distance_to(b) / .62)
	var along := (b - a).normalized()
	var dyes := [Color("b9563f"), Color("e2c68f"), Color("3f7f92"), Color("e9e0cc"), Color("c98a3e")]
	var node := MeshInstance3D.new()
	node.mesh = _pennants(a, b, count, along, dyes)
	add_child(node)

func _pennants(a: Vector3, b: Vector3, count: int, along: Vector3, dyes: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var facing := along.cross(Vector3.UP).normalized()
	for i in range(1, count):
		var t := float(i) / count
		var hang := a.lerp(b, t) - Vector3(0, sin(t * PI) * .75, 0)
		var dye: Color = dyes[i % dyes.size()]
		for corner in [[-along * .21, 0.0], [along * .21, 0.0], [Vector3(0, -.50, 0), 1.0]]:
			vertices.append(hang + corner[0])
			normals.append(facing)
			colors.append(dye)
			uvs.append(Vector2(corner[1], t))
	for i in range(0, 24):
		var p0 := a.lerp(b, i / 24.0) - Vector3(0, sin(i / 24.0 * PI) * .75, 0)
		var p1 := a.lerp(b, (i + 1) / 24.0) - Vector3(0, sin((i + 1) / 24.0 * PI) * .75, 0)
		for corner in [p0, p1, p1 - Vector3(0, .022, 0), p0, p1 - Vector3(0, .022, 0), p0 - Vector3(0, .022, 0)]:
			vertices.append(corner)
			normals.append(facing)
			colors.append(Color("8d7a58"))
			uvs.append(Vector2(0, 0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/bunting.gdshader")
	mesh.surface_set_material(0, material)
	return mesh

func _boundary() -> void:
	# Dry-stone walls explain the edge of the walkable headland.
	var walls: Array = []
	var a := -2.75
	while a < 1.05:
		var p := Vector2(cos(a) * 28.6, sin(a) * 42.6 - 13.0)
		var next := Vector2(cos(a + .02) * 28.6, sin(a + .02) * 42.6 - 13.0)
		var d := (next - p).normalized()
		a += 4.25 / Vector2(28.6 * sin(a), 42.6 * cos(a)).length()
		if absf(p.x) < 11.0 and p.y < -50.0: continue
		if Topography.surface(p.x, p.y) < .2 or rng.randf() < .16: continue
		var y0 := Topography.surface(p.x - d.x * 2.0, p.y - d.y * 2.0)
		var y1 := Topography.surface(p.x + d.x * 2.0, p.y + d.y * 2.0)
		var basis := Basis(Vector3.UP, atan2(-d.y, d.x)) * Basis(Vector3.BACK, atan2(y1 - y0, 4.0))
		walls.append(Transform3D(basis, Vector3(p.x, minf((y0 + y1) * .5, Topography.surface(p.x, p.y)) - .14, p.y)))
	for start in range(0, walls.size(), 8):
		Kit.scatter(self, "kit/drywall_lod0", walls.slice(start, start + 8), 0.0, 24.0, true)
		Kit.scatter(self, "kit/drywall_lod1", walls.slice(start, start + 8), 24.0, 0.0, true)
	for q in [[5.4, 9.2, 1.45], [-6.6, 13.0, 1.7], [4.9, -13.4, 1.35], [-20.6, 11.6, .4], [13.4, 16.2, -.1]]:
		put("drywall", q[0], q[1], q[2], .92, .08)
		solid_box(at(q[0], q[1], .5), Vector3(3.9, 1.0, .6), q[2], "Drywall")

func _lighthouse_beam(tower: Node3D) -> void:
	# One emissive lens across both tower LODs. Keep every other lamp in the
	# village on its original shared material when the keeper sends a signal.
	_lens = Kit.material("lamp").duplicate()
	for piece: MeshInstance3D in tower.get_children():
		for surface in piece.mesh.get_surface_count():
			if piece.mesh.surface_get_name(surface) == "lamp":
				piece.set_surface_override_material(surface, _lens)
	_beam = OmniLight3D.new()
	_beam.position = Vector3.UP * 13.45
	_beam.light_color = Color("ffd9a0")
	_beam.omni_range = 7.0
	tower.add_child(_beam)

	# Small, depth-tested haze around the lens. It reads in WebGL without
	# screen-space bloom, and the bronze rails still silhouette against it.
	var falloff := GradientTexture2D.new()
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(.5, .5)
	falloff.fill_to = Vector2(1.0, .5)
	falloff.gradient = Gradient.new()
	falloff.gradient.offsets = PackedFloat32Array([0.0, .22, .56, 1.0])
	falloff.gradient.colors = PackedColorArray([Color.WHITE, Color("ffffffe0"), Color("ffffff35"), Color("ffffff00")])
	_halo = StandardMaterial3D.new()
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.albedo_texture = falloff
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 4.1
	var glow := MeshInstance3D.new()
	glow.mesh = quad
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.material_override = _halo
	_beam.add_child(glow)
	set_lighthouse_signal(0.0)

func lighthouse_position() -> Vector3:
	return _beam.global_position

func set_lighthouse_signal(strength: float) -> void:
	if is_equal_approx(strength, _signal_strength): return
	_signal_strength = strength
	_beam.light_energy = 1.6 + strength * 5.6
	_lens.emission_energy_multiplier = 3.2 + strength * 7.0
	_halo.albedo_color = Color(1.0, .75, .39, strength * .88)

# ------------------------------------------------------- interaction markers
func _points() -> void:
	for id: String in POINTS:
		var root := Node3D.new()
		root.name = "Marker_" + id
		add_child(root)
		root.position = POINTS[id]
		var color := Color("ffd9a0")
		if id.begins_with("herb"):
			color = Color("9af5cf")
			_moonwort(root)
		elif id.begins_with("clue"): color = Color("7ff0ea")
		var lift := 2.35 if id == "keeper" else 1.75
		_beacons[id] = _beacon(root, Vector3(0, lift, 0), color, Vector2(.62, .62), false)
		_shafts[id] = _beacon(root, Vector3(0, 4.5, 0), color, Vector2(.9, 9.0), true)
		(_shafts[id] as Node3D).visible = false
		var label := Label3D.new()
		label.position = Vector3(0, lift + .42, 0)
		label.font = load("res://assets/fonts/ZillaSlab-Regular.ttf")
		label.font_size = 44
		label.pixel_size = .0062
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color("fff3dc")
		label.outline_modulate = Color(.03, .07, .09, .55)
		label.outline_size = 9
		label.text = NAMES.get(id, "")
		root.add_child(label)
		markers[id] = root
		marker_labels[id] = label
		if id == "gate": root.visible = false

func _beacon(root: Node3D, where: Vector3, color: Color, size: Vector2, shaft: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/beacon.gdshader")
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("shaft", shaft)
	material.set_shader_parameter("strength", .5 if shaft else 1.0)
	node.material_override = material
	node.position = where
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("height", where.y)
	root.add_child(node)
	return node

func _moonwort(root: Node3D) -> void:
	Kit.place(root, "flora/fern", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * .8), Vector3(0, -.08, 0)))
	var buds := StandardMaterial3D.new()
	buds.albedo_color = Color("dffff2")
	buds.emission_enabled = true
	buds.emission = Color("7dffd0")
	buds.emission_energy_multiplier = 2.4
	for i in 9:
		var bud := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .022
		ball.height = .052
		ball.radial_segments = 10
		ball.rings = 6
		bud.mesh = ball
		bud.material_override = buds
		bud.position = Vector3(cos(i * 2.4) * .20, .24 + .05 * (i % 4), sin(i * 2.4) * .20)
		root.add_child(bud)
	var light := OmniLight3D.new()
	light.position.y = .5
	light.light_color = Color("7dffd0")
	light.light_energy = .8
	light.omni_range = 2.4
	root.add_child(light)

## A trace whose night has not been lived through yet can still be touched.
func uncollect(id: String) -> void: collected.erase(id)

func mark_collected(id: String) -> void:
	collected[id] = true
	if markers.has(id): markers[id].visible = false

func reset_markers() -> void:
	collected.clear()
	for id: String in markers: markers[id].visible = id != "gate"

func set_sight(value: bool) -> void:
	sight = value

func update_markers(player_pos: Vector3, contract: bool, all_clues: bool) -> void:
	RenderingServer.global_shader_parameter_set("hero_position", player_pos)
	var camera := get_viewport().get_camera_3d()
	for id: String in markers:
		var root: Node3D = markers[id]
		if collected.has(id):
			root.visible = false
			continue
		if id == "gate": root.visible = all_clues
		elif id == "tide_ring": root.visible = sea_listens
		elif id.begins_with("clue"): root.visible = contract
		else: root.visible = true
		var distance := root.position.distance_to(player_pos)
		var label: Label3D = marker_labels[id]
		label.visible = distance < 4.3 or (sight and distance < 25) or (id == "keeper" and distance < 11)
		(_shafts[id] as Node3D).visible = sight and distance > 5.0
		(_beacons[id] as Node3D).visible = distance < 26.0 or sight
		if camera:
			var span := camera.global_position.distance_to(label.global_position)
			label.scale = Vector3.ONE * clampf(span / 8.0, .55, 2.4)
			if span < .75 or camera.is_position_behind(label.global_position): label.visible = false

func set_environment_detail(showcase: bool) -> void:
	showcase_detail = showcase
	for batch: MultiMeshInstance3D in _flora.get("batches", []):
		batch.multimesh.visible_instance_count = -1 if showcase else int(batch.multimesh.instance_count * .5)
	if environment: environment.ssao_enabled = showcase
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if showcase else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 78.0 if showcase else 46.0

## Chains the guardian where the elders left her. Each fight begins afresh.
func bind_guardian(body: Node3D, only_last := false) -> void:
	if is_instance_valid(tethers): tethers.queue_free()
	tethers = Tethers.bind(self, body, Topography.surface(0, -45), only_last)

func unbind_guardian() -> void:
	court_tide.drain(0.0)
	if is_instance_valid(tethers): tethers.queue_free()
	tethers = null

## Everything a story has changed goes back to the first evening.
func reset_story() -> void:
	unbind_guardian()
	aftermath.clear()
	villagers.clear()
	mood.set_mood("evening", 0.0)

func _process(delta: float) -> void:
	_clock += delta
	_ocean.rise = aftermath.level
	for i in _flame_lights.size():
		var light := _flame_lights[i]
		light.light_energy = float(light.get_meta("energy")) * (1.0 + mood.dark() * .75) * (.86 + .10 * sin(_clock * 9.0 + i * 2.1) + .07 * sin(_clock * 17.0 + i * 5.0))
	for child in get_children():
		if child.has_meta("float"):
			var f: Array = child.get_meta("float")
			# When the sea steps out, boats sit down.
			child.position.y = maxf(f[0] + aftermath.level + sin(_clock * f[2]) * f[1], Topography.surface(child.position.x, child.position.z) + (1.65 if child == _ship else .66))
			child.rotation.z = sin(_clock * f[2] * .8 + 1.0) * f[1] * .45
			child.rotation.x = cos(_clock * f[2] * .6) * f[1] * .22
	for id: String in _beacons:
		var node: Node3D = _beacons[id]
		node.position.y = float(node.get_meta("height")) + sin(_clock * 1.5 + node.global_position.x) * .06
