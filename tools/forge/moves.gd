extends SceneTree
## Authors the combat and story moves the licensed clip bank does not include.
## Each move is a few key poses (hips, chest, hands, blade, feet) in rig space:
## +Z forward, +X the character's left, metres on the broad body. Keys are
## splined, solved onto the skeleton and baked to assets/characters/moves_N.res.
##   godot --headless --path . --script res://tools/forge/moves.gd [-- name ...]
const Moves = preload("res://tools/forge/moves_data.gd")
const RATE := 30.0
## Limits: a sword is held fast, but hands turn further around a haft.
const WRIST := deg_to_rad(72.0)
const HAFT_WRIST := deg_to_rad(112.0)

var rig: Skeleton3D
var rest: Array[Transform3D] = []
var idle: Array[Transform3D] = []   # local poses
var open_hand: Array[Transform3D] = []
var grip: Transform3D               # weapon in the right hand
var size := 1.0
var path := ""
var limit := WRIST

func _initialize() -> void:
	for body in 2:
		var model: Node3D = load("res://assets/characters/hero_%d.scn" % body).instantiate()
		root.add_child(model)
		rig = model.find_children("*", "Skeleton3D", true, false)[0]
		var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
		rest.clear()
		for b in rig.get_bone_count(): rest.append(rig.get_bone_global_rest(b))
		size = rest[bone("upperarm_r")].origin.y / 1.455
		var stand := player.get_animation("idle_0")
		path = str(stand.track_get_path(0)).get_slice(":", 0)
		idle = sample(stand, 0.0)
		open_hand = sample(player.get_animation("power_0"), .25)
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			if str(node.get_meta("saltbound_role", "")) == "weapon":
				var socket := node.get_parent() as Node3D
				grip = socket.transform if socket is not BoneAttachment3D else Transform3D.IDENTITY
				var at := node as Node3D
				grip = Transform3D.IDENTITY
				while at != null and at is not BoneAttachment3D:
					grip = at.transform * grip
					at = at.get_parent() as Node3D
				# Runtime swaps the source blade for a sibling of it.
				grip = grip * (node as Node3D).transform.affine_inverse()
		var library := AnimationLibrary.new()
		for id: String in Moves.MOVES:
			limit = HAFT_WRIST if Moves.MOVES[id].get("polearm", false) else WRIST
			library.add_animation(id, bake(Moves.MOVES[id]))
		var file := "res://assets/characters/moves_%d.res" % body
		var error := ResourceSaver.save(library, file, ResourceSaver.FLAG_COMPRESS)
		print("forged ", file, " ", Moves.MOVES.size(), " moves ", error_string(error))
		model.free()
	quit()

func bone(id: String) -> int: return rig.find_bone(id)

func sample(clip: Animation, t: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for b in rig.get_bone_count(): out.append(rig.get_bone_rest(b))
	for k in clip.get_track_count():
		var b := bone(clip.track_get_path(k).get_subname(0))
		if b < 0: continue
		match clip.track_get_type(k):
			Animation.TYPE_POSITION_3D: out[b].origin = clip.position_track_interpolate(k, t)
			Animation.TYPE_ROTATION_3D: out[b].basis = Basis(clip.rotation_track_interpolate(k, t))
	return out

func world_of(pose: Array[Transform3D]) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for b in pose.size():
		var parent := rig.get_bone_parent(b)
		out.append(pose[b] if parent < 0 else out[parent] * pose[b])
	return out

## The standing guard, expressed in the same controls the keys use.
func guard(from: Array[Transform3D]) -> Dictionary:
	var w := world_of(from)
	var turn := func(id: String) -> Vector3:
		var b := bone(id)
		var e := (w[b].basis.orthonormalized() * rest[b].basis.orthonormalized().inverse()).get_euler(EULER_ORDER_YXZ)
		return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))
	return {
		"hips": w[bone("pelvis")].origin / size, "hips_turn": turn.call("pelvis"),
		"chest": turn.call("spine_03"), "head": turn.call("Head"),
		"rh": w[bone("hand_r")].origin / size, "lh": w[bone("hand_l")].origin / size,
		"blade": -(w[bone("hand_r")].basis * grip.basis).y.normalized(),
		"lf": w[bone("foot_l")].origin / size, "rf": w[bone("foot_r")].origin / size,
		"lf_turn": turn.call("foot_l"), "rf_turn": turn.call("foot_r"),
		"both": 0.0, "haft": .075, "open": 0.0, "guard": 1.0,
		"elbow_r": Vector3.ZERO, "elbow_l": Vector3.ZERO
	}

func bake(move: Dictionary) -> Animation:
	var keys: Array = []
	var times := PackedFloat32Array()
	var base := guard(idle)
	if move.has("stance"): # A move may start and end somewhere other than the guard.
		base.merge(move.stance, true)
		base.guard = 0.0
	var held: Dictionary = base.duplicate()
	for entry: Array in move.keys:
		# A key names only what changes; "guard" returns to the authored stance.
		if entry[1] is String and entry[1] == Moves.REST: held = guard(idle)
		elif entry[1] is String: held = base.duplicate()
		else:
			held = held.duplicate()
			held.guard = 0.0
			held.merge(entry[1], true)
		times.append(entry[0])
		keys.append(held)
	var clip := Animation.new()
	clip.length = move.length
	clip.loop_mode = Animation.LOOP_LINEAR if move.get("loop", false) else Animation.LOOP_NONE
	clip.set_meta("contact", move.get("contact", .28))
	var frames := maxi(2, ceili(move.length * RATE) + 1)
	for b in rig.get_bone_count():
		for type in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			var k := clip.add_track(type)
			clip.track_set_path(k, NodePath(path + ":" + rig.get_bone_name(b)))
	for f in frames:
		var t := minf(f / RATE, move.length)
		var pose := solve(blend(times, keys, t / move.length))
		for b in pose.size():
			if f == 0 or b == bone("pelvis"): clip.position_track_insert_key(b * 3, t, pose[b].origin)
			clip.rotation_track_insert_key(b * 3 + 1, t, pose[b].basis.get_rotation_quaternion())
			if f == 0: clip.scale_track_insert_key(b * 3 + 2, t, rig.get_bone_rest(b).basis.get_scale())
	clip.optimize(.002, .004, 4)
	return clip

func blend(times: PackedFloat32Array, keys: Array, t: float) -> Dictionary:
	var i := 0
	while i < times.size() - 2 and t > times[i + 1]: i += 1
	var u := clampf((t - times[i]) / maxf(times[i + 1] - times[i], .0001), 0.0, 1.0)
	var out: Dictionary = {}
	for id: String in keys[0]:
		var a: Variant = keys[i][id]
		var b: Variant = keys[i + 1][id]
		var before: Variant = keys[maxi(i - 1, 0)][id]
		var after: Variant = keys[mini(i + 2, keys.size() - 1)][id]
		if a is Vector3:
			# Non-uniform cubic: fast strikes keep their speed through a key.
			var value: Vector3 = (a as Vector3).cubic_interpolate_in_time(b, before, after, u,
				times[i + 1] - times[i], times[maxi(i - 1, 0)] - times[i] if i > 0 else -(times[i + 1] - times[i]),
				(times[mini(i + 2, keys.size() - 1)] if i + 2 < keys.size() else times[i + 1] + (times[i + 1] - times[i])) - times[i])
			# A spline through a hold must not drift past it.
			if a == b: value = a
			out[id] = value.normalized() if id == "blade" else value
		else: out[id] = lerpf(a, b, smoothstep(0.0, 1.0, u))
	return out

func delta(euler: Vector3) -> Quaternion:
	return Quaternion(Basis.from_euler(Vector3(deg_to_rad(euler.x), deg_to_rad(euler.y), deg_to_rad(euler.z)), EULER_ORDER_YXZ))

func solve(c: Dictionary) -> Array[Transform3D]:
	var w: Array[Transform3D] = []
	w.resize(rest.size())
	var local := idle.duplicate()
	var hips := delta(c.hips_turn)
	var chest := delta(c.chest)
	var head := delta(c.head)
	var turns := {
		"pelvis": hips, "spine_01": hips.slerp(chest, .34), "spine_02": hips.slerp(chest, .68), "spine_03": chest,
		"neck_01": chest.slerp(head, .45), "Head": head
	}
	var set_world := func(b: int, at: Transform3D) -> void:
		var parent := rig.get_bone_parent(b)
		local[b] = at if parent < 0 else w[parent].affine_inverse() * at
		w[b] = at
	for b in rest.size():
		var id := rig.get_bone_name(b)
		var parent := rig.get_bone_parent(b)
		w[b] = local[b] if parent < 0 else w[parent] * local[b]
		if id == "pelvis": set_world.call(b, Transform3D(Basis(turns[id]) * rest[b].basis, c.hips * size))
		elif turns.has(id):
			var offset := rig.get_bone_rest(b).origin
			set_world.call(b, Transform3D(Basis(turns[id]) * rest[b].basis, w[parent] * offset))
		elif id.begins_with("clavicle"):
			# Shoulders lift and reach with the hand they carry.
			var goal: Vector3 = (c.rh if id.ends_with("_r") else c.lh) * size
			var origin := w[parent] * rig.get_bone_rest(b).origin
			var out := (Basis(chest) * Vector3(-1 if id.ends_with("_r") else 1, 0, 0)).normalized()
			var reach := (goal - origin).normalized()
			var lift := Quaternion(out, out.slerp(reach, clampf(.10 + .22 * maxf(reach.y, 0.0), 0.0, .32))) if absf(out.dot(reach)) < .999 else Quaternion.IDENTITY
			set_world.call(b, Transform3D(Basis(lift * chest) * rest[b].basis, origin))
	var weapon := _arm("_r", w, c.rh * size, chest, set_world, c.blade, c)
	var left: Vector3 = c.lh * size
	if c.both > 0.0:
		var haft: Vector3 = weapon * Vector3(0, float(c.haft), 0)
		left = left.lerp(haft, c.both)
	_arm("_l", w, left, chest, set_world, Vector3.ZERO, c)
	_leg("_l", w, c.lf * size, delta(c.lf_turn), c.hips_turn.y, set_world)
	_leg("_r", w, c.rf * size, delta(c.rf_turn), c.hips_turn.y, set_world)
	for b in rest.size():
		var id := rig.get_bone_name(b)
		if c.open > 0.0 and id.ends_with("_l") and _under(b, "hand_l"): local[b].basis = Basis(local[b].basis.get_rotation_quaternion().slerp(open_hand[b].basis.get_rotation_quaternion(), c.open))
		if c.both > 0.0 and id.ends_with("_l") and _under(b, "hand_l"): local[b].basis = Basis(local[b].basis.get_rotation_quaternion().slerp(_mirrored(b), c.both))
	if c.guard > 0.0:
		for b in rest.size():
			local[b].basis = Basis(local[b].basis.get_rotation_quaternion().slerp(idle[b].basis.get_rotation_quaternion(), c.guard))
			local[b].origin = local[b].origin.lerp(idle[b].origin, c.guard)
	return local

func _under(b: int, ancestor: String) -> bool:
	var top := bone(ancestor)
	b = rig.get_bone_parent(b)
	while b >= 0:
		if b == top: return true
		b = rig.get_bone_parent(b)
	return false

## The right hand's closed grip, reflected onto the left.
func _mirrored(b: int) -> Quaternion:
	var other := bone(rig.get_bone_name(b).trim_suffix("_l") + "_r")
	var parent := rig.get_bone_parent(other)
	var frame := rest[parent].basis.orthonormalized()
	var turn := Quaternion((frame * idle[other].basis.orthonormalized() * rig.get_bone_rest(other).basis.orthonormalized().inverse() * frame.inverse()).orthonormalized())
	var flipped := Quaternion(turn.x, -turn.y, -turn.z, turn.w)
	var mine := rest[rig.get_bone_parent(b)].basis.orthonormalized()
	return Quaternion((mine.inverse() * Basis(flipped) * mine * rig.get_bone_rest(b).basis.orthonormalized()).orthonormalized())

func _two_bone(root_at: Vector3, goal: Vector3, pole: Vector3, upper: float, lower: float) -> Array:
	var line := goal - root_at
	var span := clampf(line.length(), absf(upper - lower) + .02, (upper + lower) * .998)
	var dir := line.normalized()
	var along := (upper * upper + span * span - lower * lower) / (2.0 * span)
	var out := (pole - dir * pole.dot(dir)).normalized()
	return [root_at + dir * along + out * sqrt(maxf(upper * upper - along * along, 0.0)), root_at + dir * span]

func _aim(b: int, from: Vector3, to: Vector3, hint: Basis, child: int) -> Basis:
	# Carry the parent's orientation, then swing the bone onto its new line.
	var rest_dir := (hint * (rest[b].basis.inverse() * (rest[child].origin - rest[b].origin))).normalized()
	return Basis(Quaternion(rest_dir, (to - from).normalized())) * hint

func _arm(side: String, w: Array[Transform3D], goal: Vector3, chest: Quaternion, put: Callable, blade: Vector3, c: Dictionary) -> Transform3D:
	var upper := bone("upperarm" + side)
	var fore := bone("lowerarm" + side)
	var hand := bone("hand" + side)
	var sign := -1.0 if side == "_r" else 1.0
	var top := w[rig.get_bone_parent(upper)] * rig.get_bone_rest(upper).origin
	var pole: Vector3 = Basis(chest) * Vector3(sign * .55, -1.0, -.35) + c["elbow" + side]
	var joints := _two_bone(top, goal, pole, rest[upper].origin.distance_to(rest[fore].origin), rest[fore].origin.distance_to(rest[hand].origin))
	put.call(upper, Transform3D(_aim(upper, top, joints[0], Basis(chest) * rest[upper].basis, fore), top))
	put.call(fore, Transform3D(_aim(fore, joints[0], joints[1], w[upper].basis * rest[upper].basis.inverse() * rest[fore].basis, hand), joints[0]))
	var straight := w[fore].basis * rest[fore].basis.inverse() * rest[hand].basis
	var basis := straight
	if blade != Vector3.ZERO:
		# The blade fixes two axes; spin the third for the straightest wrist.
		var along := -(grip.basis.orthonormalized()).y
		var from := (straight * along).normalized()
		var aimed := Basis(Quaternion(from, blade)) * straight if from.dot(blade) > -.999 else straight
		var finest := INF
		for i in 72:
			var tried := Basis(blade, TAU * i / 72.0) * aimed
			var bend := (tried * Vector3.UP).angle_to(straight * Vector3.UP)
			var twist := Quaternion(straight.orthonormalized().inverse() * tried.orthonormalized()).get_angle()
			var cost := bend * 1.6 + twist * .55
			if cost < finest: finest = cost; basis = tried
		var bent := (basis * Vector3.UP).angle_to(straight * Vector3.UP)
		if bent > limit:
			var ease := Quaternion((basis * Vector3.UP).normalized(), (basis * Vector3.UP).normalized().slerp((straight * Vector3.UP).normalized(), 1.0 - limit / bent))
			basis = Basis(ease) * basis
		# Share the roll with the forearm, as a radius and ulna would.
		var axis := (joints[1] - joints[0]).normalized() as Vector3
		var roll := Quaternion((basis * straight.inverse()).orthonormalized())
		var twist_only := Quaternion(axis.x * roll.dot(Quaternion(axis.x, axis.y, axis.z, 0)), axis.y * roll.dot(Quaternion(axis.x, axis.y, axis.z, 0)), axis.z * roll.dot(Quaternion(axis.x, axis.y, axis.z, 0)), roll.w)
		if twist_only.length() > .001:
			put.call(fore, Transform3D(Basis(Quaternion.IDENTITY.slerp(twist_only.normalized(), .5)) * w[fore].basis, joints[0]))
	put.call(hand, Transform3D(basis, joints[1]))
	return w[hand] * grip

func _leg(side: String, w: Array[Transform3D], goal: Vector3, turn: Quaternion, facing: float, put: Callable) -> void:
	var thigh := bone("thigh" + side)
	var calf := bone("calf" + side)
	var foot := bone("foot" + side)
	var top := w[rig.get_bone_parent(thigh)] * rig.get_bone_rest(thigh).origin
	var toe := Basis(turn) * Vector3.BACK
	var pole := (toe * .8 + Basis(Vector3.UP, deg_to_rad(facing)) * Vector3.BACK).normalized()
	pole.y = maxf(pole.y, 0.0)
	var joints := _two_bone(top, goal, pole, rest[thigh].origin.distance_to(rest[calf].origin), rest[calf].origin.distance_to(rest[foot].origin))
	var spin := Basis(Vector3.UP, deg_to_rad(facing))
	put.call(thigh, Transform3D(_aim(thigh, top, joints[0], spin * rest[thigh].basis, calf), top))
	put.call(calf, Transform3D(_aim(calf, joints[0], joints[1], w[thigh].basis * rest[thigh].basis.inverse() * rest[calf].basis, foot), joints[0]))
	put.call(foot, Transform3D(Basis(turn) * rest[foot].basis, joints[1]))
