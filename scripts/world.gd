extends Node3D
## Nacre is a hand-composed island built from original procedural geometry.
var rng := RandomNumberGenerator.new()
var markers: Dictionary = {}
var marker_labels: Dictionary = {}
var collected: Dictionary = {}
var motes: Array[Node3D] = []
var birds: Array[Node3D] = []
var materials: Dictionary = {}
var sight := false
var clock := 0.0
var lighthouse_light: SpotLight3D
var surface_noise: NoiseTexture2D
var surface_normal: NoiseTexture2D
var fountain_drops: Array[MeshInstance3D] = []
var rock_shapes: Array[ArrayMesh] = []
var terrain_material: ShaderMaterial
var grass_material: ShaderMaterial
var vegetation_batches: Array[MultiMeshInstance3D] = []
var path_exclusions: Array = []
var showcase_detail := false
var stone_textures: Array[Texture2D] = []
var bark_material: StandardMaterial3D
var limestone_materials: Dictionary = {}

const Topography = preload("res://content/topography.gd")
const IslandTerrain = preload("res://scripts/island_terrain.gd")
const CoastalLighting = preload("res://scripts/coastal_lighting.gd")
const Verdant = preload("res://scripts/verdant.gd")
const CoastalVillage = preload("res://scripts/coastal_village.gd")
const Architecture = preload("res://scripts/coastal_architecture.gd")
const SanctuaryPediment = preload("res://scripts/sanctuary_pediment.gd")
const CoastalGround = preload("res://scripts/coastal_ground.gd")
const Island = preload("res://content/island.gd")
const Defaults = preload("res://content/defaults.gd")
const POINTS = Island.POINTS

func _ready() -> void:
	rng.seed = 90317
	showcase_detail = Defaults.SETTINGS.showcase_environment
	_build_surface_textures()
	_load_surface_assets()
	_build_environment()
	_build_island()
	_build_paths()
	_build_village()
	_build_ruins()
	_build_nature()
	_build_lore_props()
	_build_points()
	_build_birds()
	set_environment_detail(showcase_detail)

func mat(hex: String, roughness: float = 0.85, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var key := hex + str(roughness) + str(metallic) + str(emission)
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = roughness
	m.metallic = metallic
	if emission <= 0 and surface_noise:
		m.albedo_texture = surface_noise
		m.roughness_texture = surface_noise
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.35
		m.normal_enabled = true
		m.normal_texture = surface_normal
		m.normal_scale = .28
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if stone_textures.size()==3 and hex in ["7d918a","536f69","889b91","435c5d","809080","567571","c1c6b2","c4c1a8","b4baa7","b6bba7","a5ae9e","939f8e","b2b89e","a8b09a","899a95","9eaaa0"]:
			m.set_meta("limestone_hex",hex)
			m.albedo_color = Color(hex).lerp(Color.WHITE,.48)
			m.albedo_texture = stone_textures[0]
			m.normal_texture = stone_textures[1]
			m.roughness_texture = stone_textures[2]
			m.normal_scale = .78
			m.uv1_scale = Vector3.ONE*.5
	if emission > 0:
		m.emission_enabled = true
		m.emission = Color(hex)
		m.emission_energy_multiplier = emission
	materials[key] = m
	return m

func _limestone_material(hex: String) -> ShaderMaterial:
	if limestone_materials.has(hex): return limestone_materials[hex]
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/world_limestone.gdshader")
	material.set_shader_parameter("stone_albedo",stone_textures[0])
	material.set_shader_parameter("stone_normal",stone_textures[1])
	material.set_shader_parameter("stone_roughness",stone_textures[2])
	material.set_shader_parameter("stone_tint",Color(hex).lerp(Color("e0e0cb"),.32))
	limestone_materials[hex]=material
	return material

func _load_surface_assets() -> void:
	# Optional official 2K CC0 maps. Their recorded source/checksums live in
	# assets/materials/SOURCES.md; generated noise remains the offline fallback.
	var stone_dir := "res://assets/materials/rock_wall_02/"
	if ResourceLoader.exists(stone_dir+"basecolor.jpg") and ResourceLoader.exists(stone_dir+"normal_gl.jpg") and ResourceLoader.exists(stone_dir+"roughness.jpg"):
		for file in ["basecolor.jpg","normal_gl.jpg","roughness.jpg"]:
			stone_textures.append(load(stone_dir+file) as Texture2D)
	var bark_dir := "res://assets/materials/bark_brown_01/"
	if ResourceLoader.exists(bark_dir+"basecolor.jpg") and ResourceLoader.exists(bark_dir+"normal_gl.jpg") and ResourceLoader.exists(bark_dir+"roughness.jpg"):
		bark_material = StandardMaterial3D.new()
		bark_material.albedo_color = Color("#b4b5a4")
		bark_material.albedo_texture = load(bark_dir+"basecolor.jpg")
		bark_material.normal_enabled = true
		bark_material.normal_texture = load(bark_dir+"normal_gl.jpg")
		bark_material.normal_scale = .85
		bark_material.roughness_texture = load(bark_dir+"roughness.jpg")
		bark_material.roughness = .94
		bark_material.uv1_triplanar = true
		bark_material.uv1_world_triplanar = true
		bark_material.uv1_scale = Vector3.ONE
		bark_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _build_surface_textures() -> void:
	# One shared seamless microtexture gives plaster, stone and timber a tactile
	# finish. World-space mapping also covers the hand-built island geometry.
	var noise := FastNoiseLite.new()
	noise.seed = 90317
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = .065
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0,Color(.76,.78,.77))
	ramp.set_color(1,Color(1.0,1.0,1.0))
	surface_noise = NoiseTexture2D.new()
	surface_noise.width = 256
	surface_noise.height = 256
	surface_noise.seamless = true
	surface_noise.noise = noise
	surface_noise.color_ramp = ramp
	surface_normal = NoiseTexture2D.new()
	surface_normal.width = 256
	surface_normal.height = 256
	surface_normal.seamless = true
	surface_normal.noise = noise
	surface_normal.as_normal_map = true
	surface_normal.bump_strength = 1.4

func mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	if material.has_meta("limestone_hex"):
		node.material_override = _limestone_material(material.get_meta("limestone_hex"))
	node.position = at + (Vector3.UP*Topography.height_at(at.x,at.z) if parent==self else Vector3.ZERO)
	parent.add_child(node)
	return node

func box(parent: Node3D, at: Vector3, size: Vector3, color: String, solid: bool = false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var n := mesh(parent,b,at,mat(color))
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		n.add_child(body)
	return n

func cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: String, top: float = -1.0, sides: int = 32) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius if top < 0 else top
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = maxi(sides,48)
	return mesh(parent,c,at,mat(color))

func _cylinder_obstacle(parent: Node3D, at: Vector3, radius: float, height: float, label: String) -> StaticBody3D:
	# A few simple bodies make substantial landmarks solid to both hero and
	# camera. Foliage, trim and small stones deliberately remain non-blocking.
	var body := StaticBody3D.new()
	body.name = label
	body.position = at + (Vector3.UP*Topography.height_at(at.x,at.z) if parent==self else Vector3.ZERO)
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body

func orb(parent: Node3D, at: Vector3, size: Vector3, color: String, emission: float = 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1
	s.height = 2
	s.radial_segments = 40
	s.rings = 20
	var n := mesh(parent,s,at,mat(color,.85,0,emission))
	n.scale = size
	return n

func ring(parent: Node3D, at: Vector3, radius: float, color: String, thickness: float = 0.035) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius - thickness
	t.outer_radius = radius + thickness
	t.rings = 72
	t.ring_segments = 16
	return mesh(parent,t,at,mat(color,.4,.35,.35))

func _build_environment() -> void:
	CoastalLighting.build(self)
	var water := PlaneMesh.new()
	water.size = Vector2(650,650)
	water.subdivide_width = 160
	water.subdivide_depth = 160
	var wm := ShaderMaterial.new()
	wm.shader = load("res://assets/water.gdshader")
	mesh(self,water,Vector3(0,-1.4,0),wm)

func _build_island() -> void:
	var edge := PackedVector2Array()
	for i in range(64):
		var angle := float(i)/64.0*TAU
		var jitter := rng.randf_range(.96,1.04)
		edge.append(Vector2(cos(angle)*31*jitter,sin(angle)*44*jitter-13))
	var terrain_shape := IslandTerrain.mesh(edge)
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = load("res://assets/world_ground.gdshader")
	var soil_dir := "res://assets/materials/sparse_grass/"
	if ResourceLoader.exists(soil_dir+"basecolor.jpg") and ResourceLoader.exists(soil_dir+"normal_gl.jpg") and ResourceLoader.exists(soil_dir+"roughness.jpg"):
		terrain_material.set_shader_parameter("soil_albedo",load(soil_dir+"basecolor.jpg"))
		terrain_material.set_shader_parameter("soil_normal",load(soil_dir+"normal_gl.jpg"))
		terrain_material.set_shader_parameter("soil_roughness",load(soil_dir+"roughness.jpg"))
		terrain_material.set_shader_parameter("use_pbr",true)
	var land := mesh(self,terrain_shape,Vector3.ZERO,terrain_material)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = land.mesh.create_trimesh_shape()
	body.add_child(shape)
	land.add_child(body)
	CoastalGround.build_coast(self,edge)
	_build_shore_foam(edge)
	# Invisible safety floor: shoreline boundary is enforced in main.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var ground := BoxShape3D.new()
	ground.size = Vector3(75,1,110)
	floor_shape.shape = ground
	floor_shape.position = Vector3(0,-.65,-13)
	floor_body.add_child(floor_shape)
	add_child(floor_body)

func _build_shore_foam(edge: PackedVector2Array) -> void:
	# A single transparent ribbon, kept below the playable ledge, breaks the
	# water/rock junction without a particle storm or changes to water lighting.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(edge.size()):
		var next := (i + 1) % edge.size()
		var inner_a := edge[i] + (edge[i]-Vector2(0,-13)).normalized()*1.35
		var inner_b := edge[next] + (edge[next]-Vector2(0,-13)).normalized()*1.35
		var outer_a := edge[i] + (edge[i]-Vector2(0,-13)).normalized()*4.3
		var outer_b := edge[next] + (edge[next]-Vector2(0,-13)).normalized()*4.3
		var corners := [inner_a,inner_b,outer_b,outer_a]
		var uvs := [Vector2(float(i)/64,0),Vector2(float(i+1)/64,0),Vector2(float(i+1)/64,1),Vector2(float(i)/64,1)]
		for v in [0,2,1,0,3,2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[v])
			st.add_vertex(Vector3(corners[v].x,-1.23,corners[v].y))
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/world_foam.gdshader")
	var foam := mesh(self,st.commit(),Vector3.ZERO,material)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _paving_mesh() -> ArrayMesh:
	return CoastalGround.paving_mesh()

func path(points: Array, width: float = 2.2) -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var columns := maxi(3,int(width*2/.47))
	for j in range(points.size()-1):
		var a: Vector3 = points[j]
		var b: Vector3 = points[j+1]
		path_exclusions.append([Vector2(a.x,a.z),Vector2(b.x,b.z),width+.35])
		var direction := (b-a).normalized()
		var cross_path := Vector3(direction.z,0,-direction.x)
		var length := a.distance_to(b)
		var yaw := atan2(direction.x,direction.z)
		# A sampled surface follows both terrace ramps without floating slabs.
		var foundation := mesh(self,IslandTerrain.path_strip(a,b,width*2+.16),Vector3.ZERO,mat("47483e"))
		foundation.set_meta("surface_kind","path_backing")
		var rows := maxi(1,int(length/.59))
		for row in range(rows+1):
			for col in range(columns):
				var progress := (float(row)+float(col%2)*.42)/float(rows)
				if progress>1.02: continue
				var center := a.lerp(b,progress)+cross_path*((float(col)+.5)/columns-.5)*width*2
				center+=cross_path*rng.randf_range(-.045,.045)
				center.y=Topography.height_at(center.x,center.z)-.0925+rng.randf_range(-.001,.001)
				var scale := Vector3(width*2/columns*.985,.075,rng.randf_range(.56,.59))
				var dz := (Topography.height_at(center.x,center.z+.02)-Topography.height_at(center.x,center.z-.02))/.04
				var normal := Vector3(0,1,-dz).normalized()
				var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,yaw+rng.randf_range(-.045,.045))*Basis.from_scale(scale)
				transforms.append(Transform3D(basis,center))
				var tint := rng.randf_range(.83,1.04)
				colors.append(Color(tint,tint,tint))
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=_paving_mesh()
	multi.instance_count=transforms.size()
	var paving_bounds := AABB()
	for i in range(transforms.size()):
		multi.set_instance_transform(i,transforms[i])
		multi.set_instance_color(i,colors[i])
		var stone_bounds: AABB=transforms[i]*multi.mesh.get_aabb()
		paving_bounds=stone_bounds if i==0 else paving_bounds.merge(stone_bounds)
	# Explicit bounds keep culling accurate without renderer-side readback.
	multi.custom_aabb=paving_bounds
	var paving := MultiMeshInstance3D.new()
	paving.set_meta("surface_kind","paving")
	paving.set_meta("stone_transforms",transforms)
	paving.multimesh=multi
	var material := mat("899a95",.84).duplicate() as StandardMaterial3D
	material.vertex_color_use_as_albedo=true
	paving.material_override=_limestone_material("9b9480") if stone_textures.size()==3 else material
	add_child(paving)

func _build_paths() -> void:
	path([Vector3(0,0,22.55),Vector3(0,0,12),Vector3(-1,0,2),Vector3(1,0,-9),Vector3(-2,0,-21),Vector3(2,0,-31),Vector3(0,0,-44)],2.0)
	path([Vector3(0,0,8),Vector3(-9,0,4),Vector3(-15,0,0)],1.5)
	path([Vector3(0,0,-7),Vector3(8,0,-5),Vector3(14,0,-8)],1.5)
	path([Vector3(-2,0,-17),Vector3(-9,0,-22)],1.5)
	# Navigation through pools of warm lantern light.
	for p in [Vector3(4,0,18),Vector3(-4,0,4),Vector3(4,0,-8),Vector3(-5,0,-17),Vector3(5,0,-28)]:
		lantern(p)

func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, color: Color = Color.WHITE) -> void:
	# Godot uses clockwise front faces. This explicit test also protects roofs
	# from the inverted-winding defect found during the character art pass.
	var vertices := [a,b,c] if (b-a).cross(c-a).dot(outward)<0 else [a,c,b]
	for v in vertices:
		st.set_normal(outward.normalized())
		st.set_color(color)
		st.set_uv(Vector2(v.x,v.z))
		st.add_vertex(v)

func building(at: Vector3, size: Vector3, color: String, turn: float = 0.0) -> void:
	Architecture.build(self,at,size,color,turn)

func _build_village() -> void:
	building(Vector3(-11,0,16),Vector3(5.5,3.8,5),"c3b89b",.15)
	building(Vector3(9,0,15),Vector3(5.4,4.5,5.6),"dfcfac",-.12)
	building(Vector3(17,0,8),Vector3(4.4,3.6,5),"b8b49a",.32)
	building(Vector3(-18,0,7),Vector3(4.2,3.1,4.3),"d1c4a1",-.2)
	CoastalVillage.build(self)
	# The timber landing meets the existing walkable plane: no boot-deep gap
	# or raised lip. Its visible end rail sits inside the shoreline boundary.
	for i in range(13):
		var plank := box(self,Vector3(0,-.17,23+float(i)*.42),Vector3(4.4,.23,.36),"776b55")
		plank.name = "LandingPlank"+str(i)
	for x in [-2.1,2.1]:
		for z in [23,25.5,28.18]:
			cylinder(self,Vector3(x,-.1,z),.16,2.2,"635b48")
			cylinder(self,Vector3(x,.78,z),.2,.12,"c3af7e")
	var end_rail := box(self,Vector3(0,.70,28.18),Vector3(4.4,.14,.16),"776b55",true)
	end_rail.name = "LandingEndRail"
	box(self,Vector3(0,.30,28.18),Vector3(4.4,.09,.12),"635b48")
	Architecture.build_fishing_boat(self,Vector3(5,-.9,29),.35)
	# Lighthouse: Nacre's distinctive warm white tower.
	var tower_at := Vector3(-23,0,15)
	cylinder(self,tower_at+Vector3(0,.4,0),3.0,.8,"a7ac99")
	cylinder(self,tower_at+Vector3(0,5.8,0),2.3,11.0,"d3cfb1",1.65,20)
	for h in [1.6,5.2,8.8]:
		cylinder(self,tower_at+Vector3(0,h,0),2.35-h*.055,.3,"648c8c",2.35-h*.055,20)
	cylinder(self,tower_at+Vector3(0,11.5,0),2.35,.35,"b6b291",2.35,20)
	cylinder(self,tower_at+Vector3(0,12.2,0),1.42,1.2,"3f666a",1.42,16)
	orb(self,tower_at+Vector3(0,12.25,0),Vector3(.9,.6,.9),"ffda83",3)
	for i in range(8):
		var ang := float(i)/8*TAU
		cylinder(self,tower_at+Vector3(cos(ang)*1.5,12.3,sin(ang)*1.5),.06,1.5,"c4b482",.06,6)
	cylinder(self,tower_at+Vector3(0,13.25,0),2.0,1.0,"355963",0,16)
	lighthouse_light = SpotLight3D.new()
	lighthouse_light.position = tower_at+Vector3(0,12.4,0)
	lighthouse_light.light_color = Color("#ffe0a1")
	lighthouse_light.light_energy = 6
	lighthouse_light.spot_range = 65
	lighthouse_light.spot_angle = 17
	lighthouse_light.rotation.x = -.12
	add_child(lighthouse_light)
	# Fishing racks and the first clue's net.
	for x in [-17,-13]:
		cylinder(self,Vector3(x,1.3,0),.08,2.6,"806d50")
	for i in range(9):
		box(self,Vector3(-17+float(i)*.5,1.3,0),Vector3(.025,1.7,.025),"b4ab81")
	for i in range(6):
		box(self,Vector3(-15,.5+float(i)*.3,0),Vector3(4,.025,.025),"b4ab81")
	for i in range(8):
		var at := Vector3(rng.randf_range(-18,-13),.25,rng.randf_range(1.0,3.5))
		cylinder(self,at,.33,.5,"9c7655",.3)
	# Banner ropes and sea-blue cloth.
	for x in [-4.2,4.2]:
		cylinder(self,Vector3(x,3.5,12),.075,7,"867854")
	box(self,Vector3(0,5.8,12),Vector3(8.4,.025,.025),"c7b785")
	for i in range(9):
		_pennant(Vector3(-3.6+float(i)*.9,5.8,12),.55,.86,["62918b","d5b780","b57666"][i%3],float(i)*.73)

func _pennant(at: Vector3, width: float, height: float, color: String, phase: float) -> void:
	# Subdivided woven cloth, pinned only along its top edge. The tapered lower
	# silhouette, droop and traveling wave make a pennant rather than a box.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(10):
		for col in range(7):
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var uv := Vector2((float(col)+corner.x)/7.0,(float(row)+corner.y)/10.0)
				var taper := 1.0-smoothstep(.55,1.0,uv.y)*.9
				st.set_normal(Vector3.BACK)
				st.set_uv(uv)
				st.add_vertex(Vector3((uv.x-.5)*width*taper,-uv.y*height-.035*sin(uv.x*PI),sin(uv.x*PI*3)*.012*uv.y))
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/world_pennant.gdshader")
	material.set_shader_parameter("dye_color",Color(color))
	material.set_shader_parameter("phase",phase)
	mesh(self,st.commit(),at,material)

func column(at: Vector3, height: float, broken: bool = false) -> void:
	_cylinder_obstacle(self,at+Vector3(0,(height+.55)*.5,0),.52,height+.55,"ColumnObstacle")
	box(self,at+Vector3(0,.12,0),Vector3(1.3,.24,1.3),"c4c1a8")
	CoastalGround.fluted_column(self,at,height,broken)
	cylinder(self,at+Vector3(0,height+.2,0),.64,.25,"dad5b8",.64,64)
	if not broken:
		box(self,at+Vector3(0,height+.4,0),Vector3(1.3,.2,1.3),"d5ceb0")

func _build_ruins() -> void:
	# Drowned bell house, its bell still hanging.
	for x in [12.4,15.6]:
		column(Vector3(x,0,-9),5.1)
	box(self,Vector3(14,5.6,-9),Vector3(5.0,.6,1.8),"b4b79e")
	cylinder(self,Vector3(14,3.8,-9),1.0,1.5,"8d977c",.5,20)
	ring(self,Vector3(14,3.1,-9),1.0,"c0ac6e",.07)
	cylinder(self,Vector3(14,.12,-8),2.8,.18,"999f8d",2.8,24)
	# A quiet memorial grove.
	var memorial := box(self,Vector3(-9,1.35,-22),Vector3(1.8,2.7,.7),"b6bba7",true)
	memorial.rotation.y = -.15
	var disk := cylinder(self,Vector3(-9,2.2,-21.58),.38,.08,"c3a777",.38,32)
	disk.rotation.x = PI*.5
	for i in range(7):
		cylinder(self,Vector3(-10+float(i)*.3,.16,-21),.08,.32,"e7d8ac",.08,8)
		orb(self,Vector3(-10+float(i)*.3,.36,-21),Vector3(.035,.08,.035),"ffd49b",2)
	# Preparation shrine.
	_cylinder_obstacle(self,Vector3(2,.38,-29),1.8,.88,"MoonwellObstacle")
	cylinder(self,Vector3(2,.3,-29),1.8,.6,"8a9f91",1.8,20)
	cylinder(self,Vector3(2,.65,-29),1.15,.2,"c8c5a6",1.15,20)
	ring(self,Vector3(2,.78,-29),.8,"d7bd7b",.045)
	orb(self,Vector3(2,1.45,-29),Vector3(.22,.38,.22),"7de1d1",2)
	for p in [Vector3(-2,0,-30),Vector3(6,0,-30)]:
		column(p,2.8,true)
	# Circular sanctuary and monumental broken colonnade.
	cylinder(self,Vector3(0,-.045,-47.3),8.3,.03,"919c8e",8.3,96)
	ring(self,Vector3(0,-.025,-47.3),7.8,"c4b98d",.10)
	ring(self,Vector3(0,-.025,-47.3),6.5,"667e79",.05)
	ring(self,Vector3(0,-.025,-47.3),3.7,"b5b494",.04)
	for i in range(12):
		var a := float(i)/12*TAU
		var p := Vector3(cos(a)*10.5,0,-44+sin(a)*10.5)
		if p.z > -37: continue
		column(p,rng.randf_range(3.0,5.8),i%3==0)
	for x in [-6,6]:
		column(Vector3(x,0,-49),6.2)
	box(self,Vector3(0,6.8,-49),Vector3(13.5,.65,1.5),"b4baa7")
	SanctuaryPediment.build(self,Vector3(0,Topography.height_at(0,-49),-49))
	_build_mural()
	for i in range(18):
		var p := Vector3(rng.randf_range(-10,10),.25,rng.randf_range(-54,-51))
		var stone := box(self,p,Vector3(rng.randf_range(.5,1.4),.5,rng.randf_range(.5,1.3)),"a5ae9e")
		stone.rotation = Vector3(.1,rng.randf()*TAU,.1)
	# Bronze braziers at entrance.
	for x in [-6.5,6.5]:
		cylinder(self,Vector3(x,.7,-35),.5,1.4,"766f52",.35)
		cylinder(self,Vector3(x,1.5,-35),.4,.35,"b6a16b",.65)
		orb(self,Vector3(x,1.95,-35),Vector3(.3,.6,.3),"67d6c6",2.3)
		lantern(Vector3(x,0,-35),true)

func _build_mural() -> void:
	# The Ninth Tide: an original image authored specifically for this sanctuary.
	# Physical plaster backing and slim bronze reveals let the painting sit
	# naturally inside the architecture without turning into a luminous screen.
	var backing := box(self,Vector3(0,3.0,-50.28),Vector3(11.2,5.9,.38),"7e948b",true)
	backing.name = "MuralBacking"
	box(self,Vector3(0,.23,-49.93),Vector3(11.6,.46,.7),"a8b09a")
	box(self,Vector3(0,5.95,-50.1),Vector3(11.5,.24,.65),"b4baa7")
	var panel := QuadMesh.new()
	panel.size = Vector2(10.2,3.4)
	var mural_mat := StandardMaterial3D.new()
	mural_mat.albedo_texture = load("res://assets/ninth_tide_mural.png")
	mural_mat.roughness = .92
	mural_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mural_mat.emission_enabled = true
	mural_mat.emission_texture = mural_mat.albedo_texture
	mural_mat.emission = Color.WHITE
	mural_mat.emission_energy_multiplier = .12
	mesh(self,panel,Vector3(0,3.4,-50.055),mural_mat)
	var bronze := mat("b8a36e",.37,.72)
	for y in [1.62,5.18]:
		var rail := box(self,Vector3(0,y,-49.99),Vector3(10.55,.095,.10),"b8a36e")
		rail.material_override = bronze
		box(self,Vector3(0,y+(.11 if y>3 else -.11),-50.02),Vector3(10.7,.055,.065),"475f58")
	for x in [-5.23,5.23]:
		var side := box(self,Vector3(x,3.4,-49.99),Vector3(.095,3.65,.10),"b8a36e")
		side.material_override = bronze
		for y in [1.62,5.18]:
			var boss := cylinder(self,Vector3(x,y,-49.9),.13,.055,"b8a36e",.13,16)
			boss.rotation.x = PI*.5
			boss.material_override = bronze
	# Fine seam lines and a raised tide relief below the ceramic panel.
	for x in [-3.6,-1.8,0.0,1.8,3.6]:
		box(self,Vector3(x,.88,-50.065),Vector3(.025,1.05,.025),"526f68")
	for i in range(9):
		var wave := ring(self,Vector3(-4.0+float(i),1.17,-50.04),.17,"a5b199",.019)
		wave.rotation.x = PI*.5

func _branch(root: Node3D, from: Vector3, to: Vector3, thickness: float, tip: float) -> void:
	# Bent, tapering bark tubes with slight radial ridges, rather than straight
	# primitive cylinders. Ends still match the authored branch attachment points.
	var axis := (to-from).normalized()
	var frame := Basis(Quaternion(Vector3.UP,axis))
	var sway := frame.x*minf(from.distance_to(to)*.12,.13)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in range(6):
		var t0 := float(band)/6.0
		var t1 := float(band+1)/6.0
		for side in range(12):
			var a0 := float(side)*TAU/12.0
			var a1 := float(side+1)*TAU/12.0
			var points: Array[Vector3] = []
			for item in [Vector2(t0,a0),Vector2(t1,a0),Vector2(t1,a1),Vector2(t0,a1)]:
				var t: float = item.x
				var a: float = item.y
				var radius := lerpf(thickness,tip,t)*(1.0+sin(a*3.0+t*5.0)*.08)
				points.append(from.lerp(to,t)+sway*sin(t*PI)+frame*Vector3(cos(a)*radius,0,sin(a)*radius))
			var n := frame*Vector3(cos((a0+a1)*.5),0,sin((a0+a1)*.5))
			_triangle(st,points[0],points[1],points[2],n)
			_triangle(st,points[0],points[2],points[3],n)
	mesh(root,st.commit(),Vector3.ZERO,bark_material if bark_material else mat("69664c"))

func _rock_shape(index: int) -> ArrayMesh:
	if rock_shapes.is_empty():
		for variation in range(4):
			var sphere := SphereMesh.new()
			sphere.radius = 1.0
			sphere.height = 2.0
			sphere.radial_segments = 40
			sphere.rings = 24
			var arrays := sphere.get_mesh_arrays()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for j in range(vertices.size()):
				var v := vertices[j]
				var phase := float(variation)*2.1
				var warp := sin(v.x*4.2+phase)*sin(v.z*3.7-v.y*2.1)*.17+cos(v.y*5.2+v.x*2.4)*.07
				v*=1.0+warp
				v.y=maxf(v.y,-.62)
				vertices[j]=v
				normals[j]=(v+Vector3(sin(v.z*4.1)*.12,.08,cos(v.x*3.7)*.12)).normalized()
			arrays[Mesh.ARRAY_VERTEX]=vertices
			arrays[Mesh.ARRAY_NORMAL]=normals
			var stone := ArrayMesh.new()
			stone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			rock_shapes.append(stone)
	return rock_shapes[index%rock_shapes.size()]

func tree(at: Vector3, size: float, cypress: bool = false) -> void:
	var root := Node3D.new()
	root.position = at+Vector3.UP*Topography.height_at(at.x,at.z)
	root.scale = Vector3.ONE*size
	add_child(root)
	_cylinder_obstacle(root,Vector3(.02,1.2,.04),.24,2.5,"TreeTrunkObstacle")
	_branch(root,Vector3(0,0,0),Vector3(.09,1.3,.04),.25,.14)
	for i in range(4):
		var angle := float(i)*TAU/4+.35
		_branch(root,Vector3(.02,.32,0),Vector3(cos(angle)*.47,.015,sin(angle)*.47),.10,.018)
	_branch(root,Vector3(.09,1.3,.04),Vector3(-.08,2.5,.12),.14,.065)
	if not cypress:
		for i in range(4):
			var a := float(i)*1.57+.3
			var fork := Vector3(cos(a)*.62,1.8+float(i%2)*.23,sin(a)*.62)
			var end := Vector3(cos(a)*1.3,2.5+float(i%2)*.37,sin(a)*1.3)
			_branch(root,Vector3(.03,1.15,0),fork,.10,.07)
			_branch(root,fork,end,.07,.025)
	vegetation_batches.append_array(Verdant.add_tree_canopy(root,cypress))

func _vegetation_clear(at: Vector3) -> bool:
	if Vector2(at.x/29.0,(at.z+13.0)/43.0).length()>.92 or at.z < -33.0: return false
	var p := Vector2(at.x,at.z)
	if Rect2(Vector2(-14.2,6.8),Vector2(5.0,3.8)).has_point(p): return false
	# The landing is its own surface, independent of the stone path endpoint.
	# A generous border also keeps bending blades and broad leaves off boards.
	if Rect2(Vector2(-2.8,22.2),Vector2(5.6,6.6)).has_point(p): return false
	for segment in path_exclusions:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var t := clampf((p-a).dot(b-a)/(b-a).length_squared(),0.0,1.0)
		if p.distance_to(a.lerp(b,t))<float(segment[2]): return false
	for key in POINTS:
		var point: Vector3 = POINTS[key]
		if p.distance_to(Vector2(point.x,point.z))<1.65: return false
	for encounter in [Vector2(-10,-3),Vector2(10,-12),Vector2(-5,-23),Vector2(14,-25)]:
		if p.distance_to(encounter)<2.6: return false
	for footprint in [[Vector2(-11,16),Vector2(3.5,3.2)],[Vector2(9,15),Vector2(3.5,3.6)],[Vector2(17,8),Vector2(3.2,3.4)],[Vector2(-18,7),Vector2(3.0,3.0)]]:
		var d: Vector2 = (p-footprint[0]).abs()
		var extent: Vector2 = footprint[1]
		if d.x<extent.x and d.y<extent.y: return false
	return true

func _grass_shape(broadleaf: bool = false) -> ArrayMesh:
	return Verdant.grass_mesh(broadleaf)

func _build_groundcover() -> void:
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 431905
	var patch_noise := FastNoiseLite.new()
	patch_noise.seed = 731
	patch_noise.frequency = .22
	patch_noise.fractal_octaves = 2
	var chunks: Dictionary = {}
	var broad_chunks: Dictionary = {}
	var planted := 0
	# Dense coastal drifts, with sparse pockets between them. Rejecting a point
	# removes it completely; no invisible underwater instances consume a draw.
	for attempt in range(110000):
		if planted>=19000: break
		var p := Vector3(seed_rng.randf_range(-28,28),-.035,seed_rng.randf_range(-33,27))
		p.y+=Topography.height_at(p.x,p.z)
		if not _vegetation_clear(p): continue
		var patch := patch_noise.get_noise_2d(p.x,p.z)*.5+.5
		if seed_rng.randf()>smoothstep(.22,.68,patch)*.76+.18: continue
		var cell := Vector2i(floori(p.x/8.0),floori(p.z/8.0))
		if not chunks.has(cell): chunks[cell]=[]
		var scale := seed_rng.randf_range(.65,1.20)
		# Weeds stay low near pathways, tall only in the sea-facing drifts.
		var basis := Basis(Vector3.UP,seed_rng.randf()*TAU).scaled(Vector3(scale,scale*(.65+patch*.55),scale))
		chunks[cell].append([p,basis,Color(seed_rng.randf(),seed_rng.randf(),patch,1.0)])
		if planted%19==0:
			if not broad_chunks.has(cell): broad_chunks[cell]=[]
			broad_chunks[cell].append([p,basis.scaled(Vector3.ONE*1.25),Color(seed_rng.randf(),seed_rng.randf(),patch,1.0)])
		planted+=1
	grass_material = ShaderMaterial.new()
	grass_material.shader = load("res://assets/world_grass.gdshader")
	var low_material := grass_material.duplicate() as ShaderMaterial
	low_material.set_shader_parameter("root_color",Color("#314b39"))
	low_material.set_shader_parameter("tip_color",Color("#6d9564"))
	low_material.set_shader_parameter("wind_strength",.08)
	_groundcover_chunks(chunks,_grass_shape(),grass_material,"grass")
	_groundcover_chunks(broad_chunks,_grass_shape(true),low_material,"herbage")

func _groundcover_chunks(chunks: Dictionary, shape: ArrayMesh, material: ShaderMaterial, kind: String) -> void:
	for cell in chunks:
		var origin := Vector3(float(cell.x)*8.0+4.0,0,float(cell.y)*8.0+4.0)
		var entries: Array = chunks[cell]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = shape
		multi.instance_count = entries.size()
		multi.custom_aabb = AABB(Vector3(-4.6,-.15,-4.6),Vector3(9.2,5.8,9.2))
		for i in range(entries.size()):
			var item: Array = entries[i]
			multi.set_instance_transform(i,Transform3D(item[1],item[0]-origin))
			multi.set_instance_custom_data(i,item[2])
		var batch := MultiMeshInstance3D.new()
		batch.name = "Coastal"+kind.capitalize()+str(cell.x)+"_"+str(cell.y)
		batch.position = origin
		batch.multimesh = multi
		batch.material_override = material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.set_meta("vegetation_kind",kind)
		batch.visibility_range_end = 51.0
		batch.visibility_range_end_margin = 2.0
		vegetation_batches.append(batch)
		add_child(batch)

func set_environment_detail(showcase: bool) -> void:
	# Public hook for an in-game quality option. All instances remain allocated,
	# so switching density is immediate and never rebuilds the island.
	showcase_detail = showcase
	if terrain_material: terrain_material.set_shader_parameter("detail_strength",1.0 if showcase else .7)
	for batch in vegetation_batches:
		var kind: String = batch.get_meta("vegetation_kind","foliage")
		var grass := kind=="grass" or kind=="herbage"
		var fraction := 1.0 if showcase else (.78 if grass else .88)
		batch.multimesh.visible_instance_count = maxi(1,int(batch.multimesh.instance_count*fraction))
		batch.visibility_range_end = (70.0 if showcase else 48.0) if grass else (110.0 if showcase else 85.0)
		if grass:
			var material := batch.material_override as ShaderMaterial
			material.set_shader_parameter("fade_start",48.0 if showcase else 29.0)
			material.set_shader_parameter("fade_end",64.0 if showcase else 43.0)
		else:
			var material := batch.material_override as ShaderMaterial
			material.set_shader_parameter("detail_fade",1.0)
			material.set_shader_parameter("fade_start",85.0 if showcase else 62.0)
			material.set_shader_parameter("fade_end",102.0 if showcase else 78.0)

func _build_nature() -> void:
	for p in [Vector3(-21,0,-8),Vector3(-23,0,-17),Vector3(-17,0,-24),Vector3(-14,0,-28),Vector3(22,0,-1),Vector3(24,0,-13),Vector3(20,0,-25),Vector3(14,0,-29),Vector3(-15,0,21),Vector3(17,0,20)]:
		tree(p,rng.randf_range(1.0,1.6),true)
	for p in [Vector3(-7,0,-13),Vector3(-16,0,-16),Vector3(12,0,-18),Vector3(8,0,2),Vector3(-7,0,24),Vector3(21,0,13),Vector3(-23,0,1)]:
		tree(p,rng.randf_range(.8,1.2))
	for i in range(95):
		var x := rng.randf_range(-28,28)
		var z := rng.randf_range(-52,27)
		if Vector2(x/29,(z+13)/43).length() > .93 or absf(x) < 5: continue
		var rock := mesh(self,_rock_shape(i),Vector3(x,.15,z),mat(["7d918a","536f69","889b91"][i%3]))
		rock.scale = Vector3(rng.randf_range(.3,1.1),rng.randf_range(.3,.8),rng.randf_range(.3,1.0))
		rock.rotation.y = rng.randf()*TAU
	_build_groundcover()
	vegetation_batches.append_array(Verdant.add_meadow_accents(self,Callable(self,"_vegetation_clear")))
	for i in range(30):
		var p := Vector3(rng.randf_range(-20,20),rng.randf_range(.6,2.5),rng.randf_range(-30,20))
		var mote := orb(self,p,Vector3.ONE*.035,"dfc991",1.8)
		motes.append(mote)

func _prop_label(parent: Node3D, at: Vector3, words: String, color: String, pixel: float = .0024) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = words
	label.font_size = 48
	label.pixel_size = pixel
	label.modulate = Color(color)
	label.outline_size = 0
	label.no_depth_test = false
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(label)
	return label

func _build_lore_props() -> void:
	# A well-travelled camp kit: orange canvas, bronze buckles, a rolled bedroll
	# and a sealed letter. Its miniature material story reads before the label.
	var kit := Node3D.new()
	kit.position = POINTS["camp_letter"]
	add_child(kit)
	box(kit,Vector3(0,.26,0),Vector3(1.25,.52,.95),"6b6250")
	for x in [-.48,.48]:
		box(kit,Vector3(x,.26,.49),Vector3(.09,.51,.04),"a28c63")
	var pack := orb(kit,Vector3(-.18,.80,-.05),Vector3(.40,.40,.24),"b96634")
	pack.rotation.z = -.15
	for x in [-.39,.05]:
		box(kit,Vector3(x,.80,.17),Vector3(.055,.63,.04),"5b5040")
		box(kit,Vector3(x,.71,.20),Vector3(.09,.075,.025),"d2b875")
	var bedroll := cylinder(kit,Vector3(-.18,1.15,-.03),.14,.88,"8a9e88",.14,18)
	bedroll.rotation.z = PI*.5
	box(kit,Vector3(.35,.57,.20),Vector3(.42,.045,.48),"e8d6a5")
	box(kit,Vector3(.35,.597,.20),Vector3(.32,.008,.012),"9c7650")
	var seal := cylinder(kit,Vector3(.35,.61,.23),.055,.018,"b56d4e",.055,16)
	seal.material_override = mat("b56d4e",.38,.08)
	_prop_label(kit,Vector3(-.17,.88,.197),"CHB","f4ddb4",.0022)
	_prop_label(kit,Vector3(0,.31,.505),"CAMP HALF-BLOOD","dfcc9f",.00145)

	# Iris's message fountain: a wet stone basin, falling droplets and a small
	# spectral arc which shimmers in the water spray rather than flooding town.
	var fountain := Node3D.new()
	fountain.position = POINTS["iris_message"]
	add_child(fountain)
	cylinder(fountain,Vector3(0,.12,0),1.1,.24,"9aa792",1.1,32)
	cylinder(fountain,Vector3(0,.33,0),.88,.24,"bdc2a8",.96,32)
	var basin := cylinder(fountain,Vector3(0,.46,0),.80,.025,"4f9596",.80,40)
	basin.material_override = mat("4f9596",.23,.25,.08)
	ring(fountain,Vector3(0,.47,0),.88,"c5bea0",.105)
	cylinder(fountain,Vector3(0,.76,-.25),.17,.63,"9dafa0",.11,16)
	var lip := ring(fountain,Vector3(0,1.10,-.25),.21,"c4af73",.035)
	lip.scale = Vector3(1.0,.7,1.0)
	var rainbow := SurfaceTool.new()
	rainbow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(48):
		for uv in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var t: float = (float(segment)+uv.x)/48.0
			var angle: float = t*PI
			var radius: float = 1.0+uv.y*.30
			rainbow.set_uv(Vector2(t,uv.y))
			rainbow.set_normal(Vector3.BACK)
			rainbow.add_vertex(Vector3(cos(angle)*radius,.49+sin(angle)*radius,-.25))
	var iris_mat := ShaderMaterial.new()
	iris_mat.shader = load("res://assets/world_iris.gdshader")
	var arc := mesh(fountain,rainbow.commit(),Vector3.ZERO,iris_mat)
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(7):
		var drop := orb(fountain,Vector3(sin(float(i)*1.9)*.14,.52+float(i)*.08,-.18+cos(float(i))* .12),Vector3(.018,.045,.018),"a6d5cf",.22)
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fountain_drops.append(drop)
	_prop_label(fountain,Vector3(0,.27,.967),"ΙΡΙΣ","536f68",.003)

	# The oracle tablet remains outside the sanctuary's clear central route.
	var oracle := Node3D.new()
	oracle.position = POINTS["prophecy"]
	add_child(oracle)
	box(oracle,Vector3(0,.15,0),Vector3(1.25,.30,.95),"939f8e")
	var tablet_root := Node3D.new()
	tablet_root.position = Vector3(0,1.02,0)
	tablet_root.rotation.x = -.16
	oracle.add_child(tablet_root)
	box(tablet_root,Vector3.ZERO,Vector3(.92,1.55,.19),"b2b89e")
	for x in [-.37,.37]:
		box(tablet_root,Vector3(x,0,.104),Vector3(.018,1.36,.012),"877b55")
	for y in [-.66,.66]:
		box(tablet_root,Vector3(0,y,.104),Vector3(.75,.018,.012),"877b55")
	_prop_label(tablet_root,Vector3(0,.39,.106),"IX","6e7154",.005)
	_prop_label(tablet_root,Vector3(0,.02,.106),"ΜΝΗΜΗ\nΘΑΛΑΣΣΑ\nΕΛΕΥΘΕΡΙΑ","657a6b",.0025)
	for i in range(3):
		box(tablet_root,Vector3(0,-.34-float(i)*.065,.103),Vector3(.48-float(i)*.065,.012,.009),"8e977e")

func lantern(at: Vector3, low: bool = false) -> void:
	if not low:
		cylinder(self,at+Vector3(0,1.35,0),.055,2.7,"6d725d",.04,6)
		box(self,at+Vector3(0,2.65,0),Vector3(.46,.12,.46),"b9aa77")
		var glass := box(self,at+Vector3(0,2.4,0),Vector3(.27,.4,.27),"ffd58e")
		glass.material_override = mat("ffd58e",.5,0,1.8)
	var light := OmniLight3D.new()
	light.position = at+Vector3(0,2.25+Topography.height_at(at.x,at.z),0)
	light.light_color = Color("#83e2ce") if low else Color("#ffd799")
	light.light_energy = 1.2
	light.omni_range = 5.5
	add_child(light)

func _build_points() -> void:
	for id in POINTS:
		var p: Vector3 = POINTS[id]
		var root := Node3D.new()
		add_child(root)
		root.position = p
		var color := "e0c18a"
		if str(id).begins_with("herb"):
			color = "96d7b7"
			for i in range(5):
				var leaf := orb(root,Vector3(cos(float(i)*1.3)*.22,.22,sin(float(i)*1.3)*.22),Vector3(.11,.35,.1),"80bba0")
				leaf.rotation.z = .5
		elif str(id).begins_with("clue"):
			color = "73d9d4"
		var seed := SphereMesh.new()
		seed.radius=.085
		seed.height=.24
		seed.radial_segments=24
		seed.rings=14
		var wisp := mesh(root,seed,Vector3(0,2.4,0),mat(color,.28,.20,.45))
		wisp.name="QuestWisp"
		wisp.set_meta("marker_wisp",true)
		var halo := ring(root,Vector3(0,2.4,0),.15,color,.012)
		halo.rotation.x=PI*.5
		halo.set_meta("marker_wisp",true)
		var circle := ring(root,Vector3(0,.045,0),.50,color,.012)
		circle.material_override=mat(color,.55,.15,.12)
		var label := Label3D.new()
		label.position = Vector3(0,2.9,0)
		label.font_size = 38
		label.pixel_size = .008
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false
		label.modulate = Color(color)
		label.outline_modulate = Color("#152e35")
		label.outline_size = 3
		label.text = {"keeper":"IONE","clue_net":"SALT-STIFF NET","clue_bell":"THE DROWNED BELL","clue_memorial":"A NAME ERASED","altar":"MOONWELL","gate":"TIDAL SANCTUARY","camp_letter":"CAMP HALF-BLOOD LETTER","iris_message":"IRIS FOUNTAIN","prophecy":"THE NINTH PROPHECY","herb_a":"MOONWORT","herb_b":"MOONWORT","herb_c":"MOONWORT"}.get(id,"")
		label.visible = id=="keeper"
		root.add_child(label)
		markers[id] = root
		marker_labels[id] = label
		if id=="gate": root.visible=false

func mark_collected(id: String) -> void:
	collected[id] = true
	if markers.has(id): markers[id].visible = false

func reset_markers() -> void:
	collected.clear()
	for id in markers: markers[id].visible = id!="gate"

func set_sight(value: bool) -> void:
	sight = value

func update_markers(player_pos: Vector3, contract: bool, all_clues: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	for id in markers:
		var root: Node3D = markers[id]
		if collected.has(id):
			root.visible = false
			continue
		if id=="gate":
			root.visible = all_clues
		elif str(id).begins_with("clue"):
			root.visible = contract
		else:
			root.visible = true
		var label: Label3D = marker_labels[id]
		label.visible = (sight and root.position.distance_to(player_pos)<25) or root.position.distance_to(player_pos)<4.3 or id=="keeper"
		if id=="keeper" and root.position.distance_to(player_pos)>15: label.visible=false
		# A fixed angular size keeps a nearby billboard from filling the screen.
		# Scale from the actual camera, which sits several metres behind the hero.
		if camera:
			var distance := camera.global_position.distance_to(label.global_position)
			label.scale = Vector3.ONE * minf(distance / 10.0, 2.0)
			if distance < .75 or camera.is_position_behind(label.global_position):
				label.visible = false

func _build_birds() -> void:
	var plumage := mat("d9ddcb",.9).duplicate() as StandardMaterial3D
	plumage.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in range(8):
		var bird := Node3D.new()
		add_child(bird)
		orb(bird,Vector3.ZERO,Vector3(.075,.055,.19),"d9ddcb")
		orb(bird,Vector3(0,.035,-.15),Vector3(.055,.052,.065),"d9ddcb")
		for side in [-1,1]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for band in range(12):
				var points: Array[Vector3]=[]
				for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
					var t := (float(band)+uv.x)/12.0
					var width := .20*pow(1.0-t,.6)+.012
					points.append(Vector3(side*(.055+t*.65),-.075*sin(t*PI)+t*t*.13,t*t*.19+(uv.y-.5)*width))
				_triangle(st,points[0],points[1],points[2],Vector3.UP)
				_triangle(st,points[0],points[2],points[3],Vector3.UP)
			var wing := mesh(bird,st.commit(),Vector3.ZERO,plumage)
			wing.set_meta("wing_side",side)
		birds.append(bird)

func _process(delta: float) -> void:
	clock += delta
	for i in range(fountain_drops.size()):
		fountain_drops[i].position.y = 1.08-fmod(clock*.45+float(i)*.083,.58)
	if lighthouse_light: lighthouse_light.rotation.y = clock*.18
	for i in range(birds.size()):
		var a := clock*(.12+float(i)*.007)+float(i)
		birds[i].position = Vector3(cos(a)*38,12+sin(a*2)*2,-10+sin(a)*48)
		birds[i].rotation.y = -a
		birds[i].rotation.z = sin(clock*2+float(i))*.15
		for wing in birds[i].get_children():
			if wing.has_meta("wing_side"):
				wing.rotation.z=float(wing.get_meta("wing_side"))*(.035+sin(clock*2.5+float(i))*.10)
	for i in range(motes.size()):
		motes[i].position.y += sin(clock*.7+float(i))*delta*.09
	for id in markers:
		var n: Node3D = markers[id]
		if n.get_child_count()>0:
			for child in n.get_children():
				if child is MeshInstance3D and child.get_meta("marker_wisp",false):
					child.rotation.y += delta*.55
					child.position.y = 2.25+sin(clock*1.4)*.13
