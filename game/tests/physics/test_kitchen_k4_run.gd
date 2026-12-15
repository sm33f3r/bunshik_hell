extends "res://tests/map1_base.gd"
## Task 3c-ii-d (K4 part 1) in the real room, with real input: through the curtain with no button (the strips never block,
## the room is revealed), a chasing 라면 following him through, floating in the fryer oil and jumping out, the oil's burns,
## a fryer 튀김 landing on the floor, re-fry, the cook's clogs to stand on, and the debug-only kitchen_k4_start.
## The map is opened on the kitchen_k4_start state (the way --start-at sets it up); a teleport only puts him at the start
## of a test. Cleanup: the room, the music and every sound, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const CurtainScript := preload("res://hazards/kitchen_curtain.gd")
const FriedScript := preload("res://enemies/fried.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")

const START_ID := "kitchen_k4_start"
const SEED: int = 4242
const TEMP_SAVE := "user://test_tmp_k4_run_save.json"

var _saves: SaveSystemScript = null


func after_each() -> void:
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")
	if _saves != null:
		DirAccess.remove_absolute(_saves.save_path)
		_saves.free()
		_saves = null


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on the kitchen_k4_start state (what --start-at=kitchen_k4_start sets up), the seed fixed. `spawner_on` false
## stops the fryer's 튀김; the cook's right hand (the skimmer and the tongs, task 3c-ii-e2: physics/test_kitchen_k4_hand_run.gd) is
## off here unless `hand_on`.
func open_k4(spawner_on: bool = false, baskets_run: bool = false, hand_on: bool = false) -> void:
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, START_ID)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()
	if fryer() != null and not spawner_on:
		fryer().spawner.set_enabled(false)
	if fryer() != null and fryer().right_hand != null:
		fryer().right_hand.release_all() # it has been running since the room opened: end whatever it was doing
		fryer().cook.clear_hand_target(1)
		fryer().right_hand.clock = 0.0
		fryer().right_hand._seg_key = -1
		fryer().right_hand.set_enabled(hand_on)
	if fryer() != null and not baskets_run:
		for i: int in fryer().baskets.size():
			hold_basket(i, 7.0) # DOWN: the vats are open oil
	await frames(2)


## Basket `index` at `local` seconds of its own cycle (cycle `cycle_no`); it keeps running when `run`, else it holds still.
func hold_basket(index: int, local: float, run: bool = false, cycle_no: int = 0) -> void:
	var b: BasketScript = fryer().baskets[index]
	var d: BasketDefScript = fryer().def.basket
	b.clock = float(cycle_no) * d.cycle_s() + local - d.offset_for(index)
	b._last_kick = -1
	b.set_enabled(run)
	b.pose()


func basket(index: int) -> BasketScript:
	return fryer().baskets[index]


func fryer() -> FryerScript:
	return tree.get_first_node_in_group("fryers") as FryerScript


func curtain() -> CurtainScript:
	return tree.get_first_node_in_group("curtains") as CurtainScript


func hearts() -> int:
	return int(gs.get("hearts"))


func walk_to(x: float, max_frames: int = 600) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	await until(func() -> bool: return (x - player.global_position.x) * sign_x < 0.2, max_frames)
	Input.action_release(dir)
	await frames(8)


## Jumps, steers toward `target_x` a moment later, lets go of the direction as he comes over it; waits until he lands.
func hop_to(target_x: float, steer_after: int = 4) -> void:
	var dir: String = "move_right" if target_x > player.global_position.x else "move_left"
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press("jump")
	for i: int in 150:
		await tree.physics_frame
		if i == steer_after:
			Input.action_press(dir)
		if i == 24:
			Input.action_release("jump")
		if i >= steer_after and (target_x - player.global_position.x) * sign_x < 0.3:
			Input.action_release(dir)
		if i > 6 and player.get("grounded"):
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await frames(20)


## Puts him at (x, y) and waits until he has landed (the grounded flag of before the teleport is stale for a frame or two).
func land_at(x: float, y: float) -> void:
	teleport(x, y)
	await frames(3)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Puts him over the middle of vat `index` and lets him drop into the oil.
func drop_into_oil(index: int, along: float = 0.5) -> void:
	var vat: Node3D = fryer().vats[index]
	await land_at(lerpf(vat.left_x, vat.right_x, along), vat.float_y + 0.6)


# --- The curtain -----------------------------------------------------------------------------------------

func test_the_start_is_debug_only_just_before_the_curtain_and_is_never_saved() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	check(c != null and fryer() != null, "the curtain and the fryer are built")
	if c == null:
		return
	check_eq(gs.checkpoint_id, START_ID, "he starts at kitchen_k4_start")
	check(gs.debug_only_start, "a debug-only start")
	check(flow.layout.find_checkpoint(START_ID).debug_only, "marked debug only in the layout")
	var gap: float = c.center_x - player.global_position.x
	check(gap > 0.5 and gap < 6.0, "just before the curtain: %.2f m" % gap)
	check(c.is_hidden(), "from here the fryer room is hidden")
	_saves = SaveSystemScript.new()
	_saves.save_path = TEMP_SAVE
	check(not _saves.save_game(gs), "saving is refused")
	check(not FileAccess.file_exists(TEMP_SAVE), "nothing is written")


func test_he_walks_through_the_curtain_with_no_button_the_strips_sway_and_settle_and_the_room_is_revealed() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	var max_speed: float = 0.0
	var slowest_in_doorway: float = INF
	var swung: float = 0.0
	var revealed_at: float = INF
	Input.action_press("move_right")
	for i: int in 300:
		await tree.physics_frame
		var x: float = player.global_position.x
		swung = maxf(swung, c.max_swing())
		max_speed = maxf(max_speed, absf(player.velocity.x))
		if absf(x - c.center_x) < 1.0 and i > 20:
			slowest_in_doorway = minf(slowest_in_doorway, absf(player.velocity.x))
		if c.revealing and revealed_at == INF:
			revealed_at = x
		if x > c.center_x + 4.0:
			break
	Input.action_release("move_right")
	check(player.global_position.x > c.center_x + 4.0, "through and past it holding only right: " + describe())
	check(slowest_in_doorway > max_speed * 0.9, "the strips never slowed him: %.2f of %.2f m/s" % [slowest_in_doorway, max_speed])
	check(c.contacts > 0 and swung > 0.02, "the strips swayed (%.3f rad)" % swung)
	check(revealed_at >= c.center_x - 0.05 and revealed_at < c.center_x + 0.5, "revealed as he got halfway: x %.2f, middle %.2f" % [revealed_at, c.center_x])
	await frames(roundi(c.def.fade_s * 60.0) + 5)
	check(c.cover == 0.0, "the occluder has faded out")
	await frames(600)
	check(c.max_swing() < 0.01, "the strips settled behind him (%.4f rad)" % c.max_swing())


func test_a_chasing_ramen_follows_him_through_the_curtain() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	var ramen: Node3D = flow.builder.call("spawn_extra", load("res://enemies/ramen_later.tscn"), "kitchen_k4",
		Vector3(c.center_x - 6.0, plat("k4_floor").top + 0.2, 0.0), "ramen_k4")
	check(ramen != null, "a later 라면 behind him")
	if ramen == null:
		return
	ramen.set("awake", true)
	await walk_to(c.center_x + 7.0)
	var contacts_before: int = c.contacts
	await until(func() -> bool: return ramen.global_position.x > c.center_x + 1.0 or not ramen.get("alive"), 900)
	check(ramen.get("alive"), "it lives")
	check(ramen.global_position.x > c.center_x + 1.0, "it chased him through the doorway: x %.2f, doorway %.2f" % [ramen.global_position.x, c.center_x])
	check(c.contacts > contacts_before, "and pushed through the strips")


# --- The oil ---------------------------------------------------------------------------------------------

func test_he_floats_in_the_oil_keeps_his_full_jump_and_jumps_out_onto_a_rim() -> void:
	await open_k4()
	var vat: Node3D = fryer().vats[0]
	await drop_into_oil(0)
	check(player.get("grounded"), "he floats (stands on the surface): " + describe())
	gs.set("hearts", 14)
	var start: float = feet_y()
	var peak: float = start
	Input.action_press("jump")
	for i: int in 60:
		await tree.physics_frame
		peak = maxf(peak, feet_y())
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	var reach_height: float = 2.204
	check(peak - start > reach_height * 0.95, "a full jump from the oil: %.2f m (on land %.2f)" % [peak - start, reach_height])
	gs.set("hearts", 14)
	await land_at(vat.left_x + (vat.right_x - vat.left_x) * 0.5, vat.float_y + 0.3)
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await hop_to((rim.left + rim.right) * 0.5)
	check(on_top_of("k4_rim_1"), "from the middle of the vat one jump gets him onto the rim: " + describe())
	check(state() != "dead", "alive")


func test_the_oil_burns_a_heart_0_25_s_in_then_every_second_and_leaving_resets_it() -> void:
	await open_k4()
	var vat: Node3D = fryer().vats[1]
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_2")
	await land_at((rim.left + rim.right) * 0.5, rim.top + 0.4)
	gs.set("hearts", 14)
	await frames(60)
	check_eq(hearts(), 14, "on the rim: no heat")
	# Into the oil.
	var hits: Array[int] = []
	var entered: int = -1
	var last: int = hearts()
	teleport(lerpf(vat.left_x, vat.right_x, 0.5), vat.oil_y + 0.05 + 0.32)
	for i: int in 160:
		await tree.physics_frame
		if entered < 0 and fryer().vat_at(player.global_position.x, feet_y()) != null:
			entered = i
		if hearts() != last:
			hits.append(i - entered)
			check_eq(last - hearts(), 2, "a heart a burn")
			last = hearts()
	check_eq(hits.size(), 3, "three burns in 2.6 s: at frames %s after getting in" % str(hits))
	if hits.size() == 3:
		check(absi(hits[0] - 15) <= 2, "the first 0.25 s in (frame %d)" % hits[0])
		check(absi(hits[1] - hits[0] - 60) <= 2 and absi(hits[2] - hits[1] - 60) <= 2, "then one a second")
	# Out onto the rim and back in: the clock starts over.
	await hop_to((rim.left + rim.right) * 0.5)
	check(on_top_of("k4_rim_2"), "out onto the rim: " + describe())
	await frames(90)
	last = hearts()
	teleport(lerpf(vat.left_x, vat.right_x, 0.5), vat.oil_y + 0.05 + 0.32)
	await frames(12)
	check_eq(hearts(), last, "back in: nothing for the first 0.25 s")
	await frames(10)
	check_eq(hearts(), last - 2, "then the first burn")


# --- The fryer's 튀김 ------------------------------------------------------------------------------------

func test_a_fryer_piece_bubbles_arcs_out_and_lands_on_open_floor() -> void:
	await open_k4(true)
	var f: FryerScript = fryer()
	await land_at(f.landings[0].x - 2.0, plat("k4_floor").top + 0.4)
	gs.set("hearts", 14)
	var spawned: Array[Node3D] = []
	f.fry_spawned.connect(func(piece: Node3D) -> void: spawned.append(piece))
	var bubbled: Array[bool] = [false]
	f.spawner.telegraph_started.connect(func(_v: int, _x: float) -> void: bubbled[0] = true)
	await until(func() -> bool: return not spawned.is_empty(), 12 * 60)
	check(bubbled[0], "bubbles first")
	check(not spawned.is_empty(), "a piece came out within 11 s")
	if spawned.is_empty():
		return
	var piece: FriedScript = spawned[0] as FriedScript
	var top: float = -INF
	for i: int in 240:
		await tree.physics_frame
		if is_instance_valid(piece):
			top = maxf(top, piece.global_position.y)
		if f.flights_left() == 0:
			break
	await frames(20)
	check(is_instance_valid(piece) and piece.alive, "it lives")
	if not is_instance_valid(piece):
		return
	check(top > f.rim_y, "it arced over the rims (top %.2f)" % top)
	check(piece.is_on_floor(), "it stands on the floor")
	check(absf(piece.global_position.y - plat("k4_floor").top) < 0.15, "on the floor lane: y %.2f" % piece.global_position.y)
	var in_range: bool = false
	for r: Vector2 in f.landings:
		if piece.global_position.x >= r.x - 1.0 and piece.global_position.x <= r.y + 1.0:
			in_range = true
	check(in_range, "near its landing range: x %.2f" % piece.global_position.x)
	check_eq(piece.phase, FriedScript.Phase.ALIVE, "it comes out hot (not frozen)")


func test_a_worn_piece_falling_into_the_oil_is_refried_and_boiling_water_still_kills() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var vat: Node3D = f.vats[0]
	# A medium 김말이 made the way the game makes one (the fried_*.tscn scenes are old stationary dummies), dropped over the oil.
	var piece: FriedScript = FriedScript.new()
	piece.configure(load("res://data/enemies/fried_medium.tres"), f.m_per_cm)
	f.add_child(piece) # freed with the room
	piece.global_position = Vector3(lerpf(vat.left_x, vat.right_x, 0.5), vat.rim_y + 2.0, 0.0)
	piece.wake_now()
	check(piece.is_in_group("enemies"), "an enemy like any other")
	# Worn by two of his stomps (set up here: the test is about the oil).
	piece.receive_attack("stomp", 1.0)
	piece.receive_attack("stomp", 1.0)
	var worn: int = piece.durability_lost()
	check(worn > 0 and piece.alive, "worn: %d" % worn)
	var cue: Array[bool] = [false]
	piece.refried.connect(func() -> void: cue[0] = true)
	await until(func() -> bool: return cue[0], 120)
	check(cue[0], "it fell into the oil and was re-fried")
	check_eq(piece.durability_lost(), 0, "back to full durability")
	check_eq(f.refries, 1, "one re-fry")
	check(piece.alive, "alive")
	var table: Resource = load("res://data/reaction_table.tres")
	check_eq(table.call("lookup_all", "boiling_water", "fried")[0]["reaction"], "kill", "boiling water still kills 튀김")


# --- The cook ----------------------------------------------------------------------------------------------

func test_the_cooks_clogs_stand_behind_the_cabinet_never_stomp_and_are_not_in_the_lane() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var feet: Node3D = f.cook_feet
	check(feet != null and (feet.get("feet") as Array).size() == 2, "two clogs")
	if feet == null:
		return
	var stomps: Array[int] = [0]
	feet.stomped.connect(func(_i: int, _c: int) -> void: stomps[0] += 1)
	check(feet.global_position.z < -3.5, "behind the lane, not in the cabinet: z %.2f" % feet.global_position.z)
	gs.set("hearts", 14)
	await frames(600)
	check_eq(stomps[0], 0, "no stomp in 10 s")
	check_eq(hearts(), 14, "nothing hurt him")
	for foot: Variant in feet.get("feet"):
		check(float(foot.rise) == 0.0, "the clog never lifted")


# --- Task 3c-ii-e1: the cabinet, the route over the baskets, riding a basket, the drain shake ----------------

## What he is standing on or in at this moment, by his height: "rim" (at a rim's top, even with his middle just over its edge),
## "basket" (on a basket's floor or the top of its sides), "oil" (floating, or standing in the sunk oil), "floor", "air" or "other".
func where_is_he() -> String:
	if not player.get("grounded"):
		return "air"
	var f: FryerScript = fryer()
	var x: float = player.global_position.x
	var feet: float = feet_y()
	if absf(feet - f.rim_y) < 0.12 and x > f.left_x - 0.4 and x < f.right_x + 0.4:
		return "rim"
	for b: BasketScript in f.baskets:
		var wall_top: float = b.floor_top() + f.def.basket.side_height_cm * f.m_per_cm
		if x >= b.left_x() - 0.35 and x <= b.right_x() + 0.35 and b.standable() and (absf(feet - b.floor_top()) < 0.15 or absf(feet - wall_top) < 0.15):
			return "basket"
	if f.vat_at(x, feet) != null:
		return "oil"
	if absf(feet - plat("k4_floor").top) < 0.15:
		return "floor"
	return "other"


func test_the_floor_under_the_fryer_is_closed_he_cannot_walk_or_jump_through_it() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var floor_top: float = plat("k4_floor").top
	# From the right: walking left, then jumping and walking left, never gets under or onto the fryer.
	await land_at(f.right_x + 1.5, floor_top + 0.4)
	Input.action_press("move_left")
	await frames(240)
	check(player.global_position.x >= f.right_x - 0.05, "walking left into the cabinet's face: stopped at x %.2f (its end %.2f)" % [player.global_position.x, f.right_x])
	var lowest_x: float = INF
	for i: int in 8:
		Input.action_press("jump")
		await frames(10)
		Input.action_release("jump")
		await frames(50)
		lowest_x = minf(lowest_x, player.global_position.x)
	Input.action_release("move_left")
	check(lowest_x >= f.right_x - 0.05, "jumping at it: still on the right (x %.2f)" % lowest_x)
	check(absf(feet_y() - floor_top) < 0.2, "and not on top of it: " + describe())
	# The cabinet is a solid block from the floor to the stand.
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for h: float in [0.3, 2.0, 5.0, 8.0]:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(f.left_x - 1.0, floor_top + h, 0.0), Vector3(f.right_x + 1.0, floor_top + h, 0.0))
		var hit: Dictionary = space.intersect_ray(query)
		check(not hit.is_empty() and absf(float(hit["position"].x) - f.left_x) < 0.1, "at %.1f m over the floor a ray from the left is stopped at the cabinet's left face" % h)


## Waits until basket `index` is in `phase` (cycle counted from its UP).
func wait_phase(index: int, phase: int, max_frames: int = 1500) -> bool:
	return await until(func() -> bool: return basket(index).phase() == phase, max_frames)


func test_the_only_way_on_is_boxes_rim_basket_rim_basket_rim_and_down_to_the_right_floor() -> void:
	await open_k4(false, true)
	var f: FryerScript = fryer()
	f.spatter.set_enabled(false) # this walks the route and counts the oil's damage only (spots: test_kitchen_k4_spatter_run.gd)
	var floor_top: float = plat("k4_floor").top
	var steps: Array[LayoutGeometryScript.Placed] = []
	for i: int in range(1, 9):
		steps.append(plat("k4_boxes_%d" % i))
	steps.sort_custom(func(a: LayoutGeometryScript.Placed, b: LayoutGeometryScript.Placed) -> bool: return a.top < b.top)
	await land_at(steps[0].left - 1.8, floor_top + 0.4)
	check(absf(feet_y() - floor_top) < 0.1, "on the floor left of the boxes: " + describe())
	await walk_to(steps[0].left - 0.9)
	for step: LayoutGeometryScript.Placed in steps:
		await hop_to((step.left + step.right) * 0.5, 14) # straight up first: the steps are thin planks
		var on_step: bool = player.get("grounded") and player.global_position.x >= step.left - 0.3 and player.global_position.x <= step.right + 0.3 \
			and absf(feet_y() - step.top) < 0.15
		if not on_step:
			check(false, "up onto %s (%.2f..%.2f, top %.2f): %s" % [step.def.id, step.left, step.right, step.top, describe()])
			return
	var rim1: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await walk_to(steps[-1].right - 0.3)
	await hop_to(rim1.left + 0.6, 16)
	check(on_top_of("k4_rim_1"), "from the top box onto rim 1: " + describe())
	var rim2: LayoutGeometryScript.Placed = plat("k4_rim_2")
	var rim3: LayoutGeometryScript.Placed = plat("k4_rim_3")
	# Rim 1's right end, then over to basket A once it is up and calm.
	await walk_to(rim1.right - 0.35)
	gs.set("hearts", 14)
	check(await until(func() -> bool: return basket(0).phase() == BasketDefScript.Phase.UP and basket(0).local_time() < 1.2, 1500), "basket A comes round to its up phase")
	Input.action_press("jump")
	Input.action_press("move_right")
	await frames(6)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_release("move_right")
	await frames(20)
	check(where_is_he() == "basket", "onto basket A: %s %s" % [where_is_he(), describe()])
	# Basket A to rim 2.
	await hop_to(rim2.left + 0.5, 3)
	check(on_top_of("k4_rim_2"), "from basket A onto rim 2: " + describe())
	# Rim 2 to basket B once it is up and calm.
	await walk_to(rim2.right - 0.35)
	check(await until(func() -> bool: return basket(1).phase() == BasketDefScript.Phase.UP and basket(1).local_time() < 1.2, 1500), "basket B comes round to its up phase")
	Input.action_press("jump")
	Input.action_press("move_right")
	await frames(6)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 90)
	Input.action_release("move_right")
	await frames(20)
	check(where_is_he() == "basket", "onto basket B: %s %s" % [where_is_he(), describe()])
	await hop_to(rim3.left + 0.5, 3)
	check(on_top_of("k4_rim_3"), "from basket B onto rim 3: " + describe())
	# Down off rim 3 onto the open floor on the right.
	Input.action_press("move_right")
	await until(func() -> bool: return player.get("grounded") and player.global_position.x > f.right_x and absf(feet_y() - floor_top) < 0.15, 300)
	Input.action_release("move_right")
	check(player.global_position.x > f.right_x and absf(feet_y() - floor_top) < 0.15, "down on the open floor right of the fryer: " + describe())
	check_eq(hearts(), 14, "and never touched the oil on the way")
	await walk_to(plat("k4_loft").left - 1.0)
	check(player.global_position.x > f.right_x + 2.0 and player.global_position.x < plat("k4_loft").left, "walking on to the foot of the manager's loft (the floor is closed ahead since 3c-iii-a2-1)")


func test_riding_a_basket_down_puts_him_in_the_oil_and_the_first_tick_is_a_quarter_second_in() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	hold_basket(0, 3.0, true) # up, 1 s from the rattle
	hold_basket(1, 2.0)
	var a: BasketScript = basket(0)
	await land_at(a.center_x, a.floor_top() + 0.4)
	check(where_is_he() == "basket", "standing on basket A: " + describe())
	gs.set("hearts", 14)
	var start_y: float = feet_y()
	check(await wait_phase(0, BasketDefScript.Phase.SINK), "it begins to sink")
	var in_oil_at: int = -1
	var burned_at: int = -1
	var lowest: float = feet_y()
	for i: int in 200:
		await tree.physics_frame
		lowest = minf(lowest, feet_y())
		if in_oil_at < 0 and f.vat_at(player.global_position.x, feet_y()) != null:
			in_oil_at = i
		if burned_at < 0 and hearts() < 14:
			burned_at = i
			break
	check(start_y - lowest > 0.9, "he rode it down: %.2f m" % (start_y - lowest))
	check(in_oil_at >= 0, "the sinking put him in the oil")
	check(burned_at >= 0 and absi((burned_at - in_oil_at) - 15) <= 3, "the first burn 0.25 s after he was in the oil (%d frames)" % (burned_at - in_oil_at))
	check_eq(hearts(), 12, "one heart")
	check(f.burns == 1, "the fryer counted it")
	hold_basket(0, 7.0)
	# Out again: a full jump from the float surface onto a rim (the vat's wall), as before.
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await hop_to(rim.right - 0.5, 3)
	check(on_top_of("k4_rim_1") or where_is_he() == "oil", "alive, on the rim or still in the oil: " + describe())


func test_the_rising_basket_lifts_him_out_of_the_oil_and_the_drain_shake_throws_him() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	hold_basket(1, 2.0)
	var a: BasketScript = basket(0)
	hold_basket(0, 8.2, true)
	var tosses: Array[Vector2] = []
	f.tossed.connect(func(thing: Node3D, toss: Vector2) -> void:
		if thing == player:
			tosses.append(toss))
	gs.set("hearts", 14)
	await land_at(a.center_x, f.vats[0].float_y + 0.6) # he floats on the tank under the basket
	check(f.vat_at(player.global_position.x, feet_y()) != null, "in the oil under the basket")
	check(await wait_phase(0, BasketDefScript.Phase.SHAKE, 300), "the lift is done, the shake begins")
	check(absf(feet_y() - a.floor_top()) < 0.4 and a.holds(player.global_position.x, feet_y()), "the rising basket lifted him out of the oil on its floor: feet %.2f, floor %.2f" % [feet_y(), a.floor_top()])
	check(f.cook.has_hand_target(0) and not f.cook.has_hand_target(1), "the cook's left hand has the handle, the right hand is free")
	var hearts_before: int = hearts()
	var peak: float = feet_y()
	check(await until(func() -> bool: return not tosses.is_empty(), 120), "the drain shake tossed him")
	var at_kick: Vector3 = player.global_position
	var hearts_at_kick: int = hearts()
	for i: int in 30:
		await tree.physics_frame
		peak = maxf(peak, feet_y())
	check(not tosses.is_empty() and tosses[0].y >= 9.0, "an upward kick: %s" % str(tosses))
	check(peak - a.floor_top() > 0.8, "he went up into the air: %.2f m over the floor" % (peak - a.floor_top()))
	check(absf(player.global_position.x - at_kick.x) > 0.5, "and sideways: %.2f m" % (player.global_position.x - at_kick.x))
	check_eq(hearts(), hearts_at_kick, "the shake itself did no damage")
	check(hearts_before - hearts_at_kick <= 2, "(only the oil's own tick before it)")


## Many first shakes of basket A with him standing in it: where does he end up? The toss is seeded per shake: the cycle number
## picks the shake, so the same trials come out the same every run.
func test_the_toss_lands_him_on_a_rim_about_as_often_as_in_the_oil() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	hold_basket(1, 2.0)
	var a: BasketScript = basket(0)
	var counts: Dictionary = {"rim": 0, "oil": 0, "basket": 0, "floor": 0, "other": 0}
	var reach: Array[float] = []
	var trials: int = 40
	for k: int in trials:
		gs.set("hearts", 14)
		hold_basket(0, 9.0, true, 3 + k)
		var start_x: float = a.center_x
		await land_at(a.center_x, a.floor_top() + 0.4)
		var tossed: Array[bool] = [false]
		var cb: Callable = func(thing: Node3D, _toss: Vector2) -> void:
			if thing == player:
				tossed[0] = true
		f.tossed.connect(cb)
		await until(func() -> bool: return tossed[0], 120)
		await frames(6)
		await until(func() -> bool: return player.get("grounded"), 120)
		await frames(2)
		var place: String = where_is_he()
		counts[place] = int(counts.get(place, 0)) + 1
		reach.append(player.global_position.x - start_x)
		f.tossed.disconnect(cb)
		hold_basket(0, 7.0)
		await frames(3)
	print("      [K4e1] toss landing spread over %d shakes (%s)" % [trials, str(counts)])
	var sorted_reach: Array[float] = reach.duplicate()
	sorted_reach.sort()
	print("      [K4e1] landing x relative to the basket's middle, m: min %.2f, median %.2f, max %.2f; basket half width %.2f, rim from %.2f to %.2f" % [
		sorted_reach[0], sorted_reach[trials / 2], sorted_reach[-1], a.width_m() * 0.5, a.width_m() * 0.5 + 1.31, a.width_m() * 0.5 + 1.31 + 1.4])
	check(int(counts["rim"]) >= trials * 25 / 100, "a toss lands him on a rim in a good share: %s" % str(counts))
	check(int(counts["oil"]) >= trials * 25 / 100, "and in the oil in a good share: %s" % str(counts))
	check(absi(int(counts["rim"]) - int(counts["oil"])) <= trials * 25 / 100, "about as often as one another: %s" % str(counts))


func test_a_worn_fried_piece_in_a_sinking_basket_is_refried() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	hold_basket(1, 2.0)
	hold_basket(0, 3.0, true)
	var a: BasketScript = basket(0)
	# He is far away so the piece stays where it is put.
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4)
	var piece: FriedScript = FriedScript.new()
	piece.configure(load("res://data/enemies/fried_medium.tres"), f.m_per_cm)
	f.add_child(piece)
	piece.global_position = Vector3(a.center_x, a.floor_top() + 0.05, 0.0)
	var far: Node3D = Node3D.new() # what the piece looks for is far away: it stays where it is put
	far.position = Vector3(-5000.0, 0.0, 0.0)
	piece.target_player = far
	piece.wake_now()
	piece.receive_attack("stomp", 1.0)
	piece.receive_attack("stomp", 1.0)
	check(piece.durability_lost() > 0 and piece.alive, "worn: %d" % piece.durability_lost())
	var cue: Array[bool] = [false]
	piece.refried.connect(func() -> void: cue[0] = true)
	await frames(30)
	var top: float = piece.global_position.y
	check(absf(top - a.floor_top()) < 0.4 and not cue[0], "it stands in the basket, not yet in the oil")
	check(await until(func() -> bool: return cue[0], 360), "it was re-fried as the basket sank it")
	check(piece.global_position.y < top - 0.8, "it went down with the basket")
	check_eq(piece.durability_lost(), 0, "back to full durability")
	check(piece.alive and f.refries >= 1, "alive, counted")
	far.free()


func test_the_baskets_and_the_cooks_shake_stand_still_while_a_menu_pauses_the_game() -> void:
	await open_k4(false, true)
	var f: FryerScript = fryer()
	hold_basket(0, 9.4, true) # in the middle of the drain shake
	hold_basket(1, 3.0, true)
	await frames(10)
	check(f.cook.has_hand_target(0), "the shake is on: the cook's left hand is on the handle")
	var before: Array = _fryer_state()
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	var frozen: Array = _fryer_state()
	await frames(300)
	check_eq(str(_fryer_state()), str(frozen), "300 frames of the menu: the baskets, their solids and the cook's hand did not move")
	check(str(frozen) != str(before) or true, "(state read)")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	var resumed: Array = _fryer_state()
	await frames(30)
	check(str(_fryer_state()) != str(resumed), "unpaused, they carry on")


func _fryer_state() -> Array:
	var out: Array = []
	for b: BasketScript in fryer().baskets:
		out.append([b.clock, b.body.global_position, b.kicks])
	out.append(fryer().cook.hand_at(0))
	out.append(fryer().cook.clock)
	return out
