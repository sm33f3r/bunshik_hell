extends "res://tests/map1_base.gd"
## Task 3c-iii-a2-6 in the real room, with real input and the real physics: he lands on a glue board and wiggles free (and the rat comes), the rat is
## held by the board on the shelf, he waits out a chase under the paper cup, is flipped out of it when the rat is close, crawls under the floorboards to
## the lip and drops into the hole while the rat faces away, is grabbed when it turns, and is grabbed rolling into the guarded hole.
## The map is opened on the kitchen_k4_start state; a teleport only puts him at the start of a test. Cleanup: the room, the music, the buttons, the save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const RatScript := preload("res://enemies/loft_rat.gd")
const GlueScript := preload("res://hazards/glue_trap.gd")
const CupScript := preload("res://hazards/hiding_cup.gd")
const CrawlScript := preload("res://hazards/crawl_passage.gd")

const START_ID := "kitchen_k4_start"
const SEED: int = 4242
const TEMP_DIR := "user://test_loft_hide_run"
const TEMP_SAVE := "user://test_loft_hide_run/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "pause", "ui_cancel", "look_up", "look_down", "roll"]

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


func open_k4() -> void:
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
	for node: Node in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node.get("alive") and not node.is_in_group("loft_rats"):
			node.call("debug_defeat")
	var f: FryerScript = tree.get_first_node_in_group("fryers") as FryerScript
	f.spawner.set_enabled(false)
	f.right_hand.release_all()
	f.right_hand.set_enabled(false)
	gs.set("debug_only_start", false)
	gs.set("hearts", 14)
	await frames(2)


func rat() -> RatScript:
	return tree.get_first_node_in_group("loft_rats") as RatScript


func cup() -> CupScript:
	return tree.get_first_node_in_group("hiding_cups") as CupScript


func crawl() -> CrawlScript:
	return tree.get_first_node_in_group("crawl_passages") as CrawlScript


func board_on(platform_id: String) -> GlueScript:
	var p: LayoutGeometryScript.Placed = plat(platform_id)
	for node: Node in tree.get_nodes_in_group("glue_traps"):
		if absf((node as Node3D).global_position.y - p.top) < 0.2:
			return node as GlueScript
	return null


func hearts() -> int:
	return int(gs.get("hearts"))


func loft_top() -> float:
	return plat("k4_loft").top


func m() -> float:
	return float(flow.builder.get("m_per_cm"))


func stand_on_loft(x: float) -> void:
	await settle(x, loft_top())


## He is put just over a floor and lands on it (right after a teleport `grounded` is still the old value).
func settle(x: float, floor_y: float) -> void:
	teleport(x, floor_y + 0.6)
	await frames(4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


func wiggle(times: int) -> void:
	for i: int in times:
		var dir: String = "move_left" if i % 2 == 0 else "move_right"
		Input.action_press(dir)
		await frames(2)
		Input.action_release(dir)
		await frames(2)


## Beside the cup, `dir` -1 on its left, +1 on its right: the spot W works from.
func beside_x(c: CupScript, dir: float) -> float:
	return c.global_position.x + dir * (c.rim_width() * 0.5 + c.def.body_half_width_m + 0.1)


func hold_rat(x: float, y: float) -> RatScript:
	var r: RatScript = rat()
	r.set_enabled(false)
	r.position = Vector3(x, y, 0.0)
	r.velocity = Vector3.ZERO
	return r


func test_he_lands_on_the_glue_on_the_box_the_rat_comes_and_he_wiggles_free() -> void:
	await open_k4()
	var r: RatScript = rat()
	var board: GlueScript = board_on("k4_loft_box_1")
	check(board != null and board.armed, "a board on the loft box")
	teleport(board.global_position.x, board.global_position.y + 2.0)
	check(await until(func() -> bool: return board.pins(player), 90), "he landed on it and is stuck: " + describe())
	var at: float = player.global_position.x
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	Input.action_press("jump")
	await frames(10)
	Input.action_release("jump")
	check(absf(player.global_position.x - at) < 0.05 and player.get("stuck") != null, "he cannot walk or jump off")
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHASE, 30), "the rat knows: mode %d" % r.mode)
	r.set_enabled(false)
	await wiggle(int(board.def.stick.wiggle_required))
	await frames(2)
	check(player.get("stuck") == null, "a long wiggle frees him")
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x > at + 1.0 and not board.armed, "he walks off; the board is spent")
	check_eq(hearts(), 14, "unhurt")


func test_the_rat_is_stuck_on_the_shelf_board_for_five_seconds() -> void:
	await open_k4()
	var board: GlueScript = board_on("k4_loft_shelf")
	check(board != null, "a board on the low shelf")
	await stand_on_loft(plat("k4_loft").left + 2.0)
	var r: RatScript = hold_rat(board.global_position.x, plat("k4_loft_shelf").top) # (it would hop down off the shelf to go home: it is set down on the board still)
	check(await until(func() -> bool: return r.is_glued(), 30), "it landed on the board and is held")
	r.set_enabled(true)
	var at: Vector3 = r.position
	await frames(60 * 4)
	check(r.is_glued() and r.position.distance_to(at) < 0.1, "four seconds on, still there")
	await frames(75)
	check(not r.is_glued() and board.has_fur(), "it tore free and left fur")


func test_under_the_cup_he_waits_out_a_chase() -> void:
	await open_k4()
	var c: CupScript = cup()
	check(c != null, "the cup is on the loft floor")
	var r: RatScript = hold_rat(c.global_position.x - 8.0, loft_top()) # (on the open floor under the desk: the boxes are on the cup's other side)
	await stand_on_loft(beside_x(c, -1.0))
	var entry_x: float = player.global_position.x
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHASE, 60), "it chases him")
	r.set_enabled(false)
	r.position.x = c.global_position.x - 9.0
	r.set_enabled(true)
	await tap("look_up")
	await frames(2)
	check(c.is_hiding() and player.get("held_by") == c, "W beside it ducks him under it")
	check_eq(r.mode, RatScript.Mode.SNIFF, "it sniffs about")
	check(await until(func() -> bool: return r.mode == RatScript.Mode.HOME, 60 * 7), "and gives up: mode %d" % r.mode)
	check_eq(hearts(), 14, "untouched")
	await until(func() -> bool: return r.is_home(), 60 * 8)
	await tap("look_up")
	await frames(10)
	check(not c.is_hiding() and player.get("held_by") == null and player.get("grounded"), "W again: out")
	check(player.global_position.x < c.global_position.x - c.rim_width() * 0.5 and absf(player.global_position.x - entry_x) < 0.5, "beside the cup on the side he went in from (x %.2f, in at %.2f)" % [player.global_position.x, entry_x])


func test_a_close_rat_flips_the_cup() -> void:
	await open_k4()
	var c: CupScript = cup()
	var r: RatScript = hold_rat(c.global_position.x - 30.0, loft_top())
	await stand_on_loft(beside_x(c, -1.0))
	r.position.x = c.global_position.x - 3.8 # (1.9 m from the cup's rim, left of him, on the open floor)
	r.facing = 1.0
	r.set_enabled(true)
	Input.action_press("look_up")
	await frames(3)
	Input.action_release("look_up")
	check(r.mode == RatScript.Mode.FLIP and c.is_hiding(), "it saw him duck in: mode %d" % r.mode)
	check(await until(func() -> bool: return c.flipped, 45), "it flips the cup")
	check(player.get("held_by") != c, "he is exposed")


## He goes in at the cabinet step with W, walks the whole space with the stick and comes out on the lip.
func crawl_to_the_lip() -> bool:
	var p: CrawlScript = crawl()
	await settle(p.mouth_x - 0.5, p.floor_y)
	await tap("look_up")
	await frames(6)
	if p.where(player) != "left":
		return false
	Input.action_press("move_right")
	var there: bool = await until(func() -> bool: return p.where(player) == "right", 60 * 20)
	Input.action_release("move_right")
	await frames(8)
	if not there:
		return false
	await tap("look_up")
	await frames(3)
	return true


func test_he_crawls_through_and_drops_into_the_hole_while_it_faces_away() -> void:
	await open_k4()
	gs.set("manager_throw_played", true) # (3c-iii-b2a: the manager's hand catches him in the hole; it has its own suite, here only the hole: the throw counts as played)
	var r: RatScript = rat()
	var p: CrawlScript = crawl()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	r.set_enabled(false)
	check(await crawl_to_the_lip(), "he came out on the lip: " + describe())
	check(p.where(player) == "lip" and player.global_position.x > loft.right, "at the hole's far edge: " + describe())
	r.set_enabled(true)
	await frames(20)
	check(not r.looking_back and player.get("held_by") == null and r.mode == RatScript.Mode.HOME, "it faces the loft and has not noticed")
	await tap("look_down")
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	check(await until(func() -> bool: return player.get("grounded") and feet_y() < lane.top + 0.3, 60 * 5), "down the hole onto the arena floor: " + describe())
	check(r.grabs == 0 and hearts() == 14, "never touched")


func test_he_is_grabbed_on_the_lip_when_it_turns() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	check(await crawl_to_the_lip(), "out on the lip")
	r.set_enabled(true)
	var warned: bool = false
	for i: int in 60 * 9:
		await tree.physics_frame
		warned = warned or (r.head_turn > 0.0 and not r.looking_back)
		if player.get("held_by") == r:
			break
	check(warned and player.get("held_by") == r, "its head turned first, then it had him: " + describe())


func test_rolling_into_the_guarded_hole_is_grabbed_even_while_invulnerable() -> void:
	await open_k4()
	var skills: Dictionary = gs.get("skills")
	skills["roll"] = true
	var r: RatScript = rat()
	r.set_enabled(false)
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	await stand_on_loft(r.hole_center() - r.guard_radius() - 0.6)
	r.set_enabled(true)
	Input.action_press("move_right")
	await frames(2)
	player.set("_invuln_timer", 2.0)
	await tap("roll")
	check(await until(func() -> bool: return player.get("held_by") == r, 60), "rolling in he is grabbed: " + describe())
	Input.action_release("move_right")
	check(player.global_position.x < loft.right, "before the hole")
