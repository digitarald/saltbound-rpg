extends RefCounted
## Loads forged meshes and binds their named surfaces to shared materials.
const Topography = preload("res://content/topography.gd")
# name: [layer, tile metres, tint, relief, metal, wear, grime, moss, uv-mapped]
const SURFACES := {
	"rock": [3, 3.4, "f2ebdd", 1.25, 0.0, 0.18, 0.45, 0.65, false],
	"marble": [4, 2.0, "f3ecdd", 0.9, 0.0, 0.40, 0.75, 0.22, false],
	"tread": [4, 2.0, "f3ecdd", 0.9, 0.0, 0.40, 0.75, 0.22, false],
	"limestone": [4, 1.7, "d9ccb2", 1.1, 0.0, 0.42, 0.80, 0.40, false],
	"plaster": [5, 2.6, "f6f0e4", 0.9, 0.0, 0.25, 0.60, 0.0, false],
	"timber": [6, 1.7, "e3cca8", 0.8, 0.0, 0.35, 0.45, 0.0, true],
	"timber_dark": [6, 1.7, "bd9a78", 0.8, 0.0, 0.30, 0.45, 0.0, true],
	"paint_blue": [6, 1.7, "5fb0d6", 0.5, 0.0, 0.60, 0.35, 0.0, true],
	"terracotta": [7, 1.1, "e8b496", 1.0, 0.0, 0.35, 0.70, 0.12, false],
	"bronze": [8, 0.9, "e7c98f", 0.8, 1.0, 0.45, 0.70, 0.0, false],
	"masonry": [9, 2.3, "ece2cd", 1.35, 0.0, 0.10, 0.60, 0.40, false],
	"bark": [10, 1.0, "b5a690", 1.4, 0.0, 0.0, 0.35, 0.10, true],
	"cloth": [11, 0.55, "ffffff", 0.7, 0.0, 0.0, 0.45, 0.0, false],
	"iron": [8, 0.8, "4a4640", 0.6, 0.7, 0.2, 0.60, 0.0, false],
	"dome": [5, 2.2, "3f7fa8", 0.8, 0.0, 0.55, 0.50, 0.0, false],
	"awning": [11, 0.5, "d8cbb0", 0.7, 0.0, 0.0, 0.40, 0.0, false],
	"sail": [11, 0.6, "e9dcc0", 0.8, 0.0, 0.0, 0.35, 0.0, false],
	"canvas": [11, 0.35, "c9682f", 0.9, 0.0, 0.1, 0.55, 0.0, false],
	"blanket": [11, 0.4, "5f8272", 1.0, 0.0, 0.0, 0.45, 0.0, false],
	"leather": [5, 0.4, "5b3a24", 0.8, 0.0, 0.3, 0.55, 0.0, false],
	"rope": [11, 0.10, "a58f68", 1.4, 0.0, 0.0, 0.45, 0.0, false],
	"paper": [5, 0.6, "f0dfb4", 0.4, 0.0, 0.0, 0.25, 0.0, false],
	"wax": [7, 0.4, "b3382a", 0.4, 0.0, 0.0, 0.20, 0.0, false],
	"fruit_a": [7, 0.3, "e2902c", 0.3, 0.0, 0.0, 0.25, 0.0, false],
	"fruit_b": [7, 0.3, "8f2f3b", 0.3, 0.0, 0.0, 0.25, 0.0, false],
	"fruit_c": [7, 0.3, "8b9a3a", 0.3, 0.0, 0.0, 0.25, 0.0, false],
	"gravel": [1, 1.8, "e6dcc8", 1.0, 0.0, 0.0, 0.35, 0.20, false],
}
static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}
static var surface_a: Texture2DArray
static var surface_b: Texture2DArray

static func prepare() -> void:
	if surface_a: return
	surface_a = load("res://assets/nacre/surface_a.res").texture()
	surface_b = load("res://assets/nacre/surface_b.res").texture()

static func material(id: String, tint: Color = Color.TRANSPARENT) -> Material:
	var key := id + (tint.to_html() if tint.a > 0.0 else "")
	if _materials.has(key): return _materials[key]
	prepare()
	var m := ShaderMaterial.new()
	if id == "foliage":
		m.shader = load("res://assets/shaders/foliage.gdshader")
		m.set_shader_parameter("atlas_a", load("res://assets/nacre/foliage_a.png"))
		m.set_shader_parameter("atlas_b", load("res://assets/nacre/foliage_b.png"))
	elif id == "undergrowth":
		m = (material("foliage") as ShaderMaterial).duplicate()
		m.set_shader_parameter("trample", 1.0)
	elif id == "lamp":
		var lamp := StandardMaterial3D.new()
		lamp.albedo_color = Color("ffd9a0")
		lamp.emission_enabled = true
		lamp.emission = Color("ffb765")
		lamp.emission_energy_multiplier = 3.2
		_materials[key] = lamp
		return lamp
	elif id == "grass":
		m.shader = load("res://assets/shaders/grass.gdshader")
	else:
		var s: Array = SURFACES.get(id, SURFACES["limestone"])
		m.shader = load("res://assets/shaders/%s.gdshader" % ("surface_lens" if id in ["bark", "tread"] else "surface"))
		if id == "bark":
			m.set_shader_parameter("lens_near", 1.1)
			m.set_shader_parameter("lens_far", 3.4)
		m.set_shader_parameter("surface_a", surface_a)
		m.set_shader_parameter("surface_b", surface_b)
		m.set_shader_parameter("layer_id", float(s[0]))
		m.set_shader_parameter("tile", s[1])
		m.set_shader_parameter("tint", tint if tint.a > 0.0 else Color(s[2]))
		m.set_shader_parameter("relief", s[3])
		m.set_shader_parameter("metal", s[4])
		m.set_shader_parameter("wear", s[5])
		m.set_shader_parameter("grime", s[6])
		m.set_shader_parameter("moss", s[7])
		m.set_shader_parameter("use_uv", s[8])
		if id in ["bronze", "iron"]: m.set_shader_parameter("wear_tint", Color("f4dca6"))
		elif id == "paint_blue": m.set_shader_parameter("wear_tint", Color("b9ab92"))
		elif id.begins_with("timber"): m.set_shader_parameter("wear_tint", Color("c5b495"))
		elif id == "dome": m.set_shader_parameter("wear_tint", Color("dfe6e4"))
		elif id == "terracotta": m.set_shader_parameter("wear_tint", Color("e9c3a2"))
	_materials[key] = m
	return m

static func has(path: String) -> bool:
	return ResourceLoader.exists("res://assets/nacre/%s.res" % path)

static func mesh(path: String, swaps: Dictionary = {}) -> ArrayMesh:
	var key := path + str(swaps)
	if _meshes.has(key): return _meshes[key]
	var result: ArrayMesh = load("res://assets/nacre/%s.res" % path)
	if not swaps.is_empty(): result = result.duplicate()
	for i in result.get_surface_count():
		var id := result.surface_get_name(i)
		var swap: Variant = swaps.get(id, id)
		result.surface_set_material(i, swap if swap is Material else material(swap))
	_meshes[key] = result
	return result

## One placed object. LOD files are optional; `ranges` are their switch distances.
static func place(parent: Node3D, path: String, at: Transform3D, ranges: Array = [], swaps: Dictionary = {}, shadow := true) -> Node3D:
	var levels: Array[String] = []
	if has(path): levels.append(path)
	else:
		for i in 3:
			if has("%s_lod%d" % [path, i]): levels.append("%s_lod%d" % [path, i])
	if levels.is_empty():
		push_error("Missing forged mesh " + path)
		return null
	var root := Node3D.new()
	root.name = path.get_file().to_pascal_case()
	root.transform = at
	for i in levels.size():
		var node := MeshInstance3D.new()
		node.mesh = mesh(levels[i], swaps)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if levels.size() > 1 and not ranges.is_empty():
			if i > 0: node.visibility_range_begin = ranges[i - 1]
			if i < levels.size() - 1: node.visibility_range_end = ranges[mini(i, ranges.size() - 1)]
		root.add_child(node)
	parent.add_child(root)
	return root

## Many copies in one draw. Transforms are parent-space; bounds are explicit.
static func scatter(parent: Node3D, path: String, transforms: Array, range_begin := 0.0, range_end := 0.0, shadow := false, swaps: Dictionary = {}, custom: Array = []) -> MultiMeshInstance3D:
	if transforms.is_empty(): return null
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = not custom.is_empty()
	multi.mesh = mesh(path, swaps)
	multi.instance_count = transforms.size()
	var local := multi.mesh.get_aabb()
	var center := Vector3.ZERO
	for t: Transform3D in transforms: center += t.origin
	center /= transforms.size()
	var bounds := AABB()
	for i in transforms.size():
		var t: Transform3D = transforms[i]
		t.origin -= center
		multi.set_instance_transform(i, t)
		if not custom.is_empty(): multi.set_instance_custom_data(i, custom[i])
		var box := t * local
		bounds = box if i == 0 else bounds.merge(box)
	multi.custom_aabb = bounds.grow(0.4)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.position = center
	node.visibility_range_begin = range_begin
	node.visibility_range_end = range_end
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The dummy renderer cannot read instances back; headless checks use these.
	if DisplayServer.get_name() == "headless": node.set_meta("placements", transforms)
	node.set_meta("asset", path)
	parent.add_child(node)
	return node

static func ground(x: float, z: float, sink := 0.0, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3(x, Topography.surface(x, z) - sink, z))
