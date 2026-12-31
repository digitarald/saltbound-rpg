extends RefCounted
## The mix is authored in dB at full slider travel. For point sounds the
## remaining columns are priority (0–3) and maximum pitch variation.
const ROOT := "res://assets/sound/"
const MUSIC := ["beacon", "undertow", "oath", "after", "depart", "lament", "breakwater", "promise", "bonds"]
const MEMORIES := {"net":"breakwater", "bell":"promise", "chain":"bonds"}
const SUSTAINED := ["wall", "link_drag", "link_hold"]
const BEDS := {"harbor": -11.0, "surf": -12.0, "grove": -12.5, "temple": -9.0, "wind": -12.0}
# Independent spatial loops. Source, trim, radius of full gain, pitch.
const LOOPS := {
	"wall": ["wall", -8.0, 23.0, 1.0],
	"link_drag": ["link_drag", -11.0, 8.0, 1.0],
	"link_hold": ["link_hold", -7.5, 8.0, 1.0],
	"fire": ["fire", -1.0, 5.5, 1.0],
	"crest": ["crest", -5.5, 6.5, 1.0],
	"bolt": ["bolt", -8.0, 5.5, 1.0],
	"bolt_return": ["bolt", -6.0, 6.0, 1.43],
	"hum": ["hum", -10.0, 9.0, 1.0],
}
const WARNINGS := ["guardian_strain", "guardian_wave", "guardian_windup", "guardian_backhand",
	"wraith_windup", "wraith_backhand", "cantor_windup", "lancer_windup",
	"lancer_backhand", "guardian_geyser", "spout_warn"]
const VILLAGE := ["village_step","sweep","mend","haul","mallet","staff","basket","jar","crate","lantern","gasp"]
const SET_PIECES := ["hull","snap","tighten","release","sever","dissolve_thessa","flood","reef","thunder"]
# Large events should reach a distant camera across the harbor or the court.
const RANGE := {"flood":28.0, "reef":28.0, "thunder":28.0, "drain":22.0, "refill":24.0,
	"mist":10.0, "burn":10.0, "drag":10.0,
	"ridge":19.0, "surge":21.0, "surge_warn":21.0, "court_fill":14.0, "court_drain":14.0,
	"bell_full":15.0, "link_lock":10.0, "marble":12.0, "clapper":12.0}
const CUES := {
	"guardian_geyser": ["guardian_geyser", -4.0, 3, .02],
	"spout_warn": ["spout_warn", -4.0, 3, .02],
	"spout_burst": ["spout_burst", -6.0, 3, .065],
	"lancer_backhand": ["lancer_backhand", -5.0, 2, .04],
	"shield": ["shield", -5.0, 2, .06],
	"ambush": ["ambush", -5.0, 2, .06],
	"mend_song": ["mend_song", -8.0, 2, .02],
	"court_fill": ["court_fill", -5.0, 3, .0],
	"court_drain": ["court_drain", -10.0, 2, .0],
	"ridge": ["ridge", -9.5, 2, .12],
	"surge_warn": ["surge_warn", -3.0, 3, .0],
	"surge": ["surge", -6.0, 3, .05],
	"net_cut": ["net_cut", -4.0, 3, .0],
	"bell_full": ["bell_full", -6.0, 3, .008],
	"clapper": ["clapper", -4.0, 3, .0],
	"link_lock": ["link_lock", -4.0, 3, .055],
	"marble": ["marble", -11.0, 2, .0],
	"drain": ["drain", -5.0, 3, .0],
	"mooring": ["mooring", -5.0, 2, .045],
	"drag": ["drag", -7.0, 2, .0],
	"burn": ["burn", -7.0, 2, .0],
	"mist": ["mist", -7.0, 2, .0],
	"refill": ["refill", -4.0, 3, .0],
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
	"guardian_wave": ["guardian_wave", -3.5, 3, .01],
	"guardian_backhand": ["guardian_backhand", -4.5, 3, .014],
	"guardian_step": ["guardian_step", -9.0, 1, .06],
	"enemy_step": ["", -16.0, 0, .08],
	"wraith_backhand": ["wraith_backhand", -6.0, 2, .015],
	"lancer_windup": ["lancer_windup", -6.0, 2, .02],
	"lancer_strike": ["lancer_strike", -7.0, 2, .055],
	"cantor_windup": ["cantor_windup", -8.0, 2, .02],
	"cantor_strike": ["cantor_strike", -9.0, 2, .045],
	"bolt_break": ["bolt_break", -7.0, 2, .04],
	"bolt_reflect": ["bolt_reflect", -8.0, 3, .035],
	"parry_attempt": ["parry_attempt", -11.0, 1, .04],
	"parry": ["parry", -2.5, 3, .01],
	"perfect": ["perfect", -5.0, 3, .025],
	"riposte": ["riposte", -3.0, 3, .04],
	"hull": ["hull", -9.0, 1, .0],
	"tighten": ["tighten", -6.0, 3, .0],
	"snap": ["snap", -6.5, 3, .085],
	"release": ["release", -2.5, 3, .0],
	"sever": ["sever", -2.5, 3, .0],
	"dissolve_thessa": ["dissolve_thessa", -3.0, 3, .0],
	"flood": ["flood", -6.5, 3, .0],
	"reef": ["reef", -4.0, 3, .0],
	"thunder": ["thunder", -11.0, 1, .07],
	"village_step": ["", -15.0, 0, .055],
	"sweep": ["sweep", -13.0, 0, .07],
	"mend": ["mend", -13.0, 0, .06],
	"haul": ["haul", -15.0, 0, .04],
	"mallet": ["mallet", -12.0, 0, .06],
	"staff": ["staff", -14.0, 0, .05],
	"basket": ["basket", -14.0, 0, .08],
	"jar": ["jar", -16.0, 0, .05],
	"crate": ["crate", -15.0, 0, .06],
	"lantern": ["lantern", -17.0, 0, .04],
	"gasp": ["gasp", -13.0, 0, .06],
}
const VARIANTS := {"stone":4, "wood":4, "water":4, "grass":4, "sand":4, "cloth":2, "hurt":3, "cut":3, "bronze":3,
	"mallet":3, "thunder":2, "guardian_step":2, "gasp":2}
# World radius, minimum and maximum time between calls, trim.
const SPOTS := {
	"fountain": [12.0, 4.3, 6.1, -11.5],
	"rigging": [23.0, 8.0, 16.0, -14.0],
	"gull": [32.0, 13.0, 30.0, -19.0],
	"chains": [24.0, 11.0, 22.0, -14.0],
}
const ACCENTS := {
	"rescued": ["rescued", -6.0, 1.0],
	"name_answer": ["name_answer", -8.0, 1.0],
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
	"win": ["signal", -9.0, 1.0],
	"phase": ["phase", -6.5, 1.0],
	"lock_on": ["lock_on", -13.0, 1.0],
	"lock_off": ["lock_off", -17.0, 1.0],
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
