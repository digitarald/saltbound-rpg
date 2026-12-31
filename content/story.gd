extends RefCounted
## Original fan-adventure narrative in the Percy Jackson universe.
## The playable hero and all named relationship characters are adults.
## Data-only: the director owns quest state, saves, and the effects of choices.

const TITLE: String = "SALTBOUND"
const SUBTITLE: String = "THE NINTH TIDE"
const Council = preload("res://content/council.gd")
const LowRoad = preload("res://content/low_road.gd")
const Nights = preload("res://content/nights.gd")
const PROPHECY: String = "Nine tides shall hold a borrowed shore.\nThe debtless heart shall owe no more.\nUnmask the name the bronze has chained;\nChoose what is lost, and what is gained."
const LORE_ENTRIES: Dictionary = {
	"camp_letter": "A LETTER FROM CHIRON — The field kit smells faintly of cedar and Camp Half-Blood's strawberry fields. There's a polishing cloth, a spare cord for my beads, and a letter in Chiron's careful hand. Nacre asked him for a weapon. Apparently my talent for asking inconvenient questions has made it into my permanent record. I read the last line three times. “Do come home.” I can almost see my place at the campfire.",
	"iris_message": "ONE DRACHMA, ONE FAMILIAR VOICE — A coin offered into the fountain's rainbow connects me to Mara, an old campmate now helping at the infirmary. Their first question is whether the water on my face is sea spray or another medical situation. Typical Mara: a joke with a worried question underneath. They remind me that my divine parent does not make every stranger's crisis my obligation. I can choose to help without having to manage everything alone. I promise to call again. For a moment, Nacre feels less far away.",
	"prophecy": "THE ORACLE'S FOUR LINES — Nine tides shall hold a borrowed shore. The debtless heart shall owe no more. Unmask the name the bronze has chained; choose what is lost, and what is gained. The prophecy arrived in Chiron's sealed packet. A copy stands here beside the northern path, where Ione hoped someone would finally read it. It names neither a destined killer nor a required sacrifice. A prophecy can describe a crossroads without choosing the road. The word that keeps troubling me is debtless. If someone has already kept their promise, why is the village still collecting?"
}
const IRIS_MESSAGE_AFTER_TRUTH: String = "ONE DRACHMA, ONE FAMILIAR VOICE — I tell Mara what we learned about Thessa. They are clear: the elders' bronze chains are a binding we can break, not the Styx oath itself. They tell me to ask Ione to clear the lower harbor. If Thessa stops holding back the water, the people need somewhere safe to go. Across the rainbow, my old campmate asks me to call again. We have a plan to prepare, and someone at camp is waiting to hear how it goes."
const CLUES: Array = [
	{
		"id": "clue_net",
		"title": "A net cut from the inside",
		"body": "The fishing net has been sliced cleanly. Not torn by claws: cut by celestial bronze. A scrap of red wool snags on a knot. At the edge of the pier, a little girl waves at the sea. Two red mittens."
	},
	{
		"id": "clue_bell",
		"title": "The bell without a voice",
		"body": "Someone removed the warning bell's clapper. Beneath the salt, its inscription reads: ONE LIFE FOR NINE SAFE TIDES. Below it, another hand added: BY THE STYX, WE WILL RELEASE HER. Nine tally marks end in a fresh scratch. Someone broke the second promise."
	},
	{
		"id": "clue_memorial",
		"title": "A name under the moss",
		"body": "The village memorial names Thessa, daughter of Poseidon, lost while defending Nacre. Its reverse tells another story: WE BOUND THE ONE WHO WOULD NOT LEAVE US. A woman's outline has been chiselled into the guardian's stone shadow."
	}
]
const AFFINITIES: Array = [
	{"name": "Tide", "parentage": "Poseidon", "epithet": "Child of Poseidon", "description": "Your sea-born gift sends a wave through nearby enemies. Make room to breathe."},
	{"name": "Ember", "parentage": "Apollo", "epithet": "Child of Apollo", "description": "Gather sunlight into a radiant burst. Strike hard when an opening appears."},
	{"name": "Veil", "parentage": "Hecate", "epithet": "Child of Hecate", "description": "Weave a ward through the Mist. Restore vitality and disrupt nearby enemies."}
]


static func gift(index: int) -> Dictionary:
	return AFFINITIES[clampi(index,0,AFFINITIES.size()-1)]

static func gift_label(index: int) -> String:
	var data := gift(index)
	return str(data.parentage)+" · "+str(data.name)

static func intro(profile: Dictionary) -> Dictionary:
	return dialogue("arrival", profile, {})


static func dialogue(id: String, profile: Dictionary, flags: Dictionary) -> Dictionary:
	var data := _dialogue(id, profile, flags)
	# Record a neutral address once; never send player-entered names to a service.
	var recording_profile := profile.duplicate()
	recording_profile.name = "{hero}"
	data.voice_key = str(_dialogue(id, recording_profile, flags).body).sha256_text()
	return data


static func _dialogue(id: String, profile: Dictionary, flags: Dictionary) -> Dictionary:
	var hero_name: String = str(profile.get("name", "Rowan")).strip_edges()
	if hero_name.is_empty():
		hero_name = "Rowan"
	match id:
		"arrival":
			return _line(
				"NACRE · THE NINTH EVENING",
				"Years after Camp Half-Blood, your camp beads still knock against your collar. Chiron sent a letter, a prophecy, and absolutely no ferry timetable.\n\nThe Mist hides Nacre's broken temples from mortal eyes. You see the chains.\n\nYou could turn around. You're grown now. Camp doesn't get to send you anywhere.\n\nAcross the harbor, someone blinks a lamp. Three short flashes. The old signal for a camper coming home.",
				[
					_choice("leave", "Follow the lamplight", "Find the lighthouse keeper in the harbor."),
					_choice("read_letter", "Read Chiron's letter first", "Open the field kit at your feet. Record the letter in your journal.")
				]
			)
		"keeper":
			if bool(flags.get("truth", false)):
				return _dialogue("companion", profile, flags)
			if bool(flags.get("contract", false)):
				return _line(
					"IONE · LIGHTHOUSE KEEPER",
					"You missed my uncle. He was here asking how big your sword is. I said I hadn't noticed.\n\nThe nets are west of us. The bell's east. Take the north path for the memorial. I'll keep the lamp lit.",
					[
						_choice("leave", "I'll follow the evidence", "Three places. One missing story."),
						_choice("ask_keeper", "What aren't you telling me?", "Ask about the bargain.")
					]
				)
			return _line(
				"IONE · LIGHTHOUSE KEEPER",
				"You're " + hero_name + "? I'm Ione. They, them. You saw the light? I was starting to think I'd got the signal backwards.\n\n" + _parent_reply(profile, "keeper") + "\n\nEvery night, something walks out of the tide. The elders want you to kill it.\n\nLast night I watched it carry a little girl out of the surf. It went back for her mitten.",
				[
					_choice("accept_contract", "Then let's find out what it wants", "Accept the hunt. Investigate before confronting the guardian."),
					_choice("ask_keeper", "What happened here nine tides ago?", "Ask about the village's bargain."),
					_choice("leave", "Give me a moment to look around", "Explore the harbor.")
				]
			)
		"keeper_bargain":
			return _line("IONE · AN OLD DEBT",
				"See the brass ring halfway up the tower? That's where we tied the boats. Nine tides ago. A daughter of Poseidon held the water there until it fell.\n\nWe used to sing her name every time a boat came in. Now if I so much as hum the tune, my uncle leaves the room.\n\nTry the nets, the old bell and the memorial. And if anyone asks who sent you, tell them it was me.",
				[_choice("accept_contract","I'll find what they buried","Investigate the three traces."),_choice("leave","Give me a moment","Return to the harbor.")])
		"keeper_guidance":
			return _line("IONE · FOLLOW THE EVIDENCE",
				"I could tell you what I think. Trouble is, half the people I'd be accusing are family.\n\nLook at the nets out west, the bell to the east, and the memorial up north.\n\nUse your divine sight. The things we try to forget leave the brightest traces.",
				[_choice("leave","I'll follow the traces","Q toggles divine sight; E investigates.")])
		"moonwell_unready":
			return _line("THE MOONWELL",
				"Cool water closes your wounds. Beside the basin, a bronze box holds fresh ambrosia portions. Someone has prepared for a difficult return.\n\nBeyond the arch, a woman's voice is caught beneath a creature's cry. Understand the binding before you enter.",
				[_choice("leave","Follow the remaining traces","Health and ambrosia restored."),_choice("prepare","Read the field journal","Review your evidence, then return here.")])
		"keeper_truth":
			return _line(
				"IONE · THE NAME THEY TOOK",
				"Thessa. Gods, it feels good to say it.\n\nShe promised nine safe tides. The elders swore on the Styx they'd let her go after the ninth.\n\nThose chains? My uncle forged them the night before she was due to go free. You can break the bronze. The Styx will deal with the oath.\n\nI'll get everyone uphill. If the sea comes back, it comes back." + "\n\n" + _parent_reply(profile, "truth"),
				[
					_choice("keeper_truth", "We'll give her the choice they took", "Record the truth. A different ending becomes possible."),
					_choice("take_charm", "Help me reach her", "Accept Ione's keepsake and their trust.")
				]
			)
		"echo":
			return _line(
				"A VOICE UNDER THE WATER",
				"For a moment the foam takes the shape of a woman's hand.\n\n“I remember the names of every boat. The weight of every child I carried. But my own name—”\n\nThe voice breaks. Somewhere beyond the ruined court, a chain draws tight.",
				[
					_choice("leave", "I'll remember it for you", "Return to the investigation."),
					_choice("prepare", "Study what remains of the binding", "Open your journal.")
				]
			)
		"clues_complete":
			return _line(
				"THE HUNT CHANGES",
				"A child in red mittens. A promise scratched into a bell. A name you can finally put to the face in the stone.\n\nThessa kept her promise. Nacre didn't.\n\nCelestial bronze can wound the guardian. Moonwort oil might cut through the binding. There's still one thing you need to know.\n\nWho put those chains on her? Ask Ione.",
				[
					_choice("leave", "Find Ione", "The keeper waits by the lighthouse."),
					_choice("prepare", "Prepare moonwort oil", "You need two sprigs of moonwort. Open the journal to craft.")
				]
			)
		"altar":
			return _line(
				"THE PROMISE COURT",
				"The path ends where the old temple meets the water. Bronze chains disappear into a pool as still as glass.\n\nA voice rises through the stone. “If I stop holding the sea back, who catches it?”\n\nYour celestial-bronze blade answers with a low, uncertain hum.",
				[
					_choice("begin_hunt", "Enter the court", "Face the Tidebound Guardian. Dodge the marked attacks."),
					_choice("prepare", "One last look at my preparations", "Review the evidence and brew your oil."),
					_choice("leave", "Not yet", "Return when you're ready.")
				]
			)
		"guardian":
			return _line(
				"THESSA · THE TIDEBOUND",
				"I kept them safe. I kept them safe.\n\nThe words scrape out of the creature like stones dragged over a seabed. Then, beneath them, a human voice:\n\n“Please. Don't let the chains make this choice for me.”",
				[
					_choice("begin_hunt", "Hold your ground", "Break her strength before the binding breaks her."),
					_choice("prepare", "Steady your hands", "Review your supplies.")
				]
			)
		"guardian_choice":
			var choices: Array = []
			if bool(flags.get("truth", false)):
				choices.append(_choice(
					"spare",
					"Speak her name. Unbind the last chain.",
					"Free Thessa. Ione is clearing the lower harbor; the homes cannot be saved."
				))
			choices.append(_choice(
				"sever",
				"Cut the final chain—and the life bound to it.",
				"End Thessa's life. Her remaining strength becomes a reef that shelters Nacre."
			))
			if not bool(flags.get("truth", false)):
				choices.push_front(_choice(
					"leave",
					"There must be something I've missed.",
					"Leave her resting. Return to Ione with the evidence."
				))
			return _line(
				"THESSA · BETWEEN TWO TIDES",
				"The guardian kneels. Beneath the broken shell, a woman watches you without blinking.\n\n“I can hear the sea again. Not orders. Just the sea.”\n\nOne chain remains. It runs through her heart and into the bedrock beneath Nacre.\n\n“I cannot carry them another night. Give me the sea, or give me an ending.”",
				choices
			)
		"companion":
			if bool(flags.get("charm",false)) and not bool(flags.get("companion",false)):
				return _line("IONE · A LIGHT FREELY GIVEN",
					"It's yours. You don't owe me anything for it.\n\nI'll be helping people uphill. If you need anything before you go north, ask.",
					[_choice("leave","Thank you, Ione","Continue on your own terms."),_choice("prepare","Check my preparations","Review your supplies.")])
			if bool(flags.get("companion", false)):
				var repeat_body: String = "Three short flashes. I'll keep doing it till I see you on that path.\n\nAnd " + hero_name + "? You don't owe Olympus a miracle. Or us. Come back as yourself."
				return _line("IONE · A LIGHT TO COME HOME TO", repeat_body, [
					_choice("leave", "I'll follow your light", "Return to the northern path."),
					_choice("prepare", "Help me check my preparations", "Open the journal.")
				])
			return _line(
				"IONE · A SMALL PROMISE",
				"Ione touches the worn cord beside your camp beads, then offers a tiny bronze lantern.\n\n“My mother said a lighthouse isn't a place. It's whoever notices you're missing.”\n\nThey press it into your palm. “I'd like to notice, if you'll let me.”",
				[
					_choice("vow_friendship", "I'd like a friend to come home to", "Accept their friendship."),
					_choice("vow_flirt", "I'd like you to leave a second cup out", "Let the promise become something warmer."),
					_choice("take_charm", "Thank you. For the light.", "Accept the keepsake without making a promise.")
				]
			)
		"farewell":
			var body: String = "Morning reaches Nacre before the fishing boats do. For the first time in nine tides, the sea is simply the sea.\n\nIone finds you at the quay. “I slept through the tide this morning.” They smile, a little. “First time in nine nights.”"
			if bool(flags.get("romance", false)):
				body += "\n\nTheir hand rests beside yours. This time, you close the distance."
			elif bool(flags.get("companion", false)):
				body += "\n\nThey hand you a cup of tea. It's terrible. You ask for another."
			return _line("IONE · THE TENTH MORNING", body, [
				_choice("finish", "Stay for the sunrise", "Close this chapter."),
				_choice("leave", "Walk the shore a little longer", "Return to Nacre.")
			])
	return _line("THE SHORE", "The tide draws a breath. There is still time to listen.", [
		_choice("leave", "Return to the shore", "")
	])


static func ending(spared: bool, profile: Dictionary, flags: Dictionary) -> Dictionary:
	var data := _ending(spared, profile, flags)
	var recording_profile := profile.duplicate()
	recording_profile.name = "{hero}"
	data.voice_key = str(_ending(spared, recording_profile, flags).body).sha256_text()
	return data


static func _ending(spared: bool, profile: Dictionary, flags: Dictionary) -> Dictionary:
	var hero_name: String = str(profile.get("name", "Rowan")).strip_edges()
	if hero_name.is_empty():
		hero_name = "Rowan"
	var title: String
	var body: String
	if spared:
		title = "A shore without chains"
		body = "You say her name, and the sea goes quiet.\n\nThessa rises from the broken shell with salt in her hair and no instructions left in her bones. She does not thank the village. She asks for a boat. By noon, they have built her one.\n\nThe returning tide takes the lower harbor. Ione gets everyone out; homes will take longer to replace. The oathbreakers still answer to the Styx. Thessa no longer has to answer for them."
	else:
		title = "The weight of the quiet"
		body = "The last chain parts. For one clear breath, Thessa is herself.\n\nShe looks past you to the open water. “Tell them I was tired.” Then the tide takes her gently.\n\nHer remaining power becomes a reef around the harbor: one last shelter, freely spent. The fishers say it will hold for a generation. At the memorial, the village uncovers her name. The Styx has not forgiven its oathbreakers. They will have to decide what to do with the time she bought."
	if bool(flags.get("romance", false)):
		body += "\n\nIone leaves two cups on the lighthouse table. When you return, they kiss your salt-cold hand. Nothing is promised forever. Tomorrow is enough."
	elif bool(flags.get("companion", false)):
		body += "\n\nAt the lighthouse, Ione makes room for another chair. Camp Half-Blood is no longer the only place where someone expects you."
	else:
		body += "\n\nAs your boat rounds the headland, the lamp blinks three times. You borrow a mirror from the ferryman and blink back."
	body += "\n\n" + hero_name + "'s story is not finished. But this promise is."
	return {
		"title": title,
		"body": body,
		"spared": spared,
		"chapter": "THE TENTH MORNING"
	}


static func journal_entries(flags: Dictionary, profile: Dictionary = {}) -> Array:
	var entries: Array = [
		"NACRE — The Mist shows mortals a sleepy harbor. Beyond it, an old Greek sanctuary is coming apart. Chiron asked me to investigate; I chose to come.",
		"CAMP HALF-BLOOD — I am an adult now, but I still wear its beads. My divine parent gave me a gift. Camp gave me people who knew what that cost.",
		"YOUR GIFT — Poseidon, Apollo, or Hecate: a parent is part of my history, not a verdict on my identity. Divinity does not decide whom I love."
	]
	if not profile.is_empty():
		var heritage := gift(int(profile.get("affinity",0)))
		entries[2] = "MY GIFT — "+str(heritage.epithet)+". "+str(heritage.description)+" My parentage does not decide whom I love or who I become."
	if bool(flags.get("contract", false)):
		entries.append("THE HUNT — The elders want the creature dead. Ione saw it pull a little girl from the sea, then go back for her mitten. I promised to check the nets, the warning bell and the memorial before I draw my sword.")
	for night: String in Nights.NIGHTS:
		if bool(flags.get("night_"+night, false)): entries.append(Nights.NIGHTS[night].journal)
	if bool(flags.get("night_low", false)): entries.append(LowRoad.TEXT.journal)
	# Exact evidence lives in the journal's Collected Traces section, once.
	var complete: bool = bool(flags.get("clue_net", false)) and bool(flags.get("clue_bell", false)) and bool(flags.get("clue_memorial", false))
	if complete:
		entries.append("A HUNTER'S PREPARATION — Moonwort disrupts divine bindings. Two sprigs will make an oil for my bronze blade. The bright leaves grow beside the paths.")
	if bool(flags.get("truth", false)):
		entries.append("THE TRUTH — Thessa kept her nine-tide promise. The elders broke their Styx oath to release her. Ione's uncle forged the bronze chains the night before she was due to go free. I can cut the bronze. The Styx will remember who broke the oath. Ione is getting everyone uphill.")
	if bool(flags.get("elders_confess", false)): entries.append("THE ELDERS — I asked them to say it out loud, to everyone, and they did. The sky did not fall in. I think they were a bit disappointed.")
	elif bool(flags.get("elders_help", false)): entries.append("THE ELDERS — I asked them to help undo it. They're a hundred and eighty between them. They're limbering up.")
	elif bool(flags.get("elders_exile", false)): entries.append("THE ELDERS — I asked them to be gone when she wakes. They left their supplies, and one thing about honey cake.")
	var speaking: Array = Council.voices(flags)
	if not speaking.is_empty(): entries.append("ON THE RIDGE — They'll call to her when it matters: "+", ".join(speaking.map(func(who: String) -> String: return who.capitalize()))+". I've told them to be loud. I regret not saying how loud.")
	if bool(flags.get("oil", false)):
		entries.append("MOONWORT OIL — Applied to my blade. The binding will be vulnerable for the rest of this hunt.")
	if bool(flags.get("romance", false)):
		entries.append("A SECOND CUP — Ione has given me a reason to come back that has nothing to do with prophecy.")
	elif bool(flags.get("companion", false)):
		entries.append("A LIGHTHOUSE — Ione's friendship is a small, ordinary promise. I find I trust it more than the divine ones.")
	elif bool(flags.get("charm",false)):
		entries.append("A BORROWED LIGHT — Ione gave me a lantern without asking for a promise. I accepted the kindness on my own terms.")
	if bool(flags.get("boss_defeated", false)) and not flags.has("spared"):
		entries.append("THE LAST CHAIN — Thessa is free of the guardian's rage. One decision remains: what does mercy ask of me?")
	if bool(flags.get("boss_defeated", false)) and flags.has("spared"):
		if bool(flags["spared"]):
			entries.append("THE TENTH MORNING — Thessa has her life back. Nacre must protect itself together.")
		else:
			entries.append("THE TENTH MORNING — Thessa is at rest. Her name will remain. So will the cost.")
	for lore_id: String in ["camp_letter", "iris_message", "prophecy"]:
		if bool(flags.get(lore_id, false)) or bool(flags.get("lore_" + lore_id, false)):
			if lore_id == "iris_message" and flags.get("lore_iris_after_truth",false):
				entries.append(IRIS_MESSAGE_AFTER_TRUTH)
			else:
				entries.append(str(LORE_ENTRIES[lore_id]))
	return entries


static func lore(id: String, profile: Dictionary, flags: Dictionary) -> Dictionary:
	match id:
		"camp_letter":
			return _line(
				"CHIRON'S LETTER · CAMP HALF-BLOOD FIELD KIT",
				"The kit contains a cloth for your celestial bronze, a spare bead cord, and Chiron's careful handwriting.\n\n“Nacre asked me to send them a weapon. I have taken the liberty of sending them someone who asks inconvenient questions.\nOne more thing. Your place at the campfire is yours, whatever you decide. Do come home.”\n\n" + _parent_reply(profile, "letter"),
				[_choice("leave", "Fold the letter carefully", "Recorded in your journal. Camp remains a place to come home to.")]
			)
		"iris_message":
			var reply: String = _parent_reply(profile, "iris")
			if bool(flags.get("truth", false)):
				reply = "“Wait. Bronze chains? You can cut those. The oath on the Styx will take care of itself. Just get Ione to clear the lower harbor first. Promise me.”"
			return _line(
				"IRIS MESSAGE · A VOICE FROM CAMP",
				"You offer the waiting drachma to the fountain's rainbow. Mara, an old campmate now working at the infirmary, appears between bands of light.\n\n“Please tell me that's sea spray, not another medical situation.”\n\n" + reply + "\n\nFor a moment, Nacre feels less far away.",
				[_choice("leave", "Promise to call again", "The message is recorded. A familiar voice can be preparation, too.")]
			)
		"prophecy":
			return _line(
				"THE ORACLE'S WORDS · A COPY LEFT BY IONE",
				PROPHECY + "\n\nYou remember these lines from Chiron's sealed packet. They name a cost, not a required sacrifice.\n\n" + _parent_reply(profile, "prophecy"),
				[_choice("leave", "Keep the question open", "Recorded in your journal. The prophecy does not choose for you.")]
			)
	return _line("A QUIET MEMORY", "The camp beads are warm against your collar.", [_choice("leave", "Return to the path")])


static func road_banter(stage: String, profile: Dictionary, flags: Dictionary) -> String:
	match stage:
		"first_combat":
			match int(profile.get("affinity", 0)):
				0:
					return "Camp taught you to move with the water. It neglected to mention how often the water would have teeth."
				1:
					return "A child of Apollo, a radiant gift, and somehow you're still the one doing the night shift."
				_:
					return "Hecate's crossroads training was useful. So was the much less mystical lesson called stepping out of the way."
		"third_clue":
			return "Three clues. One person. The monster was the easy explanation; someone had worked hard to make it easy."
		"northgate", "north_gate":
			if bool(flags.get("romance", false)):
				return "Ione is keeping a second cup warm. You hold that thought more carefully than the prophecy."
			if bool(flags.get("companion", false)):
				return "Camp beads at your throat. Ione's lantern in your pocket. Two places where someone will notice."
			return "Chiron asked you to return. The Oracle said nothing about earning the right."
	return ""


static func _parent_reply(profile: Dictionary, context: String) -> String:
	var affinity: int = clampi(int(profile.get("affinity", 0)), 0, 2)
	match context:
		"keeper":
			return [
				"Poseidon's kid, huh? All right. Tell me what you make of this.",
				"Apollo, huh? Good. I could use a second pair of eyes up here.",
				"Hecate's kid. Then you've seen what the Mist does to this place."
			][affinity]
		"truth":
			return [
				"She's your half-sister. I'm sorry you had to meet her like this.",
				"You heal someone once, they start thinking you can't get tired. You know how that goes.",
				"Can you see where the spell ends? I want to know she'll be free to walk away."
			][affinity]
		"letter":
			return [
				"The address says your name. Not “another Percy Jackson.” That matters.",
				"A small sun is drawn beside your name. No list of miracles follows it.",
				"A crossroads marks the margin. Chiron has left every road open."
			][affinity]
		"iris":
			return [
				"“Being Poseidon's child doesn't mean every drowning town gets to claim you. Help because you choose to.”",
				"“Apollo's children don't have to shine all the time. You're allowed to need someone else's light.”",
				"“Hecate gave you magic, not an obligation to fix every ugly spell alone. Call us before you try.”"
			][affinity]
		"prophecy":
			return [
				"The sea in your blood goes still at “debtless.” Being born to Poseidon was never a debt.",
				"As Apollo's child, you know a clear voice can still carry an uncertain answer.",
				"Hecate's children learn to recognize a crossroads. This one has a person's life at its center."
			][affinity]
	return ""


static func _line(speaker: String, body: String, choices: Array) -> Dictionary:
	return {"speaker": speaker, "body": body, "choices": choices, "voice_key": body.sha256_text()}


static func _choice(id: String, text: String, detail: String = "") -> Dictionary:
	return {"id": id, "text": text, "detail": detail}
