extends "res://tools/forge/moves.gd"
## Packs forged villagers and bakes how they move into one texture per body, so a
## whole village needs no skeletons. Two texels per bone and row: the turn from
## the rest pose, then the offset with the bone's scale in w (0 hides a tool).
##   godot --headless --path . --script res://tools/forge/villagers.gd [-- moves|meshes]
const OUT := "res://assets/nacre/villagers/"
const PROP := 65
## Poses in moves_data.gd's units. `on` layers arms and chest over an authored
## clip; without it the whole body follows the keys. `prop` says where the tool
## goes: grip, right, left, hands, shoulder, or a fixed place in the rig.
const EASE := {"arm_r": 0.0, "arm_l": 0.0, "fist_r": 0.0, "fist_l": 0.0, "lean": Vector3.ZERO, "look": Vector3.ZERO}
const SEAT := {"hips": Vector3(0,.50,-.04), "hips_turn": Vector3(-4,0,0), "chest": Vector3(20,0,0), "head": Vector3(30,0,0), "lf": Vector3(.15,.086,.36), "rf": Vector3(-.16,.086,.30), "lf_turn": Vector3(0,14,0), "rf_turn": Vector3(0,-16,0), "blade": Vector3.ZERO}
## People at ease: feet under them, hands hanging, weight on one leg.
const STAND := {"hips": Vector3(-.012,.936,-.012), "hips_turn": Vector3(0,3,1.5), "chest": Vector3(1,-1,-1), "head": Vector3(3,0,0), "rh": Vector3(-.285,.992,.045), "lh": Vector3(.275,.985,.03), "lf": Vector3(.118,.086,-.030), "rf": Vector3(-.098,.086,-.085), "lf_turn": Vector3(0,16,0), "rf_turn": Vector3(0,-9,0), "elbow_r": Vector3(-.3,.2,-.6), "elbow_l": Vector3(.3,.2,-.6)}
const CLIPS := {
	"idle": {"on": "stand", "length": 2.5, "fps": 12},
	"walk": {"on": "walk_0", "length": 1.3333, "fps": 24},
	"run": {"on": "run_0", "length": .9333, "fps": 24},
	# Two people with something to say, and one who would rather not.
	"talk": {"on": "stand", "length": 7.5, "fps": 15, "keys": [
		[.00, {}],
		[.08, {"arm_r": 1.0, "rh": Vector3(-.26,1.14,.34), "elbow_r": Vector3(-.5,0,0), "look": Vector3(-4,6,3)}],
		[.15, {"rh": Vector3(-.34,1.20,.36), "look": Vector3(6,2,-2)}],
		[.21, {"rh": Vector3(-.24,1.12,.36), "look": Vector3(-2,4,2)}],
		[.30, {"arm_l": 1.0, "lh": Vector3(.26,1.12,.34), "elbow_l": Vector3(.5,0,0), "lean": Vector3(4,0,0)}],
		[.38, {"rh": Vector3(-.42,1.10,.28), "lh": Vector3(.42,1.10,.28), "lean": Vector3(-3,0,0), "look": Vector3(-8,-4,-4)}],
		[.47, {"rh": Vector3(-.42,1.08,.28), "lh": Vector3(.42,1.08,.28)}],
		[.56, {"arm_r": 0.0, "arm_l": 0.0, "lean": Vector3.ZERO, "look": Vector3(4,0,0)}],
		[.70, {"arm_l": 0.0, "look": Vector3(10,-8,0)}],
		[.78, {"arm_l": 1.0, "lh": Vector3(.24,1.26,.40), "look": Vector3(-2,-10,0)}],
		[.88, {"lh": Vector3(.30,1.20,.38)}],
		[1.0, "guard"]]},
	"listen": {"on": "stand", "length": 5.0, "fps": 12, "keys": [
		[.00, {"arm_r": 1.0, "arm_l": 1.0, "rh": Vector3(-.045,1.01,.225), "lh": Vector3(.05,1.00,.235), "elbow_r": Vector3(-.6,0,.2), "elbow_l": Vector3(.6,0,.2), "fist_r": .5, "fist_l": .5}],
		[.22, {"look": Vector3(9,2,0)}], [.30, {"look": Vector3(-1,2,0)}], [.38, {"look": Vector3(8,1,0)}], [.50, {"look": Vector3(0,-3,4)}], [.78, {"look": Vector3(2,-4,5)}], [1.0, "first"]]},
	"grieve": {"on": "stand", "length": 5.0, "fps": 10, "keys": [
		[.00, {"arm_r": 1.0, "arm_l": 1.0, "rh": Vector3(-.035,1.20,.20), "lh": Vector3(.045,1.17,.215), "elbow_r": Vector3(-.4,0,.1), "elbow_l": Vector3(.4,0,.1), "fist_r": .7, "fist_l": .5, "lean": Vector3(9,0,0), "look": Vector3(24,4,2)}],
		[.45, {"lean": Vector3(11,0,0), "look": Vector3(28,2,1)}], [1.0, "first"]]},
	"lookout": {"on": "stand", "length": 7.5, "fps": 10, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.10,1.70,.17), "elbow_r": Vector3(-1.4,.7,.3), "arm_l": 1.0, "lh": Vector3(.225,1.03,.04), "elbow_l": Vector3(1.2,.2,-.7), "fist_l": .8, "look": Vector3(-4,14,0)}],
		[.35, {"look": Vector3(-3,14,0)}], [.55, {"look": Vector3(-5,-16,0), "lean": Vector3(0,-8,0)}], [.85, {"look": Vector3(-3,-18,0)}], [1.0, "first"]]},
	"point": {"on": "stand", "length": 5.0, "fps": 12, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.30,1.44,.60), "elbow_r": Vector3(-.6,0,0), "look": Vector3(-3,-4,0), "lean": Vector3(3,-8,0)}],
		[.35, {"rh": Vector3(-.28,1.46,.60)}], [.60, {"rh": Vector3(-.36,1.42,.58), "look": Vector3(-2,-10,3)}], [1.0, "first"]]},
	"wave": {"on": "stand", "length": 1.6667, "fps": 20, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.38,1.76,.14), "elbow_r": Vector3(-1,-.2,0), "look": Vector3(-8,0,3)}],
		[.25, {"rh": Vector3(-.20,1.82,.14)}], [.50, {"rh": Vector3(-.40,1.75,.14)}], [.75, {"rh": Vector3(-.20,1.82,.14)}], [1.0, "first"]]},
	# Work
	"mend": {"length": 4.0, "fps": 15, "prop": [0,.56,.09], "keys": [
		[.00, {"rh": Vector3(-.12,.80,.36), "lh": Vector3(.11,.76,.36), "fist_r": .8, "fist_l": .8, "elbow_r": Vector3(-.5,0,0), "elbow_l": Vector3(.5,0,0)}],
		[.14, {"rh": Vector3(-.02,.78,.38)}], [.26, {"rh": Vector3(-.17,.96,.34), "head": Vector3(26,-4,0)}], [.40, {"rh": Vector3(-.10,.79,.36), "head": Vector3(30,0,0)}],
		[.55, {"rh": Vector3(.01,.77,.38), "lh": Vector3(.13,.78,.35)}], [.70, {"rh": Vector3(-.20,.93,.36), "chest": Vector3(17,-4,0)}], [.84, {"lh": Vector3(.09,.75,.38), "rh": Vector3(-.11,.80,.37)}], [1.0, "first"]]},
	"brood": {"length": 6.0, "fps": 10, "prop": [0,0,-.02], "keys": [
		[.00, {"chest": Vector3(40,0,0), "head": Vector3(56,3,0), "rh": Vector3(-.05,.74,.36), "lh": Vector3(.06,.72,.37), "fist_r": .6, "fist_l": .5, "elbow_r": Vector3(-.8,0,0), "elbow_l": Vector3(.8,0,0)}],
		[.35, {"chest": Vector3(42,0,0), "head": Vector3(60,2,0)}], [.60, {"head": Vector3(50,-10,3), "rh": Vector3(-.04,.76,.36)}], [1.0, "first"]]},
	"dangle": {"length": 3.0, "fps": 15, "keys": [
		[.00, {"hips": Vector3(0,.10,-.10), "hips_turn": Vector3(-6,0,0), "chest": Vector3(2,0,0), "head": Vector3(4,8,0), "rh": Vector3(-.26,.06,-.02), "lh": Vector3(.26,.06,-.02), "rf": Vector3(-.10,-.33,.42), "lf": Vector3(.10,-.34,.28), "rf_turn": Vector3(14,0,0), "lf_turn": Vector3(24,0,0)}],
		[.50, {"rf": Vector3(-.10,-.34,.28), "lf": Vector3(.10,-.33,.42), "rf_turn": Vector3(24,0,0), "lf_turn": Vector3(14,0,0), "head": Vector3(6,-8,3), "chest": Vector3(4,0,0)}], [1.0, "first"]]},
	"sweep": {"length": 2.6, "fps": 18, "prop": "grip", "polearm": true, "keys": [
		[.00, {"hips": Vector3(-.03,.90,.0), "hips_turn": Vector3(4,-14,0), "chest": Vector3(20,-24,0), "head": Vector3(30,-10,0), "rh": Vector3(-.16,.98,.30), "blade": Vector3(-.42,-.80,.42), "both": 1.0, "haft": .38, "fist_r": 1.0, "elbow_l": Vector3(.4,.5,0), "lf": Vector3(.13,.086,.14), "rf": Vector3(-.14,.086,-.06), "rf_turn": Vector3(0,-18,0), "lf_turn": Vector3(0,10,0)}],
		[.30, {"hips": Vector3(.03,.89,.03), "hips_turn": Vector3(4,8,0), "chest": Vector3(22,16,0), "head": Vector3(30,10,0), "rh": Vector3(-.04,.98,.36), "blade": Vector3(.44,-.80,.40)}],
		[.45, {"rh": Vector3(-.03,1.02,.36), "blade": Vector3(.50,-.74,.44)}], [.80, {"rh": Vector3(-.16,1.03,.30), "blade": Vector3(-.40,-.76,.50), "hips": Vector3(-.03,.90,.0), "hips_turn": Vector3(4,-14,0), "chest": Vector3(20,-22,0), "head": Vector3(29,-9,0)}], [1.0, "first"]]},
	"tend": {"on": "stand", "length": 5.0, "fps": 15, "prop": "right", "keys": [
		[.00, {"arm_r": 1.0, "arm_l": 1.0, "fist_r": .7, "lean": Vector3(14,0,0), "look": Vector3(20,0,0), "rh": Vector3(-.20,1.06,.44), "lh": Vector3(.24,1.02,.42)}],
		[.14, {"rh": Vector3(.04,1.05,.50), "lean": Vector3(16,8,0)}], [.28, {"rh": Vector3(-.26,1.05,.46), "lean": Vector3(15,-4,0)}], [.42, {"rh": Vector3(-.02,1.06,.50)}],
		[.60, {"rh": Vector3(-.24,1.08,.38), "lh": Vector3(.30,1.02,.48), "lean": Vector3(8,0,0), "look": Vector3(4,-14,0)}], [.82, {"look": Vector3(6,-12,0), "lh": Vector3(.18,1.03,.50)}], [1.0, "first"]]},
	"haul": {"length": 3.2, "fps": 18, "prop": "line", "keys": [
		[.00, {"hips": Vector3(0,.82,-.10), "hips_turn": Vector3(-4,-24,0), "chest": Vector3(6,-26,0), "head": Vector3(4,4,0), "rh": Vector3(-.10,1.02,.24), "lh": Vector3(.04,1.03,.58), "fist_r": 1.0, "fist_l": 1.0, "elbow_r": Vector3(-.7,.4,-.6), "lf": Vector3(.12,.086,.30), "lf_turn": Vector3(-4,6,0), "rf": Vector3(-.16,.09,-.34), "rf_turn": Vector3(8,-46,0)}],
		[.30, {"hips": Vector3(0,.80,-.22), "chest": Vector3(-10,-34,0), "rh": Vector3(-.14,1.0,.06), "lh": Vector3(.02,1.02,.34)}],
		[.45, {"rh": Vector3(-.06,1.02,.46), "lh": Vector3(.05,1.02,.32)}],
		[.60, {"hips": Vector3(0,.82,-.10), "chest": Vector3(4,-20,0), "rh": Vector3(-.05,1.03,.60), "lh": Vector3(.05,1.02,.28)}],
		[.84, {"hips": Vector3(0,.80,-.22), "chest": Vector3(-8,-26,0), "rh": Vector3(-.08,1.02,.34), "lh": Vector3(.08,1.0,.10)}], [1.0, "first"]]},
	# Things in hand, standing and on the move
	"crate_idle": {"on": "stand", "length": 2.5, "fps": 10, "prop": "hands", "pose": {"arm_r": 1.0, "arm_l": 1.0, "rh": Vector3(-.235,.99,.32), "lh": Vector3(.235,.99,.32), "elbow_r": Vector3(-.4,0,-.4), "elbow_l": Vector3(.4,0,-.4), "lean": Vector3(-8,0,0), "fist_r": .4, "fist_l": .4}},
	"crate_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "hands", "pose": {"arm_r": 1.0, "arm_l": 1.0, "rh": Vector3(-.235,1.0,.33), "lh": Vector3(.235,1.0,.33), "elbow_r": Vector3(-.4,0,-.4), "elbow_l": Vector3(.4,0,-.4), "lean": Vector3(-9,0,0), "fist_r": .4, "fist_l": .4}},
	"basket_idle": {"on": "stand", "length": 2.5, "fps": 10, "prop": "left", "pose": {"arm_l": 1.0, "lh": Vector3(.31,.93,.10), "elbow_l": Vector3(.6,0,-.4), "fist_l": 1.0, "lean": Vector3(0,0,-3)}},
	"basket_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "left", "pose": {"arm_l": 1.0, "lh": Vector3(.32,.93,.09), "elbow_l": Vector3(.6,0,-.4), "fist_l": 1.0, "lean": Vector3(0,0,-3)}},
	"jar_idle": {"on": "stand", "length": 2.5, "fps": 10, "prop": "shoulder", "pose": {"arm_r": 1.0, "rh": Vector3(-.24,1.72,.13), "elbow_r": Vector3(-1.2,.2,.3), "look": Vector3(2,10,9), "lean": Vector3(0,0,4)}},
	"jar_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "shoulder", "pose": {"arm_r": 1.0, "rh": Vector3(-.24,1.72,.13), "elbow_r": Vector3(-1.2,.2,.3), "look": Vector3(2,8,9), "lean": Vector3(0,0,4)}},
	"lantern_idle": {"on": "stand", "length": 2.5, "fps": 10, "prop": "right", "pose": {"arm_r": 1.0, "rh": Vector3(-.31,1.26,.34), "elbow_r": Vector3(-.6,-.2,0), "fist_r": 1.0}},
	"lantern_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "right", "pose": {"arm_r": 1.0, "rh": Vector3(-.31,1.28,.35), "elbow_r": Vector3(-.6,-.2,0), "fist_r": 1.0}},
	"staff_idle": {"on": "stand", "length": 5.0, "fps": 10, "prop": "grip", "polearm": true, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.30,.99,.26), "blade": Vector3(-.02,-1,.05), "elbow_r": Vector3(-.5,0,-.3), "fist_r": 1.0, "lean": Vector3(10,0,0), "look": Vector3(8,0,0)}], [.4, {"look": Vector3(6,10,0)}], [.75, {"look": Vector3(8,-8,2)}], [1.0, "first"]]},
	"staff_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "grip", "polearm": true, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.30,1.02,.40), "blade": Vector3(-.02,-.99,.10), "elbow_r": Vector3(-.5,0,-.3), "fist_r": 1.0, "lean": Vector3(11,0,0)}], [.5, {"rh": Vector3(-.30,.99,.12), "blade": Vector3(-.02,-.99,-.14)}], [.78, {"rh": Vector3(-.30,1.08,.30), "blade": Vector3(-.02,-.99,-.02)}], [1.0, "first"]]},
	"pack_idle": {"on": "stand", "length": 2.5, "fps": 10, "prop": "back", "pose": {"arm_r": 1.0, "rh": Vector3(-.20,1.50,.10), "elbow_r": Vector3(-.8,-.6,.4), "fist_r": 1.0, "lean": Vector3(12,0,0), "look": Vector3(-2,0,0)}},
	"pack_walk": {"on": "walk_0", "length": 1.3333, "fps": 24, "prop": "back", "pose": {"arm_r": 1.0, "rh": Vector3(-.20,1.50,.10), "elbow_r": Vector3(-.8,-.6,.4), "fist_r": 1.0, "lean": Vector3(14,0,0)}},
	# What the sea remembers: scripts/nights/ plays these.
	"hold": {"length": 2.4, "fps": 20, "keys": [
		[.00, {"hips": Vector3(0,.84,.02), "hips_turn": Vector3(6,6,0), "chest": Vector3(4,4,0), "head": Vector3(-12,-4,0), "rh": Vector3(-.27,1.66,.40), "lh": Vector3(.25,1.72,.36), "elbow_r": Vector3(-.7,-.5,0), "elbow_l": Vector3(.7,-.5,0), "lf": Vector3(.14,.086,.30), "lf_turn": Vector3(0,8,0), "rf": Vector3(-.16,.10,-.34), "rf_turn": Vector3(12,-34,0)}],
		[.22, {"rh": Vector3(-.28,1.64,.41), "chest": Vector3(6,4,1)}], [.40, {"rh": Vector3(-.26,1.67,.40), "lh": Vector3(.26,1.70,.37), "hips": Vector3(0,.82,.0)}],
		[.62, {"chest": Vector3(3,5,-1), "lh": Vector3(.25,1.73,.36), "head": Vector3(-8,-2,2)}], [.80, {"rh": Vector3(-.28,1.65,.41)}], [1.0, "first"]]},
	"falter": {"length": 2.0, "fps": 20, "keys": [
		[.00, {"hips": Vector3(-.02,.62,-.06), "hips_turn": Vector3(12,10,0), "chest": Vector3(26,8,-6), "head": Vector3(8,-6,0), "rh": Vector3(-.30,1.18,.46), "lh": Vector3(.24,1.46,.40), "elbow_r": Vector3(-.7,-.2,0), "elbow_l": Vector3(.7,-.4,0), "lf": Vector3(.15,.086,.30), "rf": Vector3(-.14,.13,-.38), "rf_turn": Vector3(38,-14,0)}],
		[.25, {"rh": Vector3(-.29,1.21,.45), "chest": Vector3(24,8,-4)}], [.55, {"lh": Vector3(.25,1.43,.41), "head": Vector3(12,-4,2)}], [.80, {"rh": Vector3(-.31,1.17,.46)}], [1.0, "first"]]},
	"beckon": {"on": "stand", "length": 1.8, "fps": 20, "keys": [
		[.00, {"arm_r": 1.0, "rh": Vector3(-.42,1.42,.42), "elbow_r": Vector3(-.7,-.3,0), "lean": Vector3(4,-10,0), "look": Vector3(-2,-6,0)}],
		[.35, {"rh": Vector3(-.24,1.56,.12)}], [.50, {"rh": Vector3(-.23,1.55,.12)}], [1.0, "first"]]},
	"swear": {"on": "stand", "length": 5.0, "fps": 12, "keys": [
		[.00, {"arm_r": 1.0, "arm_l": 1.0, "rh": Vector3(-.33,1.70,.12), "lh": Vector3(.02,1.27,.18), "elbow_r": Vector3(-1,-.3,0), "elbow_l": Vector3(.7,-.3,.1), "look": Vector3(-6,0,0)}],
		[.40, {"rh": Vector3(-.33,1.72,.12), "look": Vector3(-3,4,0)}], [.75, {"look": Vector3(-6,-3,0)}], [1.0, "first"]]},
	"laugh": {"on": "stand", "length": 2.5, "fps": 18, "keys": [
		[.00, {"arm_l": 1.0, "lh": Vector3(.06,1.12,.20), "elbow_l": Vector3(.7,0,-.1), "look": Vector3(-10,4,4), "lean": Vector3(-2,0,0)}],
		[.18, {"lean": Vector3(5,0,0), "look": Vector3(-2,4,2)}], [.32, {"lean": Vector3(0,0,0), "look": Vector3(-14,2,4)}], [.48, {"lean": Vector3(6,0,0), "look": Vector3(4,6,2)}], [.70, {"lean": Vector3(1,0,0), "look": Vector3(-6,8,4)}], [1.0, "first"]]},
	"strain": {"length": 1.8, "fps": 20, "keys": [
		[.00, {"hips": Vector3(0,.86,.10), "hips_turn": Vector3(8,0,0), "chest": Vector3(20,3,0), "head": Vector3(-6,-6,0), "rh": Vector3(-.58,1.16,-.16), "lh": Vector3(.58,1.20,-.14), "fist_r": 1.0, "fist_l": 1.0, "elbow_r": Vector3(-.5,-.4,-.6), "elbow_l": Vector3(.5,-.4,-.6), "lf": Vector3(.15,.086,.32), "rf": Vector3(-.16,.10,-.20), "rf_turn": Vector3(10,-24,0)}],
		[.30, {"hips": Vector3(.02,.84,.13), "chest": Vector3(24,-4,2), "rh": Vector3(-.57,1.19,-.18)}], [.50, {"chest": Vector3(22,-5,1), "lh": Vector3(.57,1.17,-.18), "head": Vector3(2,6,0)}], [.78, {"chest": Vector3(18,4,-1)}], [1.0, "first"]]},
	"bound": {"length": 4.0, "fps": 12, "keys": [
		[.00, {"hips": Vector3(0,.50,-.02), "hips_turn": Vector3(6,0,0), "chest": Vector3(16,0,0), "head": Vector3(34,4,0), "rh": Vector3(-.60,1.04,-.12), "lh": Vector3(.60,1.05,-.12), "fist_r": .7, "fist_l": .7, "elbow_r": Vector3(-.4,-.5,-.6), "elbow_l": Vector3(.4,-.5,-.6), "lf": Vector3(.13,.11,-.42), "rf": Vector3(-.13,.11,-.42), "lf_turn": Vector3(74,4,0), "rf_turn": Vector3(74,-4,0)}],
		[.45, {"chest": Vector3(20,0,0), "head": Vector3(38,2,1)}], [1.0, "first"]]},
	# Fear
	"cower": {"length": 2.0, "fps": 15, "keys": [
		[.00, {"hips": Vector3(0,.60,-.12), "hips_turn": Vector3(14,0,0), "chest": Vector3(44,6,0), "head": Vector3(50,8,0), "rh": Vector3(-.10,1.18,.40), "lh": Vector3(.10,1.22,.36), "elbow_r": Vector3(-.7,.4,.6), "elbow_l": Vector3(.7,.4,.6), "lf": Vector3(.15,.086,.16), "rf": Vector3(-.15,.10,-.12), "rf_turn": Vector3(14,-14,0)}],
		[.12, {"chest": Vector3(45,6,1)}], [.25, {"chest": Vector3(43,6,-1), "head": Vector3(48,8,0)}], [.40, {"chest": Vector3(45,5,1)}], [.62, {"head": Vector3(34,20,0), "chest": Vector3(40,8,0)}], [.80, {"head": Vector3(48,6,0), "chest": Vector3(45,6,0)}], [1.0, "first"]]},
}
var sword: Array[Transform3D] = []
var clips: AnimationPlayer

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var jobs := OS.get_cmdline_user_args()
	if jobs.is_empty() or "meshes" in jobs: _meshes()
	if jobs.is_empty() or "moves" in jobs: _moves()
	quit()

func _meshes() -> void:
	var source := "res://.build/forge/villagers/"
	for file in DirAccess.get_files_at(source):
		if not file.ends_with(".json"): continue
		var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source + file))
		var blob := FileAccess.get_file_as_bytes(source + file.replace(".json", ".bin"))
		# The forge lists bones by name; the baked texture follows the rig's order.
		var order := PackedByteArray()
		var skeleton: Skeleton3D = load("res://assets/characters/hero_%d.scn" % int(head.body)).instantiate().find_children("*", "Skeleton3D", true, false)[0]
		for id: String in head.bones: order.append(skeleton.find_bone(id))
		order.append(PROP)
		skeleton.owner.free()
		for level in head.lods.size():
			var s: Dictionary = head.lods[level]
			var cut := func(key: String) -> PackedByteArray: return blob.slice(int(s[key][0]), int(s[key][0] + s[key][1]))
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = (cut.call("pos") as PackedByteArray).to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL] = (cut.call("nrm") as PackedByteArray).to_vector3_array()
			arrays[Mesh.ARRAY_TEX_UV] = (cut.call("uv") as PackedByteArray).to_vector2_array()
			var raw: PackedByteArray = cut.call("col")
			var colors := PackedColorArray()
			for i in int(s.count): colors.append(Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]))
			arrays[Mesh.ARRAY_COLOR] = colors
			# The skeleton lives in a texture, so bindings are plain attributes.
			var bones: PackedByteArray = cut.call("bones")
			var weights: PackedByteArray = cut.call("weights")
			# Two to a float: Compatibility drops half of a packed custom format.
			var bound := PackedFloat32Array()
			for v in int(s.count):
				for k: int in [0, 2]: bound.append(order[bones[v * 4 + k]] + 128.0 * order[bones[v * 4 + k + 1]])
				for k: int in [0, 2]: bound.append(weights[v * 4 + k] + 256.0 * weights[v * 4 + k + 1])
			arrays[Mesh.ARRAY_CUSTOM0] = bound
			arrays[Mesh.ARRAY_INDEX] = (cut.call("idx") as PackedByteArray).to_int32_array()
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			mesh.custom_aabb = AABB(Vector3(-1.1, -.6, -1.1), Vector3(2.2, 2.8, 2.4))
			mesh.set_meta("body", int(head.body))
			ResourceSaver.save(mesh, "%s%s_lod%d.res" % [OUT, head.name, level], ResourceSaver.FLAG_COMPRESS)
		print("packed villager ", head.name)

func _moves() -> void:
	for body in 2:
		var model: Node3D = load("res://assets/characters/hero_%d.scn" % body).instantiate()
		root.add_child(model)
		rig = model.find_children("*", "Skeleton3D", true, false)[0]
		clips = model.find_children("*", "AnimationPlayer", true, false)[0]
		rest.clear()
		for b in rig.get_bone_count(): rest.append(rig.get_bone_global_rest(b))
		size = rest[bone("upperarm_r")].origin.y / 1.455
		sword = sample(clips.get_animation("idle_0"), 0.0)
		open_hand = sample(clips.get_animation("power_0"), .25)
		idle = sample(clips.get_animation("idle_unarmed_0"), 0.0)
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			if str(node.get_meta("saltbound_role", "")) != "weapon": continue
			var at := node as Node3D
			grip = Transform3D.IDENTITY
			while at != null and at is not BoneAttachment3D:
				grip = at.transform * grip
				at = at.get_parent() as Node3D
			grip = grip * (node as Node3D).transform.affine_inverse()
		var bytes := PackedByteArray()
		var table: Dictionary = {}
		var rows := 0
		for id: String in CLIPS:
			var clip: Dictionary = CLIPS[id]
			limit = HAFT_WRIST if clip.get("polearm", false) else WRIST
			var frames := roundi(float(clip.length) * float(clip.fps))
			table[id] = [rows, frames, frames / float(clip.length)]
			var turns: Array[Quaternion] = []
			for f in frames + 1:   # the last row repeats the first, so loops blend
				var out := frame(clip, float(f % frames) / frames)
				var line := PackedFloat32Array()
				for b in out.size():
					var q: Quaternion = out[b][0]
					if f > 0 and q.dot(turns[b]) < 0.0: q = -q
					if f == 0: turns.append(q)
					else: turns[b] = q
					var t: Vector3 = out[b][1]
					line.append_array([q.x, q.y, q.z, q.w, t.x, t.y, t.z, out[b][2]])
				bytes.append_array(line.to_byte_array())
			rows += frames + 1
		var image := Image.create_from_data(66 * 2, rows, false, Image.FORMAT_RGBAF, bytes)
		image.convert(Image.FORMAT_RGBAH)
		var texture := ImageTexture.create_from_image(image)
		texture.set_meta("clips", table)
		texture.set_meta("head", rest[bone("Head")].origin)
		ResourceSaver.save(texture, OUT + "moves_%d.res" % body, ResourceSaver.FLAG_COMPRESS)
		print("packed moves ", body, " ", rows, " rows, ", CLIPS.size(), " clips")
		model.free()

## One moment of a clip: for each bone its turn, offset and scale from rest.
func frame(clip: Dictionary, u: float) -> Array:
	var c := keyed(clip, u)
	var local: Array[Transform3D]
	if clip.has("on"): local = layered(clip, c, u)
	else: local = solve(c)
	for b in rest.size():
		var id := rig.get_bone_name(b)
		var right := _under(b, "hand_r")
		if not right and not _under(b, "hand_l"): continue
		var closed: float = maxf(c.fist_r if right else c.fist_l, 0.0 if right else float(c.both))
		if closed <= 0.0: continue
		var fist := sword[b].basis.get_rotation_quaternion() if right else _fist_l(b)
		local[b].basis = Basis(local[b].basis.get_rotation_quaternion().slerp(fist, closed))
	var w := world_of(local)
	var out: Array = []
	for b in rest.size():
		var turn := w[b].basis.orthonormalized() * rest[b].basis.orthonormalized().inverse()
		out.append([turn.get_rotation_quaternion(), w[b].origin - turn * rest[b].origin, 1.0])
	out.append(_prop(clip.get("prop", ""), w))
	return out

func _fist_l(b: int) -> Quaternion:
	var held := idle
	idle = sword
	var q := _mirrored(b)
	idle = held
	return q

func _prop(where: Variant, w: Array[Transform3D]) -> Array:
	var rh := w[bone("hand_r")].origin
	var lh := w[bone("hand_l")].origin
	var chest := w[bone("spine_03")].basis.orthonormalized() * rest[bone("spine_03")].basis.orthonormalized().inverse()
	# Palms sit a little beyond the wrist bones.
	var palm := func(id: String) -> Vector3: return (w[bone("middle_01" + id)].origin + w[bone("hand" + id)].origin) * .5
	if where is Array: return [Quaternion.IDENTITY, Vector3(where[0], where[1], where[2]) * size, 1.0]
	match where:
		"grip":
			var t := (w[bone("hand_r")] * grip).orthonormalized()
			return [t.basis.get_rotation_quaternion(), t.origin, 1.0]
		"right": return [Quaternion.IDENTITY, palm.call("_r"), 1.0]
		"line": return [Quaternion.IDENTITY, (palm.call("_r") + palm.call("_l")) * .5, 1.0]
		"left": return [Quaternion.IDENTITY, palm.call("_l") + Vector3(0,-.225,0), 1.0]
		"hands": return [Quaternion(Vector3.UP, chest.get_euler(EULER_ORDER_YXZ).y), (rh + lh) * .5 + Vector3(0,.03,.03), 1.0]
		"shoulder":
			var tilt := chest * Basis(Vector3(0,0,1), .16)
			return [tilt.get_rotation_quaternion(), w[bone("clavicle_r")].origin + chest * Vector3(-.165,.285,-.03), 1.0]
		"back": return [(chest * Basis(Vector3(0,0,1), .35)).get_rotation_quaternion(), w[bone("spine_03")].origin + chest * Vector3(-.06,.12,-.25), 1.0]
	return [Quaternion.IDENTITY, Vector3(0, .5, 0), 0.0]

func keyed(clip: Dictionary, u: float) -> Dictionary:
	var base := guard(idle)
	base.blade = Vector3.ZERO
	base.guard = 0.0
	base.merge(EASE, true)
	if not clip.has("on"): base.merge(SEAT if clip.keys[0][1].get("hips", Vector3.ZERO) == Vector3.ZERO else {}, true)
	if clip.has("pose"): base.merge(clip.pose, true)
	if not clip.has("keys"): return base
	var times := PackedFloat32Array()
	var keys: Array = []
	var held := base
	for entry: Array in clip.keys:
		if entry[1] is String: held = keys[0] if entry[1] == "first" else base
		else:
			held = held.duplicate()
			held.merge(entry[1], true)
		times.append(entry[0])
		keys.append(held)
	return blend(times, keys, u)

## Breathing and a slow shift of weight over planted feet.
func _standing(u: float, length: float) -> Array[Transform3D]:
	var pose := guard(idle)
	pose.merge(STAND, true)
	pose.blade = Vector3.ZERO
	pose.guard = 0.0
	var breath := sin(TAU * u * roundf(length / 2.5))
	var shift := sin(TAU * u)
	pose.hips += Vector3(.010 * shift, .002 * breath, 0)
	pose.chest += Vector3(-1.1 * breath, .8 * shift, -.5 * shift)
	pose.head += Vector3(.5 * breath, 1.5 * shift, 0)
	pose.rh += Vector3(.006 * shift, .004 * breath, 0)
	pose.lh += Vector3(.006 * shift, .004 * breath, 0)
	var local := solve(pose)
	for b in local.size():
		if _under(b, "hand_l") or _under(b, "hand_r"): local[b].basis = Basis(local[b].basis.get_rotation_quaternion().slerp(rig.get_bone_rest(b).basis.get_rotation_quaternion(), .7))
	return local

## Arms, chest and gaze over somebody else's gait.
func layered(clip: Dictionary, c: Dictionary, u: float) -> Array[Transform3D]:
	var local: Array[Transform3D]
	if clip.on == "stand": local = _standing(u, float(clip.length))
	else: local = sample(clips.get_animation(clip.on), fmod(u, 1.0) * clips.get_animation(clip.on).length)
	var w := world_of(local)
	var sway := w[bone("pelvis")].origin - rest[bone("pelvis")].origin
	sway.y += rest[bone("pelvis")].origin.y - world_of(idle)[bone("pelvis")].origin.y
	var put := func(b: int, at: Transform3D) -> void:
		var parent := rig.get_bone_parent(b)
		local[b] = w[parent].affine_inverse() * at
		w[b] = at
	var bend := func(ids: Array, turn: Vector3) -> void:
		if turn == Vector3.ZERO: return
		var share := delta(turn / ids.size())
		for id: String in ids:
			var b := bone(id)
			local[b].basis = (w[rig.get_bone_parent(b)].basis.orthonormalized().inverse() * Basis(share) * w[b].basis.orthonormalized())
			var fresh := world_of(local)
			for i in fresh.size(): w[i] = fresh[i]
	bend.call(["spine_01","spine_02","spine_03"], c.lean)
	bend.call(["neck_01","Head"], c.look)
	var chest := (w[bone("spine_03")].basis.orthonormalized() * rest[bone("spine_03")].basis.orthonormalized().inverse()).get_rotation_quaternion()
	for side: String in ["_r", "_l"]:
		var amount: float = c["arm" + side]
		if amount <= 0.0: continue
		var before := local.duplicate()
		var goal: Vector3 = (c.rh if side == "_r" else c.lh) * size + sway * Vector3(1,1,1)
		_arm(side, w, goal, chest, put, c.blade if side == "_r" else Vector3.ZERO, c)
		for id: String in ["upperarm", "lowerarm", "hand"]:
			var b := bone(id + side)
			local[b].basis = Basis(before[b].basis.get_rotation_quaternion().slerp(local[b].basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, amount)))
		var fresh := world_of(local)
		for i in fresh.size(): w[i] = fresh[i]
	return local
