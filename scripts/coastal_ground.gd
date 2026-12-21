extends RefCounted
const Topography = preload("res://content/topography.gd")
## Visible geology and crafted stone. Collision remains owned by World.

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var points := [a,b,c] if (b-a).cross(c-a).dot(outward)<0.0 else [a,c,b]
	for point: Vector3 in points:
		st.set_normal(outward.normalized())
		st.set_uv(Vector2(point.x,point.z))
		st.add_vertex(point)

static func build_coast(world: Node3D, edge: PackedVector2Array) -> void:
	# A continuous eroded shelf replaces intersecting rectangular cliff blocks.
	# Four samples per authored edge retain the land silhouette without seams.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var samples := edge.size()*4
	var levels := PackedFloat32Array([-.07,-.23,-.52,-.80,-1.20,-1.70,-2.35,-3.30,-4.20])
	var spread := PackedFloat32Array([-.10,.24,.48,.38,.88,1.35,1.44,2.12,2.55])
	var rings: Array[PackedVector3Array] = []
	for band in range(levels.size()):
		var ring := PackedVector3Array()
		for i in range(samples):
			var segment := i/4
			var t := float(i%4)/4.0
			var p: Vector2 = edge[segment].lerp(edge[(segment+1)%edge.size()],t)
			var outward := (p-Vector2(0,-13)).normalized()
			var a := float(i)/samples*TAU
			var weathering := sin(a*17.0+float(band)*1.37)*.16+sin(a*39.0-float(band)*.7)*.08
			var rim := spread[band]+weathering*minf(float(band)*.55,1.0)
			var y := levels[band]+sin(a*11.0+.4)*.11*minf(float(band)*.45,1.0)
			y+=Topography.height_at(p.x,p.y)*maxf(0.0,1.0-float(band)/5.0)
			ring.append(Vector3(p.x+outward.x*rim,y,p.y+outward.y*rim))
		rings.append(ring)
	for band in range(rings.size()-1):
		for i in range(samples):
			var j := (i+1)%samples
			var a: Vector3 = rings[band][i]
			var b: Vector3 = rings[band][j]
			var c: Vector3 = rings[band+1][j]
			var d: Vector3 = rings[band+1][i]
			var outward := Vector3(a.x,.35,a.z+13).normalized()
			_face(st,a,b,c,outward)
			_face(st,a,c,d,outward)
	st.index()
	st.generate_normals()
	var coast: MeshInstance3D = world.mesh(world,st.commit(),Vector3.ZERO,world.mat("a5ae9e"))
	coast.name = "ErodedLimestoneCoast"
	# Rounded fallen strata at the wave line break the perfectly even perimeter.
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 88027
	for i in range(0,edge.size(),2):
		var p := edge[i]
		var radial := (p-Vector2(0,-13)).normalized()
		var stone: MeshInstance3D = world.mesh(world,world._rock_shape(i),Vector3(p.x+radial.x*2.0,-1.05,p.y+radial.y*2.0),world.mat("939f8e"))
		stone.position.y=-1.05
		stone.scale = Vector3(seeded.randf_range(1.0,2.6),seeded.randf_range(.5,1.0),seeded.randf_range(1.0,1.9))
		stone.rotation.y = seeded.randf()*TAU

static func paving_mesh() -> ArrayMesh:
	# Rounded, chipped corners and a soft bevel catch light without broad black
	# outlines. Unit height stays exact so decoration matches the walking plane.
	var outline := PackedVector2Array([Vector2(-.36,-.5),Vector2(.35,-.49),Vector2(.5,-.34),Vector2(.49,.33),Vector2(.34,.5),Vector2(-.34,.48),Vector2(-.5,.34),Vector2(-.49,-.34)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(outline.size()):
		var p := outline[i]
		var q := outline[(i+1)%outline.size()]
		var a := Vector3(p.x*.94,.5,p.y*.94)
		var b := Vector3(q.x*.94,.5,q.y*.94)
		var c := Vector3(q.x,.15,q.y)
		var d := Vector3(p.x,.15,p.y)
		_face(st,Vector3(0,.5,0),a,b,Vector3.UP)
		var n := Vector3(p.x+q.x,.35,p.y+q.y).normalized()
		_face(st,a,c,b,n)
		_face(st,a,d,c,n)
		_face(st,d,Vector3(p.x,-.5,p.y),Vector3(q.x,-.5,q.y),n)
		_face(st,d,Vector3(q.x,-.5,q.y),c,n)
	return st.commit()

static func fluted_column(world: Node3D, at: Vector3, height: float, broken: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 160
	var bands := 20
	for band in range(bands):
		for side in range(sides):
			var points: Array[Vector3] = []
			for pair: Vector2i in [Vector2i(side,band),Vector2i(side+1,band),Vector2i(side+1,band+1),Vector2i(side,band+1)]:
				var a := float(pair.x)/sides*TAU
				var t := float(pair.y)/bands
				var flute := .025*(.5+.5*cos(a*20.0))
				var radius := lerpf(.46,.40,t)+sin(t*PI)*.023-flute
				var y := .2+t*height
				if broken: y += pow(t,12.0)*(sin(a*3.0)*.16+sin(a*7.0)*.08-.12)
				points.append(Vector3(cos(a)*radius,y,sin(a)*radius))
			var outward := Vector3(cos((float(side)+.5)/sides*TAU),0,sin((float(side)+.5)/sides*TAU))
			_face(st,points[0],points[1],points[2],outward)
			_face(st,points[0],points[2],points[3],outward)
	st.index()
	st.generate_normals()
	var shaft: MeshInstance3D = world.mesh(world,st.commit(),at,world.mat("c1c6b2"))
	shaft.name = "FlutedMarbleShaft"
	# Rounded torus mouldings give the bases and capitals a carved profile.
	for profile: Vector3 in [Vector3(.12,.52,.055),Vector3(.25,.48,.035),Vector3(height+.18,.45,.035),Vector3(height+.29,.57,.065)]:
		var mould := TorusMesh.new()
		mould.inner_radius=profile.y-profile.z
		mould.outer_radius=profile.y+profile.z
		mould.rings=80
		mould.ring_segments=14
		world.mesh(world,mould,at+Vector3.UP*profile.x,world.mat("c4c1a8"))
	if not broken:
		world.cylinder(world,at+Vector3(0,height+.26,0),.56,.18,"c4c1a8",.63,64)

