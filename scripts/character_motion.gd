extends RefCounted
## Engine-native layered mixer. Locomotion never stops under a one-shot action.
## Every action explicitly seeks to zero; transition source is the displayed pose,
## including any unfinished previous blend, so rapid retriggers remain continuous.
signal footstep(side: float)
const Footwork=preload("res://scripts/directional_footwork.gd")

var tree: AnimationTree
var graph: AnimationNodeBlendTree
var player: AnimationPlayer
var skeleton: Skeleton3D
var clips: Dictionary
var action: String = ""
var action_clip: StringName = &""
var action_elapsed: float = 0.0
var action_duration: float = 0.0
var action_serial: int = 0
var speed: float = 0.0
var gait_phase: float = 0.0
var gait_rate: float = 0.0
var move_weight: float = 0.0
var action_weight: float = 0.0
var transition_weight: float = 1.0
var dead: bool = false
## Story poses settle on their last frame (or keep looping) until replaced.
var held: bool = false
const HELD := ["kneel","yield","unbound","farewell"]
const WHOLE_BODY := ["dodge","death","awaken","kneel","yield","unbound","farewell"]
var _entry_time: float = 0.0
var _entry_duration: float = 0.12
var _snapshot: Animation
var _idle: AnimationNodeAnimation
var _upper: AnimationNodeAnimation
var _full: AnimationNodeAnimation
var _body: int = 0
var _footwork: RefCounted
var _local_velocity:=Vector3.FORWARD
var direction_yaw: float=0.0

func setup(model: Node3D, rig: Skeleton3D, animator: AnimationPlayer, mappings: Dictionary, body: int) -> void:
	skeleton=rig
	player=animator
	clips=mappings
	_body=body
	_footwork=Footwork.new()
	_footwork.setup(rig,model)
	player.stop(true)
	player.active=false
	# Per-character runtime data: never mutate the shared imported animation bank.
	var runtime:=AnimationLibrary.new()
	_snapshot=Animation.new()
	_snapshot.length=1.0
	_snapshot.loop_mode=Animation.LOOP_LINEAR
	var path:=str(model.get_path_to(skeleton))
	for bone in range(skeleton.get_bone_count()):
		for type in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D]:
			var track:=_snapshot.add_track(type)
			_snapshot.track_set_path(track,NodePath(path+":"+skeleton.get_bone_name(bone)))
			var value: Variant=skeleton.get_bone_pose_position(bone) if type==Animation.TYPE_POSITION_3D else skeleton.get_bone_pose_rotation(bone) if type==Animation.TYPE_ROTATION_3D else skeleton.get_bone_pose_scale(bone)
			_snapshot.track_insert_key(track,0.0,value)
	runtime.add_animation(&"displayed_pose",_snapshot)
	player.add_animation_library(&"motion",runtime)
	graph=AnimationNodeBlendTree.new()
	_idle=_node(clip("idle"))
	graph.add_node(&"Idle",_idle)
	var gait:=AnimationNodeBlendSpace1D.new()
	gait.min_space=1.1
	gait.max_space=7.6
	gait.sync_mode=AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_CONSTANT
	gait.cyclic_length=1.0
	for index in range(3):
		var node:=_node(clip(["walk","run","sprint"][index]))
		node.use_custom_timeline=true
		node.timeline_length=1.0
		node.stretch_time_scale=true
		node.loop_mode=Animation.LOOP_LINEAR
		# Align the left-foot forward plant across the measured authored cycles.
		var phase: float=[0.0,0.958333 if body==0 else 0.966667,0.85][index]
		node.start_offset=phase*player.get_animation(node.animation).length
		gait.add_blend_point(node,[1.1,5.2,7.6][index],-1,StringName(["Walk","Jog","Sprint"][index]))
	graph.add_node(&"Gait",gait)
	graph.add_node(&"Cadence",AnimationNodeTimeScale.new())
	graph.connect_node(&"Cadence",0,&"Gait")
	var locomotion:=AnimationNodeBlend2.new()
	locomotion.sync=true
	graph.add_node(&"Locomotion",locomotion)
	graph.connect_node(&"Locomotion",0,&"Idle")
	graph.connect_node(&"Locomotion",1,&"Cadence")
	_upper=_action_branch("Upper")
	_full=_action_branch("Full")
	var upper_mix:=AnimationNodeBlend2.new()
	upper_mix.sync=true
	upper_mix.filter_enabled=true
	var spine:=skeleton.find_bone("spine_01")
	for bone in range(skeleton.get_bone_count()):
		var ancestor:=bone
		while ancestor>=0 and ancestor!=spine:
			ancestor=skeleton.get_bone_parent(ancestor)
		if ancestor==spine:
			upper_mix.set_filter_path(NodePath(path+":"+skeleton.get_bone_name(bone)),true)
	graph.add_node(&"UpperMix",upper_mix)
	graph.connect_node(&"UpperMix",0,&"Locomotion")
	graph.connect_node(&"UpperMix",1,&"UpperRate")
	var full_mix:=AnimationNodeBlend2.new()
	full_mix.sync=true
	graph.add_node(&"FullMix",full_mix)
	graph.connect_node(&"FullMix",0,&"UpperMix")
	graph.connect_node(&"FullMix",1,&"FullRate")
	graph.add_node(&"Snapshot",_node(&"motion/displayed_pose"))
	var entry:=AnimationNodeBlend2.new()
	entry.sync=true
	graph.add_node(&"Entry",entry)
	graph.connect_node(&"Entry",0,&"Snapshot")
	graph.connect_node(&"Entry",1,&"FullMix")
	graph.connect_node(&"output",0,&"Entry")
	tree=AnimationTree.new()
	tree.name="CharacterMotionTree"
	tree.tree_root=graph
	tree.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.anim_player=NodePath("../"+str(model.get_path_to(player)))
	tree.root_node=NodePath("..")
	model.add_child(tree)
	tree.active=true
	_update_weights()
	tree.advance(0.0)

func _action_branch(prefix: String) -> AnimationNodeAnimation:
	var node:=_node(clip("idle"))
	graph.add_node(StringName(prefix+"Clip"),node)
	graph.add_node(StringName(prefix+"Seek"),AnimationNodeTimeSeek.new())
	graph.add_node(StringName(prefix+"Rate"),AnimationNodeTimeScale.new())
	graph.connect_node(StringName(prefix+"Seek"),0,StringName(prefix+"Clip"))
	graph.connect_node(StringName(prefix+"Rate"),0,StringName(prefix+"Seek"))
	return node

func _node(name: StringName) -> AnimationNodeAnimation:
	var node:=AnimationNodeAnimation.new()
	node.animation=name
	return node

func clip(key: String, variant: int=0) -> StringName:
	var names: Variant=clips.get(key,[])
	if names is String or names is StringName: return StringName(names)
	return StringName(names[posmod(variant,names.size())]) if names is Array and not names.is_empty() else &""

func play(kind: String, variant: int, duration: float) -> bool:
	if dead and kind!="revive": return false
	if kind=="revive":
		dead=false
		cancel(true)
		return true
	var selected:=clip(kind,variant)
	if selected.is_empty(): return false
	_capture_pose()
	action=kind
	action_clip=selected
	action_elapsed=0.0
	action_duration=duration
	action_serial+=1
	_entry_time=0.0
	_entry_duration=0.055 if kind=="hurt" else 0.045 if kind=="parry" else 0.075 if kind=="dodge" else 0.11
	dead=kind=="death"
	held=kind in HELD
	_upper.animation=selected
	_full.animation=selected
	var rate:=player.get_animation(selected).length/maxf(duration,0.001)
	for prefix in ["Upper","Full"]:
		tree.set("parameters/"+prefix+"Rate/scale",rate)
		tree.set("parameters/"+prefix+"Seek/seek_request",0.0)
	transition_weight=0.0
	_update_weights()
	# Consume seek requests immediately, without changing the displayed source pose.
	tree.advance(0.0)
	return true

func cancel(reset_motion: bool=false) -> void:
	if dead: return
	_capture_pose()
	held=false
	action=""
	action_elapsed=0.0
	action_duration=0.0
	_entry_time=0.0
	_entry_duration=0.16
	transition_weight=0.0
	if reset_motion:
		speed=0.0
		move_weight=0.0
	_update_weights()
	tree.advance(0.0)

func set_armed(armed: bool) -> void:
	_idle.animation=clip("idle" if armed else "idle_unarmed")

func set_local_velocity(value: Vector3) -> void:
	_local_velocity=Vector3(value.x,0.0,value.z)

func advance(delta: float, measured_speed: float) -> void:
	if delta<=0.0: return
	# Actual collision-resolved speed drives gait, not the desired input velocity.
	speed=lerpf(speed,maxf(0.0,measured_speed),1.0-exp(-delta*16.0))
	if speed<0.015: speed=0.0
	move_weight=smoothstep(0.03,1.2,speed)
	if _local_velocity.length_squared()>0.04:
		direction_yaw=lerp_angle(direction_yaw,atan2(_local_velocity.x,-_local_velocity.z),1.0-exp(-delta*14.0))
	var stride: float
	if speed<=5.2:
		stride=lerpf(1.45,4.9,clampf((speed-1.1)/4.1,0.0,1.0))
	else:
		stride=lerpf(4.9,3.6,clampf((speed-5.2)/2.4,0.0,1.0))
	gait_rate=clampf(speed/stride,0.0,2.8)
	var old_phase:=gait_phase
	gait_phase=fposmod(gait_phase+delta*gait_rate,1.0)
	_entry_time+=delta
	transition_weight=smoothstep(0.0,_entry_duration,_entry_time)
	if not action.is_empty():
		action_elapsed=minf(action_elapsed+delta,action_duration)
		if action_elapsed>=action_duration and not dead and not held:
			action=""
	_update_weights()
	tree.advance(delta)
	var directional_weight: float=smoothstep(0.10,0.65,absf(wrapf(direction_yaw,-PI,PI)))*move_weight*transition_weight
	if action in WHOLE_BODY: directional_weight=0.0
	_footwork.apply(Vector3(sin(direction_yaw),0.0,-cos(direction_yaw)),directional_weight)
	if speed>0.7 and action not in WHOLE_BODY:
		if old_phase<0.5 and gait_phase>=0.5: footstep.emit(1.0)
		elif gait_phase<old_phase: footstep.emit(-1.0)

func _update_weights() -> void:
	action_weight=0.0
	if not action.is_empty():
		# Fade while the authored recovery is still moving, never after it freezes.
		var remaining:=action_duration-action_elapsed
		action_weight=1.0 if dead or held else smoothstep(0.0,0.16,remaining)
	var lower_body:=1.0 if action in WHOLE_BODY else 1.0-smoothstep(0.15,1.5,speed)
	tree.set("parameters/Gait/blend_position",clampf(speed,1.1,7.6))
	tree.set("parameters/Cadence/scale",gait_rate)
	tree.set("parameters/Locomotion/blend_amount",move_weight)
	tree.set("parameters/UpperMix/blend_amount",action_weight)
	tree.set("parameters/FullMix/blend_amount",action_weight*lower_body)
	tree.set("parameters/Entry/blend_amount",transition_weight)

func _capture_pose() -> void:
	for bone in range(skeleton.get_bone_count()):
		_snapshot.track_set_key_value(bone*3,0,skeleton.get_bone_pose_position(bone))
		_snapshot.track_set_key_value(bone*3+1,0,skeleton.get_bone_pose_rotation(bone))
		_snapshot.track_set_key_value(bone*3+2,0,skeleton.get_bone_pose_scale(bone))
