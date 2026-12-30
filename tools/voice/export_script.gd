extends SceneTree
## Export the authored branches without booting the world or touching saves.
const Story = preload("res://content/story.gd")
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
	var destination := "res://.build/voice/script.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination.get_base_dir()))
	var file := FileAccess.open(destination, FileAccess.WRITE)
	if file == null:
		push_error("Could not write voice script")
		quit(1)
		return
	file.store_string(JSON.stringify({"schema":1, "scenes":scenes.values()}, "\t"))
	print("Exported %d unique story performances" % scenes.size())
	quit()

func _add(context: String, data: Dictionary) -> void:
	var key: String = data.voice_key
	if not scenes.has(key):
		scenes[key] = {"key":key, "context":context, "body":data.body}
