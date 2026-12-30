extends MeshInstance3D
## The path a weapon's edge really travels, not a stock arc. The owner feeds it
## while a swing is live; each sample fades on its own clock.
const WAKE: Shader = preload("res://assets/shaders/fx_blade.gdshader")
const LIFE := 0.15
const STEPS := 5
var weapon: MeshInstance3D
var tint := Color("ffe2a8")
var _wake := ShaderMaterial.new()
var _swept := 0.0
var _socket: BoneAttachment3D
var _root := Vector3.ZERO
var _tip := Vector3.ZERO
var _samples: Array[Dictionary] = []
var _surface := ImmediateMesh.new()

static func attach(owner_node: Node3D, blade: MeshInstance3D, color: Color, from := .35) -> MeshInstance3D:
	var trail: MeshInstance3D = new()
	trail.weapon = blade
	trail.tint = color
	# Weapons are forged with the point along -Y.
	var low := blade.mesh.get_aabb().position.y
	trail._tip = Vector3(0, low, 0)
	trail._root = Vector3(0, low * from, 0)
	var holder: Node = blade.get_parent()
	while holder != null and not holder is BoneAttachment3D: holder = holder.get_parent()
	trail._socket = holder
	owner_node.add_child(trail)
	return trail

func _init() -> void:
	name = "BladeTrail"
	top_level = true
	mesh = _surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
	_wake.shader = WAKE
	material_override = _wake

## Bone sockets only follow the pose just before drawing. Asking the skeleton
## itself keeps the wake on the edge instead of one fast frame behind it.
func _edge() -> Transform3D:
	if not is_instance_valid(_socket): return weapon.global_transform
	var rig := _socket.get_parent() as Skeleton3D
	return rig.global_transform * rig.get_bone_global_pose(rig.find_bone(_socket.bone_name)) * (_socket.global_transform.affine_inverse() * weapon.global_transform)

func advance(delta: float, live: bool) -> void:
	for sample in _samples: sample.age += delta
	while not _samples.is_empty() and _samples[0].age > LIFE: _samples.pop_front()
	if live and is_instance_valid(weapon) and weapon.is_inside_tree():
		var at := _edge()
		if not _samples.is_empty(): _swept += (at * _tip).distance_to(_samples.back().tip)
		_samples.append({"root":at * _root, "tip":at * _tip, "age":0.0, "swept":_swept})
	_surface.clear_surfaces()
	visible = _samples.size() > 1
	if not visible: return
	global_transform = Transform3D.IDENTITY
	_wake.set_shader_parameter("tint", tint)
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := (_samples.size() - 1) * STEPS
	for i in count + 1:
		var k := mini(i / STEPS, _samples.size() - 2)
		var u := float(i - k * STEPS) / STEPS
		var a := _samples[maxi(k - 1, 0)]
		var b := _samples[k]
		var c := _samples[k + 1]
		var d := _samples[mini(k + 2, _samples.size() - 1)]
		var age := lerpf(b.age, c.age, u) / LIFE
		var along := Vector2(lerpf(b.swept, c.swept, u), 0)
		_surface.surface_set_uv(Vector2(age, 0))
		_surface.surface_set_uv2(along)
		_surface.surface_add_vertex((b.root as Vector3).cubic_interpolate(c.root, a.root, d.root, u))
		_surface.surface_set_uv(Vector2(age, 1))
		_surface.surface_set_uv2(along)
		_surface.surface_add_vertex((b.tip as Vector3).cubic_interpolate(c.tip, a.tip, d.tip, u))
	_surface.surface_end()

func clear() -> void:
	_samples.clear()
	_surface.clear_surfaces()
	visible = false
