extends RefCounted
## Edit bindings here; used identically by the editor, browser, and tests.
static func install() -> void:
	var keys := {
		"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],
		"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],
		"sprint":[KEY_SHIFT],"walk_toggle":[KEY_V],"dodge":[KEY_SPACE],"attack":[KEY_J,KEY_F],
		"power":[KEY_R],"heal":[KEY_C],"interact":[KEY_E],"sight":[KEY_Q],
		"parry":[KEY_X,KEY_G],"lock_on":[KEY_T],
		"journal":[KEY_TAB,KEY_I],"pause":[KEY_ESCAPE]
	}
	for action in keys:
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for code in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action,ev)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack",mouse)
	var power_mouse := InputEventMouseButton.new()
	power_mouse.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("power",power_mouse)
	var joy_buttons := {"attack":JOY_BUTTON_X,"dodge":JOY_BUTTON_A,"power":JOY_BUTTON_Y,"heal":JOY_BUTTON_DPAD_UP,"interact":JOY_BUTTON_B,"pause":JOY_BUTTON_START,"journal":JOY_BUTTON_BACK,"sight":JOY_BUTTON_LEFT_SHOULDER,"sprint":JOY_BUTTON_LEFT_STICK,"parry":JOY_BUTTON_RIGHT_SHOULDER,"lock_on":JOY_BUTTON_RIGHT_STICK}
	for action in joy_buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = joy_buttons[action]
		InputMap.action_add_event(action,ev)
	# Preserve Godot's keyboard navigation while making the same focused
	# controls usable from a controller. Repeated setup must not duplicate A/B.
	for binding in [["ui_accept",JOY_BUTTON_A],["ui_cancel",JOY_BUTTON_B]]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = binding[1]
		if not InputMap.action_has_event(binding[0],ev):
			InputMap.action_add_event(binding[0],ev)
	for pair in [["move_left",JOY_AXIS_LEFT_X,-1.0],["move_right",JOY_AXIS_LEFT_X,1.0],["move_forward",JOY_AXIS_LEFT_Y,-1.0],["move_back",JOY_AXIS_LEFT_Y,1.0]]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = pair[1]
		axis.axis_value = pair[2]
		InputMap.action_add_event(pair[0],axis)

