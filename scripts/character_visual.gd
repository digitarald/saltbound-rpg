extends Node3D
## Authored skinned character adapter. Gameplay owns movement and hit timing;
## imported clips and directional footwork own the pose. Bundles are required.

const SKINS := [Color("#d7a179"), Color("#9b6248"), Color("#613c31"), Color("#ebc5a1"), Color("#b58164"), Color("#42302d")]
const HAIRS := [Color("#241e26"), Color("#5b3226"), Color("#dcc38d"), Color("#a34c36"), Color("#d8dde0"), Color("#495a76")]
const CLOAKS := [Color("#197f84"), Color("#754765"), Color("#355c89"), Color("#bd7148"), Color("#537863"), Color("#bdad7a")]
const BUNDLE_PATHS: Array[String] = ["res://assets/characters/hero_0.scn", "res://assets/characters/hero_1.scn"]
const DYE_SHADER: Shader = preload("res://assets/characters/character_dye.gdshader")
const Timing = preload("res://scripts/action_timing.gd")
const Motion = preload("res://scripts/character_motion.gd")
const Regalia = preload("res://scripts/nacre/regalia.gd")
signal footstep(side: float)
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

func _ready() -> void:
	configure(appearance)

func configure(profile: Dictionary) -> void:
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
	_clips = model.get_meta("saltbound_clips",{})
	_fuse_outfit()
	_cache_appearance_targets()
	_build_travel_mantle()
	_equip()
	_apply_appearance()
	add_child(model)
	motion = Motion.new()
	motion.setup(model,skeleton,animation_player,_clips,_loaded_body)
	motion.footstep.connect(func(side: float): footstep.emit(side))

## Every separately skinned piece costs its own GPU skinning pass each frame.
## Pieces that share a material and compatible bindings become one surface.
static var _fused: Dictionary = {}
func _fuse_outfit() -> void:
	var groups: Dictionary = {}
	for candidate: Node in skeleton.get_children():
		var part := candidate as MeshInstance3D
		if part == null or part.skin == null or part.mesh == null or part.mesh.get_surface_count() != 1: continue
		if part.has_meta("saltbound_role") or "Hood" in part.name or "Pauldron" in part.name or part.name == "Eyes": continue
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
	for candidate: Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		_render_meshes.append(mesh)
		var role: String = str(mesh.get_meta("saltbound_role",""))
		if role == "hair":
			_hair_nodes.append(mesh)
		if role == "weapon":
			_weapons.append(mesh)
			sword = mesh
		# Whole-mesh overrides take precedence over surface overrides. Capture
		# every original before replacing either, and retain it for the mesh's
		# lifetime so deferred renderer dependency updates never see a freed RID.
		var sources: Array[Material] = []
		var has_override := mesh.material_override != null
		for surface: int in range(mesh.mesh.get_surface_count()):
			sources.append(mesh.get_active_material(surface))
		mesh.set_meta("saltbound_source_materials",sources)
		for surface: int in range(mesh.mesh.get_surface_count()):
			var source: Material = sources[surface]
			if source == null:
				continue
			var material_role: String = str(source.get_meta("saltbound_role",role))
			var material: Material
			if source is StandardMaterial3D:
				var original: StandardMaterial3D = source as StandardMaterial3D
				var dyed: ShaderMaterial = ShaderMaterial.new()
				dyed.shader = DYE_SHADER
				dyed.set_shader_parameter("base_map",original.albedo_texture)
				dyed.set_shader_parameter("has_base",original.albedo_texture != null)
				dyed.set_shader_parameter("base_color",original.albedo_color)
				dyed.set_shader_parameter("emission_color",original.emission * original.emission_energy_multiplier if original.emission_enabled else Color.BLACK)
				dyed.set_shader_parameter("normal_map",original.normal_texture)
				dyed.set_shader_parameter("has_normal",original.normal_texture!=null)
				dyed.set_shader_parameter("normal_strength",original.normal_scale)
				dyed.set_shader_parameter("orm_map",original.roughness_texture)
				dyed.set_shader_parameter("has_orm",original.roughness_texture!=null)
				dyed.set_shader_parameter("separate_roughness",original.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED)
				dyed.set_shader_parameter("roughness_base",original.roughness)
				dyed.set_shader_parameter("metalness_base",original.metallic)
				dyed.set_shader_parameter("dye_role",["skin","hair","cloth"].find(material_role))
				dyed.set_shader_parameter("is_eye",str(mesh.name)=="Eyes")
				material = dyed
			else:
				# Unsupported material types fail visibly during asset validation.
				continue
			mesh.set_meta("saltbound_dyed_%d" % surface,material)
			if has_override: mesh.material_override = material
			else: mesh.set_surface_override_material(surface,material)
			_materials.append({"material":material,"role":material_role})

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
	_mantle_material.shader = DYE_SHADER
	_mantle_material.set_shader_parameter("has_base",false)
	_mantle_material.set_shader_parameter("dye_role",2)
	_mantle_material.set_shader_parameter("is_mantle",true)
	_mantle_material.set_shader_parameter("mantle_width",1.0 if _loaded_body==0 else .91)
	cloth.material_override = _mantle_material
	_materials.append({"material":_mantle_material,"role":"cloth"})
	_render_meshes.append(cloth)

func _mantle_point(uv: Vector2) -> Vector3:
	# Keep in step with mantle_surface() in character_dye.gdshader.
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
		var color: Color = skin if str(record.role)=="skin" else hair if str(record.role)=="hair" else dye
		material.set_shader_parameter("dye_color",color)
	if regalia != null: regalia.material("cowl").set_shader_parameter("tint",dye.lerp(Color(.42,.40,.36),.30)*1.5)
	var style: int = posmod(int(appearance.get("style",0)),4)
	for node: Node3D in _hair_nodes:
		var slot: int = int(node.get_meta("saltbound_style",-1))
		node.visible = slot < 0 or slot == style

func set_weapon_visible(value: bool) -> void:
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
