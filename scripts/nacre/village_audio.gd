extends RefCounted
## Listen to the three nearest active chores or gaits. Compare the same two
## clip clocks used to draw each pose so a slow frame never loses a contact.
const Villager = preload("res://scripts/nacre/villager.gd")
const REACH := 12.0
const LIMIT := 3
const WORK := ["mend", "haul", "tend", "sweep", "staff_idle"]
const CARRIED := {
	"jar_walk": ["jar", Vector3(-.24, 1.55, .13)],
	"basket_walk": ["basket", Vector3(.32, .85, .09)],
	"crate_walk": ["crate", Vector3(0, 1, .33)],
	"lantern_walk": ["lantern", Vector3(-.31, 1.19, .35)],
}

var _listener := Vector3.ZERO
var _nearest: Array[Dictionary] = []
var _breath := 0.0
var _hammer := 0.0

func reset() -> void:
	_nearest.clear()
	_breath = 0.0
	_hammer = 0.0

func begin(delta: float, at: Vector3) -> void:
	_listener = at
	_nearest.clear()
	_breath = maxf(0.0, _breath - delta)
	_hammer = maxf(0.0, _hammer - delta)

func consider(node: Villager, before: float, act: String, startled: bool, square: bool) -> void:
	var distance := node.global_position.distance_to(_listener)
	if distance >= REACH or before == node.clock: return
	var clip := node.clip
	if clip == "cower":
		if not startled or before > 0.0 or _breath > 0.0: return
	elif clip in WORK:
		# People waiting their turn to leave may still be holding a tool.
		if act in ["leaving", "hunt"]: return
	elif clip != "walk" and clip != "run" and not clip.ends_with("_walk"):
		return
	var i := 0
	while i < _nearest.size() and _nearest[i].distance <= distance: i += 1
	if i >= LIMIT: return
	_nearest.insert(i, {"node":node, "distance":distance, "before":before, "boat":act == "spared" and square})
	if _nearest.size() > LIMIT: _nearest.pop_back()

func play(sound: Node) -> void:
	if sound == null: return
	for source: Dictionary in _nearest:
		var node: Villager = source.node
		var gain := 1.0 - smoothstep(7.0, REACH, source.distance)
		var length := node.length()
		var start: float = source.before / length
		var end := node.clock / length
		# The two hand strokes in the work clips have different weights.
		match node.clip:
			"cower":
				if _breath <= 0.0:
					sound.emit_at("gasp", node.to_global(Vector3(0, 1.3, .2)), gain)
					_breath = 1.5
			"sweep":
				if crossed(start, end, .035):
					sound.emit_at("sweep", node.to_global(Vector3(0, .06, .78)), gain)
			"mend":
				if crossed(start, end, .15) or crossed(start, end, .56):
					sound.emit_at("mend", node.to_global(Vector3(0, .79, .36)), gain * (.72 if fposmod(end, 1.0) < .5 else 1.0))
			"haul":
				if crossed(start, end, .04) or crossed(start, end, .61):
					sound.emit_at("haul", node.to_global(Vector3(0, 1.0, .44)), gain * (.82 if fposmod(end, 1.0) < .5 else 1.0))
			"tend":
				if not crossed(start, end, .14) and not crossed(start, end, .42): continue
				if source.boat:
					if _hammer > 0.0: continue
					_hammer = .2
				sound.emit_at("mallet" if source.boat else "basket", node.to_global(Vector3(0, 1.0, .5)), gain)
			"staff_idle":
				if crossed(start, end, .4):
					sound.emit_at("staff", node.to_global(Vector3(-.32, .02, .23)), gain)
			_:
				# The baked run plants a foot slightly before the walk does.
				var run := node.clip == "run"
				var phase := .46 if run else .5
				var left := crossed(start, end, phase + .5)
				if left or crossed(start, end, phase):
					var foot := Vector3(.12 if left else -.12, .0, .16)
					sound.emit_at("village_step", node.to_global(foot), gain * (1.0 if run else .68))
				# Weight shifts into the vessel after the foot has landed.
				if CARRIED.has(node.clip) and crossed(start, end, .58):
					var load: Array = CARRIED[node.clip]
					sound.emit_at(load[0], node.to_global(load[1]), gain)

static func crossed(start: float, end: float, phase: float) -> bool:
	return floori(start - phase) < floori(end - phase)
