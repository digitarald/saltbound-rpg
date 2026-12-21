extends SceneTree
## Isolated live-world regression checks. No main scene, save paths or player data.
const World = preload("res://scripts/world.gd")
const Topography = preload("res://content/topography.gd")
const Rig = preload("res://scripts/camera_rig.gd")
class InspectedWorld extends World:
	var groundcover_positions: Dictionary={"grass":[],"herbage":[]}
	func _groundcover_chunks(chunks: Dictionary, shape: ArrayMesh, material: ShaderMaterial, kind: String) -> void:
		# The dummy renderer cannot read MultiMesh transforms back. Capture the
		# real placement inputs before sending them to the production renderer.
		for cell in chunks:
			for entry in chunks[cell]:
				groundcover_positions[kind].append(entry[0])
		super._groundcover_chunks(chunks,shape,material,kind)
var world: Node3D
var body: CharacterBody3D
var rig: Node
var checks: Array[Dictionary] = []

func lifted(at: Vector3) -> Vector3:
	return at+Vector3.UP*Topography.height_at(at.x,at.z)

func _initialize() -> void:
	call_deferred("run")

func record(label: String, passed: bool, detail: String = "") -> void:
	checks.append({"name":label,"passed":passed,"detail":detail})
	print(("PASS " if passed else "FAIL ")+label+": "+detail)

func run() -> void:
	world = InspectedWorld.new()
	root.add_child(world)
	body = CharacterBody3D.new()
	body.collision_layer=2
	body.collision_mask=1
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.36
	capsule.height=1.9
	collision.shape=capsule
	collision.position.y=.95
	body.add_child(collision)
	world.add_child(body)
	rig=Rig.new()
	world.add_child(rig)
	rig.hero=body
	await physics_frame
	await physics_frame
	for fixture in [
		{"name":"olive trunk","from":Vector3(-5,.02,-13),"motion":Vector3(-4,0,0),"camera_y":1.0},
		{"name":"cypress trunk","from":Vector3(-19,.02,-8),"motion":Vector3(-4,0,0),"camera_y":1.0},
		{"name":"bellhouse column","from":Vector3(10.4,.02,-9),"motion":Vector3(4,0,0),"camera_y":1.0},
		{"name":"Moonwell pedestal","from":Vector3(-.5,.02,-29),"motion":Vector3(5,0,0),"camera_y":.4},
		{"name":"mural wall","from":Vector3(0,.02,-48),"motion":Vector3(0,0,-4),"camera_y":1.0},
		{"name":"landing end rail","from":Vector3(0,.02,26),"motion":Vector3(0,0,4),"camera_y":.7},
		{"name":"house control","from":Vector3(-7,.02,16),"motion":Vector3(-7,0,0),"camera_y":1.0}]:
		body.position=lifted(fixture["from"])
		await physics_frame
		var hit := body.move_and_collide(fixture["motion"])
		record(fixture.name+" blocks hero capsule",hit!=null,str(body.position))
		var camera_origin: Vector3 = lifted(fixture["from"])
		camera_origin.y+=fixture.camera_y
		var fraction: float = rig._collision_fraction(camera_origin,fixture["motion"])
		record(fixture.name+" blocks camera sweep",fraction<.99,"fraction=%.4f" % fraction)
	for fixture in [
		{"name":"main village corridor","from":Vector3(0,.02,20),"motion":Vector3(0,0,-39)},
		{"name":"between bellhouse columns","from":Vector3(14,.02,-6),"motion":Vector3(0,0,-5)},
		{"name":"left of Moonwell","from":Vector3(-.6,.02,-27.1),"motion":Vector3(0,0,-3.7)},
		{"name":"right of Moonwell","from":Vector3(4.6,.02,-27.1),"motion":Vector3(0,0,-3.7)},
		{"name":"between grove and path","from":Vector3(-5.8,.02,-10),"motion":Vector3(0,0,-6)},
		{"name":"landing entrance","from":Vector3(0,-.055,21.5),"motion":Vector3(0,0,5.8)}]:
		body.position=lifted(fixture["from"])
		await physics_frame
		var hit := body.move_and_collide(fixture["motion"])
		record(fixture.name+" remains walkable",hit==null,str(body.position))
	# Approach shrine normally and stop at its physical edge. The prompt must
	# remain within reach and nearer than the prophecy/other interaction points.
	body.position=lifted(Vector3(2,.02,-26.5))
	await physics_frame
	var shrine_hit := body.move_and_collide(Vector3(0,0,-6))
	var shrine_distance := body.position.distance_to(World.POINTS.altar)
	var nearest := ""
	var nearest_distance := INF
	for id in World.POINTS:
		if id=="gate": continue
		var distance: float=body.position.distance_to(World.POINTS[id])
		if distance<nearest_distance: nearest_distance=distance; nearest=id
	record("Moonwell interaction survives physical obstacle",shrine_hit!=null and shrine_distance<3.2 and nearest=="altar","distance=%.3f nearest=%s" % [shrine_distance,nearest])
	# An old save at the former shrine checkpoint should be resolved by actual
	# CharacterBody recovery, rather than trapping the hero in the new collider.
	body.position=lifted(Vector3(2,-.055,-27))
	for frame in range(12):
		await physics_frame
		body.velocity=Vector3(0,-2,0)
		body.move_and_slide()
	var old_checkpoint_distance := Vector2(body.position.x-2,body.position.z+29).length()
	record("old shrine checkpoint recovers outside obstacle",old_checkpoint_distance>2.15,str(body.position))
	body.position=lifted(Vector3(2,-.055,-26.5))
	await physics_frame
	var body_query := PhysicsShapeQueryParameters3D.new()
	body_query.shape=capsule
	body_query.transform=Transform3D(Basis.IDENTITY,body.position+Vector3.UP*.95)
	body_query.collision_mask=1
	var overlaps := world.get_world_3d().direct_space_state.intersect_shape(body_query)
	record("new shrine checkpoint has no obstacle overlap",overlaps.is_empty(),"overlaps="+str(overlaps.size()))
	for plank: MeshInstance3D in world.find_children("LandingPlank*","MeshInstance3D",false,false):
		var top: float=plank.position.y+(plank.mesh as BoxMesh).size.y*.5
		var query := PhysicsRayQueryParameters3D.create(plank.position+Vector3.UP*2,plank.position-Vector3.UP,1,[body.get_rid()])
		var floor_hit := world.get_world_3d().direct_space_state.intersect_ray(query)
		var floor_y: float=floor_hit.get("position",Vector3.ONE*99).y
		record(str(plank.name)+" matches walking floor",absf(top-floor_y)<.015,"top=%.3f floor=%.3f" % [top,floor_y])
	var last_plank := world.find_child("LandingPlank12",false,false) as MeshInstance3D
	var far_edge := last_plank.position.z+(last_plank.mesh as BoxMesh).size.z*.5
	var shoreline_z := sqrt(1.0-pow(2.2/27.8,2))*41.5-13.0
	record("entire landing ends inside shoreline",far_edge<shoreline_z,"deck=%.3f shoreline at edge=%.3f" % [far_edge,shoreline_z])
	record("every tree receives one simple trunk collider",world.find_children("TreeTrunkObstacle","StaticBody3D",true,false).size()==17,str(world.find_children("TreeTrunkObstacle","StaticBody3D",true,false).size()))
	var count := world.find_children("*","StaticBody3D",true,false).size()
	record("substantial landmarks retain physical collision",count>=42,"static bodies="+str(count))
	# Inspect allocated foliage as well as visible prefixes, so toggling detail
	# cannot reintroduce plants through the independent landing footprint.
	var deck_bounds := Rect2(Vector2(-2.2,22.82),Vector2(4.4,5.4)).grow(.45)
	for kind in ["grass","herbage"]:
		var inside_deck := 0
		var instances := 0
		for at: Vector3 in world.get("groundcover_positions")[kind]:
			instances+=1
			if deck_bounds.has_point(Vector2(at.x,at.z)): inside_deck+=1
		record(kind+" excludes deck plus wind margin",instances>0 and inside_deck==0,"instances=%d penetrating=%d" % [instances,inside_deck])
	# Inspect the actual transformed top vertices, including the sloped route.
	var paving_count := 0
	var paving_max_gap := -INF
	var paving_min_gap := INF
	for batch: MultiMeshInstance3D in world.find_children("*","MultiMeshInstance3D",true,false):
		if batch.get_meta("surface_kind","")!="paving": continue
		var points: PackedVector3Array=batch.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for transform: Transform3D in batch.get_meta("stone_transforms",[]):
			for point: Vector3 in points:
				if point.y<.49: continue
				var at: Vector3=batch.global_transform*transform*point
				var gap := at.y-Topography.BASE_Y-Topography.height_at(at.x,at.z)
				paving_min_gap=minf(paving_min_gap,gap)
				paving_max_gap=maxf(paving_max_gap,gap)
		paving_count+=batch.multimesh.instance_count
	record("paving follows flat ground and both ramps within 3 cm",paving_count>100 and paving_min_gap>-.03 and paving_max_gap<.03,"stones=%d gaps=%.4f–%.4f m" % [paving_count,paving_min_gap,paving_max_gap])
	var backing_count := 0
	var backing_max_gap := 0.0
	for backing: MeshInstance3D in world.find_children("*","MeshInstance3D",true,false):
		if backing.get_meta("surface_kind","")!="path_backing": continue
		var points: PackedVector3Array=backing.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in points:
			var at := backing.global_transform*point
			backing_max_gap=maxf(backing_max_gap,absf(at.y-Topography.BASE_Y-Topography.height_at(at.x,at.z)))
		backing_count+=1
	record("path backing hugs the sampled walking surface",backing_count>0 and backing_max_gap<.01,"count=%d max gap=%.4f m" % [backing_count,backing_max_gap])
	var terrain_error := 0.0
	for z in [20.0,-20.0,-23.0,-26.0,-29.0,-33.0,-36.0,-40.0,-45.0,-52.0]:
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(4.9,12,z),Vector3(4.9,-2,z),1,[body.get_rid()]))
		if hit.is_empty(): terrain_error=INF
		else: terrain_error=maxf(terrain_error,absf(hit.position.y-Topography.BASE_Y-Topography.height_at(4.9,z)))
	record("terrain collision follows the authored height profile",terrain_error<.025,"max error=%.4f m" % terrain_error)
	var failed := checks.filter(func(c): return not c.passed).size()
	var output := ProjectSettings.globalize_path("res://.build/test-results/v1.3/world/report.json")
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"passed":checks.size()-failed,"failed":failed,"total":checks.size(),"scope":"Native headless physics; no GPU appearance or frame rate claims; foliage shader reviewed in code"},"\t"))
	file.close()
	print("WORLD_FIXES ",checks.size()-failed,"/",checks.size())
	world.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)
