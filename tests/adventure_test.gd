extends Node
const Narrative = preload("res://content/story.gd")
const Island = preload("res://scripts/world.gd")
const SaveCodec = preload("res://scripts/save_data.gd")
## Integration harness for the actual game scene.
## Run: Godot --headless --path saltbound -- --autotest
## Main selects workspace-only saves before this runner is added.
## Teleporting between fixtures tests quest logic, not navigation or game balance.

var game
var checks: Array[Dictionary] = []
var captures: Array[String] = []
var output_dir: String
var started_at: int
var finished: bool = false
var _backups: Dictionary = {}
var _active: bool = false
var _impact_samples: Array[Dictionary] = []

func run(adventure: Node) -> void:
	game = adventure
	started_at = Time.get_ticks_msec()
	output_dir = ProjectSettings.globalize_path("res://.build/test-results")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			output_dir = arg.substr(11)
	DirAccess.make_dir_recursive_absolute(output_dir)
	# Refuse to exercise persistence on an ordinary player's save.
	var safe_save: String = str(game.get("save_path"))
	if safe_save.is_empty() or safe_save.begins_with("user://") or safe_save.find("test-save") == -1:
		_record("isolated save location", false, "Refused to touch the ordinary player save: " + safe_save)
		_finish()
		return
	_backup(str(game.save_path))
	_backup(str(game.settings_path))
	_active = true
	game._on_settings({"story_mode":false,"muted":true,"reduced_motion":true})
	game.hero.impact.connect(_observe_impact)
	# A bounded watchdog produces evidence even if a future assertion path stalls.
	get_tree().create_timer(100.0).timeout.connect(_watchdog)
	_record("isolated save location", true, safe_save)
	await _frames(3)
	_record("title loaded", game.mode == "title", str(game.mode))
	await _capture("01-title")
	game.ui.show_creator()
	await _frames(3)
	_record("creator opens live preview", game.mode == "creator" and game.preview.visible, str(game.mode))
	var custom: Dictionary = {
		"name": "Ari",
		"pronouns": "ze/zir",
		"affinity": 2,
		"skin": 4,
		"hair": 5,
		"cloak": 4,
		"style": 3,
		"body": 1
	}
	game.ui.current_profile = custom.duplicate(true)
	game.ui.show_creator()
	await _frames(3)
	_record("appearance and custom identity preview", game.profile == custom and int(game.preview.appearance.style) == 3 and int(game.preview.appearance.body)==1, str(game.profile))
	_assert_authored_model(game.preview,"Slender preview")
	await _capture("02-character")
	game.ui.new_game.emit(custom)
	await _frames(3)
	_record("arrival opens on a skippable scene",game.mode=="scene" and not game.hero.enabled,str(game.mode))
	game.skip_scene()
	await _frames(3)
	_record("new journey preserves custom profile", game.mode == "dialogue" and game.hero.profile == custom, str(game.mode))
	_record("arrival pauses gameplay", not game.hero.enabled, "")
	await _assert_modal_input_gating("arrival dialogue")
	var arrival_context: Dictionary=game._dialogue_data.duplicate(true)
	game.open_journal()
	_record("dialogue journal records the conversation",game.mode=="journal" and game._journal_return.get("id","")=="arrival","")
	await _assert_modal_input_gating("conversation journal")
	_route_action("pause")
	_record("journal Escape restores exact conversation",game.mode=="dialogue" and game.current_dialogue=="arrival" and game._dialogue_data==arrival_context and game._journal_return.is_empty(),str(game.current_dialogue))
	game.ui.choice_selected.emit("leave")
	await _frames(3)
	_record("arrival enters gameplay", game.mode == "play" and game.hero.enabled, str(game.mode))
	_record("gameplay activates the camera rig",game.camera_rig.enabled,"")
	var before_move: Vector3 = game.hero.position
	Input.action_press("move_forward")
	await _frames(35)
	Input.action_release("move_forward")
	await _frames(2)
	var moved: float = before_move.distance_to(game.hero.position)
	_record("injected movement input", moved > 1.0, "Moved %.2f world units via Input.action_press" % moved)
	await _capture("03-harbor")
	game.pause_game()
	var paused_health: float = game.hero.health
	var paused_position: Vector3 = game.hero.position
	Input.action_press("move_forward")
	await _frames(8)
	Input.action_release("move_forward")
	_record("pause freezes player", game.mode == "pause" and not game.hero.enabled and game.hero.position.distance_to(paused_position) < 0.01 and game.hero.health == paused_health, "")
	await _assert_modal_input_gating("pause menu")
	game.resume_game()
	_record("resume restores gameplay", game.mode == "play" and game.hero.enabled, "")
	# Teleport only to place the player beside test fixtures.
	_place(Vector3(-5, 0, 10))
	game.interact()
	_record("keeper interaction", game.mode == "dialogue" and game.current_dialogue == "keeper", str(game.current_dialogue))
	game.ui.choice_selected.emit("accept_contract")
	await _frames(2)
	_record("contract spawns investigation encounters", bool(game.flags.get("contract", false)) and game.enemies.size() == load("res://content/island.gd").ENCOUNTERS.reduce(func(sum: int, e: Dictionary) -> int: return sum + 1 + e.get("with",[]).size(), 0), str(game.enemies.size()))
	game.hero.invulnerable = true
	var first = game.enemies[0]
	_place(first.position + Vector3(0, 0, 2.0))
	first.state = "recover"
	first._state_time = 50.0
	var initial_health: float = first.health
	game._on_settings({"reduced_motion":false})
	_impact_samples.clear()
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(20)
	_record("injected melee input damages enemy", first.health < initial_health, "Enemy health %.1f -> %.1f" % [initial_health, float(first.health)])
	var normal_hit: Dictionary = _last_hit_sample()
	_record("normal motion connects real hit feedback", not normal_hit.is_empty() and float(normal_hit.get("time_scale",1.0)) < 1.0 and float(normal_hit.get("camera_impulse",0.0)) > 0.0, str(normal_hit))
	_record("hitstop restores simulation speed", is_equal_approx(Engine.time_scale,1.0) and game.hitstop_until==0, "time_scale="+str(Engine.time_scale))
	_record("impact contrast stays restrained", not normal_hit.is_empty() and float(normal_hit.get("border_alpha",0.0))>0.0 and float(normal_hit.get("border_alpha",1.0))<=0.1201 and float(normal_hit.get("camera_impulse",1.0))<=0.1301, "")
	# Authored melee clips have a longer readable follow-through. Wait for
	# actual recovery before sending a second discrete attack edge.
	for frame: int in range(100):
		if game.hero.attack_timer<=0.0: break
		await _frames(1)
	game._on_settings({"reduced_motion":true})
	_impact_samples.clear()
	_place(first.position+Vector3(0,0,2.0))
	first.state="recover"
	first._state_time=50.0
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(24)
	var reduced_hit: Dictionary = _last_hit_sample()
	_record("reduced motion suppresses real hit impulses", not reduced_hit.is_empty() and is_equal_approx(float(reduced_hit.get("time_scale",0.0)),1.0) and is_zero_approx(float(reduced_hit.get("camera_impulse",1.0))) and is_zero_approx(float(reduced_hit.get("border_alpha",1.0))), str(reduced_hit))
	# Deterministic ability checks use the public gameplay methods.
	game.hero.attack_timer = 0.0
	game.hero.stamina = 100.0
	game.hero.invulnerable = false
	game.hero.hurt_timer = 0.0
	game.hero.perform_dodge()
	var before_dodge_damage: float = game.hero.health
	game.hero.take_damage(20.0, first.position)
	_record("dodge costs stamina and grants invulnerability", game.hero.stamina <= 76.1 and game.hero.health == before_dodge_damage and game.hero.dodge_timer > 0, "")
	await _frames(24)
	game.hero.invulnerable = false
	game.hero.hurt_timer = 0.0
	game.hero.take_damage(30.0, first.position)
	_record("ordinary damage reduces health", game.hero.health < before_dodge_damage, str(game.hero.health))
	game.hero.heal()
	_record("ambrosia waits for hit-reaction recovery",game.hero.potions==3,"No resource consumed by an action that cannot animate")
	await _frames(22)
	game.hero.heal()
	_record("ambrosia heals and consumes a charge", game.hero.health == 100.0 and game.hero.potions == 2, "")
	game.hero.invulnerable = true
	# Clear quest adversaries by their real hit/death pathway; this isn't a balance test.
	for e in game.enemies.duplicate():
		if is_instance_valid(e) and not e.dead:
			e.enabled = true
			e.receive_hit(1000.0, game.hero.position, 0.2)
	await _frames(45)
	for affinity: int in range(3):
		for frame: int in range(60):
			if game.hero.recovery_timer<=0.0: break
			await _frames(1)
		game.hero.profile.affinity = affinity
		game.hero.focus = 100.0
		game.hero.power_timer = 0.0
		game.hero.health = 65.0
		game.hero.cast_power()
		_record("divine gift %d executes" % affinity, game.hero.focus == 65.0 and (affinity != 2 or game.hero.health == 85.0), "focus=%.1f health=%.1f" % [float(game.hero.focus), float(game.hero.health)])
	game.hero.profile.affinity = 2
	game.hero.restore()
	game.hero.invulnerable = true
	var lore_ids: Array[String] = ["camp_letter","iris_message","prophecy"]
	var initial_clue_count: int=game.clue_count()
	var initial_herbs: int=game.herbs
	for lore_id: String in lore_ids:
		var point_exists: bool=Island.POINTS.has(lore_id)
		_record("world contains lore interaction "+lore_id,point_exists,"")
		if not point_exists: continue
		_place(Island.POINTS[lore_id])
		game.interact()
		_record("optional lore interaction "+lore_id,game.mode=="dialogue" and game.current_dialogue==lore_id and bool(game.flags.get("lore_"+lore_id,false)),str(game.nearest_id))
		var entries: Array=Narrative.journal_entries(game.flags)
		_record("lore recorded once in journal "+lore_id,entries.count(Narrative.LORE_ENTRIES[lore_id])==1,"")
		game.ui.toast("This gameplay toast must stay hidden while reading.")
		_record("lore reading suppresses transient toast "+lore_id,not game.ui.toast_panel.visible,"")
		game.ui.choice_selected.emit("leave")
	_record("optional lore does not advance quest gates",game.clue_count()==initial_clue_count and game.herbs==initial_herbs and bool(game.flags.get("contract",false)) and not bool(game.flags.get("truth",false)) and not bool(game.flags.get("oil",false)),"")
	var prophecy_lines: PackedStringArray=Narrative.PROPHECY.strip_edges().split("\n",false)
	var prophecy_dialogue: Dictionary=Narrative.lore("prophecy",game.profile,game.flags)
	_record("prophecy preserves four displayed lines",prophecy_lines.size()==4 and str(prophecy_dialogue.body).begins_with(Narrative.PROPHECY),"lines="+str(prophecy_lines.size()))
	var clue_points: Dictionary = {
		"clue_net": Vector3(-15, 0, 0),
		"clue_bell": Vector3(14, 0, -8),
		"clue_memorial": Vector3(-9, 0, -22)
	}
	for id: String in clue_points:
		_place(clue_points[id] + Vector3(0, 0, 1.0))
		game.interact()
		_record("investigate " + id, bool(game.flags.get(id, false)) and game.mode == "dialogue", str(game.nearest_id))
		if game.clue_count() == 3:
			game.ui.choice_selected.emit("clues_reveal")
			_record("three clues reveal the binding", game.current_dialogue == "clues_complete", str(game.current_dialogue))
		game.ui.choice_selected.emit("leave")
	_record("all three clues persisted", game.clue_count() == 3, str(game.clue_count()))
	for p: Vector3 in [Vector3(7,0,5), Vector3(-18,0,-12)]:
		_place(p)
		game.interact()
	_record("gather two herbs", game.herbs == 2, str(game.herbs))
	game.open_journal()
	_record("journal suspends gameplay", game.mode == "journal" and not game.hero.enabled, "")
	game.ui.craft_requested.emit()
	_record("craft consumes herbs and oils blade", game.herbs == 0 and game.hero.oil_active and bool(game.flags.get("oil", false)), "")
	await _capture("04-journal")
	game.ui.craft_requested.emit()
	_record("oil cannot be crafted twice", game.herbs == 0, str(game.herbs))
	game.resume_game()
	_place(Vector3(-5,0,10))
	game.interact()
	_record("evidence unlocks keeper truth", game.current_dialogue == "keeper_truth", str(game.current_dialogue))
	game.ui.choice_selected.emit("keeper_truth")
	_record("truth unlocks companion conversation", bool(game.flags.get("truth", false)) and game.current_dialogue == "companion", "")
	game.ui.choice_selected.emit("vow_flirt")
	_record("custom pronouns can choose romance", bool(game.flags.get("romance", false)) and bool(game.flags.get("companion", false)), "")
	game.save_game()
	var saved_text: String = FileAccess.get_file_as_string(str(game.save_path))
	var saved_value = JSON.parse_string(saved_text)
	_record("atomic save produces valid data", saved_value is Dictionary and int(saved_value.get("version",0)) == 1, "")
	game.profile.name = "Changed"
	game.flags.clear()
	game.herbs = 99
	game.load_game()
	_record("load restores profile, quest and inventory", game.profile.name == "Ari" and int(game.profile.body)==1 and game.clue_count() == 3 and bool(game.flags.get("romance",false)) and game.herbs == 0 and game.hero.oil_active, "")
	var restored_entries: Array=Narrative.journal_entries(game.flags)
	for lore_id: String in lore_ids:
		_record("saved lore and journal restore "+lore_id,bool(game.flags.get("lore_"+lore_id,false)) and restored_entries.count(Narrative.LORE_ENTRIES[lore_id])==1,"")
	game._on_settings({"muted":true,"story_mode":true,"reduced_motion":true})
	_record("settings persist and mute audio", FileAccess.file_exists(str(game.settings_path)) and bool(game.sound.get("_muted")), "")
	game._on_settings({"muted":false,"story_mode":false,"reduced_motion":true})
	_place(Vector3(2,0,-27.5))
	game.hero.health = 35
	game.hero.potions = 0
	game.interact()
	_record("Moonwell restores supplies", game.hero.health == 100 and game.hero.potions == 3 and game.current_dialogue == "altar", str(game.current_dialogue))
	game.ui.choice_selected.emit("begin_hunt")
	_record("guardian has a narrative introduction", game.current_dialogue == "guardian", str(game.current_dialogue))
	var guardian_context: Dictionary=game._dialogue_data.duplicate(true)
	game.ui.choice_selected.emit("prepare")
	_record("guardian preparation opens its journal context",game.mode=="journal" and game._journal_return.get("id","")=="guardian","")
	game.resume_game()
	_record("preparation returns to guardian before combat",game.mode=="dialogue" and game.current_dialogue=="guardian" and game._dialogue_data==guardian_context and not game.flags.get("hunt_started",false),"")
	game.ui.choice_selected.emit("begin_hunt")
	await _frames(3)
	_record("Thessa wakes before the fight begins",game.mode=="scene" and game.boss.dormant,str(game.mode))
	game.skip_scene()
	await _frames(3)
	_record("boss encounter begins", game.mode == "play" and is_instance_valid(game.boss) and game.boss.kind == "guardian", "")
	await _capture("05-sanctuary")
	game.hero.invulnerable = false
	game.hero.hurt_timer = 0
	game.hero.dodge_timer = 0
	game.hero.take_damage(1000, game.boss.position)
	_record("death shows retry screen", game.mode == "dead" and game.hero.health == 0, str(game.mode))
	game.ui.retry_requested.emit()
	await _frames(3)
	_record("retry keeps discoveries and resets encounter", game.mode == "play" and game.hero.health == 100 and game.clue_count() == 3 and game.boss.health == game.boss.max_health and game.hero.oil_active, "")
	game.hero.invulnerable = true
	game.boss.receive_hit(game.boss.max_health * 0.51,game.hero.position,1.5)
	await _frames(3)
	_record("breaking her chains interrupts the fight",game.mode=="scene",str(game.mode))
	game.skip_scene()
	_record("guardian enters second phase", game.boss.phase == 2 and not game.boss.dead, str(game.boss.phase))
	# Actual actor hit/death signals must carry completion into quest logic.
	game.boss.receive_hit(1000.0, game.hero.position, 0.2)
	await _frames(120)
	_record("guardian defeat opens consequential choice", bool(game.flags.get("boss_defeated",false)) and game.current_dialogue == "guardian_choice", str(game.current_dialogue))
	await _capture("06-final-choice")
	game.ui.choice_selected.emit("spare")
	await _frames(3)
	_record("release plays out before the last words",game.mode=="scene",str(game.mode))
	game.skip_scene()
	await _frames(3)
	_record("release ending", game.mode == "ending" and bool(game.flags.get("spared",false)), str(game.mode))
	await _capture("07-release-ending")
	game.flags.erase("spared")
	game._show_dialogue("guardian_choice")
	game.ui.choice_selected.emit("sever")
	await _frames(3)
	game.skip_scene()
	await _frames(3)
	_record("sever ending", game.mode == "ending" and game.flags.has("spared") and not bool(game.flags.spared), str(game.mode))
	await _capture("08-sever-ending")
	game.return_title()
	game.load_game()
	_record("completed save restores epilogue", game.mode == "ending" and game.flags.has("spared") and not bool(game.flags.spared), "")
	# Exercise the offered keepsake branch without inventing a relationship.
	game.flags.erase("spared")
	game.flags.erase("romance")
	game.flags.erase("companion")
	game.flags.erase("charm")
	game._show_dialogue("companion")
	_record("companion offers an uncommitted keepsake",_choice_available("take_charm"),"")
	game.ui.choice_selected.emit("take_charm")
	_record("keepsake does not imply friendship or romance",game.mode=="play" and game.flags.get("charm",false) and not game.flags.get("companion",false) and not game.flags.get("romance",false),"")
	var keepsake_entries: String="\n".join(Narrative.journal_entries(game.flags,game.profile))
	_record("keepsake journal respects the chosen relationship","A BORROWED LIGHT" in keepsake_entries and not "A SECOND CUP" in keepsake_entries and not "A LIGHTHOUSE" in keepsake_entries,"")
	game._show_dialogue("companion")
	_record("repeat keepsake conversation does not pressure a new vow",not _choice_available("vow_friendship") and not _choice_available("vow_flirt") and _choice_available("leave"),"")
	game.ui.choice_selected.emit("leave")
	# Reset only the relationship fixture to cover the separately offered branch.
	game.flags.erase("charm")
	game._show_dialogue("companion")
	_record("friendship is an explicit offered choice",_choice_available("vow_friendship"),"")
	game.ui.choice_selected.emit("vow_friendship")
	_record("friendship branch stays non-romantic", bool(game.flags.get("companion",false)) and not bool(game.flags.get("romance",false)), "")
	# A valid JSON envelope with an unsupported version exercises the corrupt/
	# incompatible-save path without generating a JSON-parser engine diagnostic.
	game.return_title()
	var valid_fixture: PackedByteArray=FileAccess.get_file_as_bytes(str(game.save_path))
	var corrupt_fixture: FileAccess=FileAccess.open(str(game.save_path),FileAccess.WRITE)
	if corrupt_fixture:
		corrupt_fixture.store_string(JSON.stringify({"version":999,"profile":null}))
		corrupt_fixture.close()
	game.load_game()
	await get_tree().process_frame
	_record("invalid save shows a visible title-screen error",game.mode=="title" and game.ui.current_screen=="title" and game.ui.toast_panel.visible and "could not be read" in game.ui.toast_label.text,str(game.ui.toast_label.text))
	var restored_fixture: FileAccess=FileAccess.open(str(game.save_path),FileAccess.WRITE)
	if restored_fixture:
		restored_fixture.store_buffer(valid_fixture)
		restored_fixture.close()
	_test_save_validation(valid_fixture)
	_test_optional_preparation()
	_finish()

func _route_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action=action
	event.pressed=true
	game._unhandled_input(event)

func _assert_modal_input_gating(label: String) -> void:
	var position_before: Vector3=game.hero.position
	var focus_before: float=game.hero.focus
	var potions_before: int=game.hero.potions
	var yaw_before: float=game.camera_rig.yaw
	var pitch_before: float=game.camera_rig.pitch
	var sight_before: bool=game.sight
	var mode_before: String=game.mode
	var mouse := InputEventMouseMotion.new()
	mouse.relative=Vector2(100,50)
	game._unhandled_input(mouse)
	var stick := InputEventJoypadMotion.new()
	stick.axis=JOY_AXIS_RIGHT_X
	stick.axis_value=1.0
	game._unhandled_input(stick)
	_route_action("sight")
	_route_action("interact")
	for action: String in ["move_forward","attack","dodge","power","heal"]:
		Input.action_press(action)
	await _frames(5)
	for action: String in ["move_forward","attack","dodge","power","heal"]:
		Input.action_release(action)
	await _frames(2)
	_record(label+" blocks movement and combat",game.hero.position.is_equal_approx(position_before) and game.hero.focus==focus_before and game.hero.potions==potions_before and not game.hero.attack_pending and game.hero.dodge_timer<=0.0 and game.mode==mode_before,"")
	_record(label+" blocks gameplay look and interaction",not game.camera_rig.enabled and is_equal_approx(game.camera_rig.yaw,yaw_before) and is_equal_approx(game.camera_rig.pitch,pitch_before) and game.sight==sight_before,"")

func _choice_available(id: String) -> bool:
	for choice: Dictionary in game._dialogue_data.get("choices",[]):
		if str(choice.id)==id: return true
	return false

func _write_fixture(text: String) -> bool:
	var file:=FileAccess.open(str(game.save_path),FileAccess.WRITE)
	if file==null: return false
	file.store_string(text)
	file.close()
	return true

func _adventure_snapshot() -> Dictionary:
	var enemy_ids: Array=[]
	for enemy in game.enemies:
		if is_instance_valid(enemy): enemy_ids.append(enemy.get_instance_id())
	return {"profile":game.profile.duplicate(true),"flags":game.flags.duplicate(true),"herbs":game.herbs,"elapsed":game.elapsed,"position":game.hero.position,"checkpoint":game.checkpoint,"health":game.hero.health,"potions":game.hero.potions,"mode":game.mode,"dialogue":game.current_dialogue,"generation":game._adventure_generation,"enemies":enemy_ids}

func _test_save_validation(valid_fixture: PackedByteArray) -> void:
	var invalid_cases: Dictionary={
		"truncated JSON":"{\"version\":1,",
		"array root":"[]",
		"null root":"null",
		"wrong version":JSON.stringify({"version":2}),
		"non-object profile":JSON.stringify({"version":1,"profile":[]}),
		"non-object flags":JSON.stringify({"version":1,"flags":[]}),
		"non-boolean quest flag":JSON.stringify({"version":1,"flags":{"contract":"true"}}),
		"non-text identity":JSON.stringify({"version":1,"profile":{"name":42}}),
		"non-text pronouns":JSON.stringify({"version":1,"profile":{"pronouns":null}}),
		"non-numeric appearance":JSON.stringify({"version":1,"profile":{"affinity":"Tide"}}),
		"non-numeric body choice":JSON.stringify({"version":1,"profile":{"body":"slender"}}),
		"short position":JSON.stringify({"version":1,"position":[0,1]}),
		"non-numeric position":JSON.stringify({"version":1,"position":[0,"north",18]}),
		"non-array checkpoint":JSON.stringify({"version":1,"checkpoint":{}}),
		"non-numeric health":JSON.stringify({"version":1,"health":true}),
		"non-numeric supplies":JSON.stringify({"version":1,"potions":"three"})
	}
	for label: String in invalid_cases:
		var before: Dictionary=_adventure_snapshot()
		var written: bool=_write_fixture(invalid_cases[label])
		game.load_game()
		_record("reject "+label+" without changing adventure",written and _adventure_snapshot()==before and game.ui.toast_panel.visible,"Rejected before state mutation")
	var extreme: Dictionary={"version":1,"profile":{"name":"   ","pronouns":" ze/zir ","affinity":-3,"skin":99,"hair":99,"cloak":-2,"style":99,"body":99},"flags":{},"health":0,"potions":999,"herbs":99,"elapsed":-100,"position":[99,-99,-99],"checkpoint":[-99,99,99]}
	_write_fixture(JSON.stringify(extreme))
	game.load_game()
	_record("valid save clamps actor bounds and supplies",game.hero.position.is_equal_approx(game._surface_position(Vector3(28,0,-54))) and game.checkpoint==Vector3(-28,12,28) and game.hero.health==1 and game.hero.potions==3 and game.herbs==3 and game.elapsed==0,"")
	_record("valid save normalizes identity and appearance",game.profile.name==game._default_profile().name and game.profile.pronouns=="ze/zir" and game.profile.affinity==0 and game.profile.skin==5 and game.profile.hair==5 and game.profile.cloak==0 and game.profile.style==3 and game.profile.body==1,"")
	var legacy: Dictionary=JSON.parse_string(valid_fixture.get_string_from_utf8())
	legacy.profile.erase("body")
	_write_fixture(JSON.stringify(legacy))
	game.load_game()
	_record("legacy version-one save defaults to Broad body",game.profile.body==0 and game.hero.profile.body==0 and game.hero.visual.appearance.body==0 and game.profile.name==legacy.profile.name,"Missing body field is migrated without changing other identity fields")
	_assert_authored_model(game.hero.visual,"Broad loaded hero")
	var long_identity: Dictionary=SaveCodec.read_text(JSON.stringify({"version":1,"profile":{"name":"N".repeat(80),"pronouns":"p".repeat(80)}}),game._default_profile())
	_record("save identity lengths are bounded",str(long_identity.profile.name).length()==28 and str(long_identity.profile.pronouns).length()==40,"")
	# Loading from a suspended conversation must discard its old continuation.
	_write_fixture(valid_fixture.get_string_from_utf8())
	game._show_dialogue("echo")
	game.ui.choice_selected.emit("prepare")
	game.sight=true
	game.load_game()
	_record("load clears stale dialogue journal and sight",game.mode=="play" and game._journal_return.is_empty() and game._dialogue_data.is_empty() and game.current_dialogue.is_empty() and not game.sight and game.camera_rig.enabled,"")

func _test_optional_preparation() -> void:
	# Deliberately prepare a quest fixture; combat balance is tested by route_test.
	game._clear_enemies()
	game.flags={"contract":true,"clue_net":true,"clue_bell":true,"clue_memorial":true,"truth":true}
	game.herbs=0
	game.hero.oil_active=false
	var gathering: Dictionary=game.objective()
	_record("gathering objective calls preparation optional","Optional" in str(gathering.detail) and "Moonwell" in str(gathering.detail),str(gathering.detail))
	game.herbs=2
	var brewing: Dictionary=game.objective()
	_record("brewing objective preserves alternate entrance","Optional" in str(brewing.detail) and brewing.target==Island.POINTS.altar,str(brewing.detail))
	_place(Island.POINTS.altar)
	game.interact()
	_record("Moonwell offers entrance without oil",game.current_dialogue=="altar" and _choice_available("begin_hunt") and not game.flags.get("oil",false),"")
	game.ui.choice_selected.emit("begin_hunt")
	game.ui.choice_selected.emit("begin_hunt")
	game.skip_scene()
	_record("unprepared player can begin the guardian encounter",game.mode=="play" and game.flags.get("hunt_started",false) and is_instance_valid(game.boss) and not game.boss.dead and not game.hero.oil_active,"")

func _assert_authored_model(visual: Node3D, label: String) -> void:
	var has_rig: bool=bool(visual.get("using_authored_rig")) and is_instance_valid(visual.get("skeleton")) and is_instance_valid(visual.get("animation_player"))
	var skinned_surfaces: int=0
	if has_rig:
		for node: Node in visual.model.find_children("*","MeshInstance3D",true,false):
			var mesh:=node as MeshInstance3D
			if mesh.skin!=null and mesh.mesh!=null:
				skinned_surfaces+=mesh.mesh.get_surface_count()
	_record(label+" uses an authored skinned skeleton",has_rig and visual.skeleton.get_bone_count()>20 and skinned_surfaces>0,"skinned surfaces="+str(skinned_surfaces))
	if not has_rig: return
	var profile: Dictionary=visual.appearance.duplicate(true)
	var rig: Skeleton3D=visual.skeleton
	var player: AnimationPlayer=visual.animation_player
	var complete: bool=true
	for action: String in ["idle","walk","run","attack","dodge","death"]:
		var clip: StringName=visual._clip(action)
		complete=complete and not clip.is_empty() and player.has_animation(clip) and player.get_animation(clip).get_track_count()>0
	_record(label+" has authored movement and action clips",complete,"bones=%d authored clips=%d" % [rig.get_bone_count(),player.get_animation_list().size()])
	visual.set_movement(Vector3.ZERO)
	for frame: int in range(24): visual.animate(0.016,0.0,false)
	var before: Array[Transform3D]=[]
	for bone: int in range(rig.get_bone_count()): before.append(rig.get_bone_pose(bone))
	var model_transform: Transform3D=visual.model.transform
	visual.play_action("attack",0)
	for frame: int in range(12): visual.animate(0.016,0.0,false)
	var changed: int=0
	for bone: int in range(rig.get_bone_count()):
		if not before[bone].is_equal_approx(rig.get_bone_pose(bone)): changed+=1
	_record(label+" attack animates the real bone poses",visual.current_animation==visual._clip("attack",0) and changed>3,"changed bones="+str(changed))
	visual.play_action("revive")
	visual.set_movement(Vector3(0,0,-5))
	for frame: int in range(48): visual.animate(0.016,5.0,false)
	_record(label+" selects run without moving the visual root",visual.current_animation==visual._clip("run") and visual.model.transform.is_equal_approx(model_transform),str(visual.current_animation))
	visual.play_action("death")
	for frame: int in range(80): visual.animate(0.016,0.0,false)
	var death_persists: bool=visual.current_action=="death" and visual.current_animation==visual._clip("death")
	visual.play_action("revive")
	var expected_idle: StringName=visual._clip("idle" if visual.weapon_visible else "idle_unarmed")
	_record(label+" death holds and revive restores idle",death_persists and visual.current_action.is_empty() and visual.current_animation==expected_idle,"expected="+str(expected_idle))
	visual.configure(profile)
	visual.set_movement(Vector3.ZERO)
	for frame: int in range(48): visual.animate(0.016,0.0,false)

func _observe_impact(kind: String, strength: float, _at: Vector3) -> void:
	var alpha: float=0.0
	if is_instance_valid(game.ui._impact_border):
		alpha=game.ui._impact_border.modulate.a
	_impact_samples.append({"kind":kind,"strength":strength,"time_scale":Engine.time_scale,"camera_impulse":game.camera_impulse,"border_alpha":alpha})

func _last_hit_sample() -> Dictionary:
	for i: int in range(_impact_samples.size()-1,-1,-1):
		if _impact_samples[i].kind=="hit":
			return _impact_samples[i]
	return {}

func _place(at: Vector3) -> void:
	if game.mode != "play":
		game._set_mode("play")
		game.ui.show_hud(game.profile)
	game.hero.position = game._surface_position(at) + Vector3(0,0.12,0)
	game.hero.velocity = Vector3.ZERO
	game._update_camera(0.01,true)
	game._update_interactions()

func _frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().physics_frame

func _record(name: String, passed: bool, detail: String) -> void:
	checks.append({"name":name,"passed":passed,"detail":detail})
	print(("PASS " if passed else "FAIL ") + name + (" — " + detail if not detail.is_empty() else ""))

func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(28)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	if picture == null or picture.is_empty():
		_record("capture " + name,false,"Viewport returned no pixels.")
		return
	var path: String = output_dir.path_join(name + ".png")
	var result: Error = picture.save_png(path)
	_record("capture " + name,result == OK,error_string(result))
	if result == OK:
		captures.append(path)

func _backup(path: String) -> void:
	_backups[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null

func _restore() -> void:
	if not _active:
		return
	_active = false
	if is_instance_valid(game):
		game._set_mode("title")
	for path: String in _backups:
		var bytes = _backups[path]
		if bytes == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		else:
			var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
			if file:
				file.store_buffer(bytes)
				file.close()
		if FileAccess.file_exists(path+".tmp"):
			DirAccess.remove_absolute(path+".tmp")

func _watchdog() -> void:
	if finished:
		return
	_record("bounded harness timeout",false,"No completion within 100 seconds.")
	_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	for action: String in ["attack","move_forward","move_back","move_left","move_right","dodge","power","heal"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	_restore()
	var failed: int = 0
	for check: Dictionary in checks:
		if not bool(check.passed):
			failed += 1
	var report: Dictionary = {
		"engine":Engine.get_version_info(),
		"renderer":DisplayServer.get_name(),
		"elapsed_ms":Time.get_ticks_msec()-started_at,
		"passed":checks.size()-failed,
		"failed":failed,
		"checks":checks,
		"captures":captures,
		"scope":"Actual game scene integration; injected input for movement and melee; teleports for quest fixture access; deterministic damage for encounter completion. This is not human difficulty evaluation or complete navigation verification."
	}
	var file: FileAccess = FileAccess.open(output_dir.path_join("adventure-test-report.json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
	print("SALTBOUND_TEST_RESULT " + JSON.stringify({"passed":checks.size()-failed,"failed":failed,"screenshots":captures.size()}))
	if is_instance_valid(game) and is_instance_valid(game.sound):
		game.sound.shutdown()
	# Audio playback stops on the mixer thread. Uncapped/fixed-step runs can
	# drain two game frames before that thread observes the release.
	var audio_drain_until: int=Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<audio_drain_until:
		await get_tree().process_frame
	get_tree().quit(0 if failed == 0 else 1)

func _exit_tree() -> void:
	_restore()
