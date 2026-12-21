extends RefCounted
## Hand-shaped village architecture. One collider per house; authored detail is visual.
## Local +Z is the entrance. Public build() preserves the existing house footprint.
static var _materials: Dictionary = {}

static func build_fishing_boat(parent: Node3D, at: Vector3, turn: float = 0.0) -> Node3D:
	## A six-metre clinker-built fishing boat. `at` is its waterline centre;
	## this decorative offshore vessel intentionally has no collision body.
	var boat := Node3D.new()
	boat.name="FishingBoat"
	boat.position=at
	boat.rotation.y=turn
	parent.add_child(boat)
	_boat_shell(boat,false)
	_boat_shell(boat,true)
	var gunwale := _material("98734f",.70)
	var pitch := _material("4e4836",.88)
	# Gunwales and clinker seams follow the hull instead of straight boxes.
	for side in [-1.0,1.0]:
		var rim: Array[Vector3] = []
		for i in range(65):
			var t := -.995+float(i)*1.99/64.0
			rim.append(_hull_point(t,PI*.5,side,false)+Vector3(0,.022,0))
		_tube(boat,rim,.064,gunwale,12)
		for row in range(1,7):
			var seam: Array[Vector3] = []
			for i in range(57):
				var t := -.985+float(i)*1.97/56.0
				seam.append(_hull_point(t,float(row)/7.0*PI*.5,side,false))
			_tube(boat,seam,.013,pitch,6)
	# Bent interior ribs show how the hull is made, while keeping an open boat.
	for z in [-2.25,-1.65,-1.05,-.45,.15,.75,1.35,1.95,2.40]:
		var rib: Array[Vector3] = []
		for i in range(33):
			var theta := -PI*.5+float(i)*PI/32.0
			var side := -1.0 if theta<0 else 1.0
			rib.append(_hull_point(z/3.0,absf(theta),side,true)+Vector3(0,.014,0))
		_tube(boat,rib,.037,_material("8a704d",.86),8)
	var keel: Array[Vector3] = []
	for i in range(57):
		var t := -.995+float(i)*1.99/56.0
		keel.append(_hull_point(t,0,1.0,false)-Vector3(0,.02,0))
	_tube(boat,keel,.055,_material("60513a",.84),10)
	# Short upturned stem pieces finish the pointed bow and stern.
	for t in [-.995,.995]:
		_timber(boat,_hull_point(t,0,1.0,false),_hull_point(t,PI*.5,1.0,false)+Vector3(0,.13,0),.055,gunwale)
	for i in range(6):
		var x := -.55+float(i)*.22
		var length := 4.60-absf(x)*1.8
		_box(boat,Vector3(x,-.125,0),Vector3(.20,.055,length),.018,_material(["8b704d","967b56","826746"][i%3],.87))
	for z in [-1.45,.10,1.55]:
		var width := _hull_point(z/3,PI*.5,1,true).x*2-.04
		_box(boat,Vector3(0,.37,z),Vector3(width,.105,.34),.035,_material("a0875f",.80))
		for side in [-1.0,1.0]:
			_timber(boat,Vector3(side*(width*.5-.08),.31,z),Vector3(side*width*.29,-.10,z),.032,_material("756044",.83))
	# A weathered mast, bronze collar and tightly reefed canvas on the spar.
	_timber(boat,Vector3(0,-.12,.62),Vector3(0,3.03,.62),.057,_material("ac9165",.74))
	var collar := CylinderMesh.new()
	collar.top_radius=.075
	collar.bottom_radius=.075
	collar.height=.13
	collar.radial_segments=32
	_mesh(boat,collar,Vector3(0,.47,.62),_material("95825a",.34,.65))
	var boom_a := Vector3(-.98,2.12,.62)
	var boom_b := Vector3(.96,2.48,.62)
	_timber(boat,boom_a,boom_b,.037,_material("a98d60",.73))
	var canvas_points: Array[Vector3] = []
	for i in range(33):
		var t := float(i)/32.0
		canvas_points.append(boom_a.lerp(boom_b,t)+Vector3(0,.055+sin(t*PI*7)*.009,sin(t*PI*11)*.009))
	_tube(boat,canvas_points,.105,_material("d8c7a1",.98),16)
	var boom_axis := (boom_b-boom_a).normalized()
	for i in range(6):
		var torus := TorusMesh.new()
		torus.inner_radius=.108
		torus.outer_radius=.124
		torus.rings=24
		torus.ring_segments=8
		var tie := _mesh(boat,torus,boom_a.lerp(boom_b,(float(i)+.4)/6)+Vector3(0,.055,0),_material("948669",.98))
		tie.basis=_axis_basis(boom_axis)
	# Rigging hangs with a slight sag; it stays within the existing silhouette.
	for end in [Vector3(0,.54,-2.62),Vector3(0,.58,2.62)]:
		var rope: Array[Vector3] = []
		for i in range(17):
			var t := float(i)/16
			rope.append(Vector3(0,2.97,.62).lerp(end,t)-Vector3(0,sin(t*PI)*.075,0))
		_tube(boat,rope,.012,_material("a79a75",.96),6)
	for side in [-1.0,1.0]:
		var shaft_a := Vector3(side*.69,.49,-1.29)
		var shaft_b := Vector3(side*.82,.54,1.37)
		_timber(boat,shaft_a,shaft_b,.028,_material("b39a6a",.78))
		var blade := _box(boat,Vector3(side*.83,.54,1.70),Vector3(.18,.055,.66),.027,_material("a58a5e",.81))
		blade.rotation.y=side*.045
	var coil: Array[Vector3] = []
	for i in range(145):
		var t := float(i)/144.0
		var angle := t*TAU*3.25
		var radius := .07+t*.20
		coil.append(Vector3(.37+cos(angle)*radius,-.078+sin(t*PI)*.006,-.57+sin(angle)*radius))
	_tube(boat,coil,.016,_material("b0a07b",.99),7)
	_bake_details(boat)
	return boat

static func _hull_point(t: float, theta: float, side: float, inner: bool) -> Vector3:
	var width := 1.20*pow(maxf(.004,sin((t+1.0)*PI*.5)),.66)*(1.0-.06*t)
	var lift := .16*pow(absf(t),3.0)
	var inset := .055 if inner else 0.0
	return Vector3(side*sin(theta)*maxf(.02,width-inset),-.36+lift+(1.0-cos(theta))*.83+(inset if inner else 0.0),t*3.0)

static func _boat_shell(boat: Node3D, inner: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		for row in range(28):
			for col in range(56):
				var points: Array[Vector3] = []
				var normals: Array[Vector3] = []
				for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
					var t := -.995+(float(col)+corner.x)*1.99/56.0
					var theta := (float(row)+corner.y)*PI*.5/28.0
					var point := _hull_point(t,theta,side,inner)
					var across := _hull_point(t,theta+.001,side,inner)-_hull_point(t,theta-.001,side,inner)
					var along := _hull_point(t+.0001,theta,side,inner)-_hull_point(t-.0001,theta,side,inner)
					var normal: Vector3 = across.cross(along).normalized()*side
					if inner: normal=-normal
					points.append(point)
					normals.append(normal)
				var shade := Color("a48a62") if inner else Color("876444")
				var variation := .94+.06*sin(float(int(row/4))*2.8+float(col)*.19)
				shade=shade*variation
				for tri in [[0,1,2],[0,2,3]]:
					var ids: Array = tri
					if (points[tri[1]]-points[tri[0]]).cross(points[tri[2]]-points[tri[0]]).dot(normals[tri[0]])>0:
						ids=[tri[0],tri[2],tri[1]]
					for index: int in ids:
						st.set_normal(normals[index])
						st.set_uv(Vector2(points[index].z*.34,float(row)/28))
						st.set_color(shade)
						st.add_vertex(points[index])
	var wood := _material("ffffff",.80 if inner else .67).duplicate() as StandardMaterial3D
	wood.vertex_color_use_as_albedo=true
	_mesh(boat,st.commit(),Vector3.ZERO,wood)

static func _axis_basis(axis: Vector3) -> Basis:
	var reference := Vector3.FORWARD if absf(axis.dot(Vector3.UP))>.95 else Vector3.UP
	var x := axis.cross(reference).normalized()
	return Basis(x,axis,x.cross(axis).normalized())

static func _timber(root: Node3D, from: Vector3, to: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius=radius*.88
	cylinder.bottom_radius=radius
	cylinder.height=from.distance_to(to)
	cylinder.radial_segments=20
	var node := _mesh(root,cylinder,(from+to)*.5,material)
	node.basis=_axis_basis((to-from).normalized())
	return node

static func _tube(root: Node3D, points: Array[Vector3], radius: float, material: Material, sides: int = 10) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := points[0]
	var high := points[0]
	for point in points:
		low=low.min(point)
		high=high.max(point)
	var span := high-low
	var reference := Vector3.RIGHT if span.x<minf(span.y,span.z) else (Vector3.UP if span.y<span.z else Vector3.BACK)
	for i in range(points.size()-1):
		var tangent_a := (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var tangent_b := (points[mini(i+2,points.size()-1)]-points[i]).normalized()
		var x_a := tangent_a.cross(reference).normalized()
		var x_b := tangent_b.cross(reference).normalized()
		var frame_a := Basis(x_a,tangent_a,x_a.cross(tangent_a).normalized())
		var frame_b := Basis(x_b,tangent_b,x_b.cross(tangent_b).normalized())
		for ring in range(sides):
			var a := float(ring)*TAU/float(sides)
			var b := float(ring+1)*TAU/float(sides)
			var normals: Array[Vector3] = [frame_a.x*cos(a)+frame_a.z*sin(a),frame_b.x*cos(a)+frame_b.z*sin(a),frame_b.x*cos(b)+frame_b.z*sin(b),frame_a.x*cos(b)+frame_a.z*sin(b)]
			var vertices: Array[Vector3] = [points[i]+normals[0]*radius,points[i+1]+normals[1]*radius,points[i+1]+normals[2]*radius,points[i]+normals[3]*radius]
			for tri in [[0,1,2],[0,2,3]]:
				var ids: Array = tri
				if (vertices[tri[1]]-vertices[tri[0]]).cross(vertices[tri[2]]-vertices[tri[0]]).dot(normals[tri[0]])>0:
					ids=[tri[0],tri[2],tri[1]]
				for index: int in ids:
					st.set_normal(normals[index])
					st.set_uv(Vector2(float(i),float(ring)/float(sides)))
					st.add_vertex(vertices[index])
	return _mesh(root,st.commit(),Vector3.ZERO,material)

static func build(parent: Node3D, at: Vector3, size: Vector3, paint: String, turn: float = 0.0) -> Node3D:
	var house := Node3D.new()
	house.name = "CoastalHouse"
	house.position = at
	house.rotation.y = turn
	parent.add_child(house)
	var body := StaticBody3D.new()
	body.name = "HouseObstacle"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position.y = size.y * .5
	body.add_child(collision)
	house.add_child(body)
	var plaster := ShaderMaterial.new()
	plaster.shader = load("res://assets/coastal_plaster.gdshader")
	plaster.set_shader_parameter("paint_color", Color(paint))
	_mesh(house, _rounded_box(size, .13), Vector3(0, size.y * .5, 0), plaster)
	_foundation(house, size)
	_roof(house, size)
	# Soft plaster cornice and the narrow shadow line beneath the eaves.
	var cornice := _material("d9c8a5", .82)
	_box(house, Vector3(0, size.y - .16, 0), Vector3(size.x + .12, .24, size.z + .12), .07, cornice)
	_box(house, Vector3(0, size.y + .01, 0), Vector3(size.x + .25, .12, size.z + .25), .045, _material("827661"))
	_door(house, Vector3(0, .09, size.z * .5 + .015))
	_window(house, Vector3(-size.x * .30, 1.42, size.z * .5 + .025), 0, .82, 1.38, false)
	_window(house, Vector3(size.x * .30, 1.42, size.z * .5 + .025), 0, .82, 1.38, true)
	var street_side := 1.0 if at.x < 0 else -1.0
	_window(house, Vector3(street_side * (size.x * .5 + .025), 1.45, .15), street_side * PI * .5, 1.05, 1.45, true)
	_chimney(house, Vector3(-size.x * .24, size.y + .72, -size.z * .20))
	var step := _material("b5ac92", .92)
	_box(house, Vector3(0, .10, size.z * .5 + .34), Vector3(1.68, .22, .72), .10, step)
	_box(house, Vector3(0, .025, size.z * .5 + .77), Vector3(1.96, .08, .38), .05, step)
	_pottery(house, Vector3(-1.07, 0, size.z * .5 + .43), .80, "a96d49")
	_pottery(house, Vector3(-1.58, 0, size.z * .5 + .29), .54, "c08d64")
	_pottery(house, Vector3(size.x * .5 + .29, 0, -.77), .95, "577d79")
	_vine(house, Vector3(size.x * .48, 0, size.z * .5 + .13), size.y * .91, at.x)
	_wall_lantern(house, Vector3(.84, 2.16, size.z * .5 + .25))
	# A cloth awning over the street-side window breaks up the box silhouette.
	var awning := Node3D.new()
	awning.position = Vector3(street_side * (size.x * .5 + .05), 3.12, .15)
	awning.rotation.y = street_side * PI * .5
	house.add_child(awning)
	_awning(awning, 1.72)
	_bake_details(house)
	return house

static func _material(hex: String, roughness: float = .86, metallic: float = 0.0) -> StandardMaterial3D:
	var key := hex + str(roughness) + str(metallic)
	if _materials.has(key): return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = roughness
	mat.metallic = metallic
	_materials[key] = mat
	return mat

static func _leaf_material(hex: String) -> StandardMaterial3D:
	var key := "leaf_"+hex
	if _materials.has(key): return _materials[key]
	var mat := _material(hex,.87).duplicate() as StandardMaterial3D
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_materials[key]=mat
	return mat

static func _bake_details(house: Node3D) -> void:
	# Author with separate parts; deliver complete static meshes. Geometry,
	# normals and individual clay colors survive this bake unchanged.
	var batches: Dictionary = {}
	var inverse := house.global_transform.affine_inverse()
	var sources := house.find_children("*","MeshInstance3D",true,false)
	for node: MeshInstance3D in sources:
		for surface in range(node.mesh.get_surface_count()):
			var material := node.get_active_material(surface)
			var id := material.get_instance_id()
			if not batches.has(id):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				batches[id]={"surface":st,"material":material}
			var surface_tool: SurfaceTool = batches[id].surface
			surface_tool.append_from(node.mesh,surface,inverse*node.global_transform)
	for node: MeshInstance3D in sources:
		node.free()
	for id in batches:
		var st: SurfaceTool = batches[id].surface
		var baked := _mesh(house,st.commit(),Vector3.ZERO,batches[id].material)
		baked.name="BakedArchitecture"

static func _mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node

static func _box(parent: Node3D, at: Vector3, size: Vector3, radius: float, material: Material) -> MeshInstance3D:
	return _mesh(parent, _rounded_box(size, radius), at, material)

static func _rounded_box(size: Vector3, radius: float) -> ArrayMesh:
	# Rounded cube projection retains broad planar faces and rolls every exposed
	# edge into a real highlight, rather than drawing dark bevel lines on a box.
	var half := size * .5
	var r := minf(radius, minf(half.x, minf(half.y, half.z)) * .94)
	var inner := half - Vector3.ONE * r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var us := [-half[u], -half[u] + r * .22, -half[u] + r * .65, -half[u] + r, half[u] - r, half[u] - r * .65, half[u] - r * .22, half[u]]
		var vs := [-half[v], -half[v] + r * .22, -half[v] + r * .65, -half[v] + r, half[v] - r, half[v] - r * .65, half[v] - r * .22, half[v]]
		for side in [-1.0, 1.0]:
			for j in range(vs.size() - 1):
				for i in range(us.size() - 1):
					var points: Array[Vector3] = []
					var normals: Array[Vector3] = []
					for corner in [Vector2i(i,j), Vector2i(i+1,j), Vector2i(i+1,j+1), Vector2i(i,j+1)]:
						var p := Vector3.ZERO
						p[axis] = half[axis] * side
						p[u] = us[corner.x]
						p[v] = vs[corner.y]
						var core := p.clamp(-inner, inner)
						var n := (p - core).normalized()
						points.append(core + n * r)
						normals.append(n)
					for tri in [[0,1,2], [0,2,3]]:
						var ids: Array = tri if side < 0 else [tri[0],tri[2],tri[1]]
						for index: int in ids:
							st.set_normal(normals[index])
							st.set_uv(Vector2(points[index][u],points[index][v]))
							st.add_vertex(points[index])
	return st.commit()

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color = Color.WHITE) -> void:
	var order := [a,b,c] if (b-a).cross(c-a).dot(normal)<0 else [a,c,b]
	for point: Vector3 in order:
		st.set_normal(normal.normalized())
		st.set_color(tint)
		st.set_uv(Vector2(point.x, point.z))
		st.add_vertex(point)

static func _foundation(house: Node3D, size: Vector3) -> void:
	var stone := _material("938f79", .95)
	_box(house, Vector3(0,.20,0), Vector3(size.x + .16,.40,size.z + .16), .10, stone)
	# Unequal hand-cut footing blocks, with narrow mortar instead of checkerboard quoins.
	for side in [-1.0,1.0]:
		for axis in range(2):
			var width: float = size.x if axis == 0 else size.z
			var count := int(ceil(width/.73))
			for i in range(count):
				var length := width / float(count)
				var at := Vector3(-width*.5+(float(i)+.5)*length,.20,side*(size.z*.5+.065))
				var block := Vector3(length-.022,.31,.18)
				if axis==1:
					at = Vector3(side*(size.x*.5+.065),.20,-width*.5+(float(i)+.5)*length)
					block = Vector3(.18,.31,length-.022)
				var shade: String = ["a7a28a","bbb297","a09c85","b4ac93"][(i+axis)%4]
				_box(house,at,block,.055,_material(shade,.96))

static func _roof(house: Node3D, size: Vector3) -> void:
	var x := size.x*.59
	var z := size.z*.59
	var rise := 1.38
	var y := size.y + .05
	var substrate := SurfaceTool.new()
	substrate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		for step in range(12):
			var t0 := float(step)/12.0
			var t1 := float(step+1)/12.0
			var a := Vector3(side*x*t0,y+rise*(1.0-t0)+sin(t0*PI)*.10,-z)
			var b := Vector3(side*x*t1,y+rise*(1.0-t1)+sin(t1*PI)*.10,-z)
			var c := b + Vector3(0,0,z*2)
			var d := a + Vector3(0,0,z*2)
			var n := Vector3(side*rise/x,1,0).normalized()
			_triangle(substrate,a,b,c,n)
			_triangle(substrate,a,c,d,n)
	for end in [-1.0,1.0]:
		_triangle(substrate,Vector3(-size.x*.5,size.y,end*size.z*.5),Vector3(size.x*.5,size.y,end*size.z*.5),Vector3(0,y+rise,end*size.z*.5),Vector3(0,0,end))
	_mesh(house,substrate.commit(),Vector3.ZERO,_material("766148"))
	# Each tile has a rolled lip and smoothly varying normals along its curved
	# channel. Overlap at the downhill edge casts a narrow, believable shadow.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := int(ceil(x/.38))
	var columns := int(ceil(z*2/.29))
	for side in [-1.0,1.0]:
		for row in range(rows):
			var x0 := float(row)/float(rows)*x
			var x1 := minf(x+.04,float(row+1)/float(rows)*x+.065)
			for col in range(columns):
				var cz := -z+(float(col)+.5)*z*2/float(columns)
				var variation := .91+.09*sin(float(row)*5.17+float(col)*3.44)
				var tint := Color(variation,variation*.97,variation*.93)
				for arc in range(10):
					var points: Array[Vector3] = []
					var normals: Array[Vector3] = []
					for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
						var xx := lerpf(x0,x1,corner.x)
						var angle: float = (float(arc)+corner.y)*PI/10.0
						var t := xx/x
						var lip := .018*pow(corner.x,3.0)
						points.append(Vector3(side*xx,y+rise*(1.0-t)+sin(t*PI)*.10+.048+sin(angle)*.062+lip,cz+cos(angle)*.155))
						normals.append(Vector3(side*rise/x,sin(angle),cos(angle)*.65).normalized())
					for tri in [[0,1,2],[0,2,3]]:
						var ids: Array = tri
						if (points[tri[1]]-points[tri[0]]).cross(points[tri[2]]-points[tri[0]]).dot(Vector3(side*rise/x,1,0))>0:
							ids = [tri[0],tri[2],tri[1]]
						for index: int in ids:
							st.set_normal(normals[index])
							st.set_color(tint)
							st.set_uv(Vector2(points[index].x,points[index].z))
							st.add_vertex(points[index])
	var clay := _material("a86b4f",.79).duplicate() as StandardMaterial3D
	clay.vertex_color_use_as_albedo = true
	_mesh(house,st.commit(),Vector3.ZERO,clay)
	for side in [-1.0,1.0]:
		_box(house,Vector3(side*x,y-.07,0),Vector3(.14,.19,z*2+.15),.045,_material("70614d"))
	for row in range(int(ceil(z*2/.32))):
		var cap := CylinderMesh.new()
		cap.top_radius=.125
		cap.bottom_radius=.145
		cap.height=.36
		cap.radial_segments=24
		var tile := _mesh(house,cap,Vector3(0,y+rise+.08,-z+float(row)*.32+.16),_material("b27b56",.78))
		tile.rotation.x=PI*.5

static func _arch(width: float, height: float, depth: float) -> ArrayMesh:
	var r := width*.5
	var shoulder := height-r
	var outline: Array[Vector2] = [Vector2(-r,0),Vector2(r,0),Vector2(r,shoulder)]
	for i in range(1,25):
		var a := float(i)/24.0*PI
		outline.append(Vector2(cos(a)*r,shoulder+sin(a)*r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		for i in range(outline.size()):
			var a := outline[i]
			var b := outline[(i+1)%outline.size()]
			_triangle(st,Vector3(0,height*.43,side*depth*.5),Vector3(a.x,a.y,side*depth*.5),Vector3(b.x,b.y,side*depth*.5),Vector3(0,0,side))
	for i in range(outline.size()):
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var n := Vector3(b.y-a.y,a.x-b.x,0).normalized()
		_triangle(st,Vector3(a.x,a.y,-depth*.5),Vector3(b.x,b.y,-depth*.5),Vector3(b.x,b.y,depth*.5),n)
		_triangle(st,Vector3(a.x,a.y,-depth*.5),Vector3(b.x,b.y,depth*.5),Vector3(a.x,a.y,depth*.5),n)
	return st.commit()

static func _door(house: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.position=at
	house.add_child(root)
	_mesh(root,_arch(1.48,2.40,.18),Vector3.ZERO,_material("c2b394",.92))
	_mesh(root,_arch(1.17,2.21,.035),Vector3(0,.015,.108),_material("243d3f",.92))
	_mesh(root,_arch(1.05,2.12,.035),Vector3(0,.04,.13),_material("396266",.72))
	for i in range(7):
		var x := -.45+float(i)*.15
		var top := 1.635+sqrt(maxf(0.0,.525*.525-x*x))
		_box(root,Vector3(x,top*.5,.155),Vector3(.137,top-.055,.055),.016,_material(["426b6a","34585d","3b6265"][i%3],.83))
	for y in [.45,1.35]:
		_box(root,Vector3(0,y,.195),Vector3(.99,.075,.055),.019,_material("294d53",.80))
	var ring := TorusMesh.new()
	ring.inner_radius=.065
	ring.outer_radius=.092
	ring.rings=24
	ring.ring_segments=8
	var handle := _mesh(root,ring,Vector3(.30,1.08,.235),_material("bda46b",.28,.72))
	handle.rotation.x=PI*.5
	# Small voussoirs describe the arch in stone without chunky corner blocks.
	for i in range(13):
		var a := (float(i)+.5)*PI/13.0
		var block := _box(root,Vector3(cos(a)*.665,1.67+sin(a)*.665,.03),Vector3(.16,.18,.23),.036,_material(["c6b99c","b9af96","d1c2a0"][i%3],.92))
		block.rotation.z=a-PI*.5

static func _window(house: Node3D, at: Vector3, turn: float, width: float, height: float, lit: bool) -> void:
	var root := Node3D.new()
	root.position=at
	root.rotation.y=turn
	house.add_child(root)
	_mesh(root,_arch(width+.28,height+.16,.12),Vector3.ZERO,_material("bcb297",.94))
	_mesh(root,_arch(width,height,.035),Vector3(0,.055,.085),_material("273f43",.75))
	var glass := _material("b3a783" if lit else "65898a",.22,.12).duplicate() as StandardMaterial3D
	if lit:
		glass.emission_enabled=true
		glass.emission=Color("d9a466")
		glass.emission_energy_multiplier=.24
	_mesh(root,_arch(width-.14,height-.15,.012),Vector3(0,.12,.112),glass)
	_box(root,Vector3(0,height*.52,.14),Vector3(.052,height-.12,.06),.016,_material("385759",.81))
	_box(root,Vector3(0,height*.48,.14),Vector3(width-.09,.052,.06),.016,_material("385759",.81))
	_box(root,Vector3(0,.01,.17),Vector3(width+.44,.14,.40),.06,_material("c8bda0",.89))
	for side in [-1.0,1.0]:
		var shutter := Node3D.new()
		shutter.position=Vector3(side*(width*.5+.075),.11,.07)
		shutter.rotation.y=side*-.30
		root.add_child(shutter)
		var w := width*.48
		_box(shutter,Vector3(side*w*.5,(height-.14)*.5,0),Vector3(w,height-.14,.065),.025,_material("3c6265",.83))
		for slat in range(9):
			var bar := _box(shutter,Vector3(side*w*.5,.12+float(slat)*(height-.35)/8,.045),Vector3(w-.065,.075,.042),.016,_material("547a77",.78))
			bar.rotation.x=-.17
		for y in [.16,height-.26]:
			_box(shutter,Vector3(side*w*.54,y,.079),Vector3(w*.65,.043,.022),.009,_material("39423c",.50,.65))
	# Window boxes put small-scale organic detail at the player's eye line.
	_box(root,Vector3(0,-.15,.17),Vector3(width+.25,.22,.35),.065,_material("8d6247",.88))
	for i in range(8):
		var p := Vector3(-width*.40+float(i)*width*.8/7,-.035,.20+.06*sin(float(i)*2.1))
		_sprig(root,p,.17+.08*sin(float(i)),float(i)*2.4,i%3==0)

static func _chimney(house: Node3D, at: Vector3) -> void:
	_box(house,at,Vector3(.65,1.45,.70),.10,_material("bcae91",.93))
	_box(house,at+Vector3(0,.69,0),Vector3(.82,.16,.86),.06,_material("a29276",.94))
	_box(house,at+Vector3(0,.80,0),Vector3(.58,.09,.61),.035,_material("635746",.94))
	for side in [-1.0,1.0]:
		_box(house,at+Vector3(side*.30,.94,0),Vector3(.10,.28,.70),.025,_material("b3a485",.93))
	_box(house,at+Vector3(0,1.12,0),Vector3(.90,.16,.93),.07,_material("a87553",.91))

static func _pottery(root: Node3D, at: Vector3, scale: float, color: String) -> void:
	# Lathed clay profile: foot, belly, shoulder, neck and rolled mouth.
	var profile: Array[Vector2] = [Vector2(.16,0),Vector2(.20,.035),Vector2(.23,.09),Vector2(.32,.25),Vector2(.35,.43),Vector2(.31,.60),Vector2(.20,.72),Vector2(.135,.76),Vector2(.135,.89),Vector2(.18,.91),Vector2(.18,.95),Vector2(.12,.95),Vector2(.115,.88)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()-1):
		for sector in range(40):
			var a := float(sector)*TAU/40
			var b := float(sector+1)*TAU/40
			var p := profile[row]
			var q := profile[row+1]
			var normal_y := p.x-q.x
			var normal_r := q.y-p.y
			var ps := [Vector3(cos(a)*p.x,p.y,sin(a)*p.x),Vector3(cos(b)*p.x,p.y,sin(b)*p.x),Vector3(cos(b)*q.x,q.y,sin(b)*q.x),Vector3(cos(a)*q.x,q.y,sin(a)*q.x)]
			for ids in [[0,1,2],[0,2,3]]:
				for index: int in ids:
					var angle := a if index in [0,3] else b
					st.set_normal(Vector3(cos(angle)*normal_r,normal_y,sin(angle)*normal_r).normalized())
					st.set_uv(Vector2(angle/TAU,ps[index].y))
					st.add_vertex(ps[index]*scale)
	_mesh(root,st.commit(),at,_material(color,.48))
	var dark := CylinderMesh.new()
	dark.top_radius=.115*scale
	dark.bottom_radius=.115*scale
	dark.height=.01
	dark.radial_segments=40
	_mesh(root,dark,at+Vector3(0,.84*scale,0),_material("30372d",.95))
	for side in [-1.0,1.0]:
		var torus := TorusMesh.new()
		torus.inner_radius=.12*scale
		torus.outer_radius=.16*scale
		torus.rings=32
		torus.ring_segments=10
		var handle := _mesh(root,torus,at+Vector3(side*.235*scale,.67*scale,0),_material(color,.48))
		handle.rotation.x=PI*.5
		handle.scale.y=1.3

static func _leaf_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3.ZERO
	var b := Vector3(-width*.5,length*.48,.025)
	var c := Vector3(0,length,.008)
	var d := Vector3(width*.5,length*.48,.025)
	var spine := Vector3(0,length*.48,.065)
	for tri in [[a,b,spine],[b,c,spine],[c,d,spine],[d,a,spine]]:
		_triangle(st,tri[0],tri[1],tri[2],Vector3.BACK)
	return st.commit()

static func _sprig(root: Node3D, at: Vector3, height: float, phase: float, flowering: bool) -> void:
	var leaf_mat := _leaf_material("5e7853")
	for i in range(4):
		var leaf := _mesh(root,_leaf_mesh(height,.13),at+Vector3(0,float(i)*.025,0),leaf_mat)
		leaf.rotation=Vector3(-.32-float(i)*.16,phase+float(i)*2.2,.20)
	if flowering:
		var petals := SphereMesh.new()
		petals.radius=.035
		petals.height=.065
		petals.radial_segments=12
		petals.rings=6
		for i in range(5):
			_mesh(root,petals,at+Vector3(sin(float(i)*2.4)*.055,height*.77+float(i)*.014,cos(float(i)*2.4)*.04),_material("ce8a9c",.84))

static func _vine(root: Node3D, at: Vector3, height: float, seed_value: float) -> void:
	var leaf_mat := _leaf_material("496748")
	var shape := _leaf_mesh(.19,.13)
	for stem in range(3):
		for i in range(22):
			var t := float(i)/21.0
			var p := at+Vector3(sin(t*8.0+float(stem)*1.7+seed_value)*(.22+t*.30),height*t,.035+float(stem)*.03)
			for side in [-1.0,1.0]:
				var leaf := _mesh(root,shape,p+Vector3(side*.045,.025,0),leaf_mat)
				leaf.rotation=Vector3(-.2,side*.34,side*(.65+.15*sin(t*13.0)))
			if i>8 and (i+stem)%5==0:
				_sprig(root,p,.10,float(i),true)

static func _wall_lantern(root: Node3D, at: Vector3) -> void:
	var bronze := _material("716149",.46,.58)
	_box(root,at+Vector3(0,.18,-.09),Vector3(.065,.40,.075),.025,bronze)
	_box(root,at+Vector3(0,.34,.04),Vector3(.065,.065,.34),.025,bronze)
	var shade := _material("e9be7a",.28).duplicate() as StandardMaterial3D
	shade.emission_enabled=true
	shade.emission=Color("edb76f")
	shade.emission_energy_multiplier=.75
	_box(root,at+Vector3(0,.01,.19),Vector3(.22,.35,.22),.035,shade)
	for y in [-.20,.22]:
		_box(root,at+Vector3(0,y,.19),Vector3(.30,.055,.30),.025,bronze)
	for x in [-.13,.13]:
		for z in [.06,.32]:
			_box(root,at+Vector3(x,.015,z),Vector3(.026,.40,.026),.01,bronze)
	var light := OmniLight3D.new()
	light.position=at+Vector3(0,0,.40)
	light.light_color=Color("ffc884")
	light.light_energy=.40
	light.omni_range=3.0
	root.add_child(light)

static func _awning(root: Node3D, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(12):
		for col in range(24):
			var points: Array[Vector3] = []
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var u: float = (float(col)+corner.x)/24
				var v: float = (float(row)+corner.y)/12
				points.append(Vector3((u-.5)*width,-v*.30-sin(v*PI)*.12+cos(u*PI*12)*.018*v,v*.86))
			var tint := Color("b4b995") if int(float(col)/4.0)%2==0 else Color("628b83")
			_triangle(st,points[0],points[1],points[2],Vector3.UP,tint)
			_triangle(st,points[0],points[2],points[3],Vector3.UP,tint)
	var canvas := _material("ffffff",.96).duplicate() as StandardMaterial3D
	canvas.vertex_color_use_as_albedo=true
	canvas.cull_mode=BaseMaterial3D.CULL_DISABLED
	_mesh(root,st.commit(),Vector3.ZERO,canvas)
	for side in [-1.0,1.0]:
		var rod := CylinderMesh.new()
		rod.top_radius=.018
		rod.bottom_radius=.018
		rod.height=.92
		rod.radial_segments=10
		var bar := _mesh(root,rod,Vector3(side*width*.48,-.19,.43),_material("6d6852",.54,.32))
		bar.rotation.x=PI*.5+.29
