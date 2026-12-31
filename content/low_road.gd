extends RefCounted
## The harbor floor, in words. Same shape as a night in content/nights.gd:
## [speaker, text] or [speaker, [Tide, Ember, Veil]]. Captions only.
## Psamathe is a real Nereid, the one who is mostly sand. The job is ours.
const PSAMATHE := "Psamathe, Records"
const TEXT := {
	"kicker":"Low tide", "title":"I ask the ocean to move over", "place":"THE HARBOR FLOOR",
	"goals": {
		"moorings":["Three moorings","Something is chained under the sand. Free the moorings. Your gift will have opinions."],
		"receipt":["The thing they threw in","Read the stone in the ring of columns."],
		"boat":["The sea wants its harbor back","Get to the boat."]},
	"lines": {
		"open":["note",["I asked nicely. The sea took nine steps back, like it had been waiting for somebody to ask.","I asked nicely. It helps to have the sun behind you.","I asked nicely, in a very old language. The sea took nine steps back and pretended it was its own idea."]],
		"hello":["Voice","Name, parentage, and nature of complaint?"],
		"hello_1":["hero","Who said that?"],
		"hello_2":["Psamathe, Records","Psamathe. Nereid, fiftieth of fifty. Lost Property and Broken Oaths. I'm in the wall, dear. Don't tap the glass."],
		"hello_3":["Psamathe, Records","Everything thrown in the sea gets filed. This one was thrown in with chains on. That's what we call a red flag."],
		"wreck":["Psamathe, Records","The first mooring's under the Reasonable Offer. She sank on her maiden voyage. Terrible name. Terrible offer."],
		"wreck_do":["hero",["One wave, coming up. Mind your fish.","It's old, it's dry, and it's in my way.","I'm not going round it. I'm going through it."]],
		"wreck_done":["Psamathe, Records",["Tidy! Your father just knocks things over.","That was a listed wreck.","Oh, I hate when Hecate's lot do that. Seven seconds, dear, and then it's a boat again."]],
		"wreck_shut":["note","The hull closed behind me like it had never been polite in its life."],
		"crew":["Psamathe, Records","Second mooring. Those three are asleep. They were hired to guard it and nobody told them to stop."],
		"crew_do":["hero",["Shh. Roll over.","Good morning! It's a beautiful day to be somewhere else!","You see nobody. You see a very handsome patch of fog."]],
		"crew_done":["Psamathe, Records",["Carried off without waking. They'll come to in Crete, and they'll love it.","You woke them. On fire. I'll need a form for that.","They can't see you. I can barely see you. Take your time. Don't, actually."]],
		"crew_awake":["Drowned watchman","Who's there? Is it morning? Is it still that morning?"],
		"cross":["Psamathe, Records","Third mooring's one of those posts. The other two are liars. Somebody paid extra for that."],
		"cross_do":["hero",["Water always knows the way down.","Two of you don't have shadows.","At a crossroads, Mom says, the right way is the one you take."]],
		"cross_done":["Psamathe, Records",["The middle of the puddle. Very clever. Very damp.","Burned both liars. If only it worked in court.","You... changed which one was true. That's not solving it, dear. That's cheating with style."]],
		"cross_wrong":["Drowned chorister","Wrong post! Would you like to hear a song about it?"],
		"loose_1":["Psamathe, Records","That's one. Something under the sand just stretched."],
		"loose_2":["Psamathe, Records","Two. I haven't had this much excitement since the Argo asked for directions."],
		"loose_3":["Psamathe, Records","And three. Stand back. It's been wanting to come up for a long time."],
		"risen":["note","It wasn't treasure. It was paperwork. In my experience that's usually worse."],
		"parent":["note",["At the bottom, in handwriting I knew from birthday cards that came late: WITNESSED. PROUD OF YOU. — P.","At the bottom, underlined twice: WITNESSED. FOUR STARS. COULD HAVE USED MORE SUN. — A.","At the bottom, a crossroads in silver ink, and a tick beside the way I'd come."]],
		"hurry":["Psamathe, Records","Right, that's your appointment. I can hold the harbor for another breath or so. I'd get in the boat."],
		"hurry_1":["Psamathe, Records","By which I mean get in the boat."],
		"ride":["Psamathe, Records","Mind the step. There's about four meters of it."],
		"ride_1":["hero",["You could have warned me it'd be this much fun.","I can see the sun from here! Hi, Dad!","I'd like it noted that I'm not screaming. I'm chanting."]],
		"ride_2":["Psamathe, Records","One copy for you, one for the file. They swore on the Styx, dear. The Styx remembers. It just takes a while to find the folder."],
		"late":["note","I missed the boat. The boat did not miss me."],
		"after":["note","PAID IN FULL. Two signatures. I knew both of them, and so did everybody on the quay."]},
	"question": {
		"speaker":"THE RECEIPT · PROPERTY OF THE STYX",
		"body":"The stone is black, and colder than the bottom of the sea has any right to be. The letters aren't carved. They're remembered.\n\nRECEIVED OF THESSA, DAUGHTER OF POSEIDON: NINE TIDES, HELD.\nOWED BY HER: NOTHING.\nOWED TO HER: THE DOOR.\n\nPAID IN FULL.\n\nUnderneath, two names. KYRA. LEANDROS. The stone has been chained, sunk, and buried under a boat, and it has not stopped saying so.",
		"choices":[
			{"id":"night_take","text":"Take a rubbing. Both names. Twice.","detail":"Proof the elders cannot argue with."}]},
	"journal":"LOW TIDE — I walked on the bottom of the harbor and met a very organized Nereid. The oath had a receipt. Nine tides, paid in full, signed Kyra and Leandros. They knew. They chained the receipt.",
	"boon":"The sea owes you one\nYour gift costs less focus from now on.",
	"early":"A mooring ring, cold and green\nIt hums the note the nets hum. Find out what the sea remembers first.",
	"late":"The ring is quiet\nThe sea is busy tonight. It'll have moved when this is over."
}
