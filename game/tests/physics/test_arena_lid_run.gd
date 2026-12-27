extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-2b: the solid lid in the real arena, real input, no teleport. The cast-iron lid is solid and standable from the moment it lies on the counter: from the start whenever the emerge is skipped
## or already played, and at the end of the slide when it is played; no special needed first. He hops onto it and over it to the pan's near rim from the debug start, and onto it from its far side too.
## Pushing it (special) still works and pins what is under it; the lid stays solid. The boil-over wave costs nothing on the lid; the noodle lash, the 떡 spit and (in test_boss_slam_run) the egg slam all land on the lid's top.


func test_the_lid_is_solid_and_standable_from_the_start_without_the_special() -> void:
	await open_arena("")
	var node: Node3D = lid()
	check(node != null and node.call("is_solid"), "the lid is solid from the start (no emerge): " + describe())
	check_eq(int(node.get("phase")), 0, "and it is still READY: nothing was pushed")
	check(not bool(node.get("used")), "not used")
	var s: Vector3 = lid_span()
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	check(absf(s.z - counter.top - 6.0 * 0.1745) < 0.02, "6 cm 🔍 high: its top is %.2f m over the counter" % (s.z - counter.top))
	# Walking into it only blocks.
	Input.action_press("move_right")
	await frames(90)
	Input.action_release("move_right")
	check(player.global_position.x < s.x, "he walks into its side and is stopped (x %.2f, its left edge %.2f)" % [player.global_position.x, s.x])


func test_from_the_debug_start_he_hops_onto_the_lid_and_over_it_to_the_pan_rim_without_the_special() -> void:
	await open_arena("")
	var node: Node3D = lid()
	var s: Vector3 = lid_span()
	check(await hop_onto(s.x, s.y, s.z, 1.0), "he hops onto the lid from its left: " + describe())
	check(absf(feet_y() - s.z) < 0.15, "standing on its top")
	check(await walk_to(s.y - 1.0), "across the lid to its right edge")
	var rim: LayoutGeometryScript.Placed = wall_l()
	check(await get_off_lid_right(1.2), "off its right edge onto the counter")
	check(await over_the_cup(1.0), "over the water cup (it stands between the lid and the pan): " + describe())
	check(await hop_onto(rim.left, rim.right, rim.top, 1.0), "and onto the pan's near rim: " + describe())
	check_eq(int(node.get("phase")), 0, "the lid was never pushed (READY)")
	check(node.call("is_solid"), "and is still solid")
	check_eq(hearts(), 14, "unhurt")


func test_from_the_far_side_he_hops_back_onto_the_lid_and_down_to_the_counter() -> void:
	await open_arena("")
	var s: Vector3 = lid_span()
	check(await get_on_lid(1.0), "he is on the lid")
	check(await get_off_lid_right(1.5), "off its right edge")
	check(await hop_onto(s.x, s.y, s.z, -1.0), "he hops back onto the lid from its right side: " + describe())
	check(await walk_to(s.x + 1.0), "across to its left edge")
	check(await walk_to(s.x - 1.5), "and off it, down to the counter (a walk off the edge)")
	check(player.get("grounded") and absf(feet_y() - plat("arena_counter").top) < 0.15, "standing on the counter again: " + describe())


func test_with_the_boss_up_the_special_no_longer_pushes_the_lid_it_stuns_the_boss_and_the_lid_comes_back_solid() -> void:
	# Task 3d-3b: the special beside the lid (now 2 나트륨) sends it onto the boss for the steam stun (test_arena_lid_stun_run.gd has the details); it was a push that pinned what was under it.
	await open_arena("")
	var node: Node3D = lid()
	var s: Vector3 = lid_span()
	check(await walk_to(s.x - 0.5, 0.3), "he walks up to its left side: " + describe())
	gs.call("add_sodium", 2) # (set-up: the 나트륨 the special costs)
	await tap("special")
	check(await until(func() -> bool: return bool(arena().call("lid_stun").call("in_use")), 30), "the lid leaves its place (it does not stay where it was pushed)")
	check(await until(func() -> bool: return int(arena().call("lid_stun").get("phase")) == 0, 600), "and comes back after the stun")
	await frames(10)
	check(node.call("is_solid"), "solid again")
	check(absf(node.global_position.y - plat("arena_counter").top) < 0.05, "it lies on the counter")
	check(await hop_onto(s.x, s.y, s.z, 1.0), "and he still hops onto it: " + describe())
	check_eq(hearts(), 14, "unhurt")


func test_with_the_emerge_the_lid_is_solid_the_moment_it_lies_on_the_counter() -> void:
	await open_arena("", true, -1, true)
	var node: Node3D = lid()
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	# The emerge plays when he stands in the arena: he is on the debug start already.
	check(await until(func() -> bool: return bool(arena().get("emerging")), 120), "the emerge starts: " + describe())
	check(await until(func() -> bool: return not bool(arena().get("emerging")), 900), "and ends")
	check(node.call("is_solid"), "the lid is solid at the end of the slide")
	check(absf(node.global_position.y - counter.top) < 0.02 and int(node.get("phase")) == 0, "on the counter, READY: no special needed")
	var s: Vector3 = lid_span()
	check(await hop_onto(s.x, s.y, s.z, 1.0), "he hops onto it: " + describe())


func test_on_the_lid_the_wave_costs_nothing_and_the_lid_does_not_move() -> void:
	await open_arena(WAVE)
	check(await get_on_lid(2.5), "he is on the lid")
	var at: Vector3 = lid().global_position
	release()
	check(await at_phase("active", 400), "the sauce spills")
	check_eq(tree.root.find_children("Wave_*", "MeshInstance3D", true, false).size(), 2, "two waves")
	check(await at_phase("idle", 600), "it ends")
	check_eq(hearts(), 14, "nothing lost on the lid")
	check(player.get("grounded") and absf(feet_y() - lid_span().z) < 0.15, "still standing on it")
	check(lid().global_position.distance_to(at) < 0.05, "the wave did not move it")


func test_on_the_lid_the_lash_hits_and_lands_on_its_top() -> void:
	await open_arena(LASH)
	check(await get_on_lid(2.5), "he is on the lid")
	var top: float = lid_span().z
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	check(await at_phase("active", 90), "the whip begins")
	check(absf(float(runner().get("locked_top")) - top) < 0.1, "it is aimed at the lid's top (%.2f of %.2f)" % [float(runner().get("locked_top")), top])
	check(await at_phase("recovery", 60), "it has landed")
	check(await until(func() -> bool: return hearts() < 14, 5), "it hits him on the lid")
	check_eq(hearts(), 12, "1 heart")
	check(await at_phase("idle", 90), "it ends")


func test_on_the_lid_the_spit_lands_on_its_top() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he is on the lid")
	var s: Vector3 = lid_span()
	release()
	check(await at_phase("telegraph", 400), "the spit begins")
	check(await at_phase("idle", 900), "it ends")
	check_eq(spat().call("lying_count"), 3, "three lie around")
	for n: MeshInstance3D in spat().call("lying"):
		check(n.global_position.x >= s.x and n.global_position.x <= s.y and absf(n.global_position.y - (s.z + float(spat().call("radius_m")))) < 0.06, "it lies on the lid's top (y %.2f)" % n.global_position.y)
