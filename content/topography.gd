extends RefCounted
## The forged heightfield (tools/forge/terrain.py) is the single authority for
## rendering, collision, spawn heights and planting. height_at() returns the
## elevation above BASE_Y and matches the collision triangles exactly.
const BASE_Y := -0.06
const SEA_LEVEL := -1.4
const SIZE := 641
const CELL := 0.5
const ORIGIN := Vector2(-160.0, -200.0)
static var _samples: PackedFloat32Array

static func samples() -> PackedFloat32Array:
	if _samples.is_empty():
		_samples = (load("res://assets/nacre/height.res") as Image).get_data().to_float32_array()
	return _samples

static func height_at(x: float, z: float) -> float:
	return surface(x, z) - BASE_Y

static func surface(x: float, z: float) -> float:
	if _samples.is_empty(): samples()
	var u := clampf((x - ORIGIN.x) / CELL, 0.0, SIZE - 1.001)
	var v := clampf((z - ORIGIN.y) / CELL, 0.0, SIZE - 1.001)
	var i := int(u)
	var j := int(v)
	var fx := u - i
	var fz := v - j
	var row := j * SIZE + i
	var b := _samples[row + 1]
	var c := _samples[row + SIZE]
	if fx + fz <= 1.0:
		var a := _samples[row]
		return a + (b - a) * fx + (c - a) * fz
	var d := _samples[row + SIZE + 1]
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)

static func normal_at(x: float, z: float, reach: float = 0.5) -> Vector3:
	return Vector3(surface(x - reach, z) - surface(x + reach, z), reach * 2.0, surface(x, z - reach) - surface(x, z + reach)).normalized()
