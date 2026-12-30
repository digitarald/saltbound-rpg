extends SceneTree
## Progression/persistence and director input regressions; isolated fixtures only.
const Main = preload("res://scripts/main.gd")
const Story = preload("res://content/story.gd")
var checks: Array = []
var backups: Dictionary = {}
var game: Node3D
var output_dir: String

func _initialize() -> void:
	call_deferred("run_smoke" if "--smoketest" in OS.get_cmdline_user_args() else "run")

func run_smoke() -> void:
	var expected := ProjectSettings.globalize_path("res://.build/test-results/v1.3/smoke")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--test-output="):
			expected = argument.trim_prefix("--test-output=")
	DirAccess.make_dir_recursive_absolute(expected)
	var fixture_path := expected.path_join("smoke-settings.json")
	backup(fixture_path)
	var fixture := FileAccess.open(fixture_path,FileAccess.WRITE)
	fixture.store_string(JSON.stringify({"muted":true,"story_mode":true}))
	fixture.close()
	game = Main.new()
	root.add_child(game)
	check(game.save_path==expected.path_join("smoke-save.json"),"smoke save path isolated before ready")
	check(game.settings_path==fixture_path,"smoke settings path isolated before ready")
	check(game.settings.muted and game.settings.story_mode,"startup reads only supplied smoke settings")
	var failed := 0
	for item: Dictionary in checks:
		if not item.passed: failed += 1
	var f := FileAccess.open(expected.path_join("isolation.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks.size(),"passed":checks.size()-failed,"assertions":checks},"\t"))
	f.close()
	print("SMOKE_ISOLATION ",JSON.stringify({"checks":checks.size(),"passed":checks.size()-failed,"failed":failed}))
	restore_files()
	game.sound.shutdown()
	var drain_until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<drain_until: await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)

func check(ok: bool, label: String, observed: Variant = null) -> void:
	checks.append({"passed":ok,"label":label,"observed":observed})
	if not ok: push_error(label+" "+str(observed))

func backup(path: String) -> void:
	backups[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null

func restore_files() -> void:
	for path: String in backups:
		if backups[path] == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		else:
			var f:=FileAccess.open(path,FileAccess.WRITE)
			f.store_buffer(backups[path])
			f.close()

func has_button(action: String, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button: return true
	return false

func has_key(action: String, key: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev.keycode == key or ev.physical_keycode == key): return true
	return false

func route_b() -> void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=JOY_BUTTON_B
	ev.pressed=true
	game._unhandled_input(ev)

func run() -> void:
	output_dir=ProjectSettings.globalize_path("res://.build/test-results/v1.3/story")
	DirAccess.make_dir_recursive_absolute(output_dir)
	game=Main.new()
	game.save_path=output_dir.path_join("fixes-save.json")
	game.settings_path=output_dir.path_join("fixes-settings.json")
	for path: String in [game.save_path,game.save_path+".tmp",game.settings_path]: backup(path)
	root.add_child(game)
	await process_frame
	check(has_button("sprint",JOY_BUTTON_LEFT_STICK) and has_key("sprint",KEY_SHIFT),"sprint works on L3 and Shift")
	check(has_key("walk_toggle",KEY_V),"keyboard walk toggle mapped to V")
	check(has_button("ui_accept",JOY_BUTTON_A) and has_key("ui_accept",KEY_ENTER),"controller A preserves keyboard accept")
	check(has_button("ui_cancel",JOY_BUTTON_B) and has_key("ui_cancel",KEY_ESCAPE),"controller B preserves keyboard cancel")
	var before_accept: int=InputMap.action_get_events("ui_accept").size()
	game._setup_input()
	check(InputMap.action_get_events("ui_accept").size()==before_accept,"input setup does not duplicate menu bindings")

	var identity: Dictionary=game._default_profile()
	identity.name="Ari"
	identity.pronouns="ze/zir"
	identity.body=1
	game.start_new(identity)
	game.skip_scene()
	game._on_choice("leave")
	game.hero.health=23.0
	game.hero.potions=0
	game.save_game()
	game.load_game()
	check(game.hero.health==23.0 and game.hero.potions==0,"ordinary exploration continues with saved resources")
	check(game.profile.pronouns=="ze/zir" and game.profile.body==1,"version-1 profile identity preserved")

	game._read_lore("iris_message")
	var initial_entries: Array=Story.journal_entries(game.flags,game.profile)
	check(initial_entries.has(Story.LORE_ENTRIES.iris_message) and not initial_entries.has(Story.IRIS_MESSAGE_AFTER_TRUTH),"early Iris recap contains only early conversation")
	check(not bool(game.flags.get("lore_iris_after_truth",false)),"early Iris read does not grant planning knowledge")
	game._on_choice("leave")

	game.flags.merge({"contract":true,"clue_net":true,"clue_bell":true,"clue_memorial":true,"wraith_0":true,"wraith_1":true,"wraith_2":true,"wraith_3":true,"oil":true},true)
	game.hero.oil_active=true
	game.hero.position=Main.MOONWELL_CHECKPOINT
	game._update_interactions()
	game.interact()
	check(game.current_dialogue=="altar" and not game.flags.get("truth",false),"real Moonwell interaction allows supported no-truth route")
	check(game.checkpoint==Main.MOONWELL_CHECKPOINT,"Moonwell checkpoint clears new physical rim")
	game._on_choice("begin_hunt")
	check(game.current_dialogue=="guardian","Moonwell leads to guardian introduction")
	game._on_choice("begin_hunt")
	game.skip_scene()
	check(game.mode=="play" and is_instance_valid(game.boss),"guardian encounter starts from offered choices")
	game.hero.health=23.0
	game.hero.potions=0
	game.hero.stamina=12.0
	game.hero.focus=9.0
	game.boss.health=120.0
	game.pause_game()
	game.load_game()
	check(game.hero.health==100.0 and game.hero.potions==3 and game.hero.stamina==100.0 and game.hero.focus==100.0,"continued hunt restores player resources with restarted boss")
	check(game.boss.health==game.boss.max_health and game.hero.position==game.checkpoint,"continued hunt resets both sides at checkpoint")
	check(game.hero.oil_active and game.flags.oil and game.clue_count()==3,"continued hunt preserves preparation and evidence")

	game.boss.receive_hit(10000.0,game.hero.position,0.0)
	await create_timer(2.0).timeout
	check(game.current_dialogue=="guardian_choice" and game.flags.boss_defeated,"victory reaches unresolved final choice")
	game._on_choice("leave")
	check(game.objective().target==game.World.POINTS.keeper,"missing-truth exit points to Ione")
	game.hero.position=Vector3(0,0,-44)
	game.hero.health=61.0
	game.save_game()
	game.load_game()
	await process_frame
	await process_frame
	check(is_instance_valid(game.boss) and game.boss.dead and not game.boss.enabled,"unresolved final-choice actor restored nonhostile")
	check(game.boss._collision.disabled and not game.boss._telegraph.visible,"restored defeated actor has no collider or telegraph")
	check(is_zero_approx(game.boss.visual.position.y) and is_zero_approx(game.boss.visual.rotation.x) and game.boss._body.current_action=="yield","restored defeated actor has settled pose")
	check(game.hero.health==61.0 and not game.transition_busy,"loading settled victory does not replay rewards or delayed transition")
	var defeat_signals: Array[int]=[0]
	game.boss.defeated.connect(func(_enemy: Node) -> void: defeat_signals[0]+=1)
	game.boss.restore_defeated()
	game.boss.restore_defeated()
	check(defeat_signals[0]==0,"defeated reconstruction is idempotent and emits no defeat signal")
	game._update_interactions()
	check(game.nearest_id=="guardian" and not game._near_enemy(),"restored final-choice actor is interactive but not an enemy threat")
	game.interact()
	check(game.current_dialogue=="guardian_choice","restored actor opens decision dialogue")
	game._on_choice("leave")
	game.hero.position=game.World.POINTS.keeper
	game._update_interactions()
	game.interact()
	check(game.current_dialogue=="keeper_truth","missing-truth route reaches Ione revelation")
	game._on_choice("keeper_truth")
	game._on_choice("take_charm")
	check(game.objective().target==Main.Island.GUARDIAN+Vector3(0,0,1),"objective returns to Thessa after learning truth")
	check(game.flags.charm and not game.flags.get("companion",false) and not game.flags.get("romance",false),"uncommitted keepsake remains independent of relationship")
	check(Story.journal_entries(game.flags,game.profile).has(Story.LORE_ENTRIES.iris_message),"learning truth alone does not rewrite an earlier Iris conversation")
	game._read_lore("iris_message")
	check(game.flags.lore_iris_after_truth and Story.journal_entries(game.flags,game.profile).has(Story.IRIS_MESSAGE_AFTER_TRUTH),"post-truth Iris call updates its single journal recap")
	check(not Story.journal_entries(game.flags,game.profile).has(Story.LORE_ENTRIES.iris_message),"updated Iris recap replaces rather than duplicates early recap")
	game._on_choice("leave")
	game.save_game()
	game.load_game()
	check(game.flags.lore_iris_after_truth and Story.journal_entries(game.flags,game.profile).has(Story.IRIS_MESSAGE_AFTER_TRUTH),"Iris conversation state persists in version-1 save")

	game.hero.position=game.World.POINTS.keeper
	game._update_interactions()
	game.pause_game()
	route_b()
	check(game.mode=="play" and game.current_dialogue.is_empty(),"B closes pause without reopening nearby interaction")
	route_b()
	check(game.mode=="dialogue" and game.current_dialogue=="keeper" and "IONE" in str(game._dialogue_data.speaker),"B still interacts normally during play")
	var preserved: Dictionary=game._dialogue_data.duplicate(true)
	game.open_journal()
	route_b()
	check(game.mode=="dialogue" and game._dialogue_data==preserved,"B leaves journal for exact previous dialogue once")
	route_b()
	check(game.mode=="play" and game.current_dialogue.is_empty(),"B closes dialogue without falling through to Interact")

	game.return_title()
	game.ui.show_creator()
	check(game.mode=="creator","creator preview sets director mode")
	route_b()
	check(game.mode=="title" and game.ui.current_screen=="title","B exits creator through UI cancellation API")
	game.ui._show_title_settings(true)
	route_b()
	check(game.mode=="title" and game.ui.current_screen=="title","B exits title settings through UI cancellation API")

	# Legacy Moonwell checkpoint/position migrate out of its new collider.
	var legacy: Dictionary={"version":1,"profile":identity,"flags":{},"position":[2,0,-27],"checkpoint":[2,0,-27],"health":42,"potions":1}
	var fixture:=FileAccess.open(game.save_path,FileAccess.WRITE)
	fixture.store_string(JSON.stringify(legacy))
	fixture.close()
	game.load_game()
	check(game.checkpoint==Main.MOONWELL_CHECKPOINT and game.hero.position==Main.MOONWELL_CHECKPOINT,"legacy Moonwell save point migrates safely")
	check(game.hero.health==42.0 and game.hero.potions==1,"legacy migration preserves ordinary exploration resources")

	var failed:=0
	for item: Dictionary in checks:
		if not item.passed: failed+=1
	var report: Dictionary={"checks":checks.size(),"passed":checks.size()-failed,"failed":failed,"assertions":checks}
	var file:=FileAccess.open(output_dir.path_join("fixes.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("STORY_FIXES ",JSON.stringify({"checks":checks.size(),"passed":checks.size()-failed,"failed":failed}))
	restore_files()
	game.sound.shutdown()
	var drain_until:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<drain_until: await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed==0 else 1)

func _finalize() -> void:
	restore_files()
