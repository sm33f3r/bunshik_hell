extends "res://tests/map1_base.gd"
## Task 3c-ii-a2 (K1 rebuilt) in the real room, with real input: the gap worker (ride the hand, jump to the shoulder
## and on; stay and be eaten; jump off during the telegraph; again and again; the floor under him is closed), the back
## workers (a body joined to one tool, feet and a container), the outline inside a container, and the later 라면 at the
## gap. A teleport only puts him at the start of a test.

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const SideWorkerScript := preload("res://hazards/side_worker.gd")
const BackWorkerScript := preload("res://hazards/back_worker.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const RamenScript := preload("res://enemies/ramen.gd")
const RamenSpawnerScript := preload("res://enemies/ramen_spawner.gd")

const SEED: int = 4242


func door() -> WallDoorScript:
	return flow.builder.door_nodes["kitchen_door"] as WallDoorScript


func walk_to(x: float) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	await until(func() -> bool: return absf(player.global_position.x - x) < 0.25, 600)
	Input.action_release(dir)
	await frames(8)


## The kitchen, entered by the door (W), the seed fixed, its random hazards and the spawner stopped.
func open_k1() -> void:
	await open_prompt()
	gs.set("game_seed", SEED)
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
	await tap("look_up")
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 600)
	await until(func() -> bool: return player.get("grounded"), 90)
	for file: String in ["toothpick.gd", "worker_feet.gd", "chopsticks.gd"]:
		for node: Node3D in hazards_of(file):
			node.call("set_enabled", false)
	for spawner: Node in tree.get_nodes_in_group("ramen_spawners"):
		spawner.set_physics_process(false)
	await frames(5)


func gap_worker() -> SideWorkerScript:
	return flow.builder.side_worker_nodes["gap_worker"] as SideWorkerScript


## From near the end of table 2, walks right onto the resting hand and stops there.
func step_onto_hand() -> bool:
	var worker: SideWorkerScript = gap_worker()
	var table: LayoutGeometryScript.Placed = plat("k1_t2")
	teleport(table.right - 2.0, table.top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	var before: int = worker.lifts
	Input.action_press("move_right")
	await until(func() -> bool: return player.global_position.x >= worker.frame.rest.x - 0.5, 120)
	Input.action_release("move_right")
	return await until(func() -> bool: return worker.lifts > before, 60)


func jump_right(hold: int = 24) -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(hold)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	Input.action_release("move_right")
	await frames(3)


func on_shoulder() -> bool:
	var f: Object = gap_worker().frame
	return player.get("grounded") and absf(feet_y() - f.shoulder_top) < 0.15 \
		and player.global_position.x >= f.torso.position.x - 0.4 and player.global_position.x <= f.torso.end.x + 0.4


# --- The gap worker ------------------------------------------------------------------------------------

func test_land_on_the_hand_ride_it_up_jump_to_the_shoulder_and_on_to_table_3() -> void:
	await open_k1()
	var worker: SideWorkerScript = gap_worker()
	var hearts: int = gs.hearts
	check(await step_onto_hand(), "he is on the hand and it starts up: " + describe())
	check(await until(func() -> bool: return worker.phase == SideWorkerScript.Phase.WINDOW, 120), "raised")
	await frames(10)
	check(absf(feet_y() - worker.frame.raised.y) < 0.2, "he rode it up: " + describe())
	await jump_right()
	check(on_shoulder(), "on the shoulder: " + describe())
	await jump_right()
	check(on_top_of("k1_t3"), "on table 3: " + describe())
	check_eq(gs.hearts, hearts, "no damage on the way")
	check_eq(worker.eaten, 0, "not eaten")


func test_staying_on_the_hand_the_mouth_opens_and_he_is_eaten_for_two_hearts_and_spat_onto_the_floor() -> void:
	await open_k1()
	var worker: SideWorkerScript = gap_worker()
	var hearts: int = gs.hearts
	check(await step_onto_hand(), "on the hand")
	check(await until(func() -> bool: return worker.phase == SideWorkerScript.Phase.TELEGRAPH, 300), "the telegraph")
	var started: int = Engine.get_physics_frames()
	await frames(30)
	check(worker.mouth_open > 0.5, "the mouth is open")
	check_eq(gs.hearts, hearts, "nothing yet")
	check(await until(func() -> bool: return worker.eaten == 1, 60), "eaten")
	var waited: float = float(Engine.get_physics_frames() - started) / 60.0
	check(absf(waited - worker.def.telegraph_s) < 0.1, "after %.2f s" % waited)
	check_eq(gs.hearts, hearts - 4, "two hearts")
	check(await until(func() -> bool: return not worker.spitting() and player.get("grounded"), 150), "spat out")
	await frames(10)
	check(absf(feet_y() - worker.frame.floor_y) < 0.1 and player.global_position.x < worker.frame.floor_block().x,
		"on the floor lane on table 2's side: " + describe())
	check(not player.get("controlled"), "free again")
	# Again, for ever: after the return and the cooldown the same hand takes him up once more.
	check(await until(func() -> bool: return worker.phase == SideWorkerScript.Phase.REST, 240), "back to rest")
	check(await step_onto_hand(), "again")
	check(await until(func() -> bool: return worker.phase == SideWorkerScript.Phase.WINDOW, 120), "raised again")
	await jump_right()
	check(on_shoulder(), "and across this time: " + describe())


func test_jumping_off_during_the_telegraph_escapes() -> void:
	await open_k1()
	var worker: SideWorkerScript = gap_worker()
	var hearts: int = gs.hearts
	check(await step_onto_hand(), "on the hand")
	check(await until(func() -> bool: return worker.phase == SideWorkerScript.Phase.TELEGRAPH, 300), "the telegraph")
	await frames(12)
	await jump_right()
	await frames(60)
	check_eq(worker.eaten, 0, "not eaten")
	check_eq(gs.hearts, hearts, "no damage: " + describe())


func test_the_floor_under_him_is_closed() -> void:
	await open_k1()
	var worker: SideWorkerScript = gap_worker()
	var floor_top: float = plat("kitchen_room_floor").top
	teleport(worker.frame.floor_block().x - 4.0, floor_top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_press("move_right")
	for i: int in 5:
		Input.action_press("jump")
		await frames(25)
		Input.action_release("jump")
		await frames(35)
	Input.action_release("move_right")
	check(player.global_position.x < worker.frame.floor_block().x, "he cannot get past on the floor: " + describe())


# --- The back workers ----------------------------------------------------------------------------------

func test_every_back_worker_is_a_body_joined_to_his_tool_feet_and_container() -> void:
	await open_k1()
	var bodies: Array[Node3D] = hazards_of("back_worker.gd")
	check_eq(bodies.size(), 8, "eight workers")
	var table_top: float = plat("k1_t1").top
	for node: Node3D in bodies:
		var worker: BackWorkerScript = node as BackWorkerScript
		check(worker.tool != null and worker.feet != null and worker.container != null, "%s: tool, feet and container" % worker.worker_id)
		check(worker.body_z() < worker.table_back_z(), "%s: he sits behind the table" % worker.worker_id)
		check(worker.shoulder_height() > table_top + 3.0 and worker.head_top() > table_top + 8.0, "%s: human size" % worker.worker_id)
		check(worker.find_children("*", "CollisionShape3D", true, false).is_empty(), "%s: only a picture" % worker.worker_id)
		for i: int in 2:
			check(worker.ankles[i].distance_to(worker.ankle_point(i)) < 0.05, "%s: shin %d ends on the foot" % [worker.worker_id, i])
			check(worker.knees[i].y < table_top - 1.0, "%s: the leg is under the table" % worker.worker_id)
	# A lifted foot takes its shin with it.
	var first: BackWorkerScript = bodies[0] as BackWorkerScript
	var pair: WorkerFeetScript = first.feet as WorkerFeetScript
	var down: float = first.ankles[0].y
	pair.set_enabled(true)
	pair.feet[1].timer = 9999.0
	pair.feet[0].phase = WorkerFeetScript.Phase.HOLD
	pair.feet[0].rise = pair.def.lift_m
	pair.feet[0].timer = 9999.0
	await frames(10)
	check(first.ankles[0].y > down + pair.def.lift_m * 0.6, "the shin follows the lifted foot (%.2f -> %.2f)" % [down, first.ankles[0].y])


func test_a_workers_hand_is_on_his_chopsticks_while_they_hold_him() -> void:
	await open_k1()
	var body: BackWorkerScript = null
	for node: Node3D in hazards_of("back_worker.gd"):
		if String(node.get("worker_id")) == "w4":
			body = node as BackWorkerScript
	var chop: Node3D = body.tool
	chop.call("set_enabled", true)
	teleport(chop.global_position.x, plat("k1_t2").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await tap("move_left")
	check(await until(func() -> bool: return chop.held, 600), "grabbed")
	await frames(40)
	check(body.hand.distance_to(chop.call("grip_point")) < 0.2, "the hand holds the sticks")


# --- The containers and the later 라면 ------------------------------------------------------------------

func test_his_outline_shows_while_he_is_inside_a_container() -> void:
	await open_k1()
	var box: HotContainerScript = flow.builder.fixture_nodes.get("k1_cup_t1") as HotContainerScript
	teleport(box.global_position.x, box.inside_y() + player.body_half_height + 0.05)
	await tap("move_left")
	await frames(20)
	check(box.outline_shown(), "inside: " + describe())
	teleport(box.right_x() + 3.0, box.table_y() + 0.5)
	await tap("move_right")
	await frames(20)
	check(not box.outline_shown(), "outside: " + describe())


func test_a_later_ramen_never_uses_the_hand_and_stays_on_its_side() -> void:
	await open_k1()
	var worker: SideWorkerScript = gap_worker()
	var table: LayoutGeometryScript.Placed = plat("k1_t2")
	var ramen: RamenScript = flow.builder.spawn_extra(load("res://enemies/ramen_later.tscn") as PackedScene, "kitchen",
		Vector3(table.right - 2.0, table.top + 0.05, 0.0), "ramen_later") as RamenScript
	ramen.awake = true
	ramen.lash_cooldown = 1000.0
	var far: LayoutGeometryScript.Placed = plat("k1_t3")
	teleport(far.left + 4.0, far.top + 0.5)
	await tap("move_right")
	var furthest: float = ramen.global_position.x
	var on_hand: bool = false
	for i: int in 600:
		await tree.physics_frame
		if not is_instance_valid(ramen) or not ramen.alive:
			break
		furthest = maxf(furthest, ramen.global_position.x)
		# Well past the table's end (more than its own half width) and still up at table height, standing: on the hand.
		var x: float = ramen.global_position.x
		if ramen.is_on_floor() and x > table.right + 1.2 and x < worker.frame.torso.position.x 				and absf(ramen.global_position.y - table.top) < 0.15:
			on_hand = true
			print("      [ramen] on the hand at ", ramen.global_position, " table end ", table.right)
	check(not on_hand, "never standing on the hand")
	print("      [ramen] ends at ", ramen.global_position if is_instance_valid(ramen) else Vector3.ZERO, ", table end ", table.right, " top ", table.top)
	check(furthest < worker.frame.torso.end.x - 1.0, "never past him (got to %.2f; his back %.2f)" % [furthest, worker.frame.torso.end.x])
	check_eq(worker.lifts, 0, "the hand did not take it up")


func test_the_spawner_of_the_new_room_still_spawns_on_his_side() -> void:
	await open_k1()
	var spawner: RamenSpawnerScript = tree.get_nodes_in_group("ramen_spawners")[0] as RamenSpawnerScript
	for node: Node in tree.get_nodes_in_group("ramen_spawners"):
		if (node as Node3D).is_inside_tree():
			spawner = node as RamenSpawnerScript
	spawner.set_physics_process(true)
	teleport(plat("k1_t1").left + 12.0, plat("k1_t1").top + 0.5)
	await tap("move_right")
	check(await until(func() -> bool: return not spawner.spawn_events().is_empty(), 60 * 60), "a 라면 came out")
	var barrier: float = flow.builder.crossing_barriers("kitchen")[0]
	for node: Node3D in flow.builder.enemies_of("kitchen"):
		if node is RamenScript and node.alive:
			check(node.global_position.x < barrier, "on his side (%.1f < %.1f)" % [node.global_position.x, barrier])
