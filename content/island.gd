extends RefCounted
## Y values follow Topography.height_at; update both when moving a landmark.
## Stable IDs are save keys. Add encounters with new IDs; do not renumber old ones.
const ARRIVAL := Vector3(0,0.000000,18)
const MOONWELL_CHECKPOINT := Vector3(2,3.400000,-26.5)
const HUNT_CHECKPOINT := Vector3(0,5.622965,-36)
const GUARDIAN := Vector3(0,7.400000,-45)
const ENCOUNTERS := [
	{"id":"wraith_0","kind":"wraith","position":Vector3(-10,0.000000,-3)},
	{"id":"wraith_1","kind":"lancer","position":Vector3(10,0.000000,-12)},
	{"id":"wraith_2","kind":"cantor","position":Vector3(-5,3.146387,-23)},
	{"id":"wraith_3","kind":"wraith","position":Vector3(14,3.400000,-25)},
	{"id":"echo_4","kind":"lancer","position":Vector3(-12.5,1.84,-19)},
	{"id":"echo_5","kind":"cantor","position":Vector3(18.5,3.54,-24)}
]

const POINTS := {
	"keeper": Vector3(-5,0.000000,10),
	"clue_net": Vector3(-15,0.000000,0),
	"clue_bell": Vector3(14,0.000000,-8),
	"clue_memorial": Vector3(-9,2.833333,-22),
	"altar": Vector3(2,3.400000,-29),
	"gate": Vector3(0,4.508138,-34),
	"camp_letter": Vector3(-2,0.000000,20),
	"iris_message": Vector3(10,0.000000,3),
	"prophecy": Vector3(-2,3.537701,-32),
	"herb_a": Vector3(7,0.000000,5),
	"herb_b": Vector3(-18,0.000000,-12),
	"herb_c": Vector3(17,2.135897,-20)
}
