extends RefCounted
## Nacre's inhabited spaces: threshold gardens, a market court and a ceremonial
## gateway. Positions remain explicit so editing the village is straightforward.
const Craft = preload("res://scripts/coastal_architecture.gd")

static func build(parent: Node3D) -> Node3D:
	var village := Node3D.new()
	village.name="HarborVillageSpaces"
	parent.add_child(village)
	# Leave both courtyards open toward the main road. The walls form welcoming
	# edges behind the seating, not fences across the player's route.
	_garden_wall(village,[Vector3(-14.8,0,18.4),Vector3(-14.5,0,19.8),Vector3(-13.4,0,20.7),Vector3(-11.8,0,21.0),Vector3(-9.6,0,20.6)],.62)
	_garden_wall(village,[Vector3(6.3,0,19.6),Vector3(8.0,0,20.9),Vector3(10.2,0,21.1),Vector3(12.3,0,20.2),Vector3(13.5,0,18.5)],.62)
	_bench(village,Vector3(-12.0,0,19.9),-.10)
	_bench(village,Vector3(10.0,0,20.0),.12)
	_planter(village,Vector3(-14.0,0,19.3),Vector2(.58,.40),.37)
	_planter(village,Vector3(12.5,0,19.3),Vector2(.60,.44),1.7)
	_planter(village,Vector3(15.6,0,4.6),Vector2(1.12,.62),2.8)
	Craft._pottery(village,Vector3(-9.3,0,19.8),.85,"ad7455")
	Craft._pottery(village,Vector3(-9.8,0,19.5),.54,"577c77")
	Craft._pottery(village,Vector3(6.2,0,19.0),.75,"547d78")
	_pergola_market(village,Vector3(-11.7,0,8.7))
	_laundry(village,Vector3(-12.0,3.50,13.2),Vector3(-16.7,3.22,10.0),0)
	_laundry(village,Vector3(10.3,4.15,11.9),Vector3(15.3,3.28,10.1),1)
	_gateway(village,Vector3(0,0,4.0))
	# Material batching retains all joinery, flowers and fabric geometry.
	Craft._bake_details(village)
	return village

static func _body(parent: Node3D, label: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name=label
	body.collision_layer=1
	body.collision_mask=0
	parent.add_child(body)
	return body

static func _box_collision(body: StaticBody3D, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=size
	collision.shape=shape
	collision.position=at
	collision.rotation.y=yaw
	body.add_child(collision)

static func _smooth_path(controls: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for i in range(controls.size()-1):
		var p0: Vector3=controls[maxi(i-1,0)]
		var p1: Vector3=controls[i]
		var p2: Vector3=controls[i+1]
		var p3: Vector3=controls[mini(i+2,controls.size()-1)]
		for step in range(8):
			var t:=float(step)/8.0
			result.append(p1.cubic_interpolate(p2,p0,p3,t))
	result.append(controls[-1])
	return result

static func _garden_wall(parent: Node3D, controls: Array, height: float) -> void:
	var points:=_smooth_path(controls)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width:=.42
	var collision_body:=_body(parent,"CourtyardWall")
	for i in range(points.size()-1):
		var a: Vector3=points[i]
		var b: Vector3=points[i+1]
		var direction: Vector3=(b-a).normalized()
		var side:=Vector3(-direction.z,0,direction.x)
		for sign_value in [-1.0,1.0]:
			var aa: Vector3=a+side*width*.5*sign_value
			var bb: Vector3=b+side*width*.5*sign_value
			Craft._triangle(st,aa,bb,bb+Vector3.UP*height,side*sign_value)
			Craft._triangle(st,aa,bb+Vector3.UP*height,aa+Vector3.UP*height,side*sign_value)
		var top_a:=a+Vector3.UP*height
		var top_b:=b+Vector3.UP*height
		Craft._triangle(st,top_a-side*width*.5,top_a+side*width*.5,top_b+side*width*.5,Vector3.UP)
		Craft._triangle(st,top_a-side*width*.5,top_b+side*width*.5,top_b-side*width*.5,Vector3.UP)
		_box_collision(collision_body,(a+b)*.5+Vector3.UP*height*.5,Vector3(width,height,a.distance_to(b)+.02),atan2(direction.x,direction.z))
	var plaster:=ShaderMaterial.new()
	plaster.shader=load("res://assets/coastal_plaster.gdshader")
	plaster.set_shader_parameter("paint_color",Color("b7ad8c"))
	Craft._mesh(parent,st.commit(),Vector3.ZERO,plaster)
	# Close the ends with softly rounded terminal stones.
	for point: Vector3 in [points[0],points[-1]]:
		Craft._box(parent,point+Vector3.UP*(height*.5+.02),Vector3(.50,height+.04,.50),.10,Craft._material("c6b99a",.92))
	# Individual capstones follow the curve, with joints catching grazing light.
	var traveled:=0.0
	for i in range(points.size()-1):
		var a:=points[i]
		var b:=points[i+1]
		var length:=a.distance_to(b)
		traveled+=length
		var cap:=Craft._box(parent,(a+b)*.5+Vector3.UP*(height+.035),Vector3(width+.10,.13,length+.018),.055,Craft._material("c9bc99",.89))
		cap.rotation.y=atan2(b.x-a.x,b.z-a.z)
		if i%5==0:
			Craft._sprig(parent,(a+b)*.5+Vector3.UP*(height+.11),.20,float(i)*.6,true)

static func _bench(parent: Node3D, at: Vector3, yaw: float) -> void:
	var bench:=Node3D.new()
	bench.position=at
	bench.rotation.y=yaw
	parent.add_child(bench)
	var timber:=Craft._material("937653",.82)
	for z in [-.18,0.0,.18]:
		Craft._box(bench,Vector3(0,.51,z),Vector3(2.05,.10,.16),.034,timber)
	for y in [.89,1.10]:
		var back:=Craft._box(bench,Vector3(0,y,-.28),Vector3(2.05,.15,.09),.045,timber)
		back.rotation.x=-.12
	for x in [-.73,.73]:
		var leg: Array[Vector3]=[Vector3(x,.03,.20),Vector3(x,.14,.16),Vector3(x,.46,.12),Vector3(x,.57,-.23),Vector3(x,.98,-.31),Vector3(x,1.21,-.34)]
		Craft._tube(bench,leg,.047,Craft._material("455b53",.49,.56),10)
		Craft._timber(bench,Vector3(x,.04,-.22),Vector3(x,.47,.11),.037,Craft._material("455b53",.49,.56))
	var body:=_body(bench,"CourtyardBench")
	_box_collision(body,Vector3(0,.47,0),Vector3(2.05,.20,.56))

static func _planter(parent: Node3D, at: Vector3, radii: Vector2, phase: float) -> void:
	var border: Array[Vector3]=[]
	for i in range(65):
		var a:=float(i)/64.0*TAU
		border.append(at+Vector3(cos(a)*radii.x,.18,sin(a)*radii.y))
	Craft._tube(parent,border,.095,Craft._material("b6a58a",.94),12)
	var soil:=CylinderMesh.new()
	soil.top_radius=1.0
	soil.bottom_radius=1.0
	soil.height=.08
	soil.radial_segments=48
	var earth:=Craft._mesh(parent,soil,at+Vector3(0,.15,0),Craft._material("555340",.98))
	earth.scale=Vector3(radii.x,.75,radii.y)
	for i in range(28):
		var a:=float(i)*2.39996+phase
		var radial:=sqrt((float(i)+.5)/28.0)*.88
		var p:=at+Vector3(cos(a)*radii.x*radial,.20,sin(a)*radii.y*radial)
		Craft._sprig(parent,p,.20+.17*absf(sin(a)),a,i%3==0)

static func _pergola_market(parent: Node3D, at: Vector3) -> void:
	var market:=Node3D.new()
	market.name="NacreMarketCourt"
	market.position=at
	market.rotation.y=-.10
	parent.add_child(market)
	var body:=_body(market,"MarketStructure")
	var wood:=Craft._material("88704f",.85)
	for x in [-2.0,2.0]:
		for z in [-1.4,1.4]:
			var post: Array[Vector3]=[Vector3(x,0,z),Vector3(x+.015,1,z-.012),Vector3(x-.018,2.0,z+.01),Vector3(x,3.10,z)]
			Craft._tube(market,post,.085,wood,16)
			_box_collision(body,Vector3(x,1.5,z),Vector3(.18,3.0,.18))
			Craft._box(market,Vector3(x,.10,z),Vector3(.32,.20,.32),.07,Craft._material("a59a7b",.94))
	for x in [-2.0,2.0]:
		Craft._timber(market,Vector3(x,3.02,-1.65),Vector3(x,3.02,1.65),.078,wood)
	for z in [-1.4,1.4]:
		Craft._timber(market,Vector3(-2.25,3.05,z),Vector3(2.25,3.05,z),.084,wood)
	# A suspended terracotta sail has tension at its four corners and a broad
	# concave middle. Its curved silhouette establishes a recognizable market.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(20):
		for col in range(28):
			var points: Array[Vector3]=[]
			var uvs: Array[Vector2]=[]
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var u: float=(float(col)+corner.x)/28.0
				var v: float=(float(row)+corner.y)/20.0
				var drape:=sin(u*PI)*sin(v*PI)*.52
				points.append(Vector3((u-.5)*4.25,3.10-drape+sin(u*PI*7)*.025*sin(v*PI),(v-.5)*3.10))
				uvs.append(Vector2(u,v))
			for ids in [[0,1,2],[0,2,3]]:
				for index: int in ids:
					st.set_uv(uvs[index])
					st.set_normal(Vector3.UP)
					st.add_vertex(points[index])
	var cloth:=_fabric("a96248",.6,Vector3(0,.025,0))
	Craft._mesh(market,st.commit(),Vector3.ZERO,cloth)
	# Rolled scallops give the canopy an actual cloth edge.
	for side in [-1.0,1.0]:
		var hem: Array[Vector3]=[]
		for i in range(65):
			var t:=float(i)/64
			hem.append(Vector3((t-.5)*4.25,3.09-sin(t*PI)*.035,side*1.55))
		Craft._tube(market,hem,.023,Craft._material("d1b78d",.96),8)
	# The counter is a carpentered trestle with pottery and fruit, not crates.
	for z in [-.38,-.18,.02,.22,.42]:
		Craft._box(market,Vector3(0,.83,z+.30),Vector3(3.0,.095,.18),.025,Craft._material("a18a5e",.84))
	for x in [-1.1,1.1]:
		for side in [-1.0,1.0]:
			Craft._timber(market,Vector3(x,0,.30+side*.50),Vector3(x,.81,.30-side*.18),.055,wood)
	_box_collision(body,Vector3(0,.69,.30),Vector3(3.0,.34,.95))
	for item in [Vector3(-1.06,.88,.18),Vector3(-.67,.88,.42),Vector3(-.34,.88,.20)]:
		Craft._pottery(market,item,.34+absf(item.x)*.12,"c3956b")
	_basket(market,Vector3(.70,.88,.28),.48)
	Craft._pottery(market,Vector3(-1.62,0,1.15),.92,"577e76")
	Craft._pottery(market,Vector3(-1.2,0,1.32),.61,"ac7754")
	Craft._vine(market,Vector3(1.95,0,-1.35),2.9,3.0)
	for side in [-1.0,1.0]:
		Craft._wall_lantern(market,Vector3(side*2.0,2.1,1.4))

static func _basket(parent: Node3D, at: Vector3, radius: float) -> void:
	var wicker:=Craft._material("a68c5e",.93)
	for layer in range(8):
		var ring:=TorusMesh.new()
		var r:=radius*(.68+float(layer)*.04)
		ring.inner_radius=r-.015
		ring.outer_radius=r+.015
		ring.rings=40
		ring.ring_segments=6
		Craft._mesh(parent,ring,at+Vector3(0,float(layer)*.038,0),wicker)
	for i in range(20):
		var a:=float(i)*TAU/20.0
		var strand: Array[Vector3]=[at+Vector3(cos(a)*radius*.68,0,sin(a)*radius*.68),at+Vector3(cos(a)*radius*.81,.13,sin(a)*radius*.81),at+Vector3(cos(a)*radius*.96,.27,sin(a)*radius*.96)]
		Craft._tube(parent,strand,.014,wicker,6)
	for i in range(19):
		var a:=float(i)*2.39996
		var radial:=sqrt(float(i)/19)*radius*.72
		var fruit:=SphereMesh.new()
		fruit.radius=.078
		fruit.height=.17
		fruit.radial_segments=20
		fruit.rings=10
		Craft._mesh(parent,fruit,at+Vector3(cos(a)*radial,.24+sin(float(i)*1.8)*.025,sin(a)*radial),Craft._material("d3ae52" if i%3 else "b26a44",.58))

static func _fabric(hex: String, phase: float, direction: Vector3) -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=load("res://assets/coastal_fabric.gdshader")
	material.set_shader_parameter("cloth_color",Color(hex))
	material.set_shader_parameter("phase",phase)
	material.set_shader_parameter("sway_direction",direction)
	return material

static func _laundry(parent: Node3D, from: Vector3, to: Vector3, variant: int) -> void:
	var rope: Array[Vector3]=[]
	for i in range(49):
		var t:=float(i)/48.0
		rope.append(from.lerp(to,t)-Vector3.UP*sin(t*PI)*.30)
	Craft._tube(parent,rope,.014,Craft._material("aa9b78",.97),7)
	var tangent: Vector3=(to-from).normalized()
	var horizontal:=Vector3(tangent.x,0,tangent.z).normalized()
	var normal:=Vector3(-horizontal.z,0,horizontal.x)
	for item in range(4):
		var t:=.20+float(item)*.18
		var anchor:=from.lerp(to,t)-Vector3.UP*sin(t*PI)*.30
		var width:=.56 if item%2 else .79
		var height:=.82 if item%2 else 1.08
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in range(12):
			for col in range(10):
				for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
					var u: float=(float(col)+uv.x)/10.0
					var v: float=(float(row)+uv.y)/12.0
					var folds:=sin(u*PI*5)*(.025+v*.035)
					st.set_uv(Vector2(u,v))
					st.set_normal(normal)
					st.add_vertex(anchor+horizontal*(u-.5)*width-Vector3.UP*(v*height+sin(u*PI)*.025)+normal*(folds+sin(v*PI)*.075))
		var colors:= ["c8c1a5","6d9590","aa8165","d3ccad"]
		Craft._mesh(parent,st.commit(),Vector3.ZERO,_fabric(colors[(item+variant)%4],float(item)*1.8+variant,normal*.11))
		for sign_value in [-1.0,1.0]:
			var peg:=Craft._box(parent,anchor+horizontal*width*.40*sign_value,Vector3(.035,.11,.028),.009,Craft._material("a58b61",.88))
			peg.rotation.y=atan2(horizontal.z,horizontal.x)

static func _gateway(parent: Node3D, at: Vector3) -> void:
	var gate:=Node3D.new()
	gate.name="NacreNorthGate"
	gate.position=at
	parent.add_child(gate)
	var body:=_body(gate,"VillageGateway")
	var stone:=Craft._material("b8ad8c",.92)
	for side in [-1.0,1.0]:
		var x: float=side*3.60
		Craft._box(gate,Vector3(x,1.84,0),Vector3(.64,3.68,.74),.12,stone)
		Craft._box(gate,Vector3(x,.15,0),Vector3(.82,.30,1.02),.10,Craft._material("a1997d",.95))
		Craft._box(gate,Vector3(x,3.57,0),Vector3(.90,.22,1.0),.065,Craft._material("c7b995",.89))
		_box_collision(body,Vector3(x,1.83,0),Vector3(.72,3.66,.88))
		Craft._vine(gate,Vector3(x+side*.23,0,.43),3.7,side*2.5)
		Craft._wall_lantern(gate,Vector3(x,2.15,.46))
	var arch:=SurfaceTool.new()
	arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for block in range(32):
		var start:=float(block)*PI/32.0+.004
		var end:=float(block+1)*PI/32.0-.004
		var shape:=_arch_block(3.22,3.86,start,end,.72)
		var node:=Craft._mesh(gate,shape,Vector3(0,3.64,0),Craft._material(["c1b493","b1a587","c9ba98"][block%3],.92))
		arch.append_from(shape,0,node.transform)
	var collision:=CollisionShape3D.new()
	collision.shape=arch.commit().create_trimesh_shape()
	body.add_child(collision)
	# Bronze tide medallion gives the road a meaningful threshold, not a gate UI.
	var disk:=CylinderMesh.new()
	disk.top_radius=.26
	disk.bottom_radius=.26
	disk.height=.055
	disk.radial_segments=48
	var seal:=Craft._mesh(gate,disk,Vector3(0,7.17,.395),Craft._material("b49b60",.32,.70))
	seal.rotation.x=PI*.5
	for y in [7.08,7.20]:
		var wave: Array[Vector3]=[]
		for i in range(25):
			var t:=float(i)/24
			wave.append(Vector3((t-.5)*.37,y+sin(t*TAU)*.025,.431))
		Craft._tube(gate,wave,.012,Craft._material("6a785e",.36,.6),6)

static func _arch_block(inner: float, outer: float, start: float, end: float, depth: float) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var a:=lerpf(start,end,float(i)/4)
		var b:=lerpf(start,end,float(i+1)/4)
		for z in [-depth*.5,depth*.5]:
			var normal:=Vector3(0,0,-1 if z<0 else 1)
			Craft._triangle(st,Vector3(cos(a)*inner,sin(a)*inner,z),Vector3(cos(a)*outer,sin(a)*outer,z),Vector3(cos(b)*outer,sin(b)*outer,z),normal)
			Craft._triangle(st,Vector3(cos(a)*inner,sin(a)*inner,z),Vector3(cos(b)*outer,sin(b)*outer,z),Vector3(cos(b)*inner,sin(b)*inner,z),normal)
		for radius in [inner,outer]:
			var normal:=Vector3(cos((a+b)*.5),sin((a+b)*.5),0)*(1.0 if radius==outer else -1.0)
			Craft._triangle(st,Vector3(cos(a)*radius,sin(a)*radius,-depth*.5),Vector3(cos(b)*radius,sin(b)*radius,-depth*.5),Vector3(cos(b)*radius,sin(b)*radius,depth*.5),normal)
			Craft._triangle(st,Vector3(cos(a)*radius,sin(a)*radius,-depth*.5),Vector3(cos(b)*radius,sin(b)*radius,depth*.5),Vector3(cos(a)*radius,sin(a)*radius,depth*.5),normal)
	for a in [start,end]:
		var normal:=Vector3(-sin(a),cos(a),0)*(-1.0 if a==start else 1.0)
		Craft._triangle(st,Vector3(cos(a)*inner,sin(a)*inner,-depth*.5),Vector3(cos(a)*outer,sin(a)*outer,-depth*.5),Vector3(cos(a)*outer,sin(a)*outer,depth*.5),normal)
		Craft._triangle(st,Vector3(cos(a)*inner,sin(a)*inner,-depth*.5),Vector3(cos(a)*outer,sin(a)*outer,depth*.5),Vector3(cos(a)*inner,sin(a)*inner,depth*.5),normal)
	return st.commit()
