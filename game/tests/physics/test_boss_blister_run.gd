extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5b (the blister pop, Phase 2), in the real arena with real input and NO teleport (boss_shell_base.gd). The attack is forced (--boss-attack=blister_pop: it also starts phase 2 with the shell held MELTED).
## 5 blisters swell for 1.0 s while 5 shadows mark the spots: one at his place when the telegraph starts, the others 3.0 m apart to both sides, on the counter, the range and the lid, never on the pan. The blisters
## pop 0.2 s apart in a seeded order, each throws a glob that lands 0.5 s later with a splash of 0.8 m to each side: standing still costs half a heart (once), standing between the shadows costs nothing. The splats are
## harmless and fade after 1 s. The scheduler's rules hold: a pause freezes it, the boss being beaten clears it.
## SET-UP (not movement): the defeat test sets GameState.boss_defeated, as the fight's last tooth does.


func spots() -> Array:
	return runner().get("spots")


func pop_order() -> Array:
	return runner().get("order")


func landed() -> int:
	var node: Node = runner()
	return int(node.get("landed")) if node != null else 0


## Everything of the attack that is still in the tree (blisters, shadows, globs, splats).
func blister_nodes() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")).begins_with("cheese_") and not String(node.get_meta("kind")).begins_with("cheese_strand") \
				and ["cheese_blister", "cheese_blister_shadow", "cheese_glob", "cheese_splat"].has(String(node.get_meta("kind"))):
			n += 1
	return n


## On the lid, released, in the telegraph (the spots are drawn).
func in_the_telegraph() -> bool:
	if not await get_on_lid(2.5):
		return false
	release()
	return await until(func() -> bool: return phase() == "telegraph", 400)


func test_standing_still_costs_half_a_heart_once_and_the_spots_are_where_the_brief_says() -> void:
	await open_arena("blister_pop", true, -1, false, "")
	check_eq(shell_state(), MELTED, "--boss-attack=blister_pop starts phase 2 with the shell MELTED")
	check(await get_on_lid(2.5), "on the lid: " + describe())
	var hearts_before: int = hearts()
	var x_him: float = player.global_position.x
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	var xs: Array = spots()
	check_eq(xs.size(), 5, "five spots")
	check_eq(runner().call("blister_nodes").size(), 5, "five blisters swell")
	check_eq(runner().call("shadow_nodes").size(), 5, "and five shadows mark the spots")
	check(xs.any(func(x: float) -> bool: return absf(x - x_him) < 0.15), "one spot is at his place when the telegraph starts (%.2f in %s)" % [x_him, str(xs)])
	for i: int in range(1, xs.size()):
		check(float(xs[i]) - float(xs[i - 1]) >= 3.0 - 0.001, "the spots are at least 3 m apart (%.2f)" % (float(xs[i]) - float(xs[i - 1])))
	var tops: Array = runner().get("tops")
	var s: Vector3 = lid_span()
	var c: Vector3 = cup_span()
	for i: int in xs.size():
		var x: float = float(xs[i])
		check(x < wall_l().left - 0.5 or x > wall_r().right + 0.5, "spot %d is not on the pan (%.2f)" % [i, x])
		check(c.x == INF or x < c.x or x > c.y, "nor on the cup (%.2f)" % x)
		var want: float = s.z if x >= s.x and x <= s.y else plat("arena_counter").top
		check(absf(float(tops[i]) - want) < 0.01, "spot %d is on a surface of the fight level (top %.2f, lid %s)" % [i, float(tops[i]), str(x >= s.x and x <= s.y)])
		var shadow: Node3D = (runner().call("shadow_nodes") as Array)[i]
		check(absf(shadow.global_position.x - x) < 0.01 and absf(shadow.global_position.y - float(tops[i])) < 0.2, "its shadow is on it")
	check(xs.any(func(x: float) -> bool: return x >= s.x and x <= s.y), "the lid is one of the places (he stands on it)")
	await until(func() -> bool: return phase() == "recovery" or runner() == null, 400)
	check(landed() == 5 or runner() == null, "(all five landed)")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 240), "the attack ends: " + phase())
	check_eq(hearts(), hearts_before - 1, "standing still cost half a heart, once (%d to %d)" % [hearts_before, hearts()])
	check_eq(blister_nodes(), 0, "nothing of it is left: no blister, shadow, glob or splat")


func test_standing_between_the_shadows_costs_nothing_the_pops_are_0_2_s_apart_and_the_splats_are_harmless_and_fade() -> void:
	await open_arena("blister_pop", true, -1, false, "")
	check(await in_the_telegraph(), "in the telegraph: " + describe())
	var hearts_before: int = hearts()
	var xs: Array = spots()
	var first_order: Array = pop_order().duplicate()
	# The gap: the middle between the spot that lands last and its nearest neighbour.
	var last: int = int(first_order[first_order.size() - 1])
	var near: int = last - 1 if last > 0 else last + 1
	var gap_x: float = (float(xs[last]) + float(xs[near])) * 0.5
	var pop_frames: Array[int] = []
	var land_frames: Array[int] = []
	var seen: Array[int] = [0, 0, 0] # popped, landed, the most splats at once
	var watch: Callable = func() -> void:
		var node: Node = runner()
		if node == null:
			return
		if int(node.get("popped")) > seen[0]:
			seen[0] = int(node.get("popped"))
			pop_frames.append(Engine.get_physics_frames())
		if int(node.get("landed")) > seen[1]:
			seen[1] = int(node.get("landed"))
			land_frames.append(Engine.get_physics_frames())
		seen[2] = maxi(seen[2], int(node.call("splat_count")))
	tree.physics_frame.connect(watch)
	check(await walk_to(gap_x, 0.12), "he walks to the middle of a gap (%.2f): %s" % [gap_x, describe()])
	await until(func() -> bool: return runner() == null or landed() >= 5, 300)
	tree.physics_frame.disconnect(watch)
	var splat_peak: int = seen[2]
	check_eq(pop_frames.size(), 5, "five pops")
	check_eq(land_frames.size(), 5, "five landings")
	for i: int in range(1, pop_frames.size()):
		check(absi(pop_frames[i] - pop_frames[i - 1] - 12) <= 2, "the pops are 0.2 s apart (%d frames)" % (pop_frames[i] - pop_frames[i - 1]))
	if pop_frames.size() == 5 and land_frames.size() == 5:
		check(absi(land_frames[0] - pop_frames[0] - 30) <= 3, "a glob lands 0.5 s after it pops (%d frames)" % (land_frames[0] - pop_frames[0]))
	check_eq(hearts(), hearts_before, "standing between the shadows cost nothing")
	check(splat_peak >= 2, "splats lie where they landed (%d)" % splat_peak)
	# A splat is harmless: he steps onto the last one.
	if runner() != null:
		check(await walk_to(float(xs[last]), 0.15), "onto the last splat: " + describe())
		check_eq(hearts(), hearts_before, "a splat does not hurt")
	check(await until(func() -> bool: return runner() == null and phase() == "idle", 240), "the attack ends: " + phase())
	check_eq(blister_nodes(), 0, "every splat has faded (after 1 s) and nothing is left")
	check_eq(hearts(), hearts_before, "still unhurt")


func test_the_order_the_blisters_pop_in_is_seeded() -> void:
	var orders: Array[Array] = []
	for run: int in 2:
		await open_arena("blister_pop", true, -1, false, "")
		check(await in_the_telegraph(), "in the telegraph (run %d): %s" % [run, describe()])
		var picked: Array = pop_order().duplicate()
		orders.append(picked)
		check_eq(picked.size(), 5, "five blisters in an order")
		var sorted: Array = picked.duplicate()
		sorted.sort()
		check_eq(sorted, [0, 1, 2, 3, 4], "every blister pops once")
		await after_each()
	check_eq(orders[0], orders[1], "the same seed gives the same order: %s" % str(orders))


func test_a_paused_game_freezes_the_blisters_and_the_globs_in_the_air() -> void:
	await open_arena("blister_pop", true, -1, false, "")
	check(await in_the_telegraph(), "in the telegraph: " + describe())
	check(await until(func() -> bool: return int(runner().get("popped")) >= 2 and int(runner().call("glob_count")) > 0, 200), "globs fly: " + phase())
	var popped: int = int(runner().get("popped"))
	var globs: Array = []
	for g: Node in tree.root.find_children("Glob_*", "", true, false):
		globs.append([g, g.global_position])
	check(globs.size() > 0, "a glob is in the air")
	tree.paused = true
	await frames(90)
	check_eq(int(runner().get("popped")), popped, "no blister pops while the game is paused")
	for entry: Array in globs:
		if is_instance_valid(entry[0]):
			check((entry[0] as Node3D).global_position.is_equal_approx(entry[1]), "the glob hangs still")
	tree.paused = false
	check(await until(func() -> bool: return int(runner().get("popped")) > popped, 60), "it goes on when the game does")


func test_the_boss_being_beaten_clears_the_attack() -> void:
	await open_arena("blister_pop", true, -1, false, "")
	check(await in_the_telegraph(), "in the telegraph: " + describe())
	check(await until(func() -> bool: return int(runner().get("popped")) >= 1, 200), "the first has popped")
	gs.set("boss_defeated", true) # set-up: what the last tooth does
	check(await until(func() -> bool: return phase() == "stopped", 30), "the scheduler stops: " + phase())
	check_eq(blister_nodes(), 0, "no blister, glob, splat or shadow is left")
	check(runner() == null, "and no runner")
