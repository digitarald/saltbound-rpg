extends RefCounted
const Topography = preload("res://content/topography.gd")
## Original mesh-authored Mediterranean planting. Silhouettes come from actual
## leaves, curved blades and flowers; no opaque balls hidden inside the canopy.
static var _olive_spray: ArrayMesh
static var _cypress_spray: ArrayMesh
static var _meadow_blade: ArrayMesh
static var _ground_leaves: ArrayMesh
static var _flowers: Dictionary = {}

static func _vertex(st: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2, color: Color = Color.WHITE) -> void:
	st.set_normal(normal)
	st.set_uv(uv)
	st.set_color(color)
	st.add_vertex(at)

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, color: Color = Color.WHITE) -> void:
	_vertex(st,a,na,ua,color)
	_vertex(st,b,nb,ub,color)
	_vertex(st,c,nc,uc,color)

static func _leaf(st: SurfaceTool, origin: Vector3, frame: Basis, length: float, width: float, color: Color = Color.WHITE, curve: float = 0.024) -> void:
	# A folded, tapering lancet: a raised midrib and broad, smooth faces catch
	# separate highlights, so a crown has detail even without a texture atlas.
	for row in range(3):
		var t0 := float(row)/3.0
		var t1 := float(row+1)/3.0
		for side: float in [-1.0,1.0]:
			var w0 := maxf(0.001,sin(t0*PI))*width*side
			var w1 := maxf(0.001,sin(t1*PI))*width*side
			var ridge0 := sin(t0*PI)*curve
			var ridge1 := sin(t1*PI)*curve
			var p0 := origin+frame*Vector3(length*t0,ridge0,0)
			var p1 := origin+frame*Vector3(length*t1,ridge1,0)
			var p2 := origin+frame*Vector3(length*t1,ridge1*0.28,w1)
			var p3 := origin+frame*Vector3(length*t0,ridge0*0.28,w0)
			var mid_normal := (frame*Vector3(0,1,side*0.10)).normalized()
			var edge_normal := (frame*Vector3(0,1,side*0.52)).normalized()
			var outer_u := 0.0 if side<0 else 1.0
			_triangle(st,p0,p1,p2,mid_normal,mid_normal,edge_normal,Vector2(.5,t0),Vector2(.5,t1),Vector2(outer_u,t1),color)
			_triangle(st,p0,p2,p3,mid_normal,edge_normal,edge_normal,Vector2(.5,t0),Vector2(outer_u,t1),Vector2(outer_u,t0),color)

static func _olive_mesh() -> ArrayMesh:
	if _olive_spray: return _olive_spray
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(6):
		var t := float(leaf)/6.0
		var side := -1.0 if leaf%2==0 else 1.0
		var origin := Vector3(t*.25,t*.055,0)
		var frame := Basis(Vector3.UP,side*(.66+t*.2)).rotated(Vector3.RIGHT,sin(float(leaf)*1.9)*.35)
		_leaf(st,origin,frame,.20+t*.055,.023,Color(0.90+t*.1,0.94+t*.06,0.88+t*.12),.018)
	_olive_spray = st.commit()
	return _olive_spray

static func _cypress_mesh() -> ArrayMesh:
	if _cypress_spray: return _cypress_spray
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(12):
		var t := float(leaf/2)/6.0
		var side := -1.0 if leaf%2==0 else 1.0
		var origin := Vector3(t*.26,t*.065,0)
		var frame := Basis(Vector3.UP,side*(.84-t*.18)).rotated(Vector3.RIGHT,side*.16)
		_leaf(st,origin,frame,.14-t*.06,.022,Color(.83+t*.17,.90+t*.10,.77+t*.17),.012)
	_cypress_spray = st.commit()
	return _cypress_spray

static func _material(base: Color, light: Color, wind: float = .07) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/world_wind.gdshader")
	result.set_shader_parameter("leaf_color",base)
	result.set_shader_parameter("sun_color",light)
	result.set_shader_parameter("wind_weight",wind)
	return result

static func _batch(parent: Node3D, label: String, shape: Mesh, material: Material, transforms: Array[Transform3D], colors: Array[Color], bounds: AABB, shadows: bool = true) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = shape
	multi.instance_count = transforms.size()
	multi.custom_aabb = bounds
	for index in range(transforms.size()):
		multi.set_instance_transform(index,transforms[index])
		multi.set_instance_color(index,colors[index])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("vegetation_kind","foliage")
	parent.add_child(node)
	return node

static func _cypress_transform(random: RandomNumberGenerator) -> Transform3D:
	# Height and azimuth must be independent. Complementary golden sequences
	# are correlated and collapse the entire crown into a single helical ribbon.
	# Seeded random dimensions also keep every visible prefix fully populated.
	var t := random.randf()
	var angle := random.randf()*TAU
	var radius := (.78*pow(sin(t*PI*.96),.64)*(1.0-t*.36)+.018)
	radius *= random.randf_range(.42,1.12)
	var position := Vector3(cos(angle)*radius,1.0+t*4.05,sin(angle)*radius)
	position += Vector3(sin(t*6.0)*.10,random.randf_range(-.08,.08),cos(t*8.0)*.07)
	var basis := Basis(Vector3.UP,-angle).rotated(Vector3.FORWARD,random.randf_range(.1,.5)).rotated(Vector3.RIGHT,random.randf_range(-.7,.7))
	return Transform3D(basis,position)

static func add_tree_canopy(parent: Node3D, cypress: bool) -> Array[MultiMeshInstance3D]:
	var random := RandomNumberGenerator.new()
	random.seed = 91831+int(absf(parent.position.x*731.0+parent.position.z*137.0))
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var amount := 1400 if cypress else 1850
	for index in range(amount):
		var angle := float(index)*2.399963
		var position: Vector3
		var basis: Basis
		if cypress:
			# Uneven column with a narrow, feathery tip; sprays occupy several
			# depths instead of making a solid cone or a stack of ellipsoids.
			var sample := _cypress_transform(random)
			position = sample.origin
			basis = sample.basis
		else:
			# Seven overlapping asymmetrical boughs, each with a softly lit
			# upper surface and open air below. Individual sprays break the rim.
			var crown := index%7
			var crown_angle := float(crown)*2.4
			var radius := .62 if crown%2==0 else 1.13
			var center := Vector3(cos(crown_angle)*radius,2.62+sin(float(crown)*1.9)*.35,sin(crown_angle)*radius)
			var elevation := asin(fposmod(float(index)*.75487766625+.5,1.0)*2.0-1.0)
			var depth := pow(random.randf_range(.10,1.0),.35)
			position = center+Vector3(cos(angle)*cos(elevation)*1.10,sin(elevation)*.65,sin(angle)*cos(elevation)*.98)*depth
			basis = Basis(Vector3.UP,angle).rotated(Vector3.RIGHT,random.randf_range(-.7,.7)).rotated(Vector3.FORWARD,random.randf_range(-.4,.4))
		var scale := random.randf_range(.78,1.35)
		transforms.append(Transform3D(basis.scaled(Vector3.ONE*scale),position))
		var light := random.randf_range(.72,1.06)
		var warmth := random.randf_range(.88,1.06)
		colors.append(Color(light*warmth,light,light*random.randf_range(.85,1.04)))
	var material := _material(Color("365548") if cypress else Color("5c7457"),Color("81956e") if cypress else Color("bec59b"),.055 if cypress else .075)
	material.set_shader_parameter("silver_back",.16 if cypress else .42)
	var shape := _cypress_mesh() if cypress else _olive_mesh()
	var node := _batch(parent,"CypressLivingSprays" if cypress else "OliveLivingSprays",shape,material,transforms,colors,AABB(Vector3(-2.8,.5,-2.8),Vector3(5.6,5.2,5.6)))
	return [node]

static func grass_mesh(broadleaf: bool = false) -> ArrayMesh:
	if broadleaf and _ground_leaves: return _ground_leaves
	if not broadleaf and _meadow_blade: return _meadow_blade
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 6 if broadleaf else 9
	for blade in range(count):
		var angle := float(blade)*2.399963
		var side := Vector3(cos(angle),0,sin(angle))
		var bend := Vector3(-sin(angle),0,cos(angle))
		var base := side*sin(float(blade)*1.7)*.095
		var height := .27+float(blade%4)*.075
		var lean := .13+float(blade%3)*.045
		if broadleaf:
			height = .15+float(blade%3)*.035
			lean = .27
		for row in range(5):
			for uv: Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				var t := (float(row)+uv.y)/5.0
				var width := .026*pow(1.0-t,.72)+.0008
				if broadleaf: width = sin(t*PI)*.095+.002
				var center := base+Vector3.UP*(height*t)+bend*(t*t*lean)
				var fold := (1.0-absf(uv.x*2.0-1.0))*sin(t*PI)*.014
				var normal := (Vector3.UP*.57-bend*.72+side*(uv.x-.5)*.5).normalized()
				_vertex(st,center+side*(uv.x-.5)*width+Vector3.UP*fold,normal,Vector2(uv.x,t))
	var result := st.commit()
	if broadleaf: _ground_leaves = result
	else: _meadow_blade = result
	return result

static func _stem(st: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var frame := Basis(Quaternion(Vector3.UP,(to-from).normalized()))
	for side in range(5):
		var a := float(side)*TAU/5.0
		var b := float(side+1)*TAU/5.0
		var na := frame*Vector3(cos(a),0,sin(a))
		var nb := frame*Vector3(cos(b),0,sin(b))
		_triangle(st,from+na*radius,to+na*radius*.4,to+nb*radius*.4,na,na,nb,Vector2(0,0),Vector2(0,1),Vector2(1,1),color)
		_triangle(st,from+na*radius,to+nb*radius*.4,from+nb*radius,na,nb,nb,Vector2(0,0),Vector2(1,1),Vector2(1,0),color)

static func _flower_mesh(kind: int) -> ArrayMesh:
	if _flowers.has(kind): return _flowers[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stem in range(4):
		var angle := float(stem)*2.4
		var base := Vector3(cos(angle)*.12,0,sin(angle)*.12)
		var height := .38+float(stem%3)*.10
		var top := base+Vector3(cos(angle)*.10,height,sin(angle)*.10)
		_stem(st,base,top,.009,Color("566746"))
		for side: float in [-1.0,1.0]:
			_leaf(st,base.lerp(top,.40),Basis(Vector3.UP,angle+side*.8).rotated(Vector3.FORWARD,.4),.17,.018,Color("6b8051"),.012)
		if kind==0:
			# Pale coastal daisies, cupped petals around a tiny ochre disc.
			for petal in range(8):
				var turn := Basis(Vector3.UP,float(petal)*TAU/8.0)
				_leaf(st,top,turn,.072,.021,Color("cdbf9b"),.013)
			for petal in range(7):
				var a := float(petal)*TAU/7.0
				var b := float(petal+1)*TAU/7.0
				_triangle(st,top+Vector3.UP*.014,top+Vector3(cos(a)*.023,.012,sin(a)*.023),top+Vector3(cos(b)*.023,.012,sin(b)*.023),Vector3.UP,Vector3.UP,Vector3.UP,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Color("c3a156"))
		elif kind==1:
			# Lavender whorls taper toward the tip instead of forming a cube.
			for tier in range(5):
				var center := top+Vector3.UP*float(tier)*.024
				for petal in range(5):
					var turn := Basis(Vector3.UP,float(petal)*TAU/5.0+float(tier)*1.2).rotated(Vector3.FORWARD,.45)
					_leaf(st,center,turn,.042-float(tier)*.004,.014,Color("9a83ab").lerp(Color("c0a9c6"),float(tier)/6.0),.009)
		else:
			# Airy oat heads: warm small seeds on bowed stalks.
			for seed in range(8):
				var side := -1.0 if seed%2==0 else 1.0
				var turn := Basis(Vector3.UP,angle+side*.7).rotated(Vector3.FORWARD,-.6)
				_leaf(st,top+Vector3.UP*float(seed)*.012,turn,.063,.009,Color("bbad79"),.006)
	var result := st.commit()
	_flowers[kind]=result
	return result

static func add_meadow_accents(parent: Node3D, clear: Callable) -> Array[MultiMeshInstance3D]:
	var random := RandomNumberGenerator.new()
	random.seed = 72839
	var batches: Array[MultiMeshInstance3D] = []
	var centers := [Vector2(-17,19),Vector2(-5,20),Vector2(6,20),Vector2(17,19),Vector2(20,0),Vector2(-17,-6),Vector2(-12,-19),Vector2(10,-21),Vector2(18,-24),Vector2(-21,1)]
	for kind in range(3):
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		for index in range(440):
			var center: Vector2 = centers[index%centers.size()]
			var radius := pow(random.randf(),.65)*3.7
			var angle := random.randf()*TAU
			var at := Vector3(center.x+cos(angle)*radius,.005,center.y+sin(angle)*radius)
			at.y+=Topography.height_at(at.x,at.z)
			if not clear.call(at): continue
			var scale := random.randf_range(.60,1.25)
			transforms.append(Transform3D(Basis(Vector3.UP,random.randf()*TAU).scaled(Vector3(scale,scale,scale)),at))
			var shade := random.randf_range(.82,1.08)
			colors.append(Color(shade,shade,shade))
		var material := _material(Color.WHITE,Color.WHITE,.04)
		material.set_shader_parameter("silver_back",.08)
		material.set_shader_parameter("pigment_mix",0.0)
		var batch := _batch(parent,["CoastalDaisies","WildLavender","CoastalOatHeads"][kind],_flower_mesh(kind),material,transforms,colors,AABB(Vector3(-28,-.1,-32),Vector3(56,5.8,60)),false)
		batches.append(batch)
	return batches
