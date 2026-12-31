extends RefCounted
## A night the sea kept. While one is open the hero walks through the island as
## it was: nothing here is saved, nobody can die, and leaving puts the present
## back exactly as it stood. scripts/main.gd opens and closes it; each night in
## this folder says only what happened.
const Topography = preload("res://content/topography.gd")
const Kit = preload("res://scripts/nacre/kit.gd")
const Effects = preload("res://scripts/fx.gd")
const Haptics = preload("res://scripts/haptics.gd")
const Script_ = preload("res://content/nights.gd")
const BREATH := .18

var game: Node3D
var world: Node3D
var town: Node3D
var hero: CharacterBody3D
var id := ""
## True for a place in the present: the hero is armed, and can be hurt.
var waking := false
var text: Dictionary = {}
var clock := 0.0
var over := false
var aim := {"title":"", "detail":"", "target":Vector3.ZERO}
## What can be done here: {id, at: Vector3 or Callable, prompt, act, reach}
var spots: Array[Dictionary] = []
## Where the lens goes while somebody is asking a question: [eye, look, lens]
var portrait: Array = []
var _nodes: Array[Node] = []
var _lines: Array[Array] = []
var _quiet := 0.0
var _voiced := false
var _cut_at := INF
var _beats: Array[Array] = []
var _then := Callable()

func open(which: String, director: Node3D) -> void:
	id = which
	game = director
	world = game.world
	town = world.villagers
	hero = game.hero
	text = _words()
	_stage()

func _words() -> Dictionary: return Script_.NIGHTS[id]

## Where the hero may walk, or the point as given to leave it to the island.
func bounds(p: Vector3) -> Vector3: return p

# Break callbacks that retain this chapter. The tree can also go away
# mid-chapter, after its world and audio players have already left.
func release() -> void:
	over = true
	_lines.clear()
	_beats.clear()
	spots.clear()
	_then = Callable()
	# The marker may be a callable of ours, which would keep us alive forever.
	aim = {"title":"", "detail":"", "target":Vector3.ZERO}

func close() -> void:
	release()
	for node in _nodes:
		if is_instance_valid(node): node.queue_free()
	_nodes.clear()
	for person in town.people:
		person.node.set_tide(0.0)
		person.node.set_stone(-99.0)
	RenderingServer.global_shader_parameter_set("star_turn", 0.0)
	game.hush_caption()

# ------------------------------------------------------- what a night provides
func _stage() -> void: pass                             # the island as it was
func compose(_which: String, _scene: RefCounted) -> void: pass   # its short cuts
func start() -> void: pass                              # when the player may move
func _tick(_delta: float) -> void: pass
func answer(_choice: String) -> void: pass

func update(delta: float) -> void:
	if over: return
	clock += delta
	for beat in _beats.duplicate():
		beat[0] -= delta
		if beat[0] <= 0.0:
			_beats.erase(beat)
			(beat[1] as Callable).call()
			if over: return
	_speak(delta)
	if not over: _tick(delta)

## A line owns its response as well as the next gesture. They wait for the
## recording to finish, or for reading time when the line can't be heard.
func say(line: String, then := Callable(), cut_at := INF) -> void:
	_lines.append([Script_.line(text, line, game.profile, named()), then, cut_at])

## A quoted choice is a line of dialogue. Action labels stay on the button.
func say_choice(choice: String, then: Callable) -> bool:
	for option: Dictionary in text.question.choices:
		if option.id != choice: continue
		var line: String = option.text
		if not line.begins_with("“") or not game.dialogue_voice.audible(line.sha256_text()): return false
		_lines.append([[str(game.profile.get("name", "Rowan")), line], then, INF])
		return true
	return false

## Reserve time before a cut or a visual punchline. Ease the camera and its
## cues together when a take runs long. The island and its sound keep moving.
func cue_line(scene: RefCounted, at: float, line: String, before := INF) -> void:
	scene._cue(at, say.bind(line, Callable(), minf(before, scene.length)))

func scene_step(elapsed: float, delta: float) -> float:
	if _cut_at == INF or delta <= 0.0: return delta
	return delta * clampf((_cut_at - elapsed) / (_quiet + delta), 0.0, 1.0)

## The memorial is what gives her name back.
func named() -> bool: return game.flags.get("clue_memorial", false)

func _speak(delta: float) -> void:
	if _voiced:
		if game.dialogue_voice.speaking:
			_quiet = game.dialogue_voice.duration() * (1.0 - game.dialogue_voice.progress) + BREATH
			return
		_voiced = false
		if game.dialogue_voice.completed: _quiet = BREATH
	_quiet = maxf(0.0, _quiet - delta)
	if _quiet > 0.0: return
	_cut_at = INF
	if _then.is_valid():
		var due := _then
		_then = Callable()
		due.call()
		if over: return
	if _lines.is_empty(): return
	var next: Array = _lines.pop_front()
	var spoken: Array = next[0]
	_then = next[1]
	_quiet = game.speak_caption(spoken[0], spoken[1], 1.15 + str(spoken[1]).length() * .052)
	_cut_at = next[2]
	_voiced = game.dialogue_voice.speaking
	if _voiced: _quiet += BREATH

func speaking() -> bool: return _quiet > 0.0 or not _lines.is_empty()

## A new interaction can supersede a conversation without cutting a word in half.
func change_subject() -> void:
	_lines.clear()
	_then = Callable()
	if not _voiced: _quiet = 0.0

func after_line(action: Callable) -> void:
	change_subject()
	if _voiced:
		game.sound.cue("interact")
		_then = action
	else: action.call()

func hush() -> void:
	change_subject()
	_voiced = false
	_cut_at = INF
	_quiet = 0.0
	game.hush_caption()

func after(seconds: float, what: Callable) -> void: _beats.append([seconds, what])

func keep(node: Node3D) -> Node3D:
	if node.get_parent() == null: world.add_child(node)
	_nodes.append(node)
	return node

func spot(which: String, at: Variant, prompt: String, act: Callable, reach := 2.4) -> void:
	spots.append({"id":which, "at":at, "prompt":prompt, "act":act, "reach":reach})

func drop(which: String) -> void: spots = spots.filter(func(s: Dictionary) -> bool: return s.id != which)

func where(s: Dictionary) -> Vector3: return (s.at as Callable).call() if s.at is Callable else s.at

func nearest() -> Dictionary:
	var best: Dictionary = {}
	var span := INF
	for s in spots:
		var d := (where(s) - hero.position).length()
		if d < s.reach and d < span:
			span = d
			best = s
	return best

func hint() -> String:
	var s := nearest()
	return "" if s.is_empty() else "E  ·  " + str(s.prompt)

func interact() -> void:
	var s := nearest()
	if not s.is_empty(): (s.act as Callable).call()

func goal(which: String, target: Variant) -> void:
	aim = {"title":text.goals[which][0], "detail":text.goals[which][1], "target":target}

func target() -> Vector3: return (aim.target as Callable).call() if aim.target is Callable else aim.target

## Puts a question to the player in the usual dialogue box.
func ask(question: Dictionary, eye: Vector3, look: Vector3, lens: float) -> void:
	portrait = [eye, look, lens]
	var data := question.duplicate()
	data.voice_key = str(question.body).sha256_text()
	game._present_dialogue("night", data)

func ground(x: float, z: float) -> Vector3: return world.at(x, z)
func stand(who: String) -> Vector3: return town.person(who).node.position
func node(who: String) -> Node3D: return town.person(who).node

## Someone keeps to the hero's heels.
func follow(who: String, gap := 1.0) -> void:
	var p: RefCounted = town.person(who)
	var back: Vector3 = hero.visual.global_basis.z * Vector3(1, 0, 1)
	var pace := Vector2(hero.velocity.x, hero.velocity.z).length()
	var to: Vector3 = hero.position + back.normalized() * gap
	p.plan = {"at":Vector2(to.x, to.z), "face":Vector2(hero.position.x, hero.position.z), "near":"quay", "do":"run" if pace > 1.0 else "idle"}
	p.state = "post"
