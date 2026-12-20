extends "res://tests/map1_base.gd"
## Task 3c-iii-b1 (the 치즈라볶이 arena in gray box) in the real room, with real input: from kitchen_arena_start he walks and jumps up the three temporary steps
## onto the range, onto the pan rim and into the pan, over the pan and up the spice steps onto the shelf; he pushes the 고추장 tin off it (it falls on arena_burner and sets
## burner_blocked once, a second push cannot happen), he pushes the lid (it blocks nothing); a death in the arena puts him back at the arena point with the tin on its shelf,
## the flag cleared and the lid back; a save after he has entered the arena still holds the 찜기, and a load starts there; the hole from the loft drops him inside the arena
## and moves the session respawn. The map is opened on a --start-at state; a teleport only sets a test up (never mid-run). Cleanup: the room, the music and every sound,
## the held buttons, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")

const START_ID := "kitchen_arena_start"
const PREBOSS_START := "kitchen_preboss_start"
const PREBOSS_ID := "map01_kitchen_preboss"
const SEED: int = 4242
const TEMP_DIR := "user://test_arena_run"
const TEMP_SAVE := "user://test_arena_run/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "special", "look_up"]

var saves: Node
var real_path: String = ""
var landings: int = 0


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
	if gs != null:
		gs.call("reset") # the autoload outlives the test: no session respawn, flag or debug state is left behind


func use_temp_saves() -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on a --start-at state (debug-only, so nothing is saved unless `real_run`), the seed fixed.
func open_at(start_id: String, real_run: bool = false) -> void:
	use_temp_saves()
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, start_id)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()
	if real_run:
		gs.set("debug_only_start", false)


func open_arena() -> void:
	await open_at(START_ID)


func hearts() -> int:
	return int(gs.get("hearts"))


func heavy(id: String) -> HeavyObjectScript:
	return flow.builder.fixture_nodes[id] as HeavyObjectScript


func arena_floor_top() -> float:
	return plat("k4_floor").top


## Real input: holds right and jumps whenever the next platform of `ids` is higher than his feet and a short way ahead, until he stands on the last one.
## (climb_route of the base only jumps for a rise of 0.3 m; the spice steps are an 8.5 cm step on the pan's rims.)
func hop_route(ids: Array[String], max_frames: int = 1800, stop_over: float = 0.5) -> bool:
	Input.action_press("move_right")
	var target: LayoutGeometryScript.Placed = plat(ids[ids.size() - 1])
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
		elif aim != null and (x - aim.left) > stop_over:
			Input.action_release("move_right") # over the step he is hopping onto: stop pushing, so he lands on it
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
	return arrived and target != null


## Walks right (or left) until x is within `dx` of `to`, then lets go.
func walk_to(to: float, dx: float = 0.15, max_frames: int = 900) -> bool:
	var ok: bool = false
	for i: int in max_frames:
		var d: float = to - player.global_position.x
		if absf(d) <= dx:
			ok = true
			break
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_press("move_right" if d > 0.0 else "move_left")
		await tree.physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	await frames(8)
	return ok


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 240), "and came back")
	await frames(30)


## Up the three temporary steps onto the range, over its pan, and up the spice steps onto the shelf. Returns whether he stands on the shelf.
func climb_to_shelf() -> bool:
	if not await hop_route(["arena_step_1", "arena_step_2", "arena_step_3", "arena_range"]):
		return false
	if not await hop_route(["arena_pan_rim_l"], 1800, 0.1):
		return false
	if not await hop_route(["arena_pan_floor", "arena_pan_rim_r"], 1800, 0.1):
		return false
	return await hop_route(["arena_spice_step_1", "arena_spice_step_2", "arena_spice_step_3", "arena_spice_shelf"])


# --- The way up ----------------------------------------------------------------------------------------------

func test_from_the_debug_start_he_walks_and_jumps_onto_the_range_the_pan_rim_and_the_spice_shelf() -> void:
	await open_arena()
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	check(on_top_of("k4_floor"), "he starts on the arena floor: " + describe())
	check(player.global_position.x > plat("k4_loft").right, "inside the arena (x %.2f, the loft ends %.2f)" % [player.global_position.x, plat("k4_loft").right])
	check(gs.get("debug_only_start"), "a debug-only start")
	check(await hop_route(["arena_step_1", "arena_step_2", "arena_step_3", "arena_range"]), "up the three temporary steps onto the range top: " + describe())
	check(absf(feet_y() - (lane.top + 40.0 * 0.1745)) < 0.1, "the range top is 40 cm x 17.45 = 6.98 m over the floor (feet %.2f m over)" % (feet_y() - lane.top))
	check(await hop_route(["arena_pan_rim_l"], 1800, 0.1), "onto the pan's near rim: " + describe())
	check(absf(feet_y() - plat("arena_pan_rim_l").top) < 0.15, "standing on the rim")
	Input.action_press("move_right")
	check(await until(func() -> bool: return on_top_of("arena_pan_floor"), 240), "walking on he drops into the pan and stands on its floor: " + describe())
	Input.action_release("move_right")
	check(await hop_route(["arena_pan_rim_r"], 1800, 0.1), "out onto the far rim: " + describe())
	check(await hop_route(["arena_spice_step_1", "arena_spice_step_2", "arena_spice_step_3", "arena_spice_shelf"]), "up the route of steps onto the spice shelf: " + describe())
	check(absf(feet_y() - plat("arena_spice_shelf").top) < 0.15, "on the shelf, 34 cm over the range top")
	check_eq(hearts(), 14, "no damage on the way")
	# He cannot walk out: the far wall and the cabinet stop him at the end of the floor.
	print("      [b1] the arena: the shelf is %.2f m over the floor, the range %.2f m; the floor runs %.1f m past the loft" % [
		plat("arena_spice_shelf").top - lane.top, plat("arena_range").top - lane.top, lane.right - plat("k4_loft").right])


func test_he_cannot_get_out_of_the_arena_he_cannot_jump_the_loft_block_or_the_cabinet() -> void:
	await open_arena()
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	Input.action_press("move_left")
	for i: int in 4:
		Input.action_press("jump")
		await frames(26)
		Input.action_release("jump")
		await frames(30)
	Input.action_release("move_left")
	check(player.global_position.x >= loft.right - 0.1 and feet_y() < lane.top + 3.0, "the loft's block stops him and a jump does not climb it: " + describe())
	# From the top of the range to the cabinet at the far end: no hop climbs it either.
	check(await hop_route(["arena_step_1", "arena_step_2", "arena_step_3", "arena_range"]), "onto the range top: " + describe())
	var cabinet: LayoutGeometryScript.Placed = plat("arena_range_cabinet")
	Input.action_press("move_right")
	for i: int in 3:
		Input.action_press("jump")
		await frames(26)
		Input.action_release("jump")
		await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x < cabinet.left + 0.1 and feet_y() < cabinet.top - 3.0, "the cabinet's side is taller than a jump: " + describe())
	check(player.global_position.x < lane.right, "he is still inside the arena")


# --- The tin and the lid -------------------------------------------------------------------------------------

func test_pushing_the_tin_off_the_shelf_drops_it_on_the_burner_sets_burner_blocked_once_and_a_second_push_cannot_happen() -> void:
	await open_arena()
	check(await climb_to_shelf(), "he is on the spice shelf: " + describe())
	var tin: HeavyObjectScript = heavy("arena_tin")
	var burner: LayoutGeometryScript.Placed = plat("arena_burner")
	var shelf: LayoutGeometryScript.Placed = plat("arena_spice_shelf")
	landings = 0
	tin.landed.connect(func(_pinned: Node3D) -> void: landings += 1)
	check(not gs.call("has_flag", "burner_blocked"), "no burner_blocked yet")
	check(absf(tin.global_position.y - shelf.top) < 0.05, "the tin stands on the shelf")
	check(tin.global_position.x > burner.left and tin.global_position.x < burner.right, "over the burner (tin x %.2f, burner %.2f..%.2f)" % [tin.global_position.x, burner.left, burner.right])
	check(await walk_to(tin.global_position.x - 1.0, 0.3), "he walks along the shelf to the tin: " + describe())
	check(tin.in_range_of(player.global_position), "in reach of it (the shelf is no more than 3 m under him)")
	await tap("special")
	check(await until(func() -> bool: return tin.phase == HeavyObjectScript.Phase.SPENT, 240), "the tin falls")
	check(absf(tin.global_position.y - burner.top) < 0.05, "it lies on arena_burner (y %.2f, burner top %.2f)" % [tin.global_position.y, burner.top])
	check(tin.global_position.x > burner.left and tin.global_position.x < burner.right, "within the burner")
	check(gs.call("has_flag", "burner_blocked"), "burner_blocked is set")
	check_eq(landings, 1, "one landing")
	check(tin.is_solid(), "the tin is a solid prop on the burner now")
	await tap("special")
	await frames(30)
	check_eq(landings, 1, "a second push cannot happen: still one landing")
	check(tin.used, "the tin is used up")
	check(gs.call("has_flag", "burner_blocked"), "and the flag stays set for this life")
	check_eq(hearts(), 14, "unhurt")


func test_pushing_the_lid_lands_it_where_it_lies_pins_nothing_and_blocks_no_burner() -> void:
	await open_arena()
	var lid: HeavyObjectScript = heavy("arena_lid")
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	check(absf(lid.global_position.y - lane.top) < 0.05, "the lid lies on the arena floor")
	var want: float = 30.0 * 0.1745
	check(absf(lid.size_m.x - want) < 0.05 and lid.size_m.x > 5.0, "30 cm across: %.2f m (real 30 cm x 17.45 = %.2f m)" % [lid.size_m.x, want])
	check(await walk_to(lid.global_position.x - 2.0, 0.3), "he walks up to it: " + describe())
	check(lid.in_range_of(player.global_position), "in reach")
	await tap("special")
	check(await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.SPENT, 120), "the lid is set off")
	await frames(10)
	check(absf(lid.global_position.y - lane.top) < 0.05, "it stays on the floor")
	check(lid.is_solid() or lid.holding != null, "it is a solid prop (or carries what it pinned)")
	check(not gs.call("has_flag", "burner_blocked"), "the lid is not a burner blocker")
	check(not heavy("arena_tin").used, "and the tin is untouched")


# --- Death, save and load ---------------------------------------------------------------------------------------

func test_a_death_in_the_arena_returns_him_to_the_arena_point_and_resets_the_tin_the_flag_and_the_lid() -> void:
	await open_arena()
	check(gs.get("session_respawn_id") == "arena_respawn", "standing in the arena moved the session respawn: '%s'" % gs.get("session_respawn_id"))
	var respawn_at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint("arena_respawn"))
	var lid: HeavyObjectScript = heavy("arena_lid")
	var lid_home: float = lid.global_position.x
	check(await walk_to(lid.global_position.x - 2.0, 0.3), "he walks to the lid")
	await tap("special")
	await frames(20)
	check(lid.phase == HeavyObjectScript.Phase.SPENT, "the lid is pushed")
	check(await climb_to_shelf(), "up on the spice shelf: " + describe())
	var tin: HeavyObjectScript = heavy("arena_tin")
	var tin_home: Vector3 = Vector3(tin.global_position.x, plat("arena_spice_shelf").top, 0.0)
	check(await walk_to(tin.global_position.x - 1.0, 0.3), "to the tin")
	await tap("special")
	check(await until(func() -> bool: return tin.phase == HeavyObjectScript.Phase.SPENT, 240), "the tin falls")
	check(gs.call("has_flag", "burner_blocked"), "burner_blocked is set")
	await die_and_come_back()
	check(absf(player.global_position.x - respawn_at.x) < 1.5, "he is back at the arena point (x %.2f, the point %.2f): %s" % [player.global_position.x, respawn_at.x, describe()])
	check(feet_y() < arena_floor_top() + 0.5, "on the arena floor, not on the 찜기's desk")
	check(not gs.call("has_flag", "burner_blocked"), "burner_blocked is cleared")
	var tin_now: HeavyObjectScript = heavy("arena_tin")
	check(tin_now.phase == HeavyObjectScript.Phase.READY and not tin_now.used and not tin_now.is_solid(), "the tin is ready again")
	check(absf(tin_now.global_position.x - tin_home.x) < 0.05 and absf(tin_now.global_position.y - tin_home.y) < 0.05, "back on the shelf (%.2f, %.2f)" % [tin_now.global_position.x, tin_now.global_position.y])
	var lid_now: HeavyObjectScript = heavy("arena_lid")
	check(lid_now.phase == HeavyObjectScript.Phase.READY and not lid_now.is_solid() and absf(lid_now.global_position.x - lid_home) < 0.05, "the lid is back in place")
	check(gs.get("session_respawn_id") == "arena_respawn", "and the arena point is still his respawn point")


func test_a_save_after_entering_the_arena_holds_the_steamer_and_a_load_starts_there_not_in_the_arena() -> void:
	# A real (saved) run whose last respawn point is the pre-boss 찜기 on the desk, standing in the arena.
	use_temp_saves()
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, PREBOSS_ID)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 600)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the respawn point is the pre-boss 찜기")
	check(not gs.get("debug_only_start"), "a real run: it saves")
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	var steamer_at: Vector3 = steamer.call("spawn_point")
	# He starts in the arena (the setup of the test: a teleport at the very start, then everything is real input).
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint(START_ID))
	teleport(at.x, at.y)
	check(await until(func() -> bool: return player.get("grounded") and gs.get("session_respawn_id") == "arena_respawn", 240), "he stands in the arena: the session respawn moved: " + describe())
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the saved respawn point did not move")
	var saver: Node = tree.root.get_node("SaveSystem")
	check(saver.call("save_game", gs), "saved")
	var file: FileAccess = FileAccess.open(TEMP_SAVE, FileAccess.READ)
	var text: String = file.get_as_text() if file != null else ""
	var parsed: Dictionary = JSON.parse_string(text) as Dictionary if text != "" else {}
	var data: Dictionary = (parsed.get("game", {}) as Dictionary)
	check_eq(data.get("checkpoint_id"), PREBOSS_ID, "the save holds the 찜기")
	check(not text.contains("arena_respawn"), "and nothing of the arena respawn: " + text.substr(maxi(text.find("arena_respawn") - 120, 0), 260))
	# Quit + Continue: a fresh state loads it.
	gs.call("reset")
	check(saver.call("load_game", gs), "loaded")
	check(not gs.call("has_session_respawn"), "no session respawn after the load")
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the respawn point is the 찜기 again")
	var back: Vector3 = gs.call("respawn_position")
	check(back.distance_to(steamer_at) < 0.05, "a death would put him on the 찜기's lid (%.2f, %.2f), not in the arena" % [back.x, back.y])
	check(back.y > plat("k4_desk").top - 0.1 and back.x < plat("k4_loft").right, "on the desk, above the loft")
	player.call("respawn")
	await frames(10)
	check(player.global_position.distance_to(steamer_at) < 1.5, "and he is put there: " + describe())


# --- The hole from the loft ------------------------------------------------------------------------------------

func test_the_hole_drop_from_the_loft_lands_inside_the_arena_and_moves_the_session_respawn() -> void:
	await open_at(PREBOSS_START)
	var rat_node: Node = tree.get_first_node_in_group("loft_rats")
	if rat_node != null:
		rat_node.call("set_enabled", false) # (the rat has its own suites: here only the hole)
		rat_node.call("blind")
	var fryer: Node = tree.get_first_node_in_group("fryers")
	if fryer != null:
		fryer.spawner.set_enabled(false)
		if fryer.right_hand != null:
			fryer.right_hand.release_all()
			fryer.right_hand.set_enabled(false)
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	check(not gs.call("has_session_respawn"), "no session respawn up in the loft")
	await put_on("k4_loft", loft.length() - 3.0)
	check(on_top_of("k4_loft"), "on the loft's right end: " + describe())
	Input.action_press("move_right")
	check(await until(func() -> bool: return player.global_position.x > loft.right + 0.3, 300), "he walks off the last board into the hole")
	Input.action_release("move_right")
	check(await until(func() -> bool: return player.get("grounded") and absf(feet_y() - lane.top) < 0.15, 900), "and comes down onto the arena floor")
	await frames(20)
	check(player.global_position.x > loft.right and player.global_position.x < lane.right, "inside the arena (x %.2f, %.2f..%.2f)" % [player.global_position.x, loft.right, lane.right])
	check_eq(hearts(), 14, "unhurt by the drop")
	check_eq(gs.get("session_respawn_id"), "arena_respawn", "the session respawn moved to the arena point")
	check_eq(gs.get("checkpoint_id"), PREBOSS_START, "while the saved respawn point is untouched by it")
	var tin: HeavyObjectScript = heavy("arena_tin")
	check(tin != null and not tin.used and absf(tin.global_position.y - plat("arena_spice_shelf").top) < 0.05, "the tin waits on its shelf")
