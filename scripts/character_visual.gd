extends Node3D
## Authored skinned character adapter. Gameplay owns movement and hit timing;
## imported clips and directional footwork own the pose. Bundles are required.

const SKINS := [Color("#cb9b7b"), Color("#94634a"), Color("#66422f"), Color("#e0b699"), Color("#b07d5e"), Color("#432b22")]
const HAIRS := [Color("#2a2322"), Color("#583a28"), Color("#c6a26a"), Color("#8c4527"), Color("#c9c8c4"), Color("#4a5a70")]
const CLOAKS := [Color("#197f84"), Color("#754765"), Color("#355c89"), Color("#bd7148"), Color("#537863"), Color("#bdad7a")]
const BUNDLE_PATHS: Array[String] = ["res://assets/characters/hero_0.scn", "res://assets/characters/hero_1.scn"]
## Moves authored for this game (tools/forge/moves.gd) beside the licensed bank.
const MOVES: Array[String] = ["res://assets/characters/moves_0.res", "res://assets/characters/moves_1.res"]
const TEXTURES := "res://assets/characters/textures/"
const SKIN_SHADER: Shader = preload("res://assets/shaders/skin.gdshader")
const HAIR_SHADER: Shader = preload("res://assets/shaders/hair.gdshader")
const EYE_SHADER: Shader = preload("res://assets/shaders/eye.gdshader")
const OUTFIT_SHADER: Shader = preload("res://assets/shaders/outfit.gdshader")
const Timing = preload("res://scripts/action_timing.gd")
const Motion = preload("res://scripts/character_motion.gd")
const PerformanceLayer = preload("res://scripts/dialogue_performance.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
signal footstep(side: float)
const BLINK := 0.16
const RESTING_LID := 0.17
## Poseidon, Apollo, Hecate: the chosen gift shows in the eyes.
const IRISES := [Color("#2c6f6a"),Color("#8a5a22"),Color("#665a80")]
var motion: RefCounted

var appearance: Dictionary = {}
var weapon_visible: bool = true
var model: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var using_authored_rig: bool = false
var current_animation: StringName = &""
var current_action: String = ""
var sword: Node3D
var _loaded_body: int = -1
var _clips: Dictionary = {}
var _action_remaining: float = 0.0
var _local_velocity: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _dead: bool = false
var _materials: Array[Dictionary] = []
var _hair_nodes: Array[Node3D] = []
var _weapons: Array[Node3D] = []
var _render_meshes: Array[GeometryInstance3D]=[]
var _camera_visibility: float=1.0
var _mantle_material: ShaderMaterial
var _cloth_travel: float = 0.0
var regalia: RefCounted
var _lids: Array[ShaderMaterial] = []
var _brows: ShaderMaterial
var _lid_clock := 1.5
var _eyes: ShaderMaterial
var _glance := Vector2.ZERO
var _glance_clock := 0.0
var _performance: PerformanceLayer

func _ready() -> void:
	configure(appearance)

func configure(profile: Dictionary) -> void:
	_clear_performance()
	appearance = profile.duplicate(true)
	_dead = false
	_action_remaining = 0.0
	current_action = ""
	current_animation = &""
	var requested_body: int = clampi(int(appearance.get("body",0)),0,1)
	if requested_body != _loaded_body:
		if is_instance_valid(model):
			remove_child(model)
			model.queue_free()
		model = null
		skeleton = null
		animation_player = null
		motion = null
		sword = null
		_clips.clear()
		_materials.clear()
		_hair_nodes.clear()
		_weapons.clear()
		_render_meshes.clear()
		_mantle_material = null
		using_authored_rig = false
		_loaded_body = requested_body
		_load_model()
	if using_authored_rig:
		_apply_appearance()
		motion.dead = false
		motion.cancel(true)
	set_weapon_visible(weapon_visible)
	set_camera_visibility(_camera_visibility)

func _load_model() -> void:
	var bundle_path: String = BUNDLE_PATHS[_loaded_body]
	var packed: PackedScene = load(bundle_path) as PackedScene
	if packed == null:
		push_error("Character bundle did not load: "+bundle_path)
		return
	model = packed.instantiate() as Node3D
	model.name = "AuthoredModel"
	skeleton = model.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton == null:
		for candidate: Node in model.find_children("*","Skeleton3D",true,false):
			skeleton = candidate as Skeleton3D
			break
	for candidate: Node in model.find_children("*","AnimationPlayer",true,false):
		animation_player = candidate as AnimationPlayer
		break
	using_authored_rig = skeleton != null and animation_player != null
	if not using_authored_rig:
		push_error("Obtained character bundle must contain a Skeleton3D and AnimationPlayer.")
		return
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation_player.playback_default_blend_time = 0.14
	_clips = (model.get_meta("saltbound_clips",{}) as Dictionary).duplicate(true)
	_learn_moves()
	_fuse_outfit()
	_cache_appearance_targets()
	_build_travel_mantle()
	_equip()
	_apply_appearance()
	add_child(model)
	motion = Motion.new()
	motion.setup(model,skeleton,animation_player,_clips,_loaded_body)
	motion.footstep.connect(func(side: float): footstep.emit(side))

func _learn_moves() -> void:
	var library: AnimationLibrary = load(MOVES[_loaded_body])
	animation_player.add_animation_library(&"moves",library)
	var ids := Array(library.get_animation_list()).map(func(id: StringName) -> String: return str(id))
	ids.sort()
	for id: String in ids:
		# attack_1 is a second attack; riposte and kneel are moves of their own.
		var stem := id.get_slice("_",0)
		var known: Array = _clips.get(stem,[])
		if known is not Array: known = [known]
		known.append(StringName("moves/"+id))
		_clips[stem] = known

## Every separately skinned piece costs its own GPU skinning pass each frame.
## Pieces that share a material and compatible bindings become one surface.
static var _fused: Dictionary = {}
func _fuse_outfit() -> void:
	var groups: Dictionary = {}
	for candidate: Node in skeleton.get_children():
		var part := candidate as MeshInstance3D
		if part == null or part.skin == null or part.mesh == null or part.mesh.get_surface_count() != 1: continue
		if part.has_meta("saltbound_role") or "Pauldron" in part.name or part.name == "Eyes": continue
		groups.get_or_add(part.get_active_material(0),[]).append(part)
	for material: Material in groups:
		var parts: Array = groups[material]
		if parts.size() < 2: continue
		var lead := parts[0] as MeshInstance3D
		var key := "%d:%s" % [_loaded_body,lead.name]
		if not _fused.has(key): _fused[key] = _fuse(parts,material)
		if _fused[key] == null: continue
		lead.mesh = _fused[key]
		for index in range(1,parts.size()):
			skeleton.remove_child(parts[index])
			parts[index].free()

static func _fuse(parts: Array, material: Material) -> ArrayMesh:
	var lead: Skin = parts[0].skin
	var slots: Dictionary = {}
	for bind in lead.get_bind_count(): slots[_bind_key(lead,bind)] = bind
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	var offset := 0
	var weights_per_vertex := -1
	for part: MeshInstance3D in parts:
		var skin := part.skin
		var remap := PackedInt32Array()
		for bind in skin.get_bind_count():
			var slot: int = slots.get(_bind_key(skin,bind),-1)
			if slot < 0 or not skin.get_bind_pose(bind).is_equal_approx(lead.get_bind_pose(slot)): return null
			remap.append(slot)
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var span := bones.size()/vertices.size()
		if weights_per_vertex < 0: weights_per_vertex = span
		if span != weights_per_vertex: return null
		for i in bones.size(): bones[i] = remap[bones[i]]
		arrays[Mesh.ARRAY_BONES] = bones
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in indices.size(): indices[i] += offset
		arrays[Mesh.ARRAY_INDEX] = indices
		offset += vertices.size()
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]:
			if arrays[channel] == null: return null
			if surface[channel] == null: surface[channel] = arrays[channel]
			else: surface[channel].append_array(arrays[channel])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if weights_per_vertex == 8 else 0)
	mesh.surface_set_material(0,material)
	return mesh

static func _bind_key(skin: Skin, bind: int) -> String:
	var bone := str(skin.get_bind_name(bind))
	return bone if not bone.is_empty() else "#%d" % skin.get_bind_bone(bind)

func _cache_appearance_targets() -> void:
	_materials.clear()
	_hair_nodes.clear()
	_weapons.clear()
	_render_meshes.clear()
	# Each character owns its materials, so fading or recolouring one leaves the rest alone.
	var clothing := _material(OUTFIT_SHADER,{"zone_map":"outfit_zones","relief_map":"fabric_relief"},"cloth")
	var skin := _material(SKIN_SHADER,{"color_map":"skin_%d_color" % _loaded_body,"detail_map":"skin_%d_detail" % _loaded_body},"skin")
	var hair := _material(HAIR_SHADER,{"strands":"hair_strands"},"hair")
	var eyes := _material(EYE_SHADER,{},"eye")
	_lids = [skin,hair]
	_brows = hair
	_eyes = eyes
	for candidate: Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		_render_meshes.append(mesh)
		var role: String = str(mesh.get_meta("saltbound_role",""))
		if role == "stone": continue
		if role == "weapon":
			_weapons.append(mesh)
			sword = mesh
			continue
		if role == "hair": _hair_nodes.append(mesh)
		var material: ShaderMaterial = {"skin":skin,"hair":hair,"eye":eyes}.get(role,clothing)
		if material == clothing:
			var source := mesh.get_active_material(0) as StandardMaterial3D
			if source != null:
				for slot: Array in [["base_map",source.albedo_texture],["normal_map",source.normal_texture],["orm_map",source.roughness_texture]]: clothing.set_shader_parameter(slot[0],slot[1])
				# Retained for the mesh's lifetime: deferred renderer updates may
				# still name a replaced material.
				mesh.set_meta("saltbound_source_materials",[source])
		mesh.material_override = null
		for surface: int in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(surface,material)

func _material(shader: Shader, maps: Dictionary, role: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for slot: String in maps: material.set_shader_parameter(slot,load(TEXTURES+maps[slot]+".png"))
	_materials.append({"material":material,"role":role})
	return material

func _equip() -> void:
	# Forged celestial bronze and a wrapped cowl over the authored Ranger set.
	regalia = Regalia.new()
	var blade: MeshInstance3D = regalia.wield(self,"hero_sword")
	_weapons = [blade]
	sword = blade
	regalia.bind(self,"hero_mantle_%d" % _loaded_body,"spine_03")

func _build_travel_mantle() -> void:
	# A short, tailored travelling mantle gives the shoulder camera an organic
	# silhouette. It follows the authored upper spine; only the free hem moves.
	# Its two surfaces share UVs but have opposite normals, keeping opaque depth.
	var spine := skeleton.find_bone("spine_03")
	if spine < 0: return
	var attachment := BoneAttachment3D.new()
	attachment.name = "TravelMantleAttachment"
	attachment.bone_name = "spine_03"
	skeleton.add_child(attachment)
	var cloth := MeshInstance3D.new()
	cloth.name = "TravelMantle"
	cloth.transform = skeleton.get_bone_global_rest(spine).affine_inverse()
	attachment.add_child(cloth)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLUMNS := 28
	const ROWS := 32
	for side in [1.0,-1.0]:
		for row in ROWS:
			for column in COLUMNS:
				var a := Vector2(float(column)/COLUMNS,float(row)/ROWS)
				var b := Vector2(float(column+1)/COLUMNS,float(row)/ROWS)
				var c := Vector2(float(column)/COLUMNS,float(row+1)/ROWS)
				var d := Vector2(float(column+1)/COLUMNS,float(row+1)/ROWS)
				var points: Array = [a,b,c,b,d,c] if side>0.0 else [a,c,b,b,c,d]
				for uv in points:
					var position := _mantle_point(uv)
					var tangent := (_mantle_point(uv+Vector2(.001,0))-position).normalized()
					var across := (_mantle_point(uv+Vector2(0,.001))-position).normalized()
					surface.set_normal(tangent.cross(across).normalized()*side)
					surface.set_uv(uv)
					surface.add_vertex(position)
	surface.generate_tangents()
	cloth.mesh = surface.commit()
	cloth.extra_cull_margin = .25
	_mantle_material = ShaderMaterial.new()
	_mantle_material.shader = OUTFIT_SHADER
	_mantle_material.set_shader_parameter("relief_map",load(TEXTURES+"fabric_relief.png"))
	_mantle_material.set_shader_parameter("is_mantle",true)
	_mantle_material.set_shader_parameter("mantle_width",1.0 if _loaded_body==0 else .91)
	cloth.material_override = _mantle_material
	_materials.append({"material":_mantle_material,"role":"cloth"})
	_render_meshes.append(cloth)

func _mantle_point(uv: Vector2) -> Vector3:
	# Keep in step with mantle_surface() in outfit.gdshader.
	var u := uv.x*2.0-1.0
	var v := uv.y
	var width := 1.0 if _loaded_body==0 else .91
	var fold := (sin(u*9.0+v*1.3)*.60+sin(u*17.0-v*2.1)*.28)*(.004+.034*v)
	return Vector3(u*(.158+.175*pow(v,.8))*width,
		1.475-v*.98-.030*u*u*(1.0-v),
		-.150-.105*v-.055*sin(v*PI)+.105*u*u*u*u*(1.0-v)+fold)

func _apply_appearance() -> void:
	var skin: Color = SKINS[posmod(int(appearance.get("skin",0)),SKINS.size())]
	var hair: Color = HAIRS[posmod(int(appearance.get("hair",0)),HAIRS.size())]
	var dye: Color = CLOAKS[posmod(int(appearance.get("cloak",0)),CLOAKS.size())]
	for record: Dictionary in _materials:
		var material: ShaderMaterial = record.material as ShaderMaterial
		if material == null:
			continue
		match str(record.role):
			"skin":
				material.set_shader_parameter("tone",skin)
				material.set_shader_parameter("hair_tone",hair)
			"hair": material.set_shader_parameter("tone",hair)
			"eye": material.set_shader_parameter("iris",_iris())
			_: material.set_shader_parameter("dye_color",dye)
	if regalia != null: regalia.material("cowl").set_shader_parameter("tint",dye.lerp(Color(.42,.40,.36),.30)*1.5)
	var style: int = posmod(int(appearance.get("style",0)),4)
	for node: Node3D in _hair_nodes:
		var slot: int = int(node.get_meta("saltbound_style",-1))
		node.visible = slot < 0 or slot == style

## Eyes answer to a godly parent; everyone else has their own.
func _iris() -> Color:
	if appearance.has("affinity"): return IRISES[posmod(int(appearance.affinity),IRISES.size())]
	return [Color("#4a2c17"),Color("#5c5a35"),Color("#50687a"),Color("#6b4a22")][posmod(int(appearance.get("hair",0))*3+int(appearance.get("skin",0)),4)]

## Blinks at irregular intervals; a fallen character's eyes stay shut.
func _advance_lids(delta: float) -> void:
	_lid_clock -= delta
	if _lid_clock < -BLINK: _lid_clock = randf_range(1.8,5.5)
	var closed := 1.0 if _dead else lerpf(RESTING_LID,1.0,sin(clampf(-_lid_clock/BLINK,0.0,1.0)*PI))
	var bone := skeleton.find_bone("Head")
	var turn := skeleton.get_bone_global_pose(bone).basis*skeleton.get_bone_global_rest(bone).basis.inverse()
	for material in _lids:
		material.set_shader_parameter("blink_down",turn*Vector3(0,-closed,0))
		material.set_shader_parameter("blink_out",turn*Vector3(0,0,closed))
	# Eyes stay on the horizon when a pose dips the head, and wander a little.
	if _lid_clock < 0.0 and _glance_clock <= 0.0:
		_glance = Vector2(randf_range(-.07,.07),randf_range(-.03,.03))
		_glance_clock = 1.2
	_glance_clock -= delta
	var level := clampf(-(turn*Vector3(0,0,1)).y,-.25,.45)
	var gaze := Vector2(_glance.x,_glance.y+level*.42)
	if _performance != null:
		gaze = _performance.gaze(gaze)
		_brows.set_shader_parameter("brow_lift",turn.y * _performance.brow_lift())
	_eyes.set_shader_parameter("gaze",gaze)

## Only an unarmed conversation partner needs the additional expression targets.
func set_dialogue_performance(in_dialogue: bool, speaking: bool, intensity: float, scene_id: String) -> void:
	if _performance == null:
		if not in_dialogue or weapon_visible or not using_authored_rig: return
		_performance = PerformanceLayer.new(skeleton,animation_player.get_animation(_clip("heal")),_loaded_body)
	_performance.cue(in_dialogue, speaking, intensity, scene_id)

func _clear_performance() -> void:
	if _performance == null: return
	_performance.reset_face()
	_brows.set_shader_parameter("brow_lift",Vector3.ZERO)
	_performance = null

func set_weapon_visible(value: bool) -> void:
	if value: _clear_performance()
	weapon_visible = value
	if motion != null:
		motion.set_armed(value)
	for node: Node3D in _weapons:
		node.visible = value

func set_movement(local_velocity: Vector3) -> void:
	_local_velocity = local_velocity
	if motion!=null: motion.set_local_velocity(local_velocity)

func set_camera_visibility(weight: float) -> void:
	_camera_visibility=clampf(weight,0.0,1.0)
	for record: Dictionary in _materials:
		record.material.set_shader_parameter("camera_visibility",_camera_visibility)
	if regalia != null:
		for material: ShaderMaterial in regalia.materials: material.set_shader_parameter("camera_visibility",_camera_visibility)

func play_action(action: String, variant: int = 0) -> bool:
	if action == "hit": action = "hurt"
	if not using_authored_rig or motion == null: return false
	var accepted: bool = motion.play(action,variant,Timing.duration(action,variant))
	_sync_motion_state()
	return accepted

func cancel_action() -> void:
	if motion != null:
		motion.cancel()
		_sync_motion_state()

func animate(delta: float, speed: float, _attacking: bool = false) -> void:
	if not using_authored_rig:
		return
	# Explicit controller events are authoritative. A boolean attack flag cannot
	# identify successive swings and must never synthesize a duplicate action.
	motion.advance(delta,speed)
	if _performance != null:
		if motion.action.is_empty() and speed < .12:
			_performance.advance(delta)
		else:
			_clear_performance()
	_advance_lids(delta)
	_cloth_travel = lerpf(_cloth_travel,clampf(speed/7.6,0.0,1.0),1.0-exp(-delta*5.0))
	if _mantle_material != null:
		_mantle_material.set_shader_parameter("travel_strength",_cloth_travel)
	_sync_motion_state()

func _sync_motion_state() -> void:
	current_action = motion.action
	_dead = motion.dead
	_action_remaining = maxf(0.0,motion.action_duration-motion.action_elapsed) if not current_action.is_empty() else 0.0
	_speed = motion.speed
	current_animation = motion.action_clip if not current_action.is_empty() else _clip("idle" if weapon_visible else "idle_unarmed") if _speed<0.12 else _clip("sprint" if _speed>6.3 else "run" if _speed>2.4 else "walk")

func _clip(action: String, variant: int = 0) -> StringName:
	return motion.clip(action,variant) if motion != null else &""
