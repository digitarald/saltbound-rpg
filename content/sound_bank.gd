extends RefCounted
## The mix is authored in dB at full slider travel. For point sounds the
## remaining columns are priority (0–3) and maximum pitch variation.
const ROOT := "res://assets/sound/"
const MUSIC := ["beacon", "undertow", "oath", "after"]
const BEDS := {"harbor": -11.0, "surf": -12.0, "grove": -12.5, "temple": -9.0}
const CUES := {
	"step": ["", -11.0, 0, .05],
	"cloth": ["cloth", -19.0, 0, .07],
	"attack_1": ["arc1", -7.0, 1, .04],
	"attack_2": ["arc2", -7.0, 1, .04],
	"attack_3": ["arc3", -5.0, 1, .035],
	"dodge": ["dodge", -8.0, 1, .055],
	"power_0": ["tide", -4.5, 2, .02],
	"power_1": ["ember", -6.5, 2, .02],
	"power_2": ["veil", -4.0, 2, .02],
	"heal": ["heal", -9.0, 2, .02],
	"hurt": ["hurt", -4.0, 2, .05],
	"death": ["fall", -3.0, 3, .0],
	"wraith_windup": ["inhale", -8.0, 2, .065],
	"wraith_strike": ["lash", -7.0, 1, .075],
	"wraith_hit": ["cut", -3.0, 2, .075],
	"wraith_death": ["dissolve", -5.0, 2, .045],
	"guardian_windup": ["growl", -7.0, 2, .035],
	"guardian_strain": ["strain", -5.0, 3, .015],
	"guardian_strike": ["roar", -6.0, 2, .055],
	"guardian_slam": ["slam", -4.0, 3, .045],
	"guardian_hit": ["bronze", -3.0, 2, .07],
	"guardian_death": ["shatter", -4.0, 3, .0],
}
const VARIANTS := {"stone":4, "wood":4, "water":4, "grass":4, "sand":4, "cloth":2, "hurt":3, "cut":3, "bronze":3}
# World radius, minimum and maximum time between calls, trim.
const SPOTS := {
	"fountain": [12.0, 4.3, 6.1, -11.5],
	"rigging": [23.0, 8.0, 16.0, -14.0],
	"gull": [32.0, 13.0, 30.0, -19.0],
	"chains": [24.0, 11.0, 22.0, -14.0],
}
const ACCENTS := {
	"ui_focus": ["bead", -25.0, 1.18],
	"ui_confirm": ["bead", -17.0, .86],
	"interact": ["turn", -16.0, 1.2],
	"journal": ["turn", -15.0, .9],
	"camp_letter": ["quill", -15.0, 1.0],
	"iris_message": ["fountain", -17.0, 1.16],
	"prophecy": ["pearl", -13.0, .78],
	"clue": ["pearl", -14.0, 1.0],
	"clue_bell": ["bell", -11.0, 1.0],
	"sight": ["sight", -11.0, 1.0],
	"oil": ["heal", -12.0, .85],
	"herb": ["cloth_0", -12.0, 1.17],
	"win": ["signal", -12.0, 1.0],
	"sever": ["chains", -11.0, .85],
	"signal": ["signal", -12.0, 1.0],
}

static func clips() -> Array[String]:
	var names: Array[String] = []
	for group: String in VARIANTS:
		for i in VARIANTS[group]:
			names.append("%s_%d" % [group, i])
	for cue: Array in CUES.values() + ACCENTS.values():
		if cue[0] and not VARIANTS.has(cue[0]) and not names.has(cue[0]):
			names.append(cue[0])
	for spot: String in SPOTS:
		if not names.has(spot): names.append(spot)
	return names
