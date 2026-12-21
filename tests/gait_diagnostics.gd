extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var v=load("res://scripts/character_visual.gd").new()
	root.add_child(v)
	var maxima: Array=[]
	var previous: Array=[]
	for bone in range(v.skeleton.get_bone_count()):
		previous.append(v.skeleton.get_bone_pose_rotation(bone))
		maxima.append({"bone":v.skeleton.get_bone_name(bone),"angle":0.0,"time":0.0})
	for i in range(300):
		var t:=float(i)/60.0
		var speed:=minf(t*4.0,7.6) if t<2.0 else maxf(0.0,7.6-(t-2.0)*4.0)
		v.animate(1.0/60.0,speed)
		for bone in range(v.skeleton.get_bone_count()):
			var q: Quaternion=v.skeleton.get_bone_pose_rotation(bone)
			var angle: float=q.angle_to(previous[bone])
			if angle>maxima[bone].angle:
				maxima[bone].angle=angle;maxima[bone].time=t;maxima[bone].speed=speed
			previous[bone]=q
	maxima.sort_custom(func(a,b):return a.angle>b.angle)
	print("GAIT_MAXIMA ",JSON.stringify(maxima.slice(0,10)))
	var seams: Array=[]
	for key in ["walk_0","run_0","sprint_0"]:
		var clip: Animation=v.animation_player.get_animation(key)
		var greatest: float=0.0
		var name: String=""
		for track in range(clip.get_track_count()):
			if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
			var a:=clip.rotation_track_interpolate(track,0.0)
			var b:=clip.rotation_track_interpolate(track,clip.length-0.0001)
			if a.angle_to(b)>greatest: greatest=a.angle_to(b);name=str(clip.track_get_path(track))
		seams.append({"clip":key,"angle":greatest,"bone":name})
	print("GAIT_SEAMS ",JSON.stringify(seams))
	v.queue_free(); await process_frame;quit()
