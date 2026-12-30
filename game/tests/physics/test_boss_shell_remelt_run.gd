extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5a (the spare burner), in the real arena with real input and no teleport (boss_shell_base.gd): when CRACKED ends (or a HARD runs out uncracked) the boss re-melts: a 1.5 s lean to the right, the rope of
## cheese reaches the spare burner and is held in the flame 2.0 s, no attack runs meanwhile, then 2 teeth grow back (never above 16) and the shell is MELTED again; he is spat out first if he is inside; the 고추장 tin
## landing on the burner cancels a re-melt in progress with no healing and no re-melt ever comes again; water from the cup hardens a MELTED shell at once; the lid landing cracks a HARD one and its stun stops the
## clock; the game's pause holds all of it; a death or the boss beaten clears it.
## SET-UP POKES (named where they are): the 나트륨 (GameState.add_sodium, as in test_arena_lid_stun_run.gd), the debug flags before a death (so the new life starts clean), and the boss beaten (GameState.boss_defeated).
## The shell's clock is never set: a test waits for the state it needs.

const TIN_ID := "arena_tin"


func burner() -> LayoutGeometryScript.Placed:
	return plat("arena_burner_spare")


func tin() -> Node3D:
	return flow.get("builder").get("fixture_nodes").get(TIN_ID) as Node3D


func remelt_phase() -> String:
	return String(shell().call("remelt_phase_name"))


## Records each frame of a re-melt from its start to its end: {"phase": frames in each phase, "max_lean", "max_rope", "tip_at_hold", "attack_frames", "lowest_teeth"}.
func record_remelt(max_frames: int = 900) -> Dictionary:
	var log: Dictionary = {"phase": {}, "max_lean": 0.0, "max_rope": 0.0, "tip_at_hold": Vector3.INF, "attack_frames": 0, "teeth_in_hold": -1, "ended": false}
	for i: int in max_frames:
		await tree.physics_frame
		if shell_state() != REMELT:
			log["ended"] = true
			break
		var name: String = remelt_phase()
		(log["phase"] as Dictionary)[name] = int((log["phase"] as Dictionary).get(name, 0)) + 1
		log["max_lean"] = maxf(float(log["max_lean"]), float(shell().call("lean_amount")))
		log["max_rope"] = maxf(float(log["max_rope"]), float(shell().call("rope_amount")))
		if phase() != "idle" or runner() != null:
			log["attack_frames"] = int(log["attack_frames"]) + 1
		if name == "hold":
			log["tip_at_hold"] = shell().call("rope_tip_point")
			log["teeth_in_hold"] = teeth_left()
	return log


func test_the_remelt_leans_reaches_the_spare_burner_holds_its_cheese_in_the_flame_with_no_attack_then_two_teeth_grow_back_and_it_is_melted_again() -> void:
	await open_arena(WAVE, false, 10, false, "cracked")
	check_eq(teeth_left(), 10, "10 teeth")
	check_eq(shell_state(), CRACKED, "the shell starts CRACKED")
	check(not bool(shell().call("is_seal_visible")), "(the mouth is open)")
	check(await wait_state(REMELT, 99.0, 1200), "CRACKED ends and the boss re-melts: " + shell_state())
	var log: Dictionary = await record_remelt()
	check(bool(log["ended"]), "it ends")
	var frames_in: Dictionary = log["phase"]
	check(absf(float(frames_in.get("lean", 0)) / 60.0 - 1.5) < 0.1, "the lean (the telegraph) takes 1.5 s: %.2f" % (float(frames_in.get("lean", 0)) / 60.0))
	check(absf(float(frames_in.get("hold", 0)) / 60.0 - 2.0) < 0.1, "its cheese is held in the flame 2.0 s: %.2f" % (float(frames_in.get("hold", 0)) / 60.0))
	check(frames_in.has("reach") and frames_in.has("return"), "it reaches and comes back")
	check(float(log["max_lean"]) > 0.99, "the upper mass leaned (%.2f)" % float(log["max_lean"]))
	check(float(log["max_rope"]) > 0.99, "the rope reached the whole way (%.2f)" % float(log["max_rope"]))
	var tip: Vector3 = log["tip_at_hold"]
	var b: LayoutGeometryScript.Placed = burner()
	check(tip != Vector3.INF and tip.x > b.left and tip.x < b.right and tip.y > b.top and tip.y < b.top + 1.0, "the tip of the rope is in the spare burner's flame (%.2f, %.2f; the burner %.2f to %.2f, top %.2f)" % [tip.x, tip.y, b.left, b.right, b.top])
	check_eq(int(log["attack_frames"]), 0, "no attack ran or started during the whole re-melt (the wave was forced)")
	check_eq(int(log["teeth_in_hold"]), 10, "no tooth grew back during the hold")
	check_eq(shell_state(), MELTED, "the shell is MELTED again")
	check_eq(teeth_left(), 12, "2 teeth grew back")
	check_eq(arena().call("boss").call("teeth_left"), 12, "(the mouth shows 12)")
	check(await until(func() -> bool: return float(shell().call("lean_amount")) < 0.01 and float(shell().call("rope_amount")) < 0.01, 60), "it stands upright again, the rope gone")
	check(await until(func() -> bool: return float(shell().call("seal_amount")) > 0.99, 60), "and the seal is over the mouth again")
	check(await until(func() -> bool: return phase() != "idle", 300), "and the attacks begin again (the next one within 1 s, as the data says; the first gap was 0.8 s)")


func test_the_healing_never_takes_the_boss_above_16_teeth() -> void:
	await open_arena("", true, 15, false, "cracked")
	check_eq(teeth_left(), 15, "15 teeth")
	check(await wait_state(REMELT, 99.0, 1200), "the re-melt: " + shell_state())
	check(await until(func() -> bool: return shell_state() == MELTED, 400), "it is over")
	check_eq(teeth_left(), 16, "only one grew back: 16")
	check_eq(arena().call("boss").call("teeth_left"), 16, "(the mouth shows 16)")
	# MELTED (10 s), HARD (6 s), then the next re-melt: still 16.
	check(await wait_state(REMELT, 99.0, 1400), "the next re-melt: " + shell_state())
	check(await until(func() -> bool: return shell_state() == MELTED, 400), "it is over")
	check_eq(teeth_left(), 16, "16 teeth still: none above 16")
	check_eq(arena().call("boss").call("teeth_left"), 16, "(the mouth shows 16)")
	check_eq(int(cycle().get("remelts_done")), 2, "two re-melts have run")


func test_inside_when_the_remelt_starts_he_is_spat_out_first_unhurt_and_the_meter_drained() -> void:
	await open_arena("", true, -1, false, "hard")
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state(HARD, 2.5), "HARD with time left: " + shell_state())
	await roll_toward(1.0)
	check(await until(func() -> bool: return shell_state() == CRACKED, 30), "a roll cracks it (CRACKED for 12 s): " + shell_state())
	await settle()
	check(await back_on_the_rim(), "back on the rim: " + describe())
	check(await wait_state_for(CRACKED, 8.0, 900), "CRACKED for 8 s (4 s left)")
	check(await roll_in(true), "a roll in: " + describe())
	check_eq(teeth_left(), 15, "it costs the tooth")
	var hearts_before: int = hearts()
	check(await until(func() -> bool: return shell_state() == REMELT, 400), "the re-melt begins: " + shell_state())
	check(await until(func() -> bool: return not is_in(), 6), "he was spat out as it began: " + describe())
	check(float(fight_node().get("absorb")) < 1.0, "not absorbed (%.2f)" % float(fight_node().get("absorb")))
	check(player.global_position.x < wall_l().left or player.global_position.x > wall_r().right, "he stands beside the pan, not in it (x %.2f)" % player.global_position.x)
	check_eq(hearts(), hearts_before, "unhurt")
	check(not bool(fight_node().call("is_clenched")), "(no clench)")
	check(await until(func() -> bool: return shell_state() == MELTED, 400), "the re-melt ends")
	check_eq(teeth_left(), 16, "one grew back (cap 16)")


func test_water_from_the_cup_hardens_a_melted_shell_at_once() -> void:
	await open_arena("", true, -1, false, "melted")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	check(await get_off_lid_right(0.55), "in the slot: " + describe())
	var cup: Node = arena().call("water_cup")
	check(cup != null and bool(cup.call("is_standing")), "the cup stands")
	check(await wait_state(MELTED, 4.0), "the shell is MELTED with time left: " + shell_state())
	await roll_toward(1.0)
	check(await until(func() -> bool: return not bool(cup.call("is_standing")), 30), "the roll tips the cup")
	check(await until(func() -> bool: return shell_state() == HARD, 60), "the water turns the MELTED shell HARD at once: " + shell_state())
	check(state_t() < 1.0, "(its own 6 s start there: %.2f)" % state_t())
	check(bool(fight_node().call("is_limp")), "(and the noodles hang limp, as ever)")
	check(await until(func() -> bool: return float(shell().call("hard_amount")) > 0.99, 90), "it looks hard")
	check_eq(teeth_left(), 16, "no tooth")


func test_the_lid_landing_cracks_a_hard_shell_and_its_stun_stops_the_cycle_timer() -> void:
	await open_arena("", true, -1, false, "melted")
	var stun: Node = arena().call("lid_stun")
	check(stun != null, "the arena has the lid's stun")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	check(await get_off_lid_right(0.95), "in the slot, where the lid reaches: " + describe())
	gs.call("add_sodium", 2) # set-up: the 나트륨 the special costs
	check(await wait_state(HARD, 1.5), "the shell is HARD with time left: " + shell_state())
	await tap("special")
	check(await until(func() -> bool: return bool(stun.call("in_use")), 30), "the lid flies")
	check(await until(func() -> bool: return bool(stun.call("is_stunned")), 90), "it lands on the boss")
	check_eq(shell_state(), CRACKED, "the lid landing on HARD cracks it")
	check_eq(teeth_left(), 16, "no tooth")
	var at: float = state_t()
	await frames(120)
	check(bool(stun.call("is_stunned")), "(still stunned two seconds later)")
	check(absf(state_t() - at) < 0.05, "the cycle timer stopped for the stun (%.2f then %.2f)" % [at, state_t()])
	check(await until(func() -> bool: return not bool(stun.call("is_stunned")), 400), "the stun ends")
	await frames(60)
	check(state_t() > at + 0.8, "and the timer runs again (%.2f)" % state_t())


func test_a_paused_game_holds_the_shell_still() -> void:
	await open_arena("", true, -1, false, "melted")
	await frames(30)
	var t0: float = state_t()
	var state0: String = shell_state()
	tree.paused = true
	await frames(120)
	check_eq(shell_state(), state0, "the same state after 2 s of pause")
	check(absf(state_t() - t0) < 0.05, "and the same clock (%.2f then %.2f)" % [t0, state_t()])
	tree.paused = false
	await frames(60)
	check(state_t() > t0 + 0.5 or shell_state() != state0, "it runs on when the game does")


func test_the_tin_on_the_spare_burner_cancels_a_remelt_with_no_healing_and_none_comes_again() -> void:
	await open_arena("", true, 10, false, "melted")
	check(await get_on_lid(2.5) and await get_off_lid_right(1.2), "in the slot: " + describe())
	check(await over_the_cup(1.0), "over the cup: " + describe())
	check(await hop_onto(wall_l().left, wall_l().right, wall_l().top, 1.0), "onto the near rim: " + describe())
	# Through the boss with real input: in while the shell is freshly MELTED (sealed in), the wiggle (the last press to the right) frees him on the range's side.
	check(await wait_state(MELTED, 1.5, 3000), "a freshly MELTED shell: " + shell_state())
	check(await roll_in(true), "in: " + describe())
	await wiggle(12, -1.0)
	await until(func() -> bool: return player.get("grounded") and state() != "roll", 90)
	await frames(10)
	check(not is_in() and player.global_position.x > wall_r().right, "out on the range right of the pan: " + describe())
	check(await climb_route(["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4", "arena_shelf"], 1800), "up the four steps onto the shelf: " + describe())
	var the_tin: Node3D = tin()
	check(await walk_to(the_tin.global_position.x - 1.0, 0.3), "to the tin: " + describe())
	check(the_tin.call("in_range_of", player.global_position), "in reach of it")
	var teeth_before: int = teeth_left()
	check(await until(func() -> bool: return shell_state() == REMELT and remelt_phase() == "lean" and float(cycle().get("remelt_t")) < 0.3, 2400), "a re-melt starts: " + shell_state())
	var done_before: int = int(cycle().get("remelts_done")) # (one may have run while he climbed)
	var came_from: String = HARD if int(cycle().get("from_state")) == 3 else CRACKED
	await tap("special")
	check(await until(func() -> bool: return bool(arena().get("burner_blocked")), 300), "the tin lands on the burner: " + shell_state())
	check(await until(func() -> bool: return shell_state() != REMELT, 30), "the re-melt is cancelled: " + shell_state())
	check_eq(int(cycle().get("remelts_cancelled")), 1, "once")
	check_eq(int(cycle().get("remelts_done")), done_before, "and this one did not run to its end")
	var back_to: String = shell_state()
	check_eq(back_to, came_from, "back to the state it came from")
	check_eq(teeth_left(), teeth_before, "no healing: the teeth are as they were")
	check(await until(func() -> bool: return float(shell().call("rope_amount")) < 0.01 and float(shell().call("lean_amount")) < 0.01, 60), "the rope and the lean are gone")
	await frames(1200)
	check_eq(shell_state(), back_to, "twenty seconds later it is still %s: no re-melt ever again (a HARD lasts until it is cracked, a CRACKED for good)" % back_to)
	check_eq(int(cycle().get("remelts_cancelled")) + int(cycle().get("remelts_done")), done_before + 1, "and none has begun since")
	check_eq(teeth_left(), teeth_before, "the teeth are as they were, twenty seconds later too")


func test_a_death_clears_the_shell_and_the_new_life_starts_clean() -> void:
	await open_arena("", true, -1, false, "cracked")
	check(await wait_state(REMELT, 99.0, 1200), "a re-melt is on: " + shell_state())
	check(await until(func() -> bool: return float(shell().call("lean_amount")) > 0.3, 90), "the boss leans")
	gs.set("debug_boss_shell", "") # set-up: the debug start's flags are cleared, so the new life starts as a real one
	gs.set("debug_boss_teeth", -1)
	await kill_him()
	check_eq(int(fight_node().get("phase")), 1, "a new life: phase 1")
	check_eq(teeth_left(), 24, "24 teeth")
	check_eq(shell_state(), "off", "no shell")
	check(float(shell().call("lean_amount")) == 0.0 and float(shell().call("rope_amount")) == 0.0 and float(arena().call("boss").call("lean")) == 0.0, "no lean, no rope")
	check(not bool(shell().call("is_seal_visible")), "no seal")
	check_eq(int(cycle().get("remelts_done")) + int(cycle().get("remelts_cancelled")), 0, "nothing of the old cycle is left")


func test_the_boss_beaten_clears_the_shell() -> void:
	await open_arena("", true, -1, false, "melted")
	check(await wait_state(MELTED), "a MELTED shell")
	await until(func() -> bool: return float(shell().call("seal_amount")) > 0.99, 60)
	gs.set("boss_defeated", true) # set-up poke, as the other suites do: the boss is beaten
	check(await until(func() -> bool: return shell_state() == "off", 30), "the boss beaten clears it: " + shell_state())
	check(float(shell().call("lean_amount")) == 0.0 and float(shell().call("rope_amount")) == 0.0 and shell().call("chunk_count_now") == 0, "nothing of it is left")
