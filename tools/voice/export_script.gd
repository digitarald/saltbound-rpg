extends SceneTree
## Export the authored branches without booting the world or touching saves.
const Story = preload("res://content/story.gd")
const Village = preload("res://content/villagers.gd")
const Council = preload("res://content/council.gd")
const Nights = preload("res://content/nights.gd")
const LowRoad = preload("res://content/low_road.gd")
const DIALOGUES := ["arrival", "keeper", "keeper_bargain", "keeper_guidance",
	"moonwell_unready", "keeper_truth", "echo", "clues_complete", "altar",
	"guardian", "guardian_choice", "companion", "farewell"]
var scenes: Dictionary = {}

func _initialize() -> void:
	for affinity: int in range(3):
		var profile := {"name":"{hero}", "affinity":affinity}
		for bits: int in range(32):
			var flags := {}
			var names := ["contract", "truth", "charm", "companion", "romance"]
			for i: int in range(names.size()):
				flags[names[i]] = bool(bits & (1 << i))
			for id: String in DIALOGUES:
				var context := "companion" if id == "keeper" and flags.truth else id
				_add(context, Story.dialogue(id, profile, flags))
			for id: String in ["camp_letter", "iris_message", "prophecy"]:
				_add(id, Story.lore(id, profile, flags))
			for spared: bool in [true, false]:
				_add("ending_release" if spared else "ending_sever", Story.ending(spared, profile, flags))
	for clue: Dictionary in Story.CLUES:
		_add(clue.id, {"body":clue.body, "voice_key":str(clue.body).sha256_text()})
	var story_count := scenes.size()
	# Read only authored entries. Hunt plans can inherit the same line.
	for act: String in Village.ACTS:
		for who: String in Village.ACTS[act]:
			for line: String in Village.ACTS[act][who].get("lines", []):
				_remark(who, act, line)
	for i in Village.STARTLED.size():
		_remark(["markos", "petra", "yanni"][i], "alarm", Village.STARTLED[i])
	# Follow the director's recasting rules. Only street remarks belong here.
	# Ridge calls, memory captions and the council scenes have their own timing.
	for line: String in Village.THESSA_REMEMBERS.values():
		_remark("thessa", "spared", line)
	for decision: String in Council.ELDERS:
		var flags := {"night_low":true}
		flags[decision] = true
		for who: String in Council.VOICES: flags["voice_" + who] = true
		for act: String in Village.ACTS:
			var plans := Council.recast(act, flags)
			for who: String in plans:
				for line: String in plans[who].get("lines", []):
					_remark(who, act, line)
			var recalls := Council.recalls(act, flags)
			for who: String in recalls:
				for line: String in recalls[who]:
					_remark(who, act, line)
	var street_count := scenes.size() - story_count
	_chapters()
	_council()
	var destination := "res://.build/voice/script.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination.get_base_dir()))
	var file := FileAccess.open(destination, FileAccess.WRITE)
	if file == null:
		push_error("Could not write voice script")
		quit(1)
		return
	file.store_string(JSON.stringify({"schema":1, "scenes":scenes.values()}, "\t"))
	print("Exported %d story, %d street and %d chapter/Council performances" % [story_count, street_count, scenes.size()-story_count-street_count])
	quit()

func _spoken(context: String, body: String) -> void:
	_add(context, {"voice_key":body.sha256_text(), "body":body})

func _conversation(context: String, scene: Dictionary) -> void:
	_spoken(context, scene.body)
	for option: Dictionary in scene.choices:
		if option.text.begins_with("“"): _spoken("choice", option.text)

func _chapters() -> void:
	for chapter: String in ["net", "bell", "chain", "low"]:
		var book: Dictionary = LowRoad.TEXT if chapter == "low" else Nights.NIGHTS[chapter]
		for id: String in book.lines:
			var actor := str(book.lines[id][0])
			for gift in 3:
				_spoken("chapter/"+chapter+"/"+id+"/"+actor, Nights.line(book,id,{"affinity":gift})[1])
		if book.has("question"): _conversation("question/"+chapter, book.question)
	_spoken("name_call", Nights.NAME_CALL)

func _council() -> void:
	for who: String in Council.VOICES:
		_conversation("council/ask/"+who, Council.ask(who, {}))
		for result: String in ["won","lost"]:
			_spoken("reply/"+who, Council.VOICES[who][result])
	var evidence := {"night_low":true, "night_chain":true}
	_conversation("council/ask/elders", Council.elders(evidence))
	for opening: String in Council.OPENED:
		_conversation("council/demand/"+opening, Council.demand(opening, evidence))
	for id: String in Council.ANSWERED:
		_spoken("council/answer/"+id, Council.ANSWERED[id][1])
	# Compose the ending from reusable paragraphs across every possible party.
	var neighbors := Council.VOICES.keys()
	for ending: String in Council.ELDERS + [""]:
		for mask in (1 << neighbors.size()):
			var flags := {"night_low":true}
			flags[ending] = true
			for i in neighbors.size(): flags["voice_"+neighbors[i]] = bool(mask & (1 << i))
			for spared: bool in [true, false]:
				for part: String in Council.epilogue(spared, flags).split("\n\n"):
					_spoken("epilogue", part)
	for who: String in Council.VOICES:
		if who != "lia": _spoken("ridge/"+who, Council.VOICES[who].shout)
	_spoken("ridge/kyra", Council.HAUL)

func _remark(actor: String, act: String, line: String) -> void:
	_add("street/" + actor + "/" + act, {"voice_key":line.sha256_text(), "body":line})

func _add(context: String, data: Dictionary) -> void:
	var key: String = data.voice_key
	if not scenes.has(key):
		scenes[key] = {"key":key, "context":context, "body":data.body}
