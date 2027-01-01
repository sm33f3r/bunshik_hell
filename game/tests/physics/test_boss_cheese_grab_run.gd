extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5b (the cheese grab, Phase 2), in the real arena with real input and NO teleport (boss_shell_base.gd). The attack is forced (--boss-attack=cheese_grab: it also starts phase 2 with the shell held
## MELTED). He stands on the lid (12 m or less from the pan's outer wall; the start is farther): the strands shoot at the spot he stood on when the telegraph ended, a hit sticks to him and drags him to the pan
## at 3 m/s, floating clear of the lid and the cup; 6 alternations of the move keys free him (he drops where he is, 0.5 s of invulnerability); if he reaches the pan he is pulled inside with no tooth lost
## and the absorb meter running; a jump over the strands, or a roll through them, or being out of reach, avoids it. It works from both sides of the pan; water in the telegraph cancels it; a CRACKED shell the tin
## keeps cracked never has a cheese attack; a death mid-grab leaves nothing behind.
## SET-UP (not movement): the death test calls `kill()`, since nothing in the arena can hurt a held player; the tin test sets the arena's `burner_blocked` flag (the real tin route is in test_boss_shell_remelt_run.gd).


func stage() -> String:
	var node: Node = runner()
	return String(node.call("stage_name")) if node != null and node.has_method("stage_name") else ""


func hooked() -> bool:
	var node: Node = runner()
	return node != null and bool(node.get("hooked"))


func held() -> bool:
	return player.get("held_by") != null


## Real input: `n` alternations of the move keys, the first toward `first_dir`, each a press of 3 frames and a gap of 4 (a steady mash), whether or not he is inside (the base helper stops when he is not).
func mash_keys(n: int, first_dir: float) -> void:
	var dir: float = first_dir
	for i: int in n:
		var key: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
		await frames(4)
		dir = -dir


## Everything of the grab that is still in the tree (the strands, their tip).
func strand_nodes() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")).begins_with("cheese_strand"):
			n += 1
	return n


## On the lid, the scheduler released: waits for the strands to have him (true) or for the attack to be over (false).
func grabbed_on_the_lid() -> bool:
	if not await get_on_lid(2.5):
		return false
	release()
	return await until(func() -> bool: return hooked(), 900)


func test_standing_still_gets_him_dragged_toward_the_pan_at_3_m_s_floating_clear_of_the_lid_and_the_cup() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	check_eq(shell_state(), MELTED, "--boss-attack=cheese_grab starts phase 2 with the shell MELTED")
	check_eq(int(fight_node().get("phase")), 2, "phase 2")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	var hearts_before: int = hearts()
	var x_start: float = player.global_position.x
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	check_eq(runner().get("side"), -1.0, "the strands come from the pan's near side")
	await until(func() -> bool: return phase() == "active", 90)
	check_eq(stage(), "shoot", "they shoot when the telegraph ends")
	check(hooked() or await until(func() -> bool: return hooked(), 60), "standing still: the strands stick to him: " + describe())
	check(player.get("held_by") == runner(), "he is held by the strands")
	check_eq(hearts(), hearts_before, "no heart damage")
	var lift_ok: bool = true
	var cup: Vector3 = cup_span()
	var lid: Vector3 = lid_span()
	var samples: Array[Vector2] = []
	var floated: float = INF
	for i: int in 240:
		await tree.physics_frame
		if not hooked():
			break
		samples.append(Vector2(float(i) / 60.0, player.global_position.x))
		var x: float = player.global_position.x
		if i < 15:
			continue # (he rises to his height at 6 m/s: the first quarter second)
		if x > lid.x - 0.4 and x < lid.y + 0.4:
			lift_ok = lift_ok and feet_y() >= lid.z + 0.2
		if x > cup.x - 0.4 and x < cup.y + 0.4:
			lift_ok = lift_ok and feet_y() >= cup.z + 0.2
		if x > lid.x and x < lid.y:
			floated = minf(floated, feet_y() - lid.z)
		if is_in() or i > 100 and samples.size() > 100:
			break
	check(samples.size() > 60, "he is dragged for a while (%d frames)" % samples.size())
	if samples.size() > 60:
		var a: Vector2 = samples[10]
		var b: Vector2 = samples[50]
		var speed: float = (b.y - a.y) / (b.x - a.x) # (the pan is to his right)
		check(absf(speed - 3.0) < 0.35, "toward the pan at 3 m/s (%.2f)" % speed)
	check(player.global_position.x > x_start - 0.5 or hooked() or is_in(), "(he has not been thrown away)")
	check(lift_ok, "his feet float clear of the lid (%.2f m over it at the least) and of the cup" % floated)
	check_eq(hearts(), hearts_before, "still no heart lost")
	check_eq(teeth_left(), 16, "no tooth")


func test_not_mashing_pulls_him_inside_with_the_meter_running_and_no_tooth_or_heart_lost_and_the_melted_shell_traps_him() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await grabbed_on_the_lid(), "caught: " + describe())
	check(await until(func() -> bool: return is_in(), 400), "dragged to the pan, he is pulled inside: " + describe())
	check_eq(teeth_left(), 16, "no tooth was lost (it is no roll)")
	check_eq(hearts(), hearts_before, "no heart was lost")
	check(not held() or player.get("held_by") == inside_node(), "he is the boss's now, not the strands'")
	check_eq(shell_state(), MELTED, "(the shell is still MELTED)")
	check(bool(fight_node().call("shell_sealed")), "the melted shell traps him")
	var absorb0: float = float(fight_node().get("absorb"))
	await frames(60)
	check(float(fight_node().get("absorb")) > absorb0 + 0.1, "the absorb meter runs (%.2f)" % float(fight_node().get("absorb")))
	check(await until(func() -> bool: return bool(inside_node().call("wiggle_shown")), 30), "the wiggle meter shows (the way out is the usual wiggle)")
	check(not bool(inside_node().get("entry_by_grab")), "(the grab's flag is off again)")
	check(await until(func() -> bool: return atk().call("phase_name") == "idle" or atk().call("phase_name") == "recovery" or runner() == null, 120), "the attack is over for the scheduler")
	await wiggle(12, -1.0)
	check(not is_in(), "and the usual wiggle frees him: " + describe())
	check_eq(teeth_left(), 16, "(still 16 teeth)")


func test_mashing_frees_him_after_six_presses_he_drops_where_he_is_with_half_a_second_of_invulnerability() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await grabbed_on_the_lid(), "caught: " + describe())
	await frames(20)
	var x_held: float = player.global_position.x
	var meter: bool = await until(func() -> bool: return float(runner().call("wiggle_progress")) >= 0.0, 5)
	check(meter, "the wiggle is counted")
	await mash_keys(5, -1.0)
	check(hooked() and held(), "five alternations do not free him: " + describe())
	check(float(runner().call("wiggle_progress")) > 0.7, "(the meter shows %.2f)" % float(runner().call("wiggle_progress")))
	var x_before: float = player.global_position.x
	var y_before: float = player.global_position.y
	await mash_keys(1, 1.0)
	check(await until(func() -> bool: return not held(), 10), "the sixth frees him: " + describe())
	check(absf(player.global_position.x - x_before) < 0.6, "he drops where he is (x %.2f then %.2f)" % [x_before, player.global_position.x])
	check(player.global_position.x > x_held, "(he had been dragged toward the pan: %.2f from %.2f)" % [player.global_position.x, x_held])
	check(bool(player.call("is_invulnerable")), "with invulnerability")
	await frames(20)
	check(player.global_position.y < y_before or bool(player.get("grounded")), "he falls")
	check(await until(func() -> bool: return not bool(player.call("is_invulnerable")), 60), "and it is over by 0.5 s")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "the strands snap back and the attack ends: " + phase())
	check_eq(hearts(), hearts_before, "no heart lost")
	check_eq(teeth_left(), 16, "no tooth")
	check(not is_in(), "he is not inside")
	check_eq(strand_nodes(), 0, "no strand is left")
	check_eq(atk().get("history").size(), 1, "it counts as a completed attack")


func test_a_jump_over_the_strands_avoids_the_grab() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await get_on_lid(2.5), "on the lid: " + describe())
	release()
	check(await until(func() -> bool: return stage() == "shoot", 600), "the strands shoot: " + describe())
	var node: Node = runner()
	check(await until(func() -> bool: return absf(Vector3(node.get("tip")).x - player.global_position.x) < 4.5, 60), "the tip comes within 4.5 m")
	Input.action_press("jump")
	await frames(26)
	Input.action_release("jump")
	var caught: bool = false
	for i: int in 90:
		await tree.physics_frame
		caught = caught or hooked() or held()
	check(not caught, "the strands pass under him: no catch")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "they snap back, the attack ends: " + phase())
	check_eq(hearts(), hearts_before, "no heart lost")
	check_eq(strand_nodes(), 0, "nothing of it is left")
	check(not is_in() and bool(player.call("state_name") != "dead"), "and he is where he was: " + describe())


func test_a_roll_through_the_strands_avoids_the_grab() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	release()
	check(await until(func() -> bool: return stage() == "shoot", 600), "the strands shoot: " + describe())
	var node: Node = runner()
	check(await until(func() -> bool: return Vector3(node.get("tip")).distance_to(player.global_position) < 3.5, 60), "the tip comes close")
	await roll_toward(1.0)
	var caught: bool = false
	for i: int in 90:
		await tree.physics_frame
		caught = caught or held()
	check(not caught, "he rolled through the strands: not caught")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "the attack ends: " + phase())
	check_eq(strand_nodes(), 0, "nothing of it is left")


func test_out_of_reach_the_grab_is_never_picked() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	var far: float = float(wall_l().left) - player.global_position.x
	check(far > 12.0, "the start is %.1f m from the pan's outer wall, out of the 12 m reach" % far)
	release()
	var started: Array[int] = [0]
	atk().connect("attack_started", func(_id: String) -> void: started[0] += 1)
	await frames(480)
	check_eq(started[0], 0, "eight seconds out of reach: no attack starts")
	check_eq(phase(), "idle", "(idle)")
	check(await get_on_lid(2.5), "he steps onto the lid, in reach: " + describe())
	check(await until(func() -> bool: return started[0] == 1, 400), "and now it comes: " + str(started[0]))


func test_the_grab_works_from_the_right_of_the_pan_too() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	var hearts_before: int = hearts()
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state(MELTED, 99.0), "MELTED: " + shell_state())
	check(await roll_in(true), "in: " + describe())
	await wiggle(12, -1.0) # the last press to the right: out on the range right of the pan
	await settle()
	check(not is_in() and player.global_position.x > wall_r().right, "right of the pan: " + describe())
	check(await until(func() -> bool: return not bool(fight_node().call("is_clenched")), 400), "the mouth has opened again")
	var hearts_now: int = hearts()
	release()
	check(await until(func() -> bool: return hooked(), 900), "from the right the strands catch him too: " + describe())
	check_eq(runner().get("side"), 1.0, "they came from the right")
	var x0: float = player.global_position.x
	await frames(20)
	check(player.global_position.x < x0 - 0.2 or is_in(), "dragged toward the pan (leftwards)")
	check(await until(func() -> bool: return is_in(), 400), "and pulled inside: " + describe())
	check_eq(hearts(), hearts_now, "no heart lost")
	check_eq(teeth_left(), 16, "no tooth")
	check_eq(hearts_before, hearts_now, "(and none before)")
	check(float(fight_node().get("absorb")) > 0.0 or await until(func() -> bool: return float(fight_node().get("absorb")) > 0.0, 60), "the meter runs")


func test_water_in_the_telegraph_cancels_the_grab_and_it_comes_again_once_the_shell_is_melted() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	check(await get_off_lid_right(0.55), "in the slot: " + describe())
	var cup: Node = arena().call("water_cup")
	check(cup != null and bool(cup.call("is_standing")), "the cup stands")
	var ended: Array = []
	var started: Array[int] = [0]
	atk().connect("attack_ended", func(id: String, completed: bool) -> void: ended.append([id, completed]))
	atk().connect("attack_started", func(_id: String) -> void: started[0] += 1)
	check(await wait_state(MELTED, 99.0), "MELTED: " + shell_state())
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the grab starts: " + describe())
	await roll_toward(1.0)
	check(await until(func() -> bool: return shell_state() == HARD, 40), "the roll tips the cup: the water turns the shell HARD: " + shell_state())
	check(await until(func() -> bool: return phase() == "idle", 10), "the telegraph is cancelled: " + phase())
	check_eq(ended.size(), 1, "one attack ended")
	check(ended.size() == 1 and ended[0][0] == "cheese_grab" and ended[0][1] == false, "cancelled, not completed: " + str(ended))
	check(not held() and not hooked(), "he was never caught")
	check_eq(strand_nodes(), 0, "no strand is left")
	check_eq(atk().get("history").size(), 0, "(not in the history)")
	for i: int in 200:
		await tree.physics_frame
		if shell_state() != HARD:
			break
		check(started[0] == 1 and phase() == "idle", "no cheese attack while the shell is HARD")
	check(await until(func() -> bool: return shell_state() == MELTED, 1500), "the shell is MELTED again (the re-melt): " + shell_state())
	check(await until(func() -> bool: return started[0] == 2, 900), "and the grab comes again: " + str(started[0]))


func test_after_the_tin_blocks_the_burner_and_the_shell_is_cracked_no_cheese_attack_comes_in_30_s() -> void:
	await open_arena("cheese_grab", true, -1, false, "cracked")
	check(await get_on_lid(2.5), "on the lid, in reach of the pan: " + describe())
	arena().set("burner_blocked", true) # set-up (see the file's note): what the tin does
	var started: Array[String] = []
	atk().connect("attack_started", func(id: String) -> void: started.append(id))
	release()
	await frames(1800)
	check_eq(shell_state(), CRACKED, "the shell stays CRACKED: " + shell_state())
	check_eq(started.size(), 0, "no cheese grab in 30 s: " + str(started))
	atk().set("only_id", "blister_pop")
	await frames(1800)
	check_eq(started.size(), 0, "no blister pop in the next 30 s either: " + str(started))
	check_eq(int(cycle().get("remelts_done")) + int(cycle().get("remelts_cancelled")), 0, "(and no re-melt ever began)")


func test_a_death_mid_grab_leaves_nothing_behind() -> void:
	await open_arena("cheese_grab", true, -1, false, "")
	check(await grabbed_on_the_lid(), "caught: " + describe())
	var old_runner: Node = runner()
	player.call("kill") # set-up: nothing in the arena hurts a held player
	await frames(2)
	check_eq(state(), "dead", "he is dead (and stays dead: the strands did not set him falling)")
	check(not held() and not bool(player.get("controlled")), "nothing holds him")
	check(not is_instance_valid(old_runner) or old_runner.is_queued_for_deletion() or not old_runner.is_inside_tree(), "the strands' runner is gone")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 600), "the new life starts: " + describe())
	await frames(30)
	check_eq(strand_nodes(), 0, "no strand is left in the tree")
	check(not held() and not bool(player.get("controlled")) and player.visible, "he is free and shown")
	check_eq(leftovers(), 0, "the new scheduler holds nothing")
	check_eq(phase(), "idle", "idle")
