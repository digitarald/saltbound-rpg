extends RefCounted
## Elevation offsets for the island's two walkable rises. Gameplay landmarks,
## scenery and collision must all sample this same function.
const BASE_Y := -0.06
const FIRST_RISE := 1.1
const SECOND_RISE := 2.8

static func height_at(_x: float, z: float) -> float:
	return FIRST_RISE * _smooth_rise(z, -21.0, -27.0) + SECOND_RISE * _smooth_rise(z, -31.0, -39.0)

static func normal_at(_x: float, z: float) -> Vector3:
	var grade := FIRST_RISE * _rise_derivative(z, -21.0, -27.0) + SECOND_RISE * _rise_derivative(z, -31.0, -39.0)
	return Vector3(0.0, 1.0, -grade).normalized()

static func _smooth_rise(z: float, beginning: float, ending: float) -> float:
	var t := clampf((beginning - z) / (beginning - ending), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _rise_derivative(z: float, beginning: float, ending: float) -> float:
	if z >= beginning or z <= ending:
		return 0.0
	var t := (beginning - z) / (beginning - ending)
	return -6.0 * t * (1.0 - t) / (beginning - ending)
