extends SceneTree
const Hero=preload("res://scripts/hero.gd")
const Enemy=preload("res://scripts/enemy.gd")
const Island=preload("res://scripts/world.gd")
const Visual=preload("res://scripts/character_visual.gd")
const Melee=preload("res://scripts/melee_contact.gd")
const Topography=preload("res://content/topography.gd")
var checks: Array[Dictionary]=[]
var measurements: Array[Dictionary]=[]
var stage: Node3D
var hero
var enemy
var reward_events: int=0

func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String,detail: String="") -> void:
	checks.append({"passed":ok,"label":label,"detail":detail})
	if not ok: push_error(label+": "+detail)
## Fixtures name a plan position; the island supplies its ground height.
func ground(x: float,z: float) -> Vector3: return Vector3(x,Topography.surface(x,z)+.03,z)
func frames(count: int) -> void:
	for i in range(count): await physics_frame
func poses(v: Node3D) -> Array:
	var result: Array=[]
	for b in range(v.skeleton.get_bone_count()): result.append(v.skeleton.get_bone_pose(b))
	return result
func pose_change(a: Array,b: Array) -> float:
	var result: float=0.0
	for i in range(a.size()): result=maxf(result,a[i].basis.get_rotation_quaternion().angle_to(b[i].basis.get_rotation_quaternion()))
	return result

func run() -> void:
	for action in ["move_left","move_right","move_forward","move_back","sprint","walk","attack","dodge","power","heal","parry"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	stage=Node3D.new()
	root.add_child(stage)
	var world=Island.new()
	stage.add_child(world)
	world.set_process(false)
	hero=Hero.new()
	stage.add_child(hero)
	hero.enabled=true
	hero.set_process(false)
	hero.set_physics_process(false)
	hero.position=ground(-9.2,-21.0)
	enemy=Enemy.new()
	enemy.configure("wraith",ground(-5,-23))
	stage.add_child(enemy)
	enemy.target=hero
	var hit_behind_wall: bool=false
	var actual_hit: bool=false
	var pursuit_frames: int=0
	for i in range(420):
		await physics_frame
		if hero.health<100:
			actual_hit=true
			hit_behind_wall=not Melee.has_clear_path(enemy,hero)
			pursuit_frames=i+1
			break
	check(actual_hit,"shipped memorial wraith rounds obstacle and reaches player",str(enemy.position))
	check(not hit_behind_wall,"natural AI contact only after world obstruction clears",str(pursuit_frames)+" frames")
	measurements.append({"pursuit_frames":pursuit_frames,"enemy_contact_position":str(enemy.position),"hero_health":hero.health})
	enemy.set_physics_process(false)
	hero.position=ground(-9,-21)
	enemy.position=ground(-9,-23.9)
	hero.health=100
	hero.hurt_timer=0
	hero.visual.rotation.y=0
	enemy.health=54
	await frames(1)
	check(not Melee.has_clear_path(hero,enemy),"fixture is blocked by actual memorial geometry")
	hero.perform_attack()
	hero._resolve_attack()
	check(enemy.health==54,"hero blade cannot penetrate memorial")
	enemy._begin_attack(Vector3.BACK)
	enemy._resolve_attack()
	check(hero.health==100,"enemy blade cannot penetrate memorial")
	enemy.position=ground(-9,-21.5)+Vector3.UP*6
	check(not Melee.can_hit(hero,enemy,3.0,Vector3.FORWARD,0.05),"vertical separation rejects planar-only hit")
	hero.position=Vector3(0,0,0)
	enemy.position=Vector3(0,0,-2)
	await frames(1)
	check(Melee.can_hit(hero,enemy,2.75,Vector3.FORWARD,0.05),"open forward melee preserves reach")
	check(not Melee.can_hit(hero,enemy,2.75,Vector3.BACK,0.05),"ordinary backward arc remains safe")
	enemy.position=Vector3(0,0,0.5)
	check(Melee.can_hit(hero,enemy,2.75,Vector3.FORWARD,0.05),"close-contact disc remains hittable")
	var guardian=Enemy.new()
	guardian.configure("guardian",Vector3(0,0,-44))
	stage.add_child(guardian)
	guardian.set_physics_process(false)
	guardian._attack_count=0
	guardian._begin_attack(Vector3.FORWARD)
	var rear_radius: float=0.0
	for p: Vector3 in guardian._telegraph.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		p.y=0.0
		if p.z>0 and p.length()>0.001 and Vector3.FORWARD.dot(p.normalized()) < -0.151: rear_radius=maxf(rear_radius,p.length())
	check(rear_radius>0.0 and rear_radius<=1.001,"ordinary telegraph rear area is only close-contact disc",str(rear_radius))
	guardian._attack_count=2
	guardian._begin_attack(Vector3.FORWARD)
	var full_rear: bool=false
	for p: Vector3 in guardian._telegraph.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.z>guardian._attack_radius*0.95: full_rear=true
	check(guardian.attack_id=="slam" and full_rear,"slam telegraph retains complete damaging circle")
	guardian.defeated.connect(func(_actor): reward_events+=1)
	var children_before: int=stage.get_child_count()
	guardian.restore_defeated()
	await frames(1)
	check(guardian.dead and not guardian.enabled and guardian.state=="dead","restored guardian is settled and nonhostile")
	check(guardian._collision.disabled and not guardian._telegraph.visible,"restored guardian hides collider and telegraphs")
	check(is_zero_approx(guardian.visual.position.y) and is_zero_approx(guardian.visual.rotation.x) and guardian._body.current_action=="yield","restored guardian matches defeat end pose")
	check(reward_events==0 and stage.get_child_count()<=children_before,"restore emits no defeat reward or new effect")
	for body in range(2):
		for direction in [Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
			var baseline=Visual.new()
			var adapted=Visual.new()
			stage.add_child(baseline)
			stage.add_child(adapted)
			baseline.configure({"body":body})
			adapted.configure({"body":body})
			baseline.set_movement(Vector3.FORWARD*2.34)
			adapted.set_movement(direction*2.34)
			for i in range(60):
				baseline.animate(1.0/60.0,2.34)
				adapted.animate(1.0/60.0,2.34)
			var before:=poses(adapted)
			baseline.play_action("attack")
			adapted.play_action("attack")
			check(pose_change(before,poses(adapted))<0.003,"directional attack retrigger keeps displayed pose body%d %s"%[body,str(direction)])
			var max_leg_difference: float=0.0
			var max_torso_difference: float=0.0
			var max_height_change: float=0.0
			var max_correction_height_error: float=0.0
			var finite: bool=true
			for i in range(36):
				baseline.animate(1.0/60.0,2.34)
				adapted.animate(1.0/60.0,2.34)
				max_correction_height_error=maxf(max_correction_height_error,adapted.motion._footwork.vertical_error)
				for name in ["thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r"]:
					var b: int=adapted.skeleton.find_bone(name)
					var pose: Transform3D=adapted.skeleton.get_bone_pose(b)
					finite=finite and pose.is_finite()
					max_leg_difference=maxf(max_leg_difference,pose.basis.get_rotation_quaternion().angle_to(baseline.skeleton.get_bone_pose(b).basis.get_rotation_quaternion()))
				for name in ["pelvis","spine_01","hand_r"]:
					var b: int=adapted.skeleton.find_bone(name)
					max_torso_difference=maxf(max_torso_difference,adapted.skeleton.get_bone_pose_rotation(b).angle_to(baseline.skeleton.get_bone_pose_rotation(b)))
				for name in ["foot_l","foot_r"]:
					var b: int=adapted.skeleton.find_bone(name)
					max_height_change=maxf(max_height_change,absf(adapted.skeleton.get_bone_global_pose(b).origin.y-baseline.skeleton.get_bone_global_pose(b).origin.y))
			check(max_leg_difference>0.08,"directional legs differ from forward gait body%d %s"%[body,str(direction)],str(max_leg_difference))
			check(finite and max_torso_difference<0.003,"leg correction preserves finite poses and authored torso body%d %s"%[body,str(direction)],str(max_torso_difference))
			check(max_correction_height_error<0.012,"leg solve preserves incoming vertical foot lift body%d %s"%[body,str(direction)],str(max_correction_height_error))
			check(max_height_change<0.12,"snapshot transition foot-height difference remains bounded body%d %s"%[body,str(direction)],str(max_height_change))
			measurements.append({"body":body,"direction":str(direction),"leg_radians":max_leg_difference,"torso_radians":max_torso_difference,"entry_height_difference":max_height_change,"correction_height_error":max_correction_height_error})
			for action in ["dodge","hurt","death","revive"]:
				before=poses(adapted)
				adapted.play_action(action)
				check(pose_change(before,poses(adapted))<0.003,"directional interrupt remains continuous %s body%d %s"%[action,body,str(direction)])
				for i in range(12): adapted.animate(1.0/60.0,0.0)
			adapted.set_camera_visibility(0.25)
			var all_faded: bool=not adapted._render_meshes.is_empty()
			for record in adapted._materials: all_faded=all_faded and is_equal_approx(float(record.material.get_shader_parameter("camera_visibility")),0.25)
			check(all_faded and is_equal_approx(float(adapted.sword.get_active_material(0).get_shader_parameter("camera_visibility")),0.25),"camera fade reaches skin cloth hair and sword body%d %s"%[body,str(direction)])
			adapted.set_camera_visibility(1.0)
			check(is_equal_approx(float(adapted.sword.get_active_material(0).get_shader_parameter("camera_visibility")),1.0),"camera visibility restores opaque weapon")
			baseline.queue_free()
			adapted.queue_free()
	var failed: int=0
	for result in checks:
		if not result.passed: failed+=1
	var directory:=ProjectSettings.globalize_path("res://.build/test-results/v1.3/combat")
	DirAccess.make_dir_recursive_absolute(directory)
	var file:=FileAccess.open(directory+"/fixes-combat.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"measurements":measurements,"passed":checks.size()-failed,"failed":failed},"\t"))
	file.close()
	print("COMBAT_FIXES ",checks.size()-failed,"/",checks.size()," passed; ",JSON.stringify(measurements))
	stage.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)
