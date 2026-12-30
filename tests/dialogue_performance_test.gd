extends SceneTree
## Verify the real forged face, rig and authored clips with a fixed speech pulse.
const Character = preload("res://scripts/character_visual.gd")
var failed := 0
var passed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(label)

func run() -> void:
	var keeper := Character.new()
	var peer := Character.new()
	for actor: Character in [keeper,peer]:
		root.add_child(actor)
		actor.configure({"body":1,"style":2})
		actor.set_weapon_visible(false)
	var face: MeshInstance3D = keeper.skeleton.get_node("FaceAndNeck")
	var other: MeshInstance3D = peer.skeleton.get_node("FaceAndNeck")
	var buns: MeshInstance3D = keeper.skeleton.get_node("Hairstyle_2")
	var crown := buns.mesh.get_aabb().end.y - face.mesh.get_aabb().end.y
	check(crown > .020 and crown < .050, "The wound hair sits on the crown without a gap above the scalp")
	var skin := face.get_active_material(0)
	var head := keeper.skeleton.find_bone("Head")
	var hand := keeper.skeleton.find_bone("hand_l")
	var foot := keeper.skeleton.find_bone("foot_l")
	var max_reach := 0.0
	var foot_error := 0.0
	var head_step := 0.0
	var last := Quaternion.IDENTITY
	for i in 390:
		var speaking := i >= 60 and i < 120
		keeper.set_dialogue_performance(i >= 30 and i < 330, speaking, 1.0, "companion")
		keeper.animate(1.0/60.0, 0.0)
		peer.animate(1.0/60.0, 0.0)
		var rig := keeper.skeleton
		var turn := rig.get_bone_global_pose(head).basis * rig.get_bone_global_rest(head).basis.inverse()
		var rotation := turn.orthonormalized().get_rotation_quaternion()
		if i >= 30: head_step = maxf(head_step,last.angle_to(rotation))
		last = rotation
		var reach := rig.get_bone_global_pose(hand).origin - peer.skeleton.get_bone_global_pose(hand).origin
		max_reach = maxf(max_reach, reach.z)
		foot_error = maxf(foot_error, rig.get_bone_global_pose(foot).origin.distance_to(peer.skeleton.get_bone_global_pose(foot).origin))
		if i == 90:
			check(face.mesh != other.mesh and other.get_blend_shape_count() == 0, "Hero and creator do not inherit Ione's face targets")
			check(face.get_active_material(0) == skin, "Expression targets preserve skin and eyelid materials")
			check(face.get_blend_shape_count() == 2 and face.get_blend_shape_value(0) > .4, "The actual face responds to speech")
			var rest: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var speech: PackedVector3Array = face.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
			var rise := 0.0
			var drop := 0.0
			for j in rest.size():
				rise = maxf(rise, speech[j].y - rest[j].y)
				drop = maxf(drop, rest[j].y - speech[j].y)
			check(rise > .001 and drop > .003 and rise+drop < .008, "Peak speech lifts the upper lip without overextending the jaw")
			check(keeper.skeleton.find_child("UpperTeeth", true, false) != null and peer.skeleton.find_child("UpperTeeth", true, false) == null, "The recessed teeth belong to the speaking actor only")
			check(absf(turn.z.y) < .05, "The idle's lowered head turns up to meet the listener")
		if i == 145:
			check(face.get_blend_shape_value(0) < .001 and face.get_blend_shape_value(1) > .3, "Listening releases the jaw and retains a warm expression")
	check(max_reach > .3 and max_reach < .55, "The offered hand reaches forward during the lantern scene")
	check(foot_error < .0001, "The gesture does not displace the feet")
	check(head_step < .045, "No head snaps on dialogue entry or return")
	check(keeper.current_action.is_empty() and keeper.motion.action_serial == 0, "Gestures never trigger a gameplay action")
	check(is_zero_approx(face.get_blend_shape_value(0)) and is_zero_approx(face.get_blend_shape_value(1)), "Dialogue exit releases both expression targets")
	check(keeper.skeleton.get_bone_global_pose(head).is_equal_approx(peer.skeleton.get_bone_global_pose(head)), "Head rejoins the authored idle at the original phase")
	keeper.set_weapon_visible(true)
	check(face.mesh == other.mesh and face.get_active_material(0) == skin, "Rearming restores the original mesh and material")
	check(keeper.skeleton.find_child("UpperTeeth", true, false) == null, "Rearming releases the dialogue attachment")
	keeper.free()
	peer.free()
	print("SALTBOUND_DIALOGUE_PERFORMANCE ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(0 if failed == 0 else 1)
