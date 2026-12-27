extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-2b: the egg stare slam in the real arena, with real input and no teleport (arena_attack_base.gd). Telegraph 1.2 s: both egg eyes glow and a shadow follows him; the spot locks 0.6 s before
## impact and the shadow stops. Standing still costs 1 heart once with a knockback away from the pan; walking away once the shadow has stopped costs nothing; it works on both sides of the pan (the right
## side is reached by rolling through the boss); it lies there 0.5 s, harmless, then pulls back; the boss's own collider never changes; a roll into the boss mid-slam cancels it.


func eyes_glow() -> bool:
	return bool(arena().call("boss").call("is_eyes_glowing"))


func arm_parts_visible() -> int:
	var n: int = 0
	var node: Node = runner()
	if node == null:
		return 0
	for part: MeshInstance3D in node.call("parts"):
		if part.visible:
			n += 1
	return n


## He is on the lid, 2.5 m from its right edge, the slam forced, the scheduler released.
func ready_on_lid() -> bool:
	if not await get_on_lid(2.5):
		return false
	release()
	return await at_phase("telegraph", 400)


func test_standing_still_costs_one_heart_once_with_a_knockback_away_from_the_pan_and_the_timing_is_the_briefs() -> void:
	await open_arena(SLAM)
	check(await get_on_lid(2.5), "he stands on the lid: " + describe())
	var solid: StaticBody3D = arena().call("boss").call("solid")
	var solid_size: Vector3 = ((solid.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	var solid_at: Vector3 = solid.position
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	var t0: int = Engine.get_physics_frames()
	check(eyes_glow(), "both egg eyes glow")
	var shadow: MeshInstance3D = runner().call("shadow")
	check(shadow != null and shadow.visible, "a shadow is under him")
	var start_x: float = player.global_position.x
	check(absf(shadow.global_position.x - start_x) < 0.1, "right under him (%.2f, %.2f)" % [shadow.global_position.x, start_x])
	var lid_top: float = lid_span().z
	check(absf(shadow.global_position.y - lid_top) < 0.1, "on the lid he stands on, not the counter (y %.2f, the lid's top %.2f)" % [shadow.global_position.y, lid_top])
	check(await at_phase("active", 120), "the slam begins")
	check(absi((Engine.get_physics_frames() - t0) - 72) <= 3, "after 1.2 s (%d frames)" % (Engine.get_physics_frames() - t0))
	check(absf(float(runner().get("locked_x")) - start_x) < 0.3, "it is on the spot he stood on")
	var t_act: int = Engine.get_physics_frames()
	check(await at_phase("recovery", 30), "it has landed")
	check(absi((Engine.get_physics_frames() - t_act) - 9) <= 2, "in 0.15 s (%d frames)" % (Engine.get_physics_frames() - t_act))
	check(await until(func() -> bool: return hearts() < 14, 5), "it hurts")
	check_eq(hearts(), 12, "1 heart")
	check(not eyes_glow(), "the eyes stop glowing")
	check(await until(func() -> bool: return player.global_position.x < start_x - 0.3, 20), "knocked away from the pan, to the left (%.2f from %.2f)" % [player.global_position.x, start_x])
	check(arm_parts_visible() > 0, "it lies there")
	var t_rec: int = Engine.get_physics_frames()
	check(await at_phase("idle", 90), "it pulls back and ends")
	check(absi((Engine.get_physics_frames() - t_rec) - 54) <= 4, "0.9 s of recovery: 0.5 s lying, 0.4 s pulling back (%d frames)" % (Engine.get_physics_frames() - t_rec))
	await frames(40)
	check_eq(hearts(), 12, "once: nothing more from this attack")
	check_eq(leftovers(), 0, "nothing of it is left")
	check(solid.position.is_equal_approx(solid_at) and ((solid.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(solid_size), "the boss's own collider in the pan is as it was")
	check_eq(teeth_left(), 24, "and the teeth")


func test_the_shadow_follows_him_until_it_locks_0_6_s_before_impact_and_stops() -> void:
	await open_arena(SLAM)
	check(await ready_on_lid(), "the telegraph begins")
	var shadow: MeshInstance3D = runner().call("shadow")
	var s: Vector3 = lid_span()
	Input.action_press("move_left")
	var f0: int = Engine.get_physics_frames()
	var x_at_lock: float = INF
	var shadow_at_lock: float = INF
	var followed: bool = true
	for i: int in 70:
		await tree.physics_frame
		if phase() != "telegraph":
			break
		var t: float = float(Engine.get_physics_frames() - f0) / 60.0
		if not bool(runner().get("locked")):
			followed = followed and absf(shadow.global_position.x - player.global_position.x) < 0.35
		elif x_at_lock == INF:
			x_at_lock = player.global_position.x
			shadow_at_lock = shadow.global_position.x
			check(absf(t - 0.75) < 0.1, "it locked 0.6 s before the impact: %.2f s into the 1.2 s telegraph" % t)
	Input.action_release("move_left")
	check(followed, "until then the shadow went with him")
	check(shadow_at_lock != INF, "it locked")
	await frames(10)
	check(absf(shadow.global_position.x - shadow_at_lock) < 0.01, "and then it stood still while he walked on (%.2f, he is at %.2f)" % [shadow.global_position.x, player.global_position.x])
	check(absf(player.global_position.x - shadow_at_lock) > 0.5, "he is well clear of it")
	check_eq(s.x < s.y, true, "(on the lid)")


func test_walking_away_when_the_shadow_stops_costs_nothing() -> void:
	await open_arena(SLAM)
	check(await ready_on_lid(), "the telegraph begins")
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the spot locks")
	var locked: float = float(runner().get("locked_x"))
	Input.action_press("move_left") # away from the pan, along the lid
	check(await at_phase("recovery", 90), "it lands")
	Input.action_release("move_left")
	check(absf(player.global_position.x - locked) > 1.5, "he is more than the half width clear (%.2f m)" % (player.global_position.x - locked))
	await frames(60)
	check_eq(hearts(), 14, "nothing lost")
	check(await at_phase("idle", 90), "it ends")
	check_eq(leftovers(), 0, "nothing left")


func test_it_works_on_the_right_of_the_pan_too_knocking_him_to_the_right() -> void:
	await open_arena(SLAM)
	check(await get_on_lid(2.5), "he is on the lid")
	check(await get_right_of_pan(), "he rolled through the boss: " + describe())
	check(await walk_to(wall_r().right + 1.2), "he stands 1.2 m right of the pan (the first step is 3.8 m from it): " + describe())
	var start_x: float = player.global_position.x
	release()
	check(await at_phase("telegraph", 600), "the telegraph begins")
	check_eq(float(runner().get("side")), 1.0, "the stretch comes from the right side of the mass")
	check(await at_phase("recovery", 120), "it lands")
	check(await until(func() -> bool: return hearts() < 14, 5), "it hurts")
	check_eq(hearts(), 12, "1 heart")
	check(await until(func() -> bool: return player.global_position.x > start_x + 0.3, 20), "knocked away from the pan, to the right (%.2f from %.2f)" % [player.global_position.x, start_x])
	check(await at_phase("idle", 90), "it ends")
	await frames(30)
	check_eq(hearts(), 12, "once")
	# And walking away on this side costs nothing.
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	await walk_to(wall_r().right + 0.7)
	gs.set("hearts", 14)
	check(await at_phase("telegraph", 600), "the next one begins")
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the spot locks")
	var locked: float = float(runner().get("locked_x"))
	Input.action_press("move_right") # away from the pan: toward the shelf's steps
	check(await at_phase("recovery", 90), "it lands")
	Input.action_release("move_right")
	check(player.global_position.x - locked > 1.5, "he is clear of it (%.2f m)" % (player.global_position.x - locked))
	await frames(40)
	check_eq(hearts(), 14, "nothing lost")


func test_it_is_used_only_within_9_m_of_the_pans_outer_wall() -> void:
	await open_arena(SLAM)
	check(await get_on_lid(9.5), "he stands on the lid")
	var x: float = player.global_position.x
	var distance: float = wall_l().left - x
	check(distance > 9.0, "more than 9 m from the pan's outer wall (%.2f m)" % distance)
	release()
	await frames(60 * 6)
	check(phase() == "idle" and runner() == null, "out of reach it never starts: " + phase())
	Input.action_press("move_right")
	check(await at_phase("telegraph", 400), "once he walks within 9 m it starts: " + describe())
	Input.action_release("move_right")


func test_rolling_into_the_boss_in_the_telegraph_cancels_the_slam_and_leaves_nothing() -> void:
	await open_arena(SLAM)
	check(await get_on_lid(2.5), "he is on the lid")
	check(await get_off_lid_right(1.2), "off its right edge")
	check(await over_the_cup(1.0), "over the water cup")
	var rim: LayoutGeometryScript.Placed = wall_l()
	check(await hop_onto(rim.left, rim.right, rim.top, 1.0), "he stands on the near rim: " + describe())
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	await frames(30)
	check(eyes_glow() and runner() != null, "the eyes glow, the slam is under way")
	await roll_toward(1.0)
	check(await until(func() -> bool: return bool(arena().call("inside").get("inside")), 60), "he is inside the boss: " + describe())
	await frames(2)
	check(phase() == "idle" and runner() == null, "the slam is cancelled: " + phase())
	check(not eyes_glow(), "the eyes do not glow")
	check_eq(leftovers(), 0, "no stretch, no shadow")
	check_eq(tree.root.find_children("Arm_*", "MeshInstance3D", true, false).size(), 0, "none in the tree")
	check_eq(tree.root.find_children("SlamShadow", "MeshInstance3D", true, false).size(), 0, "no shadow in the tree")
	check_eq(hearts(), 14, "nothing lost")
	for i: int in 8:
		await frames(30)
		check(phase() == "idle", "inside it never starts one (%.1f s in)" % (float(i + 1) * 0.5))
