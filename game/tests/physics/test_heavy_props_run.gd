extends "res://tests/map1_base.gd"
## Task 3c-i-d, real Map 1 scene, REAL input for what he does: a used heavy object is a solid prop he can
## stand on; nothing is stuck in it or thrown when it turns solid; the 라면 hops over it (Task 3c-i-e); a new
## life puts all six back. (Teleports, putting the 라면 somewhere, taking things away and refilling 나트륨 only set a
## scene up.)

const RamenScript := preload("res://enemies/ramen.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const UsableScript := preload("res://items/usable_object.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")

const CUT: String = "ep01_ramen_first_intro"
const IDS: Array[String] = ["ttukbaegi", "pot", "steel_bowl", "ladle", "spoon", "chopsticks"]
const SHELF: Array[String] = ["ttukbaegi", "pot", "steel_bowl"]
## Half his length.
const HALF_HIM: float = 0.48
## More than this between two ticks would be a launch.
const LAUNCH_M: float = 0.15


# --- Helpers ----------------------------------------------------------------------------------------

func ramen() -> RamenScript:
	var found: Array[Node3D] = flow.builder.enemies_in_group("kitchen_front", "ramen")
	return found[0] as RamenScript if not found.is_empty() else null


func heavy(id: String) -> HeavyObjectScript:
	return flow.builder.fixture_nodes["heavy_" + id] as HeavyObjectScript


func floor_y() -> float:
	return plat("kitchen_floor").top


func setup_kitchen() -> void:
	await open_dining()
	(gs.get("seen_cutscenes") as Array).append(CUT)
	clear_all_but_the_ramen()
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	gs.set("sodium", 7)
	await frames(3)


## So that only a prop can be what is in the 라면's way. The 간장 bottle is solid to it too, stands on a spot picked
## at random for each new game (one of them right beside the ladle and the spoon), and comes back when taken away
## (required for progress). So it stays alive, and no new one comes, but out of the physics world: neither a body
## nor the 라면's hop probe finds it. (A collision exception would not do: the probe does not look at those.)
func clear_all_but_the_ramen() -> void:
	for node: Node in tree.get_nodes_in_group("enemies"):
		var file: String = (node.get_script() as Script).resource_path.get_file()
		if file == "ganjang_bottle.gd":
			(node as CharacterBody3D).collision_layer = 0
			node.process_mode = Node.PROCESS_MODE_DISABLED
		elif file != "ramen.gd" and node.get("alive"):
			node.call("take_away", 0.0, 0.01)


## The 라면 out of the way and not moving.
func shelve_ramen() -> void:
	var r: RamenScript = ramen()
	r.cancel_hop()
	r.process_mode = Node.PROCESS_MODE_DISABLED
	r.global_position = Vector3(plat("kitchen_floor").right - 3.0, floor_y() + 0.02, 0.0)


func put_ramen(x: float) -> void:
	var r: RamenScript = ramen()
	r.cancel_hop()
	r.hop_cooldown = 0.0
	r.process_mode = Node.PROCESS_MODE_INHERIT
	r.global_position = Vector3(x, floor_y() + 0.02, 0.0)
	r.velocity = Vector3.ZERO
	r.awake = true
	r.lash_cooldown = 1000.0
	r.reset_physics_interpolation()


func stand(x: float, y: float) -> void:
	teleport(x, y + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Real `special`: under a shelf object (offset along x), or on the table beside a table one.
func use(id: String, offset: float = -1.2) -> void:
	var object: HeavyObjectScript = heavy(id)
	var x: float = object.global_position.x
	gs.set("sodium", 7)
	if SHELF.has(id):
		await stand(x + offset, floor_y())
	else:
		await stand(x + 0.8, plat("kf_t2").top)
	check_eq(player.get("special_target"), object, id + " is in reach")
	await tap("special")
	check(object.used, id + " set off: " + describe())


func landed(id: String) -> bool:
	return await until(func() -> bool: return heavy(id).phase == UsableScript.Phase.SPENT, 180)


func top_of(object: HeavyObjectScript) -> float:
	return object.global_position.y + object.size_m.y


func left_of(object: HeavyObjectScript) -> float:
	return object.global_position.x - object.size_m.x * 0.5


func on_prop(object: HeavyObjectScript) -> bool:
	return player.get("grounded") and absf(feet_y() - top_of(object)) < 0.12 \
		and absf(player.global_position.x - object.global_position.x) < object.size_m.x * 0.5 + 0.2


## Jump and steer (real input) until he stands on the prop.
func jump_onto(object: HeavyObjectScript) -> bool:
	var x: float = object.global_position.x
	Input.action_press("jump")
	for i: int in 120:
		# Where he would drift to if he let go now.
		var ahead: float = x - player.global_position.x - player.velocity.x * 0.25
		var inside: bool = absf(x - player.global_position.x) < object.size_m.x * 0.5 + HALF_HIM
		Input.action_release("move_left")
		Input.action_release("move_right")
		if feet_y() > top_of(object) + 0.05 or not inside:
			if ahead > 0.15:
				Input.action_press("move_right")
			elif ahead < -0.15:
				Input.action_press("move_left")
		await tree.physics_frame
		if i > 10 and on_prop(object):
			break
	for action: String in ["jump", "move_left", "move_right"]:
		Input.action_release(action)
	await frames(20)
	return on_prop(object)


## Jump off it to the left: up from the top, then down to the floor beside it.
func jump_off(object: HeavyObjectScript) -> bool:
	var from: float = player.global_position.y
	Input.action_press("move_left")
	Input.action_press("jump")
	var peak: float = from
	for i: int in 120:
		await tree.physics_frame
		peak = maxf(peak, player.global_position.y)
		if i > 20 and player.get("grounded"):
			break
	Input.action_release("jump")
	Input.action_release("move_left")
	await frames(10)
	return peak > from + 1.0 and player.global_position.x < left_of(object)


func climb_stand_and_leave(id: String) -> void:
	var object: HeavyObjectScript = heavy(id)
	await stand(left_of(object) - HALF_HIM - 0.4, floor_y())
	check(await jump_onto(object), "%s: he lands on it: %s (top %.2f)" % [id, describe(), top_of(object)])
	await frames(40)
	check(on_prop(object), id + ": and stands there")
	check(await jump_off(object), "%s: and jumps off: %s" % [id, describe()])


## Walking right at it from its left, he is stopped.
func walk_is_stopped(id: String) -> void:
	var object: HeavyObjectScript = heavy(id)
	await stand(left_of(object) - HALF_HIM - 0.5, floor_y())
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(player.global_position.x < left_of(object), "%s: walking is stopped by it: %s" % [id, describe()])


# --- Dropped on nothing -----------------------------------------------------------------------------

func test_each_object_dropped_on_nothing_is_solid_and_he_stands_on_it() -> void:
	await setup_kitchen()
	shelve_ramen()
	for id: String in IDS:
		var object: HeavyObjectScript = heavy(id)
		check(not object.is_solid(), id + ": not solid where it waits")
		await use(id)
		check(not object.is_solid(), id + ": not solid while it falls")
		check(await landed(id), id + " landed")
		await frames(3)
		check(object.is_solid(), id + ": solid")
		check(absf(object.global_position.y - floor_y()) < 0.05, id + ": on the floor")
		await climb_stand_and_leave(id)
		await walk_is_stopped(id)
		object.reset() # one at a time (the table ones lie close together)


# --- Dropped onto him -------------------------------------------------------------------------------

## Only the shelf ones: he cannot be under a table one and use it from the table.
func test_a_drop_onto_him_neither_traps_nor_throws_him_and_turns_solid_once_he_is_out() -> void:
	await setup_kitchen()
	shelve_ramen()
	for id: String in SHELF:
		var object: HeavyObjectScript = heavy(id)
		await use(id, 0.0)
		var at: Vector3 = player.global_position
		var moved: float = 0.0
		for i: int in 120:
			await tree.physics_frame
			moved = maxf(moved, player.global_position.distance_to(at))
		check(object.phase == UsableScript.Phase.SPENT and object.is_solid(), id + ": landed, solid")
		check(object.is_passing(player), id + ": but not to him, inside it")
		check(moved < 0.05, "%s: he was not moved (%.3f)" % [id, moved])
		if id == "pot":
			check(await jump_onto(object), "%s: from inside he jumps up onto it: %s" % [id, describe()])
			check(not object.is_passing(player), id + ": solid to him now")
		else:
			Input.action_press("move_left")
			var last: float = player.global_position.x
			var worst: float = 0.0
			for i: int in 60:
				await tree.physics_frame
				worst = maxf(worst, absf(player.global_position.x - last))
				last = player.global_position.x
			Input.action_release("move_left")
			check(worst < LAUNCH_M, "%s: walked out smoothly (%.3f a tick)" % [id, worst])
			check(player.global_position.x < left_of(object) - HALF_HIM, "%s: out: %s" % [id, describe()])
			await frames(3)
			check(not object.is_passing(player), id + ": solid to him now")
			Input.action_press("move_right")
			await frames(60)
			Input.action_release("move_right")
			check(player.global_position.x < left_of(object), "%s: and cannot walk back in: %s" % [id, describe()])
		object.reset()


## A table one that lands on him as he waits on the floor under it (he dropped it from above, so he is
## put there while it falls).
func test_a_table_object_landing_on_him_does_not_trap_him_either() -> void:
	await setup_kitchen()
	shelve_ramen()
	for id: String in ["ladle", "spoon", "chopsticks"]:
		var object: HeavyObjectScript = heavy(id)
		var x: float = object.global_position.x
		await use(id)
		teleport(x, floor_y() + 0.33)
		check(await landed(id), id + " landed")
		var at: Vector3 = player.global_position
		await frames(30)
		check(object.is_solid() and object.is_passing(player), id + ": solid, but not to him")
		check(player.global_position.distance_to(at) < 0.1, "%s: not moved: %s" % [id, describe()])
		Input.action_press("move_left")
		await frames(60)
		Input.action_release("move_left")
		check(player.global_position.x < left_of(object) - HALF_HIM, "%s: walked out: %s" % [id, describe()])
		check(not object.is_passing(player), id + ": solid to him now")
		object.reset()


# --- The pin ends -----------------------------------------------------------------------------------

## Watches the 라면 for `n` ticks. Returns Vector2(biggest step in a tick, highest above the floor).
func watch_ramen(n: int) -> Vector2:
	var r: RamenScript = ramen()
	var last: Vector3 = r.global_position
	var out: Vector2 = Vector2.ZERO
	for i: int in n:
		await tree.physics_frame
		out.x = maxf(out.x, r.global_position.distance_to(last))
		out.y = maxf(out.y, r.global_position.y - floor_y())
		last = r.global_position
	return out


func test_when_it_escapes_the_object_turns_solid_and_it_walks_out_unthrown() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("ttukbaegi")
	var x: float = object.global_position.x
	var r: RamenScript = ramen()
	shelve_ramen()
	await stand(x - 1.5, floor_y())
	put_ramen(x)
	r.set_physics_process(false) # it holds still while the thing falls
	await frames(1)
	await tap("special")
	check(await landed("ttukbaegi"), "landed")
	r.set_physics_process(true)
	check(r.is_pinned() and not object.is_solid(), "pinned: not solid")
	await stand(x - 8.0, floor_y())
	check(await until(func() -> bool: return not r.is_pinned(), 700), "the pin ends")
	await frames(2)
	check(r.alive and object.is_solid(), "it got away; solid")
	check(object.is_passing(r), "not to the 라면, still inside it")
	r.lash_cooldown = 1000.0
	var seen: Vector2 = await watch_ramen(150)
	check(seen.x < LAUNCH_M and seen.y < 0.1, "not thrown (step %.3f, height %.2f)" % [seen.x, seen.y])
	check(r.global_position.x < left_of(object), "it walked out, toward him (%.2f)" % (r.global_position.x - x))
	check(not object.is_passing(r), "solid to it now")
	shelve_ramen()
	await climb_stand_and_leave("ttukbaegi")


func test_when_the_tear_kills_it_the_object_turns_solid_and_the_drop_can_be_taken() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("ttukbaegi")
	var x: float = object.global_position.x
	var r: RamenScript = ramen()
	r.current_points = 2
	r.call("_apply_size")
	shelve_ramen()
	await stand(x - 1.5, floor_y())
	put_ramen(x)
	r.set_physics_process(false) # it holds still while the thing falls
	await frames(1)
	await tap("special")
	check(await landed("ttukbaegi"), "landed")
	r.set_physics_process(true)
	check(r.is_pinned(), "pinned")
	await stand(x - 8.0, floor_y())
	gs.set("sodium", 0)
	check(await until(func() -> bool: return not r.alive, 700), "dead when the pin ends")
	var seen: Vector2 = await watch_ramen(30)
	check(object.is_solid(), "solid")
	check(seen.y < 0.1, "the heap stays on the floor")
	var loot: Array[Node] = tree.get_nodes_in_group("dropped_loot").filter(
		func(node: Node) -> bool: return node.is_in_group("natrium_pickups"))
	check_eq(loot.size(), 1, "its 나트륨")
	if loot.size() != 1:
		return
	var drop: Node3D = loot[0] as Node3D
	check(drop.global_position.y > top_of(object), "on top of the prop, not inside it")
	await stand(left_of(object) - HALF_HIM - 0.4, floor_y())
	check_eq(gs.sodium, 0, "not from the floor")
	await jump_onto(object)
	check(gs.sodium > 0, "he climbs up and takes the 나트륨: " + describe())


# --- The 라면 and a prop ----------------------------------------------------------------------------

func test_the_ramen_hops_over_each_used_prop() -> void:
	await setup_kitchen()
	for id: String in IDS:
		var object: HeavyObjectScript = heavy(id)
		shelve_ramen()
		await use(id)
		check(await landed(id), id + " landed")
		var right: float = object.global_position.x + object.size_m.x * 0.5
		await stand(object.global_position.x - 9.0, floor_y())
		var r: RamenScript = ramen()
		var half: float = r.body_size().x * 0.5
		put_ramen(right + half + 1.0)
		var left: float = left_of(object)
		var highest: float = 0.0
		for i: int in 300:
			await tree.physics_frame
			highest = maxf(highest, r.global_position.y - floor_y())
			if r.global_position.x < left - half:
				break
		check(r.global_position.x < left - half, "%s: it got past it (%.2f m)" % [id, r.global_position.x - left])
		check(highest > object.size_m.y - 0.05, "%s: over the top (%.2f of %.2f m)" % [id, highest, object.size_m.y])
		shelve_ramen()
		object.reset()


# --- A new life -------------------------------------------------------------------------------------

func test_dying_puts_all_six_back_usable_and_not_solid() -> void:
	await setup_kitchen()
	shelve_ramen()
	await put_on("kf_t1", 2.0)
	check(await until(func() -> bool: return gs.checkpoint_id == "kitchen_front_start", 60), "checkpoint")
	var homes: Dictionary = {}
	for id: String in IDS:
		homes[id] = heavy(id).global_position
	for id: String in IDS:
		await use(id)
		check(await landed(id), id + " landed")
	await frames(3)
	for id: String in IDS:
		check(heavy(id).is_solid(), id + ": solid")
	var offenders: Array[String] = LaneRulesScript.offenders(flow.builder, flow.builder.depth_m)
	for line: String in offenders:
		check(not line.contains("heavy_"), "lane rules with all six down: " + line)
	var pot_x: float = heavy("pot").global_position.x
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back")
	await frames(6)
	for id: String in IDS:
		var object: HeavyObjectScript = heavy(id)
		check(object.can_use() and not object.used, id + ": usable again")
		check(not object.is_solid() and not object.is_passing(player), id + ": not solid")
		check(object.global_position.is_equal_approx(homes[id]), id + ": back at its spot")
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	shelve_ramen()
	# Where the pot lay is open floor again.
	await stand(pot_x - 2.5, floor_y())
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(player.global_position.x > pot_x + 1.0, "walked past: " + describe())
	await use("pot")
	check(await landed("pot"), "and it drops again")
	await frames(3)
	check(heavy("pot").is_solid(), "solid again")
