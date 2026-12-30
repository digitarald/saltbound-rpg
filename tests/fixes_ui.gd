extends SceneTree
## Isolated UI input/layout regressions. No real game, saves or settings are instantiated.
const UI = preload("res://scripts/interface.gd")
const Main = preload("res://scripts/main.gd")
const Story = preload("res://content/story.gd")
class Router extends Node:
	var ui
	var journal_data:Dictionary = {}
	var samples: Array[String] = []
	func cue(value: String) -> void:
		samples.append(value)
	func _unhandled_input(event:InputEvent)->void:
		if event.is_action_pressed("ui_cancel"):
			if ui.handle_cancel():get_viewport().set_input_as_handled()
			elif ui.current_screen in ["journal","pause"]:ui.resume_requested.emit()
		elif event.is_action_pressed("journal") and ui.current_screen == "hud":
			ui.show_journal(journal_data)
var ui
var router:Router
var checks:Array=[]
var new_profiles:Array=[]
var choices:Array=[]
var retries:=0
func _initialize()->void:call_deferred("run")
func frames(count:int=4)->void:
	for i in count:await process_frame
func check(label:String,ok:bool,detail:Variant="")->void:
	checks.append({"name":label,"passed":ok,"detail":str(detail)})
	print(("PASS " if ok else "FAIL ")+label+": "+str(detail))
func focused():return root.gui_get_focus_owner()
func focus_text()->String:
	var f=focused()
	return "null" if f==null else str(f.get_class())+":"+str(f.get("text"))
func joy(button:int)->void:
	ui.set_input_device(true)
	var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=true
	Input.parse_input_event(e);await frames(2)
	e=InputEventJoypadButton.new();e.button_index=button;e.pressed=false
	Input.parse_input_event(e);await frames(2)
func axis(value:float)->void:
	var e:=InputEventJoypadMotion.new();e.axis=JOY_AXIS_RIGHT_Y;e.axis_value=value
	Input.parse_input_event(e);await frames(2)
func key(code:int)->void:
	ui.set_input_device(false)
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true
	Input.parse_input_event(e);await frames(2)
	e=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=false
	Input.parse_input_event(e);await frames(2)
func find_text(node:Node,text:String):
	if (node is Label or node is Button) and str(node.text).contains(text):return node
	for child in node.get_children():
		var f=find_text(child,text)
		if f!=null:return f
	return null
func controls(node:Node)->Array:
	var result:Array=[]
	if node is Control and node.is_visible_in_tree():result.append(node)
	for child in node.get_children():result.append_array(controls(child))
	return result

func check_audio_settings() -> void:
	router.add_to_group("soundscape")
	ui.has_recordings = true
	ui.show_title(false)
	await frames()
	check("opening a page keeps automatic focus silent", router.samples.is_empty(), router.samples)
	await joy(JOY_BUTTON_DPAD_DOWN)
	await joy(JOY_BUTTON_A)
	check("intentional navigation and activation each sound once", ui.current_screen == "settings" and router.samples == ["ui_focus","ui_confirm"], router.samples)
	if ui.current_screen != "settings":
		return
	router.samples.clear()
	var saved: Array[Dictionary] = []
	ui.settings_changed.connect(func(value: Dictionary): saved.append(value))
	var levels := {"voice_volume":.65, "music_volume":.25, "ambience_volume":.4, "effects_volume":.5}
	for channel: String in levels:
		var slider := ui.overlay.find_child(channel, true, false) as HSlider
		var expected := .85 if channel == "voice_volume" else .8
		check(channel + " starts at its default and ignores wheel scrolling", slider != null and is_equal_approx(slider.value, expected) and not slider.scrollable)
		if slider != null:
			slider.grab_focus()
			slider.value = levels[channel]
	check("mix edits are saved without sound effects", saved.size() == levels.size() and router.samples.is_empty(), router.samples)
	ui.show_hud(ui.current_profile)
	ui.show_pause()
	await frames()
	for channel: String in levels:
		var slider := ui.overlay.find_child(channel, true, false) as HSlider
		check(channel + " survives reopening in pause", slider != null and is_equal_approx(slider.value, levels[channel]) and not saved.is_empty() and is_equal_approx(saved.back()[channel], levels[channel]))
	check("rebuilding the mixer leaves focus silent", router.samples.is_empty(), router.samples)

func run()->void:
	root.size=Vector2i(1440,900)
	var input_owner=Main.new()
	input_owner._setup_input()
	input_owner.free()
	router=Router.new();root.add_child(router)
	ui=UI.new();root.add_child(ui);router.ui=ui
	ui.settings.reduced_motion=true
	ui.new_game.connect(func(p):
		new_profiles.append(p)
		ui.show_hud(p)
		var d=Story.intro(p)
		ui.show_dialogue(d.speaker,d.body,d.choices))
	ui.choice_selected.connect(func(id):choices.append(id);ui.show_hud(ui.current_profile))
	ui.resume_requested.connect(func():ui.show_hud(ui.current_profile))
	ui.retry_requested.connect(func():retries+=1;ui.show_hud(ui.current_profile))
	ui.title_requested.connect(func():ui.show_title(false))
	router.journal_data={"entries":Story.journal_entries({"contract":true,"truth":true,"lore_camp_letter":true,"lore_iris_message":true,"lore_prophecy":true},ui.current_profile),"clues":Story.CLUES.map(func(c):return c.body),"herbs":2,"recipe_available":true}
	ui.show_title(false);await frames()
	check("title establishes initial focus",focused()!=null,focus_text())
	await joy(JOY_BUTTON_A)
	check("raw controller A enters creator",ui.current_screen=="creator",ui.current_screen)
	check("creator starts on editable name",focused()==ui.name_input,focus_text())
	var visited:Array=[]
	for i in 32:
		if focused()!=null and focused().name=="BeginAdventure":break
		await joy(JOY_BUTTON_DPAD_DOWN)
		visited.append(focus_text())
	check("D-pad traverses creator to Begin",focused()!=null and focused().name=="BeginAdventure",visited)
	await joy(JOY_BUTTON_A)
	check("controller starts default-name adventure",new_profiles.size()==1 and new_profiles[0].name=="Rowan",new_profiles.size())
	check("arrival dialogue initially focused",ui.current_screen=="dialogue" and focused() is Button,focus_text())
	await joy(JOY_BUTTON_A)
	check("controller accepts arrival and enters play",ui.current_screen=="hud" and choices.size()==1,choices)
	await joy(JOY_BUTTON_BACK)
	check("controller View opens journal",ui.current_screen=="journal",ui.current_screen)
	check("journal Return has initial focus",focused() is Button and str(focused().text).begins_with("Return"),focus_text())
	var pane=ui._scroll_panes[0]
	await axis(.8)
	for i in 20:ui._process(.016)
	await axis(0.0)
	check("right stick scrolls journal prose",pane.scroll_vertical>50,pane.scroll_vertical)
	var prior:int=pane.scroll_vertical
	await key(KEY_PAGEDOWN)
	check("Page Down scrolls journal from button focus",pane.scroll_vertical>prior,pane.scroll_vertical)
	await joy(JOY_BUTTON_BACK)
	check("controller View closes journal",ui.current_screen=="hud",ui.current_screen)
	ui.show_death();await frames()
	check("Retry initially selected",str(focused().text).contains("Try again"),focus_text())
	await joy(JOY_BUTTON_A)
	check("controller retries after death",retries==1 and ui.current_screen=="hud",retries)
	ui.show_ending("The unbound shore", "A remembered ending. ".repeat(300));await frames()
	check("ending return initially selected",focused() is Button,focus_text())
	pane=ui._scroll_panes[0]
	await key(KEY_PAGEDOWN)
	check("ending text keyboard scrolls",pane.scroll_vertical>0,pane.scroll_vertical)
	ui.set_voice_state(true,true,true)
	await joy(JOY_BUTTON_DPAD_LEFT)
	await joy(JOY_BUTTON_LEFT_SHOULDER)
	await key(KEY_X)
	check("ending replay and skip preserve the selected dawn scene", focused() == find_text(ui.screen,"Meet Ione at dawn"), focus_text())
	await key(KEY_T)
	check("ending subtitles can be hidden without losing the dawn choice", not pane.visible and not ui._prose_hint.visible and ui._voice_row.visible and focused() == find_text(ui.screen,"Meet Ione at dawn"))
	ui.set_voice_state(true,false,true,true)
	check("natural completion leaves subtitles off", not pane.visible and not ui._voice_cc.disabled)
	await joy(JOY_BUTTON_Y)
	check("controller can reveal the full ending after playback", pane.visible and ui._prose_hint.visible and ui._voice_cc.button_pressed)
	await joy(JOY_BUTTON_DPAD_RIGHT)
	await joy(JOY_BUTTON_A)
	check("controller returns from ending to title",ui.current_screen=="title",ui.current_screen)
	# Final-start confirmation leaves the existing save intact until explicit replace.
	ui.show_title(true);await frames()
	await joy(JOY_BUTTON_DPAD_DOWN);await joy(JOY_BUTTON_A)
	check("new journey with save enters creator",ui.current_screen=="creator",ui.current_screen)
	find_text(ui.root,"Step into the story").grab_focus()
	await joy(JOY_BUTTON_A)
	check("existing save requires final explicit replacement",ui.current_screen=="overwrite" and new_profiles.size()==1,ui.current_screen)
	await joy(JOY_BUTTON_B)
	check("controller B cancels replacement and restores Begin focus",ui.current_screen=="creator" and focused().name=="BeginAdventure",focus_text())
	await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_DPAD_DOWN)
	print("REPLACE FOCUS ",focus_text())
	await joy(JOY_BUTTON_A)
	check("explicit replacement emits exactly one new adventure",new_profiles.size()==2 and ui.current_screen=="dialogue",new_profiles.size())
	# Same conversation returns to the choice that opened the journal.
	var d=Story.dialogue("altar",ui.current_profile,{})
	ui.show_dialogue(d.speaker,d.body,d.choices);await frames()
	await joy(JOY_BUTTON_DPAD_DOWN)
	var prior_choice:String=str(focused().get_meta("focus_key",""))
	print("PRIOR CHOICE ",prior_choice," ",focus_text())
	ui.show_journal(router.journal_data);await frames()
	ui.show_dialogue(d.speaker,d.body,d.choices);await frames()
	check("journal return restores conversation choice",str(focused().get_meta("focus_key",""))==prior_choice and prior_choice=="choice:prepare",focus_text())
	# A played conversation remains navigable while a performer speaks.
	var performances: Array = []
	ui.voice_skip_requested.connect(func(): performances.append("skip"))
	ui.voice_replay_requested.connect(func(): performances.append("replay"))
	ui.show_hud(ui.current_profile)
	var script := "At the quay.\n\n".repeat(20) + "They smile. “Stay.”"
	ui.show_dialogue("IONE · AT THE QUAY", script, d.choices)
	ui.set_voice_state(true,true,true)
	await frames()
	var reply := focused() as Button
	pane = ui._scroll_panes[0]
	ui.set_voice_progress("Ione", .9, "Stay.")
	await frames()
	check("speaker and reading position follow a quoted line", ui._voice_speaker.text == "Ione" and pane.scroll_vertical > 0 and not ui.hud.visible, pane.scroll_vertical)
	await key(KEY_PAGEUP)
	prior = pane.scroll_vertical
	ui.set_voice_progress("Narrator", .95, "They smile.")
	await frames()
	check("spoken handoff respects manual reading position", pane.scroll_vertical == prior, pane.scroll_vertical)
	await key(KEY_X)
	await key(KEY_R)
	await joy(JOY_BUTTON_RIGHT_SHOULDER)
	await joy(JOY_BUTTON_LEFT_SHOULDER)
	check("voice shortcuts never advance the conversation", performances == ["skip","replay","skip","replay"] and focused() == reply and pane.scroll_vertical == 0, performances)
	ui._voice_replay.grab_focus()
	await joy(JOY_BUTTON_A)
	check("replay returns focus to the original response", focused() == reply and performances.size() == 5, focus_text())
	var saved_subtitles: Array = []
	ui.settings_changed.connect(func(value: Dictionary): saved_subtitles.append(value.subtitles))
	ui._voice_cc.grab_focus()
	await joy(JOY_BUTTON_A)
	check("CC saves a hidden transcript and restores response focus", saved_subtitles == [false] and not pane.visible and not ui._prose_hint.visible and focused() == reply, saved_subtitles)
	ui.set_voice_progress("Ione", .9, "Stay.")
	await key(KEY_PAGEDOWN)
	check("hidden prose ignores scrolling and keeps the speaker and AI disclosure", pane.scroll_vertical == 0 and ui._voice_speaker.text == "Ione" and ui._voice_caption.is_visible_in_tree())
	await key(KEY_T)
	check("restoring subtitles follows the current line", pane.visible and pane.scroll_vertical > 0 and saved_subtitles == [false,true], pane.scroll_vertical)
	await joy(JOY_BUTTON_Y)
	ui.set_voice_state(true,false,false)
	check("mute forces the text on without overriding the preference", pane.visible and ui._voice_cc.disabled and not ui.settings.subtitles)
	ui.set_voice_state(true,true,true)
	check("unmuting restores the subtitle preference", not pane.visible)
	ui.set_voice_state(true,false,true)
	check("skipping reveals the text", pane.visible and not ui.settings.subtitles)
	ui.set_voice_state(true,true,true)
	ui.set_voice_state(false,false,false)
	await key(KEY_R)
	await key(KEY_T)
	check("unrecorded text stays readable and ignores shortcuts", pane.visible and not ui._voice_row.visible and not ui.settings.subtitles and performances.size() == 5)
	ui.settings.subtitles = true
	# Shared typography and bounds at desktop and shorter browser logical viewports.
	root.content_scale_size=Vector2i.ZERO
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	for viewport:Vector2i in [Vector2i(1440,900),Vector2i(1440,868),Vector2i(1024,768)]:
		root.size=viewport
		await frames(4)
		print("LAYOUT VIEWPORT ",root.get_visible_rect())
		for large:bool in [false,true]:
			ui.settings.large_text=large
			ui.show_title(false);ui.show_creator();await frames(8)
			var base:int=22 if large else 18
			check("name font scales "+str(viewport)+str(large),ui.name_input.get_theme_font_size("font_size")==base,ui.name_input.get_theme_font_size("font_size"))
			var options:Array=controls(ui.root).filter(func(c):return c is OptionButton)
			check("option fonts scale "+str(viewport)+str(large),options.all(func(c):return c.get_theme_font_size("font_size")==base),options.size())
			check("creator Begin stays within viewport "+str(viewport)+str(large),root.get_visible_rect().encloses(find_text(ui.root,"Step into the story").get_global_rect()),find_text(ui.root,"Step into the story").get_global_rect())
			var reading_hints:Array=controls(ui.screen).filter(func(c):return c.has_meta("reading_hint"))
			check("creator reading hint fits "+str(viewport)+str(large),not reading_hints.is_empty() and reading_hints.all(func(c):return root.get_visible_rect().encloses(c.get_global_rect())),reading_hints.map(func(c):return str(c.get_global_rect())))
			check("creator Return stays within viewport "+str(viewport)+str(large),root.get_visible_rect().encloses(find_text(ui.root,"Return to title").get_global_rect()),find_text(ui.root,"Return to title").get_global_rect())
			ui.show_hud(ui.current_profile)
			d=Story.dialogue("keeper_truth",ui.current_profile,{})
			ui.show_dialogue(d.speaker,d.body,d.choices)
			ui.set_voice_state(true,true,true)
			ui.set_voice_progress("Ione",.05,d.body.get_slice("\n\n",0))
			await frames(8)
			var choice_button=find_text(ui.root,"We'll give her the choice")
			check("dialogue choice scales "+str(viewport)+str(large),choice_button.get_theme_font_size("font_size")== (19 if large else 16),choice_button.get_theme_font_size("font_size"))
			check("dialogue panel fits "+str(viewport)+str(large),root.get_visible_rect().encloses(ui._dialogue_panel.get_global_rect()),ui._dialogue_panel.get_global_rect())
			check("all dialogue choices fit "+str(viewport)+str(large),controls(ui.overlay).filter(func(c):return c is Button).all(func(c):return root.get_visible_rect().encloses(c.get_global_rect())),"full choice hit rectangles")
			var choice_rect: Rect2 = choice_button.get_global_rect()
			await joy(JOY_BUTTON_Y)
			check("hiding subtitles keeps replies in place "+str(viewport)+str(large),not ui._prose.visible and choice_button.get_global_rect() == choice_rect and ui._voice_cc.get_global_rect().end.x < choice_rect.position.x,ui._voice_cc.get_global_rect())
			await joy(JOY_BUTTON_Y)
			ui._apply_text_scale(ui.root);ui._apply_text_scale(ui.root)
			check("repeated scale is idempotent "+str(viewport)+str(large),choice_button.get_theme_font_size("font_size")== (19 if large else 16),choice_button.get_theme_font_size("font_size"))
			ui.show_journal(router.journal_data);await frames(8)
			check("journal controls fit "+str(viewport)+str(large),controls(ui.overlay).filter(func(c):return c is Button).all(func(c):return root.get_visible_rect().encloses(c.get_global_rect())),"full button hit rectangles")
			ui.show_ending("The unbound shore", "Ending prose. ".repeat(100))
			ui.set_voice_state(true,true,true)
			await frames(8)
			check("ending return fits "+str(viewport)+str(large),root.get_visible_rect().encloses(find_text(ui.root,"Return to the beginning").get_global_rect()),find_text(ui.root,"Return to the beginning").get_global_rect())
	# Device hints update without rebuilding gameplay or changing focus.
	ui.show_hud(ui.current_profile);ui.update_hud({"potions":2,"clues":1})
	ui.set_prompt("E  ·  Talk to Ione")
	ui.set_input_device(true)
	check("controller interaction glyph",ui.prompt_label.text=="B  ·  Talk to Ione",ui.prompt_label.text)
	check("controller HUD resource glyphs",ui.supply_label.text.contains("D-pad ↑") and ui.supply_label.text.contains("Y  "),ui.supply_label.text)
	ui.set_input_device(false)
	check("keyboard prompt restores",ui.prompt_label.text=="E  ·  Talk to Ione",ui.prompt_label.text)
	await check_audio_settings()
	var failures=checks.filter(func(c):return not c.passed)
	var f=FileAccess.open("res://.build/test-results/v1.3/ui/fixes-ui.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"passed":checks.size()-failures.size(),"failed":failures.size()},"\t"));f.close()
	print("UI CHECKS ",checks.size()-failures.size(),"/",checks.size())
	ui.queue_free();router.queue_free();await frames(4)
	quit(0 if failures.is_empty() else 1)
