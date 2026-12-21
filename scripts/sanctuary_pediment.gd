extends RefCounted
## A deep stone pediment with carved mouldings and restrained bronze relief.
## All geometry is local to `at`; no world helpers or collision are involved.

static func build(parent: Node3D, at: Vector3) -> Node3D:
	var pediment := Node3D.new()
	pediment.name = "SanctuaryPediment"
	pediment.position = at
	parent.add_child(pediment)
	var limestone := _stone(Color("b8b09a"), 0.60, 0.44)
	var edge_stone := _stone(Color("d1c4a5"), 0.51, 0.27)
	var recess_stone := _stone(Color("9e987e"), 0.43, 0.32)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("ab9160")
	bronze.metallic = 0.66
	bronze.roughness = 0.47
	var patina := StandardMaterial3D.new()
	patina.albedo_color = Color("64877d")
	patina.metallic = 0.42
	patina.roughness = 0.69
	var triangle := PackedVector2Array([Vector2(-7.2,7.15), Vector2(0,9.8), Vector2(7.2,7.15)])
	_mesh(pediment, _beveled_prism(triangle, -.72, .27), Vector3.ZERO, limestone)
	# A slightly recessed inset sits behind the projecting moulding. Its warmer
	# stone gives the relief a quiet field instead of a large blank white face.
	var inset := PackedVector2Array([Vector2(-5.95,7.48),Vector2(0,9.43),Vector2(5.95,7.48)])
	_mesh(pediment, _beveled_prism(inset,.265,.295), Vector3.ZERO, recess_stone)
	_box(pediment,Vector3(0,7.15,.04),Vector3(14.85,.28,1.95),.065,edge_stone)
	_box(pediment,Vector3(0,7.34,.08),Vector3(14.55,.14,1.76),.044,limestone)
	_box(pediment,Vector3(0,6.99,.12),Vector3(14.24,.075,1.66),.025,recess_stone)
	# Small rounded dentils catch contact shadows without hanging into the mural.
	for index in 35:
		var x := -6.80 + float(index)*.4
		_box(pediment,Vector3(x,7.015,.83),Vector3(.18,.17,.26),.026,edge_stone)
	# The three stepped profiles have real depth, softly rolled exposed edges,
	# and a narrow lower reveal that continues around both sloping sides.
	for side in [-1.0,1.0]:
		var a := Vector3(side*7.27,7.24,.30)
		var b := Vector3(0,9.91,.30)
		_moulding(pediment,a,b,.24,.64,.055,edge_stone)
		_moulding(pediment,a+Vector3(0,-.13,.13),b+Vector3(0,-.13,.13),.105,.33,.035,limestone)
		_moulding(pediment,a+Vector3(0,.11,-.02),b+Vector3(0,.11,-.02),.085,.74,.028,limestone)
	# Solar disc: shallow hammered bronze with a quiet patinated inner seal.
	var seal := CylinderMesh.new()
	seal.top_radius=.39
	seal.bottom_radius=.39
	seal.height=.032
	seal.radial_segments=64
	var solar := _mesh(pediment,seal,Vector3(0,8.50,.328),bronze)
	solar.rotation.x=PI*.5
	var inset_seal := CylinderMesh.new()
	inset_seal.top_radius=.285
	inset_seal.bottom_radius=.285
	inset_seal.height=.018
	inset_seal.radial_segments=64
	var inner := _mesh(pediment,inset_seal,Vector3(0,8.50,.351),patina)
	inner.rotation.x=PI*.5
	var ring := TorusMesh.new()
	ring.inner_radius=.427
	ring.outer_radius=.451
	ring.rings=64
	ring.ring_segments=10
	var halo := _mesh(pediment,ring,Vector3(0,8.50,.35),bronze)
	halo.rotation.x=PI*.5
	for ray in 20:
		var angle := float(ray)/20.0*TAU
		var radial := Vector3(cos(angle),sin(angle),0)
		var from := Vector3(0,8.50,.35)+radial*.50
		var to := Vector3(0,8.50,.35)+radial*(.70 if ray%2==0 else .62)
		_tube(pediment,[from,to],.017,bronze,10)
	# Three winding tides lead toward the solar seal. Every line is a rounded
	# shallow relief, not a texture overlay, and follows the same calm rhythm.
	for band in 3:
		var wave: Array[Vector3] = []
		for index in range(145):
			var x := -5.4+float(index)*10.8/144.0
			var y := 7.55+float(band)*.13+sin(x*2.7+float(band)*.40)*.045
			wave.append(Vector3(x,y,.334))
		_tube(pediment,wave,.016 if band==1 else .013,bronze if band==1 else patina,8)
	# A carved pearl at the crown resolves the two overlapping roof mouldings.
	var crown := SphereMesh.new()
	crown.radius=.12
	crown.height=.24
	crown.radial_segments=32
	crown.rings=16
	_mesh(pediment,crown,Vector3(0,9.96,.39),edge_stone)
	return pediment

static func _stone(tint: Color, scale: float, relief: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader=load("res://assets/world_limestone.gdshader")
	material.set_shader_parameter("stone_albedo",load("res://assets/materials/rock_wall_02/basecolor.jpg"))
	material.set_shader_parameter("stone_normal",load("res://assets/materials/rock_wall_02/normal_gl.jpg"))
	material.set_shader_parameter("stone_roughness",load("res://assets/materials/rock_wall_02/roughness.jpg"))
	material.set_shader_parameter("stone_tint",tint)
	material.set_shader_parameter("texture_scale",scale)
	material.set_shader_parameter("normal_strength",relief)
	material.set_shader_parameter("weathering",.30)
	return material

static func _mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh=shape
	instance.material_override=material
	instance.position=at
	parent.add_child(instance)
	return instance

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var vertices := [a,b,c] if (b-a).cross(c-a).dot(outward)<0 else [a,c,b]
	for point: Vector3 in vertices:
		surface.set_normal(outward.normalized())
		surface.set_uv(Vector2(point.x,point.y))
		surface.add_vertex(point)

static func _beveled_prism(outline: PackedVector2Array, rear: float, front: float) -> ArrayMesh:
	var center := (outline[0]+outline[1]+outline[2])/3.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bevel := minf((front-rear)*.20,.065)
	var back: Array[Vector3] = []
	var back_edge: Array[Vector3] = []
	var face_edge: Array[Vector3] = []
	var face: Array[Vector3] = []
	for point in outline:
		var inset := point.lerp(center,.025)
		back.append(Vector3(inset.x,inset.y,rear))
		back_edge.append(Vector3(point.x,point.y,rear+bevel))
		face_edge.append(Vector3(point.x,point.y,front-bevel))
		face.append(Vector3(inset.x,inset.y,front))
	_triangle(surface,back[0],back[1],back[2],Vector3.FORWARD)
	_triangle(surface,face[0],face[1],face[2],Vector3.BACK)
	var loops := [back,back_edge,face_edge,face]
	for ring in 3:
		for index in 3:
			var next := (index+1)%3
			var a: Vector3=loops[ring][index]
			var b: Vector3=loops[ring][next]
			var c: Vector3=loops[ring+1][next]
			var d: Vector3=loops[ring+1][index]
			var normal := (b-a).cross(c-a).normalized()
			var away := (a+b+c+d)*.25-Vector3(center.x,center.y,(front+rear)*.5)
			if normal.dot(away)<0: normal=-normal
			_triangle(surface,a,b,c,normal)
			_triangle(surface,a,c,d,normal)
	return surface.commit()

static func _moulding(parent: Node3D, from: Vector3, to: Vector3, height: float, depth: float, radius: float, material: Material) -> void:
	var beam := _box(parent,(from+to)*.5,Vector3(from.distance_to(to),height,depth),radius,material)
	beam.rotation.z=atan2(to.y-from.y,to.x-from.x)

static func _box(parent: Node3D, at: Vector3, size: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var half := size*.5
	var r := minf(radius,minf(half.x,minf(half.y,half.z))*.94)
	var core_size := half-Vector3.ONE*r
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		var us := [-half[u],-half[u]+r*.22,-half[u]+r*.65,-half[u]+r,half[u]-r,half[u]-r*.65,half[u]-r*.22,half[u]]
		var vs := [-half[v],-half[v]+r*.22,-half[v]+r*.65,-half[v]+r,half[v]-r,half[v]-r*.65,half[v]-r*.22,half[v]]
		for side in [-1.0,1.0]:
			for row in range(vs.size()-1):
				for column in range(us.size()-1):
					var points: Array[Vector3] = []
					var normals: Array[Vector3] = []
					for corner in [Vector2i(column,row),Vector2i(column+1,row),Vector2i(column+1,row+1),Vector2i(column,row+1)]:
						var point := Vector3.ZERO
						point[axis]=half[axis]*side
						point[u]=us[corner.x]
						point[v]=vs[corner.y]
						var core := point.clamp(-core_size,core_size)
						var normal := (point-core).normalized()
						points.append(core+normal*r)
						normals.append(normal)
					for tri in [[0,1,2],[0,2,3]]:
						var order: Array=tri if side<0 else [tri[0],tri[2],tri[1]]
						for index: int in order:
							surface.set_normal(normals[index])
							surface.set_uv(Vector2(points[index][u],points[index][v]))
							surface.add_vertex(points[index])
	return _mesh(parent,surface.commit(),at,material)

static func _tube(parent: Node3D, points: Array[Vector3], radius: float, material: Material, sides: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(points.size()-1):
		var along := (points[index+1]-points[index]).normalized()
		var side := along.cross(Vector3.BACK).normalized()
		var depth := along.cross(side).normalized()
		for sector in sides:
			var a := float(sector)/float(sides)*TAU
			var b := float(sector+1)/float(sides)*TAU
			var na := side*cos(a)+depth*sin(a)
			var nb := side*cos(b)+depth*sin(b)
			var vertices: Array[Vector3] = [points[index]+na*radius,points[index+1]+na*radius,points[index+1]+nb*radius,points[index]+nb*radius]
			var normals: Array[Vector3] = [na,na,nb,nb]
			for tri in [[0,1,2],[0,2,3]]:
				var order: Array=tri if (vertices[tri[1]]-vertices[tri[0]]).cross(vertices[tri[2]]-vertices[tri[0]]).dot(normals[tri[0]])<0 else [tri[0],tri[2],tri[1]]
				for vertex: int in order:
					surface.set_normal(normals[vertex])
					surface.set_uv(Vector2(float(index),float(sector)/float(sides)))
					surface.add_vertex(vertices[vertex])
	_mesh(parent,surface.commit(),Vector3.ZERO,material)
