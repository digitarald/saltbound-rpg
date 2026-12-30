extends RefCounted
## One timing contract for controller, skeletal playback and regression tests.
const ATTACK_DURATIONS: Array[float] = [0.68, 0.68, 0.82]
const ATTACK_CONTACTS: Array[float] = [0.19, 0.19, 0.23]
const ATTACK_CHAIN_WINDOW: float = 0.10
const COMBO_INPUT_START: float = 0.0
const DODGE_DURATION: float = 0.66
const HURT_DURATION: float = 0.30
const DURATIONS := {"dodge":0.66,"power":0.72,"hurt":0.30,"heal":0.65,"death":1.2,"riposte":0.80,"parry":0.46}
const RIPOSTE_CONTACT: float = 0.24
## A parry answers a blow that lands this soon after the press.
const PARRY_WINDOW: float = 0.24
## Evading this close to the blow counts as perfect.
const PERFECT_DODGE: float = 0.20
## How long an opening stays open for the answering strike.
const RIPOSTE_WINDOW: float = 1.35

static func duration(action: String, variant: int = 0) -> float:
	return ATTACK_DURATIONS[posmod(variant,3)] if action=="attack" else float(DURATIONS.get(action,0.6))

static func contact(variant: int) -> float:
	return ATTACK_CONTACTS[posmod(variant,3)]
