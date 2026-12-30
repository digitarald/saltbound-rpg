extends SceneTree
## Unpacks the licensed bodies for people.py: every skinned part as raw arrays in
## .build/forge/people/, with bone names resolved so bindings survive the trip.
const SOURCE := "res://tools/forge/sources/characters/hero_%d.scn"
const OUT := "res://.build/forge/people/"
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for body in 2:
		var model: Node3D = load(SOURCE % body).instantiate()
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var head := {"bones": {}, "parts": []}
		for b in skeleton.get_bone_count():
			var o := skeleton.get_bone_global_rest(b).origin
			head.bones[skeleton.get_bone_name(b)] = [o.x, o.y, o.z]
		var blob := FileAccess.open(OUT + "body_%d.bin" % body, FileAccess.WRITE)
		for part: Node in skeleton.get_children():
			if not part is MeshInstance3D or part.mesh == null or part.skin == null: continue
			var names: Array[String] = []
			for i in part.skin.get_bind_count():
				var bone: String = part.skin.get_bind_name(i)
				names.append(bone if not bone.is_empty() else skeleton.get_bone_name(part.skin.get_bind_bone(i)))
			for s in part.mesh.get_surface_count():
				var a: Array = part.mesh.surface_get_arrays(s)
				var entry := {"name": str(part.name), "surface": s, "binds": names, "count": a[Mesh.ARRAY_VERTEX].size(), "indices": a[Mesh.ARRAY_INDEX].size(), "span": a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size(), "at": blob.get_position()}
				blob.store_buffer((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
				blob.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
				blob.store_buffer((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
				blob.store_buffer((a[Mesh.ARRAY_BONES] as PackedInt32Array).to_byte_array())
				blob.store_buffer((a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).to_byte_array())
				blob.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
				head.parts.append(entry)
		FileAccess.open(OUT + "body_%d.json" % body, FileAccess.WRITE).store_string(JSON.stringify(head))
		model.free()
		print("dumped body_%d" % body)
	quit()
