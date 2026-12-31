extends RefCounted
## Ground contacts and linear audio gains in Nacre's world coordinates.
const Island = preload("res://content/island.gd")
const Topography = preload("res://content/topography.gd")
const Flora = preload("res://scripts/nacre/flora.gd")

static func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

static func surface(at: Vector3, level := 0.0) -> String:
	# LandingDeck spans 4.5 × 13 m. Its planks take precedence over the
	# beach and the submerged part of the heightfield beneath them.
	if at.y > Topography.SEA_LEVEL and absf(at.x) <= 2.25 and at.z >= 21.8 and at.z <= 34.8:
		return "wood"
	var ground := Topography.surface(at.x, at.z)
	if ground <= Topography.SEA_LEVEL + level: return "water"
	if ground <= Topography.SEA_LEVEL: return "sand"
	# Raised paving over the terrain around the bell, fountain and well.
	var point := _xz(at)
	if point.distance_to(_xz(Island.POINTS.clue_bell)) <= 3.0 \
			or point.distance_to(_xz(Island.POINTS.iris_message)) <= 1.35 \
			or point.distance_to(_xz(Island.POINTS.altar)) <= 2.16:
		return "stone"
	# The forged planting map packs grass, paths, rock and sand in RGBA.
	# Paths include both flights of stairs and the sanctuary's paved rings.
	var field := Flora.field(at.x, at.z)
	if field.g > .45 or field.b > .45: return "stone"
	if field.a > .45: return "sand"
	return "grass"

static func campfire() -> Vector3:
	return Vector3(-11.2, Topography.surface(-11.2, -30.9), -30.9)

# The stone court stops at the gate. The refuge to the west is open hillside.
static func _court(point: Vector2) -> float:
	return 1.0 - smoothstep(8.0, 17.5, point.distance_to(_xz(Island.GUARDIAN)))

static func in_sanctuary(at: Vector3) -> bool:
	return _court(_xz(at)) > .4

static func ambience(at: Vector3, level := 0.0) -> Dictionary:
	# Equal-power fades overlap at the village arch and the Moonwell ascent.
	# Using horizontal distances keeps the mix stable as the hero climbs steps.
	var point := _xz(at)
	var port := smoothstep(-7.0, 15.0, at.z)
	var court := _court(point)
	var inland := sin((1.0 - port) * PI * .5) * sin((1.0 - court) * PI * .5)
	# Wind in the olives gathers at the tree lines on either side of the road.
	var opening := 1.0
	for tree: Array in Flora.TREES:
		var distance := point.distance_to(Vector2(tree[1], tree[2]))
		opening *= smoothstep(2.0, 11.0, distance)
	# The southern beach reaches sea level at z ≈ 25. The eastern cove wraps
	# behind the bell at x ≈ 31. The village hill shelters the western side.
	var beach := smoothstep(0.0, 25.0, at.z)
	var cove := .72 * smoothstep(8.0, 31.0, at.x)
	var waves := 1.0 - (1.0 - beach) * (1.0 - cove)
	if level > 0.0:
		# The same water that reaches the hero's feet washes into the square.
		# Fade up the bank so a single stair never switches the surf off.
		var depth := Topography.SEA_LEVEL + level - Topography.surface(at.x, at.z)
		var wash := smoothstep(0.0, 1.2, level) * smoothstep(-1.5, .2, depth)
		waves = lerpf(waves, 1.0, .68 * wash)
	# A drained harbor has a distant wall of water instead of waves on the quay.
	var ebb := smoothstep(0.0, 2.8, -level)
	return {
		"harbor": sin(port * PI * .5) * (1.0 - .97 * ebb),
		"grove": inland * lerpf(1.0, .63, opening),
		"temple": sin(court * PI * .5),
		"surf": lerpf(.065, 1.0, waves) * (1.0 - .99 * ebb),
	}

static func sources() -> Dictionary:
	# The bell and upper basin sit just behind their interaction points.
	var bell: Vector3 = Island.POINTS.clue_bell + Vector3.FORWARD
	var basin: Vector3 = Island.POINTS.iris_message + Vector3.FORWARD * .1
	bell.y = Topography.surface(bell.x, bell.z) + 3.67
	basin.y = Topography.surface(basin.x, basin.z) + 1.21
	return {
		"bell": bell,
		"fountain": basin,
		"rigging": Vector3(5.6, 6.46, 33.9), # Furled sail of the moored ship.
		"gull": Vector3(14, 13, 30), # Centre of the harbor flock's orbit.
		"chains": Island.GUARDIAN + Vector3.UP * 2.6,
	}
