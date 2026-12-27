extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-3b: the hidden 간장 shelf in the real arena, real input, no teleport (arena_attack_base.gd). From kitchen_arena_start he gets past the boss (lid, cup, rim, a roll through the mass), up the steps and onto
## the spice shelf, hops up the spice box and the oil jar and left onto the hidden shelf, rolls the 간장 bottle over, and slams / stomps on it for +3 나트륨 each, five squirts and no more. The spit still aims at
## him up there; a death puts the bottle upright with all its squirts again. SET-UP POKE (not the thing under test): GameState.sodium is set to 0 before each hit so the bar's cap (7) never hides a squirt.

## He slams from this high above the bottle's top (as the kitchen test does).
const DROP_HEIGHT_M: float = 2.0


func soy_bottle() -> Node3D:
	return arena().call("soy_bottle") as Node3D


func soy_drip() -> Node3D:
	return arena().call("soy_drip") as Node3D


func soy_shelf() -> LayoutGeometryScript.Placed:
	return plat("arena_soy_shelf")


func on_top_of(id: String) -> bool:
	var p: LayoutGeometryScript.Placed = plat(id)
	return player.get("grounded") and player.global_position.x >= p.left and player.global_position.x <= p.right and absf(feet_y() - p.top) < 0.15


## Real input (the way test_arena_run's hop_route does it): holds right and jumps whenever the next platform of `ids` is higher than his feet and a short way ahead, until he stands on the last one.
func hop_steps(ids: Array[String], max_frames: int = 1800) -> bool:
	Input.action_press("move_right")
	var arrived: bool = false
	var since: int = -100
	var aim: LayoutGeometryScript.Placed = null
	for i: int in max_frames:
		await tree.physics_frame
		if on_top_of(ids[ids.size() - 1]):
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		var grounded: bool = player.get("grounded")
		var x: float = player.global_position.x
		if grounded:
			Input.action_press("move_right")
		elif aim != null and (x - aim.left) > 0.1:
			Input.action_release("move_right")
		if grounded and i - since > 27:
			var feet: float = feet_y()
			for id: String in ids:
				var p: LayoutGeometryScript.Placed = plat(id)
				if p.top > feet + 0.05 and (p.left - x) < 1.5 and (p.right - x) > 0.3 and p.top - feet < 2.0:
					Input.action_press("jump")
					since = i
					aim = p
					break
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(6)
	return arrived


## Real input: past the boss, up the steps and the spice shelf, up the box and the jar, and left onto the hidden shelf. True when he stands on it.
func climb_to_the_soy_shelf() -> bool:
	if not await get_on_lid(2.5):
		return false
	if not await get_right_of_pan():
		return false
	if not await hop_steps(["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4", "arena_shelf"]):
		return false
	# the way to the tin is clear: he can walk the shelf from its left end to the box.
	if not await walk_to(plat("arena_spice_box").left - 0.7, 0.3):
		return false
	for id: String in ["arena_spice_box", "arena_spice_jar"]:
		var p: LayoutGeometryScript.Placed = plat(id)
		if not await hop_onto(p.left, p.right, p.top, 1.0):
			return false
	return await hop_to_the_soy_shelf()


## From the jar's top: left and a full jump (held 26 frames) over the tin's end onto the hidden shelf (a gap of 2.1 m): he lets go of the walk key once over it, so he lands on it.
func hop_to_the_soy_shelf() -> bool:
	var soy: LayoutGeometryScript.Placed = soy_shelf()
	Input.action_press("move_left")
	await frames(2)
	Input.action_press("jump")
	var arrived: bool = false
	for i: int in 120:
		await tree.physics_frame
		if i == 26:
			Input.action_release("jump")
		if player.global_position.x < soy.right - 0.5:
			Input.action_release("move_left")
		if i > 10 and player.get("grounded") and player.global_position.x >= soy.left and player.global_position.x <= soy.right and absf(feet_y() - soy.top) < 0.15:
			arrived = true
			break
	Input.action_release("jump")
	Input.action_release("move_left")
	await frames(6)
	return arrived


func roll_into_it() -> void:
	var b: Node3D = soy_bottle()
	var toward: String = "move_right" if b.global_position.x > player.global_position.x else "move_left"
	Input.action_press(toward)
	await frames(2)
	await tap("roll")
	await until(func() -> bool: return b.get("fallen"), 60)
	Input.action_release(toward)
	await frames(30)


func hit_from_above(how: String) -> void:
	var b: Node3D = soy_bottle()
	# He walks over it and jumps; in the air a roll slams, a look-down stomps (a real player's way).
	var walk_dir: String = "move_left" if player.global_position.x > b.global_position.x else "move_right"
	var dx: float = player.global_position.x - b.global_position.x
	if absf(dx) > 0.9:
		Input.action_press(walk_dir)
		await until(func() -> bool: return absf(player.global_position.x - b.global_position.x) < 0.6, 90)
		Input.action_release(walk_dir)
	Input.action_press("jump")
	await frames(22)
	Input.action_release("jump")
	await frames(10)
	if how == "slam":
		await tap("roll")
	else:
		await tap("look_down")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(10)


func test_the_hidden_shelf_is_in_the_arena_with_the_bottle_standing_and_a_drip_and_he_climbs_to_it() -> void:
	await open_arena("")
	var b: Node3D = soy_bottle()
	check(b != null and not b.get("fallen") and int(b.get("squirts_left")) == 5, "the bottle stands with 5 squirts: " + describe())
	check(b.get_script().resource_path == "res://items/ganjang_bottle.gd", "it is the dining room's own bottle")
	var soy: LayoutGeometryScript.Placed = soy_shelf()
	check(absf(b.global_position.y - soy.top) < 0.05 and b.global_position.x > soy.left and b.global_position.x < soy.right, "on the hidden shelf")
	check(soy_drip() != null, "a drip falls from it")
	check(await climb_to_the_soy_shelf(), "he climbs: past the boss, up the jars and onto the hidden shelf: " + describe())
	check(absf(feet_y() - soy.top) < 0.15 and player.global_position.x > soy.left and player.global_position.x < soy.right, "he stands on it")
	check(not bool(b.get("fallen")), "the bottle still stands")
	check(await until(func() -> bool: return soy_drip().call("has_drop") or int(soy_drip().get("drops_landed")) > 0, 400), "a drop of 간장 has fallen onto the spice shelf")
	check_eq(hearts(), 14, "the drip is harmless")
	# The way back: right off the hidden shelf's end, down onto the spice shelf (the bottle stands to its left: he does not need to pass it).
	check(await walk_to(soy.right - 0.4, 0.3), "he walks along the hidden shelf to its right end")
	Input.action_press("move_right")
	await until(func() -> bool: return player.get("grounded") and feet_y() < soy.top - 1.0, 120)
	Input.action_release("move_right")
	check(feet_y() < soy.top - 1.0, "and off its end, back down (the way back): " + describe())
	check_eq(hearts(), 14, "unhurt")


func test_a_roll_knocks_the_bottle_over_and_five_slams_and_stomps_squirt_plus_3_each_and_the_sixth_does_nothing() -> void:
	await open_arena("")
	check(await climb_to_the_soy_shelf(), "he is on the hidden shelf: " + describe())
	var b: Node3D = soy_bottle()
	var soy: LayoutGeometryScript.Placed = soy_shelf()
	check(await walk_to(b.global_position.x + 2.3, 0.3), "he walks toward it")
	await roll_into_it()
	check(b.get("fallen"), "the roll knocked it over: " + describe())
	check_eq(b.get("fall_dir"), -1.0, "toward the left end (the way he rolled)")
	check(b.global_position.x - 0.8 > soy.left and b.global_position.x + 0.8 < soy.right, "it lies on the shelf and cannot roll off (x %.2f, the shelf %.2f to %.2f)" % [b.global_position.x, soy.left, soy.right])
	check(absf(b.global_position.y - soy.top) < 0.3, "it is still on the shelf")
	check_eq(b.get("squirts_left"), 5, "a roll does not squirt")
	var hits: Array[String] = ["slam", "stomp", "slam", "stomp", "slam"]
	for i: int in 5:
		gs.set("sodium", 0)
		await hit_from_above(hits[i])
		check_eq(b.get("squirts_done"), i + 1, "%s %d: one squirt (%s)" % [hits[i], i + 1, describe()])
		check_eq(gs.get("sodium"), 3, "%s %d: +3 나트륨" % [hits[i], i + 1])
	check_eq(b.get("squirts_left"), 0, "five squirts, none left")
	gs.set("sodium", 0)
	await hit_from_above("slam")
	check_eq(b.get("squirts_done"), 5, "the sixth hit does not squirt")
	check_eq(gs.get("sodium"), 0, "and gives nothing")
	check(absf(b.global_position.y - soy.top) < 0.3 and b.global_position.x > soy.left and b.global_position.x < soy.right, "the bottle never left the shelf")


func test_the_spit_still_aims_at_him_up_on_the_hidden_shelf() -> void:
	await open_arena(SPIT)
	check(await climb_to_the_soy_shelf(), "he is on the hidden shelf: " + describe())
	var x: float = player.global_position.x
	release()
	check(await at_phase("telegraph", 600), "the spit begins while he is up there")
	check(await at_phase("active", 120), "the 떡 start")
	var seen: int = 0
	for i: int in 900:
		await tree.physics_frame
		seen = maxi(seen, int(spat().call("nodes").size()))
		if phase() == "idle" and runner() == null:
			break
	check_eq(seen, 3, "three 떡 were spat")
	# The spit lands on the nearest place of its landing ranges to him (the counter and the range's top: the hidden shelf is not one of them): on his side of the pan, as far toward him as they reach.
	var lying: Array = spat().call("lying")
	check_eq(lying.size(), 3, "three lie around")
	for n: MeshInstance3D in lying:
		check(n.global_position.x > wall_r().right and n.global_position.x < x, "it lies on his side of the pan, toward him (x %.2f, he stands at %.2f)" % [n.global_position.x, x])


func test_a_death_puts_the_bottle_upright_with_all_its_squirts_and_the_lid_and_teeth_back() -> void:
	await open_arena("")
	check(await climb_to_the_soy_shelf(), "he is on the hidden shelf: " + describe())
	var b: Node3D = soy_bottle()
	check(await walk_to(b.global_position.x + 2.3, 0.3), "toward the bottle")
	await roll_into_it()
	check(b.get("fallen"), "it is down")
	gs.set("sodium", 0)
	await hit_from_above("slam")
	check_eq(b.get("squirts_done"), 1, "one squirt")
	await kill_him()
	var again: Node3D = soy_bottle()
	check(again != null and is_instance_valid(again), "a bottle stands in the new life")
	check(not bool(again.get("fallen")), "upright")
	check_eq(again.get("squirts_left"), 5, "with all 5 squirts")
	check_eq(again.get("squirts_done"), 0, "none done")
	check_eq(teeth_left(), 24, "24 teeth")
	check(bool(arena().call("lid").call("can_use")), "the lid is usable")
	check(soy_drip() != null, "and the drip is there again")
