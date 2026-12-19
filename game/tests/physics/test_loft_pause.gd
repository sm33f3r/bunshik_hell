extends "res://tests/map1_base.gd"
## The loft's play pieces (rat, paper cup, glue boards, crawl passage, snap trap, crumb, nest) stand still while the pause menu or the
## inventory holds the game, and carry on afterwards. Real Map 1, real input; a teleport only sets a scene up.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const RatScript := preload("res://enemies/loft_rat.gd")
const GlueScript := preload("res://hazards/glue_trap.gd")
const CupScript := preload("res://hazards/hiding_cup.gd")
const CrawlScript := preload("res://hazards/crawl_passage.gd")

const START_ID := "kitchen_k4_start"
const SEED: int = 4242
const TEMP_DIR := "user://test_loft_pause"
const TEMP_SAVE := "user://test_loft_pause/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "pause", "inventory", "ui_cancel", "look_up"]
const MENUS: Array[String] = ["pause", "inventory"]
const GROUPS: Array[String] = ["loft_rats", "hiding_cups", "glue_traps", "crawl_passages", "snap_traps", "loft_crumbs", "rat_nests", "manager_loft", "loft_splats"]
const SNAPPED_TYPES: Array[int] = [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3]
const MENU_FRAMES: int = 20
const HELD_FRAMES: int = 600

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
	if gs != null:
		gs.call("reset")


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
	gs.set("hearts", 14)
	await frames(2)


func rat() -> RatScript:
	return tree.get_first_node_in_group("loft_rats") as RatScript


func settle(x: float, floor_y: float) -> void:
	teleport(x, floor_y + 0.6)
	await frames(4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


## Every loft piece and what it is made of: where it is and its script's numbers and flags.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	var todo: Array[Node] = []
	for group: String in GROUPS:
		todo.append_array(tree.get_nodes_in_group(group))
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		todo.append_array(node.get_children())
		var values: Dictionary = {}
		if node is Node3D:
			values["transform"] = (node as Node3D).global_transform
			values["visible"] = (node as Node3D).visible
		if node.get_script() != null:
			for property: Dictionary in node.get_property_list():
				if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] in SNAPPED_TYPES:
					values[property["name"]] = node.get(property["name"])
		out[node.get_instance_id()] = values
	return out


func changes(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: int in a:
		var node: Node = instance_from_id(id) as Node
		var label: String = str(node.name) if node != null else str(id)
		if not b.has(id):
			out.append(label + " is gone")
			continue
		for key: String in a[id]:
			if a[id][key] != b[id].get(key):
				out.append("%s.%s %s -> %s" % [label, key, a[id][key], b[id].get(key)])
	for id: int in b:
		if not a.has(id):
			out.append("new node " + str((instance_from_id(id) as Node).name))
	return out


## Opens the menu, holds it (pressing W too, when asked) and checks that no loft piece changed and that he is untouched.
func check_frozen(action: String, why: String, press_w: bool = false) -> void:
	await tap(action)
	await frames(2)
	check(tree.paused, "%s: the '%s' menu is open" % [why, action])
	var before: Dictionary = snapshot()
	var hearts: int = gs.hearts
	var at: Vector3 = player.global_position
	var holder: Variant = player.get("held_by")
	if press_w:
		await tap("look_up")
	await frames(HELD_FRAMES)
	var changed: Array[String] = changes(before, snapshot())
	check(changed.is_empty(), "%s (%s): %d changes, first %s" % [why, action, changed.size(), changed.slice(0, 5)])
	check_eq(gs.hearts, hearts, "%s (%s): no damage" % [why, action])
	check_eq(player.global_position, at, "%s (%s): he does not move" % [why, action])
	check(player.get("held_by") == holder, "%s (%s): held or not as before" % [why, action])
	await tap("ui_cancel")
	check(await until(func() -> bool: return not tree.paused, MENU_FRAMES), "%s: the '%s' menu is closed" % [why, action])


func test_the_rat_the_glue_and_every_other_loft_piece_freeze_while_he_is_stuck_and_chased() -> void:
	await open_k4()
	for group: String in GROUPS:
		if group != "loft_splats": # (made by the first shake, not there at the start)
			check(not tree.get_nodes_in_group(group).is_empty(), "the loft has its '%s'" % group)
	check(tree.get_nodes_in_group("glue_traps").size() >= 2, "both glue boards")
	var box: LayoutGeometryScript.Placed = plat("k4_loft_box_1")
	var board: GlueScript = null
	for node: Node in tree.get_nodes_in_group("glue_traps"):
		if absf((node as Node3D).global_position.y - box.top) < 0.2:
			board = node as GlueScript
	check(board != null, "a board on the loft box")
	if board == null:
		return
	teleport(board.global_position.x, board.global_position.y + 2.0)
	check(await until(func() -> bool: return board.pins(player), 90), "stuck: " + describe())
	check(await until(func() -> bool: return rat().mode == RatScript.Mode.CHASE, 30), "the rat comes")
	for action: String in MENUS:
		var running: Dictionary = snapshot()
		await frames(5)
		check(not changes(running, snapshot()).is_empty(), "'%s': before the menu the loft is moving" % action)
		await check_frozen(action, "stuck and chased")
		await frames(MENU_FRAMES)
	check(board.pins(player) or rat().grabs > 0, "unpaused it carries on from there")


func test_under_the_cup_and_in_the_crawl_w_does_nothing_in_a_menu() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	var cup: CupScript = tree.get_first_node_in_group("hiding_cups") as CupScript
	await settle(cup.global_position.x, plat("k4_loft").top)
	await tap("look_up")
	await frames(4)
	check(cup.is_hiding(), "under the cup: " + describe())
	await check_frozen("pause", "under the cup", true)
	check(cup.is_hiding(), "still under it")
	await frames(MENU_FRAMES)
	await tap("look_up")
	await frames(10)
	check(not cup.is_hiding(), "unpaused, W lets him out")
	var crawl: CrawlScript = tree.get_first_node_in_group("crawl_passages") as CrawlScript
	await settle(crawl.mouth_x - 0.5, crawl.floor_y)
	await tap("look_up")
	await frames(6)
	check_eq(crawl.where(player), "left", "in the crawl space: " + describe())
	for action: String in MENUS:
		await check_frozen(action, "in the crawl space", true)
		check_eq(crawl.where(player), "left", "'%s': W took him nowhere" % action)
		await frames(MENU_FRAMES)


func test_the_desk_shake_the_falling_drops_and_the_splats_freeze_in_a_menu_and_carry_on_after() -> void:
	await open_k4()
	rat().set_enabled(false)
	var loft: Node = tree.get_first_node_in_group("manager_loft")
	check(loft != null, "the loft stands")
	await settle(plat("k4_loft").left + 30.0, plat("k4_loft").top)
	check(await until(func() -> bool: return int(loft.get("events")) > 0 and not (loft.get("splats") as Array).is_empty(), 400), "the desk shook and drops fell: " + describe())
	for action: String in MENUS:
		# Wait for a shake under way with drops still falling, so the menu catches everything in motion.
		check(await until(func() -> bool: return float(loft.get("shake_t")) >= 0.0, 400), "a shake is running before '%s'" % action)
		var running: Dictionary = snapshot()
		await frames(2)
		check(not changes(running, snapshot()).is_empty(), "'%s': before the menu the loft is moving" % action)
		# The snapshot holds the loft's clock, its event count, the desk's place and every splat's age, fade and place.
		await check_frozen(action, "shaking and spattering")
		await frames(MENU_FRAMES)
	var before: float = float(loft.get("clock"))
	await frames(30)
	check(float(loft.get("clock")) > before, "unpaused it carries on")
