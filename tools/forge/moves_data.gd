extends RefCounted
## Key poses for tools/forge/moves.gd. Times are fractions of the move.
## hips/rh/lh/lf/rf: positions; *_turn, chest, head: pitch, yaw (+ left), roll
## in degrees; blade: where the weapon points; both: left hand joins the haft.
const KNEEL := {
	"hips": Vector3(0,.47,-.10), "hips_turn": Vector3(12,0,0), "chest": Vector3(36,4,0), "head": Vector3(52,6,2),
	"rh": Vector3(-.27,.98,.40), "blade": Vector3(.03,1,.02), "lh": Vector3(.22,.58,.36), "both": 0.0, "open": 0.0,
	"elbow_r": Vector3.ZERO, "elbow_l": Vector3.ZERO,
	"lf": Vector3(.17,.086,.24), "lf_turn": Vector3(0,6,0), "rf": Vector3(-.17,.14,-.38), "rf_turn": Vector3(70,-8,0)
}
const REST := "guard_idle"
const MOVES := {
	# Backhand: uncoils from where the first cut ends, low on the left.
	"attack_1": {"length": 1.0, "contact": .28, "keys": [
		[.00, "guard"],
		[.13, {"hips": Vector3(.05,.76,-.02), "hips_turn": Vector3(4,28,0), "chest": Vector3(16,66,-6), "head": Vector3(6,14,0),
			"rh": Vector3(.24,.98,.26), "blade": Vector3(.72,.30,-.62), "lh": Vector3(.40,1.02,-.16),
			"lf": Vector3(.17,.086,.10), "rf": Vector3(-.12,.10,-.20), "rf_turn": Vector3(14,-28,0), "lf_turn": Vector3(0,14,0)}],
		[.22, {"hips": Vector3(.02,.76,.10), "hips_turn": Vector3(6,2,0), "chest": Vector3(15,16,-2), "head": Vector3(4,2,0),
			"rh": Vector3(.02,1.12,.54), "blade": Vector3(.86,.16,.48), "lh": Vector3(.44,1.10,-.02), "rf": Vector3(-.15,.13,.12), "rf_turn": Vector3(-6,-8,0)}],
		[.28, {"hips": Vector3(-.03,.75,.16), "hips_turn": Vector3(5,-20,0), "chest": Vector3(10,-24,4), "head": Vector3(2,-6,0),
			"rh": Vector3(-.36,1.28,.56), "blade": Vector3(.18,.22,.96), "lh": Vector3(.40,1.14,-.10), "rf": Vector3(-.17,.086,.30), "rf_turn": Vector3(0,-14,0)}],
		[.38, {"hips": Vector3(-.05,.76,.15), "hips_turn": Vector3(3,-36,0), "chest": Vector3(2,-62,8), "head": Vector3(2,-14,0),
			"rh": Vector3(-.66,1.44,.06), "blade": Vector3(-.80,.46,-.38), "lh": Vector3(.30,1.10,.20)}],
		[.56, {"hips": Vector3(-.03,.78,.12), "hips_turn": Vector3(2,-28,0), "chest": Vector3(4,-46,5), "rh": Vector3(-.60,1.30,-.02), "blade": Vector3(-.62,.74,-.25), "lh": Vector3(.28,1.02,.26)}],
		[1.0, "guard"]]},
	# Finisher: both hands, a full step, and the weight of the body behind it.
	"attack_2": {"length": 1.1, "contact": .28, "keys": [
		[.00, "guard"],
		[.12, {"hips": Vector3(0,.88,-.06), "hips_turn": Vector3(-6,-14,0), "chest": Vector3(-16,-18,0), "head": Vector3(4,0,0),
			"rh": Vector3(-.10,1.74,.06), "blade": Vector3(.10,.30,-.95), "both": 1.0, "elbow_r": Vector3(-.9,-.1,.5), "elbow_l": Vector3(.9,-.1,.5),
			"lf": Vector3(.14,.086,.08), "rf": Vector3(-.13,.16,-.10), "rf_turn": Vector3(20,-10,0), "lf_turn": Vector3(0,12,0)}],
		[.21, {"hips": Vector3(0,.86,.12), "hips_turn": Vector3(4,-2,0), "chest": Vector3(4,-4,0), "head": Vector3(4,0,0),
			"rh": Vector3(-.05,1.72,.40), "blade": Vector3(.04,.96,.10), "rf": Vector3(-.14,.20,.30), "rf_turn": Vector3(-14,-4,0), "lf": Vector3(.15,.10,-.14), "lf_turn": Vector3(16,16,0)}],
		[.28, {"hips": Vector3(0,.70,.22), "hips_turn": Vector3(14,6,0), "chest": Vector3(36,8,0), "head": Vector3(8,0,0),
			"rh": Vector3(-.03,1.06,.76), "blade": Vector3(.02,.10,.99), "elbow_r": Vector3(-.8,-.7,0), "elbow_l": Vector3(.8,-.7,0),
			"rf": Vector3(-.15,.086,.56), "rf_turn": Vector3(0,-6,0), "lf": Vector3(.16,.13,-.32), "lf_turn": Vector3(34,18,0)}],
		[.34, {"hips": Vector3(0,.64,.24), "chest": Vector3(48,10,0), "head": Vector3(14,0,0), "rh": Vector3(-.02,.74,.72), "blade": Vector3(.02,-.42,.90)}],
		[.48, {"hips": Vector3(0,.65,.24), "chest": Vector3(46,10,0), "rh": Vector3(-.02,.75,.71), "blade": Vector3(.02,-.40,.91)}],
		[.70, {"hips": Vector3(0,.74,.10), "chest": Vector3(22,-6,0), "head": Vector3(6,0,0), "both": 0.0, "rh": Vector3(-.24,.98,.44), "blade": Vector3(-.10,.62,.78), "lh": Vector3(.30,1.0,.30), "rf": Vector3(-.15,.09,.16), "lf": Vector3(.17,.09,-.10), "lf_turn": Vector3(4,14,0)}],
		[1.0, "guard"]]},
	# Answer to a parry: a committed drive straight through the opening.
	"riposte": {"length": 1.0, "contact": .30, "keys": [
		[.00, "guard"],
		[.13, {"hips": Vector3(-.02,.74,-.14), "hips_turn": Vector3(2,-44,0), "chest": Vector3(6,-66,0), "head": Vector3(2,0,0),
			"rh": Vector3(-.42,1.24,-.14), "blade": Vector3(.24,.02,.97), "elbow_r": Vector3(-.6,.2,-1), "lh": Vector3(.22,1.26,.44), "open": .8,
			"lf": Vector3(.15,.086,.14), "rf": Vector3(-.14,.09,-.30), "rf_turn": Vector3(4,-46,0)}],
		[.24, {"hips": Vector3(0,.72,.10), "hips_turn": Vector3(6,-4,0), "chest": Vector3(14,-6,0), "rh": Vector3(-.22,1.22,.36), "blade": Vector3(.08,.02,1), "elbow_r": Vector3(-.9,-.5,-.2), "lh": Vector3(.36,1.14,.10), "rf": Vector3(-.15,.14,.18), "rf_turn": Vector3(-10,-10,0)}],
		[.30, {"hips": Vector3(0,.66,.30), "hips_turn": Vector3(8,24,0), "chest": Vector3(20,38,0), "head": Vector3(6,4,0), "rh": Vector3(-.04,1.20,.86), "blade": Vector3(.02,.06,1), "lh": Vector3(.46,1.14,-.26), "rf": Vector3(-.12,.086,.60), "rf_turn": Vector3(0,-4,0), "lf": Vector3(.18,.13,-.34), "lf_turn": Vector3(34,24,0)}],
		[.46, {"rh": Vector3(-.05,1.19,.84)}],
		[.68, {"hips": Vector3(0,.74,.10), "hips_turn": Vector3(4,4,0), "chest": Vector3(10,-6,0), "rh": Vector3(-.28,1.06,.36), "blade": Vector3(-.1,.7,.7), "lh": Vector3(.32,1.0,.26), "rf": Vector3(-.15,.09,.10), "lf": Vector3(.18,.09,-.02), "lf_turn": Vector3(2,14,0), "open": 0.0}],
		[1.0, "guard"]]},
	# The blade meets the blow across the body, then turns it aside.
	"parry_0": {"length": .7, "contact": .16, "keys": [
		[.00, "guard"],
		[.16, {"hips": Vector3(0,.76,.02), "hips_turn": Vector3(2,-4,0), "chest": Vector3(4,-2,0), "head": Vector3(2,0,0),
			"rh": Vector3(-.16,1.22,.46), "blade": Vector3(.62,.76,.16), "elbow_r": Vector3(-.8,-.8,0), "lh": Vector3(.22,1.38,.40), "open": .7,
			"lf": Vector3(.18,.086,.16), "rf": Vector3(-.15,.09,-.24)}],
		[.34, {"chest": Vector3(6,-6,0), "rh": Vector3(-.18,1.24,.44), "blade": Vector3(.60,.78,.14)}],
		[.52, {"chest": Vector3(2,-34,2), "rh": Vector3(-.50,1.30,.34), "blade": Vector3(-.10,.92,.36), "lh": Vector3(.28,1.12,.34), "open": .2}],
		[1.0, "guard"]]},
	"hurt_1": {"length": .5, "contact": .2, "keys": [   # struck from behind
		[.00, "guard"],
		[.22, {"hips": Vector3(0,.76,.12), "hips_turn": Vector3(12,4,0), "chest": Vector3(-14,8,0), "head": Vector3(-30,4,0), "rh": Vector3(-.52,1.16,.10), "blade": Vector3(-.5,.8,-.3), "lh": Vector3(.52,1.24,.10), "open": .6, "lf": Vector3(.18,.086,.26), "rf": Vector3(-.15,.12,-.22), "rf_turn": Vector3(24,-20,0)}],
		[.55, {"chest": Vector3(26,4,0), "head": Vector3(16,0,0), "rh": Vector3(-.38,.98,.24), "lh": Vector3(.38,1.02,.30)}],
		[1.0, "guard"]]},
	"hurt_2": {"length": .5, "contact": .2, "keys": [   # struck from the left
		[.00, "guard"],
		[.22, {"hips": Vector3(-.10,.75,-.04), "hips_turn": Vector3(2,-16,12), "chest": Vector3(4,-44,30), "head": Vector3(2,-44,30), "rh": Vector3(-.58,.96,.06), "blade": Vector3(-.7,.6,.2), "lh": Vector3(.10,1.10,.42), "open": .5, "rf": Vector3(-.30,.09,-.16), "lf": Vector3(.15,.10,.08)}],
		[.55, {"chest": Vector3(14,-18,8), "head": Vector3(8,-8,4)}],
		[1.0, "guard"]]},
	"hurt_3": {"length": .5, "contact": .2, "keys": [   # struck from the right
		[.00, "guard"],
		[.22, {"hips": Vector3(.10,.75,-.04), "hips_turn": Vector3(2,30,-10), "chest": Vector3(6,58,-22), "head": Vector3(4,42,-20), "rh": Vector3(.02,1.02,.46), "blade": Vector3(.3,.85,.3), "lh": Vector3(.56,.98,-.06), "open": .5, "lf": Vector3(.34,.09,.06)}],
		[.55, {"chest": Vector3(14,34,-6), "head": Vector3(8,14,-4)}],
		[1.0, "guard"]]},

	# ------------------------------------------------------------- polearms
	# Drowned spearman: draws back, then steps the point down a straight lane.
	"lance": {"polearm": true, "length": 1.4, "contact": .34, "keys": [
		[.00, "guard"],
		[.14, {"hips": Vector3(-.02,.80,-.08), "hips_turn": Vector3(2,-38,0), "chest": Vector3(4,-58,0), "head": Vector3(2,0,0), "both": 1.0, "haft": -.46,
			"rh": Vector3(-.36,1.10,-.12), "blade": Vector3(.18,.03,.98), "elbow_r": Vector3(-.4,.6,-.8), "elbow_l": Vector3(.5,0,0),
			"lf": Vector3(.14,.086,.20), "rf": Vector3(-.16,.09,-.28), "rf_turn": Vector3(2,-52,0)}],
		[.26, {"hips": Vector3(-.03,.76,-.16), "chest": Vector3(0,-66,0), "rh": Vector3(-.40,1.12,-.26), "lf": Vector3(.13,.12,.16), "lf_turn": Vector3(-10,4,0)}],
		[.34, {"hips": Vector3(.02,.70,.24), "hips_turn": Vector3(8,-6,0), "chest": Vector3(18,-2,0), "head": Vector3(6,0,0), "rh": Vector3(-.10,1.12,.46), "blade": Vector3(.03,.02,1), "elbow_r": Vector3(-.4,0,0),
			"lf": Vector3(.15,.086,.62), "lf_turn": Vector3(0,4,0), "rf": Vector3(-.17,.12,-.28), "rf_turn": Vector3(28,-34,0)}],
		[.50, {"rh": Vector3(-.10,1.10,.44)}],
		[.74, {"hips": Vector3(0,.76,.06), "hips_turn": Vector3(4,-26,0), "chest": Vector3(6,-38,0), "rh": Vector3(-.32,1.08,.02), "blade": Vector3(.14,.30,.94), "lf": Vector3(.15,.09,.24), "rf": Vector3(-.16,.09,-.24), "rf_turn": Vector3(0,-44,0)}],
		[1.0, "guard"]]},
	# The full width of the haft, low from her right and through to the left.
	"sweep": {"polearm": true, "length": 1.5, "contact": .32, "keys": [
		[.00, "guard"],
		[.18, {"hips": Vector3(-.05,.78,-.06), "hips_turn": Vector3(4,-52,0), "chest": Vector3(10,-92,-4), "head": Vector3(2,-14,0), "both": 1.0, "haft": -.30,
			"rh": Vector3(-.52,1.02,-.14), "blade": Vector3(-.74,.12,-.66), "lf": Vector3(.16,.086,.16), "rf": Vector3(-.20,.09,-.26), "rf_turn": Vector3(0,-58,0)}],
		[.25, {"hips": Vector3(-.03,.76,-.04), "chest": Vector3(12,-86,-4), "rh": Vector3(-.52,.98,-.06)}],
		[.32, {"hips": Vector3(.02,.70,.12), "hips_turn": Vector3(6,-4,0), "chest": Vector3(20,-6,2), "head": Vector3(6,0,0), "rh": Vector3(-.10,.94,.52), "blade": Vector3(-.06,-.10,.99), "rf": Vector3(-.20,.10,.02), "rf_turn": Vector3(6,-20,0)}],
		[.40, {"hips": Vector3(.06,.72,.12), "hips_turn": Vector3(6,34,0), "chest": Vector3(16,66,4), "head": Vector3(4,20,0), "rh": Vector3(.34,1.02,.30), "blade": Vector3(.92,.10,-.10), "haft": -.18, "rf_turn": Vector3(10,6,0)}],
		[.52, {"chest": Vector3(14,76,4), "rh": Vector3(.38,1.06,.18), "blade": Vector3(.80,.24,-.50)}],
		[.76, {"hips": Vector3(.02,.76,.04), "hips_turn": Vector3(4,6,0), "chest": Vector3(8,4,0), "head": Vector3(4,0,0), "both": 0.0, "rh": Vector3(-.20,1.04,.34), "blade": Vector3(.10,.92,.30), "lh": Vector3(.34,1.0,.24), "rf": Vector3(-.16,.09,-.12), "rf_turn": Vector3(4,-30,0)}],
		[1.0, "guard"]]},
	# Second phase: the same arc thrown straight back.
	"backsweep": {"polearm": true, "length": 1.3, "contact": .32, "keys": [
		[.00, "guard"],
		[.18, {"hips": Vector3(.06,.74,.04), "hips_turn": Vector3(6,34,0), "chest": Vector3(14,76,4), "head": Vector3(4,18,0), "both": 1.0, "haft": -.20,
			"rh": Vector3(.38,1.06,.18), "blade": Vector3(.80,.24,-.50), "lf": Vector3(.18,.086,.18), "rf": Vector3(-.18,.09,-.08), "rf_turn": Vector3(8,-4,0)}],
		[.25, {"rh": Vector3(.38,1.08,.20)}],
		[.32, {"hips": Vector3(0,.72,.12), "hips_turn": Vector3(6,-2,0), "chest": Vector3(16,-4,-2), "head": Vector3(4,0,0), "rh": Vector3(-.04,1.12,.54), "blade": Vector3(.10,.06,.99), "haft": -.28}],
		[.40, {"hips": Vector3(-.05,.74,.08), "hips_turn": Vector3(4,-44,0), "chest": Vector3(6,-78,-4), "head": Vector3(2,-16,0), "rh": Vector3(-.54,1.20,.10), "blade": Vector3(-.90,.22,-.30), "rf_turn": Vector3(0,-40,0)}],
		[.54, {"chest": Vector3(6,-84,-4), "rh": Vector3(-.54,1.22,-.02), "blade": Vector3(-.74,.36,-.56)}],
		[1.0, "guard"]]},
	# Overhead, both hands, and the court shakes.
	"crash": {"polearm": true, "length": 1.7, "contact": .38, "keys": [
		[.00, "guard"],
		[.18, {"hips": Vector3(0,.90,-.08), "hips_turn": Vector3(-8,-8,0), "chest": Vector3(-20,-12,0), "head": Vector3(-2,0,0), "both": 1.0, "haft": -.34,
			"rh": Vector3(-.12,1.66,-.02), "blade": Vector3(.04,.66,-.75), "elbow_r": Vector3(-.8,.8,.7), "elbow_l": Vector3(.8,.8,.7), "lf": Vector3(.18,.086,.08), "rf": Vector3(-.18,.09,-.16)}],
		[.31, {"hips": Vector3(0,.92,-.10), "chest": Vector3(-26,-10,0), "rh": Vector3(-.12,1.72,-.06), "lf": Vector3(.18,.20,.16), "lf_turn": Vector3(-14,8,0)}],
		[.38, {"hips": Vector3(0,.62,.20), "hips_turn": Vector3(18,2,0), "chest": Vector3(52,2,0), "head": Vector3(20,0,0), "rh": Vector3(-.10,.72,.56), "blade": Vector3(.02,-.46,.89), "elbow_r": Vector3(-.6,.3,0), "elbow_l": Vector3(.6,.3,0),
			"lf": Vector3(.20,.086,.52), "lf_turn": Vector3(0,8,0), "rf": Vector3(-.18,.13,-.30), "rf_turn": Vector3(34,-20,0)}],
		[.58, {"hips": Vector3(0,.61,.20), "chest": Vector3(54,2,0), "rh": Vector3(-.10,.70,.55)}],
		[.80, {"hips": Vector3(0,.74,.06), "hips_turn": Vector3(6,0,0), "chest": Vector3(20,-4,0), "head": Vector3(8,0,0), "both": 0.0, "rh": Vector3(-.26,1.0,.34), "blade": Vector3(0,.80,.60), "lh": Vector3(.32,.98,.28), "elbow_r": Vector3.ZERO, "elbow_l": Vector3.ZERO, "lf": Vector3(.18,.09,.20), "rf": Vector3(-.17,.09,-.18), "rf_turn": Vector3(4,-28,0)}],
		[1.0, "guard"]]},
	# Lifts the trident upright and drives its foot into the court.
	"undertow": {"polearm": true, "length": 2.0, "contact": .44, "keys": [
		[.00, "guard"],
		[.22, {"hips": Vector3(0,.90,-.02), "hips_turn": Vector3(-4,0,0), "chest": Vector3(-16,0,0), "head": Vector3(-24,0,0), "rh": Vector3(-.22,1.66,.26), "blade": Vector3(.02,1,.04), "elbow_r": Vector3(-.8,.7,.2), "lh": Vector3(.60,1.42,.10), "open": 1.0,
			"lf": Vector3(.18,.086,.06), "rf": Vector3(-.18,.09,-.12)}],
		[.37, {"hips": Vector3(0,.91,-.03), "chest": Vector3(-20,0,0), "head": Vector3(-28,0,0), "rh": Vector3(-.22,1.72,.24), "lh": Vector3(.64,1.56,.02)}],
		[.44, {"hips": Vector3(0,.60,.06), "hips_turn": Vector3(14,0,0), "chest": Vector3(30,0,0), "head": Vector3(6,0,0), "rh": Vector3(-.18,.92,.46), "elbow_r": Vector3(-.8,.2,0), "lh": Vector3(.66,.78,.22), "lf": Vector3(.24,.086,.22), "rf": Vector3(-.22,.10,-.22), "rf_turn": Vector3(18,-24,0)}],
		[.66, {"hips": Vector3(0,.60,.06), "chest": Vector3(28,0,0), "head": Vector3(-4,0,0)}],
		[1.0, "guard"]]},
	# Singers of the drowned choir: gather it from the water, then give it away.
	"hymn": {"length": 1.5, "contact": .46, "keys": [
		[.00, "guard"],
		[.20, {"hips": Vector3(0,.84,-.04), "hips_turn": Vector3(-2,0,0), "chest": Vector3(-6,0,0), "head": Vector3(-10,0,0), "rh": Vector3(-.60,1.10,.16), "blade": Vector3(-.5,.8,.2), "lh": Vector3(.58,1.12,.18), "open": 1.0, "lf": Vector3(.14,.086,.08), "rf": Vector3(-.14,.09,-.12)}],
		[.38, {"hips": Vector3(0,.84,-.08), "chest": Vector3(-12,-34,0), "head": Vector3(-4,0,0), "rh": Vector3(-.52,1.36,-.10), "lh": Vector3(.06,1.52,.24)}],
		[.46, {"hips": Vector3(0,.78,.10), "hips_turn": Vector3(6,14,0), "chest": Vector3(16,-46,0), "head": Vector3(4,0,0), "rh": Vector3(-.50,1.02,-.12), "lh": Vector3(.12,1.34,.66), "rf": Vector3(-.15,.11,-.20), "rf_turn": Vector3(16,-20,0), "lf": Vector3(.15,.086,.26)}],
		[.62, {"lh": Vector3(.14,1.30,.64)}],
		[1.0, "guard"]]},
	# ------------------------------------------------------------- the story
	"kneel": {"length": 3.0, "loop": true, "contact": .5, "stance": KNEEL, "keys": [
		[.00, "guard"], [.50, {"chest": Vector3(33,4,0), "head": Vector3(48,6,2), "lh": Vector3(.22,.60,.36)}], [1.0, "guard"]]},
	# She breathes once in, finds her feet, and remembers what was asked of her.
	"awaken": {"length": 4.2, "contact": .74, "stance": KNEEL, "keys": [
		[.00, "guard"],
		[.16, {"chest": Vector3(30,2,0), "head": Vector3(30,4,0)}],
		[.30, {"chest": Vector3(20,0,0), "head": Vector3(-10,0,0), "lh": Vector3(.24,.62,.38)}],
		[.46, {"hips": Vector3(0,.58,-.06), "hips_turn": Vector3(16,0,0), "chest": Vector3(34,0,0), "head": Vector3(4,0,0), "lh": Vector3(.22,.70,.42), "rh": Vector3(-.26,1.12,.40), "rf": Vector3(-.17,.12,-.30), "rf_turn": Vector3(40,-14,0)}],
		[.62, {"hips": Vector3(0,.86,.0), "hips_turn": Vector3(2,0,0), "chest": Vector3(6,0,0), "head": Vector3(8,0,0), "lh": Vector3(.42,1.0,.10), "rh": Vector3(-.30,1.24,.34), "rf": Vector3(-.17,.09,-.14), "rf_turn": Vector3(4,-20,0), "lf": Vector3(.17,.086,.12)}],
		[.76, {"hips": Vector3(0,.93,-.02), "hips_turn": Vector3(-6,0,0), "chest": Vector3(-24,0,0), "head": Vector3(-34,0,0), "lh": Vector3(.70,1.34,-.10), "open": 1.0, "rh": Vector3(-.52,1.48,.16), "blade": Vector3(-.18,.97,.05)}],
		[.88, {"chest": Vector3(-22,0,0), "head": Vector3(-32,2,0)}],
		[1.0, REST]]},
	# The strength goes out of her all at once.
	"yield": {"length": 2.0, "contact": .4, "keys": [
		[.00, "guard"],
		[.14, {"hips": Vector3(0,.80,-.10), "hips_turn": Vector3(-6,0,0), "chest": Vector3(-18,14,6), "head": Vector3(-22,10,4), "rh": Vector3(-.52,1.30,.10), "blade": Vector3(-.3,.95,0), "lh": Vector3(.52,1.26,.04), "open": .8, "lf": Vector3(.18,.086,.12), "rf": Vector3(-.17,.09,-.20)}],
		[.46, {"hips": Vector3(0,.50,-.08), "hips_turn": Vector3(16,0,0), "chest": Vector3(38,2,0), "head": Vector3(34,4,0), "rh": Vector3(-.27,1.0,.40), "blade": Vector3(.03,1,.02), "lh": Vector3(.28,.66,.34), "rf": Vector3(-.17,.14,-.36), "rf_turn": Vector3(66,-10,0), "lf": Vector3(.17,.086,.24), "open": .3}],
		[.66, {"chest": Vector3(48,4,0), "head": Vector3(56,6,2)}],
		[1.0, KNEEL]]},
	# Unbound: up slowly, and a long look at hands that answer to her.
	"unbound": {"length": 5.0, "contact": .5, "stance": KNEEL, "keys": [
		[.00, "guard"],
		[.16, {"head": Vector3(20,4,0), "chest": Vector3(26,2,0)}],
		[.38, {"hips": Vector3(0,.62,-.04), "hips_turn": Vector3(16,0,0), "chest": Vector3(30,0,0), "head": Vector3(10,0,0), "rf": Vector3(-.16,.12,-.24), "rf_turn": Vector3(34,-12,0), "rh": Vector3(-.26,.94,.40)}],
		[.58, {"hips": Vector3(0,.91,-.02), "hips_turn": Vector3(0,0,0), "chest": Vector3(4,0,0), "head": Vector3(26,4,0), "rh": Vector3(-.17,1.16,.38), "lh": Vector3(.17,1.18,.38), "open": 1.0, "elbow_r": Vector3(-.2,0,0), "rf": Vector3(-.13,.09,-.06), "rf_turn": Vector3(0,-14,0), "lf": Vector3(.14,.086,.10)}],
		[.74, {"rh": Vector3(-.16,1.20,.37), "lh": Vector3(.18,1.23,.36), "head": Vector3(24,-6,0)}],
		[.90, {"head": Vector3(-8,0,0), "chest": Vector3(-6,0,0), "rh": Vector3(-.30,.90,.20), "lh": Vector3(.30,.90,.20), "open": .5}],
		[1.0, {"head": Vector3(-10,0,0), "rh": Vector3(-.29,.88,.14), "lh": Vector3(.29,.88,.14)}]]},
	# One clear breath: her face to the open water, then nothing holds her.
	"farewell": {"length": 5.0, "contact": .6, "stance": KNEEL, "keys": [
		[.00, "guard"],
		[.22, {"head": Vector3(8,0,0), "chest": Vector3(22,0,0)}],
		[.46, {"hips": Vector3(0,.50,-.06), "chest": Vector3(-6,0,0), "head": Vector3(-24,8,0), "lh": Vector3(.32,.66,.26), "rh": Vector3(-.29,.92,.38)}],
		[.70, {"chest": Vector3(-10,0,0), "head": Vector3(-28,10,0), "lh": Vector3(.50,.98,.30), "open": 1.0}],
		[1.0, {"chest": Vector3(-14,0,0), "head": Vector3(-36,6,0), "lh": Vector3(.58,1.14,.24)}]]},
}
