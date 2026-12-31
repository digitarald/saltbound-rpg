extends RefCounted
## Validate a version-1 save completely before changing the current adventure.
static func read_text(text: String, default_profile: Dictionary) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK: return {}
	var decoded: Variant = parser.data
	if not decoded is Dictionary: return {}
	if not _number(decoded.get("version")) or float(decoded.version) != 1.0: return {}
	var identity: Variant = decoded.get("profile",default_profile)
	var flags: Variant = decoded.get("flags",{})
	if not identity is Dictionary or not flags is Dictionary: return {}
	for key in flags:
		if not key is String or not flags[key] is bool: return {}
	var profile := default_profile.duplicate(true)
	for key in ["name","pronouns"]:
		var value: Variant = identity.get(key,profile[key])
		if not value is String: return {}
		profile[key] = value.strip_edges().left(28 if key == "name" else 40)
		if str(profile[key]).is_empty(): profile[key] = default_profile[key]
	var limits := {"affinity":2,"skin":5,"hair":5,"cloak":5,"style":3,"body":1}
	for key in limits:
		var value: Variant = identity.get(key,profile.get(key,0))
		if not _number(value): return {}
		profile[key] = clampi(int(value),0,int(limits[key]))
	var position := _position(decoded.get("position",[0,0,18]))
	var checkpoint := _position(decoded.get("checkpoint",[0,0,18]))
	if position.is_empty() or checkpoint.is_empty(): return {}
	var defaults := {"herbs":0,"elapsed":0.0,"health":100.0,"potions":3}
	for key in defaults:
		if not _number(decoded.get(key,defaults[key])): return {}
	return {
		"version":1,"profile":profile,"flags":flags.duplicate(true),
		"position":position,"checkpoint":checkpoint,
		"herbs":clampi(int(decoded.get("herbs",0)),0,3),
		"elapsed":maxf(0.0,float(decoded.get("elapsed",0.0))),
		"health":clampf(float(decoded.get("health",100.0)),1.0,100.0),
		"potions":clampi(int(decoded.get("potions",3)),0,5 if flags.get("elders_exile",false) else 3)
	}

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _position(value: Variant) -> Array:
	if not value is Array or value.size() != 3: return []
	for component in value:
		if not _number(component): return []
	return [clampf(float(value[0]),-28.0,28.0),clampf(float(value[1]),0.0,12.0),clampf(float(value[2]),-54.0,28.0)]
