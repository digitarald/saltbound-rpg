extends SceneTree
## Writes both hero bodies in rest pose to .build/forge/hero_{0,1}.obj, the
## fitting forms for regalia.py:  godot --headless --script tools/forge/dump_rig.gd
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.build/forge"))
	for body in 2:
		var model: Node3D = load("res://assets/characters/hero_%d.scn" % body).instantiate()
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var file := FileAccess.open("res://.build/forge/hero_%d.obj" % body, FileAccess.WRITE)
		var base := 1
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			if not (part.mesh is ArrayMesh) or part.get_parent() != skeleton or "Hood" in part.name or "Hair" in part.name: continue
			file.store_line("o " + part.name)
			for surface in part.mesh.get_surface_count():
				var arrays: Array = part.mesh.surface_get_arrays(surface)
				for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]: file.store_line("v %.5f %.5f %.5f" % [v.x, v.y, v.z])
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for k in range(0, index.size(), 3): file.store_line("f %d %d %d" % [index[k] + base, index[k + 2] + base, index[k + 1] + base])
				base += arrays[Mesh.ARRAY_VERTEX].size()
		file.close()
		model.free()
		print("dumped hero_%d" % body)
	quit()
