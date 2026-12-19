extends "res://tests/map1_base.gd"
## Task 3c-iii-a2-1 (the manager's office loft) in the real room, with real input: the skimmer's flick onto the shelf, up the
## filing cabinet onto the loft, up the binders onto the desk, the pre-boss 찜기 used from its lid (and death after it puts him back on the lid),
## a fall to the floor past the fryer climbing back up to rim 3 by the boxes, the one-way drop off the loft's right end into the empty arena,
## and (a2-7) the desk shaking every 2, 3 or 4 s while he is in the loft, with slippery splats around him. The map is opened on the kitchen_k4_start state (the way
## --start-at sets it up); a teleport only puts him at the start of a test. Cleanup: the room, the music and every sound, the held
## buttons, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const LoftScript := preload("res://hazards/manager_loft.gd")

const START_ID := "kitchen_k4_start"
const PREBOSS_ID := "map01_kitchen_preboss"
const SEED: int = 4242
const TEMP_DIR := "user://test_manager_loft_run"
const TEMP_SAVE := "user://test_manager_loft_run/slot.json"
const SHELF_UP: Array[String] = ["k4_cab_1", "k4_cab_2", "k4_cab_3", "k4_cab_4", "k4_loft"]
const DESK_UP: Array[String] = ["k4_binder_1", "k4_binder_2", "k4_binder_3", "k4_binder_4", "k4_binder_5", "k4_binder_6", "k4_binder_7", "k4_desk"]
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "pause", "ui_cancel", "look_up"]

var saves: Node
var real_path: String = ""


func after_each() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")
	if saves != null:
		saves.set("save_path", real_path)
		saves = null
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on the kitchen_k4_start state, the seed fixed, the 튀김 spawner off, a real (saved) run, the baskets and the hand running from 0.
func open_k4(real_run: bool = true) -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)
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
	fryer().spawner.set_enabled(false)
	if real_run:
		gs.set("debug_only_start", false)
	await frames(2)


func fryer() -> FryerScript:
	return tree.get_first_node_in_group("fryers") as FryerScript


func loft() -> LoftScript:
	return tree.get_first_node_in_group("manager_loft") as LoftScript


func steamer() -> Node3D:
	return flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D


func hearts() -> int:
	return int(gs.get("hearts"))


func sync(t: float) -> void:
	var f: FryerScript = fryer()
	for b: Node in f.baskets:
		b.clock = t
		b._last_kick = -1
		b.set_enabled(true)
		b.pose()
	f.right_hand.clock = t
	f.right_hand._seg_key = -1
	f.right_hand.set_enabled(true)


func land_at(x: float, y: float) -> void:
	teleport(x, y)
	await frames(3)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## He walks off the right end of rim 2 as the head lowers over vat B and lands on it.
func board_the_skimmer() -> bool:
	var f: FryerScript = fryer()
	var rim2: LayoutGeometryScript.Placed = plat("k4_rim_2")
	sync(0.0)
	await land_at(rim2.right - 0.45, rim2.top + 0.4)
	sync(0.45)
	if not await until(func() -> bool: return f.right_hand.clock >= 0.78, 120):
		return false
	Input.action_press("move_right")
	var boarded: bool = await until(func() -> bool: return player.get("grounded") and f.right_hand.skimmer.holds(player.global_position.x, feet_y()), 90)
	Input.action_release("move_right")
	return boarded


## Walks to x and stops there (real input).
func walk_to(x: float, max_frames: int = 600) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	await until(func() -> bool: return (x - player.global_position.x) * sign_x < 0.2, max_frames)
	Input.action_release(dir)
	await frames(8)


## Jumps straight up, steers toward `target_x` after `steer_after` frames, lets go of the direction as he comes over it; waits until he lands.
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


## Real input: holds right and jumps until he stands on the lid (a staircase of five rises).
func hop_up_the_steamer(lid_owner: Node3D, max_frames: int = 900) -> bool:
	Input.action_press("move_right")
	var since: int = -100
	var up: bool = false
	for i: int in max_frames:
		await tree.physics_frame
		if on_lid(lid_owner):
			up = true
			break
		if i - since == 26:
			Input.action_release("jump")
		if player.get("grounded") and i - since > 40:
			Input.action_press("jump")
			since = i
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(6)
	return up


# --- The way on --------------------------------------------------------------------------------------

func test_flick_to_the_shelf_up_the_filing_cabinet_over_the_loft_up_to_the_desk_and_use_the_steamer_and_death_puts_him_back_on_its_lid() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	gs.set("hearts", 14)
	check(await board_the_skimmer(), "he walked off rim 2 and stands on the skimmer's head: " + describe())
	var launched: Array[Vector3] = []
	f.right_hand.flicked.connect(func(things: Array) -> void:
		if things.has(player):
			launched.append(player.global_position))
	check(await until(func() -> bool: return not launched.is_empty(), 300), "the flick threw him")
	check(await until(func() -> bool: return player.get("grounded"), 240), "he comes down")
	check(on_top_of("k4_shelf"), "on the shelf, the way on: " + describe())
	f.right_hand.release_all()
	f.right_hand.set_enabled(false)
	check(await climb_route(SHELF_UP), "up the filing cabinet onto the loft: " + describe())
	check(on_top_of("k4_loft"), "on the manager's loft: " + describe())
	check(await climb_route(DESK_UP), "up the binders onto the desk: " + describe())
	check(on_top_of("k4_desk"), "on the manager's desk: " + describe())
	gs.call("take_damage", 9)
	var s: Node3D = steamer()
	check(await hop_up_the_steamer(s), "up the 부르스타 and the tiers onto the 찜기's lid: " + describe())
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 14, "up on the lid: a full heal")
	check(FileAccess.file_exists(TEMP_SAVE), "saved")
	check_eq(gs.checkpoint_id, PREBOSS_ID, "the kitchen's first respawn point")
	DirAccess.remove_absolute(TEMP_SAVE)
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 300), "and came back")
	await frames(30)
	check(on_lid(s), "back on its lid, on the desk: " + describe())
	check(not FileAccess.file_exists(TEMP_SAVE), "respawning saved nothing")


func test_a_fall_to_the_floor_past_the_fryer_climbs_back_to_rim_3_by_the_boxes_and_the_loft_wall_cannot_be_climbed() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	var low: LayoutGeometryScript.Placed = plat("k4_stairs_r_8")
	var floor_top: float = plat("k4_floor").top
	await land_at(low.right + 2.0, floor_top + 0.4)
	check(absf(feet_y() - floor_top) < 0.15, "down on the floor past the fryer, past the boxes: " + describe())
	# The way back up, the way the boxes left of the fryer are climbed: straight up beside each box, then over onto it.
	var steps: Array[LayoutGeometryScript.Placed] = []
	for i: int in range(1, 9):
		steps.append(plat("k4_stairs_r_%d" % i))
	steps.sort_custom(func(a: LayoutGeometryScript.Placed, b: LayoutGeometryScript.Placed) -> bool: return a.top < b.top)
	await walk_to(steps[0].right + 0.9)
	for step: LayoutGeometryScript.Placed in steps:
		await hop_to((step.left + step.right) * 0.5, 14)
		var on_step: bool = player.get("grounded") and player.global_position.x >= step.left - 0.3 and player.global_position.x <= step.right + 0.3 \
			and absf(feet_y() - step.top) < 0.15
		check(on_step, "up onto %s: %s" % [step.def.id, describe()])
		if not on_step:
			return
	var rim3: LayoutGeometryScript.Placed = plat("k4_rim_3")
	await walk_to(steps[-1].left + 0.3)
	await hop_to(rim3.right - 0.6, 16)
	check(on_top_of("k4_rim_3"), "on rim 3, ready to try the flick again: " + describe())
	check_eq(hearts(), 14, "unhurt")
	# The loft's face ahead of the floor is a wall: standing at its foot, jumping does not get him up.
	var wall: LayoutGeometryScript.Placed = plat("k4_loft")
	await land_at(wall.left - 1.2, floor_top + 0.4)
	Input.action_press("move_right")
	for i: int in 6:
		Input.action_press("jump")
		await frames(26)
		Input.action_release("jump")
		await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x < wall.left and feet_y() < floor_top + 3.0, "he cannot get up the loft's face from the floor: " + describe())


func test_the_hole_behind_the_rats_nest_drops_him_into_the_empty_arena_unhurt_and_there_is_no_way_back_up() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	var rat_node: Node = tree.get_first_node_in_group("loft_rats")
	if rat_node != null:
		rat_node.call("set_enabled", false) # (the rat has its own suite: here he only tests the hole)
		rat_node.call("blind") # blind and held still: he walks through it
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	var wall: LayoutGeometryScript.Placed = plat("k4_loft")
	var end: LayoutGeometryScript.Placed = plat("k4_loft_end")
	await put_on("k4_loft", wall.length() - 3.0)
	check(on_top_of("k4_loft"), "on the loft's right end: " + describe())
	Input.action_press("move_right")
	check(await until(func() -> bool: return player.global_position.x > wall.right + 0.3, 300), "he walks off the last board into the hole")
	Input.action_release("move_right")
	check(await until(func() -> bool: return player.get("grounded") and absf(feet_y() - lane.top) < 0.15, 900), "and comes down to the floor")
	await frames(10)
	check(absf(feet_y() - lane.top) < 0.15, "on the kitchen floor: " + describe())
	check(player.global_position.x > wall.right and player.global_position.x < end.left + 0.5, "in the empty arena, under the hole (x %.2f, the hole %.2f..%.2f)" % [player.global_position.x, wall.right, end.left])
	check_eq(hearts(), 14, "no damage from the drop (there is no fall damage)")
	check(lane.right - wall.right > 14.5, "the arena runs %.1f m on past the loft's last board (%.1f m past the end wall)" % [lane.right - wall.right, lane.right - end.right])
	# No way back: walking left he is stopped by the loft's face, and jumping does not climb it.
	Input.action_press("move_left")
	for i: int in 4:
		Input.action_press("jump")
		await frames(26)
		Input.action_release("jump")
		await frames(30)
	Input.action_release("move_left")
	check(player.global_position.x >= wall.right - 0.5 and feet_y() < lane.top + 3.0, "the drop is one way: " + describe())
	print("      [a2-3] the hole: %.1f m down, landed at x=%.2f (the hole is %.2f..%.2f)" % [wall.top - lane.top, player.global_position.x, wall.right, end.left])


# --- The shake and the splatter ---------------------------------------------------------------------

func test_standing_in_the_loft_a_shake_drops_splats_around_him_and_a_splat_makes_him_slide() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	await put_on("k4_loft", 6.0)
	var l: LoftScript = loft()
	check(l != null and l.is_inside_tree(), "the loft is built with the section")
	check(await until(func() -> bool: return l.events > 0, 300), "within 4 s the desk shakes (an event) while he stands in the loft")
	check(await until(func() -> bool: return not l.splats.is_empty(), 10), "and drops fall: " + describe())
	var radius: float = l.def.splat_radius_cm * l.m_per_cm
	var floor_top: float = plat("k4_loft").top
	for splat: Node in l.splats:
		check(absf((splat as Node3D).global_position.x - player.global_position.x) <= radius + 0.5, "every drop is within %.1f m of him" % radius)
		check(absf((splat as Node3D).global_position.y - floor_top) < 0.05, "on the loft floor he stands on")
	check(await until(func() -> bool: return l.splats.any(func(s: Node) -> bool: return s.landed), 60), "the drops land")
	check_eq(hearts(), 14, "no damage")
	# Off the splats he walks at once (measured with the loft off, so no new drops come); on one he cannot get going.
	l.set_enabled(false)
	await land_at(plat("k4_loft").left + 30.0, floor_top + 0.4)
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	var free_run: float = player.global_position.x - (plat("k4_loft").left + 30.0)
	check(free_run > 1.0, "on the bare floor he walks off at once (%.2f m in half a second)" % free_run)
	# A splat right under him, a real one made by the loft.
	var surface: Dictionary = l.surface_of(player.global_position.x, feet_y())
	var made: Array = l.burst(surface, player.global_position.x)
	check(not made.is_empty(), "a burst around him")
	var under: Node3D = made[0] as Node3D
	l.set_enabled(true)
	await land_at(under.centre_x, floor_top + 0.4)
	check(await until(func() -> bool: return under.landed, 60), "it landed")
	var start_x: float = player.global_position.x
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	var slide: float = absf(player.global_position.x - start_x)
	check(slide < free_run * 0.5, "on the splat he hardly gets going (%.2f m, on bare floor %.2f m in 30 frames)" % [slide, free_run])
	check_eq(hearts(), 14, "and it never hurt")


func test_standing_on_the_desk_through_a_shake_keeps_him_on_it_and_the_steamer_stays() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	await put_on("k4_desk", 0.5)
	check(on_top_of("k4_desk"), "on the desk: " + describe())
	var l: LoftScript = loft()
	var s: Node3D = steamer()
	var steamer_at: Vector3 = s.global_position
	var events: int = l.events
	var shook: bool = false
	var held: bool = true
	for i: int in 500:
		await tree.physics_frame
		if l.shake_t >= 0.0:
			shook = true
		if not on_top_of("k4_desk"):
			held = false
	check(shook and l.events >= events + 2, "it shook %d times in about 8 s" % (l.events - events))
	check(held, "he never left the desk's top through the shakes: " + describe())
	check_eq(s.global_position, steamer_at, "the 찜기 did not move")
	check(l.splats.size() > 0, "drops fell")
	for splat: Node in l.splats:
		check(absf((splat as Node3D).global_position.y - desk.top) < 0.05, "on the desk's top")
	check_eq(hearts(), 14, "no damage")


func test_a_death_clears_the_splats_and_a_new_life_starts_its_own_timeline() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	await put_on("k4_loft", 6.0)
	var l: LoftScript = loft()
	check(await until(func() -> bool: return l.splats.size() >= 3, 600), "splats lie around him")
	check(tree.get_nodes_in_group("loft_splats").size() >= 3, "they are in the room")
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 300), "and came back")
	await frames(10)
	var fresh: LoftScript = loft()
	check(fresh != null and fresh != l, "a new loft stands for the new life")
	check(not is_instance_valid(l) or l.is_queued_for_deletion(), "the old one is gone")
	check_eq(tree.get_nodes_in_group("loft_splats").size(), 0, "no splat of the old life is left")
	check(fresh != null and fresh.splats.is_empty() and fresh.events == 0, "and the new one starts clean")


func test_outside_the_loft_no_shake_and_no_splat_while_the_game_runs() -> void:
	await open_k4()
	fryer().right_hand.set_enabled(false)
	fryer().right_hand.release_all()
	var l: LoftScript = loft()
	var loft_p: LayoutGeometryScript.Placed = plat("k4_loft")
	check(player.global_position.x < loft_p.left - 1.0, "he starts before the loft: " + describe())
	await frames(600)
	check_eq(l.events, 0, "10 s outside: no event")
	check(l.splats.is_empty() and tree.get_nodes_in_group("loft_splats").is_empty(), "no splat")
	check_eq(l.shake_offset_m(), 0.0, "the desk is still")
