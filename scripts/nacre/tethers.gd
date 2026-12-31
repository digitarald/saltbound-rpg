extends Node3D
## The elders' chains, link by link, from the court's columns to their prisoner.
## Three give way when Thessa wakes in full; the last is the player's to answer.
const Regalia = preload("res://scripts/nacre/regalia.gd")
const Effects = preload("res://scripts/fx.gd")
const LINK := .21
const SLACK := 7.0
## Anchor on a column, the bone it holds, and whether the last choice is this one.
const HOLDS := [
	[Vector3(-10.9, 3.3, -46.5), "lowerarm_l", false], [Vector3(10.9, 3.3, -47.0), "lowerarm_r", false],
	[Vector3(-7.2, 1.1, -51.4), "pelvis", false], [Vector3(7.2, 1.1, -51.4), "spine_02", true]
]
var captive: Node3D
var strain := 0.0
## In a memory the prisoner has no skeleton to hold: ends(bone) says where.
var ends := Callable()
var _loose := false   # held by points rather than by a skeleton
var _chains: Array[Dictionary] = []
var _clock := 0.0
var _heat: ShaderMaterial

static func bind(world: Node3D, body: Node3D, floor_y: float, only_last := false) -> Node3D:
	var tethers: Node3D = new()
	tethers.captive = body
	world.add_child(tethers)
	tethers._build(floor_y, only_last)
	return tethers

static func bind_points(world: Node3D, floor_y: float, where: Callable) -> Node3D:
	var tethers: Node3D = new()
	tethers.captive = world
	tethers.ends = where
	tethers._loose = true
	world.add_child(tethers)
	tethers._build(floor_y, false)
	for chain in tethers._chains: chain.reach = 0.0
	return tethers

func reach(index: int, amount: float) -> void: _chains[index].reach = amount
## A place along a chain's way, for hands that mean to stop it.
func along(index: int, share: float) -> Vector3:
	return (_chains[index].from as Vector3).lerp(ends.call(_chains[index].bone), share)

func _build(floor_y: float, only_last: bool) -> void:
	name = "Tethers"
	var forge := Regalia.new()
	forge.glow = Color("ff8a3c")
	_heat = forge.material("chain")
	set_meta("retained", forge.materials.duplicate())
	var ring := TorusMesh.new()
	ring.inner_radius = .040
	ring.outer_radius = .082
	ring.rings = 14
	ring.ring_segments = 7
	for hold: Array in HOLDS:
		if only_last and not hold[2]: continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = ring
		batch.instance_count = 96
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = _heat
		node.custom_aabb = AABB(Vector3(-16, -2, -66), Vector3(32, 16, 34))
		add_child(node)
		_chains.append({"node":node, "from":hold[0] + Vector3(0, floor_y, 0), "bone":hold[1], "last":hold[2], "broken":-1.0, "reach":1.0, "end":Vector3.ZERO})
	_process(0.0)

func intact() -> int: return _chains.filter(func(c: Dictionary) -> bool: return c.broken < 0.0).size()

## The final hold is also the only one rebuilt when loading a pending choice.
func attachment(index := -1) -> Vector3:
	return _chains[index].end

func snap(index: int) -> void:
	if index >= _chains.size() or _chains[index].broken >= 0.0: return
	_chains[index].broken = 0.0
	Effects.burst(get_parent(), _chains[index].end, Color("ffb066"), 22)
	Effects.flash(get_parent(), _chains[index].end, Color("ffb066"), 3.0)

func snap_all(include_last := false) -> void:
	for i in _chains.size():
		if include_last or not _chains[i].last: snap(i)

func set_strain(value: float) -> void: strain = value

func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(captive) or not captive.is_inside_tree(): queue_free(); return
	if _loose and not ends.is_valid(): return
	var rig: Skeleton3D = null if ends.is_valid() else captive.skeleton
	for chain in _chains:
		var node: MultiMeshInstance3D = chain.node
		if ends.is_valid():
			node.visible = chain.reach > .01
			chain.end = (chain.from as Vector3).lerp(ends.call(chain.bone), chain.reach)
		elif chain.broken < 0.0: chain.end = rig.global_transform * rig.get_bone_global_pose(rig.find_bone(chain.bone)).origin
		else:
			chain.broken += delta
			if chain.broken > 1.5:
				node.visible = false
				continue
		var from: Vector3 = chain.from
		var to: Vector3 = chain.end
		var fall := 0.0
		if chain.broken >= 0.0:
			# The loose end whips back toward the stone and drops.
			fall = chain.broken
			to = to.lerp(from + Vector3(0, -2.2, 0), smoothstep(0.0, .75, fall)) + Vector3.UP * sin(minf(fall * 4.0, PI)) * .8
		var span := from.distance_to(to)
		var sag := (.9 + fall * 2.4) * (1.0 - strain * .85) * clampf(1.3 - span / 22.0, .25, 1.0)
		var count := mini(int(span * 1.03 / LINK), 96)
		var batch := node.multimesh
		batch.visible_instance_count = count
		var tremble := strain * .03
		var before := from
		var side := (to - from).cross(Vector3.UP).normalized()
		for i in count:
			var u := (i + 1.0) / count
			var at := from.lerp(to, u) - Vector3.UP * sag * 4.0 * u * (1.0 - u) + side * sin(_clock * 31.0 + u * 40.0) * tremble * sin(u * PI)
			var along := (at - before).normalized()
			var roll := along.cross(Vector3.UP if absf(along.y) < .95 else Vector3.RIGHT).normalized()
			# Alternate links lie across one another, long axis down the chain.
			var face := roll if i % 2 == 0 else along.cross(roll)
			batch.set_instance_transform(i, Transform3D(Basis(along * 1.75, face * 1.15, along.cross(face)), (at + before) * .5))
			before = at
