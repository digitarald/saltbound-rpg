extends RefCounted
## Original fan-adventure narrative in the Percy Jackson universe.
## The playable hero and all named relationship characters are adults.
## Data-only: the director owns quest state, saves, and the effects of choices.

const TITLE: String = "SALTBOUND"
const SUBTITLE: String = "THE NINTH TIDE"
const PROPHECY: String = "Nine tides shall hold a borrowed shore.\nThe debtless heart shall owe no more.\nUnmask the name the bronze has chained;\nChoose what is lost, and what is gained."
const LORE_ENTRIES: Dictionary = {
	"camp_letter": "A LETTER FROM CHIRON — The field kit smells faintly of cedar and Camp Half-Blood's strawberry fields. Chiron has included celestial-bronze maintenance notes, a spare cord for my camp beads, and a letter addressed to me rather than my divine parent. He asks me to investigate Nacre, not to repay it for existing. Camp taught us how to survive monsters; it should also have taught us that being useful is not the price of belonging. I am an adult now, free to leave its gates. I still get to call it home. Someone has underlined the instruction to return.",
	"iris_message": "ONE DRACHMA, ONE FAMILIAR VOICE — A coin offered into the fountain's rainbow connects me to Mara, an old campmate now helping at the infirmary. Their first question is whether the water on my face is sea spray or another medical situation. Typical Mara: a joke with a worried question underneath. They remind me that my divine parent does not make every stranger's crisis my obligation. I can choose to help without having to manage everything alone. I promise to call again. For a moment, Nacre feels less far away.",
	"prophecy": "THE ORACLE'S FOUR LINES — Nine tides shall hold a borrowed shore. The debtless heart shall owe no more. Unmask the name the bronze has chained; choose what is lost, and what is gained. The prophecy arrived in Chiron's sealed packet. A copy stands here beside the northern path, where Ione hoped someone would finally read it. It names neither a destined killer nor a required sacrifice. A prophecy can describe a crossroads without choosing the road. The word that keeps troubling me is debtless. If someone has already kept their promise, why is the village still collecting?"
}
const IRIS_MESSAGE_AFTER_TRUTH: String = "ONE DRACHMA, ONE FAMILIAR VOICE — I tell Mara what we learned about Thessa. They are clear: the elders' bronze chains are a binding we can break, not the Styx oath itself. They tell me to ask Ione to clear the lower harbor. If Thessa stops holding back the water, the people need somewhere safe to go. Across the rainbow, my old campmate asks me to call again. We have a plan to prepare, and someone at camp is waiting to hear how it goes."
const CLUES: Array = [
	{
		"id": "clue_net",
		"title": "A net cut from the inside",
		"body": "The fishing net has been sliced cleanly. Not torn by claws: cut by celestial bronze. Inside its knots, a child's red mitten is folded around a shell. Whatever came ashore stopped to free someone."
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
	var hero_name: String = str(profile.get("name", "Rowan")).strip_edges()
	if hero_name.is_empty():
		hero_name = "Rowan"
	match id:
		"arrival":
			return _line(
				"NACRE · THE NINTH EVENING",
				"Years after Camp Half-Blood, your camp beads still knock against your collar. Chiron sent a letter, a prophecy, and absolutely no ferry timetable.\n\nThe Mist hides Nacre's broken temples from mortal eyes. You see the chains.\n\nYou came as an adult, by choice. At the lighthouse, someone has left a lamp burning for you.",
				[
					_choice("leave", "Follow the lamplight", "Find the lighthouse keeper in the harbor."),
					_choice("read_letter", "Read Chiron's letter first", "Open the field kit at your feet. Record the letter in your journal.")
				]
			)
		"keeper":
			if bool(flags.get("truth", false)):
				return dialogue("companion", profile, flags)
			if bool(flags.get("contract", false)):
				return _line(
					"IONE · LIGHTHOUSE KEEPER",
					"I've kept the lamp lit. The Mist can hide a monster from tourists; it can't make a missing fisher come home.\n\nLook at the torn nets west of the harbor, the bell to the east, and the memorial north of here. The sea leaves evidence. People are the ones who hide it.",
					[
						_choice("leave", "I'll follow the evidence", "Three places. One missing story."),
						_choice("ask_keeper", "What aren't you telling me?", "Ask about the bargain.")
					]
				)
			return _line(
				"IONE · LIGHTHOUSE KEEPER",
				"You're " + hero_name + "? Ione. They or them. Chiron said a former camper would come.\n\n" + _parent_reply(profile, "keeper") + "\n\nSomething walks out of the tide each night. Our elders call it a monster. Last night it saved a child. I need someone who'll ask a question before reaching for celestial bronze.",
				[
					_choice("accept_contract", "Then let's find out what it wants", "Accept the hunt. Investigate before confronting the guardian."),
					_choice("ask_keeper", "What happened here nine tides ago?", "Ask about the village's bargain."),
					_choice("leave", "Give me a moment to look around", "Explore the harbor.")
				]
			)
		"keeper_bargain":
			return _line("IONE · AN OLD DEBT",
				"Nine tides ago, the sea rose above the rooftops. A daughter of Poseidon turned it back. Our elders called that a blessing.\n\nNow they won't say her name. Start with what they couldn't hide: the nets, the old bell, and the memorial.\n\nChiron sent someone who could listen. I hope we can still learn how.",
				[_choice("accept_contract","I'll find what they buried","Investigate the three traces."),_choice("leave","Give me a moment","Return to the harbor.")])
		"keeper_guidance":
			return _line("IONE · FOLLOW THE EVIDENCE",
				"I have guesses. You need evidence. Look for the net west of the harbor, the drowned bell to the east, and the memorial north of here.\n\nUse your divine sight. The things we try to forget leave the brightest traces.",
				[_choice("leave","I'll follow the traces","Q toggles divine sight; E investigates.")])
		"moonwell_unready":
			return _line("THE MOONWELL",
				"Cool water closes your wounds. Beside the basin, a bronze box holds fresh ambrosia portions. Someone has prepared for a difficult return.\n\nBeyond the arch, a woman's voice is caught beneath a creature's cry. Understand the binding before you enter.",
				[_choice("leave","Follow the remaining traces","Health and ambrosia restored."),_choice("prepare","Read the field journal","Review your evidence, then return here.")])
		"keeper_truth":
			return _line(
				"IONE · THE NAME THEY TOOK",
				"Thessa is a daughter of Poseidon. She gave us nine safe tides. Our elders swore on the Styx to release her. Then they broke their oath.\n\nThese chains aren't the Styx. They're a separate binding the elders forged to keep using her.\n\nI inherited this lighthouse. I don't have to inherit their silence. I'll get everyone above the flood line. If the water returns, let us face it together." + "\n\n" + _parent_reply(profile, "truth"),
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
				"A rescued child. An oath on the Styx. A daughter of Poseidon erased from her own memorial.\n\nThessa kept her promise. Nacre didn't. Celestial bronze can wound the guardian; moonwort oil can weaken the elders' binding. Neither can decide what justice means.\n\nReturn to Ione. The difference between the oath and the chains matters.",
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
					"The lantern is yours. No promise attached.\n\nI'll be helping people uphill. If you need anything before you go north, ask.",
					[_choice("leave","Thank you, Ione","Continue on your own terms."),_choice("prepare","Check my preparations","Review your supplies.")])
			if bool(flags.get("companion", false)):
				var repeat_body: String = "The lamp will stay lit until you're home.\n\nAnd " + hero_name + "? You don't owe Olympus a miracle. Or us. Come back as yourself."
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
			var body: String = "Morning reaches Nacre before the fishing boats do. For the first time in nine tides, the sea is simply the sea.\n\nIone finds you at the quay. “No one here knows what comes next.” They smile, a little. “I think that might be the point.”"
			if bool(flags.get("romance", false)):
				body += "\n\nTheir hand rests beside yours. This time, you close the distance."
			elif bool(flags.get("companion", false)):
				body += "\n\nThey pass you a cup of tea, and sit."
			return _line("IONE · THE TENTH MORNING", body, [
				_choice("finish", "Stay for the sunrise", "Close this chapter."),
				_choice("leave", "Walk the shore a little longer", "Return to Nacre.")
			])
	return _line("THE SHORE", "The tide draws a breath. There is still time to listen.", [
		_choice("leave", "Return to the shore", "")
	])


static func ending(spared: bool, profile: Dictionary, flags: Dictionary) -> Dictionary:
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
		body += "\n\nAt dawn, Ione keeps the lamp burning until your boat clears the headland. You carry its light farther than they know."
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
		entries.append("THE HUNT — Ione hired me to investigate the creature walking out of the tide. The nets, warning bell, and memorial may tell me why it spares some people.")
	# Exact evidence lives in the journal's Collected Traces section, once.
	var complete: bool = bool(flags.get("clue_net", false)) and bool(flags.get("clue_bell", false)) and bool(flags.get("clue_memorial", false))
	if complete:
		entries.append("A HUNTER'S PREPARATION — Moonwort disrupts divine bindings. Two sprigs will make an oil for my bronze blade. The bright leaves grow beside the paths.")
	if bool(flags.get("truth", false)):
		entries.append("THE TRUTH — Thessa kept her nine-tide promise. The elders broke their Styx oath to release her and imprisoned her with a separate bronze binding. Breaking those chains does not erase their oath or its consequences. Her name identifies the person beneath their spell.")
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
				"The kit contains a cloth for your celestial bronze, a spare bead cord, and Chiron's careful handwriting.\n\n“Nacre requested a weapon. I am sending a person who can decide what is needed. Investigate the covenant. Return when you can. Your place here is not payment for a successful quest.”\n\n" + _parent_reply(profile, "letter"),
				[_choice("leave", "Fold the letter carefully", "Recorded in your journal. Camp remains a place to come home to.")]
			)
		"iris_message":
			var reply: String = _parent_reply(profile, "iris")
			if bool(flags.get("truth", false)):
				reply = "“An oath on the Styx isn't a sword lock. Break the elders' chains, not someone else's promise. And tell Ione to clear the lower harbor.”"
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
				"A child of Poseidon. I won't pretend that makes this your father's mess to clean up.",
				"A child of Apollo. We could use some light that doesn't come from a warning flare.",
				"A child of Hecate. Good. The Mist here has been hiding more than ruins."
			][affinity]
		"truth":
			return [
				"Your half-sister. The same sea, a different life.",
				"A lifetime spent keeping others alive. You recognize the demand.",
				"You recognize a spell built to make someone's choice look inevitable."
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
	return {"speaker": speaker, "body": body, "choices": choices}


static func _choice(id: String, text: String, detail: String = "") -> Dictionary:
	return {"id": id, "text": text, "detail": detail}
