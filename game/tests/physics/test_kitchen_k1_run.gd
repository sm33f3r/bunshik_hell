extends "res://tests/map1_base.gd"
## Task 3c-ii-a (K1), real Map 1 scene, REAL input: walk to the kitchen door, press W, and play in the break-table
## area: the hot containers, a worker's chopsticks that carry him to a container, the feet under the tables, the
## later 라면 (random spawns from a fixed seed) and their hop over the containers.
## After every teleport the test moves with real input (walk, jump, hold).

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const RamenSpawnerScript := preload("res://enemies/ramen_spawner.gd")
const RamenScript := preload("res://enemies/ramen.gd")
const ChopsticksScript := preload("res://hazards/chopsticks.gd")

const FLAG: String = "ramen1_defeated"
## Seed the whole suite plays with.
const SEED: int = 4242
const DT: float = 1.0 / 60.0


# --- Helpers ----------------------------------------------------------------------------------------

func door(id: String = "kitchen_door") -> WallDoorScript:
	return flow.builder.door_nodes.get(id)


func walk_to(x: float) -> void:
	var action: String = "move_right" if x > player.global_position.x else "move_left"
	var side: float = signf(x - player.global_position.x)
	Input.action_press(action)
	await until(func() -> bool: return (x - player.global_position.x) * side <= 0.5, 900)
	Input.action_release(action)
	await frames(20)


func press_w() -> void:
	await tap("look_up")
	await frames(2)
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 180)
	await frames(10)


## The kitchen, entered by the door (W), the seed fixed, the kitchen's own clocks stopped until a test wants them.
func open_k1(freeze: bool = true) -> void:
	await open_prompt()
	gs.set("game_seed", SEED) # before the sections come out: the first life of the kitchen rolls from it
	Input.action_press("ui_cancel")
	await frames(2)
	Input.action_release("ui_cancel")
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and on_top_of("dining_1"), 240)
	await frames(10)
	clear_enemies()
	hazards_off(["chopsticks.gd", "toothpick.gd", "giant_foot.gd", "gum_patch.gd"])
	teleport(plat("chair_kf_t2_9").right + 12.0, plat("kitchen_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(10)
	await walk_to(door().global_position.x)
	await press_w()
	await until(func() -> bool: return player.get("grounded"), 90)
	if freeze:
		freeze_k1()
	await frames(5)


## The kitchen's hazards and spawner do nothing (a test turns on what it needs).
func freeze_k1() -> void:
	for pick: Node3D in k1_toothpicks():
		pick.call("set_enabled", false)
	for foot_node: Node3D in hazards_of("worker_feet.gd"):
		foot_node.call("set_enabled", false)
	for chop: Node3D in k1_chopsticks():
		chop.call("set_enabled", false)
	for spawner: Node in tree.get_nodes_in_group("ramen_spawners"):
		spawner.set_physics_process(false)


func spawner() -> RamenSpawnerScript:
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node is RamenSpawnerScript:
			return node as RamenSpawnerScript
	return null


func k1_chopsticks() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node is ChopsticksScript:
			out.append(node)
	return out


func k1_feet() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node is WorkerFeetScript:
			out.append(node)
	return out


func k1_toothpicks() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node.has_method("tool_kind"):
			out.append(node)
	return out



func container(id: String) -> HotContainerScript:
	return flow.builder.fixture_nodes.get(id) as HotContainerScript


func later_ramen() -> Array[RamenScript]:
	var out: Array[RamenScript] = []
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node is RamenScript and node.alive:
			out.append(node as RamenScript)
	return out


# --- The room is there ------------------------------------------------------------------------------

func test_k1_is_built_with_tables_containers_workers_feet_and_one_spawner() -> void:
	await open_k1()
	for i: int in range(1, 5):
		var table: LayoutGeometryScript.Placed = plat("k1_t%d" % i)
		check(table != null, "table %d" % i)
		check(absf(table.top - plat("kf_t1").top) < 0.01, "table %d at the kitchen front's table height (%.3f)" % [i, table.top])
	check_eq(flow.builder.fixture_nodes.keys().filter(func(k: String) -> bool: return k.begins_with("k1_cup") or k.begins_with("k1_bowl")).size(), 8, "eight containers")
	check_eq(k1_chopsticks().size(), 6, "six workers' chopsticks")
	check_eq(k1_feet().size(), 8, "a pair of feet for every worker")
	check(spawner() != null, "one spawner")
	check_eq(spawner().life, 1, "the first life")
	check_eq(spawner().run_seed, SEED, "the seed of the run")


func test_the_floor_under_the_tables_is_walkable_and_the_feet_are_solid_and_standable() -> void:
	await open_k1()
	var pair: Node3D = k1_feet()[0]
	var left: WorkerFeetScript.Foot = pair.feet[0]
	# On the lane just left of the first foot: walk right into it (solid), then jump onto it.
	teleport(pair.pair_left() - 1.5, plat("kitchen_room_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(player.global_position.x < pair.pair_left(), "the foot stops him: " + describe())
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(20)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	Input.action_release("move_right")
	await frames(10)
	check(player.get("grounded") and absf(feet_y() - pair.foot_top(left)) < 0.1, "he stands on a foot: " + describe())
	check(gs.hearts == gs.MAX_HEARTS, "and it hurts nothing")


# --- The feet ---------------------------------------------------------------------------------------

## A pair's left foot, lifted and held for a long time (so a test can walk under it), the rest of the room still.
func lift_and_hold(pair: Node3D, hold_s: float = 60.0) -> WorkerFeetScript.Foot:
	pair.call("set_enabled", true)
	var left: WorkerFeetScript.Foot = pair.feet[0]
	var right: WorkerFeetScript.Foot = pair.feet[1]
	right.timer = 9999.0
	left.phase = WorkerFeetScript.Phase.HOLD
	left.rise = pair.def.lift_m
	left.timer = hold_s
	left.stomps = 0
	return left


func test_a_foot_lifts_as_a_telegraph_then_stomps_him_for_a_heart_and_a_flat_stun_and_puts_him_beside_it() -> void:
	await open_k1()
	var pair: Node3D = k1_feet()[1]
	var foot: WorkerFeetScript.Foot = lift_and_hold(pair)
	teleport(pair.foot_x(foot) - pair.width_m() * 0.5 - 2.5, plat("kitchen_room_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	var hearts: int = gs.hearts
	Input.action_press("move_right")
	await until(func() -> bool: return absf(player.global_position.x - pair.foot_x(foot)) < 0.3, 240)
	Input.action_release("move_right")
	check(absf(player.global_position.x - pair.foot_x(foot)) < 0.6, "he walked under the lifted foot: " + describe())
	check_eq(gs.hearts, hearts, "a lifted foot hurts nothing")
	foot.timer = 0.01 # now it comes down
	await until(func() -> bool: return foot.stomps >= 1, 60)
	await frames(4)
	check_eq(gs.hearts, hearts - pair.def.damage_half_hearts, "a stomp is a heart (%d half-hearts)" % pair.def.damage_half_hearts)
	check(player.flat_left > 0.0 or state() == "idle", "flat: " + describe())
	check(player.global_position.x < pair.foot_x(foot) - pair.width_m() * 0.5 or player.global_position.x > pair.foot_x(foot) + pair.width_m() * 0.5
		or feet_y() > pair.foot_top(foot) - 0.05, "beside the foot, not inside it: " + describe())
	await frames(60)
	Input.action_press("move_left")
	await frames(20)
	Input.action_release("move_left")
	check(state() != "dead" and not player.get("controlled"), "and he can move again")


func test_standing_on_a_foot_is_safe_when_it_lifts_and_stomps_and_it_carries_him() -> void:
	await open_k1()
	var pair: Node3D = k1_feet()[0]
	var foot: WorkerFeetScript.Foot = pair.feet[0]
	pair.call("set_enabled", true)
	pair.feet[1].timer = 9999.0
	foot.timer = 9999.0
	teleport(pair.foot_x(foot) - 0.5, pair.foot_top(foot) + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_right")
	await frames(6)
	Input.action_release("move_right")
	await frames(10)
	check(absf(feet_y() - pair.foot_top(foot)) < 0.1, "on top: " + describe())
	var hearts: int = gs.hearts
	foot.timer = 0.01
	var peak: float = feet_y()
	for i: int in 150:
		await tree.physics_frame
		peak = maxf(peak, feet_y())
	check(peak > pair.foot_top(foot) + pair.def.lift_m * 0.6, "it carried him up (%.2f)" % peak)
	check(foot.stomps >= 1, "and came down")
	check_eq(gs.hearts, hearts, "no damage on top of it")
	check(player.get("grounded") and absf(feet_y() - pair.foot_top(foot)) < 0.15, "standing on it again: " + describe())


func test_a_stomp_crushes_an_enemy_under_the_foot() -> void:
	await open_k1()
	var pair: Node3D = k1_feet()[2]
	var foot: WorkerFeetScript.Foot = lift_and_hold(pair)
	var mandu: Node3D = flow.builder.spawn_extra(load("res://enemies/mandu.tscn") as PackedScene, "kitchen",
		Vector3(pair.foot_x(foot), plat("kitchen_room_floor").top + 0.05, 0.0), "lane")
	mandu.set_physics_process(false)
	mandu.global_position = Vector3(pair.foot_x(foot), plat("kitchen_room_floor").top + 0.05, 0.0)
	await frames(3)
	check(mandu.alive, "alive before")
	foot.timer = 0.01
	await until(func() -> bool: return foot.stomps >= 1, 60)
	await frames(4)
	check(not mandu.alive, "crushed")


# --- The hot containers -------------------------------------------------------------------------------

func test_standing_in_a_cup_or_a_bowl_costs_half_a_heart_a_second_and_he_can_always_jump_out() -> void:
	await open_k1()
	for id: String in ["k1_cup_t1", "k1_bowl_t1"]:
		var box: HotContainerScript = container(id)
		check(box != null, id)
		teleport(box.global_position.x, box.inside_y() + player.body_half_height + 0.05)
		Input.action_press("move_left") # a real press just after the teleport (a wall is in the way: no move)
		await frames(2)
		Input.action_release("move_left")
		await until(func() -> bool: return player.get("grounded"), 90)
		var hearts: int = gs.hearts
		await frames(150)
		check_eq(hearts - gs.hearts, 2, "%s: two ticks in 2.5 s (half a heart each)" % id)
		var dir: String = "move_right" if id.begins_with("k1_cup") else "move_left" # into the free stretch between the two
		Input.action_press(dir)
		Input.action_press("jump")
		await frames(22)
		Input.action_release(dir)
		await frames(8)
		Input.action_release("jump")
		await until(func() -> bool: return player.get("grounded"), 120)
		await frames(10)
		var outside: bool = player.global_position.x > box.right_x() + 0.1 or player.global_position.x < box.left_x() - 0.1
		check(outside and absf(feet_y() - box.table_y()) < 0.15, "%s: out and on the table: %s" % [id, describe()])
		var after: int = gs.hearts
		await frames(120)
		check_eq(gs.hearts, after, "%s: no more damage outside" % id)
		await frames(10)
		teleport(plat("kitchen_room_floor").left + 4.0, plat("kitchen_room_floor").top + 0.5)
		await frames(20)


# --- The worker's chopsticks -----------------------------------------------------------------------------

func stand_in_worker_zone(table_id: String) -> Node3D:
	var table: LayoutGeometryScript.Placed = plat(table_id)
	var chop: Node3D = null
	for node: Node3D in k1_chopsticks():
		if node.global_position.x > table.left and node.global_position.x < table.right:
			chop = node
	chop.call("set_enabled", true)
	teleport(chop.global_position.x, table.top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_left")
	await frames(2)
	Input.action_release("move_left")
	return chop


func test_chopsticks_not_wiggled_off_in_two_seconds_drop_him_into_a_hot_container() -> void:
	await open_k1()
	var chop: Node3D = await stand_in_worker_zone("k1_t2")
	check(await until(func() -> bool: return chop.held, 600), "grabbed")
	var grab_hearts: int = gs.hearts
	var t_grab: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return chop.throws >= 1, 240), "thrown after about two seconds")
	var waited: float = float(Engine.get_physics_frames() - t_grab) * DT
	check(waited >= chop.cdef.throw_after_s - 0.1 and waited <= chop.cdef.throw_after_s + chop.cdef.throw_carry_s + 0.3, "after %.2f s" % waited)
	check(await until(func() -> bool: return gs.hearts < grab_hearts, 120), "he lands in it and it hurts")
	await frames(3)
	check_eq(grab_hearts - gs.hearts, 2, "a heart on landing")
	var box: HotContainerScript = null
	for node: Node in tree.get_nodes_in_group("hot_containers"):
		if (node as HotContainerScript).player_in_heat(player):
			box = node as HotContainerScript
	check(box != null and String(box.worker_id) == "w4", "in that worker's container")
	await frames(65)
	check_eq(grab_hearts - gs.hearts, 3, "then half a heart a second")
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(30)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	Input.action_release("move_right")
	var out_hearts: int = gs.hearts
	await frames(150)
	check(box == null or not box.player_in_heat(player) or gs.hearts == out_hearts, "out of it, the heat stops: " + describe())


func test_wiggling_free_in_time_means_no_throw() -> void:
	await open_k1()
	var chop: Node3D = await stand_in_worker_zone("k1_t3")
	check(await until(func() -> bool: return chop.held, 600), "grabbed")
	var hearts: int = gs.hearts
	for i: int in 6:
		await tap("move_left" if i % 2 == 0 else "move_right")
		await frames(2)
	check(not chop.held and chop.throws == 0, "free by wiggling, nothing thrown")
	await frames(240)
	check_eq(gs.hearts, hearts, "and no heat")


# --- The later ramen ---------------------------------------------------------------------------------------

func test_later_ramen_come_out_at_random_with_a_telegraph_and_every_life_rolls_anew() -> void:
	await open_k1(false)
	for foot_node: Node3D in hazards_of("worker_feet.gd"):
		foot_node.call("set_enabled", false)
	for chop: Node3D in k1_chopsticks():
		chop.call("set_enabled", false) # they stay between strikes: they are still sources
	var sp: RamenSpawnerScript = spawner()
	var first_total: int = sp.total_planned
	var first_rolls: Array[float] = sp.rolled_intervals.duplicate()
	check_eq(sp.life, 1, "first life")
	check(first_total >= 3 and first_total <= 6, "total %d" % first_total)
	teleport(plat("kitchen_room_floor").left + 6.0, plat("kitchen_room_floor").top + 0.5)
	Input.action_press("move_right")
	await frames(2)
	Input.action_release("move_right")
	check(await until(func() -> bool: return not sp.spawn_events().is_empty(), 60 * 60), "a ramen came out")
	var events: Array[Dictionary] = sp.history
	var tele: Dictionary = events[0]
	var spawn: Dictionary = events[1]
	check_eq(String(tele["event"]), "telegraph", "the telegraph first")
	check(absf(float(spawn["time"]) - float(tele["time"]) - 1.0) < 0.05, "one second of telegraph (%.2f)" % (float(spawn["time"]) - float(tele["time"])))
	check(["cup", "bowl", "chopsticks"].has(String(spawn["kind"])), "from a " + String(spawn["kind"]))
	check(float(tele["time"]) >= first_rolls[0] - 0.05, "not before the first interval")
	var ramen_list: Array[RamenScript] = later_ramen()
	check(ramen_list.size() >= 1 and ramen_list.size() <= 2, "alive: %d" % ramen_list.size())
	check_eq(String(ramen_list[0].def.id), "ramen_later", "the later one")
	check(ramen_list[0].rdef().countdown_enabled and ramen_list[0].rdef().countdown_max_points == 5 and ramen_list[0].rdef().countdown_s_per_point == 10.0,
		"its countdown is on: from 5 of 10 points, 10 s a point")
	# He dies: the next life rolls anew.
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead", 600), "and came back")
	await frames(10)
	var sp2: RamenSpawnerScript = spawner()
	check(sp2 != null and sp2 != sp, "a new spawner")
	check_eq(sp2.life, 2, "the second life")
	check_eq(sp2.run_seed, SEED, "the same run")
	check(sp2.rolled_intervals[0] != first_rolls[0] or sp2.total_planned != first_total, "rolled again (%.2f vs %.2f)" % [sp2.rolled_intervals[0], first_rolls[0]])
	check_eq(later_ramen().size(), 0, "the ones of the last life are gone")


func test_a_later_ramen_hops_over_a_hot_container_not_into_or_onto_it() -> void:
	await open_k1()
	var box: HotContainerScript = container("k1_cup_t1")
	var table: LayoutGeometryScript.Placed = plat("k1_t1")
	var scene: PackedScene = load("res://enemies/ramen_later.tscn") as PackedScene
	var ramen: RamenScript = flow.builder.spawn_extra(scene, "kitchen", Vector3(box.left_x() - 1.6, table.top + 0.05, 0.0), "ramen_later") as RamenScript
	ramen.awake = true
	teleport(box.right_x() + 5.0, table.top + 0.5)
	Input.action_press("move_right")
	await frames(2)
	Input.action_release("move_right")
	var on_rim: bool = false
	var inside: bool = false
	var crossed: bool = false
	for i: int in 900:
		await tree.physics_frame
		if not is_instance_valid(ramen) or not ramen.alive:
			break
		var x: float = ramen.global_position.x
		var feet: float = ramen.global_position.y
		if x > box.left_x() + 0.05 and x < box.right_x() - 0.05:
			var standing: bool = ramen.hop == RamenScript.Hop.NONE and ramen.is_on_floor() # not in the arc of its hop
			if standing and feet < box.rim_y() - 0.2 and feet > box.table_y() + 0.01:
				inside = true
			if standing and feet > box.table_y() + 0.3:
				on_rim = true
		if x > box.right_x() + 0.2:
			crossed = true
			break
	check(crossed, "it got to the other side of the cup")
	check(not inside, "never down inside it")
	check(not on_rim, "never standing on its rim")


func test_a_ramen_on_the_lane_climbs_the_chair_steps_to_him_on_a_table() -> void:
	await open_k1()
	var lane: LayoutGeometryScript.Placed = plat("kitchen_room_floor")
	var table: LayoutGeometryScript.Placed = plat("k1_t1")
	for scene_path: String in ["res://enemies/ramen.tscn", "res://enemies/ramen_later.tscn"]:
		var ramen: RamenScript = flow.builder.spawn_extra(load(scene_path) as PackedScene, "kitchen",
			Vector3(door("kitchen_arrival_door").global_position.x, lane.top + 0.05, 0.0), "ramen") as RamenScript
		ramen.awake = true
		ramen.lash_cooldown = 1000.0
		teleport(table.left + 1.0, table.top + 0.5)
		Input.action_press("move_right")
		await frames(2)
		Input.action_release("move_right")
		var got_there: bool = await until(func() -> bool: return is_instance_valid(ramen) and ramen.alive \
			and ramen.global_position.x >= table.left and ramen.global_position.x <= table.right \
			and absf(ramen.global_position.y - table.top) < 0.3, 60 * 60)
		check(got_there, "%s: it climbed the chair steps onto his table (x %.1f, y %.1f)" % [scene_path.get_file(), ramen.global_position.x, ramen.global_position.y])
		ramen.queue_free()
		await frames(5)


func test_a_ramen_that_comes_out_of_a_cup_ends_on_the_table_beside_it_and_one_off_the_chopsticks_lands_alive() -> void:
	await open_k1()
	var sp: RamenSpawnerScript = spawner()
	var box: HotContainerScript = container("k1_cup_t2")
	var table: LayoutGeometryScript.Placed = plat("k1_t2")
	teleport(box.right_x() + 6.0, table.top + 0.5)
	Input.action_press("move_right")
	await frames(2)
	Input.action_release("move_right")
	var out: RamenScript = sp._spawn_from(box, {"kind": "cup", "trigger": "timer"}) as RamenScript
	check(out != null and out.alive, "it came out")
	var landed: bool = await until(func() -> bool: return out.hop == RamenScript.Hop.NONE and out.is_on_floor() and absf(out.global_position.y - table.top) < 0.1, 180)
	check(landed, "and stands on the table: " + str(out.global_position))
	var x: float = out.global_position.x
	check(x < box.left_x() or x > box.right_x(), "beside the cup, not in it (%.2f; the cup %.2f..%.2f)" % [x, box.left_x(), box.right_x()])
	check(x > table.left and x < table.right, "on the table")
	var chop: Node3D = null
	for node: Node3D in k1_chopsticks():
		if node.global_position.x > table.left and node.global_position.x < table.right:
			chop = node
	var strand: RamenScript = sp._spawn_from(chop, {"kind": "chopsticks", "trigger": "timer"}) as RamenScript
	check(strand != null and strand.alive, "a strand dropped")
	var landed_strand: bool = await until(func() -> bool: return strand.alive and strand.is_on_floor() and absf(strand.global_position.y - table.top) < 0.15, 120)
	check(landed_strand, "and landed alive on the table: " + str(strand.global_position))


# --- 3c-ii-a-fix: the workers' chopsticks only grab; the toothpick is the stab ------------------------------

func test_a_workers_chopsticks_never_deal_stab_damage_and_still_grab_wiggle_and_throw() -> void:
	await open_k1()
	var chop: Node3D = await stand_in_worker_zone("k1_t3")
	check_eq(chop.cdef.damage_half_hearts, 0, "the workers' pinch has no damage")
	var before: int = gs.hearts
	check(await until(func() -> bool: return chop.held, 600), "grabbed")
	check_eq(gs.hearts, before, "the grab itself cost nothing")
	for i: int in 6:
		await tap("move_left" if i % 2 == 0 else "move_right")
		await frames(2)
	check(not chop.held and chop.throws == 0, "wiggled free")
	check_eq(gs.hearts, before, "freed: nothing lost")
	# Not wiggling: the 2 s throw into the worker's container is the only damage (the landing heart).
	chop.call("set_enabled", false)
	chop.call("set_enabled", true)
	await frames(30)
	teleport(chop.global_position.x, plat("k1_t3").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_left")
	await frames(2)
	Input.action_release("move_left")
	check(await until(func() -> bool: return chop.held, 900), "grabbed again")
	var held_hearts: int = gs.hearts
	await frames(60)
	check_eq(gs.hearts, held_hearts, "held for a second: no damage from the pinch")
	check(await until(func() -> bool: return chop.throws >= 1, 240), "thrown after two seconds")


func stand_in_toothpick_zone(index: int) -> Node3D:
	var pick: Node3D = k1_toothpicks()[index]
	var table: LayoutGeometryScript.Placed = plat("k1_t2" if index == 0 else "k1_t4")
	pick.call("set_enabled", true)
	pick.rng.seed = 11 + index
	pick.call("start")
	teleport(pick.global_position.x, table.top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_left")
	await frames(2)
	Input.action_release("move_left")
	pick.strikes = 0
	pick.call("start") # its clock starts over now that he stands there
	return pick


## Watches a toothpick frame by frame until it has struck `strikes` times in all. Each phase change is one entry:
## {"phase", "frame", "shadow" (was the ground shadow up), "x" (strike x)}.
func watch_pick(pick: Node3D, strikes: int, max_frames: int, events: Array[Dictionary]) -> bool:
	var last: int = int(pick.phase)
	for i: int in max_frames:
		if int(pick.strikes) >= strikes:
			return true
		await tree.physics_frame
		if int(pick.phase) != last:
			last = int(pick.phase)
			events.append({"phase": last, "frame": Engine.get_physics_frames(), "shadow": bool(pick.shadow_shown()), "x": float(pick.strike_x)})
	return int(pick.strikes) >= strikes


func test_a_toothpick_shows_its_shadow_first_then_stabs_for_a_heart_and_its_timing_is_in_range() -> void:
	await open_k1()
	var pick: Node3D = await stand_in_toothpick_zone(0)
	var events: Array[Dictionary] = []
	var before: int = gs.hearts
	check(await watch_pick(pick, 1, 900, events), "it stabs")
	check_eq(before - gs.hearts, 2, "one heart: " + describe())
	check(not events.is_empty() and int(events[0]["phase"]) == 1 and bool(events[0]["shadow"]), "the ground shadow was up when the telegraph began")
	check(pick.get("_pick_shadow") != null, "the shadow is a node of its own")
	# Four more with him out of the way: each one has its shadow and its timing in range.
	teleport(plat("k1_t2").left + 0.3, plat("k1_t2").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	events.clear()
	check(await watch_pick(pick, 5, 2400, events), "four more strikes")
	var telegraphs: Array[Dictionary] = events.filter(func(e: Dictionary) -> bool: return int(e["phase"]) == 1)
	check(telegraphs.size() >= 4, "a telegraph before every stab (%d)" % telegraphs.size())
	for e: Dictionary in telegraphs:
		check(bool(e["shadow"]), "the shadow showed at the telegraph")
	var last_strike: int = -1
	var last_tele: int = -1
	for e: Dictionary in events:
		var frame: int = int(e["frame"])
		match int(e["phase"]):
			1:
				if last_strike >= 0:
					var wait_s: float = float(frame - last_strike) * DT
					var lo: float = pick.def.recover_s + pick.def.strike_hold_s + pick.def.cooldown_min_s - 0.1
					var hi: float = pick.def.recover_s + pick.def.strike_hold_s + pick.def.cooldown_max_s + 0.1
					check(wait_s >= lo and wait_s <= hi, "rest %.2f s inside %.2f..%.2f" % [wait_s, lo, hi])
				last_tele = frame
			2:
				check(absf(float(frame - last_tele) * DT - pick.def.telegraph_s) < 0.1, "telegraph %.2f s" % (float(frame - last_tele) * DT))
				last_strike = frame


func test_a_toothpick_stab_kills_an_enemy_it_hits() -> void:
	await open_k1()
	var pick: Node3D = await stand_in_toothpick_zone(1)
	teleport(plat("k1_t4").right - 0.5, plat("k1_t4").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	var mandu: Node3D = flow.builder.spawn_extra(load("res://enemies/mandu.tscn") as PackedScene, "kitchen",
		Vector3(pick.global_position.x, plat("k1_t4").top + 0.05, 0.0), "lane")
	mandu.set_physics_process(false)
	mandu.global_position = Vector3(pick.global_position.x, plat("k1_t4").top + 0.05, 0.0)
	await frames(3)
	check(mandu.alive, "alive before")
	pick.call("start")
	check(await until(func() -> bool: return int(pick.phase) == 1, 900), "a telegraph begins")
	pick.strike_x = mandu.global_position.x
	check(await until(func() -> bool: return pick.strikes >= 1, 120), "the stab comes")
	await frames(3)
	check(not mandu.alive, "the stab killed it")
