extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-3a: sauce on the egg eyes and the puddles of the boil-over, in the real arena with real input and no teleport (arena_attack_base.gd: he hops onto the lid and stands on it, a real tap of the sauce
## button fires the flick). The flick is his from the arena's start; one flick from within 8 m of the pan's outer wall covers one eye (it clears after 6 s), two blind the boss for 5 s (the yolks swing, the
## sauce costs the normal 1 each, no tooth is lost) and then the eyes can't be covered for 6 s; from farther away a flick does nothing. A blind boss's lash, slam and spit land at least 4 m from him on the
## fight level, so standing still through them costs nothing; the wave is unchanged. Each wave leaves 2 puddles per side for 8 s, never more than 4, +1 sauce when he touches one, never above 7.
## (One set-up pokes a number and says so: the sauce he starts with is topped up.)

const SAUCE_TOP_UP: int = 4


func sight() -> Node:
	return arena().call("sight")


func boss() -> Node:
	return arena().call("boss")


func fight() -> Node:
	return arena().call("fight")


func sauce() -> int:
	return int(gs.get("sauce"))


## One real tap of the sauce button, then the shot's flight.
func flick() -> void:
	await tap("sauce_attack")
	await frames(30)


## Waits (real frames) until the attack that began has ended: back to idle.
func attack_over(max_frames: int = 900) -> bool:
	return await until(func() -> bool: return phase() == "idle" and runner() == null, max_frames)


## A flick from the lid (2.5 m from its right edge: 6.4 m from the pan's wall), facing right.
func on_the_lid() -> bool:
	return await get_on_lid(2.5)


func test_the_flick_is_unlocked_in_the_arena_and_costs_the_normal_sauce() -> void:
	await open_arena()
	check(bool(gs.call("has_skill", "sauce_flick")), "the flick is his at kitchen_arena_start")
	check(sauce() >= 1, "and he has sauce: %d" % sauce())
	check(await on_the_lid(), "he stands on the lid: " + describe())
	var before: int = sauce()
	await tap("sauce_attack")
	check_eq(sauce(), before - 1, "one flick costs the normal 1 sauce")


func test_one_flick_covers_one_eye_for_6_s_and_two_blind_him_for_5_s_then_the_sauce_slides_off_for_6_s() -> void:
	await open_arena()
	gs.call("add_sauce", SAUCE_TOP_UP) # (a set-up: 3 sauce at the start, and this uses 4)
	check(await on_the_lid(), "he stands on the lid: " + describe())
	var s: Node = sight()
	var b: Node = boss()
	var yolk_rest: Array[Vector2] = b.call("yolk_offsets")
	var start: int = sauce()
	# One flick: one eye covered, a visible splat, no blindness, the normal cost, nothing for a tooth.
	await flick()
	check_eq(int(s.call("covered_count")), 1, "one flick covers one eye")
	check(b.call("is_eye_covered", 0) or b.call("is_eye_covered", 1), "with a visible splat")
	check(not bool(s.call("is_blind")), "one eye is not blind")
	check_eq(sauce(), start - 1, "it cost 1 sauce")
	check_eq(teeth_left(), 24, "no tooth is lost")
	var first_eye: int = 0 if b.call("is_eye_covered", 0) else 1
	# The second flick covers the other eye: blind.
	await frames(10)
	await flick()
	check_eq(int(s.call("covered_count")), 2, "the second flick covers the other eye")
	check(bool(s.call("is_blind")), "both covered: blind")
	check(b.call("is_eye_covered", 0) and b.call("is_eye_covered", 1), "a splat on each")
	check_eq(sauce(), start - 2, "two flicks cost 2 sauce")
	check_eq(teeth_left(), 24, "still no tooth lost")
	check(absf(float(s.get("blind_left")) - 5.0) < 0.7, "blind for about 5 s: %.2f" % float(s.get("blind_left")))
	# The yolks swing about wildly (further than they ever move to follow him).
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in 60:
		await tree.physics_frame
		for off: Vector2 in b.call("yolk_offsets"):
			lo = Vector2(minf(lo.x, off.x), minf(lo.y, off.y))
			hi = Vector2(maxf(hi.x, off.x), maxf(hi.y, off.y))
	check(hi.x - lo.x > 0.2 and hi.y - lo.y > 0.2, "the yolks swing about: x %.2f, y %.2f" % [hi.x - lo.x, hi.y - lo.y])
	check(yolk_rest.size() == 2, "(two yolks)")
	# Five seconds on, sight returns and both clear.
	check(await until(func() -> bool: return not bool(s.call("is_blind")), 330), "sight returns")
	check_eq(int(s.call("covered_count")), 0, "both eyes clear")
	check(not b.call("is_eye_covered", 0) and not b.call("is_eye_covered", 1) and first_eye >= 0, "no splat left")
	check(bool(s.call("is_immune")), "and the sauce now slides off")
	# During those 6 s a flick does nothing (it still costs).
	await frames(30)
	var now: int = sauce()
	await flick()
	check_eq(int(s.call("covered_count")), 0, "a flick in the 6 s covers nothing")
	check_eq(sauce(), now - 1, "(it cost its sauce)")
	check(await until(func() -> bool: return not bool(s.call("is_immune")), 420), "the 6 s end")
	await frames(10)
	await flick()
	check_eq(int(s.call("covered_count")), 1, "after that an eye can be covered again")


func test_a_covered_eye_clears_after_6_s() -> void:
	await open_arena()
	check(await on_the_lid(), "he stands on the lid: " + describe())
	var s: Node = sight()
	await flick()
	check_eq(int(s.call("covered_count")), 1, "one eye covered")
	var t0: int = Engine.get_physics_frames()
	await frames(300)
	check_eq(int(s.call("covered_count")), 1, "still covered after 5 s")
	check(await until(func() -> bool: return int(s.call("covered_count")) == 0, 120), "clear after 6 s")
	var seconds: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(seconds > 5.5 and seconds < 6.6, "(%.2f s)" % seconds)
	check(not bool(s.call("is_blind")) and not bool(s.call("is_immune")), "never blind, and no immunity")
	check(not boss().call("is_eye_covered", 0) and not boss().call("is_eye_covered", 1), "no splat")


func test_a_flick_from_out_of_range_does_nothing() -> void:
	await open_arena()
	check(await get_on_lid(9.8), "he stands on the lid near its left end: " + describe())
	var s: Node = sight()
	var reach: float = float(s.call("reach_distance", player.global_position.x))
	check(reach > 8.0, "more than 8 m from the pan's wall: %.2f" % reach)
	var start: int = sauce()
	await flick()
	await flick()
	check_eq(int(s.call("covered_count")), 0, "two flicks from here cover nothing")
	check_eq(int(s.get("shots_taken")), 0, "none was taken over")
	check(not bool(s.call("is_blind")), "he is not blind")
	check(sauce() <= start - 1, "(they cost their sauce)")
	check_eq(teeth_left(), 24, "no tooth is lost")


## Blinds him with two real flicks from the lid, and lets the scheduler go.
func blind_and_release() -> bool:
	gs.call("add_sauce", SAUCE_TOP_UP) # (a set-up: sauce for two flicks)
	if not await on_the_lid():
		return false
	await flick()
	await frames(10)
	await flick()
	if not bool(sight().call("is_blind")):
		return false
	release()
	return true


func test_blind_he_can_stand_still_through_a_lash_and_it_lands_at_least_4_m_away() -> void:
	await open_arena(LASH)
	check(await blind_and_release(), "blind, on the lid, the scheduler let go: " + describe())
	var x: float = player.global_position.x
	check(await at_phase("telegraph", 400), "the lash begins: " + describe())
	check(await at_phase("active", 90), "it whips")
	var node: Node = runner()
	var spot: float = float(node.get("locked_x"))
	check(absf(spot - x) >= 4.0, "its spot is %.2f m from him" % absf(spot - x))
	check(absf(float(node.get("locked_top")) - plat("arena_counter").top) < 0.05, "on the fight level")
	check(await attack_over(), "it ends: " + describe())
	check_eq(hearts(), 14, "standing still cost nothing")
	check(bool(sight().call("is_blind")), "(he was blind through it)")


func test_blind_he_can_stand_still_through_a_slam_and_its_shadow_shows_the_wrong_spot() -> void:
	await open_arena(SLAM)
	check(await blind_and_release(), "blind, on the lid, the scheduler let go: " + describe())
	var x: float = player.global_position.x
	check(await at_phase("telegraph", 400), "the stare begins: " + describe())
	await frames(20)
	var shadow: MeshInstance3D = runner().call("shadow")
	check(absf(shadow.global_position.x - x) >= 4.0, "its shadow is %.2f m from him" % absf(shadow.global_position.x - x))
	check(await at_phase("active", 120), "the arm stretches")
	var node: Node = runner()
	check(absf(float(node.get("locked_x")) - x) >= 4.0 and absf(float(node.get("locked_top")) - plat("arena_counter").top) < 0.05, "it lands on a spot %.2f m away on the fight level" % absf(float(node.get("locked_x")) - x))
	check(await attack_over(), "it ends: " + describe())
	check_eq(hearts(), 14, "standing still cost nothing")
	check(bool(sight().call("is_blind")), "(he was blind through it)")


func test_blind_he_can_stand_still_through_a_spit_and_the_rice_cakes_land_at_least_4_m_away() -> void:
	await open_arena(SPIT)
	check(await blind_and_release(), "blind, on the lid, the scheduler let go: " + describe())
	var x: float = player.global_position.x
	var seen: Dictionary = {}
	var nearest: float = INF
	check(await at_phase("telegraph", 400), "the spit begins: " + describe())
	for i: int in 400:
		await tree.physics_frame
		for n: MeshInstance3D in spat().call("nodes"):
			if String(n.get_meta("state")) == "landed" and not seen.has(n.name):
				seen[n.name] = true
				nearest = minf(nearest, absf(n.global_position.x - x))
		if phase() == "idle" and runner() == null and seen.size() >= 3:
			break
	check(seen.size() >= 3, "three rice cakes landed (%d)" % seen.size())
	check(nearest >= 4.0 - 0.3, "none landed nearer than 4 m (%.2f)" % nearest)
	check_eq(hearts(), 14, "standing still cost nothing")


func test_the_wave_is_unchanged_while_blind() -> void:
	await open_arena(WAVE)
	gs.call("add_sauce", SAUCE_TOP_UP) # (a set-up: sauce for two flicks)
	check(await on_the_lid(), "he stands on the lid: " + describe())
	check(await get_off_lid_right(0.55), "and in the slot beside it: " + describe())
	await flick()
	await frames(10)
	await flick()
	check(bool(sight().call("is_blind")), "blind")
	release()
	check(await at_phase("active", 400), "the boil-over spills: " + describe())
	check(await until(func() -> bool: return hearts() < 14, 360), "the wave hurts him where he stands (blind or not): hearts %d" % hearts())
	check(await attack_over(900), "it ends")


func test_each_wave_leaves_two_puddles_on_a_side_for_8_s_that_give_sauce_never_above_7_and_never_more_than_4() -> void:
	await open_arena(WAVE)
	check(await on_the_lid(), "he stands on the lid (a jump over, a lid under him: the wave cannot touch him): " + describe())
	var puddles: Node = arena().call("puddles")
	check_eq(int(puddles.call("count")), 0, "none yet")
	release()
	check(await at_phase("active", 400), "the boil-over spills: " + describe())
	check(await until(func() -> bool: return int(puddles.call("count")) >= 4, 400), "the waves fade at the walls and leave puddles: %d" % int(puddles.call("count")))
	check(await attack_over(), "the wave is over")
	hold() # (no second wave while he walks to a puddle)
	var born: int = Engine.get_physics_frames()
	var most: int = 0
	var left_side: Array[float] = []
	var right_side: Array[float] = []
	var s: Vector3 = lid_span()
	var cup_x: Vector3 = cup_span()
	for x: float in puddles.call("positions"):
		if x < wall_l().left:
			left_side.append(x)
		else:
			right_side.append(x)
		check(not (x > s.x - 0.5 and x < s.y + 0.5), "a puddle at %.2f is not on the lid" % x)
		check(not (x > cup_x.x - 0.5 and x < cup_x.y + 0.5), "or on the cup")
		check(not (x > wall_l().left - 0.5 and x < wall_r().right + 0.5), "or on the pan")
		check(x < plat("arena_shelf_step_1").left - 0.5, "or on the shelf's steps")
	check_eq(left_side.size(), 2, "two on the left of the pan")
	check_eq(right_side.size(), 2, "two on the right of the pan")
	# Walk to the nearest one on the left and touch it: +1 sauce.
	var start: int = sauce()
	var aim: float = left_side[0]
	for x: float in left_side:
		if absf(x - player.global_position.x) < absf(aim - player.global_position.x):
			aim = x
	check(await walk_to(aim, 0.2), "he walks to it: " + describe())
	await frames(10)
	check_eq(sauce(), start + 1, "touching a puddle gave +1 sauce")
	# Never more than 4 at once, whatever the next waves bring.
	release()
	for i: int in 700:
		await tree.physics_frame
		most = maxi(most, int(puddles.call("count")))
	check(most <= 4, "at most 4 existed (%d)" % most)
	var age: float = float(Engine.get_physics_frames() - born) / 60.0
	check(age > 10.0, "(%.1f s watched)" % age)


func test_a_full_sauce_bar_takes_nothing_from_a_puddle_and_the_puddle_stays() -> void:
	await open_arena(WAVE)
	check(await on_the_lid(), "he stands on the lid: " + describe())
	gs.call("add_sauce", 7) # (a set-up: a full bar)
	check_eq(sauce(), 7, "full")
	var puddles: Node = arena().call("puddles")
	release()
	check(await until(func() -> bool: return int(puddles.call("count")) >= 4, 700), "the puddles lie: %d" % int(puddles.call("count")))
	var xs: Array[float] = puddles.call("positions")
	var aim: float = xs[0]
	for x: float in xs:
		if x < wall_l().left and (aim >= wall_l().left or absf(x - player.global_position.x) < absf(aim - player.global_position.x)):
			aim = x
	check(await walk_to(aim, 0.2), "he walks onto one: " + describe())
	await frames(20)
	check_eq(sauce(), 7, "never above 7")
	check(int(puddles.call("count")) >= 1, "and the puddle is still there")
