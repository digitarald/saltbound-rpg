extends RefCounted
## What the hero does about Nacre once the truth is out: the two elders, and the
## neighbors who could speak for Thessa. All of it can be skipped, none of it can
## be failed for good, and the morning after remembers.
##
## Flags are booleans because saves only keep those: elders_confess, elders_help
## or elders_exile, and voice_<name> for everyone who agreed to speak up.
const Nights = preload("res://content/nights.gd")
const ELDERS := ["elders_confess", "elders_help", "elders_exile"]
const HAUL := "PULL, Leandros! With your LEGS!"
const WITNESSED := ["night_net", "night_bell", "night_chain"]

## Each neighbor, what they are stuck on, and the argument that unsticks them.
## "needs" is something the hero has to have lived through to make that argument.
const VOICES := {
	"petra": {
		"body":"“Fourteen,” Petra says, to nobody. She touches each head with her eyes. “Fourteen. That's everyone. I've counted twice.”\n\nShe counts again. She doesn't look happy about how well it's going.",
		"win":["“You're one short.”","There's somebody else from Nacre out tonight."],
		"other":["“Fourteen's a good number.”","It is. That's the trouble with it."],
		"won":"One short. Gods. Nine tides I've been one short. I'll shout the count from the ridge. She'll hear her name in it.",
		"lost":"It is a good number. I just keep getting to the end and not stopping.",
		"shout":"Fifteen! Thessa! You're fifteen! I'm not going down till I've got fifteen!"},
	"thea": {
		"body":"Thea has carried the same basket up the hill twice. There's nothing in it.\n\n“Nine nights she held my boat. I keep telling people to thank her for me. I've told six people now.”",
		"win":["“Tell her yourself. She'll be right there.”","You make a terrible postal service."],
		"other":["“I'll pass it on.”","Seven people, then."],
		"won":"From here? She'd hear me? ...I've got quite a loud voice, actually. I sell fish.",
		"lost":"Thank you. That's what I'd say. If I said it.",
		"shout":"Thessa! It's Thea! The blue boat! THANK YOU! I should have said! THANK YOU!"},
	"yanni": {
		"body":"Yanni is practicing. “Thessa. Thessa! No. Thessa, hello, I'm...” He sees you, and pretends to be coiling a rope. There is no rope.\n\n“What if I say it and she doesn't know me?”",
		"win":["“Then she'll know somebody bothered.”","That's most of what a name is for."],
		"other":["“She's a bit busy being a monster.”","True. Unhelpful."],
		"won":"Right. Right! I'm going to be so loud. I'm going to be embarrassing.",
		"lost":"No, that's fair. I'll wait till she's less... on fire. Is she on fire? Don't tell me.",
		"shout":"THESSA! HELLO! YOU DON'T KNOW ME! YOU'RE DOING REALLY WELL!"},
	"dimos": {
		"needs":"night_net",
		"body":"“Forty years a fisherman,” says Dimos, “and I left my nets. First time.”\n\nHe won't look north. “She'd not remember. It was dark. I don't suppose I was at my best.”",
		"win":["“You told her not to tell anybody you can't swim.”","You were wearing Ione's boots at the time. Best not to explain."],
		"other":["“They're only nets.”","You have never said anything so wrong to anyone."],
		"won":"She told you that? She remembers that? Well. Then she's owed a proper apology, at volume.",
		"lost":"Only... Son, daughter, whichever you are, go and stand over there.",
		"shout":"I CAN'T SWIM, GIRL! NEVER COULD! You went back for me! Now come back for you!"},
	"orestis": {
		"needs":"night_chain",
		"body":"Orestis has a hammer across his knees. He has clearly been holding it for a while.\n\n“I made them. You know that. Everybody's been very careful not to say it.”",
		"win":["“You told them the third link would break. You tried.”","Nobody else in that court said a word."],
		"other":["“You made them. Yes.”","He knew that already."],
		"won":"I said it so quietly. I've got a hammer and an anvil's worth of voice, and I said it like a mouse. Not tonight. I'll strike the rail when it's time. She'll know the sound. It's the sound of something breaking.",
		"lost":"Yes. Thank you. Everyone else has been so kind about it.",
		"shout":"THE THIRD LINK, THESSA! PULL ON THE THIRD! IT WAS NEVER ANY GOOD! I MADE SURE!"},
	"lia": {
		"body":"Lia is wearing both mittens. It is not cold.\n\n“She went back for this one,” she says, holding up the left. “It was at the bottom. Who goes back to the bottom for a mitten?”",
		"win":["“Can I borrow it? I'll show her you've still got it.”","You solemnly swear to bring it back dry. Dry-ish."],
		"other":["“Keep them on. Stay by the fire.”","Sensible. Somebody has to be."],
		"won":"You have to give it BACK, though. Say it's from Lia. She'll know. She waved first.",
		"lost":"I'm not cold. I'm just keeping them ready.",
		"shout":"You hold up one very small red mitten. The most dangerous thing in the Aegean stops to look at it."}
}

static func elders_settled(flags: Dictionary) -> bool:
	return ELDERS.any(func(id: String) -> bool: return bool(flags.get(id, false)))

static func voices(flags: Dictionary) -> Array:
	return VOICES.keys().filter(func(who: String) -> bool: return bool(flags.get("voice_" + who, false)))

## Whether this neighbor has something to be talked round about right now.
static func open_to(who: String, flags: Dictionary) -> bool:
	if not flags.get("truth", false) or flags.get("hunt_started", false) or flags.get("boss_defeated", false): return false
	if who in ["kyra", "leandros"]: return not elders_settled(flags)
	if not VOICES.has(who) or flags.get("voice_" + who, false): return false
	return not VOICES[who].has("needs") or bool(flags.get(VOICES[who].needs, false))

static func _choice(id: String, text: String, detail := "") -> Dictionary: return {"id":id, "text":text, "detail":detail}

static func ask(who: String, flags: Dictionary) -> Dictionary:
	if who in ["kyra", "leandros"]: return elders(flags)
	var v: Dictionary = VOICES[who]
	return {"speaker":who.to_upper() + " · BY THE FIRE", "body":v.body, "choices":[
		_choice("win", v.win[0], v.win[1]), _choice("other", v.other[0], v.other[1])]}

## First: how you open. Evidence is only offered if it was really gathered.
static func elders(flags: Dictionary) -> Dictionary:
	var choices: Array = []
	if flags.get("night_low", false): choices.append(_choice("receipt", "Read them the receipt. Both names.", "PAID IN FULL. The sea kept a copy."))
	if WITNESSED.any(func(id: String) -> bool: return bool(flags.get(id, false))):
		choices.append(_choice("witness", "“I saw it. I was standing right there.”", "Tell them what the sea remembers."))
	choices.append(_choice("fear", "“What were you so afraid of?”", "Ask, and then actually listen."))
	choices.append(_choice("later", "“I'll come back when I'm less angry.”", "They will still be here. They're not going anywhere."))
	return {"speaker":"THE ELDERS · APART FROM THE FIRE",
		"body":"Everyone else is sitting close together. The elders are sitting where the light stops.\n\n“If you have come to shout,” Kyra says, “Ione was very thorough.”\n\nLeandros turns his ring round and round. “We did it for Nacre.”\n\nBehind you, thirteen people are trying hard to look like they aren't listening. One of them has stopped chewing.",
		"choices":choices}

const OPENED := {
	"receipt":"Leandros reads it with his finger, like a child. It takes him a long time to get to his own name.\n\n“We put this in the sea.”\n\n“The sea can read,” you tell him.\n\nKyra sits down on the grass, staff and all. “Paid in full,” she says. “I wrote that. I remember being so pleased with the lettering.”\n\nShe looks up. For the first time she looks like someone's grandmother. “What would you have us do?”",
	"witness":"“Nobody was there,” Leandros says. It comes out fast. It sounds worn smooth.\n\n“That was the problem,” you say.\n\nYou tell them about the cake. The boat, the blanket. How she asked what for.\n\nKyra makes a small sound. “I said I couldn't look,” she says. “I have been not looking for nine tides. It is very tiring.” Then, to you: “What would you have us do?”",
	"fear":"Nobody has asked them that. You can tell, because there's no answer ready.\n\n“The tenth tide,” Kyra says at last. “And the one after. She was going to leave, and she was right to, and we had built every house in Nacre lower than the sea.”\n\n“We could have moved the houses,” Leandros says.\n\n“We could have moved the houses,” says Kyra, and puts her hand over her eyes. “What would you have us do?”"}

## Second: what you ask of them. Not everything can be asked on any grounds.
static func demand(opening: String, flags: Dictionary) -> Dictionary:
	var choices: Array = []
	if opening != "fear": choices.append(_choice("elders_confess", "“Stand up and say it. To everyone. Out loud.”", "A lie was half of what held her. Take that half away."))
	if opening != "witness" or flags.get("night_chain", false): choices.append(_choice("elders_help", "“You put her there. Come and help get her out.”", "Two old pairs of hands on the anchor."))
	choices.append(_choice("elders_exile", "“Take a boat. Don't be here when she wakes.”", "She shouldn't have to see you first thing."))
	choices.append(_choice("later", "“I haven't decided.”", "Leave them to wonder."))
	return {"speaker":"THE ELDERS · APART FROM THE FIRE", "body":OPENED[opening], "choices":choices}

const ANSWERED := {
	"elders_confess":["Kyra","“People of Nacre.” Her voice cracks, and she starts again, louder. “We have something to tell you, and none of it is prudent.”","The lie is out\nHalf of what held Thessa was people not saying so. She'll be weaker bound."],
	"elders_help":["Leandros","“My back's no good,” says Leandros, getting up. “Hers is worse. Show us which end to pull.”","Two on the anchor\nWhen her chains start to go, the elders will haul on the last one."],
	"elders_exile":["Kyra","Kyra nods. She unpins the council brooch, and leaves it on the grass with their supplies. “She liked honey cake,” she says. “If it comes up.”","They left their packs\nTwo extra ambrosia, and more room by the fire."]}

## Who stands where on the morning after, when it differs from content/villagers.gd.
static func recast(act: String, flags: Dictionary) -> Dictionary:
	var plans := {}
	if not act in ["leaving", "hunt", "spared", "severed"]: return plans
	if flags.get("elders_exile", false):
		return {"kyra":{}, "leandros":{}}
	if act == "leaving" and flags.get("elders_confess", false):
		plans.kyra = {"at":Vector2(-13.2,-28.2),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"staff_idle","lines":["I told them all of it. Nobody threw anything. I rather wish they had."]}
		plans.leandros = {"at":Vector2(-14.0,-29.2),"face":Vector2(-11.2,-30.9),"near":"refuge","do":"listen","lines":["Eleni asked me if I sleep. I said yes. That was the worst bit."]}
	elif act == "leaving" and flags.get("elders_help", false):
		plans.kyra = {"at":Vector2(-7.4,-31.6),"face":Vector2(0,-45),"near":"west_rise","do":"staff_idle","lines":["I am limbering up. Do not laugh. I am a hundred and four."]}
		plans.leandros = {"at":Vector2(-7.0,-29.6),"face":Vector2(0,-45),"near":"west_rise","do":"idle","lines":["We tied it. We know the knot. Don't look so surprised, somebody had to tie it."]}
	elif act == "spared" and flags.get("elders_confess", false):
		plans.kyra = {"at":Vector2(-.6,10.2),"face":Vector2(-3,12),"near":"square","do":"staff_idle","lines":["I say it every morning now, at the bell. What we did. Stavros has asked if I could do it a little later."]}
		plans.leandros = {"at":Vector2(-.2,11.4),"face":Vector2(-3,12),"near":"square","do":"tend","lines":["The bell has its tongue back. I had it in a drawer. I had it in a drawer."]}
	elif act == "spared" and flags.get("elders_help", false):
		plans.kyra = {"at":Vector2(-4.9,10.2),"face":Vector2(-3.9,11.0),"near":"market_lane","do":"staff_idle","lines":["She asked me to hold this plank. That was an hour ago. I am still holding it. I shall hold it as long as she likes."]}
		plans.leandros = {"at":Vector2(-2.0,10.0),"face":Vector2(-3,12),"near":"square","do":"tend","lines":["She shouted at us for a good ten minutes. Then she asked if we'd eaten. I don't know what to do with that."]}
	return plans

## Extra first lines for people whom the hero talked round.
static func recalls(act: String, flags: Dictionary) -> Dictionary:
	var said := {}
	if act == "spared":
		var hers: Array = []
		if flags.get("voice_thea", false): hers.append("Somebody called Thea thanked me so loudly I nearly dropped a wave on her.")
		if flags.get("voice_lia", false):
			hers.append("I've been given a mitten. On loan. There are terms.")
			said.lia = ["She gave it back! It's a bit salty. I'm never washing it."]
		if flags.get("voice_yanni", false): said.yanni = ["She said \"Hello, Yanni.\" Just like that. I had to go and stand behind the boat for a bit."]
		if flags.get("voice_petra", false): said.petra = ["Fifteen. I've counted twice. I'm going to count again, because I like how it ends."]
		if flags.get("voice_dimos", false): said.dimos = ["She's offered to teach me to swim. At my age. I start Tuesday."]
		if flags.get("voice_orestis", false): said.orestis = ["Third link. It went like I said it would. First time I've been glad of bad work."]
		if flags.get("elders_exile", false): hers.append("I asked where the elders went. Nobody quite met my eye. I think I'd have liked to say something to them. I'd worked on it.")
		if flags.get("night_low", false): hers.append("You found the receipt? I'm having it framed. No. I'm having it for a doorstep.")
		if hers.size() > 0: said.thessa = hers
	elif act == "severed":
		if flags.get("voice_thea", false): said.thea = ["I said thank you. She heard me. I've got that. I keep checking I've still got that."]
		if flags.get("voice_petra", false): said.petra = ["Fourteen. I keep getting to fourteen."]
		if flags.get("voice_lia", false): said.lia = ["You said you'd bring it back, and you did. I wanted her to have it."]
	elif act == "leaving":
		for who: String in voices(flags): said[who] = [VOICES[who].won]
	return said

## What became of everyone. Empty if the hero left the village to itself.
static func epilogue(spared: bool, flags: Dictionary) -> String:
	var parts: Array[String] = []
	if flags.get("elders_confess", false):
		parts.append("Kyra and Leandros told it themselves, out loud, at the bell. They tell it every morning. The Styx took their luck at sea, as it does; the village, to its own surprise, let them keep their chairs." if spared else "Kyra and Leandros told it themselves, at the bell, with nobody left to forgive them. They tell it every morning anyway.")
	elif flags.get("elders_help", false):
		parts.append("Two people who had not lifted anything in twenty years lifted an anchor. Kyra's back will never be right again. She mentions it constantly, and with enormous pride." if spared else "Two old people hauled on a chain until their hands bled. It was the right chain. It was nine tides late.")
	elif flags.get("elders_exile", false):
		parts.append("The elders were gone by dawn. Their boat was found on Crete, neatly tied up. The oath will find them. Oaths are good with addresses.")
	else: parts.append("Nobody asked the elders to answer for it. They noticed. They are still waiting for somebody to ask." )
	var who := voices(flags)
	if who.size() >= 5: parts.append("Nearly the whole village shouted itself hoarse on a hill for someone it had been told to forget. For three days nobody in Nacre could speak above a croak. It was the best three days Ione ever had." if spared else "Nearly the whole village stood on a hill and shouted her name. She went out to the sound of it. That is not nothing. It is not enough, either.")
	elif who.size() >= 2: parts.append("A few of them came to the ridge and shouted. It turns out a few is plenty." if spared else "A few of them called to her from the ridge. She heard them. You saw her hear them.")
	elif who.size() == 1: parts.append("%s was the only one who came to the ridge. %s has not stopped bringing it up." % [str(who[0]).capitalize(), str(who[0]).capitalize()] if spared else "%s called to her, alone, from the ridge. It was one more voice than last time." % str(who[0]).capitalize())
	else: parts.append("Nobody called to her from the ridge. Nobody had thought to ask them." if spared else "Nobody called to her from the ridge. Several of them have since said they would have, if anyone had asked.")
	if flags.get("voice_dimos", false) and spared: parts.append("Dimos starts swimming lessons on Tuesday. The whole harbor is coming to watch. He has not been told.")
	if flags.get("voice_lia", false): parts.append("One red mitten, lightly salted, was returned to its owner with thanks." if spared else "You returned one red mitten to its owner. It was the hardest thing you carried down that hill.")
	if flags.get("night_low", false): parts.append("The Stygian receipt is a doorstep now. It holds the door open. Thessa says that's the joke." if spared else "The Stygian receipt stands by the memorial. OWED TO HER: THE DOOR. Somebody leaves a cake beside it every ninth night.")
	return "\n\n".join(parts)
