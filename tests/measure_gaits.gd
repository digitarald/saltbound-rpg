extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var rows: Array = []
	for body in range(2):
		var visual = load("res://scripts/character_visual.gd").new()
		root.add_child(visual)
		visual.configure({"body":body})
		visual.motion.tree.active=false
		visual.animation_player.active=true
		for key in ["walk_0","run_0","sprint_0"]:
			var clip: Animation = visual.animation_player.get_animation(key)
			visual.animation_player.play(key,0.0)
			visual.animation_player.speed_scale=1.0
			var points: Array = []
			for i in range(121):
				visual.animation_player.seek(float(i)/120.0*clip.length,true)
				visual.skeleton.force_update_all_bone_transforms()
				var p: Vector3 = visual.skeleton.global_transform * visual.skeleton.get_bone_global_pose(visual.skeleton.find_bone("foot_l")).origin
				points.append(p)
			var low: float=1000.0
			var high: float=-1000.0
			var span_min: float=1000.0
			var span_max: float=-1000.0
			for p: Vector3 in points:
				low=minf(low,p.y); high=maxf(high,p.y)
				span_min=minf(span_min,p.z); span_max=maxf(span_max,p.z)
			var planted_speeds: Array = []
			for i in range(1,120):
				if points[i].y < low+(high-low)*0.25:
					planted_speeds.append(absf(points[i+1].z-points[i-1].z)/(2.0*clip.length/120.0))
			planted_speeds.sort()
			rows.append({"body":body,"clip":key,"length":clip.length,"foot_span":span_max-span_min,"left_plant_phase":float(points.map(func(p): return p.z).find(span_min))/120.0,"stance_speed":planted_speeds[planted_speeds.size()/2],"foot_height":[low,high]})
		visual.queue_free()
		await process_frame
	print("GAITS ",JSON.stringify(rows))
	quit()
