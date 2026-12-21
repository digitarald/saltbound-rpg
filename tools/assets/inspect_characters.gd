extends SceneTree
## Asset build tool: run with --script res://tools/assets/inspect_characters.gd -- FILE...
## Reads obtained glTF files directly, without changing original source files.
func _initialize() -> void:
	call_deferred("inspect_all")
func inspect_all() -> void:
	var report: Array = []
	for path: String in OS.get_cmdline_user_args():
		var scene: Node = _open(path)
		if scene == null:
			report.append({"file":path,"error":"Could not import"})
			continue
		root.add_child(scene)
		var entry: Dictionary = {"file":path,"root":str(scene.name),"nodes":[],"skeletons":[],"animations":[],"materials":[]}
		var nodes: Array[Node] = [scene]
		nodes.append_array(scene.find_children("*","",true,false))
		for node: Node in nodes:
			if node is Node3D:
				entry.nodes.append({"path":str(scene.get_path_to(node)),"class":node.get_class(),"position":str(node.position),"rotation":str(node.rotation),"scale":str(node.scale)})
			if node is Skeleton3D:
				var bones: Array = []
				for index: int in range(node.get_bone_count()):
					bones.append({"index":index,"name":node.get_bone_name(index),"parent":node.get_bone_parent(index),"rest":str(node.get_bone_rest(index))})
				entry.skeletons.append({"path":str(scene.get_path_to(node)),"bones":bones})
			if node is MeshInstance3D and node.mesh != null:
				var materials: Array = []
				for surface: int in range(node.mesh.get_surface_count()):
					var mat: Material = node.get_active_material(surface)
					materials.append({"surface":surface,"name":str(mat.resource_name) if mat else "null","color":str(mat.albedo_color) if mat is StandardMaterial3D else "shader"})
				entry.materials.append({"node":str(scene.get_path_to(node)),"skeleton":str(node.skeleton),"aabb":str(node.mesh.get_aabb()),"surfaces":materials})
			if node is AnimationPlayer:
				for name: StringName in node.get_animation_list():
					var animation: Animation = node.get_animation(name)
					var paths: Array = []
					for track: int in range(animation.get_track_count()):
						paths.append({"path":str(animation.track_get_path(track)),"type":animation.track_get_type(track),"keys":animation.track_get_key_count(track)})
					entry.animations.append({"player":str(scene.get_path_to(node)),"root_node":str(node.root_node),"name":str(name),"length":animation.length,"loop":animation.loop_mode,"tracks":paths})
		report.append(entry)
		scene.queue_free()
		await process_frame
	print(JSON.stringify(report,"\t"))
	quit()
func _open(path: String) -> Node:
	if path.get_extension().to_lower() in ["glb","gltf"]:
		var document: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		var error: Error = document.append_from_file(path,state)
		if error != OK:
			push_error("glTF import failed: "+path+" error "+str(error))
			return null
		return document.generate_scene(state,30.0,false,false)
	var scene: PackedScene = load(path) as PackedScene
	return scene.instantiate() if scene else null
