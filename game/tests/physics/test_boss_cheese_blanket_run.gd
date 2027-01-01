extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5c (the cheese blanket, Phase 2), in the real arena with real input and NO teleport (boss_shell_base.gd). The attack is forced (--boss-attack=cheese_blanket: it also starts phase 2 with the shell held
## MELTED). A shadow 4 m wide follows him for 0.7 s of the 1.5 s telegraph and then stays put for 0.8 s; the sheet drops in 0.2 s: standing still costs a heart, once, and sticks him until 6 alternations of the
## move keys (the existing wiggle hint); no attack starts while he is stuck and the next waits 1.0 s after he is free; leaving when the shadow stops costs nothing, also from the tight places (the slot between the lid and
## the cup, the strip by the pan), where the shadow is narrowed. The sheet melts away; a death or the boss beaten leaves nothing behind.
## SET-UP (not movement): the death test calls `kill_him()` and the defeat test sets GameState.boss_defeated, as the fight's last tooth does.


func sheets() -> Node:
	return arena().call("sheets")


func stuck() -> bool:
	return bool(player.call("is_stuck"))


func blanket_nodes() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")).begins_with("cheese_blanket"):
			n += 1
	return n


func started_log() -> Array[int]:
	var count: Array[int] = [0]
	atk().connect("attack_started", func(_id: String) -> void: count[0] += 1)
	return count


func mash_keys(n: int, first_dir: float) -> void:
	var dir: float = first_dir
	for i: int in n:
		var key: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
		await frames(4)
		dir = -dir


## Released, in the telegraph (the shadow is drawn).
func in_the_telegraph() -> bool:
	release()
	return await until(func() -> bool: return phase() == "telegraph", 400)


## Real input: a hop to the left (walk and jump), then on walking left until the sheet has landed.
func hop_left_until_landed() -> void:
	Input.action_press("move_left")
	Input.action_press("jump")
	await frames(26)
	Input.action_release("jump")
	await until(func() -> bool: return runner() == null or bool(runner().get("landed")), 90)
	Input.action_release("move_left")


func test_standing_still_costs_one_heart_once_and_sticks_him_until_6_presses() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check_eq(shell_state(), MELTED, "--boss-attack=cheese_blanket starts phase 2 with the shell MELTED")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var hearts_before: int = hearts()
	var started: Array[int] = started_log()
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(absf(float(runner().get("center")) - player.global_position.x) < 0.1 and float(runner().get("width")) == 4.0, "a 4 m shadow on him (%.2f wide at %.2f, him at %.2f)" % [float(runner().get("width")), float(runner().get("center")), player.global_position.x])
	check_eq(runner().call("string_nodes").size(), 5, "cheese strings drip into it")
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the shadow stops following him")
	check(await until(func() -> bool: return phase() == "active", 90), "and the sheet drops 0.8 s later: " + phase())
	check_eq(hearts(), hearts_before, "(nothing has landed yet)")
	check(await until(func() -> bool: return bool(runner().get("landed")), 30), "it lands: " + describe())
	await frames(2)
	check_eq(hearts(), hearts_before - 2, "a heart")
	check(stuck() and bool(sheets().call("holds_him")), "and he is stuck under it")
	check(await until(func() -> bool: return bool(sheets().call("wiggle_hint_visible")), 20), "the existing wiggle hint shows")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "the attack is over, the sheet has melted away: " + phase())
	check_eq(blanket_nodes(), 0, "nothing of the blanket is left in the tree")
	check(stuck(), "(he is still stuck: the wiggle frees him, not the melting)")
	await frames(180)
	check_eq(started[0], 1, "three seconds stuck: no new attack starts")
	check_eq(hearts(), hearts_before - 2, "and it cost a heart once")
	var freed_frame: Array[int] = [0]
	player.connect("stick_released", func(_why: String) -> void: freed_frame[0] = Engine.get_physics_frames())
	await mash_keys(5, 1.0)
	check(stuck(), "five alternations do not free him")
	await mash_keys(1, -1.0)
	check(not stuck(), "the sixth does: " + describe())
	check(not bool(sheets().call("wiggle_hint_visible")), "the hint is gone")
	check(freed_frame[0] > 0, "(the game saw him freed)")
	check(await until(func() -> bool: return started[0] == 2, 600), "the next attack comes: " + describe())
	var waited: float = float(Engine.get_physics_frames() - freed_frame[0]) / 60.0
	check(waited >= 0.95 and waited <= 1.3, "1.0 s after he was free (%.2f s)" % waited)


func test_leaving_when_the_shadow_stops_costs_nothing_and_the_shadow_stays_put() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var hearts_before: int = hearts()
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the shadow stops following him")
	var centre: float = float(runner().get("center"))
	Input.action_press("move_left")
	check(await until(func() -> bool: return runner() == null or bool(runner().get("landed")), 90), "the sheet drops: " + describe())
	Input.action_release("move_left")
	check(runner() == null or float(runner().get("center")) == centre, "the shadow did not follow him away")
	check(absf(player.global_position.x - centre) > 2.4, "he is clear of it (%.2f from its middle)" % absf(player.global_position.x - centre))
	await frames(10)
	check_eq(hearts(), hearts_before, "it cost nothing")
	check(not stuck(), "he is not stuck")
	check(await until(func() -> bool: return phase() == "idle", 240), "the attack ends: " + phase())
	hold()
	check_eq(blanket_nodes(), 0, "nothing is left")


func test_from_the_slot_between_the_lid_and_the_cup_a_hop_left_when_the_shadow_stops_costs_nothing() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	check(await get_off_lid_right(0.55), "in the slot: " + describe())
	check(await wait_state(MELTED, 99.0), "MELTED: " + shell_state())
	var hearts_before: int = hearts()
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the shadow stops following him")
	check(float(runner().get("width")) < 4.0, "in the slot the shadow is narrowed (%.2f m)" % float(runner().get("width")))
	await hop_left_until_landed()
	hold()
	await frames(8)
	check_eq(hearts(), hearts_before, "it cost nothing: " + describe())
	check(not stuck(), "he is not stuck")
	check(not bool(runner().get("hit")) if runner() != null else true, "(it did not hit)")


func test_from_the_strip_by_the_pan_a_hop_back_over_the_cup_when_the_shadow_stops_costs_nothing() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await get_to_the_rim_strip(), "in the strip between the cup and the pan: " + describe())
	check(await wait_state(MELTED, 99.0), "MELTED: " + shell_state())
	var hearts_before: int = hearts()
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the shadow stops following him")
	check(float(runner().get("width")) < 4.0, "in the strip the shadow is narrowed (%.2f m)" % float(runner().get("width")))
	await hop_left_until_landed()
	hold()
	await frames(8)
	check_eq(hearts(), hearts_before, "it cost nothing: " + describe())
	check(not stuck(), "he is not stuck")


func test_a_death_under_the_blanket_leaves_nothing_behind() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(await until(func() -> bool: return stuck(), 240), "stuck under it: " + describe())
	hold()
	await kill_him()
	check(not stuck(), "the new life is not stuck")
	check_eq(blanket_nodes(), 0, "no blanket node is left")
	check(not bool(sheets().call("holds_him")) and not bool(sheets().call("wiggle_hint_visible")), "nothing holds him and no hint")
	check_eq(phase(), "idle", "idle")


func test_the_boss_beaten_lets_him_go_and_clears_the_blanket() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	check(await in_the_telegraph(), "the attack starts: " + describe())
	check(await until(func() -> bool: return stuck(), 240), "stuck under it: " + describe())
	gs.set("boss_defeated", true) # set-up: what the last tooth does
	check(await until(func() -> bool: return not stuck(), 10), "he is let go: " + describe())
	check(await until(func() -> bool: return blanket_nodes() == 0 and phase() == "stopped", 60), "nothing of it is left and the attacks have stopped: " + phase())


func sight() -> Node:
	return arena().call("sight")


## Blinds him with two real flicks from the lid (2.5 m from its right edge: in the flick's 8 m), and lets the scheduler go.
func blind_and_release() -> bool:
	gs.call("add_sauce", 4) # (a set-up: sauce for two flicks)
	if not await get_on_lid(2.5):
		return false
	await tap("sauce_attack")
	await frames(40)
	await tap("sauce_attack")
	await frames(30)
	if not bool(sight().call("is_blind")):
		return false
	release()
	return true


func test_blind_the_shadow_is_put_at_least_4_m_from_him_and_standing_still_costs_nothing() -> void:
	await open_arena("cheese_blanket", true, -1, false, "")
	check(await blind_and_release(), "blind, on the lid, the scheduler let go: " + describe())
	var hearts_before: int = hearts()
	var x: float = player.global_position.x
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the shadow stops")
	check(absf(float(runner().get("center")) - x) >= 4.0 - 0.01, "it is %.2f m from him" % absf(float(runner().get("center")) - x))
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 400), "it ends: " + describe())
	check_eq(hearts(), hearts_before, "standing still cost nothing")
	check(not stuck(), "he is not stuck")
