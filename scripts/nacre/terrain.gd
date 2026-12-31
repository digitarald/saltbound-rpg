extends RefCounted
## Builds chunked terrain from the forged heightfield. Density is chosen from
## each chunk's distance to the playable ground, which the camera never leaves.
const Topography = preload("res://content/topography.gd")
const CHUNK := 32
const N := Topography.SIZE
const CELL := Topography.CELL
const PLAY := Rect2(-33.0, -60.0, 66.0, 110.0)

static func build(parent: Node3D, surface_a: Texture2DArray, surface_b: Texture2DArray) -> ShaderMaterial:
	var h := Topography.samples()
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/terrain.gdshader")
	material.set_shader_parameter("surface_a", surface_a)
	material.set_shader_parameter("surface_b", surface_b)
	material.set_shader_parameter("macro_normal", load("res://assets/nacre/terrain_normal.png"))
	material.set_shader_parameter("splat_map", load("res://assets/nacre/terrain_splat.png"))
	material.set_shader_parameter("light_map", load("res://assets/nacre/terrain_light.png"))
	var root := Node3D.new()
	root.name = "Terrain"
	parent.add_child(root)
	for cj in range(0, N - 1, CHUNK):
		for ci in range(0, N - 1, CHUNK):
			var center := Topography.ORIGIN + Vector2(ci + CHUNK * 0.5, cj + CHUNK * 0.5) * CELL
			var gap := _distance(PLAY, center)
			var step := 1 if gap < 12.0 else (2 if gap < 60.0 else 4)
			var mesh := _chunk(h, ci, cj, step)
			if mesh == null: continue
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gap < 12.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
	_collision(root, h)
	return material

static func _distance(rect: Rect2, p: Vector2) -> float:
	var q := p.clamp(rect.position, rect.end)
	return p.distance_to(q)

static func _chunk(h: PackedFloat32Array, ci: int, cj: int, step: int) -> ArrayMesh:
	var side := CHUNK / step + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	var highest := -99.0
	var index := 0
	for j in side:
		var gj := cj + j * step
		var row := gj * N
		var up := maxi(gj - step, 0) * N
		var down := mini(gj + step, N - 1) * N
		var z := Topography.ORIGIN.y + gj * CELL
		for i in side:
			var gi := ci + i * step
			var y := h[row + gi]
			highest = maxf(highest, y)
			vertices[index] = Vector3(Topography.ORIGIN.x + gi * CELL, y, z)
			normals[index] = Vector3(h[row + maxi(gi - step, 0)] - h[row + mini(gi + step, N - 1)], 2.0 * step * CELL, h[up + gi] - h[down + gi]).normalized()
			index += 1
	if highest < Topography.SEA_LEVEL - 5.0: return null
	var indices := PackedInt32Array()
	for j in side - 1:
		for i in side - 1:
			var a := j * side + i
			indices.append_array(PackedInt32Array([a, a + 1, a + side, a + 1, a + side + 1, a + side]))
	# Skirts hide hairline seams where neighbouring densities meet.
	for edge in 4:
		var first := vertices.size()
		for k in side:
			var source: int = [k, (side - 1) * side + k, k * side, k * side + side - 1][edge]
			vertices.append(vertices[source] - Vector3(0, 0.7 * step, 0))
			normals.append(normals[source])
			if k == 0: continue
			var before: int = [k - 1, (side - 1) * side + k - 1, (k - 1) * side, (k - 1) * side + side - 1][edge]
			var a := before; var b := source; var c := first + k - 1; var d := first + k
			if edge == 0 or edge == 3: indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
			else: indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func _collision(root: Node3D, h: PackedFloat32Array) -> void:
	var i0 := int((PLAY.position.x - Topography.ORIGIN.x) / CELL)
	var i1 := int((PLAY.end.x - Topography.ORIGIN.x) / CELL)
	var j0 := int((PLAY.position.y - Topography.ORIGIN.y) / CELL)
	var j1 := int((PLAY.end.y - Topography.ORIGIN.y) / CELL)
	var faces := PackedVector3Array()
	faces.resize((i1 - i0) * (j1 - j0) * 6)
	var at := 0
	for j in range(j0, j1):
		var z := Topography.ORIGIN.y + j * CELL
		for i in range(i0, i1):
			var x := Topography.ORIGIN.x + i * CELL
			var row := j * N + i
			var a := Vector3(x, h[row], z)
			var b := Vector3(x + CELL, h[row + 1], z)
			var c := Vector3(x, h[row + N], z + CELL)
			faces[at] = a; faces[at + 1] = b; faces[at + 2] = c
			faces[at + 3] = b; faces[at + 4] = Vector3(x + CELL, h[row + N + 1], z + CELL); faces[at + 5] = c
			at += 6
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	root.add_child(body)
