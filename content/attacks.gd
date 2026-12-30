extends RefCounted
## Every enemy strike, in one place: what it looks like, where it lands, and how
## a player can answer it. The telegraph on the ground is drawn from these same
## numbers, so the picture and the damage can never disagree.
##
## shape    arc: a sweep plus a close-contact disc · circle · lane: a straight
##          strip · wave: a front that rolls outward after the strike
## start    how near the attacker wants to be before beginning
## parry    false means the blow must be dodged; its telegraph burns gold
const ATTACKS := {
	"cut": {"clip":"attack", "variant":0, "contact":.30, "shape":"arc", "reach":2.6, "min_dot":-.15, "start":1.8, "windup":.82, "recover":1.05, "damage":12.0, "parry":true},
	"backhand": {"clip":"attack", "variant":1, "contact":.28, "shape":"arc", "reach":2.6, "min_dot":-.15, "start":2.2, "windup":.56, "recover":1.15, "damage":10.0, "parry":true},
	"thrust": {"clip":"lance", "contact":.34, "shape":"lane", "reach":4.4, "width":.70, "start":3.7, "windup":.92, "recover":1.35, "damage":14.0, "parry":true, "lunge":6.5},
	"hymn": {"clip":"hymn", "contact":.46, "shape":"lane", "reach":11.0, "width":.40, "start":9.5, "windup":1.10, "recover":1.9, "damage":13.0, "parry":true, "bolt":true},
	"sweep": {"clip":"sweep", "contact":.32, "shape":"arc", "reach":3.8, "min_dot":-.15, "start":3.2, "windup":.95, "recover":.95, "damage":20.0, "parry":true},
	"backsweep": {"clip":"backsweep", "contact":.32, "shape":"arc", "reach":3.8, "min_dot":-.15, "start":3.6, "windup":.62, "recover":1.15, "damage":17.0, "parry":true},
	"lance": {"clip":"lance", "contact":.34, "shape":"lane", "reach":7.0, "width":1.05, "start":5.6, "windup":1.05, "recover":1.25, "damage":22.0, "parry":true, "lunge":9.0},
	"slam": {"clip":"crash", "contact":.38, "shape":"circle", "reach":5.6, "start":3.8, "windup":1.35, "recover":1.30, "damage":27.0, "parry":false},
	"undertow": {"clip":"undertow", "contact":.44, "shape":"wave", "reach":12.0, "speed":8.5, "start":7.5, "windup":1.45, "recover":1.55, "damage":18.0, "parry":false},
}
## What each fighter does, in order. A pair is one continuous combination.
const PATTERNS := {
	"wraith": [["cut"], ["cut", "backhand"]],
	"lancer": [["thrust"]],
	"cantor": [["hymn"]],
	"guardian": [["sweep"], ["lance"], ["slam"]],
	"guardian_unbound": [["undertow"], ["sweep", "backsweep"], ["lance"], ["slam"]],
}
const FIGHTERS := {
	"wraith": {"name":"Salt-woken", "health":54.0, "speed":2.7, "sight":15.0, "radius":.42, "height":2.0},
	"lancer": {"name":"Drowned lancer", "health":48.0, "speed":2.9, "sight":15.0, "radius":.42, "height":2.0},
	"cantor": {"name":"Tide cantor", "health":40.0, "speed":2.5, "sight":16.0, "radius":.42, "height":2.0, "keep":5.0},
	"guardian": {"name":"Thessa · The Bound Tide", "health":480.0, "speed":2.1, "sight":27.0, "radius":1.0, "height":3.8},
}
