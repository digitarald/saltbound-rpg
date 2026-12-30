extends SceneTree
## Turns forge output into engine resources. One job per process so independent
## jobs can run side by side:  godot --headless --script pack.gd -- height|a|b|sky|meshes [ids]
func _initialize() -> void:
	var job := OS.get_cmdline_user_args()[0]
	var started := Time.get_ticks_msec()
	if job == "height":
		var bytes := FileAccess.get_file_as_bytes("res://.build/forge/height.f32")
		var image := Image.create_from_data(641, 641, false, Image.FORMAT_RF, bytes)
		ResourceSaver.save(image, "res://assets/nacre/height.res", ResourceSaver.FLAG_COMPRESS)
		# R grass, G path, B rock, A sand on the same grid, readable without a GPU.
		var fields := Image.create_from_data(641, 641, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes("res://.build/forge/fields.u8"))
		ResourceSaver.save(fields, "res://assets/nacre/fields.res", ResourceSaver.FLAG_COMPRESS)
	elif job == "sky":
		# Shared-exponent HDR is a third smaller than half floats, and a compressed
		# resource matters here: static hosts send the pack without gzip.
		var sky := Image.new()
		if sky.load(ProjectSettings.globalize_path("res://.build/forge/sky.exr")) != OK: push_error("sky.exr missing"); quit(1); return
		sky.convert(Image.FORMAT_RGBE9995)
		ResourceSaver.save(ImageTexture.create_from_image(sky), "res://assets/nacre/sky.res", ResourceSaver.FLAG_COMPRESS)
	elif job == "meshes":
		var only := OS.get_cmdline_user_args().slice(1)
		var source := "res://.build/forge/meshes/"
		for file in DirAccess.get_files_at(source):
			if not file.ends_with(".json"): continue
			var id := file.get_basename()
			if not only.is_empty() and not Array(only).any(func(p): return id.begins_with(p)): continue
			var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source + file))
			var blob := FileAccess.get_file_as_bytes(source + id + ".bin")
			var mesh := ArrayMesh.new()
			for s: Dictionary in head.surfaces:
				var cut := func(key: String) -> PackedByteArray: return blob.slice(int(s[key][0]), int(s[key][0] + s[key][1]))
				var arrays: Array = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = (cut.call("pos") as PackedByteArray).to_vector3_array()
				arrays[Mesh.ARRAY_NORMAL] = (cut.call("nrm") as PackedByteArray).to_vector3_array()
				arrays[Mesh.ARRAY_TEX_UV] = (cut.call("uv") as PackedByteArray).to_vector2_array()
				var raw: PackedByteArray = cut.call("col")
				var colors := PackedColorArray()
				colors.resize(int(s.count))
				for i in int(s.count): colors[i] = Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
				arrays[Mesh.ARRAY_COLOR] = colors
				arrays[Mesh.ARRAY_INDEX] = (cut.call("idx") as PackedByteArray).to_int32_array()
				if s.has("bones"):
					arrays[Mesh.ARRAY_BONES] = (cut.call("bones") as PackedByteArray).to_int32_array()
					arrays[Mesh.ARRAY_WEIGHTS] = (cut.call("weights") as PackedByteArray).to_float32_array()
				if s.has("uv2"): arrays[Mesh.ARRAY_TEX_UV2] = (cut.call("uv2") as PackedByteArray).to_vector2_array()
				if s.has("tan"): arrays[Mesh.ARRAY_TANGENT] = (cut.call("tan") as PackedByteArray).to_float32_array()
				if s.get("tangents", false):
					var tool := SurfaceTool.new()
					tool.create_from_arrays(arrays)
					tool.generate_tangents()
					arrays = tool.commit_to_arrays()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				mesh.surface_set_name(mesh.get_surface_count() - 1, s.mat)
			var folder_out := "res://assets/nacre/%s/" % head.folder
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder_out))
			ResourceSaver.save(mesh, folder_out + id + ".res", ResourceSaver.FLAG_COMPRESS)
	else:
		var folder := "res://.build/forge/surfaces/"
		var images: Array[Image] = []
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with("_%s.png" % job): continue
			var image := Image.load_from_file(folder + file)
			image.convert(Image.FORMAT_RGBA8)
			image.generate_mipmaps()
			var error := image.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
			if error != OK: push_error("compression failed"); quit(1); return
			images.append(image)
		var array: Resource = load("res://scripts/nacre/surface_set.gd").new()
		array.images = images
		ResourceSaver.save(array, "res://assets/nacre/surface_%s.res" % job, ResourceSaver.FLAG_COMPRESS)
	print("packed %s in %dms" % [job, Time.get_ticks_msec() - started])
	quit()
