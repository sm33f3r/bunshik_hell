extends "res://tests/base_test.gd"

const ACTIONS: Array[String] = [
	"move_left", "move_right", "look_up", "look_down", "jump", "roll",
	"sauce_attack", "special", "sauce_next", "sauce_prev", "heal",
	"inventory", "drop_item", "pause", "aim_left", "aim_right", "aim_up", "aim_down",
]
## aim_* are joypad-only for now.
const KEYBOARD_MOUSE_ACTIONS: Array[String] = [
	"move_left", "move_right", "look_up", "look_down", "jump", "roll",
	"sauce_attack", "special", "sauce_next", "sauce_prev", "heal",
	"inventory", "drop_item", "pause",
]


func _has_type(action: String, type_name: String) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event.is_class(type_name):
			return true
	return false


func test_all_actions_exist() -> void:
	for action: String in ACTIONS:
		check(InputMap.has_action(action), "missing action " + action)


func test_every_action_has_joypad() -> void:
	for action: String in ACTIONS:
		var pad: bool = _has_type(action, "InputEventJoypadButton") or _has_type(action, "InputEventJoypadMotion")
		check(pad, "no joypad binding for " + action)


func test_keyboard_or_mouse_bindings() -> void:
	for action: String in KEYBOARD_MOUSE_ACTIONS:
		var km: bool = _has_type(action, "InputEventKey") or _has_type(action, "InputEventMouseButton")
		check(km, "no keyboard/mouse binding for " + action)


func test_no_stomp_or_slam_actions() -> void:
	check(not InputMap.has_action("stomp"), "stomp must not be an action")
	check(not InputMap.has_action("slam"), "slam must not be an action")


func _joy_buttons(action: String) -> Array[int]:
	var out: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var b: InputEventJoypadButton = event as InputEventJoypadButton
		if b != null:
			out.append(b.button_index)
	return out


func test_dualsense_inventory_is_on_the_touchpad_not_create() -> void:
	var buttons: Array[int] = _joy_buttons("inventory")
	check(JOY_BUTTON_TOUCHPAD in buttons, "inventory is on the touchpad button")
	check(JOY_BUTTON_BACK not in buttons, "no longer on Back / Create")
	check(JOY_BUTTON_BACK not in _joy_buttons("drop_item") and JOY_BUTTON_TOUCHPAD not in _joy_buttons("pause"), "no clashes")
	var keys: Array[int] = []
	for event: InputEvent in InputMap.action_get_events("inventory"):
		var k: InputEventKey = event as InputEventKey
		if k != null:
			keys.append(k.physical_keycode)
	check(KEY_TAB in keys, "keyboard stays Tab")


# --- Controller: sauce on R2, heal on the square (task controls-1) -------------------------------

const ActionGlyphsScript := preload("res://systems/action_glyphs.gd")


func _pad_axes(action: String) -> Array[int]:
	var out: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var m: InputEventJoypadMotion = event as InputEventJoypadMotion
		if m != null:
			out.append(m.axis)
	return out


func _mouse_buttons(action: String) -> Array[int]:
	var out: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var m: InputEventMouseButton = event as InputEventMouseButton
		if m != null:
			out.append(m.button_index)
	return out


func _key_codes(action: String) -> Array[int]:
	var out: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		var k: InputEventKey = event as InputEventKey
		if k != null:
			out.append(k.physical_keycode)
	return out


func test_sauce_is_on_r2_with_a_half_pull_threshold() -> void:
	check_eq(_pad_axes("sauce_attack"), [JOY_AXIS_TRIGGER_RIGHT] as Array[int], "R2 is the only axis")
	check_eq(_joy_buttons("sauce_attack"), [] as Array[int], "no pad button: the square is gone")
	check_eq(InputMap.action_get_deadzone("sauce_attack"), 0.5, "threshold 0.5")
	for event: InputEvent in InputMap.action_get_events("sauce_attack"):
		var m: InputEventJoypadMotion = event as InputEventJoypadMotion
		if m != null:
			check_eq(m.axis_value, 1.0, "the trigger's pressed side")


func test_heal_is_on_the_square_and_l2_is_bound_to_nothing() -> void:
	check_eq(_joy_buttons("heal"), [JOY_BUTTON_X] as Array[int], "heal: the square / X")
	check_eq(_pad_axes("heal"), [] as Array[int], "heal is not on a trigger any more")
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		check(JOY_AXIS_TRIGGER_LEFT not in _pad_axes(String(action)), "L2 is free: " + String(action))


func test_the_keyboard_and_mouse_bindings_are_unchanged() -> void:
	check_eq(_mouse_buttons("sauce_attack"), [MOUSE_BUTTON_LEFT] as Array[int], "sauce: left mouse only")
	check_eq(_key_codes("sauce_attack"), [] as Array[int], "sauce: no key")
	check_eq(_key_codes("heal"), [KEY_R] as Array[int], "heal: R")
	check_eq(_mouse_buttons("heal"), [] as Array[int], "heal: no mouse button")
	check_eq(_key_codes("drop_item"), [KEY_G] as Array[int], "drop: G")
	check_eq(_joy_buttons("drop_item"), [JOY_BUTTON_X] as Array[int], "drop stays on the square")
	check_eq(_joy_buttons("special"), [JOY_BUTTON_Y] as Array[int], "special stays on the triangle")


func test_the_hints_show_r2_for_sauce_and_the_square_for_heal() -> void:
	var sauce: String = ActionGlyphsScript.glyph("sauce_attack", true)
	var heal: String = ActionGlyphsScript.glyph("heal", true)
	check("R2" in sauce, "sauce on the pad shows R2: " + sauce)
	check("□" in heal, "heal on the pad shows the square: " + heal)
	check(ActionGlyphsScript.glyph("sauce_attack", false) == "Mouse left", "sauce on the mouse is unchanged")
	check(ActionGlyphsScript.glyph("heal", false) == "R", "heal on the keyboard is unchanged")
	check_eq(ActionGlyphsScript.fill("Flick {sauce_attack}, heal {heal}", "", true), "Flick %s, heal %s" % [sauce, heal], "a filled hint")
