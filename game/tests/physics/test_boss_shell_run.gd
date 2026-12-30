extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5a (the cheese shell, phase 2): what a hit does in each state, in the real arena with real input and no teleport (boss_shell_base.gd). While the shell is MELTED no hit takes a tooth (a roll in takes
## him inside, sealed in; the mid-air roll stretches the cheese), the way out is the left-right wiggle (about 1.5 s of steady mashing) out on the side the stick points to, and doing nothing gets him absorbed; a
## HARD shell is cracked by a roll from the rim (he bounces back, no tooth, chunks break off and vanish), by a slam on the face, by a knocked-back 떡, and by the mid-air roll when it turned HARD while he was inside;
## once it is CRACKED the teeth can be lost again. The clench works in every state but HARD. The re-melt, the tin, the water, the lid and a death: physics/test_boss_shell_remelt_run.gd.
## SET-UP: the debug start (--boss-shell=<state>: phase 2 with 16 teeth); nothing of the shell's clock is poked: a test waits for the state it needs.


func in_the_boss_on_the_near_rim(wanted: String, max_t: float) -> bool:
	if not await to_near_rim():
		return false
	if not await wait_state(wanted, max_t):
		return false
	return await roll_in(true)


func test_melted_no_hit_takes_a_tooth_he_is_sealed_in_and_the_wiggle_frees_him_on_the_side_the_stick_points_to() -> void:
	await open_arena("", true, -1, false, "melted")
	check(shell() != null and shell_state() != "", "the shell is there: " + describe())
	check_eq(int(fight_node().get("phase")), 2, "phase 2")
	check_eq(teeth_left(), 16, "16 teeth")
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state(MELTED, 3.0), "the shell is MELTED with time left: " + shell_state())
	var hearts_before: int = hearts()
	check(await roll_in(true), "a roll in takes him inside: " + describe())
	check_eq(teeth_left(), 16, "and no tooth is lost")
	check_eq(shell_state(), MELTED, "(still MELTED)")
	check(bool(fight_node().call("shell_sealed")), "he is sealed in")
	check(await until(func() -> bool: return bool(inside_node().call("wiggle_shown")), 20), "the wiggle meter shows (the existing one)")
	# The roll is no way out (a key held would be a wiggle press: none is).
	await tap("roll")
	await frames(30)
	check(is_in(), "a roll does not take him out: both exits are sealed")
	check_eq(teeth_left(), 16, "(no tooth)")
	# The mid-air roll takes no tooth either; it stretches the cheese.
	var stretched: float = 0.0
	await air_roll()
	for i: int in 24:
		await tree.physics_frame
		stretched = maxf(stretched, absf(float(shell().call("stretch_value"))))
	check(stretched > 0.2, "the mid-air roll stretches the cheese (%.2f) and it springs back" % stretched)
	check(absf(float(shell().call("stretch_value"))) < 0.05 or await until(func() -> bool: return absf(float(shell().call("stretch_value"))) < 0.05, 40), "it has sprung back")
	check_eq(teeth_left(), 16, "the mid-air roll took no tooth")
	check(is_in() and shell_state() == MELTED, "he is still in, it is still MELTED")
	# The wiggle: 12 alternations of steady mashing; the last press is to the right, so he comes out on the right.
	var used: int = await wiggle(12, -1.0)
	check(not is_in(), "mashing frees him: " + describe())
	check(float(used) / 60.0 < 2.5 and float(used) / 60.0 > 0.8, "in about 1.5 s of steady mashing (%.2f s)" % (float(used) / 60.0))
	check(player.global_position.x > wall_r().right, "out on the right, the side he pushed to (x %.2f, the pan's right wall %.2f)" % [player.global_position.x, wall_r().right])
	check(not inside_node().call("wiggle_shown"), "the meter is gone")
	check_eq(teeth_left(), 16, "16 teeth still")
	check_eq(hearts(), hearts_before, "unhurt")
	check(bool(fight_node().call("is_clenched")), "the clench works while MELTED: the mouth is clenched after he is out")


func test_doing_nothing_inside_a_melted_shell_gets_him_absorbed() -> void:
	await open_arena("", true, -1, false, "melted")
	check(await in_the_boss_on_the_near_rim(MELTED, 3.0), "inside: " + describe())
	var absorbed: Array[int] = [0]
	fight_node().connect("absorbed", func() -> void: absorbed[0] += 1)
	await frames(60)
	check(bool(fight_node().call("shell_sealed")) and is_in(), "sealed in a second later")
	check(float(fight_node().get("absorb")) > 0.1, "the absorb meter fills as usual (%.2f)" % float(fight_node().get("absorb")))
	check(await until(func() -> bool: return absorbed[0] == 1, 420), "the meter fills: he is absorbed: " + describe())
	check(await until(func() -> bool: return state() == "dead", 150), "and dies: " + describe())
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "the new life starts")
	await frames(20)
	check_eq(teeth_left(), 16 if gs.get("debug_boss_shell") != "" else 24, "(the arena is built anew)")


func test_a_roll_into_a_hard_shell_cracks_it_bounces_him_back_loses_no_tooth_and_chunks_break_off_and_vanish_then_teeth_can_be_lost() -> void:
	await open_arena("", true, -1, false, "hard")
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state(HARD, 3.0), "the shell is HARD with time left: " + shell_state())
	check(await until(func() -> bool: return float(shell().call("hard_amount")) > 0.99 and float(shell().call("seal_amount")) > 0.99, 90), "it looks hard and sealed: pale and matte")
	check(shell().call("cracks_visible") > 0 and shell().call("cracks_visible") < 44, "hairline cracks show (%d)" % int(shell().call("cracks_visible")))
	var hearts_before: int = hearts()
	await roll_toward(1.0)
	check(await until(func() -> bool: return shell_state() == CRACKED, 30), "the roll cracks it: " + shell_state())
	check(not is_in(), "he did not go in: the roll bounced off")
	check_eq(teeth_left(), 16, "and no tooth was lost")
	check_eq(hearts(), hearts_before, "unhurt")
	check(shell().call("chunk_count_now") > 0, "chunks break off (%d)" % int(shell().call("chunk_count_now")))
	check(not bool(fight_node().call("is_clenched")), "no clench (HARD has none)")
	check(await until(func() -> bool: return shell().call("chunk_count_now") == 0, 120), "and they vanish")
	await until(func() -> bool: return float(shell().call("seal_amount")) < 0.01, 90)
	check(not bool(shell().call("is_seal_visible")), "the seal is gone: the mouth is open")
	check(float(shell().call("crack_amount")) > 0.99, "wide cracks all over the dry skin")
	await settle()
	check(await back_on_the_rim(), "back on the rim: " + describe())
	await frames(30)
	check(await roll_in(true), "now the roll takes him in: " + describe())
	check_eq(teeth_left(), 15, "and costs the tooth: 15")
	check(not bool(fight_node().call("shell_sealed")), "(CRACKED: nothing seals him in)")


func test_a_slam_on_the_face_cracks_a_hard_shell_without_a_tooth_and_the_next_one_takes_a_tooth() -> void:
	await open_arena("", true, -1, false, "hard")
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state(HARD, 2.5), "HARD with time left: " + shell_state())
	await slam_the_face()
	check(await until(func() -> bool: return shell_state() == CRACKED, 60), "the slam cracks it: " + shell_state() + " " + describe())
	check_eq(teeth_left(), 16, "no tooth")
	check(not is_in(), "(and a slam does not take him in)")
	await settle()
	check(await back_on_the_rim(), "back on the rim")
	await frames(40)
	await slam_the_face()
	check(await until(func() -> bool: return teeth_left() == 15, 90), "the next slam takes a tooth: %d" % teeth_left())


func test_a_melted_shell_turned_hard_while_he_is_inside_is_cracked_by_the_mid_air_roll_and_then_the_roll_takes_him_out() -> void:
	await open_arena("", true, -1, false, "melted")
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await wait_state_for(MELTED, 8.0), "MELTED for 8 s: the last two seconds of it")
	check(await roll_in(true), "in: " + describe())
	check(bool(fight_node().call("shell_sealed")), "sealed")
	check(await until(func() -> bool: return shell_state() == HARD, 180), "it turns HARD with him inside: " + shell_state())
	check(is_in() and bool(fight_node().call("shell_sealed")), "he is still inside and still sealed (the cheese is stiff)")
	check_eq(teeth_left(), 16, "(no tooth)")
	await air_roll()
	check(await until(func() -> bool: return shell_state() == CRACKED, 60), "a mid-air roll cracks it: " + shell_state())
	check_eq(teeth_left(), 16, "no tooth is lost by the crack")
	check(not bool(fight_node().call("shell_sealed")), "he is not sealed in any more")
	await frames(30) # (the mouth cannot be hurt for a moment after a crack)
	Input.action_press("move_right")
	await tap("roll")
	Input.action_release("move_right")
	check(await until(func() -> bool: return not is_in(), 60), "and the roll takes him out again: " + describe())
	check(not bool(shell().call("is_remelting")), "(no re-melt yet)")


## He stands on the lid; the spit is forced, the scheduler lets it run once and is held again: three cool 떡 lie around.
func three_cool_tteok() -> bool:
	if not await get_on_lid(2.5):
		return false
	release()
	if not await at_phase("telegraph", 400):
		return false
	if not await until(func() -> bool: return phase() == "idle" and runner() == null, 900):
		return false
	hold()
	var last: MeshInstance3D = (spat().call("lying") as Array).back()
	return await until(func() -> bool: return not bool(last.get_meta("hot")), 120)


## Walks to 3 m from the nearest cool 떡 on the lid's side of it, ready to roll into it. Returns the direction of the roll (0 when there is none).
func stand_by_a_tteok() -> float:
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	var target: MeshInstance3D = null
	for n: MeshInstance3D in spat().call("lying"):
		if target == null or absf(n.global_position.x - player.global_position.x) < absf(target.global_position.x - player.global_position.x):
			target = n
	if target == null:
		return 0.0
	var s: Vector3 = lid_span()
	var from: float = target.global_position.x + 3.0
	var dir: float = -1.0
	if from > s.y - 0.3:
		from = target.global_position.x - 3.0
		dir = 1.0
	if not await walk_to(from):
		return 0.0
	return dir


func test_a_knocked_back_tteok_drops_back_on_a_melted_shell_cracks_a_hard_one_and_takes_a_tooth_once_it_is_cracked() -> void:
	await open_arena(SPIT, true, -1, false, "melted")
	check(await three_cool_tteok(), "three cool 떡 lie around: " + describe())
	check_eq(spat().call("lying_count"), 3, "three")
	# MELTED: it flies into the cheese and drops back down, usable again; no tooth.
	var dir: float = await stand_by_a_tteok()
	check(dir != 0.0, "he stands by one")
	check(await wait_state(MELTED, 3.0), "MELTED with time left: " + shell_state())
	var any_airborne: bool = false
	await roll_toward(dir)
	for i: int in 120:
		await tree.physics_frame
		any_airborne = any_airborne or int(spat().call("airborne_count")) > 0
	check(any_airborne, "it was knocked into the air")
	check(await until(func() -> bool: return int(spat().call("airborne_count")) == 0, 150), "and dropped back down")
	check_eq(teeth_left(), 16, "no tooth: MELTED takes none")
	check_eq(spat().call("lying_count"), 3, "all three lie there again, usable")
	check(shell_state() == MELTED or shell_state() == HARD, "(the shell is still shut: %s)" % shell_state())
	# HARD: it cracks it, no tooth, and the 떡 is gone.
	dir = await stand_by_a_tteok()
	check(dir != 0.0, "he stands by another")
	check(await wait_state(HARD, 3.5), "HARD with time left: " + shell_state())
	await roll_toward(dir)
	check(await until(func() -> bool: return shell_state() == CRACKED, 150), "the 떡 cracks it: " + shell_state())
	check_eq(teeth_left(), 16, "no tooth")
	check(await until(func() -> bool: return int(spat().call("airborne_count")) == 0, 150), "(the 떡 has landed or is gone)")
	check_eq(spat().call("nodes").size(), 2, "the 떡 that cracked it is gone")
	# CRACKED: now a 떡 takes a tooth.
	await frames(40)
	dir = await stand_by_a_tteok()
	check(dir != 0.0, "he stands by a third")
	await roll_toward(dir)
	check(await until(func() -> bool: return teeth_left() == 15, 150), "a 떡 takes a tooth now: %d (%s)" % [teeth_left(), shell_state()])
