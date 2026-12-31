extends RefCounted
## What the sea remembers, in words. Captions only: these lines have no
## recordings, so they can still be rewritten freely. Every joke is ours; the
## story and its rules are in docs/STORY.md and docs/LORE.md.
##
## A line is [speaker, text] or [speaker, [Tide, Ember, Veil]] where the hero's
## gift changes what gets said. "her" has no name until the memorial gives it back.
const OF := {"clue_net":"net", "clue_bell":"bell", "clue_memorial":"chain"}
const NIGHTS := {
	"net": {
		"kicker":"The first night", "title":"I lose an argument with a net", "place":"NACRE HARBOR · THE FIRST NIGHT",
		"take":["Take hold of the net","It tugs back. That's probably fine."],
		"goals": {
			"help":["Everybody uphill","Send three neighbors through the arch. Dive through the surges."],
			"lia":["The one in red mittens","In the net behind her, at the end of the pier."],
			"run":["Run","Take Lia through the arch. Admire the view some other night."]},
		"lines": {
			"legs":["her","Oh, good. Somebody with legs."],
			"task":["her","I've got the ocean. You get everyone uphill, past the arch. Quickly would be lovely."],
			"gift":["hero",["You're holding up the sea. By yourself. Have you tried calling Dad?","I do sunlight! Would sunlight help?","I could make everyone think it's dry."]],
			"gift_reply":["her",["It goes straight to whale song.","It's midnight, sunshine.","Would they be dry?"]],
			"gift_last":["hero",["Yeah. Same.","I'm better in the mornings.","They'd be calmer."]],
			"irini":["Irini","Ione! There are fish in my oven. In it. Who do I speak to about that?"],
			"irini_go":["hero","Supper's sorted. Go!"],
			"dimos":["Dimos","I'm not leaving my nets, Ione. Nets can't swim."],
			"dimos_go":["hero","They float. Can you?"],
			"dimos_last":["Dimos","Forty years a fisherman. Don't you tell anybody."],
			"yanni":["Yanni","I'm fine, Ione! I'm guarding the rope!"],
			"yanni_go":["hero","From what?"],
			"yanni_last":["Yanni","I panicked and picked a job."],
			"surge_0":["her","Brace! It's about to try something."],
			"surge_1":["her","Sorry! It's wriggly tonight."],
			"surge_2":["her","My left knee's going. Nobody look at my left knee."],
			"surge_3":["her","Again! It's got no manners. It gets that from my father."],
			"hit":["hero","That went up my nose. All of it."],
			"tip":["her","Through it, not away from it! It can't grab what's already moving."],
			"dodged":["her","Look at you! A natural. Or unhinged. I'm not fussy."],
			"ione":["note","They all called me Ione. I was standing in somebody else's night, in somebody else's wet boots."],
			"lia_call":["her","One more. Little one, red mittens, caught in the net behind me. If I turn round, we all go surfing."],
			"lia":["Lia","I wasn't scared. The net was scared."],
			"knife":["her","There's a knife in my belt. Celestial bronze, so mind your thumbs."],
			"inside":["her","You'll have to cut it from the inside. I'd do it myself, but. Hands."],
			"name":["hero","What do I call you?"],
			"name_lost":["note","She told me. I saw her say it. Somebody had been through this memory and scratched the word out."],
			"cut":["Lia","You smell like a boat."],
			"go":["her","Now run. I've got four seconds left and I'm spending them talking to you."],
			"coming":["Lia","Is she coming too?"],
			"finished":["hero","When it's finished."],
			"lot":["Lia","That's a lot of sea for one person."],
			"wave":["note","She took one hand off the ocean to wave back."],
			"after":["note","The net was just a net again. My boots were full of sea."]},
		"journal":"THE FIRST NIGHT — I stood in Ione's boots while a stranger held up the sea and made jokes about her knee. Everybody got out. She waved. I've met gods who would have sent a bill.",
		"boon":"She'll catch you\nIf you fall in her court, the sea gives you back. Once."
	},
	"bell": {
		"kicker":"The second night", "title":"Everybody swears at the meeting", "place":"THE BELL · THE SECOND NIGHT",
		"take":["Put a hand on the bell","It has no clapper. It's humming anyway."],
		"goals": {
			"ring":["Call the village","Ring the bell until somebody complains."],
			"talk":["The guest of honor","On the wall, as far from the speeches as she can get."],
			"witness":["Stand witness","Find a place in the circle."]},
		"lines": {
			"open":["note","The bell still had its tongue. So did everybody else, and they were all using them."],
			"ring_0":["Stavros","We heard it!"],
			"ring_1":["Petra","Some of us were asleep! Some of us were nearly drowned!"],
			"ring_2":["Nikos","All right, we're coming! By Zeus's hairy... Sorry. Sorry, sir."],
			"cake":["her","Daphne baked me a honey cake the size of my head. Nobody tells you that about saving people. There's cake."],
			"trust":["her","That's what I thought. People can be awful, but they're not stupid."],
			"paper":["her","Ha! Leandros! Can you spell? We're putting it on the bell."],
			"stay":["her","Is that an offer?"],
			"stay_1":["hero","It's an offer."],
			"stay_2":["her","Then I'm holding you to it. I'm good at holding things."],
			"start":["her","They're starting. If anyone calls me a blessing, cough."],
			"oath_0":["Leandros","One life's work, for nine safe tides. She calls it even. So do we."],
			"oath_1":["Kyra","And after the ninth she walks out of here with whatever she can carry."],
			"oath_2":["her","Cake. I'm going to carry cake."],
			"oath_3":["Leandros","We swear it on the River Styx."],
			"thunder":["Yanni","Was that for us?"],
			"receipt":["her","That's your receipt."],
			"night_3":["note","Nine nights is a long time to hold your arms up."],
			"night_5":["note","By the fifth, they'd stopped bringing cake."],
			"night_7":["note","By the seventh, they'd stopped calling it a favor."],
			"tongue_0":["Leandros","If it rings, people will come. If they come, somebody will ask."],
			"tongue_1":["Kyra","And what do we say?"],
			"tongue_2":["Leandros","Nothing. That's why I'm taking its tongue."],
			"after":["note","Nobody broke the bell. They just made sure it couldn't tell."]},
		"question": {
			"speaker":"THE GUEST OF HONOR",
			"body":"“They want nine nights,” she says, through honey cake. “I hold the tide nine times. Then I'm finished, and I get the first boat to anywhere that does pancakes.”\n\nShe licks her thumb. “They're going to swear on it, too. The big one. The river.”\n\nHer eyes are the color of deep water with the sun on it. “You look honest. Damp, but honest. If it was you up there, would you trust them?”",
			"choices":[
				{"id":"night_trust","text":"“Nobody breaks an oath on the Styx.”","detail":"Believe them."},
				{"id":"night_paper","text":"“Get it in writing. On something heavy.”","detail":"This may explain the bell."},
				{"id":"night_stay","text":"“I'd want someone to come back and check.”","detail":"Make it an offer."}]},
		"journal":"THE SECOND NIGHT — They swore on the Styx, with cake. She held the tide for nine nights. By the seventh nobody was saying thank you. Then somebody took the bell's tongue so they wouldn't have to hear the question.",
		"boon":"You know what she likes to be called\nIn her court, say her name once. She'll stop to listen."
	},
	"chain": {
		"kicker":"The ninth night", "title":"The worst going-away party ever", "place":"THE PROMISE COURT · THE NINTH NIGHT",
		"take":["Read the side they scratched out","The stone is cold. Then it's colder."],
		"goals": {
			"walk":["Follow the lanterns","The elders are carrying something up to the court."],
			"party":["Say goodbye","She's packed. It didn't take long."],
			"hold":["Hold the chain","Get to it and hold on. Don't let it close."]},
		"lines": {
			"open":["note","The ninth night. This time nobody called me Ione. Nobody called me anything. I was standing in an empty place."],
			"walk_0":["Kyra","She kept every promise she made us."],
			"walk_1":["Leandros","And tomorrow? Who holds the tenth?"],
			"walk_2":["Orestis","You told me these were for an anchor."],
			"walk_3":["Leandros","They are."],
			"party_0":["her","You came to see me off! I was going to sneak out. I can't stand speeches."],
			"party_1":["her","I've got a boat, a blanket and a frankly heroic amount of cake."],
			"party_2":["her","Orestis, did you make me something? You didn't have to do that."],
			"forgive":["Leandros","Forgive us."],
			"what":["her","What for?"],
			"hold_0":["note","I had it. I really thought I had it. It went through my hands as if they weren't there. They weren't."],
			"hold_1":["Kyra","I can't look."],
			"hold_1b":["Leandros","Then don't. Nobody's asking you to look."],
			"hold_2":["Orestis","Not that one. I quenched the third too fast. It's brittle, it'll..."],
			"hold_2b":["Leandros","It will hold."],
			"hold_3":["her","I don't know you. Were you here?"],
			"hold_3b":["hero","No. Nobody was."],
			"hold_3c":["her","Then come and find me."],
			"stone_0":["Leandros","Take her name off the memorial. They can't miss what they can't say."],
			"stone_1":["Thessa","My name is Thessa."],
			"after":["note","Somebody should have been standing there. So I went back, and I stood there."]},
		"journal":"THE NINTH NIGHT — She'd packed. She thought the chains were a present. I held on as hard as I could and it made no difference, because I wasn't there. Nobody was. The third link is brittle. I'm there now.",
		"boon":"The third link is brittle\nAgainst her chains, every answer after a parry cuts deeper."
	},
}

static func line(night: Dictionary, id: String, profile: Dictionary, named := false) -> Array:
	var entry: Array = night.lines[id]
	var words: Variant = entry[1]
	if words is Array: words = words[clampi(int(profile.get("affinity", 0)), 0, 2)]
	var who := str(entry[0])
	match who:
		"her": who = "Thessa" if named else "The woman on the pier"
		"hero": who = str(profile.get("name", "Rowan"))
		"note": who = ""
	return [who, str(words)]
