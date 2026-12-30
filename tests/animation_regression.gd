extends SceneTree
## Observed skeletal poses + controller outcomes; no private clock-only assertions.
const Visual = preload("res://scripts/character_visual.gd")
const Hero = preload("res://scripts/hero.gd")
var failures: Array[String]=[]
var checks: int=0
var measurements: Array=[]

class Target extends Node3D:
	var dead: bool=false
	var kind: String="wraith"
	var hits: int=0
	var damage: float=0.0
	func receive_hit(amount: float,_from: Vector3,_stagger: float=0.0) -> void:
		hits+=1
		damage+=amount

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool,label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		push_error(label)

func pose(v: Node3D) -> Array:
	var result: Array=[]
	for bone in range(v.skeleton.get_bone_count()):
		result.append(v.skeleton.get_bone_pose(bone))
	return result

func pose_angle(a: Array,b: Array) -> float:
	var maximum: float=0.0
	for i in range(a.size()):
		maximum=maxf(maximum,a[i].basis.get_rotation_quaternion().angle_to(b[i].basis.get_rotation_quaternion()))
	return maximum

func frames(v: Node3D,seconds: float,speed: float,fps: int=60) -> void:
	for i in range(roundi(seconds*fps)): v.animate(1.0/fps,speed)

func run() -> void:
	var start:=Time.get_ticks_msec()
	for body in range(2):
		for fps in [30,60,144]:
			var v=Visual.new()
			root.add_child(v)
			v.configure({"body":body})
			frames(v,0.4,0.0,fps)
			var reference: Dictionary={}
			var worst_start_jump: float=0.0
			for swing in range(6):
				var before:=pose(v)
				check(v.play_action("attack",swing%3),"body %d/%dHz swing %d accepted"%[body,fps,swing])
				var after:=pose(v)
				worst_start_jump=maxf(worst_start_jump,pose_angle(before,after))
				check(pose_angle(before,after)<0.003,"retrigger preserves displayed pose %d/%d/%d"%[body,fps,swing])
				frames(v,0.25 if swing%3==2 else 0.2,0.0,fps)
				var contact:=pose(v)
				check(pose_angle(before,contact)>0.35,"every swing visibly moves the rig %d/%d/%d"%[body,fps,swing])
				if not reference.has(swing%3): reference[swing%3]=contact
				else: check(pose_angle(reference[swing%3],contact)<0.004,"repeated strike reaches same authored contact pose %d/%d/%d"%[body,fps,swing])
				if swing==2:
					check(pose_angle(reference[0],reference[1])>0.35 and pose_angle(reference[1],reference[2])>0.35,"each strike of the chain is its own swing %d/%d"%[body,fps])
				frames(v,0.46 if swing%3==2 else 0.38,0.0,fps)
			check(v.motion.action_serial==6,"six explicit swings, no synthetic duplicate %d/%d"%[body,fps])
			frames(v,0.5,0.0,fps)
			check(v.current_action.is_empty(),"attack settles to idle %d/%d"%[body,fps])
			# Continuous gait phase through starts, thresholds, sprint and braking.
			var phase_restarts: int=0
			var max_step: float=0.0
			var last:=pose(v)
			for i in range(fps*4):
				var t: float=float(i)/fps
				var speed:=minf(t*4.0,7.6) if t<2.0 else maxf(0.0,7.6-(t-2.0)*4.0)
				var phase_before: float=v.motion.gait_phase
				v.animate(1.0/fps,speed)
				var advance:=fposmod(v.motion.gait_phase-phase_before,1.0)
				if advance>2.81/fps: phase_restarts+=1
				var next:=pose(v)
				max_step=maxf(max_step,pose_angle(last,next))
				last=next
			check(phase_restarts==0,"gait never resets across speeds %d/%d"%[body,fps])
			frames(v,0.4,0.0,fps)
			check(v.motion.move_weight<0.01,"braking settles without idle threshold chatter %d/%d"%[body,fps])
			frames(v,0.6,5.2,fps)
			v.play_action("attack")
			frames(v,0.12,5.2,fps)
			var leg: int=v.skeleton.find_bone("thigh_l")
			var thigh: Quaternion=v.skeleton.get_bone_pose_rotation(leg)
			var leg_range: float=0.0
			for sample in range(roundi(0.36*fps)):
				v.animate(1.0/fps,5.2)
				leg_range=maxf(leg_range,thigh.angle_to(v.skeleton.get_bone_pose_rotation(leg)))
			check(leg_range>0.15,"legs keep moving beneath attack %d/%d"%[body,fps])
			for kind in ["hurt","dodge","power","heal","death"]:
				var source:=pose(v)
				v.play_action(kind)
				check(pose_angle(source,pose(v))<0.003,"continuous interrupt into %s %d/%d"%[kind,body,fps])
				frames(v,0.16,0.0,fps)
			frames(v,1.5,0.0,fps)
			var fallen:=pose(v)
			frames(v,0.4,0.0,fps)
			check(pose_angle(fallen,pose(v))<0.003,"death holds final pose %d/%d"%[body,fps])
			check(not v.play_action("attack"),"dead character refuses attack %d/%d"%[body,fps])
			v.play_action("revive")
			frames(v,0.4,0.0,fps)
			check(not v.motion.dead and v.current_action.is_empty(),"revive returns to idle %d/%d"%[body,fps])
			measurements.append({"body":body,"fps":fps,"largest_retrigger_jump_radians":worst_start_jump,"largest_locomotion_frame_step_radians":max_step})
			v.queue_free()
			await process_frame
	await test_controller()
	var report: Dictionary={"checks":checks,"passed":checks-failures.size(),"failures":failures,"measurements":measurements,"duration_ms":Time.get_ticks_msec()-start}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.build/test-results/animation"))
	var file:=FileAccess.open("res://.build/test-results/animation/regression.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	print("ANIMATION_REGRESSION ",JSON.stringify(report))
	await process_frame
	quit(0 if failures.is_empty() else 1)

func tick(hero: CharacterBody3D,count: int=1) -> void:
	for i in range(count):
		hero._physics_process(1.0/60.0)
		hero._process(1.0/60.0)

func press(hero: CharacterBody3D,action: String) -> void:
	var event:=InputEventAction.new()
	event.action=action
	event.pressed=true
	hero._unhandled_input(event)
	event.pressed=false
	hero._unhandled_input(event)

func test_controller() -> void:
	for action in ["move_left","move_right","move_forward","move_back","sprint","attack","dodge","power","heal","parry"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	var stage:=Node3D.new()
	root.add_child(stage)
	var floor_body:=StaticBody3D.new()
	stage.add_child(floor_body)
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(60,1,60)
	collision.shape=box
	collision.position.y=-0.5
	floor_body.add_child(collision)
	var h=Hero.new()
	stage.add_child(h)
	h.set_physics_process(false)
	h.set_process(false)
	h.enabled=true
	var target:=Target.new()
	stage.add_child(target)
	target.position=Vector3(0,0,-2)
	target.add_to_group("enemies")
	await physics_frame
	tick(h,3)
	press(h,"attack")
	tick(h,3)
	press(h,"attack") # Fast follow-up at 50ms must survive the windup.
	tick(h,45)
	check(target.hits==2,"fast double tap delivers exactly two contacts")
	check(h.visual.motion.action_serial==2,"fast double tap plays two distinct skeletal actions")
	check(h.attack_combo==2,"fast follow-up advances combo")
	tick(h,60)
	check(target.hits==2,"no phantom third swing after input stops")
	# Hurt before contact cancels both blade damage and the queued continuation.
	h.restore(); h.enabled=true; tick(h,3); target.hits=0
	press(h,"attack"); tick(h,6)
	press(h,"attack")
	h.take_damage(5.0,Vector3(0,0,2))
	tick(h,50)
	check(target.hits==0,"hurt cancels a pending attack contact")
	check(h.visual.current_action.is_empty(),"hurt and cancelled combo settle cleanly")
	check(h.visual.visible,"hurt does not blink the character out")
	# Roll priority must consume no focus/potion for rejected simultaneous actions.
	h.restore(); tick(h,3); h.health=50
	press(h,"dodge"); press(h,"power"); press(h,"heal"); tick(h)
	check(h.visual.current_action=="dodge","simultaneous input visibly selects dodge")
	check(h.focus==100 and h.potions==3,"blocked gift/heal do not consume resources")
	var serial: int=h.visual.motion.action_serial
	tick(h,60)
	check(h.visual.motion.action_serial==serial,"expired simultaneous actions do not fire after roll")
	# Recoverable roll frames can be interrupted by damage, not slide under hurt.
	h.restore(); tick(h,3); h.perform_dodge(); tick(h,22)
	h.take_damage(5.0,Vector3(0,0,2))
	check(h.dodge_timer==0 and h.visual.current_action=="hurt","late-roll hit cancels travel and shows hurt")
	# Menu/focus cancellation clears both gameplay and the presented action.
	h.restore(); tick(h,3); h.perform_attack(); tick(h,7); press(h,"attack")
	h.enabled=false; tick(h,20)
	check(not h.attack_pending and h.visual.current_action.is_empty(),"menu cancels pending contact and visible action")
	h.enabled=true; tick(h,60)
	check(h.visual.current_action.is_empty(),"resume does not replay a cancelled combo")
	h.restore(); tick(h,3); h.perform_attack(); tick(h,7)
	h._notification(NOTIFICATION_APPLICATION_FOCUS_OUT); tick(h,50)
	check(h.visual.current_action.is_empty() and not h.attack_pending,"focus loss cancels gameplay and animation together")
	# Death must hold and restore must not retain priority or a buffered click.
	h.restore(); tick(h,3); h.take_damage(200.0,Vector3(0,0,2)); tick(h,100)
	check(h.visual.current_action=="death" and h.health==0,"lethal hit owns the final pose")
	h.restore(); h.enabled=true; tick(h,3); h.perform_attack(); tick(h,15)
	check(h.visual.current_action=="attack","revived character can animate a new attack")
	stage.queue_free()
	await process_frame
