extends SceneTree
## Reproducible build step for obtained, licensed skinned assets.
## Usage: godot --headless --path PROJECT --script ... -- CONFIG.json
## CONFIG supplies actual source files, exact clip names, material roles and output.
var _report: Dictionary = {}
func _initialize() -> void:
	call_deferred("build")
func build() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass an asset preparation JSON config.")
		quit(2)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not parsed is Dictionary:
		push_error("Asset preparation config must be a JSON object.")
		quit(2)
		return
	var config: Dictionary = parsed
	var source: Node3D = _open(str(config.get("model",""))) as Node3D
	if source == null:
		quit(2)
		return
	var prepared: Node3D = Node3D.new()
	prepared.name = "AuthoredCharacter"
	root.add_child(prepared)
	source.name = "Rig"
	prepared.add_child(source)
	var skeleton: Skeleton3D = _skeleton(source)
	if skeleton == null:
		push_error("No Skeleton3D in obtained model.")
		quit(2)
		return
	_merge_parts(source,skeleton,config)
	var bank: Dictionary = {}
	_collect(source,bank)
	var temporary: Array[Node] = []
	for source_path: String in config.get("animation_sources",[]):
		var animation_scene: Node = _open(source_path)
		if animation_scene == null:
			push_error("Could not read animation source "+source_path)
			quit(2)
			return
		root.add_child(animation_scene)
		_collect(animation_scene,bank)
		temporary.append(animation_scene)
	_report = {"model":config.model,"bones":skeleton.get_bone_count(),"source_clips":bank.keys(),"prepared_clips":[],"materials":[]}
	var library: AnimationLibrary = AnimationLibrary.new()
	var mappings: Dictionary = {}
	var clip_config: Dictionary = config.get("clips",{})
	for action: String in clip_config:
		var selected: Array = clip_config[action] if clip_config[action] is Array else [clip_config[action]]
		var aliases: Array[String] = []
		for i: int in range(selected.size()):
			var name: String = str(selected[i])
			if not bank.has(name):
				push_error("Requested authored clip not found: "+name)
				print("Available clips: ",bank.keys())
				quit(2)
				return
			var record: Dictionary = bank[name]
			var clip: Animation = _retarget(record.animation,record.skeleton,skeleton,prepared,action)
			var alias: String = action+"_"+str(i)
			library.add_animation(alias,clip)
			aliases.append(alias)
			_report.prepared_clips.append({"action":action,"source":name,"alias":alias,"length":clip.length,"tracks":clip.get_track_count()})
		mappings[action] = aliases
	if not mappings.has("idle") or not mappings.has("walk") or not mappings.has("run"):
		push_error("Authored idle, walk and run mappings are required.")
		quit(2)
		return
	# Remove source players after collecting/duplicating their resources.
	for player: Node in source.find_children("*","AnimationPlayer",true,false):
		player.get_parent().remove_child(player)
		player.queue_free()
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	prepared.add_child(player)
	player.root_node = NodePath("..")
	player.add_animation_library(&"",library)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if mappings.has("idle"):
		player.play(str(mappings.idle[0]))
		player.advance(0.25)
	_add_weapon(source,skeleton)
	player.stop()
	var bounds: AABB = _bounds(source,prepared)
	var height: float = bounds.size.y
	var scale_factor: float = float(config.get("height",2.0))/maxf(height,0.01)
	source.scale *= scale_factor
	source.position.y -= bounds.position.y*scale_factor
	source.rotation.y += float(config.get("forward_yaw",0.0))
	_mark_appearance(source,config)
	_externalize_textures(source,config)
	prepared.set_meta("saltbound_clips",mappings)
	prepared.set_meta("saltbound_asset_source",str(config.get("source_credit","")))
	prepared.set_meta("saltbound_source_height",height)
	prepared.set_meta("saltbound_authored_rig",true)
	_own(prepared,prepared)
	var packed: PackedScene = PackedScene.new()
	var result: Error = packed.pack(prepared)
	if result != OK:
		push_error("Could not pack character: "+str(result))
		quit(2)
		return
	var output: String = str(config.get("output","res://tools/forge/sources/characters/hero_0.scn"))
	result = ResourceSaver.save(packed,output,ResourceSaver.FLAG_COMPRESS)
	_report.output = output
	_report.result = result
	print(JSON.stringify(_report,"\t"))
	for temporary_scene: Node in temporary:
		temporary_scene.queue_free()
	prepared.queue_free()
	await process_frame
	quit(0 if result==OK else 2)

func _collect(scene: Node, bank: Dictionary) -> void:
	var source_skeleton: Skeleton3D = _skeleton(scene)
	for node: Node in scene.find_children("*","AnimationPlayer",true,false):
		var player: AnimationPlayer = node as AnimationPlayer
		for name: StringName in player.get_animation_list():
			if name == &"RESET":
				continue
			bank[str(name)] = {"animation":player.get_animation(name),"skeleton":source_skeleton}

func _retarget(source: Animation, source_skeleton: Skeleton3D, target: Skeleton3D, animation_root: Node, action: String) -> Animation:
	var clip: Animation = source.duplicate(true)
	clip.loop_mode = Animation.LOOP_LINEAR if action in ["idle","idle_unarmed","sprint","walk","run","walk_back","strafe_left","strafe_right","turn_left","turn_right"] else Animation.LOOP_NONE
	var target_path: String = str(animation_root.get_path_to(target))
	for track: int in range(clip.get_track_count()-1,-1,-1):
		var path: NodePath = clip.track_get_path(track)
		var type: int = clip.track_get_type(track)
		if type not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D] or path.get_subname_count()==0:
			clip.remove_track(track)
			continue
		var bone_name: String = str(path.get_subname(0))
		var target_bone: int = target.find_bone(bone_name)
		if target_bone<0:
			clip.remove_track(track)
			continue
		clip.track_set_path(track,NodePath(target_path+":"+bone_name))
		var source_bone: int = source_skeleton.find_bone(bone_name) if source_skeleton else -1
		var target_rest: Transform3D = target.get_bone_rest(target_bone)
		var source_rest: Transform3D = source_skeleton.get_bone_rest(source_bone) if source_bone>=0 else target_rest
		var root_motion: bool = target.get_bone_parent(target_bone)<0 or bone_name.to_lower() in ["hips","hip","pelvis"]
		var first_position: Vector3 = Vector3.ZERO
		var travel: Vector3 = Vector3.ZERO
		if type==Animation.TYPE_POSITION_3D and clip.track_get_key_count(track)>0 and root_motion:
			first_position = clip.track_get_key_value(track,0)
			var last_position: Vector3 = clip.track_get_key_value(track,clip.track_get_key_count(track)-1)
			travel = Vector3(last_position.x-first_position.x,0,last_position.z-first_position.z)
		for key: int in range(clip.track_get_key_count(track)):
			match type:
				Animation.TYPE_POSITION_3D:
					var position: Vector3 = clip.track_get_key_value(track,key)
					position = target_rest.origin+(position-source_rest.origin)
					if root_motion:
						position -= travel*clampf(clip.track_get_key_time(track,key)/maxf(clip.length,0.01),0,1)
					clip.track_set_key_value(track,key,position)
				Animation.TYPE_ROTATION_3D:
					var rotation: Quaternion = clip.track_get_key_value(track,key)
					var rest_delta: Quaternion = target_rest.basis.get_rotation_quaternion()*source_rest.basis.get_rotation_quaternion().inverse()
					clip.track_set_key_value(track,key,(rest_delta*rotation).normalized())
				Animation.TYPE_SCALE_3D:
					var scale: Vector3 = clip.track_get_key_value(track,key)
					clip.track_set_key_value(track,key,scale)
	if action=="attack":
		clip = _trim_clip(clip,0.10,1.25)
	elif action=="dodge":
		clip = _trim_clip(clip,0.0,1.20)
	return clip

func _trim_clip(source: Animation, start: float, end: float) -> Animation:
	var result: Animation = Animation.new()
	result.length = end-start
	result.step = source.step
	for track: int in range(source.get_track_count()):
		var type: int = source.track_get_type(track)
		var target: int = result.add_track(type)
		result.track_set_path(target,source.track_get_path(track))
		result.track_set_interpolation_type(target,source.track_get_interpolation_type(track))
		var first: Variant
		var last: Variant
		match type:
			Animation.TYPE_POSITION_3D:
				first = source.position_track_interpolate(track,start)
				last = source.position_track_interpolate(track,end)
			Animation.TYPE_ROTATION_3D:
				first = source.rotation_track_interpolate(track,start)
				last = source.rotation_track_interpolate(track,end)
			Animation.TYPE_SCALE_3D:
				first = source.scale_track_interpolate(track,start)
				last = source.scale_track_interpolate(track,end)
		result.track_insert_key(target,0.0,first)
		for key: int in range(source.track_get_key_count(track)):
			var time: float = source.track_get_key_time(track,key)
			if time>start and time<end:
				result.track_insert_key(target,time-start,source.track_get_key_value(track,key))
		result.track_insert_key(target,result.length,last)
	return result

func _mark_appearance(scene: Node, config: Dictionary) -> void:
	var role_patterns: Dictionary = config.get("roles",{})
	var hair_slots: Dictionary = config.get("hair_slots",{})
	var hidden_nodes: Array = config.get("hidden_nodes",[])
	for child: Node in scene.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var node_name: String = str(mesh.name)
		var node_path: String = str(scene.get_path_to(mesh))
		if node_name in hidden_nodes or node_path in hidden_nodes:
			mesh.visible = false
		if hair_slots.has(node_name) or hair_slots.has(node_path):
			mesh.set_meta("saltbound_role","hair")
			mesh.set_meta("saltbound_style",int(hair_slots.get(node_path,hair_slots.get(node_name,-1))))
		for surface: int in range(mesh.mesh.get_surface_count()):
			var original: Material = mesh.get_active_material(surface)
			if original==null:
				continue
			var material: Material = original.duplicate(false)
			var material_name: String = str(original.resource_name)
			var role: String = str(original.get_meta("saltbound_role",mesh.get_meta("saltbound_role","")))
			for configured_role: String in role_patterns:
				for pattern: String in role_patterns[configured_role]:
					if node_name.to_lower().contains(pattern.to_lower()) or material_name.to_lower().contains(pattern.to_lower()):
						role = configured_role
			if not role.is_empty():
				material.set_meta("saltbound_role",role)
			if role in ["hair","weapon"]:
				mesh.set_meta("saltbound_role",role)
			mesh.set_surface_override_material(surface,material)
			_report.materials.append({"node":node_path,"surface":surface,"material":material_name,"role":role})

func _bounds(scene: Node3D, relative: Node3D) -> AABB:
	var result: AABB
	var first: bool = true
	for node: Node in scene.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh==null or not mesh.visible or str(mesh.get_meta("saltbound_role",""))=="weapon":
			continue
		var transform: Transform3D = relative.global_transform.affine_inverse()*mesh.global_transform
		var bounds: AABB = transform*mesh.mesh.get_aabb()
		result = bounds if first else result.merge(bounds)
		first = false
	return result

func _skeleton(scene: Node) -> Skeleton3D:
	if scene is Skeleton3D:
		return scene as Skeleton3D
	for node: Node in scene.find_children("*","Skeleton3D",true,false):
		return node as Skeleton3D
	return null

func _own(node: Node, owner_node: Node) -> void:
	if node!=owner_node:
		node.owner = owner_node
	for child: Node in node.get_children():
		_own(child,owner_node)

func _open(path: String) -> Node:
	if path.get_extension().to_lower() in ["glb","gltf"]:
		var document: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		var error: Error = document.append_from_file(path,state)
		if error!=OK:
			push_error("glTF import failed: "+path+" error "+str(error))
			return null
		return document.generate_scene(state,30.0,false,false)
	var scene: PackedScene = load(path) as PackedScene
	return scene.instantiate() if scene else null

func _merge_parts(scene: Node3D, target: Skeleton3D, config: Dictionary) -> void:
	for item: Dictionary in config.get("parts",[]):
		var original: Node = _open(str(item.path))
		if original==null:
			push_error("Part source unavailable: "+str(item.path))
			continue
		root.add_child(original)
		for candidate: Node in original.find_children("*","MeshInstance3D",true,false):
			var mesh: MeshInstance3D = candidate as MeshInstance3D
			var names: Array = item.get("meshes",[])
			if not names.is_empty() and str(mesh.name) not in names:
				continue
			var copy: MeshInstance3D = MeshInstance3D.new()
			copy.name = str(item.get("name",mesh.name))
			copy.mesh = _crop_mesh(mesh.mesh,float(item.min_y)) if item.has("min_y") else mesh.mesh
			copy.skin = mesh.skin.duplicate(true) if mesh.skin else null
			copy.transform = mesh.transform
			copy.skeleton = NodePath("..")
			target.add_child(copy)
			if item.has("role"):
				copy.set_meta("saltbound_role",str(item.role))
			if item.has("style"):
				copy.set_meta("saltbound_style",int(item.style))
			for surface: int in range(copy.mesh.get_surface_count()):
				var source_material: Material = mesh.get_active_material(surface)
				if source_material!=null:
					var material: Material = source_material.duplicate(false)
					if item.has("role"):
						material.set_meta("saltbound_role",str(item.role))
					copy.set_surface_override_material(surface,material)
		original.queue_free()

func _crop_mesh(source: Mesh, minimum_y: float) -> ArrayMesh:
	var result: ArrayMesh = ArrayMesh.new()
	for surface: int in range(source.get_surface_count()):
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var selected: PackedInt32Array = PackedInt32Array()
		var bounds: AABB
		var first: bool = true
		for index: int in range(0,original.size(),3):
			var a: int = original[index]
			var b: int = original[index+1]
			var c: int = original[index+2]
			if minf(vertices[a].y,minf(vertices[b].y,vertices[c].y))<minimum_y:
				continue
			selected.append_array(PackedInt32Array([a,b,c]))
			for vertex: int in [a,b,c]:
				if first:
					bounds = AABB(vertices[vertex],Vector3.ZERO)
					first = false
				else:
					bounds = bounds.expand(vertices[vertex])
		if selected.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = selected
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(surface))
		result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(surface))
		result.custom_aabb = bounds
	return result

func _add_weapon(scene: Node3D, skeleton: Skeleton3D) -> void:
	var blade: Node3D = load("res://assets/characters/bronze_sword.scn").instantiate()
	blade.name = "CelestialBronzeSword"
	blade.position = Vector3(0,0.065,0)
	var index: int = skeleton.find_bone("hand_r")
	if index<0:
		blade.queue_free()
		return
	var socket: BoneAttachment3D = BoneAttachment3D.new()
	socket.name = "SwordSocket"
	socket.bone_name = "hand_r"
	skeleton.add_child(socket)
	var hand_basis: Basis = skeleton.global_transform.basis*skeleton.get_bone_global_pose(index).basis
	var local_up: Vector3 = hand_basis.inverse()*Vector3.UP
	blade.basis = Basis(Quaternion(Vector3.DOWN,local_up.normalized()))
	socket.add_child(blade)
	for node: Node in blade.find_children("*","MeshInstance3D",true,false):
		node.set_meta("saltbound_role","weapon")

func _externalize_textures(scene: Node, config: Dictionary) -> void:
	var paths: Dictionary = config.get("texture_paths",{})
	var shared: Dictionary = {}
	for candidate: Node in scene.find_children("*","MeshInstance3D",true,false):
		var instance: MeshInstance3D = candidate as MeshInstance3D
		instance.mesh = instance.mesh.duplicate(false)
		for surface: int in range(instance.mesh.get_surface_count()):
			var original: StandardMaterial3D = instance.get_active_material(surface) as StandardMaterial3D
			if original==null:
				continue
			var role: String = str(original.get_meta("saltbound_role",""))
			var key: String = original.resource_name+"|"+role+"|"+str(original.albedo_color)
			var material: StandardMaterial3D
			if shared.has(key) and not original.resource_name.is_empty():
				material = shared[key]
			else:
				material = original.duplicate(false)
				for property: String in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture","emission_texture"]:
					var texture: Texture2D = material.get(property)
					if texture==null:
						continue
					var name: String = texture.resource_name
					var path: String = str(paths.get(name,paths.get(name.replace(".","_"),"")))
					if path.is_empty():
						push_error("Texture not staged: "+name)
						continue
					material.set(property,load(path))
				shared[key] = material
			# Replace the original mesh material too; overrides alone retain embedded atlases.
			instance.mesh.surface_set_material(surface,material)
			instance.set_surface_override_material(surface,null)
	_report.shared_materials = shared.size()
