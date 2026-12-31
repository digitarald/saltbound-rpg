extends RefCounted
## The people of Nacre: how they look, where they are and what they say. Meshes
## come from tools/forge/cast.py; what makes them move is scripts/nacre/villagers.gd.
const PEOPLE := {
	"dimos": {"body":0,"tone":"#a9724f","hair":"#a9a49a","a":"#6b7a80","b":"#4a4238","age":1.0,"scale":.98},
	"petra": {"body":1,"tone":"#8f5c42","hair":"#2a2322","a":"#7d4a35","b":"#36545c","age":.4,"scale":1.0},
	"markos": {"body":0,"tone":"#5f3d2c","hair":"#1c1716","a":"#a08a62","b":"#8a3f2c","age":.1,"scale":1.03},
	"yanni": {"body":0,"tone":"#b98360","hair":"#4a3122","a":"#4c6a6e","b":"#5a4b3a","age":.0,"scale":.97},
	"irini": {"body":1,"tone":"#b07d5e","hair":"#583a28","a":"#8c5a4a","b":"#c08a3a","age":.6,"scale":.96},
	"thea": {"body":1,"tone":"#94634a","hair":"#2a2322","a":"#3f5d72","b":"#b5763a","age":.2,"scale":1.0},
	"stavros": {"body":0,"tone":"#b98665","hair":"#8d8478","a":"#8a7a5c","b":"#4a5a4a","age":.9,"scale":.95},
	"daphne": {"body":1,"tone":"#c69474","hair":"#7a4427","a":"#b8893f","b":"#6a3f3a","age":.0,"scale":.98},
	"nikos": {"body":0,"tone":"#8a5b44","hair":"#33241d","a":"#5b4f6a","b":"#3a3f48","age":.2,"scale":1.0},
	"kyra": {"body":1,"tone":"#a06e52","hair":"#c9c8c4","a":"#574a5c","b":"#8f8a80","age":1.0,"scale":.93},
	"leandros": {"body":0,"tone":"#b07d5e","hair":"#d2d0ca","a":"#c0b28f","b":"#3f5a68","age":1.0,"scale":.98},
	"orestis": {"body":0,"tone":"#7d4f39","hair":"#5a5550","a":"#5c5248","b":"#3d3834","age":.8,"scale":1.02},
	"lia": {"body":1,"tone":"#b9815f","hair":"#3a2720","a":"#5f8290","b":"#b3322b","age":.0,"scale":.66},
	"thessa": {"body":1,"tone":"#9a6a4e","hair":"#241b1c","a":"#2f7d88","b":"#d9692a","iris":"#3fa08e","age":.05,"scale":1.02},
	"eleni": {"body":1,"tone":"#6a4532","hair":"#1c1716","a":"#6f7f58","b":"#a56a44","age":.3,"scale":1.0},
}

## Footpaths, as x and z. People walk, flee and leave along these and nowhere
## else, so a new path has to stay clear of walls: tests/villagers_test.gd checks.
const NODES := {
	"pier_end": Vector2(-1.3,27.4), "pier_foot": Vector2(-1.2,21.6), "quay_west": Vector2(-3.9,23.2), "nets": Vector2(-6.6,23.4),
	"quay": Vector2(.4,19.6), "quay_east": Vector2(3.4,20.0), "south": Vector2(.9,16.0), "square": Vector2(.9,12.0), "lane": Vector2(-1.0,7.6),
	"arch": Vector2(-.9,4.0), "north": Vector2(-.9,.6), "field": Vector2(.9,-8.6), "steps": Vector2(-.6,-15.0), "stairhead": Vector2(-2.0,-21.4), "fork": Vector2(-3.6,-26.4),
	"stone": Vector2(.6,-31.0), "gate": Vector2(.3,-34.6), "court": Vector2(0,-39.8),
	"west_rise": Vector2(-9.6,-28.2), "refuge": Vector2(-11.6,-28.6),
	"market_lane": Vector2(-5.6,7.6), "market_corner": Vector2(-8.4,10.9), "market": Vector2(-11.0,11.9), "market_end": Vector2(-14.0,11.5), "west_door": Vector2(-15.3,9.9),
	"baker": Vector2(4.6,19.2), "baker_door": Vector2(7.2,19.0),
	"well_lane": Vector2(4.0,5.4), "well": Vector2(8.5,4.6), "chapel_lane": Vector2(11.2,8.6), "chapel_gap": Vector2(13.5,10.1), "chapel": Vector2(14.1,12.9)
}
const LINKS := [
	["pier_end","pier_foot"],["pier_foot","quay_west"],["quay_west","nets"],["pier_foot","quay"],["quay","quay_east"],["quay","south"],["south","square"],["square","lane"],["lane","arch"],["arch","north"],
	["north","field"],["field","steps"],["steps","stairhead"],["stairhead","fork"],["fork","stone"],["stone","gate"],["gate","court"],["fork","west_rise"],["west_rise","refuge"],
	["lane","market_lane"],["market_lane","market_corner"],["market_corner","market"],["market","market_end"],["market_end","west_door"],["quay_east","baker"],["baker","baker_door"],
	["lane","well_lane"],["well_lane","well"],["well","chapel_lane"],["chapel_lane","chapel_gap"],["chapel_gap","chapel"]
]
## Doorways people run to when something with teeth comes down the lane.
const COVER := ["baker_door", "market", "west_door", "chapel", "nets"]

## What everyone does in each chapter. `at` and `face` are x and z; `near` is the
## footpath that leads there; `round` lists stops with the seconds spent at each.
const ACTS := {
	"evening": {
		"dimos": {"at":Vector2(-7.9,23.6),"face":Vector2(-3,19),"near":"nets","do":"mend","lines":[
			"Forty years of nets, and I've never had one come back cut clean. Till this spring.",
			"The old net's still out west, past the arch. I won't have it in the boat."]},
		"petra": {"at":Vector2(-2.9,23.7),"face":Vector2(-6.4,31),"near":"quay_west","do":"haul","lines":[
			"Mind the wet boards. The sea's been politer than usual, and I don't trust it.",
			"We used to come in with a song. Ask Ione how it goes. Not where the elders can hear."]},
		"markos": {"walk":"crate_walk","pace":1.15,"round":[
			{"at":Vector2(-1.2,27.7),"face":Vector2(-1.0,29.3),"near":"pier_end","do":"crate_idle","rest":4.0},
			{"at":Vector2(-4.1,23.0),"face":Vector2(-5.2,21.6),"near":"quay_west","do":"crate_idle","rest":5.0}],"lines":[
			"Last of the figs before the boats stop. If the boats stop.",
			"You're the one with the sword? Good. Stand anywhere but in front of me."]},
		"yanni": {"at":Vector2(1.98,23.9),"face":Vector2(9,24),"near":"pier_foot","do":"dangle","lines":[
			"I'm supposed to be coiling rope. I'm watching for her. For it. For it, I mean.",
			"It never hurts anybody down here. Have you noticed that? Nobody wants to talk about that."]},
		"lia": {"at":Vector2(1.75,27.3),"face":Vector2(9,33),"near":"pier_end","do":"idle","greet":"wave","lines":[
			"I'm waving to the lady in the water. She waved first.",
			"I dropped a mitten and she went back for it. Grown-ups never go back for the mitten."]},
		"irini": {"at":Vector2(-11.95,8.25),"face":Vector2(-11.4,10.4),"near":"west_door","do":"tend","lines":[
			"Figs, cheese, honest bread. Heroes pay double. I'm joking. Mostly.",
			"The last hero through here fought a crab. We don't mention it. The crab still lives here.",
			"My sister's girl says the creature hums. I told her not to say it so loud."]},
		"eleni": {"at":Vector2(-12.7,11.0),"face":Vector2(-12.0,8.3),"near":"market","do":"talk","lines":[
			"The elders say one more night and it's over. They said that last week.",
			"If you go north, there's a stone with a name scratched off it. Somebody worked hard at that."]},
		"thea": {"walk":"basket_walk","pace":1.2,"round":[
			{"at":Vector2(-10.6,11.3),"face":Vector2(-11.6,8.6),"near":"market_corner","do":"basket_idle","rest":13.0},
			{"at":Vector2(6.7,19.4),"face":Vector2(8.3,18.4),"near":"baker_door","do":"basket_idle","rest":9.0},
			{"at":Vector2(8.6,2.0),"face":Vector2(10,3),"near":"well","do":"basket_idle","rest":7.0}],"lines":[
			"Everyone's buying for ten days and saying it's for two.",
			"My boat hung off that lighthouse ring for nine nights. Something held the water up. I never said thank you."]},
		"stavros": {"at":Vector2(8.2,18.7),"face":Vector2(12,19.4),"near":"baker_door","do":"sweep","lines":[
			"Salt on the step again. I swept it at noon.",
			"Sisyphus had a rock. I have a step. I like to think we'd get on.",
			"Nine tides ago there were fish in my oven. In it. And the walls still standing. Explain that."]},
		"daphne": {"walk":"jar_walk","pace":1.1,"round":[
			{"at":Vector2(8.65,3.5),"face":Vector2(10,3),"near":"well","do":"jar_idle","rest":9.0},
			{"at":Vector2(-9.4,10.3),"face":Vector2(-10.6,9.2),"near":"market_corner","do":"jar_idle","rest":7.0}],"lines":[
			"The well's gone sweet again. It only does that when it's about to rain. Or when she's near.",
			"Can't stop. If I put it down I'll never get it back up.",
			"Rainbow in the fountain takes gold drachmas now. Used to take copper. The gods have shareholders."]},
		"nikos": {"walk":"lantern_walk","pace":1.05,"light":true,"round":[
			{"at":Vector2(2.7,16.9),"face":Vector2(3.6,17.5),"near":"south","do":"lantern_idle","rest":10.0},
			{"at":Vector2(-2.7,9.0),"face":Vector2(-3.7,9.6),"near":"lane","do":"lantern_idle","rest":10.0},
			{"at":Vector2(11.7,10.0),"face":Vector2(16,8.6),"near":"chapel_lane","do":"lantern_idle","rest":8.0}],"lines":[
			"Lamps up before dark. Not that it helps. It doesn't mind the light.",
			"If you hear humming on the north road, that's not me.",
			"I asked the lighthouse to do the whole island. It said it had one job."]},
		"kyra": {"at":Vector2(14.9,12.7),"face":Vector2(13.6,14.3),"near":"chapel","do":"staff_idle","lines":[
			"So. The camp has sent us somebody young.",
			"I expected someone taller. One always does.",
			"Kill the creature. That is all you were asked to do."]},
		"leandros": {"at":Vector2(13.7,14.5),"face":Vector2(14.9,12.7),"near":"chapel","do":"talk","lines":[
			"The council speaks with one voice on this. It is a dangerous animal.",
			"A name? What name? There was never any name."]},
		"orestis": {"at":Vector2(-15.9,10.6),"face":Vector2(-13.4,13.6),"near":"west_door","do":"brood","lines":[
			"That's a proper blade. Celestial bronze. I used to work it. I don't now.",
			"Good chain never breaks. People say that like it's a kindness."]}
	},
	# Ione tells everyone; the lower village empties up the north road.
	"leaving": {
		"dimos": {"at":Vector2(-12.7,-29.8),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"brood","lines":["Forty years, and I left the nets. She can have them. She's owed worse."]},
		"petra": {"at":Vector2(-8.6,-26.5),"face":Vector2(-2,-24),"near":"west_rise","do":"lookout","lines":["I counted everyone twice. I'll count them again at midnight."]},
		"markos": {"walk":"crate_walk","pace":1.25,"round":[
			{"at":Vector2(-10.1,-28.0),"face":Vector2(-11.2,-30.9),"near":"west_rise","do":"crate_idle","rest":5.0},
			{"at":Vector2(-3.4,-22.6),"face":Vector2(-2,-20),"near":"stairhead","do":"crate_idle","rest":6.0}],"lines":["Figs for sixty. Bread for forty. We'll manage."]},
		"yanni": {"at":Vector2(-8.8,-31.5),"face":Vector2(0,-45),"near":"refuge","do":"point","lines":["Her name is Thessa. I'm allowed to say that now. Thessa."]},
		"lia": {"at":Vector2(-10.1,-32.0),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"idle","greet":"wave","lines":["Tell her I've still got both of them."]},
		"irini": {"at":Vector2(-13.1,-31.1),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"tend","lines":["Nobody pays tonight. Eat something before you go in there."]},
		"eleni": {"at":Vector2(-9.6,-29.8),"face":Vector2(-11.2,-30.9),"near":"west_rise","do":"pack_idle","lines":["I knew. We all knew a little. That's how it was done."]},
		"thea": {"at":Vector2(-11.5,-32.5),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"basket_idle","lines":["Nine nights she held my boat. If you see her before we do, say Thea said thank you."]},
		"stavros": {"at":Vector2(-12.8,-32.3),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"listen","lines":["The step will be a mess. Let it. I'll sweep the whole sea off it if I have to."]},
		"daphne": {"at":Vector2(-10.7,-29.2),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"jar_idle","lines":["There's water here. Drink. It's from the Moonwell, it tastes like coins."]},
		"nikos": {"at":Vector2(-4.4,-25.4),"face":Vector2(-2,-20.5),"near":"fork","do":"lantern_idle","light":true,"lines":["This way up. Keep left at the well. No, your left."]},
		"kyra": {"at":Vector2(-15.0,-26.8),"face":Vector2(-20,-20),"near":"refuge","do":"staff_idle","lines":["We were frightened. I have been calling it prudence for a very long time."]},
		"leandros": {"at":Vector2(-15.3,-30.4),"face":Vector2(-21,-24),"near":"refuge","do":"grieve","lines":["We swore on the Styx. The river does not take excuses."]},
		"orestis": {"at":Vector2(-7.8,-30.4),"face":Vector2(0,-45),"near":"west_rise","do":"grieve","lines":["Four links in each. Strike the third, where I quenched it too fast. I knew. I left it.","Break them. Please."]}
	},
	# The storm is up and nobody pretends to be busy.
	"hunt": {
		"dimos": {"do":"cower"}, "petra": {"do":"lookout"}, "markos": {"at":Vector2(-10.1,-28.0),"face":Vector2(0,-45),"near":"west_rise","do":"listen","lines":["Go. We've got each other up here."]},
		"yanni": {"do":"lookout"}, "lia": {"do":"cower"}, "irini": {"at":Vector2(-9.4,-32.6),"face":Vector2(-10.1,-32.0),"near":"refuge","do":"listen","lines":["I've got the little one. Go."]},
		"eleni": {"do":"cower"}, "thea": {"do":"grieve"}, "stavros": {"do":"cower"}, "daphne": {"do":"grieve"},
		"nikos": {"at":Vector2(-8.9,-28.7),"face":Vector2(0,-45),"near":"west_rise","do":"lantern_idle","light":true,"lines":["The lamp stays lit. That much I can do."]},
		"kyra": {"do":"staff_idle"}, "leandros": {"do":"grieve"}, "orestis": {"do":"grieve"}
	},
	# The tenth morning, ankle-deep: the harbor is hers and they build her a boat.
	"spared": {
		"thessa": {"at":Vector2(-3.9,11.0),"face":Vector2(-2.6,12.6),"near":"square","do":"idle","greet":"wave","lines":THESSA_FREE},
		"markos": {"at":Vector2(-1.7,11.7),"face":Vector2(-3.1,11.9),"near":"square","do":"tend","lines":["Cedar for the keel. She said she's never had one of her own."]},
		"petra": {"at":Vector2(-3.4,14.1),"face":Vector2(-3.2,12.4),"near":"square","do":"tend","lines":["Hold that plank. No, like you mean it. This one's for Thessa."]},
		"orestis": {"at":Vector2(-5.1,13.3),"face":Vector2(-3.7,12.4),"near":"square","do":"tend","lines":["Nails. Only nails. I'll never draw another chain.","She looked at my hands and asked if they hurt. That's all she asked."]},
		"yanni": {"at":Vector2(-2.0,14.3),"face":Vector2(-2.6,12.6),"near":"square","do":"point","lines":["The bow goes that way! I've been waiting my whole life to be right about something."]},
		"lia": {"at":Vector2(.4,14.6),"face":Vector2(3,30),"near":"square","do":"wave","lines":["She waved first. She always waves first."]},
		"eleni": {"at":Vector2(1.3,14.0),"face":Vector2(.4,14.8),"near":"square","do":"idle","lines":["The house can dry. Look at her face."]},
		"dimos": {"at":Vector2(-7.4,20.4),"face":Vector2(-2,17),"near":"nets","do":"mend","lines":["Net for a daughter of Poseidon. What does she even catch? Anything she likes."]},
		"thea": {"walk":"basket_walk","pace":.95,"round":[
			{"at":Vector2(-6.0,9.0),"face":Vector2(-5,10.7),"near":"market_lane","do":"basket_idle","rest":9.0},
			{"at":Vector2(-.4,12.9),"face":Vector2(-3,12.6),"near":"square","do":"basket_idle","rest":10.0}],"lines":["I said it to her face. Thank you. She laughed. It rained a bit."]},
		"daphne": {"walk":"jar_walk","pace":.9,"round":[
			{"at":Vector2(3.0,8.6),"face":Vector2(0,10),"near":"well_lane","do":"jar_idle","rest":8.0},
			{"at":Vector2(-1.8,8.6),"face":Vector2(-3,11),"near":"lane","do":"jar_idle","rest":8.0}],"lines":["Carrying water through water. My mother would weep."]},
		"stavros": {"at":Vector2(6.6,19.2),"face":Vector2(3,19.4),"near":"baker_door","do":"sweep","lines":["Don't say it. A man can sweep the sea if he wants to."]},
		"irini": {"at":Vector2(-8.6,12.2),"face":Vector2(-4,13),"near":"market_corner","do":"tend","lines":["Stall's gone to Crete, I think. Have an apple, it floated back."]},
		"nikos": {"at":Vector2(-3.3,8.6),"face":Vector2(-3.7,9.6),"near":"lane","do":"lookout","lines":["No lamps this morning. Look at it. Who'd want one?"]},
		"kyra": {"at":Vector2(-2.6,5.6),"face":Vector2(-3,12),"near":"lane","do":"staff_idle","lines":["The river came for my oath in the night. I am told I will not sail again. It is less than I earned."]},
		"leandros": {"at":Vector2(.8,5.7),"face":Vector2(-1,12),"near":"lane","do":"grieve","lines":["I carved her name back into the stone. My letters are not what they were."]}
	},
	# The other morning: a reef where she stood, and nobody's voice above a murmur.
	"severed": {
		"petra": {"at":Vector2(-1.6,28.0),"face":Vector2(14,40),"near":"pier_end","do":"lookout","lines":["It'll hold for a generation. That's what everyone keeps saying."]},
		"yanni": {"at":Vector2(1.98,25.6),"face":Vector2(9,25.6),"near":"pier_end","do":"dangle","lines":["There's coral growing in the shape of a hand. I'm not going to tell anyone where."]},
		"lia": {"at":Vector2(1.6,27.7),"face":Vector2(16,38),"near":"pier_end","do":"wave","lines":["She isn't waving back."]},
		"eleni": {"at":Vector2(.7,27.2),"face":Vector2(1.6,27.7),"near":"pier_end","do":"grieve","lines":["What do I tell her? She keeps asking when the lady's coming."]},
		"dimos": {"at":Vector2(-.6,26.2),"face":Vector2(12,40),"near":"pier_end","do":"grieve","lines":["Good fishing on a reef. Gods forgive me, that was my first thought."]},
		"markos": {"at":Vector2(-1.9,22.4),"face":Vector2(8,34),"near":"pier_foot","do":"grieve","lines":["The boats can go out. Nobody's asked to."]},
		"thea": {"at":Vector2(3.0,21.6),"face":Vector2(12,34),"near":"quay_east","do":"basket_idle","lines":["I never said thank you. I had nine tides to say it."]},
		"irini": {"at":Vector2(1.2,21.0),"face":Vector2(10,34),"near":"quay","do":"listen","lines":["You did what we asked. That's the worst of it."]},
		"stavros": {"at":Vector2(7.4,19.2),"face":Vector2(12,30),"near":"baker_door","do":"grieve","lines":["The step's dry. I'd give anything for it not to be."]},
		"daphne": {"at":Vector2(-3.6,23.2),"face":Vector2(6,36),"near":"quay_west","do":"listen","lines":["The well's gone flat. It's only water now."]},
		"nikos": {"at":Vector2(1.7,16.9),"face":Vector2(4,34),"near":"south","do":"lantern_idle","light":true,"lines":["Ione won't let me put the lighthouse out. Not today."]},
		"kyra": {"at":Vector2(-3.0,18.2),"face":Vector2(4,34),"near":"quay","do":"staff_idle","lines":["It is done, then. I thought it would feel like safety."]},
		"leandros": {"at":Vector2(-4.4,17.4),"face":Vector2(2,34),"near":"quay","do":"grieve","lines":["We will put up a stone. We are very good at stones."]},
		"orestis": {"at":Vector2(-15.9,10.6),"face":Vector2(-13.4,13.6),"near":"west_door","do":"brood","lines":["I heard them break from here. All four. I know the sound."]}
	}
}
## Out of the chains, with opinions. Lines tagged by what was said on the wall.
const THESSA_FREE := [
	"They want to put a statue up. I said absolutely not. I've been one.",
	"I'm going to find pancakes. Nine nights of dreams, all pancakes. The sea has very little in the way of syrup.",
	"I'd have been fine, you know. In another hundred years or so."]
const THESSA_REMEMBERS := {
	"said_trust":"You said nobody breaks an oath on the Styx. I'm not cross. I believed it too.",
	"said_paper":"Get it in writing, you said. On something heavy. It was the only honest thing left on this island.",
	"said_stay":"You said you'd come back and check. Bit late. I'll allow it."}
const STARTLED := ["Easy! Point that somewhere else.", "Not in the lanes!", "Gods, warn a person."]

## A chapter names only what changes from the one before it.
static func entry(act: String, who: String) -> Dictionary:
	var own: Dictionary = ACTS[act].get(who, {})
	if act == "hunt" and not own.has("at"):
		if not ACTS.leaving.has(who): return {}
		var kept: Dictionary = ACTS.leaving[who].duplicate()
		kept.merge(own, true)
		kept.erase("greet")
		return kept
	return own

static func act_for(flags: Dictionary) -> String:
	if flags.has("spared"): return "spared" if flags.spared else "severed"
	if flags.get("hunt_started", false): return "hunt"
	return "leaving" if flags.get("truth", false) else "evening"
