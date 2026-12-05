extends "res://tests/map1_base.gd"
## Task 3c-ii-b (K2, the kimbab prep table) in the real room, with real input: both ways up onto the counter, the cook's
## clogs, the sticky rice, the filling strips, the mat that rolls him up, the knife and its slices, the uncut roll and
## its slice train, and the whole line crossed on several seeds. A teleport only puts him at the start of a test; the
## cook is moved on to a station (_enter) to save waiting for him to get there.

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const LineScript := preload("res://hazards/kimbab_line.gd")
const LineDefScript := preload("res://hazards/kimbab_line_def.gd")
const FeetScript := preload("res://hazards/kimbab_cook_feet.gd")

const SEED: int = 4242


func door() -> WallDoorScript:
	return flow.builder.door_nodes["kitchen_door"] as WallDoorScript


func walk_to(x: float, max_frames: int = 600) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	await until(func() -> bool: return (x - player.global_position.x) * sign_x < 0.2, max_frames)
	Input.action_release(dir)
	await frames(8)


## The kitchen, entered by the door (W), the seed fixed, K1's hazards and spawner stopped.
func open_k2(seed_value: int = SEED) -> void:
	await open_prompt()
	gs.set("game_seed", seed_value)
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
	line().patch().call("set_enabled", true) # the sticky rice is part of the line: not one of the floor's hazards
	await frames(5)


func line() -> LineScript:
	return tree.get_first_node_in_group("kimbab_lines") as LineScript


## The cook stands still; his clogs go to `feet_x`.
func park_cook(feet_x: float) -> void:
	var k: LineScript = line()
	k.set_enabled(false)
	k.feet.place(feet_x)
	await frames(60)


## The cook starts work at the station of `kind` at once.
func work_at(kind: String) -> void:
	var k: LineScript = line()
	var index: int = k.def.station_index(kind)
	k.feet.place(k.stand_x(index))
	for i: int in 2:
		k.cook.place_hand(i, Vector3(k.station_x(index) + (-2.6 if i == 0 else 2.6), k.counter_y + 2.1, 0.0))
	k.set_enabled(true)
	k.call("_enter", index)


## A copy of the line's data to change for one test.
func own_def() -> LineDefScript:
	var k: LineScript = line()
	k.def = k.def.duplicate() as LineDefScript
	return k.def


func stand_at(x: float, y: float) -> void:
	teleport(x, y + 0.34)
	await until(func() -> bool: return player.get("grounded"), 90)


## Holds `dir` and jumps once he is past `from_x`; waits until he lands.
func run_jump(dir: String, from_x: float, hold: int = 24) -> void:
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press(dir)
	await until(func() -> bool: return (player.global_position.x - from_x) * sign_x >= 0.0, 300)
	Input.action_press("jump")
	await frames(hold)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 150)
	Input.action_release(dir)
	await frames(4)


## Jumps, steers toward `target_x` a moment later (up first, so he clears the edge of a step above), lets go of the direction as he comes over it; waits until he lands.
func hop_to(target_x: float, steer_after: int = 6) -> void:
	var dir: String = "move_right" if target_x > player.global_position.x else "move_left"
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press("jump")
	for i: int in 150:
		await tree.physics_frame
		if i == steer_after:
			Input.action_press(dir)
		if i == 24:
			Input.action_release("jump")
		if i >= steer_after and (target_x - player.global_position.x) * sign_x < 0.45:
			Input.action_release(dir)
		if i > 6 and player.get("grounded"):
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await frames(20)


## Left, right, left, right... until `done`.
func wiggle_until(done: Callable, presses: int) -> void:
	for i: int in presses:
		if done.call():
			return
		await tap("move_left" if i % 2 == 0 else "move_right")
		await frames(2)


# --- The two ways in ---------------------------------------------------------------------------------

func test_from_table_4_a_hop_up_reaches_the_landing_and_the_line() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var t4: LayoutGeometryScript.Placed = plat("k1_t4")
	await stand_at(t4.right - 1.6, t4.top) # past the cup that stands near the table's end
	check(on_top_of("k1_t4"), "on table 4: " + describe())
	await run_jump("move_right", t4.right - 0.4)
	check(on_top_of("k2_counter_in"), "on the landing counter: " + describe())
	var landing: LayoutGeometryScript.Placed = plat("k2_counter_in")
	await run_jump("move_right", landing.right - 0.4)
	check(on_top_of("k2_counter_line"), "on the line's counter: " + describe())


func test_from_the_floor_up_the_cardboard_boxes() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var floor_top: float = plat("k2_floor").top
	var lowest: LayoutGeometryScript.Placed = plat("k2_boxes_8")
	if lowest.top > plat("k2_boxes_1").top:
		lowest = plat("k2_boxes_1")
	await stand_at(lowest.right + 1.8, floor_top)
	check(absf(feet_y() - floor_top) < 0.1, "on the floor: " + describe())
	var steps: Array[LayoutGeometryScript.Placed] = []
	for i: int in range(1, 9):
		steps.append(plat("k2_boxes_%d" % i))
	steps.sort_custom(func(a: LayoutGeometryScript.Placed, b: LayoutGeometryScript.Placed) -> bool: return a.top < b.top)
	await walk_to(steps[0].right + 0.9, 90)
	for step: LayoutGeometryScript.Placed in steps:
		await hop_to((step.left + step.right) * 0.5)
		if not on_top_of(step.def.id):
			check(false, "up onto %s (%.2f..%.2f, top %.2f): %s" % [step.def.id, step.left, step.right, step.top, describe()])
			return
	var counter: LayoutGeometryScript.Placed = plat("k2_counter_line")
	await walk_to(steps[-1].left + 0.55, 60)
	await hop_to(counter.left + 1.2)
	check(on_top_of("k2_counter_line"), "up from the top box onto the line's counter: " + describe())


func test_the_floor_lane_runs_under_the_counter_past_the_clogs() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var floor_top: float = plat("k2_floor").top
	await stand_at(plat("k2_counter_in").left + 2.0, floor_top)
	await walk_to(plat("k2_boxes_1").right + 12.0)
	check(player.global_position.x > plat("k2_boxes_1").right + 11.0 and absf(feet_y() - floor_top) < 0.1,
		"walked under the boxes and the counter: " + describe())


# --- The cook ----------------------------------------------------------------------------------------

func test_the_cook_is_there_at_load_and_his_hands_work_the_line_in_order() -> void:
	await open_k2()
	var k: LineScript = line()
	check(k != null and k.cook != null, "a cook")
	check_eq(tree.get_nodes_in_group("cook_feet").size(), 1, "one pair of clogs")
	check_eq(k.cook.hands.size(), 2, "two hands")
	check(await until(func() -> bool: return k.cycles >= 1 and k.visited.size() >= 6, 60 * 90), "a whole cycle: " + str(k.visited))
	check_eq(k.visited.slice(0, 6), ["rice", "fillings", "mat", "knife", "uncut", "rice"] as Array[String], "left to right and again")


func test_a_clog_is_standable_and_its_step_is_one_heart_after_a_lift() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var feet: FeetScript = line().feet
	feet.set_enabled(false)
	var foot: FeetScript.Foot = feet.feet[0]
	var floor_top: float = plat("k2_floor").top
	await stand_at(feet.foot_x(foot), floor_top + feet.height_m())
	check(player.get("grounded") and absf(feet_y() - floor_top - feet.height_m()) < 0.12, "standing on a clog: " + describe())
	await stand_at(feet.pair_left() - 0.9, floor_top)
	var hearts: int = gs.hearts
	feet.set_enabled(true)
	foot.timer = 0.0
	feet.feet[1].timer = 100.0
	check(await until(func() -> bool: return foot.phase == FeetScript.Phase.LIFT, 30), "the lift")
	await frames(30)
	check_eq(gs.hearts, hearts, "the lift only warns")
	Input.action_press("move_right")
	await until(func() -> bool: return player.global_position.x >= feet.foot_x(foot) - 1.0, 40)
	Input.action_release("move_right")
	check(await until(func() -> bool: return foot.stomps > 0 and foot.phase != FeetScript.Phase.STOMP, 90), "the stomp")
	check_eq(hearts - gs.hearts, 2, "one heart: " + describe())


# --- Rice and fillings -------------------------------------------------------------------------------

func test_the_spread_rice_sticks_him_and_wiggling_frees_him() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var k: LineScript = line()
	var patch: Node3D = k.patch()
	var right: float = patch.global_position.x + patch.get("width_m") * 0.5
	await stand_at(right + 1.0, k.counter_y)
	Input.action_press("move_left")
	var caught: bool = await until(func() -> bool: return player.get("stuck") != null, 60)
	Input.action_release("move_left")
	check(caught, "stuck: " + describe())
	var x: float = player.global_position.x
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	check(absf(player.global_position.x - x) < 0.1, "and cannot walk off")
	await wiggle_until(func() -> bool: return player.get("stuck") == null, 30)
	check(player.get("stuck") == null, "free: " + describe())


func test_the_spinach_slides_and_the_danmuji_bounces() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var k: LineScript = line()
	var slides: Array[float] = []
	for i: int in [1, 2]: # 시금치, 햄
		var span: Vector2 = k.strip_span(i)
		await stand_at(span.x + 0.25, k.strip_top(i))
		await frames(10)
		Input.action_press("move_right")
		await frames(9)
		Input.action_release("move_right")
		var at: float = player.global_position.x
		await frames(8)
		slides.append(player.global_position.x - at)
	check(slides[0] > slides[1] + 0.1, "on the spinach he slides on: %.2f against %.2f m" % [slides[0], slides[1]])
	var yellow: Vector2 = k.strip_span(3)
	teleport((yellow.x + yellow.y) * 0.5, k.strip_top(3) + 1.0)
	var rose: bool = await until(func() -> bool: return player.velocity.y > 8.0, 90)
	check(rose, "the 단무지 throws him up: " + describe())
	var peak: float = 0.0
	for i: int in 50:
		await tree.physics_frame
		peak = maxf(peak, feet_y() - k.strip_top(3))
	check(peak > 2.0, "higher than a hop: %.2f m" % peak)


# --- The mat -----------------------------------------------------------------------------------------

## He stands on the sheet as the cook takes the mat's edge, and is rolled in.
func get_rolled() -> bool:
	var k: LineScript = line()
	var sheet: Vector2 = k.sheet_span()
	await stand_at(sheet.x + 0.7, k.counter_y)
	work_at("mat")
	Input.action_press("move_right")
	await until(func() -> bool: return player.global_position.x >= (sheet.x + sheet.y) * 0.5 - 0.2, 60)
	Input.action_release("move_right")
	return await until(func() -> bool: return k.captive != null, 200)


func test_rolled_into_the_kimbab_he_wiggles_out_of_its_end() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var k: LineScript = line()
	check(await get_rolled(), "rolled in: " + describe())
	await frames(3)
	check(k.outline_shown(), "his outline through the roll")
	check_eq(player.get("held_by"), k, "held")
	var hearts: int = gs.hearts
	await wiggle_until(func() -> bool: return k.captive == null, 20)
	check(k.captive == null and player.get("held_by") == null, "out: " + describe())
	check_eq(k.wiggle_outs, 1, "by wiggling")
	await until(func() -> bool: return player.get("grounded"), 90)
	check_eq(gs.hearts, hearts, "unhurt")


func test_still_in_the_roll_at_the_knife_he_is_sliced_to_death() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var k: LineScript = line()
	check(await get_rolled(), "rolled in: " + describe())
	var deaths: Array[int] = [0]
	gs.connect("died", func() -> void: deaths[0] += 1)
	check(await until(func() -> bool: return k.times_sliced > 0, 60 * 15), "the knife comes")
	await frames(2)
	check_eq(deaths[0], 1, "death: " + describe())


func test_with_sliced_kills_off_he_loses_two_hearts_and_is_spat_onto_the_floor() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	own_def().sliced_kills = false
	var k: LineScript = line()
	check(await get_rolled(), "rolled in: " + describe())
	var hearts: int = gs.hearts
	check(await until(func() -> bool: return k.times_sliced > 0, 60 * 15), "the knife comes")
	check(await until(func() -> bool: return player.get("held_by") == null and player.get("grounded"), 240), "spat out: " + describe())
	check_eq(hearts - gs.hearts, 4, "two hearts")
	check(absf(feet_y() - plat("k2_floor").top) < 0.15, "on the floor lane: " + describe())


# --- The knife ---------------------------------------------------------------------------------------

func test_the_knife_shadows_first_costs_two_hearts_and_leaves_slices_to_stand_on() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var def: LineDefScript = own_def()
	def.uncut_chance = 0.0
	var k: LineScript = line()
	await stand_at(k.chop_x(0), k.counter_y)
	var hearts: int = gs.hearts
	k.roll_at = "board"
	k.set("_roll_length", k.roll_length_m())
	# The board's roll is a picture: he stands in it as the knife starts.
	work_at("knife")
	check(await until(func() -> bool: return k.shadow_shown(), 90), "the shadow")
	check_eq(gs.hearts, hearts, "a warning first")
	check(await until(func() -> bool: return k.chops_done >= 1, 120), "the chop")
	await frames(2)
	check_eq(hearts - gs.hearts, 4, "two hearts: " + describe())
	# Out of the way while he chops the rest.
	await stand_at(k.station_x(k.def.station_index("uncut")) + 4.0, k.counter_y)
	check(await until(func() -> bool: return k.phase == LineScript.Phase.KNIFE_LINGER, 60 * 10), "all cut")
	check_eq(k.slices.size(), def.chops, "a slice a chop")
	var place: Vector3 = k.slice_place(1)
	await stand_at(place.x, place.y + 0.4)
	check(player.get("grounded") and feet_y() > k.counter_y + 0.2, "standing on the slices: " + describe())
	check(await until(func() -> bool: return k.slices.is_empty(), 60 * 10), "swept away")
	# The sweeping hand is solid, so he may be left riding it: he walks off it. Either way nothing of the slices
	# holds him up any more.
	await frames(30)
	Input.action_press("move_right")
	var down: bool = await until(func() -> bool: return player.get("grounded") and feet_y() < k.counter_y + k.roll_diameter_m() + 0.15, 240)
	Input.action_release("move_right")
	check(down, "off the slices and down again: " + describe())


# --- The uncut roll -----------------------------------------------------------------------------------

func test_the_uncut_roll_comes_alive_and_charges_him() -> void:
	await open_k2()
	await park_cook(line().stand_x(1))
	var k: LineScript = line()
	var mat: Vector2 = k.station_span("mat")
	await stand_at((mat.x + mat.y) * 0.5, k.counter_y)
	var hearts: int = gs.hearts
	var start: float = player.global_position.x
	var roll: Node3D = k.wake_uncut_roll()
	check(roll != null, "awake")
	var from: float = roll.global_position.x
	await frames(30)
	check(roll.global_position.x < from - 1.0, "charging along the counter: %.1f -> %.1f" % [from, roll.global_position.x])
	check(await until(func() -> bool: return gs.hearts < hearts, 240), "it hits him: " + describe())
	check_eq(hearts - gs.hearts, 2, "one heart")
	check(player.global_position.x < start - 0.2 or player.velocity.x < 0.0, "knocked back: " + describe())
	check(await until(func() -> bool: return not is_instance_valid(roll) or not roll.get("alive"), 60 * 15), "it falls off the end and breaks up")


func test_the_knife_cuts_the_charging_roll_into_a_slice_train() -> void:
	await open_k2()
	await park_cook(line().stand_x(3))
	var def: LineDefScript = own_def()
	def.uncut_chance = 1.0
	var k: LineScript = line()
	await stand_at(plat("k2_counter_in").left + 3.0, k.counter_y)
	var tries: int = 0
	while k.trains_cut == 0 and tries < 8:
		tries += 1
		k.tray_has_roll = true
		k.roll_at = "board"
		k.set("_roll_length", k.roll_length_m())
		work_at("knife")
		await until(func() -> bool: return k.trains_cut > 0 or k.phase == LineScript.Phase.KNIFE_LINGER, 60 * 12)
		if k.trains_cut == 0:
			await frames(60 * 6)
			clear_enemies()
	check(k.trains_cut > 0, "cut into a train within %d knife works (%d roused)" % [tries, k.uncut_wakes])
	print("      [K2] the knife caught the uncut roll on try %d" % tries)
	await frames(5)
	check(slices().size() >= 3, "the dining room's slice train: %d" % slices().size())


# --- Across ------------------------------------------------------------------------------------------

## Something solid or sticky just ahead of him on the counter?
func _must_jump(k: LineScript) -> bool:
	var x: float = player.global_position.x
	var low: float = feet_y()
	var tub: Vector2 = k.tub_span()
	var patch: Node3D = k.patch()
	var patch_left: float = patch.global_position.x - patch.get("width_m") * 0.5
	var boxes: Array[Vector3] = [Vector3(tub.x, tub.y, k.tub_top())]
	for i: int in k.def.strips.size():
		boxes.append(Vector3(k.strip_span(i).x, k.strip_span(i).y, k.strip_top(i)))
	if k.tray_has_roll:
		var tray: float = k.tray_body().global_position.x
		boxes.append(Vector3(tray - k.roll_length_m() * 0.5, tray + k.roll_length_m() * 0.5, k.counter_y + k.roll_diameter_m()))
	for slice: StaticBody3D in k.slices:
		boxes.append(Vector3(slice.global_position.x - 0.5, slice.global_position.x + 0.5, slice.global_position.y + 0.35))
	var hand: Vector3 = k.cook.hand_size()
	for i: int in 2:
		var at: Vector3 = k.cook.hand_at(i)
		if at.y < k.counter_y + 1.0:
			boxes.append(Vector3(at.x - hand.x * 0.5, at.x + hand.x * 0.5, at.y + hand.y))
	for box: Vector3 in boxes:
		if box.z > low + 0.12 and box.x - (x + 0.48) < 0.7 and box.y > x + 0.48:
			return true
	if patch.get("armed") and patch_left - x < 1.0 and patch_left - x > -0.2 and low < k.counter_y + 0.3:
		return true
	for node: Node in tree.get_nodes_in_group("enemies"):
		var enemy: Node3D = node as Node3D
		if enemy != null and enemy.get("alive") and absf(enemy.global_position.y - k.counter_y) < 1.5 \
				and enemy.global_position.x - x > -0.5 and enemy.global_position.x - x < 4.2:
			return true
	return false


## Should he stand and wait before the mat or the knife?
func _must_wait(k: LineScript) -> bool:
	var x: float = player.global_position.x
	var sheet: Vector2 = k.sheet_span()
	var board: Vector2 = k.station_span("knife")
	var mat_coming: bool = k.mat_busy() or k.phase == LineScript.Phase.MAT_PRESS \
		or (k.phase == LineScript.Phase.WALK and k.kind_now() == "mat")
	if mat_coming and x < sheet.x - 0.5 and x > sheet.x - 2.4:
		return true
	var knife_coming: bool = k.roll_at != "" or mat_coming
	return knife_coming and x < board.x - 0.5 and x > board.x - 2.4


## Walks the whole line from its left end to the end of the counter, jumping what is in the way and waiting for the mat
## and the knife. Real input only. Returns the seconds it took, or -1.
func cross_the_line(seconds: float) -> float:
	var k: LineScript = line()
	var counter: LayoutGeometryScript.Placed = plat("k2_counter_line")
	var goal: float = counter.right - 1.5
	var held: int = 0
	var best: float = 0.0
	for i: int in int(seconds * 60.0):
		if player.global_position.x >= goal and player.get("grounded"):
			Input.action_release("move_right")
			Input.action_release("jump")
			return float(i) / 60.0
		if state() == "dead":
			break
		best = maxf(best, player.global_position.x)
		if player.get("stuck") != null:
			Input.action_release("jump")
			Input.action_release("move_right")
			await tap("move_left")
			await tap("move_right")
			continue
		if player.get("held_by") != null:
			Input.action_release("move_right")
			await tap("move_left")
			await tap("move_right")
			continue
		if feet_y() < k.counter_y - 1.5:
			break # off the counter
		if player.get("grounded") and _must_wait(k):
			Input.action_release("move_right")
		else:
			Input.action_press("move_right")
		if held > 0:
			held -= 1
			if held == 0:
				Input.action_release("jump")
		elif player.get("grounded") and not _must_wait(k) and _must_jump(k):
			Input.action_press("jump")
			held = 20
		await tree.physics_frame
	Input.action_release("move_right")
	Input.action_release("jump")
	failures.append("stopped at %.1f of %.1f (furthest %.1f), phase %s: %s" % [player.global_position.x, goal, best,
		LineScript.Phase.keys()[k.phase], describe()])
	return -1.0


func _cross_on_seed(seed_value: int, wait_s: float) -> void:
	await open_k2(seed_value)
	var k: LineScript = line()
	var counter: LayoutGeometryScript.Placed = plat("k2_counter_line")
	await stand_at(counter.left + 2.0, counter.top)
	await frames(int(wait_s * 60.0))
	var hearts: int = gs.hearts
	var took: float = await cross_the_line(90.0)
	check(took >= 0.0, "seed %d: across" % seed_value)
	print("      [K2] seed %d: crossed in %.1f s, %d half-hearts lost, captured %d" % [seed_value, took, hearts - gs.hearts, k.captures])


func test_the_line_can_be_crossed_on_seed_4242() -> void:
	await _cross_on_seed(4242, 0.0)


func test_the_line_can_be_crossed_on_seed_7_starting_mid_cycle() -> void:
	await _cross_on_seed(7, 9.0)


func test_the_line_can_be_crossed_on_seed_1234_starting_later() -> void:
	await _cross_on_seed(1234, 17.0)


func test_the_line_can_be_crossed_on_seed_99_as_the_knife_works() -> void:
	await _cross_on_seed(99, 24.0)


func test_a_new_life_builds_a_new_cook() -> void:
	await open_k2()
	var first: LineScript = line()
	var x: float = first.global_position.x
	player.call("kill")
	check(await until(func() -> bool: return line() != null and line() != first and flow.phase == MapFlowScript.Phase.IDLE, 600), "a new line")
	check_eq(tree.get_nodes_in_group("kimbab_lines").size(), 1, "one of it")
	check_eq(tree.get_nodes_in_group("cook_feet").size(), 1, "one pair of clogs")
	check(absf(line().global_position.x - x) < 0.01, "in the same place")
	check_eq(line().cycles, 0, "from the start")
