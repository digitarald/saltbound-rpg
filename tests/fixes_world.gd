extends SceneTree
## Isolated live-world regression checks. No main scene, save paths or player data.
const World = preload("res://scripts/world.gd")
const Topography = preload("res://content/topography.gd")
const Rig = preload("res://scripts/camera_rig.gd")
const Flora = preload("res://scripts/nacre/flora.gd")
const Terrain = preload("res://scripts/nacre/terrain.gd")
var world: Node3D
var body: CharacterBody3D
var rig: Node
var checks: Array[Dictionary] = []

func lifted(at: Vector3) -> Vector3:
	# Below sea level the walkable surface is the deck, not the seabed.
	return at+Vector3.UP*maxf(Topography.height_at(at.x,at.z),0.0)

func _initialize() -> void:
	call_deferred("run")

func record(label: String, passed: bool, detail: String = "") -> void:
	checks.append({"name":label,"passed":passed,"detail":detail})
	print(("PASS " if passed else "FAIL ")+label+": "+detail)

func run() -> void:
	world = World.new()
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
		{"name":"olive trunk","from":Vector3(-5,.02,-13),"motion":Vector3(-4,.2,0),"camera_y":1.0},
		{"name":"cypress trunk","from":Vector3(-19,.02,-8),"motion":Vector3(-4,0,0),"camera_y":1.0},
		{"name":"bellhouse column","from":Vector3(10.4,.02,-9),"motion":Vector3(4,0,0),"camera_y":1.0},
		{"name":"Moonwell pedestal","from":Vector3(-.5,.02,-29),"motion":Vector3(5,0,0),"camera_y":.4},
		{"name":"temple steps","from":Vector3(0,.02,-49.5),"motion":Vector3(0,0,-5),"camera_y":1.0},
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
		{"name":"main village corridor","from":Vector3(0,.02,20),"motion":Vector3(0,0,-32)},
		{"name":"between bellhouse columns","from":Vector3(14,.02,-6),"motion":Vector3(0,0,-5)},
		{"name":"left of Moonwell","from":Vector3(-.6,.02,-27.1),"motion":Vector3(0,0,-3.7)},
		{"name":"right of Moonwell","from":Vector3(4.6,.02,-27.1),"motion":Vector3(0,0,-3.7)},
		{"name":"between grove and path","from":Vector3(-5.2,.02,-6.5),"motion":Vector3(0,0,-5.5)},
		{"name":"landing entrance","from":Vector3(0,.02,21.5),"motion":Vector3(0,0,5.8)}]:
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
	record("old shrine checkpoint recovers outside obstacle",old_checkpoint_distance>1.78+capsule.radius-.01,str(body.position))
	body.position=lifted(Vector3(2,-.055,-26.5))
	await physics_frame
	var body_query := PhysicsShapeQueryParameters3D.new()
	body_query.shape=capsule
	body_query.transform=Transform3D(Basis.IDENTITY,body.position+Vector3.UP*.95)
	body_query.collision_mask=1
	var overlaps := world.get_world_3d().direct_space_state.intersect_shape(body_query)
	record("new shrine checkpoint has no obstacle overlap",overlaps.is_empty(),"overlaps="+str(overlaps.size()))
	# The forged pier and its flat collider must agree along the whole deck.
	var deck_error := 0.0
	for z in [22.6,24.0,26.0,28.0]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(.4,2,z),Vector3(.4,-1,z),1,[body.get_rid()])
		var floor_hit := world.get_world_3d().direct_space_state.intersect_ray(query)
		deck_error=maxf(deck_error,absf(floor_hit.get("position",Vector3.ONE*99).y-World.PIER_Y))
	record("landing deck matches its walking floor",deck_error<.015,"max error=%.4f" % deck_error)
	var rail := world.get_node("LandingEndRail") as StaticBody3D
	var shoreline_z := sqrt(1.0-pow(2.2/27.8,2))*41.5-13.0
	record("walkable landing ends at its rail, near the shoreline limit",rail.position.z<shoreline_z+.5,"rail=%.3f shoreline=%.3f" % [rail.position.z,shoreline_z])
	var trunks := world.find_children("TreeTrunkObstacle*","StaticBody3D",true,false)
	record("every approachable tree receives one simple trunk collider",trunks.size()==Flora.TREES.size(),"%d of %d" % [trunks.size(),Flora.TREES.size()])
	var count := world.find_children("*","StaticBody3D",true,false).size()
	record("substantial landmarks retain physical collision",count>=60,"static bodies="+str(count))
	# Every density tier is checked, so a detail setting cannot reintroduce
	# blades through the deck, a doorstep or the sanctuary court.
	var deck_bounds := Rect2(Vector2(-2.2,22.0),Vector2(4.4,6.6)).grow(.35)
	var blades := 0
	var trespassing := 0
	var paving := 0
	var treads := 0
	var paving_gap := Vector2(INF,-INF)
	var tread_gap := Vector2(INF,-INF)
	for batch: MultiMeshInstance3D in world.find_children("*","MultiMeshInstance3D",true,false):
		var asset := str(batch.get_meta("asset",""))
		for at: Transform3D in batch.get_meta("placements",[]):
			if asset.begins_with("flora/grass"):
				blades+=1
				var plan := Vector2(at.origin.x,at.origin.z)
				if deck_bounds.has_point(plan) or not Flora.clear_of_landmarks(plan): trespassing+=1
			elif asset.contains("flagstone") or asset.contains("stairs"):
				var stair := asset.contains("stairs")
				var box := batch.multimesh.mesh.get_aabb()
				for corner in [Vector2(.12,.5),Vector2(.88,.5),Vector2(.5,.5)]:
					var top := at*(box.position+box.size*Vector3(corner.x,1.0,corner.y))
					var gap := top.y-Topography.surface(top.x,top.z)
					if stair: tread_gap=Vector2(minf(tread_gap.x,gap),maxf(tread_gap.y,gap))
					else: paving_gap=Vector2(minf(paving_gap.x,gap),maxf(paving_gap.y,gap))
				if stair: treads+=1
				else: paving+=1
	record("grass stays off the deck, houses and court",blades>20000 and trespassing==0,"blades=%d trespassing=%d" % [blades,trespassing])
	record("paving follows the walking surface within 7 cm",paving>400 and paving_gap.x>-.07 and paving_gap.y<.07,"stones=%d gaps=%.3f to %.3f m" % [paving,paving_gap.x,paving_gap.y])
	record("stair treads stay within half a riser of the walking ramp",treads>30 and tread_gap.x>-.22 and tread_gap.y<.22,"treads=%d gaps=%.3f to %.3f m" % [treads,tread_gap.x,tread_gap.y])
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
