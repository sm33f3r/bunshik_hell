extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-2b: the 떡 spit in the real arena, with real input and no teleport (arena_attack_base.gd: he hops onto the lid, over it, onto the near rim, through the boss).
## Standing still on the lid costs 1 heart once and all 24 teeth stay; the 떡 leave 0.25 s apart in visible arcs, are hot (red, steaming) in flight and 1.0 s after landing, then cool; a cool one on the ground
## never hurts and never blocks him; a ground roll into a cool one gives 23 teeth and the 떡 is gone, a roll into a hot one does nothing, and a mouth that cannot be hurt sends it back down, usable again;
## never more than 3 lie around; they never land on the pan, its rims or the shelf steps; a death or the boss beaten clears them.
## (Two set-ups poke a number and are named where they are: the mouth's invulnerability, and the boss beaten.)


func tteok_in_tree(state: String = "") -> Array[Node]:
	var out: Array[Node] = []
	for node: Node in tree.root.find_children("SpatTteok_*", "MeshInstance3D", true, false):
		if state == "" or String(node.get_meta("state", "")) == state:
			out.append(node)
	return out


## Waits (real frames) until the attack that began has ended: back to idle.
func attack_over(max_frames: int = 900) -> bool:
	return await until(func() -> bool: return phase() == "idle" and runner() == null, max_frames)


## He is on the lid 2.5 m from its right edge, the spit forced, and the scheduler released: its telegraph begins 2 s later.
func ready_on_lid() -> bool:
	if not await get_on_lid(2.5):
		return false
	release()
	return await at_phase("telegraph", 400)


func test_standing_still_costs_one_heart_once_and_all_24_teeth_stay() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he stands on the lid: " + describe())
	var s: Vector3 = lid_span()
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	var node: Node = runner()
	var bulge: MeshInstance3D = node.call("bulge")
	check(bulge != null and bulge.visible, "the mass bulges on his side")
	var small: float = bulge.scale.x
	var t0: int = Engine.get_physics_frames()
	check(await at_phase("active", 90), "the 떡 start")
	check(absi((Engine.get_physics_frames() - t0) - 48) <= 3, "after 0.8 s (%d frames)" % (Engine.get_physics_frames() - t0))
	check(bulge.scale.x > small * 3.0, "the bulge has grown (%.2f to %.2f)" % [small, bulge.scale.x])
	var seen: Dictionary = {}
	var launched: Array[int] = []
	var peak: float = -INF
	var from_y: float = INF
	var hot_in_flight: bool = true
	var steam_in_flight: bool = true
	var landed_hot: bool = false
	var f_end: int = 0
	for i: int in 900:
		await tree.physics_frame
		for n: MeshInstance3D in spat().call("nodes"):
			if not seen.has(n.name):
				seen[n.name] = true
				launched.append(Engine.get_physics_frames())
				from_y = minf(from_y, n.global_position.y)
			if String(n.get_meta("state")) == "flying":
				peak = maxf(peak, n.global_position.y)
				hot_in_flight = hot_in_flight and bool(n.get_meta("hot"))
			elif String(n.get_meta("state")) == "landed" and bool(n.get_meta("hot")):
				landed_hot = true
		if phase() == "idle" and runner() == null:
			f_end = Engine.get_physics_frames()
			break
	check_eq(seen.size(), 3, "three 떡")
	if launched.size() == 3:
		check(absi((launched[1] - launched[0]) - 15) <= 2 and absi((launched[2] - launched[1]) - 15) <= 2, "0.25 s apart (%d, %d frames)" % [launched[1] - launched[0], launched[2] - launched[1]])
	check(hot_in_flight, "in flight they are coated in hot red sauce")
	check(landed_hot, "and still hot (steaming) when they have landed")
	check(peak > s.z + 2.0, "the flight is a visible arc: it rose to %.2f m over the lid's top %.2f m" % [peak, s.z])
	check_eq(hearts(), 12, "1 heart (the sauce burns him)")
	check_eq(teeth_left(), 24, "all 24 teeth stay")
	check_eq(fight_node().call("loose_teeth").size() + fight_node().call("flying_teeth"), 0, "no loose tooth")
	check_eq(arena().call("boss").call("teeth_left"), 24, "(and the mouth shows 24)")
	await frames(60)
	check_eq(hearts(), 12, "once: nothing more from this attack")
	check_eq(spat().call("lying_count"), 3, "three lie on the lid")
	var r: float = float(spat().call("radius_m"))
	for n: MeshInstance3D in spat().call("lying"):
		var x: float = n.global_position.x
		check(x >= s.x and x <= s.y, "it lies on the lid (x %.2f of %.2f to %.2f)" % [x, s.x, s.y])
		check(absf(n.global_position.y - (s.z + r)) < 0.05, "on its top (y %.2f, the top %.2f)" % [n.global_position.y, s.z + r])
		check(absf(float((n.mesh as CapsuleMesh).height) - 5.0 * 0.1745) < 0.01 and absf((n.mesh as CapsuleMesh).radius * 2.0 - 1.5 * 0.1745) < 0.01, "5 x 1.5 cm 🔍: the size of a tooth")


func test_they_cool_after_a_second_and_never_hurt_or_block_him_on_the_ground() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins: " + describe())
	check(await attack_over(), "it ends")
	hold()
	var nodes: Array = spat().call("lying")
	check_eq(nodes.size(), 3, "three are lying there")
	var last: MeshInstance3D = nodes[nodes.size() - 1]
	check(await until(func() -> bool: return not bool(last.get_meta("hot")), 90), "the last one cools (1.0 s after it landed)")
	for n: MeshInstance3D in nodes:
		check(not bool(n.get_meta("hot")), "it is cool")
		var mat: StandardMaterial3D = n.material_override as StandardMaterial3D
		var tooth: Color = load("res://data/arena/boss_stand_in.tres").tteok_color
		check(absf(mat.albedo_color.r - tooth.r) + absf(mat.albedo_color.g - tooth.g) + absf(mat.albedo_color.b - tooth.b) > 0.5 and mat.albedo_color.r > mat.albedo_color.g * 2.0, "it keeps a red sauce coat, not the pale of a loose tooth")
	var steaming: int = 0
	for steam: Node in spat().get_children():
		if steam.name.begins_with("Steam") and (steam as MeshInstance3D).visible:
			steaming += 1
	check_eq(steaming, 0, "no steam on a cool one")
	await until(func() -> bool: return not player.call("is_invulnerable"), 120)
	var before: int = hearts()
	var s: Vector3 = lid_span()
	check(await walk_to(s.x + 0.6), "he walks the lid's whole length over them: " + describe())
	check(await walk_to(s.y - 0.6), "and back")
	check_eq(hearts(), before, "a cool 떡 never hurts him on the ground")
	check_eq(spat().call("lying_count"), 3, "and none was moved or pushed by walking (they do not block him)")


func test_a_ground_roll_into_a_cool_one_gives_23_teeth_and_it_is_gone() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins")
	check(await attack_over(), "it ends")
	hold()
	var last: MeshInstance3D = (spat().call("lying") as Array).back()
	check(await until(func() -> bool: return not bool(last.get_meta("hot")), 90), "they are cool")
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	var target: MeshInstance3D = null
	for n: MeshInstance3D in spat().call("lying"):
		if target == null or n.global_position.x < target.global_position.x:
			target = n
	var s: Vector3 = lid_span()
	var from: float = target.global_position.x + 3.0
	var dir: float = -1.0
	if from > s.y - 0.3:
		from = target.global_position.x - 3.0
		dir = 1.0
	check(await walk_to(from), "he walks to 3 m from it: " + describe())
	var name: String = target.name
	await roll_toward(dir)
	check(await until(func() -> bool: return teeth_left() == 23, 90), "the roll knocks it into the mouth: 23 teeth: " + describe())
	check(fight_node().call("is_invulnerable"), "the mouth is invulnerable now (the normal 0.6 s)")
	await frames(30)
	check_eq(teeth_left(), 23, "one tooth only")
	check_eq(arena().call("boss").call("teeth_left"), 23, "(the mouth shows 23)")
	var names: Array[String] = []
	for n: MeshInstance3D in spat().call("nodes"):
		names.append(String(n.name))
	check(not names.has(name) and spat().call("nodes").size() == 2, "that 떡 is gone, the other two lie there (%s)" % str(names))
	check_eq(fight_node().call("loose_teeth").size() + fight_node().call("flying_teeth"), 1, "one tooth is loose: a pale one, not a red-coated 떡")


func test_a_mouth_that_cannot_be_hurt_sends_the_tteok_back_down_usable_again() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins")
	check(await attack_over(), "it ends")
	hold()
	var last: MeshInstance3D = (spat().call("lying") as Array).back()
	check(await until(func() -> bool: return not bool(last.get_meta("hot")), 90), "they are cool")
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	var target: MeshInstance3D = (spat().call("lying") as Array)[0]
	var s: Vector3 = lid_span()
	var from: float = target.global_position.x + 3.0
	var dir: float = -1.0
	if from > s.y - 0.3:
		from = target.global_position.x - 3.0
		dir = 1.0
	check(await walk_to(from), "he walks to 3 m from it")
	fight_node().set("invulnerable_left", 6.0) # set-up: the mouth cannot be hurt for now
	var any_airborne: bool = false
	await roll_toward(dir)
	for i: int in 90:
		await tree.physics_frame
		any_airborne = any_airborne or int(spat().call("airborne_count")) > 0
	check(any_airborne, "it was knocked back into the air")
	check(await until(func() -> bool: return int(spat().call("airborne_count")) == 0, 120), "and dropped back down")
	check_eq(teeth_left(), 24, "no tooth: the mouth could not be hurt")
	check_eq(spat().call("lying_count"), 3, "all three lie there again")
	for n: MeshInstance3D in spat().call("lying"):
		check(not bool(n.get_meta("hot")), "cool, so usable again")
	fight_node().set("invulnerable_left", 0.0) # set-up: the mouth can be hurt again
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	var again: MeshInstance3D = null
	for n: MeshInstance3D in spat().call("lying"):
		if again == null or absf(n.global_position.x - player.global_position.x) < absf(again.global_position.x - player.global_position.x):
			again = n
	var go: float = again.global_position.x + 3.0
	var dir2: float = -1.0
	if go > s.y - 0.3:
		go = again.global_position.x - 3.0
		dir2 = 1.0
	check(await walk_to(go), "he walks to another")
	await roll_toward(dir2)
	check(await until(func() -> bool: return teeth_left() == 23, 90), "now it counts: 23 teeth: " + describe())


func test_a_roll_into_a_hot_one_does_nothing() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he stands on the lid")
	release()
	check(await at_phase("active", 400), "the 떡 start")
	Input.action_press("move_left") # walking away: the 떡 land behind him
	check(await until(func() -> bool: return int(spat().call("lying_count")) >= 1, 120), "the first has landed: " + describe())
	Input.action_release("move_left")
	var target: MeshInstance3D = (spat().call("lying") as Array)[0]
	check(bool(target.get_meta("hot")), "and it is hot")
	var dir: float = signf(target.global_position.x - player.global_position.x)
	check(absf(target.global_position.x - player.global_position.x) > 1.5, "it lies %.1f m from him" % (target.global_position.x - player.global_position.x))
	await roll_toward(dir)
	var crossed: bool = false
	var hot_at_contact: bool = true
	var knocked: bool = false
	for i: int in 40:
		await tree.physics_frame
		if (player.global_position.x - target.global_position.x) * dir > -0.4 and not crossed:
			crossed = true
			hot_at_contact = bool(target.get_meta("hot"))
		for n: MeshInstance3D in spat().call("nodes"):
			knocked = knocked or String(n.get_meta("state")) == "knocked"
	check(crossed, "the roll went through its place")
	check(hot_at_contact, "(it was still hot then)")
	check(not knocked, "nothing was knocked back")
	check_eq(teeth_left(), 24, "no tooth")
	check_eq(fight_node().call("loose_teeth").size() + fight_node().call("flying_teeth"), 0, "no loose tooth")


func test_never_more_than_three_lie_around_and_none_lands_on_the_pan_its_rims_or_the_steps() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he stands on the lid")
	var rim: LayoutGeometryScript.Placed = wall_l()
	release()
	var max_lying: int = 0
	var max_tree: int = 0
	var seen: Dictionary = {}
	var melting_seen: bool = false
	var pan_hit: bool = false
	var step_one: LayoutGeometryScript.Placed = plat("arena_shelf_step_1")
	for i: int in 2400:
		await tree.physics_frame
		max_lying = maxi(max_lying, int(spat().call("lying_count")))
		max_tree = maxi(max_tree, tteok_in_tree("landed").size())
		for n: MeshInstance3D in spat().call("nodes"):
			seen[n.name] = true
			melting_seen = melting_seen or String(n.get_meta("state")) == "melting"
			var x: float = n.global_position.x
			if x > rim.left - 0.3 and x < wall_r().right + 0.3 or x > step_one.left - 0.3:
				pan_hit = pan_hit or String(n.get_meta("state")) != "flying"
		if seen.size() >= 9 and phase() == "idle" and runner() == null:
			break
		if hearts() <= 4:
			gs.set("hearts", 14) # (keeps the run going: the damage is not what is measured)
	check(seen.size() >= 9, "nine 떡 were spat in all (%d)" % seen.size())
	check(max_lying <= 3, "never more than 3 lie around (%d)" % max_lying)
	check(max_tree <= 3, "and in the tree never more than 3 landed ones (%d)" % max_tree)
	check(melting_seen, "the oldest melted away")
	check(not pan_hit, "none came to rest on the pan, its rims or the steps")
	await frames(60)
	check_eq(teeth_left(), 24, "the teeth never changed")


func test_aimed_at_him_on_the_near_rim_it_lands_beside_the_pan_not_on_it() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he is on the lid")
	check(await get_off_lid_right(1.2), "off its right edge")
	check(await over_the_cup(1.0), "over the water cup")
	var rim: LayoutGeometryScript.Placed = wall_l()
	check(await hop_onto(rim.left, rim.right, rim.top, 1.0), "he stands on the near rim: " + describe())
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	check(await attack_over(), "it ends")
	check_eq(spat().call("lying_count"), 3, "three lie around")
	var margin: float = 0.6
	for n: MeshInstance3D in spat().call("lying"):
		check(n.global_position.x <= rim.left - margin + 0.05, "it lies left of the pan's wall (x %.2f, the rim starts %.2f)" % [n.global_position.x, rim.left])
		check(absf(n.global_position.y - (plat("arena_counter").top + float(spat().call("radius_m")))) < 0.1 or n.global_position.x < lid_span().y, "on the counter or the lid")


func test_on_the_range_right_of_the_pan_and_on_the_first_step_it_never_lands_on_the_steps() -> void:
	await open_arena(SPIT)
	check(await get_on_lid(2.5), "he is on the lid")
	check(await get_right_of_pan(), "he rolled through the boss and stands right of the pan: " + describe())
	var step: LayoutGeometryScript.Placed = plat("arena_shelf_step_1")
	check(await hop_onto(step.left, step.right, step.top, 1.0), "he stands on the first step: " + describe())
	release()
	check(await at_phase("telegraph", 400), "the telegraph begins")
	check(await attack_over(), "it ends")
	check_eq(spat().call("lying_count"), 3, "three lie around")
	for n: MeshInstance3D in spat().call("lying"):
		check(n.global_position.x < step.left, "it lies short of the shelf's steps (x %.2f, the step %.2f)" % [n.global_position.x, step.left])
		check(n.global_position.x > wall_r().right, "and right of the pan (x %.2f)" % n.global_position.x)
		check(absf(n.global_position.y - (plat("arena_stove").top + float(spat().call("radius_m")))) < 0.1, "on the range's top")


func test_a_death_clears_the_spat_tteok_and_the_new_life_starts_clean() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins")
	check(await attack_over(), "it ends")
	check_eq(spat().call("lying_count"), 3, "three lie around")
	var old_ids: Array[int] = []
	for n: Node in tteok_in_tree():
		old_ids.append(n.get_instance_id())
	check_eq(old_ids.size(), 3, "(and three are in the tree)")
	await kill_him()
	check(await until(func() -> bool: return spat() != null and int(spat().call("lying_count")) == 0, 60), "after the death none lie around")
	await frames(10)
	check_eq(tteok_in_tree().size(), 0, "none in the tree")
	for id: int in old_ids:
		check(not is_instance_id_valid(id), "the old 떡 is freed")
	check_eq(teeth_left(), 24, "24 teeth again")


func test_a_death_mid_flight_leaves_nothing_in_the_air() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins")
	check(await at_phase("active", 90), "the 떡 start")
	check(await until(func() -> bool: return int(spat().call("airborne_count")) >= 1, 60), "one is in the air")
	await kill_him()
	await frames(5)
	check_eq(tteok_in_tree().size(), 0, "nothing left from the old life, in the air or on the ground")
	check_eq(leftovers(), 0, "nothing under the scheduler")


func test_the_boss_beaten_clears_them_and_stops_the_attacks() -> void:
	await open_arena(SPIT)
	check(await ready_on_lid(), "the telegraph begins")
	check(await attack_over(), "it ends")
	check_eq(spat().call("lying_count"), 3, "three lie around")
	gs.set("boss_defeated", true) # set-up: the last tooth would do this
	await frames(5)
	check_eq(tteok_in_tree().size(), 0, "none are left")
	check_eq(phase(), "stopped", "the attacks have stopped")
