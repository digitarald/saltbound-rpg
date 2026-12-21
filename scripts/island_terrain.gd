extends RefCounted
## A shared-vertex lattice follows the existing coastline exactly. The returned
## mesh is the sole source for both rendering and create_trimesh_shape().
const Topography = preload("res://content/topography.gd")

static func mesh(edge: PackedVector2Array, radial_steps: int = 128, subdivisions_per_edge: int = 4) -> ArrayMesh:
	assert(edge.size() >= 3, "Island terrain needs a closed coastline with at least three points.")
	assert(radial_steps >= 1 and subdivisions_per_edge >= 1, "Terrain subdivisions must be positive.")
	var center := Vector2.ZERO
	for point in edge:
		center += point
	center /= float(edge.size())
	var rim := PackedVector2Array()
	for index in edge.size():
		for subdivision in subdivisions_per_edge:
			rim.append(edge[index].lerp(edge[(index + 1) % edge.size()], float(subdivision) / float(subdivisions_per_edge)))
	# Consistent winding makes the visible surface and the trimesh's collision
	# faces point upward, including outlines supplied in the reverse order.
	if Geometry2D.is_polygon_clockwise(rim):
		rim.reverse()
	var sectors := rim.size()
	var vertex_count := 1 + sectors * radial_steps
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	vertices.resize(vertex_count)
	normals.resize(vertex_count)
	uvs.resize(vertex_count)
	_write_vertex(0, center, vertices, normals, uvs)
	for ring_index in radial_steps:
		var radius := float(ring_index + 1) / float(radial_steps)
		for sector in sectors:
			_write_vertex(1 + ring_index * sectors + sector, center.lerp(rim[sector], radius), vertices, normals, uvs)
	var indices := PackedInt32Array()
	for sector in sectors:
		var next := (sector + 1) % sectors
		indices.append_array(PackedInt32Array([0, 1 + sector, 1 + next]))
	for ring_index in range(1, radial_steps):
		var inner := 1 + (ring_index - 1) * sectors
		var outer := 1 + ring_index * sectors
		for sector in sectors:
			var next := (sector + 1) % sectors
			indices.append_array(PackedInt32Array([inner + sector, outer + sector, outer + next, inner + sector, outer + next, inner + next]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

static func path_strip(a: Vector3, b: Vector3, width: float) -> ArrayMesh:
	# Width is the full strip width. Absolute world coordinates let road backs
	# share the terrain sampler without tilted boxes cutting through the rises.
	var start := Vector2(a.x, a.z)
	var finish := Vector2(b.x, b.z)
	var direction := finish - start
	assert(direction.length() > 0.001 and width > 0.0, "Path strips need a positive length and width.")
	var rows := maxi(1, int(ceil(direction.length() / 0.3)))
	var columns := maxi(1, int(ceil(width / 0.3)))
	var sideways := Vector2(direction.y, -direction.x).normalized()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var vertex_count := (rows + 1) * (columns + 1)
	vertices.resize(vertex_count)
	normals.resize(vertex_count)
	uvs.resize(vertex_count)
	for row in range(rows + 1):
		for column in range(columns + 1):
			var point := start.lerp(finish, float(row) / float(rows)) + sideways * (float(column) / float(columns) - 0.5) * width
			var index := row * (columns + 1) + column
			_write_vertex(index, point, vertices, normals, uvs)
			vertices[index].y += 0.003
	var indices := PackedInt32Array()
	for row in rows:
		for column in columns:
			var first := row * (columns + 1) + column
			var next_row := first + columns + 1
			indices.append_array(PackedInt32Array([first, first + 1, next_row, first + 1, next_row + 1, next_row]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

static func _write_vertex(index: int, point: Vector2, vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array) -> void:
	vertices[index] = Vector3(point.x, Topography.BASE_Y + Topography.height_at(point.x, point.y), point.y)
	normals[index] = Topography.normal_at(point.x, point.y)
	uvs[index] = point * 0.5
