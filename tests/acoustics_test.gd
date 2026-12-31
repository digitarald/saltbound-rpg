extends SceneTree
## Standalone map checks. No audio device or scene is needed.
const Acoustics = preload("res://scripts/nacre/acoustics.gd")
const Island = preload("res://content/island.gd")
const Topography = preload("res://content/topography.gd")
const Aftermath = preload("res://scripts/nacre/aftermath.gd")
var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _initialize() -> void:
	for spot: Vector3 in [Island.ARRIVAL, Island.POINTS.clue_net, Island.POINTS.clue_bell,
			Island.POINTS.clue_memorial, Island.MOONWELL_CHECKPOINT, Island.HUNT_CHECKPOINT, Island.GUARDIAN]:
		check(Acoustics.surface(spot) == "stone", "flagstones underfoot at %s" % spot)
	check(Acoustics.surface(Vector3(-13, 0, -12)) == "grass", "soft olive grove floor")
	check(Acoustics.surface(Vector3(5, 0, 24)) == "sand", "exposed sand beside the pier")
	check(Acoustics.surface(Vector3(5, 0, 26)) == "water", "wading below the tide line")
	check(Topography.surface(0, 26) < Topography.SEA_LEVEL and Acoustics.surface(Vector3(0, 0, 26)) == "wood", "deck overrides submerged terrain")
	check(Acoustics.surface(Vector3(0, 0, 26), Aftermath.CREST) == "wood", "rising water never replaces pier steps")
	var below := Vector3(0, -3.1, 26)
	check(Acoustics.surface(below, -3.0) == "sand", "a drained bed under the pier is not the deck")
	var ebb := Acoustics.ambience(below, -3.0)
	check(ebb.surf < .02 and ebb.harbor < .04, "only distant water remains on the Low Road")
	var square := Vector3(.9, 0, 12)
	check(Acoustics.surface(square) != "water" and Acoustics.surface(square, Aftermath.STANDING) == "water", "the square floods only after release")
	check(Acoustics.ambience(square, Aftermath.STANDING).surf > Acoustics.ambience(square).surf + .25, "water in the square brings the sea closer")
	var flooded := 0
	for x in range(-12,13):
		for j in range(26):
			var spot := Vector3(x, 0, 8.0 + j * .5)
			if Acoustics.surface(spot, Aftermath.STANDING) == "water": flooded += 1
	check(flooded == 650, "every low street from the quay to the square splashes")
	check(Acoustics.surface(Island.GUARDIAN, Aftermath.CREST) == "stone", "the high court stays dry even at the crest")

	var landing := Acoustics.ambience(Island.ARRIVAL)
	var olives := Acoustics.ambience(Island.POINTS.herb_b)
	var east := Acoustics.ambience(Vector3(25, 0, -10))
	var court := Acoustics.ambience(Island.GUARDIAN)
	check(landing.harbor > .95 and landing.surf > .7 and landing.temple < .05, "surf and port dominate arrival")
	check(olives.grove > .9 and olives.surf < .15 and olives.harbor < .1, "west grove is sheltered from waves")
	check(east.surf > .55 and east.grove > .8, "eastern cove hears trees and open water")
	check(court.temple > .95 and court.harbor < .05 and court.grove < .05, "sanctuary has a distinct interior")
	var camp := Acoustics.campfire()
	check(Acoustics.ambience(camp).temple < .05 and Acoustics.ambience(camp).grove > .5, "the refuge sits outside the sanctuary")
	check(not Acoustics.in_sanctuary(camp) and Acoustics.in_sanctuary(Island.GUARDIAN), "the fire is outside the court reverb")
	var continuous := true
	for x in range(-26, 27, 3):
		for z in range(-52, 29, 2):
			var point := Vector3(x, 0, z)
			var here := Acoustics.ambience(point)
			for axis in [Vector3.RIGHT, Vector3.BACK]:
				var nearby := Acoustics.ambience(point + axis * .1)
				for layer in ["harbor", "grove", "temple", "surf"]:
					var gain: float = here[layer]
					if not is_finite(gain) or gain < 0 or gain > 1 or absf(gain - nearby[layer]) > .025:
						continuous = false
	check(continuous, "all directional gain changes are bounded and continuous across Nacre")
	var spots := Acoustics.sources()
	check(spots.bell.y > 3 and spots.bell.distance_to(Island.POINTS.clue_bell) < 4, "bell sounds from overhead")
	check(spots.fountain.distance_to(Island.POINTS.iris_message) < 1.3, "fountain is anchored to its upper basin")
	check(spots.rigging.z > 29 and spots.gull.y > spots.rigging.y, "rigging and gulls over the harbor")
	check(spots.chains.distance_to(Island.GUARDIAN) < 3 and spots.chains.y > 9, "chains follow the raised court")
	print("SALTBOUND_ACOUSTICS_RESULT ", JSON.stringify({"passed":passed, "failed":failed}))
	quit(0 if failed == 0 else 1)
