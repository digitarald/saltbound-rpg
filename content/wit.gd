extends RefCounted
## The running commentary: chapter titles, what the drowned say before they
## swing, what the hero says back, and what death has to add. None of it is
## recorded, so all of it can change. Written for this game; nothing is quoted
## or adapted from the novels.
## Where an entry holds [Tide, Ember, Veil], the hero's gift picks the line.
const CARDS := {
	"arrival":["An unofficial Camp Half-Blood adventure","I get invited to the beach for work"],
	"contract":["Chapter one","Everybody wants me to stab somebody"],
	"truth":["Chapter two","The monster has better manners than the village"],
	"promise":["Chapter two","Somebody offers to notice if I die"],
}
## [what they say, what you say]. Nobody drowned has ever won one of these.
const BANTER := {
	"wraith":[
		["The tide takes everyone.","It can take a number."],
		["Ninety years I have been drowned.","And nobody's offered you a towel?"],
		["We were sailors once.","You're still terrible at the land part."],
		["Join us. The water is lovely.",["I'm related to it. It's fine.","I burn. I mean I set fire to things.","I've seen through better illusions than that one."]]],
	"lancer":[
		["I died with this spear in my hand!","Not using it, then."],
		["Kneel, half-blood.","I would, but I've seen what's on this floor."]],
	"captain":[["I went down with my ship!","Most people let go of it at some point."],["Forty years at the bottom, and still nobody relieves me.","Consider this your performance review."]],
	"cantor":[
		["I sing the names of the lost.","Do you take requests?"],
		["Every ship that heard me wept.",["Whales do it better. Don't tell them I said so.","As a child of the god of music: please stop.","I've broken curses with better pitch."]]],
}
## One plain rule each, the first time it matters.
const LESSONS := {
	"shield":"Shields stop light cuts\nParry, get behind it, land the third hit of a combo, or use your gift.",
	"mend":"The singer is putting them back together\nSilence her first. Turn her own note back at her if you're feeling musical."}
## After the gold dust settles.
const DUST := [
	"Gold dust. In my hair. Again.",
	"Back to the Underworld. Mind the queue.",
	"Every time. You'd think they'd come with a dustpan.",
	"That one had kind eyes. Eye.",
]
## [headline, small print], for whoever did it.
const DEATHS := {
	"water":[
		["That could have gone better.",["A child of Poseidon, beaten at the seaside. We are never telling Dad.","The sun also sets. It was meant to be a metaphor.","You looked for the trick. There wasn't one. It was a sword."]],
		["You have been drowned. On land.","It takes real commitment. The tide has decided you can have another go."]],
	"cantor":[["Killed by the choir.","Somewhere, a music teacher feels very seen."]],
	"guardian":[
		["She's sorry about that.","She did say please. Coral marks can be turned aside, gold ones can't. The chains don't care which you try."],
		["Sleeping with the fishes. Briefly.","The fishes have asked you to leave."]],
}
const SAVED := {"wave":"She'll catch you\nYou lent her your legs once. The sea has just returned the favor.", "name":"“That's… yes. That's me.”\nShe has stopped to listen. The chains haven't. Now's your opening."}
## When a gift gets used for the first time.
const GIFTS := ["The sea does you a favor. You'll be hearing about it at every family dinner.", "A small personal sunrise. Somewhere, your father is taking the credit.", "The Mist takes your side. It's usually more neutral than that."]

static func card(ui: Node, id: String) -> void: ui.chapter_card(CARDS[id][0], CARDS[id][1])

static func pick(words: Variant, profile: Dictionary) -> String:
	return str(words[clampi(int(profile.get("affinity", 0)), 0, 2)] if words is Array else words)

static func death(by: String, count: int, profile: Dictionary) -> Array:
	var pool: Array = DEATHS.get(by, DEATHS.water)
	var entry: Array = pool[count % pool.size()]
	return [entry[0], pick(entry[1], profile)]
