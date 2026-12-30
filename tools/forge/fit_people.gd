extends SceneTree
## Dresses the licensed rigs in the forged parts and writes the runtime scenes:
##   godot --headless --path . --script res://tools/forge/fit_people.gd
const SOURCE := "res://tools/forge/sources/characters/hero_%d.scn"
const PARTS := "res://assets/nacre/people/"
func _initialize() -> void:
	for body in 2:
		var model: Node3D = load(SOURCE % body).instantiate()
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var skin: Skin = (skeleton.get_node("FaceAndNeck") as MeshInstance3D).skin
		for part: Node in skeleton.get_children():
			var node := part as MeshInstance3D
			if node == null: continue
			var id := str(node.name)
			if "Hood" in id: skeleton.remove_child(node); node.free(); continue
			var made := {"FaceAndNeck": "skin_%d", "Eyes": "eyes_%d", "Eyebrows": "brows_%d"}
			if id.begins_with("Hairstyle_"): made[id] = "hair_%d_" + id.right(1)
			if made.has(id):
				node.mesh = load(PARTS + made[id] % body + ".res")
				node.skin = skin
				node.transform = Transform3D.IDENTITY
				node.set_meta("saltbound_role", "skin" if id == "FaceAndNeck" else "eye" if id == "Eyes" else "hair")
			elif id.ends_with("_Arms") and node.mesh.get_surface_count() > 1:
				# Fingers now live on the skin page with the face.
				var sleeves := ArrayMesh.new()
				sleeves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, node.mesh.surface_get_arrays(0), [], {}, node.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
				sleeves.surface_set_material(0, node.get_active_material(0))
				node.mesh = sleeves
		if body == 1:
			# Thessa's hair is carved, so she keeps the sculpted locks.
			var stone := MeshInstance3D.new()
			var carved := (load(SOURCE % body) as PackedScene).instantiate()
			var from: MeshInstance3D = carved.find_child("Hairstyle_1", true, false)
			stone.name = "StoneHair"
			stone.mesh = from.mesh
			stone.skin = from.skin
			stone.transform = from.transform
			stone.visible = false
			stone.set_meta("saltbound_role", "stone")
			skeleton.add_child(stone)
			stone.owner = model
			stone.skeleton = NodePath("..")
			carved.free()
		var packed := PackedScene.new()
		packed.pack(model)
		var error := ResourceSaver.save(packed, "res://assets/characters/hero_%d.scn" % body, ResourceSaver.FLAG_COMPRESS)
		print("fitted hero_%d %s" % [body, error_string(error)])
		model.free()
	quit()
