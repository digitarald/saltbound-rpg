extends RefCounted
## Dresses the authored, animated body in forged regalia. Pieces are modelled in
## the rig's rest pose, so binding one is only an inverse of that bone's rest.
const Kit = preload("res://scripts/nacre/kit.gd")
const FOLDER := "res://assets/nacre/regalia/"
# layer, tile, tint, patina amount, wear, metal, gloss, iridescence
const RELICS := {
	"bronze": [8, .55, "ffd9a0", .35, .75, 1.0, .10, 0.0],
	"chain": [8, .40, "b9a07c", .60, .55, 1.0, .02, 0.0],
	"edge": [8, .60, "fff0d2", .06, .55, 1.0, .26, 0.0],
	"verdigris": [8, .45, "b7c4a4", 1.0, .42, .9, -.02, 0.0],
	"nacre": [4, .70, "e2dacb", .30, .30, .15, .22, .34],
	"coral": [4, .22, "f3d9c4", .35, .35, 0.0, -.08, .12],
	"barnacle": [4, .15, "b9b7a2", .55, .5, 0.0, -.2, 0.0],
	"leather": [11, .35, "5a3d29", .25, .35, 0.0, -.02, 0.0],
	"cowl": [11, .28, "8f8f8f", 0.0, .1, 0.0, -.10, 0.0],
	"void": [3, .5, "06090b", 0.0, 0.0, 0.0, -.2, 0.0],
}
const DRAPES := {
	"peplos": ["d8d2c4", "0d5a60", .46, .30, .050],
	"peplos_over": ["e4dfd2", "3a9a98", .92, .22, .030],
	"shroud": ["2b3d40", "0b3a42", .55, .62, .060],
	"kelp": ["3f1f1a", "1d2f22", .75, .50, .018],
}
var glow_materials: Array[ShaderMaterial] = []
var materials: Array[ShaderMaterial] = []
var drapes: Array[ShaderMaterial] = []
var glow := Color("2fd8c6")
var travel := 0.0
## Lets one forged piece appear in another culture's metal.
var aliases: Dictionary = {}
var _cache: Dictionary = {}
var _drop := 0.0
var _gone := 0.0

func material(id: String) -> ShaderMaterial:
	id = aliases.get(id, id)
	if _cache.has(id): return _cache[id]
	Kit.prepare()
	var m := ShaderMaterial.new()
	if DRAPES.has(id):
		var d: Array = DRAPES[id]
		m.shader = load("res://assets/shaders/drape.gdshader")
		m.set_shader_parameter("upper", Color(d[0]))
		m.set_shader_parameter("lower", Color(d[1]))
		m.set_shader_parameter("turn", d[2])
		m.set_shader_parameter("tatter", d[3])
		m.set_shader_parameter("sway", d[4])
		m.set_meta("sway", d[4])
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("glow_energy", .10 if id == "kelp" else .5)
		drapes.append(m)
		glow_materials.append(m)
	else:
		var lit := id in ["heart", "pearl"]
		var r: Array = RELICS.nacre if lit else RELICS.get(id, RELICS.bronze)
		m.shader = load("res://assets/shaders/relic.gdshader")
		m.set_shader_parameter("surface_a", Kit.surface_a)
		m.set_shader_parameter("surface_b", Kit.surface_b)
		for pair in [["layer_id", float(r[0])], ["tile", r[1]], ["tint", Color(r[2])], ["patina_amount", r[3]], ["wear", r[4]], ["metal", r[5]], ["gloss", r[6]], ["iridescence", r[7]]]: m.set_shader_parameter(pair[0], pair[1])
		if id in ["nacre", "coral", "barnacle", "leather", "cowl"]: m.set_shader_parameter("wear_tint", Color("f6eee0") if id != "leather" and id != "cowl" else Color("8a6242"))
		if id in ["nacre", "coral"]: m.set_shader_parameter("patina", Color("31504c"))
		if lit:
			m.set_shader_parameter("glow", glow)
			m.set_shader_parameter("glow_energy", 2.6 if id == "heart" else 1.2)
			glow_materials.append(m)
	materials.append(m)
	_cache[id] = m
	return m

func bind(character: Node3D, piece: String, bone: String) -> MeshInstance3D:
	var skeleton: Skeleton3D = character.skeleton
	var index := skeleton.find_bone(bone)
	var socket := BoneAttachment3D.new()
	socket.bone_name = bone
	skeleton.add_child(socket)
	var node := mesh(piece)
	node.transform = skeleton.get_bone_global_rest(index).affine_inverse()
	socket.add_child(node)
	return node

## Swap whatever the authored hand socket holds for a forged weapon.
func wield(character: Node3D, piece: String) -> MeshInstance3D:
	var holder: Node3D = character.sword.get_parent()
	for child in holder.get_children(): (child as Node3D).visible = false
	var node := mesh(piece)
	holder.add_child(node)
	return node

func mesh(piece: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = piece.to_pascal_case()
	node.mesh = load(FOLDER + piece + ".res")
	for s in node.mesh.get_surface_count(): node.set_surface_override_material(s, material((node.mesh as ArrayMesh).surface_get_name(s)))
	node.extra_cull_margin = .4
	# Object metadata is released last, after the renderer drops its instance.
	node.set_meta("retained", materials.duplicate())
	return node

func statue(character: Node3D, stone: Color, vein: Color, grime: Color, amounts: Array, carved_hair := false) -> void:
	for node: Node in character.model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var id := str(part.name)
		var role := str(part.get_meta("saltbound_role", ""))
		if part.get_parent() is BoneAttachment3D and id == "TravelMantle": part.visible = false; continue
		if role == "weapon" or "Hood" in id or id == "Eyebrows" or "Pauldron" in id: part.visible = false; part.set_meta("retired", true); continue
		if role == "hair" or role == "stone":
			part.visible = carved_hair and role == "stone"
			if not part.visible: continue
		if part.mesh == null: continue
		for s in part.mesh.get_surface_count():
			var source: StandardMaterial3D = null
			var sources: Array = part.get_meta("saltbound_source_materials", [])
			if s < sources.size() and sources[s] is StandardMaterial3D: source = sources[s]
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/statue.gdshader")
			if source:
				m.set_shader_parameter("base_map", source.albedo_texture)
				m.set_shader_parameter("normal_map", source.normal_texture)
				m.set_shader_parameter("has_normal", source.normal_texture != null)
			elif role == "skin":
				var living := part.get_active_material(s) as ShaderMaterial
				m.set_shader_parameter("base_map", living.get_shader_parameter("color_map"))
				m.set_shader_parameter("normal_map", living.get_shader_parameter("detail_map"))
				m.set_shader_parameter("has_normal", true)
				m.set_shader_parameter("skin_page", true)
			m.set_shader_parameter("stone", stone)
			m.set_shader_parameter("vein", vein)
			m.set_shader_parameter("grime", grime)
			m.set_shader_parameter("glow", glow)
			m.set_shader_parameter("crack_amount", amounts[0])
			m.set_shader_parameter("grime_amount", amounts[1])
			m.set_shader_parameter("gloss", amounts[2])
			m.set_shader_parameter("mist_from", amounts[3])
			m.set_shader_parameter("mist_to", amounts[4])
			if id == "Eyes":
				m.set_shader_parameter("stone", glow)
				m.set_shader_parameter("crack_scale", .01)
				m.set_shader_parameter("flash", 2.2)
			else: materials.append(m)
			glow_materials.append(m)
			part.set_meta("living_%d" % s, m)
			# Retain replaced materials: deferred renderer updates may still name them.
			part.set_meta("prior_%d" % s, [part.material_override, part.get_surface_override_material(s)])
			part.material_override = null
			part.set_surface_override_material(s, m)

func set_glow(color: Color) -> void:
	glow = color
	for m in glow_materials: m.set_shader_parameter("glow", color)

func set_flash(value: float) -> void:
	for m in materials: m.set_shader_parameter("flash", value)

func set_travel(value: float) -> void:
	travel = value
	for m in drapes: m.set_shader_parameter("travel", value)

func set_still(quiet: bool) -> void:
	for m in drapes: m.set_shader_parameter("sway", 0.0 if quiet else float(m.get_meta("sway", .04)))

## The mist sits at a height on the standing body. When she kneels it follows,
## a hand higher, so a bent knee never shows through the skirt.
func set_drop(metres: float) -> void:
	metres = maxf(metres - .17, 0.0)
	if absf(metres - _drop) < .004: return
	_drop = metres
	_shape_mist()

## 0 present, 1 gone: stone thins from the ground up and the metal goes with it.
func dissolve(amount: float) -> void:
	_gone = amount
	_shape_mist()
	for m in materials + glow_materials:
		if not m.shader.resource_path.ends_with("statue.gdshader"): m.set_shader_parameter("camera_visibility", 1.0 - smoothstep(.10, .85, amount))

func _shape_mist() -> void:
	# Eyes glow without belonging to the stone, so both lists are needed.
	for m in materials + glow_materials:
		if not m.shader.resource_path.ends_with("statue.gdshader"): continue
		if not m.has_meta("mist"): m.set_meta("mist", [m.get_shader_parameter("mist_from"), m.get_shader_parameter("mist_to")])
		var rest: Array = m.get_meta("mist")
		m.set_shader_parameter("mist_from", lerpf(rest[0] - _drop, 2.1, _gone))
		m.set_shader_parameter("mist_to", maxf(lerpf(rest[1] - _drop, 2.5, _gone), .02))
