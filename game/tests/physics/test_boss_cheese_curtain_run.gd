extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5c (the cheese curtain, Phase 2), in the real arena with real input and NO teleport (boss_shell_base.gd). The attack is forced (--boss-attack=cheese_curtain: it also starts phase 2 with the shell held
## MELTED). Two lines of drips hang 4 m each side of him for 1.2 s, then two sheets pour down them (0.5 m thick, the lid included), stay 6 s and outlive the attack. Walking into one sticks him (no damage): 4
## alternations of the move keys free him and he is out on the side he came from; no attack starts while he is stuck and the next waits 1.0 s after he is free. A roll tears a sheet open and removes it. Water
## (the cup tipped from the slot, where only the left line has room) hardens and shatters them at once, harmlessly. At most 2 exist. A pause freezes them. A death leaves nothing behind.
## SET-UP (not movement): the death tests call `kill_him()` (the hearts of the autoload), since nothing in the arena hurts a body that is stuck in cheese.


func sheets() -> Node:
	return arena().call("sheets")


func live() -> int:
	return int(sheets().call("live_count"))


func sheet_nodes_in_tree() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")) == "cheese_sheet":
			n += 1
	return n


func drip_nodes_in_tree() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")).begins_with("curtain_"):
			n += 1
	return n


func live_names() -> Array[String]:
	var out: Array[String] = []
	for node: MeshInstance3D in sheets().call("live_nodes"):
		out.append(String(node.name))
	return out


func all_names() -> Array[String]:
	var out: Array[String] = []
	for node: MeshInstance3D in sheets().call("nodes"):
		out.append(String(node.name))
	return out


func sheet_x(sheet_name: String) -> float:
	for node: MeshInstance3D in sheets().call("nodes"):
		if String(node.name) == sheet_name:
			return node.global_position.x
	return INF


func stuck() -> bool:
	return bool(player.call("is_stuck"))


func started_log() -> Array[int]:
	var count: Array[int] = [0]
	atk().connect("attack_started", func(_id: String) -> void: count[0] += 1)
	return count


## Real input: `n` alternations of the move keys, the first toward `first_dir`, each a press of 3 frames and a gap of 4 (a steady mash).
func mash_keys(n: int, first_dir: float) -> void:
	var dir: float = first_dir
	for i: int in n:
		var key: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
		await frames(4)
		dir = -dir


## On the lid, released: the sheets have poured (true) and the scheduler is held so no second curtain comes.
func poured_on_the_lid() -> bool:
	if not await get_on_lid(5.4):
		return false
	release()
	if not await until(func() -> bool: return live() >= 1, 600):
		return false
	hold()
	return true


func test_the_drips_hang_4_m_each_side_and_two_sheets_pour_down_them_and_outlive_the_attack() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	check_eq(shell_state(), MELTED, "--boss-attack=cheese_curtain starts phase 2 with the shell MELTED")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var hearts_before: int = hearts()
	var x_him: float = player.global_position.x
	var s: Vector3 = lid_span()
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	var lines: Array = runner().get("lines")
	check_eq(lines.size(), 2, "two lines")
	if lines.size() == 2:
		check(absf(float(lines[0]) - (x_him - 4.0)) < 0.2 and absf(float(lines[1]) - (x_him + 4.0)) < 0.2, "4 m each side of him (%.2f, %.2f from %.2f)" % [float(lines[0]), float(lines[1]), x_him])
		for x: float in lines:
			check(absf(x - x_him) >= 3.0, "never closer than 3 m (%.2f)" % absf(x - x_him))
			check(x > s.x and x < s.y, "(both over the lid here: %.2f in %.2f..%.2f)" % [x, s.x, s.y])
	check_eq(drip_nodes_in_tree(), 6, "each line has a drip, its drop and a shadow (2 x 3)")
	check_eq(live(), 0, "nothing has poured yet")
	check(await until(func() -> bool: return phase() == "active", 120), "the telegraph takes 1.2 s: " + phase())
	await frames(2)
	check_eq(live(), 2, "two sheets")
	check_eq(sheet_nodes_in_tree(), 2, "(two nodes)")
	for node: MeshInstance3D in sheets().call("live_nodes"):
		check(absf(node.scale.x - 0.5) < 0.01, "a sheet is 0.5 m thick (%.2f)" % node.scale.x)
	await frames(30)
	for node: MeshInstance3D in sheets().call("live_nodes"):
		var top: float = node.global_position.y - node.scale.y * 0.5
		check(absf(top - s.z) < 0.05, "a sheet poured down to the lid's top (%.2f of %.2f)" % [top, s.z])
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "the attack is over: " + phase())
	check_eq(live(), 2, "the sheets outlive the attack")
	check_eq(hearts(), hearts_before, "no damage")


func test_walking_in_sticks_him_4_presses_free_him_on_the_side_he_came_from_and_no_attack_starts_while_he_is_stuck() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await get_on_lid(5.4), "on the lid: " + describe())
	release()
	check(await until(func() -> bool: return live() >= 1, 600), "the sheets pour: " + describe())
	var right_x: float = INF
	for node: MeshInstance3D in sheets().call("live_nodes"):
		right_x = minf(right_x, node.global_position.x) if node.global_position.x > player.global_position.x else right_x
	check(right_x != INF, "a sheet to his right (%.2f)" % right_x)
	var started: Array[int] = started_log()
	Input.action_press("move_right")
	check(await until(func() -> bool: return stuck(), 240), "walking into it sticks him: " + describe())
	Input.action_release("move_right")
	check(bool(sheets().call("holds_him")), "the cheese holds him")
	check_eq(hearts(), hearts_before, "no damage")
	check(player.global_position.x < right_x - 0.7 and player.global_position.x > right_x - 0.85, "he is beside the sheet, on the side he came from (%.2f of %.2f)" % [player.global_position.x, right_x])
	check(await until(func() -> bool: return bool(sheets().call("wiggle_hint_visible")), 20), "the existing wiggle hint shows")
	var x_stuck: float = player.global_position.x
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(20)
	Input.action_release("move_right")
	Input.action_release("jump")
	check(stuck() and absf(player.global_position.x - x_stuck) < 0.05 and bool(player.get("grounded")), "stuck he cannot walk or jump (%.2f)" % player.global_position.x)
	await frames(180)
	check_eq(started[0], 0, "three seconds stuck: no attack started (the wait did not count)") # (the forced curtain is the only attack there is)
	var freed_frame: Array[int] = [0]
	player.connect("stick_released", func(_why: String) -> void: freed_frame[0] = Engine.get_physics_frames())
	await mash_keys(2, -1.0) # (the walk into it was the first press: right, then left and right make three)
	check(stuck(), "three alternations do not free him")
	await mash_keys(1, -1.0)
	check(not stuck(), "the fourth does: " + describe())
	check(absf(player.global_position.x - x_stuck) < 0.1 and player.global_position.x < right_x, "he is out on the side he came from (%.2f)" % player.global_position.x)
	check(not bool(sheets().call("wiggle_hint_visible")), "the hint is gone")
	check_eq(hearts(), hearts_before, "still no damage")
	check(freed_frame[0] > 0, "(the game saw him freed)")
	check(await until(func() -> bool: return started[0] == 1, 600), "the next attack comes: " + describe())
	var waited: float = float(Engine.get_physics_frames() - freed_frame[0]) / 60.0
	check(waited >= 0.95 and waited <= 1.3, "1.0 s after he was free (%.2f s)" % waited)


func test_a_roll_tears_a_sheet_open_and_removes_it() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await get_on_lid(5.4), "on the lid: " + describe())
	release()
	check(await until(func() -> bool: return live() == 2, 600), "two sheets: " + describe())
	hold()
	var target: MeshInstance3D = null
	for node: MeshInstance3D in sheets().call("live_nodes"):
		if node.global_position.x > player.global_position.x:
			target = node
	check(target != null, "one to his right")
	var torn: String = String(target.name)
	var gone: Array[bool] = [false]
	Input.action_press("move_right")
	await until(func() -> bool: return float(sheet_x(torn)) - player.global_position.x < 3.0, 120)
	await tap("roll")
	Input.action_release("move_right")
	for i: int in 60:
		await tree.physics_frame
		if not live_names().has(torn):
			gone[0] = true
			break
	check(gone[0], "the roll tore it open: " + describe())
	check(not stuck(), "he is not stuck")
	check_eq(live(), 1, "the other stands")
	check(await until(func() -> bool: return not all_names().has(torn), 30), "and the torn one is gone from the tree")
	check_eq(hearts(), hearts_before, "no damage")


func test_water_hardens_the_sheets_and_they_shatter_at_once_harmlessly() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await get_on_lid(5.4), "on the lid: " + describe())
	check(await get_off_lid_right(0.55), "in the slot: " + describe())
	check(await wait_state(MELTED, 99.0), "MELTED: " + shell_state())
	release()
	check(await until(func() -> bool: return live() >= 1, 600), "the sheets pour: " + describe())
	check_eq(live(), 1, "only the left line has room from the slot (the right side is the cup and the pan)")
	await roll_toward(1.0)
	check(await until(func() -> bool: return shell_state() == HARD, 40), "the roll tips the cup: the water turns the shell HARD: " + shell_state())
	check(await until(func() -> bool: return live() == 0, 4), "the sheets are harmless at once: " + str(live()))
	check(not stuck() and not bool(sheets().call("holds_him")), "he was never stuck")
	check(await until(func() -> bool: return sheet_nodes_in_tree() == 0, 40), "and gone from the tree a moment later")
	check_eq(hearts(), hearts_before, "no damage")


func test_they_are_gone_6_s_after_the_pour_and_a_pause_freezes_them() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	check(await poured_on_the_lid(), "poured: " + describe())
	var frames_seen: int = 0
	var nodes: Array = sheets().call("live_nodes")
	check_eq(nodes.size(), 2, "two sheets")
	var first: MeshInstance3D = nodes[0]
	var age0: float = float(sheets().call("sheet_age", first))
	tree.paused = true
	await frames(90)
	tree.paused = false
	check(absf(float(sheets().call("sheet_age", first)) - age0) < 0.05, "a pause froze them (age %.2f then %.2f)" % [age0, float(sheets().call("sheet_age", first))])
	while live() > 0 and frames_seen < 720:
		await tree.physics_frame
		frames_seen += 1
	var age_end: float = float(frames_seen) / 60.0 + age0
	check(live() == 0 and absf(age_end - 6.0) < 0.3, "gone 6 s after the pour (%.2f s)" % age_end)
	check_eq(sheet_nodes_in_tree(), 0, "nothing is left in the tree")


func test_at_most_two_sheets_exist_when_a_second_curtain_comes() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var started: Array[int] = started_log()
	release()
	var most: int = 0
	var most_nodes: int = 0
	for i: int in 1500:
		await tree.physics_frame
		most = maxi(most, live())
		most_nodes = maxi(most_nodes, (sheets().call("live_nodes") as Array).size())
		if started[0] >= 2 and phase() == "idle":
			break
	check(started[0] >= 2, "a second curtain came (%d)" % started[0])
	check_eq(most, 2, "never more than 2 sheets stand")
	check(most_nodes <= 2, "(and no live node beyond them: %d)" % most_nodes)


func test_a_death_with_sheets_up_and_him_stuck_in_one_leaves_nothing_behind() -> void:
	await open_arena("cheese_curtain", true, -1, false, "")
	check(await poured_on_the_lid(), "poured: " + describe())
	Input.action_press("move_right")
	check(await until(func() -> bool: return stuck(), 240), "stuck in a sheet: " + describe())
	Input.action_release("move_right")
	check(sheet_nodes_in_tree() >= 1 and bool(sheets().call("wiggle_hint_visible")), "sheets up, the hint shown")
	await kill_him()
	check(not stuck(), "the new life is not stuck")
	check_eq(sheet_nodes_in_tree(), 0, "no sheet is left in the tree")
	check_eq(drip_nodes_in_tree(), 0, "no drip either")
	check_eq(live(), 0, "the new pool holds none")
	check(not bool(sheets().call("wiggle_hint_visible")), "no hint")
	check_eq(phase(), "idle", "idle")
