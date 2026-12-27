extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-3a: the water cup in the real arena, with real input and no teleport (arena_attack_base.gd: he hops onto the lid, off it into the slot between the lid and the cup, over the cup, onto the pan's rim).
## It stands solid on the counter between the lid and the pan (a walk into it, a hop onto it and a roll from the right do nothing); a roll from the left tips it, the noodles hang limp for 8 s (no lash is
## picked in that time, one that runs is cancelled), a clench ends at once and none starts; the empty cup lies on its side, not solid; 25 s later the hand comes down (waiting while he stands there, never
## hurting him), stands it up and fills it; a death resets it all and the boss beaten clears it. (One set-up pokes a number and says so: the boss beaten.)

const SAUCE_TOP_UP: int = 4


func cup() -> Node:
	return arena().call("water_cup")


func fight() -> Node:
	return arena().call("fight")


func boss() -> Node:
	return arena().call("boss")


func inside_node() -> Node:
	return arena().call("inside")


func is_in() -> bool:
	return bool(inside_node().get("inside"))


## Real input: on the lid, off its right edge, in the slot between the lid and the cup (facing the cup).
func in_the_slot() -> bool:
	if not await get_on_lid(2.5):
		return false
	return await get_off_lid_right(0.55)


## He rolls to the right (a real tap of the roll input with the move key held).
func roll_right() -> void:
	await roll_toward(1.0)


## Real input: from the slot to the rim and a roll in (the mass takes him), `true` when he is inside.
func roll_into_the_boss_from_the_slot() -> bool:
	if not await over_the_cup(1.0):
		return false
	var rim: LayoutGeometryScript.Placed = wall_l()
	if not await hop_onto(rim.left, rim.right, rim.top, 1.0):
		return false
	await roll_toward(1.0)
	return await until(func() -> bool: return is_in(), 60)


func test_it_stands_solid_between_the_lid_and_the_pan_and_other_moves_do_nothing() -> void:
	await open_arena()
	var c: Node = cup()
	check(c != null, "the cup is in the arena")
	check(c.call("is_standing") and c.call("is_solid") and c.call("is_full"), "it stands, solid and full: " + str(c.call("phase_name")))
	var size: Vector2 = c.call("cup_size")
	check(absf(size.x - 7.5 * 0.1745) < 0.02 and absf(size.y - 8.0 * 0.1745) < 0.02, "7.5 cm by 8 cm real: %.2f by %.2f m" % [size.x, size.y])
	var span: Vector2 = c.call("span")
	var s: Vector3 = lid_span()
	check(span.x > s.y + 0.96 and span.y < wall_l().left - 1.3, "between the lid (to %.2f) and the pan (from %.2f): %.2f to %.2f" % [s.y, wall_l().left, span.x, span.y])
	check(await in_the_slot(), "he stands in the slot: " + describe())
	# Walking into it does nothing, and nor does a jump beside it.
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(c.call("is_standing") and player.global_position.x < span.x, "a walk into it: it stays, and so does he (x %.2f, its edge %.2f)" % [player.global_position.x, span.x])
	await tap("jump")
	await frames(40)
	check(c.call("is_standing"), "a jump beside it does nothing")
	# Over it: a hop up and over, into the strip beside the pan.
	check(await over_the_cup(1.0), "he hops over it into the strip beside the pan: " + describe())
	check(c.call("is_standing") and c.call("is_solid"), "going over it does nothing")
	# A roll into it from the right does nothing.
	await roll_toward(-1.0)
	await frames(40)
	check(c.call("is_standing") and c.call("is_solid") and c.call("is_full"), "a roll from the right does nothing")
	check(not bool(fight().call("is_limp")), "and the noodles are as they were")
	check_eq(hearts(), 14, "unhurt")


func test_a_roll_from_the_left_tips_it_the_noodles_hang_limp_and_no_lash_comes_for_8_s() -> void:
	await open_arena(LASH)
	check(await in_the_slot(), "he stands in the slot: " + describe())
	var c: Node = cup()
	var strand: MeshInstance3D = boss().call("pieces_of", "strand")[0]
	var before: Vector3 = strand.scale
	check(not bool(boss().call("is_limp")), "the noodles are not limp yet")
	await roll_right()
	check(await until(func() -> bool: return not c.call("is_standing"), 30), "the roll tips the cup: " + str(c.call("phase_name")))
	var t0: int = Engine.get_physics_frames()
	check(not c.call("is_solid"), "a tipped cup is not solid")
	check(await until(func() -> bool: return bool(fight().call("is_limp")), 60), "the water pours onto the boss and the noodles hang limp")
	check(bool(boss().call("is_limp")), "(and the picture shows it)")
	check(strand.scale.x > before.x * 1.2 and strand.scale.y < before.y * 0.8, "each strand swollen and short: %s to %s" % [str(before), str(strand.scale)])
	check(float(fight().get("limp_left")) > 7.0 and float(fight().get("limp_left")) <= 8.0, "8 s to go: %.2f" % float(fight().get("limp_left")))
	check(await until(func() -> bool: return float(boss().call("slack_amount")) > 0.99, 60), "the mouth hangs slack")
	# The scheduler is let go: with the noodles limp no lash is picked, however long it waits.
	release()
	var picked: bool = false
	for i: int in 420:
		await tree.physics_frame
		if phase() != "idle":
			picked = true
			break
	check(not picked, "no lash for 7 s: " + describe())
	check(int(Engine.get_physics_frames() - t0) < 480, "(still inside the 8 s)")
	check(await until(func() -> bool: return not bool(fight().call("is_limp")), 200), "the noodles dry")
	check(await at_phase("telegraph", 120), "and the lash comes at once: " + describe())
	check(float(boss().call("slack_amount")) < 0.5 or await until(func() -> bool: return float(boss().call("slack_amount")) < 0.01, 30), "the mouth is firm again")
	check(not bool(boss().call("is_limp")) and absf(strand.scale.x - before.x) < 0.001, "the strands are as they were")
	var elapsed: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(elapsed > 7.9 and elapsed < 10.0, "8 s after it was tipped (%.2f s)" % elapsed)


func test_a_lash_that_runs_when_the_water_comes_is_cancelled() -> void:
	await open_arena(LASH)
	check(await in_the_slot(), "he stands in the slot: " + describe())
	var c: Node = cup()
	release()
	check(await at_phase("telegraph", 400), "the lash begins: " + describe())
	check(runner() != null and runner().call("bundle") != null, "its bundle rises")
	await roll_right()
	check(await until(func() -> bool: return not c.call("is_standing"), 30), "he tips the cup in the telegraph")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 90), "the lash is cancelled: " + describe())
	check_eq(leftovers(), 0, "nothing of it is left")
	check_eq(hearts(), 14, "unhurt")
	await frames(120)
	check(phase() == "idle", "and none comes while the noodles are limp")


func test_during_a_clench_the_water_lets_him_roll_in_at_once_and_none_starts_while_they_are_limp() -> void:
	await open_arena()
	check(await get_to_the_rim_strip(), "he is in the strip beside the pan: " + describe())
	var rim: LayoutGeometryScript.Placed = wall_l()
	check(await hop_onto(rim.left, rim.right, rim.top, 1.0), "on the rim: " + describe())
	await roll_toward(1.0)
	check(await until(func() -> bool: return is_in(), 60), "a roll in takes him inside")
	await frames(20)
	await tap("roll")
	check(await until(func() -> bool: return not is_in(), 60), "a ground roll takes him out (neutral: the side he went in)")
	var out_frame: int = Engine.get_physics_frames()
	check(bool(fight().call("is_clenched")), "the mouth is clenched")
	check(await until(func() -> bool: return player.get("grounded") and state() != "roll", 90), "he lands: " + describe())
	# Back over the cup into the slot, and a roll right into it: the water ends the clench at once.
	check(await over_the_cup(-1.0), "over the cup into the slot: " + describe())
	check(bool(fight().call("is_clenched")), "(the clench is still on)")
	await roll_right()
	check(await until(func() -> bool: return bool(fight().call("is_limp")), 90), "the water comes: " + describe())
	check(not bool(fight().call("is_clenched")) and float(fight().get("clench_left")) == 0.0, "the clench is over at once")
	var since_out: float = float(Engine.get_physics_frames() - out_frame) / 60.0
	check(since_out < 3.9, "(it would have lasted to 4.0 s: %.2f s since he came out)" % since_out)
	# On to the rim and a roll in: the mouth lets him in at once.
	var bounced: Array[int] = [0]
	inside_node().connect("bounced", func(_side: float) -> void: bounced[0] += 1)
	check(await hop_onto(rim.left, rim.right, rim.top, 1.0), "on the rim again: " + describe())
	await roll_toward(1.0)
	check(await until(func() -> bool: return is_in(), 60), "a roll in takes him inside, no bounce: " + describe())
	check_eq(bounced[0], 0, "(nothing bounced him)")
	check(teeth_left() <= 23, "a tooth was knocked on the way in: %d" % teeth_left())
	await frames(20)
	await tap("roll")
	check(await until(func() -> bool: return not is_in(), 60), "and out again")
	check(not bool(fight().call("is_clenched")), "no clench starts while the noodles are limp")
	check(bool(fight().call("is_limp")), "(they still are)")


func test_the_empty_cup_lies_harmless_and_after_25_s_the_hand_stands_it_up_and_fills_it_waiting_for_him_to_move() -> void:
	await open_arena()
	check(await in_the_slot(), "he stands in the slot: " + describe())
	var c: Node = cup()
	await roll_right()
	check(await until(func() -> bool: return not c.call("is_standing"), 30), "tipped")
	var t0: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return c.call("phase_name") == "lying", 60), "it lies on its side: " + str(c.call("phase_name")))
	check(not c.call("is_solid") and not c.call("is_full"), "not solid, empty")
	check(float(c.get("refill_left")) > 24.0 and float(c.get("refill_left")) <= 25.0, "25 s to the hand: %.2f" % float(c.get("refill_left")))
	check(not c.call("hand_visible"), "no hand yet")
	# He walks back and stands on the spot (the roll carried him past it): the hand waits above.
	var spot: Vector2 = c.call("span")
	check(await walk_to((spot.x + spot.y) * 0.5, 0.2), "he stands on the spot: " + describe())
	var seen_waiting: bool = await until(func() -> bool: return c.call("phase_name") == "waiting", 1700)
	var waited_at: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(seen_waiting, "when the time is up the hand waits, he is in the way: " + str(c.call("phase_name")))
	check(waited_at > 24.0 and waited_at < 27.0, "at 25 s (%.2f s)" % waited_at)
	check(c.call("hand_visible"), "it hovers over the spot")
	await frames(180)
	check(c.call("phase_name") == "waiting" and not c.call("is_solid"), "and keeps waiting: the cup is not stood up on him")
	check_eq(hearts(), 14, "it never hurts him")
	# He steps away (a hop up onto the lid: out of the cup's reach): the hand comes down, stands it up and fills it.
	var s: Vector3 = lid_span()
	check(await hop_onto(s.x, s.y, s.z, -1.0), "he hops onto the lid: " + describe())
	var seen: Dictionary = {}
	var watch: Callable = func() -> void:
		seen[str(c.call("phase_name"))] = true
		if c.call("hand_visible"):
			seen["hand"] = true
	Input.action_press("move_left")
	for i: int in 30:
		await tree.physics_frame
		watch.call()
	Input.action_release("move_left")
	for i: int in 400:
		await tree.physics_frame
		watch.call()
		if c.call("phase_name") == "standing":
			break
	check(seen.has("down") and seen.has("hold") and seen.has("up") and seen.has("hand"), "the hand came down, held the cup and went up: " + str(seen.keys()))
	check(c.call("is_full") and c.call("is_solid") and c.call("phase_name") == "standing", "the cup stands, full and solid again: " + str(c.call("phase_name")))
	check(not c.call("hand_visible"), "the hand is gone")
	check_eq(hearts(), 14, "and never hurt him")
	# It can be tipped again.
	check(await walk_to(s.y - 0.5), "he walks to the lid edge")
	check(await get_off_lid_right(0.55), "into the slot: " + describe())
	await roll_right()
	check(await until(func() -> bool: return not c.call("is_standing"), 30), "a roll tips it again")


func test_a_death_resets_the_cup_and_the_eyes_and_the_noodles() -> void:
	await open_arena()
	gs.call("add_sauce", SAUCE_TOP_UP) # (a set-up: he starts with 3 sauce, two flicks and a margin)
	check(await in_the_slot(), "he stands in the slot: " + describe())
	for i: int in 2:
		await tap("sauce_attack")
		await frames(24)
	var sight: Node = arena().call("sight")
	check(await until(func() -> bool: return sight.call("is_blind"), 90), "both eyes covered: the boss is blind")
	await roll_right()
	check(await until(func() -> bool: return bool(fight().call("is_limp")), 90), "the cup is tipped, the noodles limp")
	check(not cup().call("is_standing"), "the cup lies")
	kill_him()
	await frames(60)
	check(arena() != null and cup() != null, "a new life, a new arena")
	check(cup().call("is_standing") and cup().call("is_solid") and cup().call("is_full"), "the cup stands, solid and full again: " + str(cup().call("phase_name")))
	check(not bool(fight().call("is_limp")) and not bool(boss().call("is_limp")), "the noodles are as they were")
	var new_sight: Node = arena().call("sight")
	check(not bool(new_sight.call("is_blind")) and int(new_sight.call("covered_count")) == 0 and not bool(new_sight.call("is_immune")), "the eyes are clear, no blindness, no immunity")
	check(not boss().call("is_eye_covered", 0) and not boss().call("is_eye_covered", 1), "(no splat on either eye)")
	check_eq(int(arena().call("puddles").call("count")), 0, "no puddle")
	check_eq(teeth_left(), 24, "24 teeth")


func test_the_boss_beaten_clears_the_cup_and_the_cup_is_clear_of_the_spill_zone() -> void:
	await open_arena()
	check(await in_the_slot(), "he stands in the slot: " + describe())
	var c: Node = cup()
	check(c.call("is_solid"), "the cup is solid")
	gs.set("boss_defeated", true) # (a set-up: the boss's end; the fight's last tooth is another suite's)
	check(await until(func() -> bool: return c.call("phase_name") == "gone", 60), "the cup is gone: " + str(c.call("phase_name")))
	check(not c.call("is_solid") and c.call("solid_body") == null, "nothing solid is left of it")
	var span: Vector2 = c.call("span")
	check(span.x == INF, "and it stands nowhere (not in the spill zone)")
	check(arena().call("sight").call("covered_count") == 0 and not arena().call("sight").call("is_blind"), "the eyes are clear")
	check_eq(arena().call("puddles").call("count"), 0, "no puddle")
	check(not c.call("hand_visible"), "no hand")
