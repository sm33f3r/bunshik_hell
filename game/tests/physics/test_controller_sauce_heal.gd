extends "res://tests/physics_base.gd"
## Real controller events (Input.parse_input_event): R2 / RT flicks the sauce once per pull, the
## square / X button heals, L2 / LT does nothing, and the square in the inventory drops without
## healing, also in the ticks right after a menu closes.

const AXIS_R2: int = JOY_AXIS_TRIGGER_RIGHT
const AXIS_L2: int = JOY_AXIS_TRIGGER_LEFT
const BUTTON_SQUARE: int = JOY_BUTTON_X


func after_each() -> void:
	_axis(AXIS_R2, 0.0)
	_axis(AXIS_L2, 0.0)
	_square(false)
	await super.after_each()


func _axis(axis: int, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func _square(pressed: bool) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = BUTTON_SQUARE
	e.pressed = pressed
	Input.parse_input_event(e)


func _square_tap() -> void:
	_square(true)
	await frames(3)
	_square(false)


func _clear_the_way() -> void:
	park(soft_floor, 16.0)
	park(tall, 17.0)
	park(soft_ledge, 18.0)
	await frames(3)
	teleport(-9.4, 0.33)
	await frames(10)


func _carry(ids: Array[String]) -> void:
	gs.call("try_equip_container", "starter_container")
	for id: String in ids:
		gs.call("try_pickup_item", id)


func test_pulling_r2_slowly_gives_exactly_one_flick() -> void:
	await open_room()
	await _clear_the_way()
	gs.call("unlock_skill", "sauce_flick")
	var start: int = gs.sauce
	# Up to just under the 0.5 threshold: nothing yet.
	for v: float in [0.1, 0.25, 0.4, 0.49]:
		_axis(AXIS_R2, v)
		await frames(4)
	check_eq(gs.sauce, start, "a light pull below 0.5 spends nothing")
	check_eq(flicks().size(), 0, "and fires nothing")
	# Over it, then all the way down, then held for well over the 0.3 s cooldown.
	var seen: int = 0
	for v: float in [0.55, 0.7, 0.85, 1.0]:
		_axis(AXIS_R2, v)
		await frames(4)
		seen = maxi(seen, flicks().size())
	check_eq(gs.sauce, start - 1, "the pull crossed the threshold once: one sauce spent")
	await frames(60) # held, 1 s
	check_eq(gs.sauce, start - 1, "holding R2 does not repeat the flick")
	_axis(AXIS_R2, 0.0)
	await frames(10)
	check_eq(gs.sauce, start - 1, "letting go does not fire either")
	# A second pull is a second flick.
	_axis(AXIS_R2, 1.0)
	await frames(4)
	check_eq(gs.sauce, start - 2, "a new pull flicks again")
	check(seen >= 1, "a flick appeared in the room")


func test_the_square_button_no_longer_flicks() -> void:
	await open_room()
	await _clear_the_way()
	gs.call("unlock_skill", "sauce_flick")
	var start: int = gs.sauce
	await _square_tap()
	await frames(10)
	check_eq(gs.sauce, start, "square spends no sauce")
	check_eq(flicks().size(), 0, "and fires no flick")


func test_the_square_button_heals_once_per_press() -> void:
	await open_room()
	await _clear_the_way()
	_carry(["kongomul", "ggul", "ggul"] as Array[String])
	check_eq(gs.items.size(), 3, "three carried")
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	_square(true)
	await frames(40) # held for 0.7 s
	check_eq(gs.items.size(), 2, "one item used, not more while held")
	check(gs.hearts > hearts, "he healed")
	var healed: int = gs.hearts
	_square(false)
	await frames(6)
	check_eq(gs.items.size(), 2, "letting go uses nothing")
	check_eq(gs.hearts, healed, "and heals nothing")
	await _square_tap()
	await frames(4)
	check_eq(gs.items.size(), 1, "a second press uses a second item")


func test_l2_does_nothing() -> void:
	await open_room()
	await _clear_the_way()
	gs.call("unlock_skill", "sauce_flick")
	_carry(["kongomul", "ggul"] as Array[String])
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	var sauce: int = gs.sauce
	for v: float in [0.3, 0.6, 1.0]:
		_axis(AXIS_L2, v)
		await frames(5)
	await frames(40)
	check_eq(gs.hearts, hearts, "L2 does not heal")
	check_eq(gs.items.size(), 2, "and uses no item")
	check_eq(gs.sauce, sauce, "and does not flick")
	check_eq(flicks().size(), 0, "no flick in the room")
	_axis(AXIS_L2, 0.0)


func test_r2_does_not_heal() -> void:
	await open_room()
	await _clear_the_way()
	_carry(["kongomul", "ggul"] as Array[String])
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	_axis(AXIS_R2, 1.0)
	await frames(20)
	check_eq(gs.hearts, hearts, "R2 does not heal")
	check_eq(gs.items.size(), 2, "and uses no item")


func test_the_square_in_the_inventory_drops_without_healing() -> void:
	await open_room()
	await _clear_the_way()
	_carry(["ggul", "kongomul"] as Array[String])
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	await tap("inventory")
	await frames(6)
	check(room.get_tree().paused, "the screen is open")
	await _square_tap()
	await frames(4)
	check_eq(gs.items, ["kongomul"] as Array[String], "square dropped the selected item")
	check_eq(gs.hearts, hearts, "and healed nothing")
	await tap("inventory")
	await frames(10)
	check(not room.get_tree().paused, "closed")
	check_eq(gs.hearts, hearts, "still nothing healed after it closed")
	check_eq(gs.items.size(), 1, "the other item is kept")


func test_the_square_on_the_tick_the_screen_closes_does_not_heal() -> void:
	await open_room()
	await _clear_the_way()
	_carry(["ggul", "kongomul"] as Array[String])
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	await tap("inventory")
	await frames(6)
	check(room.get_tree().paused, "the screen is open")
	Input.action_press("inventory")
	_square(true)
	await frames(3)
	Input.action_release("inventory")
	await frames(2)
	check(not room.get_tree().paused, "the screen closed")
	await frames(10)
	check_eq(gs.hearts, hearts, "the square that came with the closing press healed nothing")
	check_eq(gs.items.size(), 2, "and used nothing")
	_square(false)


func test_the_square_that_closes_the_popup_does_not_heal() -> void:
	await open_room()
	_carry(["ggul", "ggul", "ggul"] as Array[String])
	park(soft_floor, -30.0)
	park(tall, -30.0)
	await frames(3)
	teleport(-8.0, 0.33)
	await frames(10)
	gs.call("take_damage", 6)
	var hearts: int = gs.hearts
	teleport(2.8, 0.33)
	await until(func() -> bool: return gs.popup_open(), 30)
	check(gs.popup_open(), "the popup opened")
	await frames(8)
	_square(true) # the popup's drop button closes it: the item is dropped
	await frames(2)
	check(not gs.popup_open(), "the popup closed")
	await frames(3)
	check_eq(gs.hearts, hearts, "and the same press healed nothing")
	check_eq(gs.items.size(), 3, "the carried three are untouched")
	_square(false)
