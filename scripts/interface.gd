extends CanvasLayer
## Responsive interface for Saltbound. Inter / Zilla Slab are bundled under OFL.
signal new_game(profile: Dictionary)
signal continue_game
signal choice_selected(id: String)
signal pause_requested
signal resume_requested
signal journal_requested
signal craft_requested
signal retry_requested
signal title_requested
signal wake_requested
signal settings_changed(settings: Dictionary)
signal preview_changed(profile: Dictionary)
signal voice_replay_requested
signal voice_skip_requested

const INK := Color("#071c28")
const PANEL := Color(0.025, 0.085, 0.115, 0.95)
const PAPER := Color("#f0ead9")
const GOLD := Color("#d7b776")
const MUTED := Color("#9bb5b9")
const TEAL := Color("#79d5c9")
const CORAL := Color("#df9082")
const Defaults = preload("res://content/defaults.gd")
const Story = preload("res://content/story.gd")
const CHARACTER = preload("res://scripts/character_visual.gd")
const SKIN_COLORS = CHARACTER.SKINS
const HAIR_COLORS = CHARACTER.HAIRS
const CLOAK_COLORS = CHARACTER.CLOAKS
const BODY_FONT = preload("res://assets/fonts/Inter-Regular.ttf")
const TITLE_FONT = preload("res://assets/fonts/ZillaSlab-Regular.ttf")

var root: Control
var screen: Control
var hud: Control
var overlay: Control
var toast_layer: Control
var toast_label: Label
var toast_panel: PanelContainer
var toast_timer: float = 0.0
var prompt_label: Label
var prompt_panel: PanelContainer
var objective_label: Label
var objective_detail_label: Label
var location_label: Label
var supply_label: Label
var oil_label: Label
var clue_label: Label
var health_bar: ProgressBar
var stamina_bar: ProgressBar
var focus_bar: ProgressBar
var health_value: Label
var boss_panel: VBoxContainer
var boss_name_label: Label
var boss_bar: ProgressBar
var current_screen := ""
var current_profile: Dictionary = Defaults.PROFILE.duplicate(true)
var settings: Dictionary = Defaults.SETTINGS.duplicate(true)
var gift_buttons: Array[Button] = []
var gift_description: Label
var preview_name: Label
var preview_gift: Label
var name_input: LineEdit
var pronoun_input: LineEdit
var last_hud_data: Dictionary = {}
var _toast_tween: Tween
var _dialogue_choices: Array = []
var _title_has_save: bool = false
var _feedback_layer: Control
var _impact_border: Panel
var _impact_tween: Tween
var _health_tween: Tween
var _focus_tween: Tween
var _impact_cooldown: float = 0.0
var _chapter_panel: PanelContainer
var _chapter_kicker: Label
var _chapter_title: Label
var _chapter_tween: Tween
var controller_active := false
var _navigation_frame := -1
var _hovered_button: BaseButton
var _controls_label: Label
var _raw_prompt := ""
var _scroll_panes: Array[ScrollContainer] = []
var _scroll_axis := 0.0
var _scroll_remainder := 0.0
var _creator_focus: Control
var _pending_profile: Dictionary = {}
var _modal_focus_memory: Dictionary = {}
var _last_dialogue_key := ""
var _journal_scroll := 0
var _dialogue_panel: PanelContainer
var _voice_row: HBoxContainer
var has_recordings := false
var _voice_caption: Label
var _voice_replay: Button
var _voice_skip: Button
var _voice_cc: Button
var _voice_track: TideTrack
var _voice_speaker: Label
var _voice_segment := ""
var _voice_reading := false
var _prose: ScrollContainer
var _prose_hint: Label
var _paragraphs: Array[Label] = []
var _active_paragraph := -1
var _manual_scroll := false
var _reading_offset := 0
var _follow_motion: Tween
var _choice_hint: Label
var _response_focus: Button

# A glint along a fine tide line marks the playhead, including on a silent pause.
class TideTrack extends Control:
	var progress := 0.0
	func _draw() -> void:
		var y := size.y * .5
		var x := lerpf(4.0, size.x - 4.0, progress)
		draw_line(Vector2(4, y), Vector2(size.x - 4, y), Color("#475b5d"), 1.0)
		draw_line(Vector2(4, y), Vector2(x, y), Color("#dbbc7f"), 1.5)
		var point := Vector2(x, y)
		draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 5, point + Vector2.RIGHT * 3,
			point + Vector2.DOWN * 5, point + Vector2.LEFT * 3]), Color("#f7d996"))

class Sigil extends Control:
	var color: Color = Color("#d7b776")
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.36
		draw_arc(c, r, 0.0, TAU, 80, Color(color, 0.50), 1.0, true)
		draw_arc(c, r * 0.78, 0.14, PI - 0.14, 35, color, 1.2, true)
		draw_arc(c, r * 0.78, PI + 0.14, TAU - 0.14, 35, color, 1.2, true)
		draw_line(c + Vector2(0, -r * 1.2), c + Vector2(0, r * 1.2), color, 1.2, true)
		for i in range(3):
			var yy: float = c.y - r * 0.30 + float(i) * r * 0.30
			var pts := PackedVector2Array()
			for k in range(25):
				var xx: float = -r * 0.53 + float(k) / 24.0 * r * 1.06
				pts.append(Vector2(c.x + xx, yy + sin(float(k) / 24.0 * TAU) * r * 0.1))
			draw_polyline(pts, color, 1.5, true)
		draw_circle(c + Vector2(0, -r * 1.2), 2.5, color)
		draw_circle(c + Vector2(0, r * 1.2), 2.5, color)

class RouteMap extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var land := PackedVector2Array([
			Vector2(w * .43, h * .04), Vector2(w * .68, h * .15),
			Vector2(w * .72, h * .35), Vector2(w * .9, h * .53),
			Vector2(w * .7, h * .75), Vector2(w * .58, h * .98),
			Vector2(w * .26, h * .9), Vector2(w * .12, h * .66),
			Vector2(w * .3, h * .4), Vector2(w * .28, h * .18)])
		draw_colored_polygon(land, Color("#163b43"))
		var outline := land.duplicate()
		outline.append(land[0])
		draw_polyline(outline, Color("#40656a"), 1.0, true)
		var p := PackedVector2Array([Vector2(w*.48,h*.86),Vector2(w*.42,h*.67),Vector2(w*.39,h*.49),Vector2(w*.59,h*.39),Vector2(w*.46,h*.25),Vector2(w*.5,h*.13)])
		draw_polyline(p, Color("#7f805e"), 1.5, true)
		for i in range(p.size()):
			draw_circle(p[i], 3.5, Color("#d7b776"))
			draw_arc(p[i], 7.0, 0.0, TAU, 24, Color(0.84,0.72,0.46,0.32), 1.0, true)

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.name = "SaltboundUI"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.resized.connect(_layout_dialogue)
	var theme := Theme.new()
	theme.default_font = BODY_FONT
	theme.default_font_size = 18
	root.theme = theme
	get_viewport().gui_focus_changed.connect(_ui_focus)
	_build_toast()
	_build_feedback()

# Only a real navigation event can sound the next focus change. Showing a new
# page, restoring a reply or dragging a slider should leave the mix alone.
func _track_navigation(event: InputEvent) -> void:
	_navigation_frame = -1
	if current_screen == "hud":
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]:
			if event.is_action_pressed(action):
				_navigation_frame = Engine.get_process_frames()
				break

func _ui_focus(control: Control) -> void:
	if _navigation_frame != Engine.get_process_frames() or not is_instance_valid(control):
		return
	if not root.is_ancestor_of(control) or (control is BaseButton and control.disabled):
		return
	_navigation_frame = -1
	get_tree().call_group("soundscape", "cue", "ui_focus")

func _ui_confirm() -> void:
	_navigation_frame = -1
	get_tree().call_group("soundscape", "cue", "ui_confirm")

func _button_sounds(button: BaseButton) -> void:
	# mouse_entered alone also fires when the page changes under a still pointer.
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask == 0 and not event.relative.is_zero_approx():
			if _hovered_button != button and not button.disabled:
				_hovered_button = button
				get_tree().call_group("soundscape", "cue", "ui_focus"))
	button.mouse_exited.connect(func() -> void:
		if _hovered_button == button: _hovered_button = null)
	if button is OptionButton:
		button.item_selected.connect(func(_index: int) -> void: _ui_confirm())
	else:
		button.pressed.connect(_ui_confirm)

func _input(event: InputEvent) -> void:
	_track_navigation(event)
	if current_screen in ["dialogue", "ending"] and _voice_input(event):
		get_viewport().set_input_as_handled()
		return
	# Reading panes have a dedicated scroll route; left stick/D-pad still navigate.
	if current_screen in ["creator", "dialogue", "journal", "settings", "pause", "ending"]:
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_Y:
			_scroll_axis = event.axis_value if absf(event.axis_value) > 0.22 else 0.0
			if not _scroll_panes.is_empty():
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_page_down") or event.is_action_pressed("ui_page_up"):
			_scroll_reading(1.0 if event.is_action_pressed("ui_page_down") else -1.0, true)
			get_viewport().set_input_as_handled()
			return
	if current_screen == "journal" and InputMap.has_action("journal") and event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
		return
	if not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if current_screen == "dialogue" and key.keycode >= KEY_1 and key.keycode <= KEY_9:
		var index: int = int(key.keycode - KEY_1)
		if index < _dialogue_choices.size():
			get_viewport().set_input_as_handled()
			_ui_confirm()
			choice_selected.emit(str(_dialogue_choices[index].get("id", "leave")))
	elif current_screen == "journal" and key.keycode in [KEY_TAB, KEY_I]:
		get_viewport().set_input_as_handled()
		resume_requested.emit()
	elif current_screen in ["settings", "creator", "overwrite"] and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		handle_cancel()

func handle_cancel() -> bool:
	match current_screen:
		"overwrite":
			_cancel_new_game()
		"settings":
			show_title(_title_has_save)
		"creator":
			title_requested.emit()
		_:
			return false
	return true

func set_input_device(controller: bool) -> void:
	if controller_active == controller:
		return
	controller_active = controller
	if not controller:
		_scroll_axis = 0.0
	if is_instance_valid(hud):
		update_hud(last_hud_data)
	if is_instance_valid(_controls_label):
		_controls_label.text = _control_hint()
	set_prompt(_raw_prompt)
	_refresh_device_labels(root)
	_update_reading_controls()

func device_text(text: String) -> String:
	if not controller_active:
		return text
	for pair in [["WASD", "Left stick"], ["Tab / Esc", "View / Menu"], ["[Esc]", "[B]"], ["[Tab", "[View"], ["Tab", "View"], ["[Q]", "[LB]"], ["[E]", "[B]"], ["E  ·", "B  ·"], ["Q  ·", "LB  ·"], ["E talk", "B talk"], ["Q divine sight", "LB divine sight"], ["Q reveals", "LB reveals"], ["E investigates", "B investigates"], ["press E", "press B"], ["X turns aside", "RB turns aside"], ["T locks on", "R3 locks on"]]:
		text = text.replace(pair[0], pair[1])
	return text

func _device_label(text: String, size_px: int = 12, color: Color = MUTED) -> Label:
	var label := _body(device_text(text), size_px, color)
	label.set_meta("device_text", text)
	return label

func _refresh_device_labels(node: Node) -> void:
	if node is Label and node.has_meta("controls_help"):
		node.text = _controls_help()
	elif node is Label and node.has_meta("reading_hint"):
		node.text = "Right stick  ·  Scroll text" if controller_active else "Page Up / Down  ·  Scroll text"
	elif (node is Label or node is Button) and node.has_meta("device_text"):
		node.text = device_text(str(node.get_meta("device_text")))
	for child in node.get_children():
		_refresh_device_labels(child)

func _controls_help() -> String:
	if controller_active:
		return "Left stick  Move · Right stick  Look · L3  Sprint\nX  Strike · A  Dodge · RB  Parry · Y  Gift · D-pad ↑  Ambrosia\nR3  Lock on (flick right stick to switch) · B  Interact / Return · LB  Divine sight · View  Journal · Menu  Pause\nMenus: D-pad  Select · A  Confirm · Right stick  Scroll text"
	return "Mouse  Look · Wheel  Camera distance\nWASD  Move · V  Walk / jog · Shift  Sprint\nSpace  Dodge · X / G  Parry · T  Lock on (flick mouse to switch)\nClick / J / F  Sword · R / right click  Gift\nC  Ambrosia · E  Interact · Q  Sight · Tab / I  Journal · Esc  Pause\nMenus: arrows / Tab  Select · Enter  Confirm · Page Up / Down  Read"

func _control_hint() -> String:
	return "Left stick  Move   L3  Sprint   X  Strike   A  Dodge   RB  Parry   R3  Lock   Y  Gift   LB  Sight   Menu  Pause" if controller_active else "WASD  Move   V  Walk / jog   Shift  Sprint   Click  Strike   Space  Dodge   X  Parry   T  Lock   R  Gift   Q  Sight   Esc  Pause"

func _register_scroll(scroll: ScrollContainer) -> void:
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_ALL
	scroll.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD, 3, 2))
	_scroll_panes.append(scroll)

func _scroll_reading(amount: float, page: bool = false) -> void:
	for scroll in _scroll_panes:
		if is_instance_valid(scroll) and scroll.is_visible_in_tree():
			if scroll == _prose:
				_take_over_scroll()
			var pixels := maxf(60.0, scroll.size.y * 0.8) if page else 400.0
			_scroll_remainder += amount * pixels
			var whole_pixels := int(_scroll_remainder)
			_scroll_remainder -= whole_pixels
			scroll.scroll_vertical += whole_pixels
			return

func _reading_hint(parent: Node) -> void:
	parent.add_child(_device_label("Page Up / Down  ·  Scroll text", 11, MUTED))
	var label := parent.get_child(parent.get_child_count() - 1)
	label.set_meta("reading_hint", true)
	if controller_active:
		label.text = "Right stick  ·  Scroll text"

func _remember_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and not current_screen.is_empty():
		_modal_focus_memory[current_screen] = str(focused.get_meta("focus_key", ""))


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func _process(delta: float) -> void:
	if absf(_scroll_axis) > 0.22:
		_scroll_reading(_scroll_axis * delta)
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and is_instance_valid(toast_panel):
			if bool(settings.get("reduced_motion", false)):
				toast_panel.visible = false
			else:
				_toast_tween = create_tween()
				_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.3)
				_toast_tween.tween_callback(func() -> void: toast_panel.visible = false)

func _full(parent: Node, mouse: int = Control.MOUSE_FILTER_IGNORE) -> Control:
	var c := Control.new()
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = mouse
	return c

func _reset_screen(kind: String, keep_hud: bool = false) -> void:
	_remember_focus()
	_scroll_panes.clear()
	_scroll_axis = 0.0
	_dismiss_transients()
	current_screen = kind
	if is_instance_valid(screen):
		root.remove_child(screen)
		screen.queue_free()
	if is_instance_valid(overlay):
		root.remove_child(overlay)
		overlay.queue_free()
		overlay = null
	if not keep_hud and is_instance_valid(hud):
		root.remove_child(hud)
		hud.queue_free()
		hud = null
	screen = _full(root)
	root.move_child(toast_layer, root.get_child_count() - 1)

func _label(text: String, size_px: int = 18, color: Color = PAPER, serif: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", TITLE_FONT if serif else BODY_FONT)
	_text_size(l, size_px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _body(text: String, size_px: int = 18, color: Color = PAPER) -> Label:
	var l := _label(text, size_px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _eyebrow(text: String) -> Label:
	return _label(text.to_upper(), 12, GOLD)

func _style(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 3, pad: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

func _panel(parent: Node, background: Color = PANEL, padding: int = 24, border: Color = Color(0.7,0.63,0.43,0.35)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(background, border, 3, padding))
	parent.add_child(p)
	return p

func _shadowed(label: Label) -> Label:
	# Free-standing text stays readable over bright sky without a plate.
	label.add_theme_color_override("font_shadow_color",Color(0,.02,.03,.55))
	label.add_theme_constant_override("shadow_offset_x",0)
	label.add_theme_constant_override("shadow_offset_y",1)
	label.add_theme_constant_override("shadow_outline_size",4)
	label.add_theme_color_override("font_outline_color",Color(.004,.022,.034,.62))
	label.add_theme_constant_override("outline_size",3)
	return label

## Darkens the top of the frame so HUD text never fights a bright sky.
func _top_veil(height: float, strength: float) -> TextureRect:
	var ink := Color(.004,.022,.034,strength)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0,.55,1.0])
	g.colors = PackedColorArray([ink,Color(ink,strength*.55),Color(ink,0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = g
	texture.width = 4
	texture.height = 128
	texture.fill_to = Vector2(0,1)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_right = 1.0
	rect.offset_bottom = height
	return rect

func _scrim(parent: Control, corner: Vector2, extent: Vector2, focus: Vector2) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(.004,.022,.034,.66),Color(.004,.022,.034,.30),Color(.004,.022,.034,0.0)])
	g.offsets = PackedFloat32Array([0.0,.5,1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = g
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = focus
	texture.fill_to = Vector2(1.0-focus.x,focus.y)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.anchor_left = corner.x
	rect.anchor_right = corner.x
	rect.offset_left = -extent.x*corner.x
	rect.offset_right = extent.x*(1.0-corner.x)
	rect.offset_bottom = extent.y

func _hud_plate(parent: Node, padding: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	var plate := _style(Color(0.022, 0.065, 0.09, 0.88), Color(0.67, 0.64, 0.49, 0.30), 8, padding)
	plate.shadow_color = Color(0.0, 0.015, 0.025, 0.20)
	plate.shadow_size = 5
	p.add_theme_stylebox_override("panel", plate)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _vbox(parent: Node, spacing: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", spacing)
	parent.add_child(v)
	return v

func _hbox(parent: Node, spacing: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", spacing)
	parent.add_child(h)
	return h

func _spacer(parent: Node, height: float = 12.0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func _line(parent: Node) -> void:
	var l := HSeparator.new()
	var s := StyleBoxLine.new()
	s.color = Color(0.84,0.72,0.46,0.28)
	s.thickness = 1
	l.add_theme_stylebox_override("separator", s)
	parent.add_child(l)

func _button(text: String, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = device_text(text)
	b.set_meta("device_text", text)
	b.custom_minimum_size.y = 47
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_text_size(b, 17)
	b.add_theme_color_override("font_color", INK if primary else PAPER)
	b.add_theme_color_override("font_hover_color", INK if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", INK if primary else TEAL)
	b.add_theme_color_override("font_disabled_color", Color("#647779"))
	b.add_theme_stylebox_override("normal", _style(GOLD if primary else Color(0.10,0.19,0.23,0.75), GOLD if primary else Color(0.52,0.63,0.63,0.28), 3, 13))
	b.add_theme_stylebox_override("hover", _style(Color("#edd29a") if primary else Color("#173d46"), Color("#e9d6ac"), 3, 13))
	b.add_theme_stylebox_override("pressed", _style(Color("#ac925e") if primary else Color("#0a292f"), GOLD, 3, 13))
	b.add_theme_stylebox_override("disabled", _style(Color("#12272f"), Color("#31444a"), 3, 13))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, PAPER, 3, 2))
	_button_sounds(b)
	b.pressed.connect(callback)
	return b

func _gradient(parent: Node, left_color: Color, right_color: Color) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([left_color, right_color])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 512
	tex.height = 4
	tex.fill_from = Vector2(0,0)
	tex.fill_to = Vector2(1,0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _fade_in(c: Control) -> void:
	if bool(settings.get("reduced_motion", false)):
		return
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.38)

func show_title(has_save: bool) -> void:
	_title_has_save = has_save
	_reset_screen("title")
	_gradient(screen, Color(0.010,0.035,0.055,0.86), Color(0.015,0.06,0.08,0.0))
	var margin := MarginContainer.new()
	screen.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 32)
	var column := _vbox(margin, 8)
	var brand := _hbox(column)
	var sigil := Sigil.new()
	sigil.custom_minimum_size = Vector2(68,68)
	brand.add_child(sigil)
	var brand_words := _vbox(brand, 4)
	brand_words.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_words.add_child(_eyebrow("An unofficial Camp Half-Blood adventure"))
	brand_words.add_child(_label("A promise beneath the water.", 16, MUTED))
	_spacer(column, 12, true)
	column.add_child(_shadowed(_label("SALTBOUND", 104, PAPER, true)))
	column.add_child(_shadowed(_label("T H E   N I N T H   T I D E", 24, GOLD)))
	_spacer(column, 12)
	var premise := _body("The sea has kept its promise.\nSomeone else has broken theirs.", 22, PAPER)
	premise.custom_minimum_size.x = 500
	column.add_child(premise)
	_spacer(column, 16)
	var actions := _vbox(column, 10)
	actions.custom_minimum_size.x = 300
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var first_button: Button
	if has_save:
		first_button = _button("Continue your story  →", func() -> void: continue_game.emit(), true)
		actions.add_child(first_button)
		actions.add_child(_button("Begin a new journey", show_creator))
	else:
		first_button = _button("Begin your journey  →", show_creator, true)
		actions.add_child(first_button)
	actions.add_child(_button("Settings & controls", func() -> void: _show_title_settings(has_save)))
	_spacer(column, 20, true)
	column.add_child(_label("EXPLORE  /  INVESTIGATE  /  CHOOSE", 12, MUTED))
	column.add_child(_label("A complete short adventure · Headphones recommended", 13, MUTED))
	var stamp := _label("NACRE\n38° 09′ N   ·   24° 01′ E", 12, Color(0.85,0.87,0.8,0.65))
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.add_child(stamp)
	stamp.anchor_left = 1.0
	stamp.anchor_right = 1.0
	stamp.anchor_top = 1.0
	stamp.anchor_bottom = 1.0
	stamp.offset_left = -340
	stamp.offset_right = -56
	stamp.offset_top = -74
	stamp.offset_bottom = -28
	_fade_in(column)
	first_button.grab_focus()

func show_creator() -> void:
	current_profile["body"] = clampi(int(current_profile.get("body",0)),0,1)
	_reset_screen("creator")
	_gradient(screen, Color(0.015,0.055,0.075,0.99), Color(0.015,0.055,0.075,0.0))
	var frame := MarginContainer.new()
	screen.add_child(frame)
	frame.anchor_right = 0.48
	frame.anchor_bottom = 1.0
	frame.offset_left = 44
	frame.offset_top = 26
	frame.offset_right = -12
	frame.offset_bottom = -24
	var column := _vbox(frame, 10)
	column.add_child(_eyebrow("Your divine legacy"))
	var creator_heading := _label("Who will you become?", 38, PAPER, true)
	creator_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(creator_heading)
	column.add_child(_body("Camp Half-Blood taught you what you are.\nNow choose who you become.", 15, MUTED))
	_reading_hint(column)
	var scroll := ScrollContainer.new()
	_register_scroll(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var form := _vbox(scroll, 11)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer(form, 5)
	var row := _hbox(form, 12)
	var name_col := _vbox(row, 5)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_child(_eyebrow("Your name"))
	name_input = _text_input(str(current_profile["name"]))
	name_input.max_length = 24
	name_col.add_child(name_input)
	name_input.text_changed.connect(func(value: String) -> void:
		current_profile["name"] = value.strip_edges()
		_update_preview())
	var pronoun_col := _vbox(row, 5)
	pronoun_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pronoun_col.add_child(_eyebrow("Your pronouns"))
	pronoun_input = _text_input(str(current_profile["pronouns"]))
	pronoun_input.max_length = 32
	pronoun_input.placeholder_text = "Any pronouns"
	pronoun_col.add_child(pronoun_input)
	pronoun_input.text_changed.connect(func(value: String) -> void:
		current_profile["pronouns"] = value.strip_edges()
		_update_preview())
	var pronoun_choices := _hbox(form, 7)
	for pronouns in ["they/them", "she/her", "he/him"]:
		var p: String = pronouns
		var b := _button(p, func() -> void:
			current_profile["pronouns"] = p
			pronoun_input.text = p
			_update_preview())
		b.custom_minimum_size.y = 32
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text_size(b, 13)
		pronoun_choices.add_child(b)
	_line(form)
	_swatch_row(form, "Complexion", "skin", SKIN_COLORS)
	_swatch_row(form, "Hair", "hair", HAIR_COLORS)
	_swatch_row(form, "Clothing", "cloak", CLOAK_COLORS)
	var hair_row := _hbox(form, 12)
	var style_label := _eyebrow("Hair style")
	style_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hair_row.add_child(style_label)
	var styles := OptionButton.new()
	_button_sounds(styles)
	_text_size(styles, 18)
	styles.custom_minimum_size = Vector2(190, 38)
	styles.add_item("Side part")
	styles.add_item("Long")
	styles.add_item("Buns")
	styles.add_item("Cropped")
	styles.selected = int(current_profile["style"])
	styles.add_theme_stylebox_override("normal", _style(Color("#14313c"), Color("#476168"), 3, 8))
	styles.add_theme_color_override("font_color", PAPER)
	styles.item_selected.connect(func(index: int) -> void:
		current_profile["style"] = index
		_update_preview())
	hair_row.add_child(styles)
	var body_row := _hbox(form,12)
	var body_label := _eyebrow("Body shape")
	body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_child(body_label)
	var body_shapes := OptionButton.new()
	_button_sounds(body_shapes)
	_text_size(body_shapes, 18)
	body_shapes.custom_minimum_size = Vector2(190,38)
	body_shapes.add_item("Broad")
	body_shapes.add_item("Slender")
	body_shapes.selected = int(current_profile["body"])
	body_shapes.add_theme_stylebox_override("normal",_style(Color("#14313c"),Color("#476168"),3,8))
	body_shapes.add_theme_color_override("font_color",PAPER)
	body_shapes.item_selected.connect(func(index: int) -> void:
		current_profile["body"] = index
		_update_preview())
	body_row.add_child(body_shapes)
	_line(form)
	form.add_child(_eyebrow("Choose your divine gift"))
	var gifts := _hbox(form, 8)
	gift_buttons.clear()
	for i in range(3):
		var index: int = i
		var b := _button(str(Story.gift(i).parentage) + "\n" + str(Story.gift(i).name), func() -> void:
			current_profile["affinity"] = index
			_update_gift()
			_update_preview())
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gifts.add_child(b)
		gift_buttons.append(b)
	gift_description = _body("", 15, MUTED)
	gift_description.custom_minimum_size.y = 61
	form.add_child(gift_description)
	_update_gift()
	_spacer(form, 4)
	form.add_child(_body("Appearance and identity never limit your abilities, relationships, or choices.", 12, MUTED))
	var begin := _button("Step into the story  →", _request_new_game, true)
	begin.name = "BeginAdventure"
	column.add_child(begin)
	column.add_child(_button("←  Return to title", func() -> void: title_requested.emit()))
	var preview_plate := _hud_plate(screen, 16)
	preview_plate.anchor_left = 0.55
	preview_plate.anchor_right = 0.94
	preview_plate.anchor_top = 0.79
	preview_plate.anchor_bottom = 0.95
	var preview_info := _vbox(preview_plate, 6)
	_ignore_mouse(preview_plate)
	preview_name = _label("", 39, PAPER, true)
	preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_info.add_child(preview_name)
	preview_gift = _body("", 15, GOLD)
	preview_gift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_info.add_child(preview_gift)
	var welcome := _label("Every shore is a beginning.", 14, MUTED)
	welcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_info.add_child(welcome)
	_update_preview()
	_fade_in(column)
	name_input.grab_focus()

func _request_new_game() -> void:
	if str(current_profile["name"]).strip_edges().is_empty():
		current_profile["name"] = "Rowan"
	if str(current_profile["pronouns"]).strip_edges().is_empty():
		current_profile["pronouns"] = "any pronouns"
	if not _title_has_save:
		new_game.emit(current_profile.duplicate(true))
		return
	_pending_profile = current_profile.duplicate(true)
	_creator_focus = get_viewport().gui_get_focus_owner()
	current_screen = "overwrite"
	var c := _center_panel(530, .70)
	c.add_child(_eyebrow("One adventure at a time"))
	c.add_child(_label("Begin a new story?", 32, PAPER, true))
	c.add_child(_body("Starting this journey replaces your saved adventure. Your character is ready; you can also return and continue your existing story.", 17, PAPER))
	var keep := _button("Keep my saved adventure", _cancel_new_game, true)
	c.add_child(keep)
	var replace := _button("Replace save and begin", func() -> void:
		_title_has_save = false
		new_game.emit(_pending_profile.duplicate(true))
		_pending_profile.clear())
	c.add_child(replace)
	_focus_column([keep, replace])
	keep.grab_focus()

func _cancel_new_game() -> void:
	_background_focus(screen, false)
	_pending_profile.clear()
	if is_instance_valid(overlay):
		root.remove_child(overlay)
		overlay.queue_free()
		overlay = null
	current_screen = "creator"
	_scroll_panes.clear()
	_find_reading_panes(screen)
	if is_instance_valid(_creator_focus):
		_creator_focus.grab_focus()
	else:
		name_input.grab_focus()

func _focus_column(buttons: Array[Button]) -> void:
	for i in range(buttons.size()):
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(buttons[posmod(i - 1, buttons.size())])
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])

func _background_focus(node: Node, blocked: bool) -> void:
	if node is Control:
		if blocked and not node.has_meta("modal_focus_mode"):
			node.set_meta("modal_focus_mode", node.focus_mode)
			node.focus_mode = Control.FOCUS_NONE
		elif not blocked and node.has_meta("modal_focus_mode"):
			node.focus_mode = int(node.get_meta("modal_focus_mode"))
			node.remove_meta("modal_focus_mode")
	for child in node.get_children():
		_background_focus(child, blocked)

func _find_reading_panes(node: Node) -> void:
	if node is ScrollContainer:
		_scroll_panes.append(node)
	for child in node.get_children():
		_find_reading_panes(child)

func _text_size(control: Control, base_size: int) -> void:
	control.set_meta("base_size", base_size)
	control.add_theme_font_size_override("font_size", roundi(base_size * (1.2 if bool(settings.get("large_text", false)) else 1.0)))

func _text_input(value: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = value
	_text_size(f, 18)
	f.custom_minimum_size.y = 43
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_stylebox_override("normal", _style(Color("#0e2a36"), Color("#38555b"), 3, 10))
	f.add_theme_stylebox_override("focus", _style(Color("#123440"), GOLD, 3, 10))
	f.add_theme_color_override("font_color", PAPER)
	f.add_theme_color_override("caret_color", GOLD)
	return f

func _swatch_row(parent: Node, label_text: String, key: String, colors: Array) -> void:
	var row := _hbox(parent, 7)
	var caption := _eyebrow(label_text)
	caption.custom_minimum_size.x = 103
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var buttons: Array[Button] = []
	for i in range(colors.size()):
		var index: int = i
		var b := Button.new()
		_button_sounds(b)
		b.custom_minimum_size = Vector2(33, 29)
		b.tooltip_text = "%s %d" % [label_text, i + 1]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var color: Color = colors[i]
		b.add_theme_stylebox_override("normal", _style(color, GOLD if i == int(current_profile[key]) else Color(0.7,0.8,0.8,0.25), 3, 4))
		b.add_theme_stylebox_override("hover", _style(color.lightened(0.15), PAPER, 3, 4))
		b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, PAPER, 3, 1))
		row.add_child(b)
		buttons.append(b)
		b.pressed.connect(func() -> void:
			current_profile[key] = index
			for j in range(buttons.size()):
				buttons[j].add_theme_stylebox_override("normal", _style(colors[j], GOLD if j == index else Color(0.7,0.8,0.8,0.25), 3, 4))
			_update_preview())

func _update_gift() -> void:
	var index: int = int(current_profile.get("affinity", 0))
	for i in range(gift_buttons.size()):
		var b: Button = gift_buttons[i]
		var selected: bool = i == index
		b.add_theme_stylebox_override("normal", _style(Color("#244c51") if selected else Color("#102833"), GOLD if selected else Color("#375059"), 3, 12))
		b.add_theme_color_override("font_color", GOLD if selected else PAPER)
	if is_instance_valid(gift_description):
		gift_description.text = str(Story.gift(index).description)

func _update_preview() -> void:
	if is_instance_valid(preview_name):
		preview_name.text = str(current_profile["name"]) if not str(current_profile["name"]).is_empty() else "Your story"
	if is_instance_valid(preview_gift):
		preview_gift.text = "Child of %s  ·  %s" % [str(Story.gift(int(current_profile["affinity"])).parentage), str(current_profile["pronouns"])]
	preview_changed.emit(current_profile.duplicate(true))

class NavigationMap extends Control:
	## Bearing strip: cardinals, discovered places and the current objective,
	## read against the live camera so it stays useful while orbiting.
	var player := Vector3.ZERO
	var target := Vector3.ZERO
	var points: Array = []
	const SPAN := 1.9
	const NAMES := {0:"N",45:"NE",90:"E",135:"SE",180:"S",225:"SW",270:"W",315:"NW"}
	func _process(_delta: float) -> void: queue_redraw()
	func _place(bearing: float, heading: float) -> float:
		return wrapf(bearing-heading,-PI,PI)/SPAN
	func _draw() -> void:
		var camera := get_viewport().get_camera_3d()
		if camera == null: return
		var forward := -camera.global_basis.z
		var heading := atan2(forward.x,-forward.z)
		var middle := size.x*.5
		var line := size.y*.60
		var font := get_theme_default_font()
		for degrees in range(0,360,15):
			var x := _place(deg_to_rad(float(degrees)),heading)
			if absf(x)>.5: continue
			var fade := smoothstep(.5,.30,absf(x))
			var at := middle+x*size.x
			if NAMES.has(degrees):
				var text: String = NAMES[degrees]
				var major := degrees%90==0
				var px := 18 if major else 13
				var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
				draw_string_outline(font,Vector2(at-width*.5,line+5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color(0,.02,.03,fade*.55))
				draw_string(font,Vector2(at-width*.5,line+5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(PAPER if major else MUTED,fade))
			else:
				draw_line(Vector2(at,line-3),Vector2(at,line+3),Color(PAPER,fade*.7),1.5,true)
		for point: Variant in points:
			if point is Dictionary and not bool(point.get("done",false)):
				_mark(point.get("position"),heading,middle,line,4.5,Color(TEAL if str(point.get("kind",""))=="clue" else PAPER,.8))
		if target != Vector3.ZERO: _mark(target,heading,middle,line,7.0,GOLD)
	func _mark(place: Variant, heading: float, middle: float, line: float, extent: float, color: Color) -> void:
		if not place is Vector3: return
		var offset: Vector3 = place-player
		if Vector2(offset.x,offset.z).length() < 1.2: return
		var x := clampf(_place(atan2(offset.x,-offset.z),heading),-.47,.47)
		var c := Vector2(middle+x*size.x,line-19)
		var shape := PackedVector2Array([c+Vector2(0,-extent),c+Vector2(extent*.62,0),c+Vector2(0,extent),c+Vector2(-extent*.62,0)])
		draw_colored_polygon(shape,Color(color,color.a*(1.0 if absf(x)<.46 else .5)))

class CombatMarks extends Control:
	## Lock-on reticle and the brief invitation to answer an opening.
	var locked: Variant = null
	var opening: Variant = null
	var key := "Click"
	var _seen := 0.0
	func _process(delta: float) -> void:
		_seen = minf(_seen+delta*6.0,1.0) if locked is Vector3 else 0.0
		visible = locked is Vector3 or opening is Vector3
		if visible: queue_redraw()
	func _draw() -> void:
		var camera := get_viewport().get_camera_3d()
		if camera == null: return
		if locked is Vector3 and not camera.is_position_behind(locked):
			var c := camera.unproject_position(locked)
			var r := lerpf(34.0,17.0,_seen)
			for i in 4:
				var a := i*PI*.5
				var d := Vector2(cos(a),sin(a))
				var side := d.orthogonal()*5.5
				for ink: Array in [[Color(0,.03,.05,.6*_seen),3.0],[Color(PAPER,.95*_seen),0.0]]:
					var grow: float = ink[1]*.5
					draw_colored_polygon(PackedVector2Array([c+d*(r-grow),c+d*(r+13.0+grow)+side*(1.0+grow*.3),c+d*(r+13.0+grow)-side*(1.0+grow*.3)]),ink[0])
		if opening is Vector3 and not camera.is_position_behind(opening):
			var at := camera.unproject_position(opening)+Vector2(0,-46)
			var font := get_theme_default_font()
			var text := key+"  ·  Answer"
			var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
			draw_string_outline(font,at-Vector2(width*.5,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,8,Color(0,.02,.03,.75))
			draw_string(font,at-Vector2(width*.5,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,GOLD)

var combat_marks: CombatMarks

func set_combat_marks(locked: Variant, opening: Variant) -> void:
	if not is_instance_valid(combat_marks): return
	combat_marks.locked = locked
	combat_marks.opening = opening
	combat_marks.key = "X" if controller_active else "Click"

## Letterbox and a quiet way out. Everything else leaves the picture alone.
func show_scene() -> void:
	_reset_screen("scene")
	_dismiss_transients()
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color(.004,.012,.018)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		var tall := .085
		bar.anchor_top = 0.0 if top else 1.0-tall
		bar.anchor_bottom = tall if top else 1.0
		bar.offset_top = 0
		bar.offset_bottom = 0
	var skip := _shadowed(_label("A  ·  Skip" if controller_active else "Space  ·  Skip",13,Color(PAPER,.62)))
	screen.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -220
	skip.offset_right = -76
	skip.offset_top = -40
	skip.offset_bottom = -14
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE

var navigation_map: NavigationMap
var _overheard_panel: PanelContainer
var _caption_layer: Control
var _caption_panel: PanelContainer
var _caption_name: Label
var _caption_line: Label
var _caption_tween: Tween
var _caption_voiced := false
var _overheard_name: Label
var _overheard_line: Label
var _overheard_tween: Tween
var _overheard_duration := 0.0

func show_hud(profile: Dictionary, resume_street := false) -> void:
	# Rebuilding the HUD applies any text-size changes made during pause.
	# Carry the previous reading position along with the voice playhead.
	var previous: Array = []
	if resume_street and is_instance_valid(_overheard_panel) and _overheard_tween != null and _overheard_tween.is_valid():
		previous = [_overheard_name.text, _overheard_line.text, _overheard_tween.get_total_elapsed_time()]
	if _overheard_tween != null and _overheard_tween.is_valid(): _overheard_tween.kill()
	_overheard_tween = null
	current_profile = profile.duplicate(true)
	_reset_screen("hud")
	hud = _full(root)
	root.move_child(toast_layer, root.get_child_count() - 1)
	hud.add_child(_top_veil(190,.52))
	_scrim(hud,Vector2(0,0),Vector2(560,250),Vector2(0,0))
	_scrim(hud,Vector2(1,0),Vector2(620,270),Vector2(1,0))
	var emblem := Sigil.new()
	emblem.custom_minimum_size = Vector2(76,76)
	hud.add_child(emblem)
	emblem.position = Vector2(24,20)
	emblem.size = Vector2(76,76)
	var left := _vbox(hud,5)
	left.position = Vector2(112,28)
	left.custom_minimum_size.x = 340
	var name_row := _hbox(left,10)
	name_row.add_child(_shadowed(_label(str(profile.get("name","Rowan")),20,PAPER,true)))
	health_value = _shadowed(_label("100",13,Color(PAPER,.8)))
	health_value.size_flags_vertical = Control.SIZE_SHRINK_END
	name_row.add_child(health_value)
	health_bar = _bar(Color("#e2856c"),320,9)
	left.add_child(health_bar)
	stamina_bar = _bar(Color("#e6cf8c"),246,5)
	stamina_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(stamina_bar)
	focus_bar = _bar(TEAL,196,5)
	focus_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(focus_bar)
	_spacer(left,1)
	supply_label = _shadowed(_label("C  Ambrosia × 3     R  " + Story.gift_label(int(profile.get("affinity",0))),13,PAPER))
	left.add_child(supply_label)
	oil_label = _shadowed(_label("",12,GOLD))
	left.add_child(oil_label)
	var right := VBoxContainer.new()
	hud.add_child(right)
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -400
	right.offset_right = -32
	right.offset_top = 26
	right.add_theme_constant_override("separation",5)
	location_label = _shadowed(_eyebrow("Nacre · The salt harbor"))
	location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(location_label)
	objective_label = _shadowed(_label("The Ninth Tide",27,PAPER,true))
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(objective_label)
	objective_detail_label = _shadowed(_body("Find the lighthouse keeper.",15,PAPER))
	objective_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(objective_detail_label)
	clue_label = _shadowed(_label("Tab  Journal     Esc  Pause",12,Color("#c3d2d2")))
	clue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(clue_label)
	combat_marks = CombatMarks.new()
	combat_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(combat_marks)
	combat_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	navigation_map = NavigationMap.new()
	navigation_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(navigation_map)
	navigation_map.anchor_left = .5
	navigation_map.anchor_right = .5
	navigation_map.offset_left = -230
	navigation_map.offset_right = 230
	navigation_map.offset_top = 14
	navigation_map.offset_bottom = 66
	var top_center := CenterContainer.new()
	hud.add_child(top_center)
	top_center.anchor_left = .28
	top_center.anchor_right = .72
	top_center.offset_top = 76
	top_center.offset_bottom = 132
	boss_panel = _vbox(top_center,6)
	boss_panel.custom_minimum_size.x = 390
	boss_name_label = _shadowed(_label("",25,PAPER,true))
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(boss_name_label)
	boss_bar = _bar(CORAL,520,8)
	boss_panel.add_child(boss_bar)
	boss_panel.visible = false
	var bottom := CenterContainer.new()
	hud.add_child(bottom)
	bottom.anchor_left = .2
	bottom.anchor_right = .8
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -115
	bottom.offset_bottom = -58
	prompt_panel = _panel(bottom,Color(0.02,.06,.08,.72),11,Color(GOLD,.55))
	(prompt_panel.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 24
	(prompt_panel.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 24
	prompt_label = _label("",17,PAPER)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_label)
	prompt_panel.visible = false
	var voices := CenterContainer.new()
	hud.add_child(voices)
	voices.anchor_left = .5
	voices.anchor_right = .5
	voices.anchor_top = 1.0
	voices.anchor_bottom = 1.0
	voices.offset_left = -360
	voices.offset_right = 360
	voices.offset_top = -218
	voices.offset_bottom = -128
	_overheard_panel = _panel(voices,Color(.012,.045,.062,.70),14,Color.TRANSPARENT)
	var said := _vbox(_overheard_panel,2)
	_overheard_name = _shadowed(_label("",13,GOLD))
	_overheard_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	said.add_child(_overheard_name)
	_overheard_line = _shadowed(_body("",18,PAPER))
	_overheard_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overheard_line.custom_minimum_size.x = 560
	said.add_child(_overheard_line)
	_overheard_panel.visible = false
	if not previous.is_empty():
		overheard(previous[0], previous[1], _overheard_duration)
		_overheard_tween.custom_step(previous[2])
	var controls_center := CenterContainer.new()
	hud.add_child(controls_center)
	controls_center.anchor_top = 1.0
	controls_center.anchor_bottom = 1.0
	controls_center.anchor_right = 1.0
	controls_center.offset_top = -54
	controls_center.offset_bottom = -14
	_controls_label = _shadowed(_label(_control_hint(),13,Color(PAPER,.82)))
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_center.add_child(_controls_label)
	if not last_hud_data.is_empty():
		update_hud(last_hud_data)
	_ignore_mouse(hud)
	_fade_in(hud)

func _bar(color: Color, width: float, height: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(width,height)
	b.show_percentage = false
	b.value = 100.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := _style(Color(.01,.035,.05,.62),Color(.93,.90,.80,.22),1,0)
	var fill := _style(color,Color.TRANSPARENT,1,0)
	for box: StyleBoxFlat in [glass,fill]: box.skew = Vector2(.55,0)
	glass.shadow_color = Color(0,.01,.02,.30)
	glass.shadow_size = 4
	b.add_theme_stylebox_override("background",glass)
	b.add_theme_stylebox_override("fill",fill)
	return b

func update_hud(data: Dictionary) -> void:
	last_hud_data = data.duplicate()
	if not is_instance_valid(hud):
		return
	health_bar.value = float(data.get("health",100.0))
	stamina_bar.value = float(data.get("stamina",100.0))
	focus_bar.value = float(data.get("focus",100.0))
	health_value.text = str(ceili(float(data.get("health",100.0))))
	objective_label.text = str(data.get("objective","The Ninth Tide"))
	objective_detail_label.text = device_text(str(data.get("objective_detail","")))
	location_label.text = str(data.get("location","Nacre")).to_upper()
	supply_label.text = "%s  Ambrosia × %d     %s  %s" % ["D-pad ↑" if controller_active else "C", int(data.get("potions",3)), "Y" if controller_active else "R", Story.gift_label(int(current_profile.get("affinity",0)))]
	oil_label.text = "✦  SALT-OIL APPLIED" if bool(data.get("oil",false)) else ""
	clue_label.text = "%d / 3 traces  ·  %s  Journal  ·  %s  Pause" % [int(data.get("clues",0)), "View" if controller_active else "Tab", "Menu" if controller_active else "Esc"]
	navigation_map.player = data.get("player_position",Vector3.ZERO)
	navigation_map.target = data.get("target_position",Vector3.ZERO)
	navigation_map.points = data.get("map_points",[])
	navigation_map.queue_redraw()
	var boss: String = str(data.get("boss_name",""))
	boss_panel.visible = not boss.is_empty() and float(data.get("boss_health",0.0)) > 0.0
	if boss_panel.visible:
		boss_name_label.text = boss
		boss_bar.max_value = float(data.get("boss_max",100.0))
		boss_bar.value = float(data.get("boss_health",100.0))

## What a passer-by says. It never pauses play and never replaces a notice.
func overheard(speaker: String, line: String, duration := 0.0) -> void:
	if current_screen != "hud" or not is_instance_valid(_overheard_panel): return
	if _overheard_tween != null and _overheard_tween.is_valid(): _overheard_tween.kill()
	# Keep timing even when hidden. A paused player may turn captions on
	# or disable voices, and must still be able to read the current line.
	_overheard_duration = duration
	var audible: bool = duration > 0.0 and not bool(settings.get("muted", false)) and bool(settings.get("voice_enabled", true)) and settings.get("voice_volume", .85) != 0.0
	_overheard_name.text = speaker
	_overheard_line.text = line
	_overheard_panel.visible = not audible or bool(settings.get("subtitles", true))
	_overheard_panel.modulate.a = 1.0
	_overheard_tween = _overheard_panel.create_tween()
	_overheard_tween.tween_interval(maxf(duration + .15, 2.2 + line.length() * .055))
	_overheard_tween.tween_property(_overheard_panel,"modulate:a",0.0,.0 if bool(settings.get("reduced_motion",false)) else .35)
	_overheard_tween.tween_callback(func() -> void: _overheard_panel.visible = false)

func set_prompt(text: String) -> void:
	_raw_prompt = text
	if is_instance_valid(prompt_label):
		prompt_label.text = device_text(text)
		prompt_panel.visible = not text.is_empty() and current_screen == "hud"

func _overlay(darken: float = .38) -> Control:
	if current_screen in ["pause", "journal"] and _overheard_tween != null and _overheard_tween.is_valid():
		_overheard_tween.pause()
		_overheard_panel.visible = false
	if is_instance_valid(screen):
		_background_focus(screen, true)
	_scroll_panes.clear()
	_scroll_axis = 0.0
	_dismiss_transients()
	if is_instance_valid(overlay):
		root.remove_child(overlay)
		overlay.queue_free()
	overlay = _full(root,Control.MOUSE_FILTER_STOP)
	var tint := ColorRect.new()
	tint.color = Color(.005,.02,.03,darken)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.move_child(toast_layer,root.get_child_count()-1)
	if is_instance_valid(prompt_panel):
		prompt_panel.visible = false
	return overlay

func show_dialogue(speaker: String, body: String, choices: Array) -> void:
	_remember_focus()
	var dialogue_key := speaker + body
	var returning := current_screen == "journal" and dialogue_key == _last_dialogue_key
	if not returning:
		_modal_focus_memory.erase("dialogue")
		_reading_offset = 0
		_manual_scroll = false
	_last_dialogue_key = dialogue_key
	current_screen = "dialogue"
	_dialogue_choices = choices.duplicate(true)
	if is_instance_valid(hud):
		hud.hide()
	var layer_control := _overlay(.03)
	# Feather the edge into the shot. The camera keeps faces in the upper half.
	var veil := _top_veil(1.0, .98)
	veil.flip_v = true
	veil.anchor_top = 1.0
	veil.anchor_bottom = 1.0
	veil.offset_bottom = 0
	(veil.texture as GradientTexture2D).gradient.offsets = PackedFloat32Array([0, .37, .68, 1])
	(veil.texture as GradientTexture2D).gradient.colors = PackedColorArray([
		Color("#031019"), Color("#041621fa"), Color("#04151de8"), Color("#06151c00")])
	layer_control.add_child(veil)
	_dialogue_panel = _panel(layer_control, Color.TRANSPARENT, 0, Color.TRANSPARENT)
	_dialogue_panel.anchor_right = 1.0
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.set_meta("veil", veil)
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layout_dialogue()
	var layout := _hbox(_dialogue_panel, 46)
	var column := _vbox(layout, 8)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.45
	var heading := _hbox(column, 12)
	var emblem := Sigil.new()
	emblem.custom_minimum_size = Vector2(38, 38)
	heading.add_child(emblem)
	var names := speaker.split(" · ", true, 1)
	var title := names[0].left(1) + names[0].substr(1).to_lower()
	var heading_text := _vbox(heading, 0)
	heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if names.size() > 1:
		heading_text.add_child(_shadowed(_body(names[1], 12, GOLD)))
	var heading_title := _shadowed(_body(title, 28, PAPER))
	heading_title.add_theme_font_override("font", TITLE_FONT)
	heading_text.add_child(heading_title)
	var hint := _label("", 11, MUTED)
	hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	heading.add_child(hint)
	_reading_pane(column, body, hint)
	_voice_toolbar(column)

	var replies := _vbox(layout, 8)
	replies.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replies.alignment = BoxContainer.ALIGNMENT_CENTER
	var choices_header := _hbox(replies, 12)
	choices_header.add_child(_eyebrow("Your reply" if names[0] in ["IONE", "THESSA"] else "Your choice"))
	_choice_hint = _label("", 12, MUTED)
	_choice_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	choices_header.add_child(_choice_hint)
	_update_reading_controls()
	var choice_controls: Array[Button] = []
	var first: Button
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		var id: String = str(choice.get("id", "leave"))
		var text: String = str(choice.get("text", "Continue"))
		var detail: String = str(choice.get("detail", ""))
		var answer := _vbox(replies, 3)
		var button := _button("%d    %s" % [i+1, text], func() -> void: choice_selected.emit(id))
		button.set_meta("focus_key", "choice:" + id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 41
		_text_size(button, 16)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_override("font", preload("res://assets/fonts/Inter-Medium.ttf"))
		button.focus_entered.connect(func() -> void: _response_focus = button)
		for state: String in ["normal", "hover", "focus", "pressed"]:
			var selected := state != "normal"
			var plate := _style(Color("#bb994733") if selected else Color("#35506040"), Color.TRANSPARENT, 1, 9)
			plate.content_margin_left = 16
			plate.border_color = GOLD if selected else Color("#567277")
			plate.border_width_left = 3 if selected else 1
			button.add_theme_stylebox_override(state, plate)
		answer.add_child(button)
		choice_controls.append(button)
		if not detail.is_empty():
			var indent := MarginContainer.new()
			indent.add_theme_constant_override("margin_left", 16)
			answer.add_child(indent)
			indent.add_child(_device_label(detail, 13, Color("#b0c4ca")))
		if i == 0 or str(button.get_meta("focus_key")) == str(_modal_focus_memory.get("dialogue", "")):
			first = button
	_focus_column(choice_controls)
	if first != null:
		first.grab_focus()
	if not bool(settings.get("reduced_motion", false)):
		_dialogue_panel.modulate.a = 0.0
		_dialogue_panel.create_tween().tween_property(_dialogue_panel, "modulate:a", 1.0, .19)

func _layout_dialogue() -> void:
	if not is_instance_valid(_dialogue_panel) or not _dialogue_panel.is_inside_tree():
		return
	var height := clampf(root.size.y * .355, 306.0, 350.0)
	if settings.get("large_text", false):
		height += 42.0
	var edge := maxf(32.0, (root.size.x - 1320.0) * .5)
	_dialogue_panel.offset_left = edge
	_dialogue_panel.offset_right = -edge
	_dialogue_panel.offset_top = -height - 32.0
	_dialogue_panel.offset_bottom = -32.0
	var veil: TextureRect = _dialogue_panel.get_meta("veil")
	veil.offset_top = -(height + 32.0) * 1.56

func _reading_pane(parent: Node, body: String, hint: Label, centered: bool = false) -> void:
	_prose = ScrollContainer.new()
	_register_scroll(_prose)
	_prose.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_prose.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_prose)
	var text := _vbox(_prose, 12 if centered else 8)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if centered:
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
	_paragraphs.clear()
	_active_paragraph = -1
	_voice_segment = ""
	_voice_reading = false
	for paragraph: String in body.split("\n\n", false):
		var line := _body(paragraph, 19, PAPER)
		line.add_theme_constant_override("line_spacing", 1)
		if centered:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_child(line)
		_paragraphs.append(line)
	# The hint only occupies space when a scroll range really exists.
	_prose_hint = hint
	hint.set_meta("reading_hint", true)
	hint.text = "Right stick  ·  Scroll text" if controller_active else "Page Up / Down  ·  Scroll text"
	var pane := _prose
	var bar := pane.get_v_scroll_bar()
	hint.visible = bar.visible
	bar.visibility_changed.connect(func() -> void:
		if is_instance_valid(hint): hint.visible = pane.visible and bar.visible)
	_prose.set_deferred("scroll_vertical", _reading_offset)

func _take_over_scroll() -> void:
	if not is_instance_valid(_prose) or not _prose.is_visible_in_tree() or not _prose.get_v_scroll_bar().visible:
		return
	_manual_scroll = true
	if _follow_motion != null and _follow_motion.is_valid():
		_follow_motion.kill()

func _follow_line(line: Label) -> void:
	if not _voice_reading or _manual_scroll or not is_instance_valid(line) or not line.is_visible_in_tree():
		return
	var start := line.position.y
	var top := _prose.scroll_vertical
	var viewport := _prose.size.y
	if start >= top and start + line.size.y <= top + viewport:
		return
	var bar := _prose.get_v_scroll_bar()
	var target := maxi(0, mini(roundi(start - viewport * .16), roundi(bar.max_value - bar.page)))
	if _follow_motion != null and _follow_motion.is_valid():
		_follow_motion.kill()
	if settings.get("reduced_motion", false):
		_prose.scroll_vertical = target
	else:
		_follow_motion = _prose.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_follow_motion.tween_property(_prose, "scroll_vertical", target, .28)

func _voice_toolbar(parent: Node) -> void:
	_voice_row = _hbox(parent, 7)
	_voice_row.visible = false
	_voice_speaker = _label("", 14, TEAL)
	# Keep the playhead anchored as narration hands off to another speaker.
	_voice_speaker.custom_minimum_size.x = 86 if settings.get("large_text", false) else 72
	_voice_row.add_child(_voice_speaker)
	_voice_caption = _label("AI-generated voices", 12, MUTED)
	_voice_row.add_child(_voice_caption)
	_voice_track = TideTrack.new()
	_voice_track.custom_minimum_size = Vector2(28, 12)
	_voice_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voice_row.add_child(_voice_track)
	_voice_replay = _button("", _restart_reading)
	_voice_skip = _button("", _skip_reading)
	_voice_cc = _button("", _toggle_subtitles)
	_voice_cc.toggle_mode = true
	_voice_cc.add_theme_color_override("font_pressed_color", GOLD)
	for button: Button in [_voice_replay, _voice_skip, _voice_cc]:
		button.custom_minimum_size = Vector2(56 if button == _voice_cc else 74, 34)
		_text_size(button, 13)
		for state: String in ["normal", "hover", "disabled", "pressed"]:
			var bg := Color("#25444e") if state in ["hover", "pressed"] else Color.TRANSPARENT
			button.add_theme_stylebox_override(state, _style(bg, Color.TRANSPARENT, 2, 6))
		_voice_row.add_child(button)
	_voice_replay.tooltip_text = "Replay this scene and follow the speaker again."
	_voice_skip.tooltip_text = "Stop speech and keep your choices open."
	_update_reading_controls()

func _update_reading_controls() -> void:
	if is_instance_valid(_voice_replay):
		_voice_replay.text = "LB  Replay" if controller_active else "R  Replay"
		_voice_skip.text = "RB  Skip" if controller_active else "X  Skip"
		_voice_cc.text = "Y  CC" if controller_active else "T  CC"
	if is_instance_valid(_choice_hint):
		_choice_hint.text = "D-pad  ·  A to choose" if controller_active else "↑ ↓  ·  Enter to choose"

func _restart_reading() -> void:
	_take_over_scroll()
	_manual_scroll = false
	_prose.scroll_vertical = 0
	_voice_segment = ""
	voice_replay_requested.emit()
	_restore_response_focus()

func _skip_reading() -> void:
	voice_skip_requested.emit()
	_restore_response_focus()

func _toggle_subtitles() -> void:
	settings["subtitles"] = not bool(settings.get("subtitles", true))
	_sync_subtitles()
	settings_changed.emit(settings.duplicate())
	_restore_response_focus()

func _sync_subtitles() -> void:
	# Keep the player's preference intact when the text is the only way to read a scene.
	var show_text := _voice_cc.disabled or bool(settings.get("subtitles", true))
	_voice_cc.set_pressed_no_signal(show_text)
	_voice_cc.tooltip_text = "Hide subtitles" if show_text else "Show subtitles"
	if _voice_cc.disabled:
		_voice_cc.tooltip_text = "Text stays visible when speech is muted, unavailable or skipped."
	if show_text == _prose.visible:
		return
	_prose.visible = show_text
	_prose_hint.visible = show_text and _prose.get_v_scroll_bar().visible
	_scroll_axis = 0.0
	if _follow_motion != null and _follow_motion.is_valid():
		_follow_motion.kill()
	if show_text and _voice_reading and _active_paragraph >= 0:
		_manual_scroll = false
		# A scene opened with captions off has not measured its wrapped lines yet.
		await get_tree().process_frame
		_follow_active_line()

# An immediate scene change can free the previous Label before deferred
# dispatch. Resolve the active line only after the new layout has settled.
func _follow_active_line() -> void:
	if _active_paragraph >= 0 and _active_paragraph < _paragraphs.size() and is_instance_valid(_paragraphs[_active_paragraph]):
		_follow_line(_paragraphs[_active_paragraph])

# Mouse clicks on voice controls shouldn't leave Enter/A repeating the audio.
func _restore_response_focus() -> void:
	if is_instance_valid(_response_focus) and _response_focus.is_visible_in_tree():
		_response_focus.grab_focus()

func _voice_input(event: InputEvent) -> bool:
	if event is InputEventPanGesture and _prose.get_global_rect().has_point(event.position):
		_take_over_scroll()
	elif event is InputEventMouseButton and event.pressed and _prose.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] or _prose.get_v_scroll_bar().get_global_rect().has_point(event.position):
			_take_over_scroll()
	if not is_instance_valid(_voice_row) or not _voice_row.is_visible_in_tree():
		return false
	var replay := false
	var skip := false
	var captions := false
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and not event.alt_pressed:
		replay = event.keycode == KEY_R
		skip = event.keycode == KEY_X
		captions = event.keycode == KEY_T
	elif event is InputEventJoypadButton and event.pressed:
		replay = event.button_index == JOY_BUTTON_LEFT_SHOULDER
		skip = event.button_index == JOY_BUTTON_RIGHT_SHOULDER
		captions = event.button_index == JOY_BUTTON_Y
	if replay or skip or captions:
		# Handled shortcuts never reach the parent input-device detector.
		set_input_device(event is InputEventJoypadButton)
	if captions and not _voice_cc.disabled:
		_ui_confirm()
		_toggle_subtitles()
		return true
	if replay and not _voice_replay.disabled:
		_ui_confirm()
		_restart_reading()
		return true
	if skip and not _voice_skip.disabled:
		_ui_confirm()
		_skip_reading()
		return true
	return false

func set_voice_state(available: bool, speaking: bool, audible: bool, complete: bool = false) -> void:
	if not is_instance_valid(_voice_row) or current_screen not in ["dialogue", "ending"]:
		return
	_voice_row.visible = available
	_voice_caption.text = "AI-generated voices" if audible else "AI voices muted"
	_voice_replay.disabled = not audible
	_voice_skip.disabled = not speaking
	_voice_cc.disabled = not (available and audible and (speaking or complete))
	_voice_reading = speaking
	_sync_subtitles()
	_voice_speaker.visible = speaking
	_voice_track.self_modulate.a = 1.0 if speaking else 0.0
	if not speaking:
		if _follow_motion != null and _follow_motion.is_valid():
			_follow_motion.kill()
		_voice_speaker.text = ""
		_voice_segment = ""
		_highlight_paragraph(-1)

func set_voice_progress(actor: String, progress: float, segment: String, occurrence := 0) -> void:
	if not _voice_reading or not is_instance_valid(_voice_track) or current_screen not in ["dialogue", "ending"]:
		return
	_voice_track.progress = clampf(progress, 0.0, 1.0)
	_voice_track.queue_redraw()
	if _voice_segment == segment and actor == _voice_speaker.text:
		return
	_voice_speaker.text = actor
	_voice_segment = segment
	# Spoken addresses omit the player's chosen name. The rest of that line
	# remains identical, including when narration hands off mid-paragraph.
	# A repeated sentence can be an exchange, e.g. each elder admitting
	# they could have moved the houses. Count earlier readings of the same line.
	var text := segment.strip_edges().trim_suffix(".").trim_suffix(":").trim_suffix(",")
	for i in _paragraphs.size():
		var line := _paragraphs[i]
		if not text.is_empty() and (line.text.contains(text) or (text.length() > 24 and line.text.contains(text.right(24)))):
			if occurrence > 0:
				occurrence -= 1
				continue
			_highlight_paragraph(i)
			_follow_active_line.call_deferred()
			return
	_highlight_paragraph(-1)

func _highlight_paragraph(index: int) -> void:
	if _active_paragraph == index:
		return
	_active_paragraph = index
	for i in _paragraphs.size():
		var color := PAPER if index < 0 else (Color("#fff1cd") if index == i else Color("#b6c8cc"))
		_paragraphs[i].add_theme_color_override("font_color", color)

func close_dialogue() -> void:
	_scroll_panes.clear()
	_scroll_axis = 0.0
	if is_instance_valid(overlay):
		root.remove_child(overlay)
		overlay.queue_free()
		overlay = null
	current_screen = "hud"
	if is_instance_valid(hud):
		hud.show()

func _center_panel(width: float = 480, darken: float = .58) -> VBoxContainer:
	var o := _overlay(darken)
	var center := CenterContainer.new()
	o.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _panel(center,PANEL,30)
	p.custom_minimum_size.x = width
	return _vbox(p,12)

func _bounded_modal(width: float = 610.0) -> VBoxContainer:
	var o := _overlay(0.58)
	var p := _panel(o, PANEL, 26)
	p.name = "BoundedModal"
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.055
	p.anchor_bottom = 0.945
	p.offset_left = -width * 0.5
	p.offset_right = width * 0.5
	return _vbox(p, 12)

func _settings_scroll(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	_register_scroll(scroll)
	scroll.name = "SettingsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var content := _vbox(scroll, 14)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return content

func show_pause(way_out: String = "") -> void:
	current_screen = "pause"
	var c := _bounded_modal(550)
	c.add_child(_eyebrow("A moment between waves"))
	c.add_child(_label("The tide can wait.",38,PAPER,true))
	c.add_child(_body("Your journey is safe. Take your time.",15,MUTED))
	var resume := _button("Return to the shore  [Esc]",func() -> void: resume_requested.emit(),true)
	c.add_child(resume)
	if not way_out.is_empty(): c.add_child(_button(way_out,func() -> void: wake_requested.emit()))
	else: c.add_child(_button("Open your journal",func() -> void: journal_requested.emit()))
	_line(c)
	var settings_content := _settings_scroll(c)
	_add_settings(settings_content)
	_line(settings_content)
	settings_content.add_child(_eyebrow("A hunter’s rhythm"))
	settings_content.add_child(_body("Read the warning. Dodge, then strike during recovery. Tap again during a swing to queue one follow-up.\nGold is stamina: sprinting, dodging and striking spend it. Teal is divine focus: gifts spend it; blade hits restore it.", 14, MUTED))
	_reading_hint(c)
	_line(c)
	c.add_child(_button("Return to title",func() -> void: title_requested.emit()))
	c.add_child(_label("Milestones save automatically.",12,MUTED))
	resume.grab_focus()
	_fade_in(c)

func _show_title_settings(has_save: bool) -> void:
	current_screen = "settings"
	var c := _bounded_modal(650)
	c.add_child(_eyebrow("Make yourself at home"))
	c.add_child(_label("Settings & controls",37,PAPER,true))
	_line(c)
	var content := _settings_scroll(c)
	_add_settings(content)
	_line(content)
	content.add_child(_eyebrow("Explore the shore"))
	var controls_help := _body(_controls_help(),15,PAPER)
	controls_help.set_meta("controls_help", true)
	content.add_child(controls_help)
	content.add_child(_body("Read the enemy's warning, dodge the strike, then attack. Your journal records evidence and lets you prepare moonwort oil.",14,MUTED))
	_line(c)
	var back := _button("Back to the shore  [Esc]",func() -> void: show_title(has_save),true)
	c.add_child(back)
	back.grab_focus()
	_fade_in(c)

func _add_settings(parent: Node) -> void:
	_toggle(parent,"Story mode","Gentler combat. Every story choice remains yours.","story_mode")
	_line(parent)
	_toggle(parent,"Mute audio","Silence all sound and keep your mix.","muted")
	if has_recordings:
		_toggle(parent,"Voice acting","Hear AI-generated voices in the streets, conversations and endings.","voice_enabled")
	var mix := _vbox(parent, 5)
	if has_recordings:
		_setting_slider(mix, "Voices", "voice_volume")
	_setting_slider(mix, "Music", "music_volume")
	_setting_slider(mix, "Ambience", "ambience_volume")
	_setting_slider(mix, "Effects", "effects_volume")
	if has_recordings:
		_toggle(parent,"Subtitles","Show the full text alongside voices. Text always appears if you mute or skip speech.","subtitles")
	_line(parent)
	_toggle(parent,"Reduced motion","Reduce camera movement and interface transitions.","reduced_motion")
	_toggle(parent,"Controller vibration","Feel strikes, parries and wounds in the gamepad.","vibration")
	_toggle(parent,"Dense vegetation","Full grass and tree detail. Turn off for a lighter scene.","showcase_environment")
	_toggle(parent,"Larger text","Increase reading size throughout the interface.","large_text")
	_toggle(parent,"Invert camera Y","Reverse vertical mouse and right-stick look.","invert_y")
	_setting_slider(parent, "Look sensitivity", "look_sensitivity", .35, 2.0)
	parent.add_child(_body("Click Return to the shore to capture the mouse. If capture is unavailable, hold Alt while moving the mouse, or drag with the middle button, to look around.",12,MUTED))

func _setting_slider(parent: Node, title: String, key: String, low: float = 0.0, high: float = 1.0) -> void:
	var row := _hbox(parent,14)
	var caption := _label(title,15)
	caption.custom_minimum_size.x = 100
	row.add_child(caption)
	var slider := HSlider.new()
	slider.name = key
	slider.tooltip_text = title + " volume" if key.ends_with("_volume") else title
	# Let wheel gestures pass through the mix to the settings scroll area.
	slider.scrollable = false
	slider.min_value = low
	slider.max_value = high
	slider.step = .05
	var fallback: float = Defaults.SETTINGS[key]
	var value: Variant = settings.get(key, fallback)
	slider.value = clampf(float(value), low, high) if (value is float or value is int) and is_finite(float(value)) else fallback
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(140,28)
	row.add_child(slider)
	var amount := _label("%.0f%%" % (slider.value*100.0),13,MUTED)
	amount.custom_minimum_size.x = 50
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)
	slider.value_changed.connect(func(level: float) -> void:
		settings[key] = level
		amount.text = "%.0f%%" % (level*100.0)
		settings_changed.emit(settings.duplicate()))

func _toggle(parent: Node, title: String, detail: String, key: String) -> void:
	var row := _hbox(parent,15)
	var texts := _vbox(row,3)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_label(title,16))
	texts.add_child(_body(detail,12,MUTED))
	var toggle := CheckButton.new()
	_button_sounds(toggle)
	toggle.button_pressed = bool(settings.get(key,false))
	toggle.custom_minimum_size = Vector2(55,38)
	row.add_child(toggle)
	toggle.toggled.connect(func(value: bool) -> void:
		settings[key] = value
		if key == "large_text":
			_apply_text_scale(root)
		settings_changed.emit(settings.duplicate()))

func _apply_text_scale(node: Node) -> void:
	if node is Control and node.has_meta("base_size"):
		_text_size(node, int(node.get_meta("base_size")))
	for child in node.get_children():
		_apply_text_scale(child)

func show_journal(data: Dictionary) -> void:
	if current_screen == "dialogue" and is_instance_valid(_prose):
		_reading_offset = _prose.scroll_vertical
	_remember_focus()
	if current_screen == "journal" and not _scroll_panes.is_empty() and is_instance_valid(_scroll_panes[0]):
		_journal_scroll = _scroll_panes[0].scroll_vertical
	else:
		_journal_scroll = 0
	current_screen = "journal"
	var o := _overlay(.58)
	var p := _panel(o,Color(.025,.075,.1,.98),28)
	p.anchor_left = .08
	p.anchor_right = .92
	p.anchor_top = .07
	p.anchor_bottom = .93
	var all := _vbox(p,13)
	var header := _hbox(all,10)
	var title_col := _vbox(header,1)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_child(_eyebrow("Field notes · Nacre"))
	var journal_heading := _label("What the sea remembers",35,PAPER,true)
	journal_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_col.add_child(journal_heading)
	var close := _button("Back to conversation" if data.get("return_to_dialogue",false) else "Return  [Tab / Esc]",func() -> void: resume_requested.emit())
	close.set_meta("focus_key", "journal_close")
	close.custom_minimum_size.x = 210
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(close)
	_line(all)
	var cols := _hbox(all,30)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	_register_scroll(scroll)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var notes := _vbox(scroll,13)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_child(_eyebrow("Your investigation"))
	var entries: Array = data.get("entries",[])
	if entries.is_empty():
		notes.add_child(_body("A lighthouse burns on an empty coast. Find its keeper and learn why the harbor has fallen silent.",16,PAPER))
	for entry in entries:
		notes.add_child(_body(str(entry),16,PAPER))
	_line(notes)
	var clues: Array = data.get("clues",[])
	notes.add_child(_eyebrow("Collected traces · %d / 3" % clues.size()))
	if clues.is_empty():
		notes.add_child(_device_label("Use divine sight [Q] to reveal traces along the shore. Move close and press E to examine them.",15,MUTED))
	for i in range(clues.size()):
		var cp := _panel(notes,Color("#102d36"),14,Color("#34545a"))
		var cv := _vbox(cp,6)
		cv.add_child(_eyebrow("Trace %02d" % (i+1)))
		cv.add_child(_body(str(clues[i]),15,PAPER))
	_spacer(notes,8)
	var aside := _vbox(cols,12)
	aside.custom_minimum_size.x = 280
	aside.size_flags_horizontal = Control.SIZE_SHRINK_END
	aside.add_child(_eyebrow("Preparation"))
	aside.add_child(_label("Moonwort oil",29,PAPER,true))
	aside.add_child(_body("A blade anointed with the shore's memory strikes harder against bound spirits.",15,MUTED))
	var count: int = int(data.get("herbs",0))
	aside.add_child(_label("Moonwort  %d / 2" % count,17,TEAL if count >= 2 else PAPER))
	var recipe: bool = bool(data.get("recipe_available",false))
	var applied: bool = bool(data.get("oil",false))
	aside.add_child(_body("Recipe understood" if recipe else "Study all three traces to understand the binding.",13,GOLD if recipe else MUTED))
	var craft := _button("Oil applied" if applied else "Prepare moonwort oil",func() -> void: craft_requested.emit(),recipe and count >= 2 and not applied)
	craft.disabled = applied or not recipe or count < 2
	craft.set_meta("focus_key", "journal_craft")
	aside.add_child(craft)
	_line(aside)
	var map := RouteMap.new()
	map.custom_minimum_size = Vector2(240,150)
	aside.add_child(map)
	aside.add_child(_body("NORTH  The old sanctuary\nCOAST  Bell · Memorial · Nets\nSOUTH  Harbor & lighthouse keeper",11,MUTED))
	_reading_hint(aside)
	if not craft.disabled:
		_focus_column([close, craft])
	if not craft.disabled and str(_modal_focus_memory.get("journal", "")) == "journal_craft":
		craft.grab_focus()
	else:
		close.grab_focus()
	scroll.set_deferred("scroll_vertical", _journal_scroll)
	_fade_in(p)

func show_ending(title: String, body: String, more: String = "") -> void:
	_reset_screen("ending")
	_manual_scroll = false
	_reading_offset = 0
	_gradient(screen, Color(.01,.035,.048,.87), Color(.01,.035,.048,.77))
	var p := _panel(screen, Color.TRANSPARENT, 0, Color.TRANSPARENT)
	p.anchor_left = .5
	p.anchor_right = .5
	p.anchor_top = .05
	p.anchor_bottom = .95
	p.offset_left = -minf(418, root.size.x * .40)
	p.offset_right = -p.offset_left
	var c := _vbox(p, 13)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var sigil := Sigil.new()
	sigil.custom_minimum_size = Vector2(58, 58)
	sigil.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(sigil)
	var kicker := _eyebrow("The Ninth Tide   ·   Journey complete")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(kicker)
	var heading := _shadowed(_label(title, 50, PAPER, true))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(heading)
	_line(c)
	var hint := _label("", 12, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading_pane(c, body, hint, true)
	c.add_child(hint)
	_voice_toolbar(c)
	_line(c)
	var actions := _hbox(c, 16)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	var morning := _button("Meet Ione at dawn", func() -> void: choice_selected.emit("farewell"))
	var return_button := _button("Return to the beginning", func() -> void: title_requested.emit(), true)
	var row: Array[Button] = [morning, return_button]
	if not more.is_empty(): row.push_front(_button(more, func() -> void: choice_selected.emit("epilogue")))
	for button: Button in row:
		button.custom_minimum_size.x = minf(266, (p.offset_right * 2.0 - 36.0) / row.size())
		button.focus_entered.connect(func() -> void: _response_focus = button)
		actions.add_child(button)
	return_button.grab_focus()
	_fade_in(c)

func show_death(headline: String = "Rise with the tide.", small_print: String = "A defeat is not the end of your story.") -> void:
	current_screen = "death"
	var c := _center_panel(530,.65)
	c.add_child(_eyebrow("The sea has not finished with you"))
	c.add_child(_label(headline,38,PAPER,true))
	c.add_child(_body(small_print+" Your discoveries stay with you.",17,PAPER))
	_spacer(c,8)
	var retry_button := _button("Try again  →",func() -> void: retry_requested.emit(),true)
	c.add_child(retry_button)
	retry_button.grab_focus()
	c.add_child(_button("Take a gentler path",func() -> void:
		settings["story_mode"] = true
		settings_changed.emit(settings.duplicate())
		retry_requested.emit()))
	c.add_child(_body("Coral marks can be parried, gold ones must be dodged. Move as the mark fills, then answer.",14,MUTED))
	c.add_child(_button("Return to title",func() -> void: title_requested.emit()))
	_fade_in(c)

func _build_toast() -> void:
	toast_layer = _full(root)
	var center := CenterContainer.new()
	toast_layer.add_child(center)
	center.anchor_left = 0.0
	center.anchor_right = 0.0
	center.anchor_top = .74
	center.anchor_bottom = .74
	center.offset_left = 28
	center.offset_right = 28+470
	center.offset_top = -40
	center.offset_bottom = 40
	toast_panel = _panel(center,Color(.012,.045,.062,.78),15,Color.TRANSPARENT)
	var bar := toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	bar.border_color = GOLD
	bar.border_width_left = 2
	toast_label = _body("",16,PAPER)
	toast_label.custom_minimum_size.x = 430
	toast_panel.add_child(toast_label)
	toast_panel.visible = false
	_ignore_mouse(toast_layer)

func toast(text: String, explicit_notice: bool = false) -> void:
	# Nothing interrupts a scene.
	if current_screen == "scene" or (current_screen != "hud" and not explicit_notice) or not is_instance_valid(toast_panel):
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_label.text = device_text(text)
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	toast_timer = 4.0

func _dismiss_transients() -> void:
	toast_timer = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if is_instance_valid(toast_panel):
		toast_panel.visible = false
		toast_panel.modulate.a = 1.0
	if _chapter_tween != null and _chapter_tween.is_valid():
		_chapter_tween.kill()
	if is_instance_valid(_chapter_panel):
		_chapter_panel.visible = false
	if _impact_tween != null and _impact_tween.is_valid():
		_impact_tween.kill()
	if _health_tween != null and _health_tween.is_valid():
		_health_tween.kill()
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	if is_instance_valid(_impact_border):
		_impact_border.modulate.a = 0.0
	if is_instance_valid(health_bar):
		health_bar.modulate = Color.WHITE
	if is_instance_valid(focus_bar):
		focus_bar.modulate = Color.WHITE

func _build_feedback() -> void:
	_feedback_layer = _full(root)
	_impact_border = Panel.new()
	_feedback_layer.add_child(_impact_border)
	_impact_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact_border.offset_left = 9.0
	_impact_border.offset_top = 9.0
	_impact_border.offset_right = -9.0
	_impact_border.offset_bottom = -9.0
	var outline := _style(Color.TRANSPARENT, GOLD, 7, 0)
	outline.set_border_width_all(2)
	_impact_border.add_theme_stylebox_override("panel", outline)
	_impact_border.modulate.a = 0.0
	var center := CenterContainer.new()
	_feedback_layer.add_child(center)
	center.anchor_left = 0.2
	center.anchor_right = 0.8
	center.anchor_top = 0.22
	center.anchor_bottom = 0.44
	_chapter_panel = PanelContainer.new()
	var hush := StyleBoxTexture.new()
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0,.45,1.0])
	glow.colors = PackedColorArray([Color(.004,.022,.034,.62),Color(.004,.022,.034,.36),Color(.004,.022,.034,0.0)])
	var pool := GradientTexture2D.new()
	pool.gradient = glow
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(.5,.5)
	pool.fill_to = Vector2(1.0,.5)
	hush.texture = pool
	hush.expand_margin_left = 190
	hush.expand_margin_right = 190
	hush.expand_margin_top = 70
	hush.expand_margin_bottom = 70
	_chapter_panel.add_theme_stylebox_override("panel",hush)
	center.add_child(_chapter_panel)
	_chapter_panel.custom_minimum_size.x = 620
	var content := _vbox(_chapter_panel, 10)
	_chapter_kicker = _shadowed(_label("",15,GOLD))
	_chapter_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_chapter_kicker)
	_line(content)
	_chapter_title = _shadowed(_label("", 52, PAPER, true))
	_chapter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_chapter_title)
	_chapter_panel.visible = false
	_ignore_mouse(_feedback_layer)

func impact_feedback(kind: String, strength: float) -> void:
	if bool(settings.get("reduced_motion", false)) or current_screen != "hud":
		return
	var intensity: float = clampf(strength, 0.0, 1.0)
	if intensity <= 0.0:
		return
	if kind == "hurt" and is_instance_valid(health_bar):
		if _health_tween != null and _health_tween.is_valid():
			_health_tween.kill()
		health_bar.modulate = Color(1.0 + intensity * 0.34, 1.0 + intensity * 0.12, 1.0, 1.0)
		_health_tween = create_tween()
		_health_tween.tween_property(health_bar, "modulate", Color.WHITE, 0.26)
	elif kind == "power" and is_instance_valid(focus_bar):
		if _focus_tween != null and _focus_tween.is_valid():
			_focus_tween.kill()
		focus_bar.modulate = Color(1.0 + intensity * 0.15, 1.0 + intensity * 0.34, 1.0 + intensity * 0.30, 1.0)
		_focus_tween = create_tween()
		_focus_tween.tween_property(focus_bar, "modulate", Color.WHITE, 0.32)
	if is_instance_valid(_impact_border) and _impact_cooldown <= 0.0:
		if _impact_tween != null and _impact_tween.is_valid():
			_impact_tween.kill()
		root.move_child(_feedback_layer, root.get_child_count() - 1)
		_impact_border.modulate.a = minf(0.12, 0.12 * intensity)
		_impact_tween = create_tween()
		_impact_tween.tween_property(_impact_border, "modulate:a", 0.0, 0.24)
		_impact_cooldown = 0.18

## Words spoken in a memory, on the same strip of screen in play and in scenes.
func has_caption() -> bool:
	return is_instance_valid(_caption_panel) and _caption_panel.visible

func caption_pending() -> bool:
	return _caption_tween != null and _caption_tween.is_valid()

func caption_text_only() -> void:
	_caption_voiced = false

func sync_caption(paused: bool) -> void:
	if not caption_pending(): return
	if paused:
		_caption_tween.pause()
		_caption_panel.hide()
		return
	_caption_tween.play()
	var audible: bool = _caption_voiced and bool(settings.get("voice_enabled", true)) and not bool(settings.get("muted", false)) and settings.get("voice_volume", .85) != 0.0
	_caption_panel.visible = not audible or bool(settings.get("subtitles", true))

func caption(speaker: String, line: String, seconds: float, voiced := false) -> void:
	if not is_instance_valid(_caption_panel): _build_caption()
	if _caption_tween != null and _caption_tween.is_valid(): _caption_tween.kill()
	_caption_name.text = speaker
	_caption_name.visible = not speaker.is_empty()
	_caption_line.text = line
	_caption_line.add_theme_color_override("font_color", PAPER if not speaker.is_empty() else Color("bfeee6"))
	root.move_child(_caption_layer, root.get_child_count() - 1)
	_apply_text_scale(_caption_layer)
	_caption_voiced = voiced
	_caption_panel.modulate.a = 1.0
	_caption_tween = create_tween()
	_caption_tween.tween_interval(maxf(seconds, .1))
	_caption_tween.tween_property(_caption_panel, "modulate:a", 0.0, .0 if bool(settings.get("reduced_motion", false)) else .3)
	_caption_tween.tween_callback(func() -> void: _caption_panel.visible = false)
	sync_caption(false)

func hush() -> void:
	if _caption_tween != null and _caption_tween.is_valid(): _caption_tween.kill()
	if is_instance_valid(_caption_panel): _caption_panel.visible = false

func _build_caption() -> void:
	_caption_layer = _full(root)
	var strip := CenterContainer.new()
	_caption_layer.add_child(strip)
	strip.anchor_left = .14
	strip.anchor_right = .86
	strip.anchor_top = .765
	strip.anchor_bottom = .895
	_caption_panel = PanelContainer.new()
	_caption_panel.add_theme_stylebox_override("panel", _style(Color(.006, .022, .032, .74), Color.TRANSPARENT, 4, 14))
	strip.add_child(_caption_panel)
	var lines := _vbox(_caption_panel, 2)
	_caption_name = _label("", 14, GOLD)
	_caption_line = _body("", 21, PAPER)
	_caption_line.custom_minimum_size.x = 640
	for label: Label in [_caption_name, _caption_line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(label)
	_ignore_mouse(_caption_layer)

func chapter_card(kicker: String, title: String) -> void:
	if not is_instance_valid(_chapter_panel):
		return
	_dismiss_transients()
	_chapter_kicker.text = kicker.to_upper()
	_chapter_title.text = title
	root.move_child(_feedback_layer, root.get_child_count() - 1)
	_chapter_panel.visible = true
	_chapter_tween = create_tween()
	if bool(settings.get("reduced_motion", false)):
		_chapter_panel.modulate.a = 1.0
		_chapter_tween.tween_interval(2.5)
	else:
		_chapter_panel.modulate.a = 0.0
		_chapter_tween.tween_property(_chapter_panel, "modulate:a", 1.0, 0.28)
		_chapter_tween.tween_interval(2.6)
		_chapter_tween.tween_property(_chapter_panel, "modulate:a", 0.0, 0.28)
	_chapter_tween.tween_callback(func() -> void: _chapter_panel.visible = false)
