extends MeshInstance3D
## A camera-following polar grid: dense waves nearby, a true horizon far away.
const Topography = preload("res://content/topography.gd")

func _ready() -> void:
	name = "Ocean"
	mesh = _grid()
	extra_cull_margin = 2000.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/ocean.gdshader")
	material.set_shader_parameter("water_detail", load("res://assets/nacre/water_detail.png"))
	var heights := (load("res://assets/nacre/height.res") as Image).duplicate() as Image
	heights.convert(Image.FORMAT_RH)
	material.set_shader_parameter("height_map", ImageTexture.create_from_image(heights))
	material_override = material
	position.y = Topography.SEA_LEVEL

## Metres above the ordinary sea, set by scripts/nacre/aftermath.gd.
var rise := 0.0

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera: position = Vector3(snappedf(camera.global_position.x, 0.5), Topography.SEA_LEVEL + rise, snappedf(camera.global_position.z, 0.5))

static func _grid() -> ArrayMesh:
	const RINGS := 120
	const SECTORS := 160
	var vertices := PackedVector3Array([Vector3.ZERO])
	var indices := PackedInt32Array()
	for r in RINGS:
		var t := float(r + 1) / RINGS
		var radius := 34.0 * t + 2600.0 * pow(t, 7.0)
		for s in SECTORS:
			var a := TAU * (s + (r % 2) * 0.5) / SECTORS
			vertices.append(Vector3(cos(a) * radius, 0, sin(a) * radius))
	for s in SECTORS:
		indices.append_array(PackedInt32Array([0, 1 + s, 1 + (s + 1) % SECTORS]))
	for r in RINGS - 1:
		for s in SECTORS:
			var a := 1 + r * SECTORS + s
			var b := 1 + r * SECTORS + (s + 1) % SECTORS
			indices.append_array(PackedInt32Array([a, a + SECTORS, b + SECTORS, a, b + SECTORS, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
