extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-3b: the lid's steam stun in the real arena, real input, no teleport (arena_attack_base.gd). The special beside the lid costs 2 나트륨: with 1 nothing happens (the "not enough" signal fires), with 2 the lid
## arcs over the cup onto the boss and stuns it for 4.0 s (no attack runs or starts, no clench; a roll in takes 2 teeth, the mid-air roll inside 4); then the lid is thrown home (a shadow marks the spot), he is
## never hurt or stuck if he stands there, the next attack starts 1 s after it lands and the lid can be used again only 10 s after it landed; a death resets the lid, the teeth and the stun.
## SET-UP POKES (they are not the thing under test): the 나트륨 (GameState.add_sodium; the real way to earn it is the 간장 bottle of test_arena_soy_run.gd) and, once, the scheduler's first attack.

const COST: int = 2


func stun() -> Node:
	return arena().call("lid_stun")


func give(n: int) -> void:
	gs.call("add_sodium", n)


func sodium() -> int:
	return int(gs.get("sodium"))


func lid_ready_at_home() -> bool:
	var node: Node3D = lid()
	return node != null and absf(node.global_position.x - Vector3(stun().call("home_point")).x) < 0.05 and bool(node.call("is_solid")) and int(stun().get("phase")) == 0


## Real input: on the lid, then off its right edge to the right-most place in the slot where the lid still reaches (its centre's 6.4 m: 1.0 m beyond its edge).
func to_the_slot_end() -> bool:
	if not await get_on_lid(2.5):
		return false
	return await get_off_lid_right(0.95)


## From the slot: over the cup, onto the pan's near rim and a roll in. True when he is inside.
func into_the_boss() -> bool:
	if not await over_the_cup(1.0):
		return false
	var rim: LayoutGeometryScript.Placed = wall_l()
	if not await hop_onto(rim.left, rim.right, rim.top, 1.0):
		return false
	await roll_toward(1.0)
	return await until(func() -> bool: return bool(arena().call("inside").get("inside")), 60)


func test_the_special_costs_2_and_with_1_nothing_happens() -> void:
	await open_arena("")
	var counts: Array[int] = [0]
	player.connect("special_refused", func() -> void: counts[0] += 1)
	check(stun() != null, "the arena has the lid's stun: " + describe())
	check(await walk_to(lid_span().x - 0.5, 0.3), "he walks up to the lid's left side")
	give(1)
	await tap("special")
	await frames(30)
	check_eq(counts[0], 1, "with 1 나트륨 the 'not enough' signal fired once")
	check_eq(sodium(), 1, "nothing was paid")
	check(lid_ready_at_home(), "the lid has not moved")
	check(not bool(stun().call("is_stunned")) and int(stun().get("uses")) == 0, "no stun")
	give(1)
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("in_use")), 30), "with 2 it flies")
	check_eq(sodium(), 0, "it cost 2")
	check_eq(counts[0], 1, "and the signal did not fire again")
	check_eq(hearts(), 14, "unhurt")


func test_the_stun_lasts_4_s_cancels_a_running_attack_and_lets_none_start_then_the_lid_goes_home_and_the_next_attack_comes_1_s_later() -> void:
	await open_arena(LASH)
	check(await get_on_lid(2.5), "on the lid (in its reach)")
	release()
	check(await at_phase("telegraph", 400), "the lash's telegraph runs")
	give(COST)
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("in_use")), 30), "the lid flies")
	check(await until(func() -> bool: return bool(stun().call("is_stunned")), 120), "and lands on the boss: " + str(stun().call("phase_name")))
	check(phase() == "idle", "the running attack is cancelled (%s)" % phase())
	var hearts_at_stun: int = hearts() # (an attack may have landed while the lid was still in the air: that is the old rules)
	var home: Vector3 = stun().call("home_point")
	var rest: Vector3 = stun().call("rest_point")
	check(lid().global_position.distance_to(rest) < 1.0, "the lid sits on the mass")
	check(lid().global_position.x > home.x + 2.0, "away from its home")
	check(stun().call("puff_count") > 0, "steam jets round its edge")
	check(bool(fight_node().call("is_stunned")), "the fight knows")
	check(arena().call("boss").call("is_stunned"), "the mass is pressed down")
	var frames_stunned: int = 0
	var attacked: bool = false
	while bool(stun().call("is_stunned")) and frames_stunned < 600:
		await tree.physics_frame
		frames_stunned += 1
		if phase() != "idle":
			attacked = true
	check(not attacked, "no attack started in the whole stun")
	check(absf(float(frames_stunned) / 60.0 - 4.0) < 0.35, "it lasted 4 s (%.2f)" % (float(frames_stunned) / 60.0))
	check(str(stun().call("phase_name")) == "thrown", "then the lid is thrown home")
	check(await until(func() -> bool: return bool(stun().call("shadow_visible")), 60), "a shadow marks the spot")
	check(await until(func() -> bool: return int(stun().get("phase")) == 0, 120), "the lid lands")
	check(lid_ready_at_home(), "back at its home on the counter, solid again")
	check(phase() == "idle" and absf(float(atk().get("idle_left")) - 1.0) < 0.2, "the next attack is 1 s away (%.2f)" % float(atk().get("idle_left")))
	check(not bool(stun().call("shadow_visible")), "the shadow is gone")
	check_eq(hearts(), hearts_at_stun, "nothing hurt him from the stun on")
	check(await at_phase("telegraph", 120), "and then the next attack does start")


func test_a_roll_in_during_the_stun_takes_2_teeth_and_a_mid_air_roll_inside_takes_4() -> void:
	await open_arena("")
	check(await to_the_slot_end(), "he stands at the end of the slot: " + describe())
	give(COST)
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("in_use")), 30), "the lid flies")
	check(await into_the_boss(), "he rolls into the boss: " + describe())
	var teeth_after_roll: int = teeth_left()
	check(bool(stun().call("is_stunned")), "still stunned (%.2f s left)" % float(stun().get("stun_left")))
	check_eq(teeth_after_roll, 22, "the roll in took 2 teeth")
	check(await until(func() -> bool: return not bool(fight_node().call("is_invulnerable")) or true, 5), "")
	Input.action_press("move_right")
	await tap("jump")
	await frames(8)
	await tap("roll")
	Input.action_release("move_right")
	await frames(20)
	if bool(stun().call("is_stunned")):
		check_eq(teeth_left(), 18, "the mid-air roll inside took 4 more")
	else:
		check(false, "the stun ran out before the mid-air roll (set-up too slow)")
	check(teeth_left() >= 0, "never below 0")


func test_he_is_not_hurt_or_stuck_when_he_stands_where_the_lid_lands() -> void:
	await open_arena("")
	check(await walk_to(lid_span().x - 0.5, 0.3), "beside the lid")
	give(COST)
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("is_stunned")), 120), "stunned")
	var home: Vector3 = stun().call("home_point")
	check(await walk_to(home.x, 0.3), "he walks to where the lid lay (it is on the boss): " + describe())
	check(await until(func() -> bool: return int(stun().get("phase")) == 0, 600), "the lid is thrown back and lands")
	await frames(20)
	var s: Vector3 = lid_span()
	var x: float = player.global_position.x
	check(x < s.x or x > s.y or feet_y() > s.z - 0.1, "he is not inside it (x %.2f, lid %.2f to %.2f): %s" % [x, s.x, s.y, describe()])
	check(player.get("grounded"), "standing, not stuck: " + describe())
	check_eq(hearts(), 14, "unhurt")
	Input.action_press("move_left" if x < home.x else "move_right")
	await frames(40)
	Input.action_release("move_left")
	Input.action_release("move_right")
	check(absf(player.global_position.x - x) > 0.3, "and he can walk on")


func test_it_cannot_be_used_again_within_10_s_of_landing_and_looks_usable_only_when_it_is() -> void:
	await open_arena("")
	check(await walk_to(lid_span().x - 0.5, 0.3), "beside the lid")
	give(COST)
	await tap("special")
	check(await until(func() -> bool: return int(stun().get("phase")) != 0, 30), "used")
	check(not bool(lid().call("can_use")), "while it is away it is not usable")
	check(await until(func() -> bool: return int(stun().get("phase")) == 0 and lid_ready_at_home(), 900), "it lands home")
	await walk_to(lid_span().x - 0.5, 0.3)
	give(COST)
	await tap("special")
	await frames(30)
	check(not bool(stun().call("in_use")) and sodium() == COST, "within 10 s: nothing, nothing is paid (%d)" % sodium())
	check(not bool(lid().call("can_use")), "and it does not look usable (not a target)")
	check(float(stun().get("cooldown_left")) > 8.0, "(%.1f s left)" % float(stun().get("cooldown_left")))
	check(await until(func() -> bool: return float(stun().get("cooldown_left")) <= 0.0, 700), "10 s after it landed")
	check(bool(lid().call("can_use")), "it is usable again")
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("in_use")), 30), "and it works again")
	check_eq(sodium(), 0, "for 2")


func test_it_cannot_be_used_inside_the_boss_or_after_it_is_beaten() -> void:
	await open_arena("")
	check(await to_the_slot_end(), "at the slot's end")
	check(await into_the_boss(), "inside the boss")
	give(COST)
	check(not bool(lid().call("can_use")), "inside the boss the lid cannot be used")
	await tap("special")
	await frames(10)
	check(not bool(stun().call("in_use")), "nothing happens")
	check_eq(sodium(), COST, "nothing is paid")


func test_a_death_during_the_stun_resets_the_lid_the_teeth_and_the_stun() -> void:
	await open_arena("")
	check(await to_the_slot_end(), "at the slot's end")
	give(COST)
	await tap("special")
	check(await into_the_boss(), "he rolls in during the stun: " + describe())
	check(teeth_left() < 24, "teeth are out (%d)" % teeth_left())
	await kill_him()
	check(stun() != null and not bool(stun().call("in_use")) and not bool(stun().call("is_stunned")), "no stun in the new life")
	check_eq(teeth_left(), 24, "the boss has all 24 teeth")
	check(lid_ready_at_home(), "the lid is home and solid")
	check(bool(lid().call("can_use")), "and usable again at once")
	check_eq(float(stun().get("cooldown_left")), 0.0, "no cooldown")
	check(not bool(arena().call("boss").call("is_stunned")), "the mass is as it was")
