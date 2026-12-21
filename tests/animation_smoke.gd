extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var v=load("res://scripts/character_visual.gd").new()
	root.add_child(v)
	v.configure({"body":0})
	for i in range(30): v.animate(1.0/60.0,5.2)
	var bone: int=v.skeleton.find_bone("upperarm_r")
	var a: Quaternion=v.skeleton.get_bone_pose_rotation(bone)
	v.play_action("attack",0)
	for i in range(12): v.animate(1.0/60.0,5.2)
	var b: Quaternion=v.skeleton.get_bone_pose_rotation(bone)
	print("MOTION_SMOKE ",JSON.stringify({"action":v.current_action,"rotation_delta":a.angle_to(b),"phase":v.motion.gait_phase,"active":v.motion.tree.active,"elapsed":v.motion.action_elapsed}))
	v.queue_free()
	await process_frame
	quit()
