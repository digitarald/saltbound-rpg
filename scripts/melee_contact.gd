extends RefCounted
## Shared world-space melee policy. Visual effects never bypass solid geometry.

static func actor_height(actor: Node3D) -> float:
	for child: Node in actor.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			return child.shape.height
	return 1.9

static func has_clear_path(attacker: Node3D, target: Node3D) -> bool:
	if not is_instance_valid(attacker) or not is_instance_valid(target) or not attacker.is_inside_tree(): return false
	var lower: float=maxf(attacker.global_position.y,target.global_position.y)+0.25
	var upper: float=minf(attacker.global_position.y+actor_height(attacker),target.global_position.y+actor_height(target))-0.15
	if upper<=lower: return false
	var contact_y: float=lerpf(lower,upper,0.55)
	var start:=Vector3(attacker.global_position.x,contact_y,attacker.global_position.z)
	var end:=Vector3(target.global_position.x,contact_y,target.global_position.z)
	var query:=PhysicsRayQueryParameters3D.create(start,end,1)
	query.hit_from_inside=true
	return attacker.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

static func can_hit(attacker: Node3D, target: Node3D, reach: float, forward: Vector3, min_dot: float, close_radius: float=0.8) -> bool:
	if not is_instance_valid(attacker) or not is_instance_valid(target): return false
	var offset:=target.global_position-attacker.global_position
	offset.y=0.0
	var distance:=offset.length()
	if distance>reach: return false
	if distance>=close_radius and forward.dot(offset.normalized())<=min_dot: return false
	return has_clear_path(attacker,target)
