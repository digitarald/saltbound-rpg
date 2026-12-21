extends RefCounted
## Bounded adaptation of authored forward gait foot paths. This is not a new
## animation clip or terrain foot IK: vertical lift stays authored, while a
## two-bone solve redirects the horizontal step and keeps knees facing forward.
var skeleton: Skeleton3D
var model: Node3D
var legs: Array[Dictionary]=[]
var vertical_error: float=0.0

func setup(rig: Skeleton3D, visual_root: Node3D) -> void:
	skeleton=rig
	model=visual_root
	for side in ["l","r"]:
		var hip:=rig.find_bone("thigh_"+side)
		var knee:=rig.find_bone("calf_"+side)
		var foot:=rig.find_bone("foot_"+side)
		if mini(hip,mini(knee,foot))<0: continue
		legs.append({"hip":hip,"knee":knee,"foot":foot,"rest_offset":rig.get_bone_global_rest(foot).origin-rig.get_bone_global_rest(hip).origin})

func apply(local_direction: Vector3, weight: float) -> void:
	vertical_error=0.0
	if weight<0.0001: return
	var to_rig:=skeleton.global_basis.inverse()*model.global_basis
	var forward: Vector3=(to_rig*Vector3.FORWARD).normalized()
	var right: Vector3=(to_rig*Vector3.RIGHT).normalized()
	var direction: Vector3=(to_rig*local_direction).normalized()
	# Keep the source rig's unit scale, including differently sized body shapes.
	var scale: float=(to_rig*Vector3.UP).length()
	for leg: Dictionary in legs:
		var hip: Vector3=skeleton.get_bone_global_pose(leg.hip).origin
		var foot: Vector3=skeleton.get_bone_global_pose(leg.foot).origin
		var center: Vector3=hip+leg.rest_offset
		var offset:=foot-center
		var stride: float=clampf(offset.dot(forward),-0.34*scale,0.34*scale)
		var lateral: float=clampf(offset.dot(right),-0.07*scale,0.07*scale)
		var target:=center+direction*stride+right*lateral
		target.y=foot.y
		# A restrained side-step cannot cross the two legs through each other.
		var across: float=(target-hip).dot(right)
		if absf(across)>0.23*scale: target-=right*(across-clampf(across,-0.23*scale,0.23*scale))
		_solve_leg(leg,foot.lerp(target,clampf(weight,0.0,1.0)),forward,weight)
		vertical_error=maxf(vertical_error,absf(skeleton.get_bone_global_pose(leg.foot).origin.y-foot.y))

func _solve_leg(leg: Dictionary, target: Vector3, forward: Vector3, weight: float) -> void:
	var hip_pose:=skeleton.get_bone_global_pose(leg.hip)
	var knee_pose:=skeleton.get_bone_global_pose(leg.knee)
	var foot_pose:=skeleton.get_bone_global_pose(leg.foot)
	var upper_length:=hip_pose.origin.distance_to(knee_pose.origin)
	var lower_length:=knee_pose.origin.distance_to(foot_pose.origin)
	# Preserve a planted foot's authored height even when a redirected stride
	# would otherwise exceed leg reach. Shorten the horizontal step first.
	var reach: float=(upper_length+lower_length)*0.998
	var vertical: float=target.y-hip_pose.origin.y
	var horizontal:=Vector3(target.x-hip_pose.origin.x,0.0,target.z-hip_pose.origin.z)
	var horizontal_reach: float=sqrt(maxf(reach*reach-vertical*vertical,0.0))
	if horizontal.length()>horizontal_reach:
		horizontal=horizontal.normalized()*horizontal_reach
		target.x=hip_pose.origin.x+horizontal.x
		target.z=hip_pose.origin.z+horizontal.z
	var direction: Vector3=(target-hip_pose.origin).normalized()
	var distance:=clampf(target.distance_to(hip_pose.origin),0.04,reach)
	target=hip_pose.origin+direction*distance
	var current_pole: Vector3=knee_pose.origin-hip_pose.origin
	current_pole=(current_pole-direction*current_pole.dot(direction)).normalized()
	var desired_pole: Vector3=(forward-direction*forward.dot(direction)).normalized()
	var pole: Vector3=current_pole.lerp(desired_pole,clampf(weight,0.0,1.0)).normalized()
	if pole.length_squared()<0.01: pole=desired_pole
	var along: float=(upper_length*upper_length+distance*distance-lower_length*lower_length)/(2.0*distance)
	var bend: float=sqrt(maxf(upper_length*upper_length-along*along,0.000001))
	var knee_target:=hip_pose.origin+direction*along+pole*bend
	var hip_delta:=Quaternion((knee_pose.origin-hip_pose.origin).normalized(),(knee_target-hip_pose.origin).normalized())
	_set_global_rotation(leg.hip,Basis(hip_delta)*hip_pose.basis)
	knee_pose=skeleton.get_bone_global_pose(leg.knee)
	var moved_foot:=skeleton.get_bone_global_pose(leg.foot)
	var knee_delta:=Quaternion((moved_foot.origin-knee_pose.origin).normalized(),(target-knee_pose.origin).normalized())
	_set_global_rotation(leg.knee,Basis(knee_delta)*knee_pose.basis)
	# The feet keep their authored orientation; pelvis and torso are untouched.
	_set_global_rotation(leg.foot,foot_pose.basis)

func _set_global_rotation(bone: int, rotation: Basis) -> void:
	var parent:=skeleton.get_bone_parent(bone)
	var parent_basis:=skeleton.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	var local: Basis=parent_basis.inverse()*rotation
	skeleton.set_bone_pose_rotation(bone,local.orthonormalized().get_rotation_quaternion())
