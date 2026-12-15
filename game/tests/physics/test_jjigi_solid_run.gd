extends "res://tests/map1_base.gd"
## Task 3c-iii-a in the real room, with real input: every 찜기 is solid and standable and works only by up on its lid.
## The dining room's bamboo one (hop onto the lid from the table, up beside it does nothing, heal + save, respawn on the lid)
## and the pre-boss stacked one after the fryers (a wall from the floor, climbed tier by tier, used from the lid, respawn on the
## lid, steam never hurts, a debug-only start does not save, and a save from before it was solid is read onto the lid).
## The map is opened on the kitchen_preboss_start state the way --start-at sets it up; a teleport only sets a test up.
## Cleanup: the room, the music and every sound, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")

const START_ID := "kitchen_preboss_start"
const DINING_ID := "map01_dining_mid"
const PREBOSS_ID := "map01_kitchen_preboss"
const DESK_ROUTE: Array[String] = ["k4_cab_1", "k4_cab_2", "k4_cab_3", "k4_cab_4", "k4_loft", "k4_binder_1", "k4_binder_2", "k4_binder_3",
	"k4_binder_4", "k4_binder_5", "k4_binder_6", "k4_binder_7", "k4_desk"]
const PREBOSS_DEF := "res://data/jjigi/jjigi_preboss.tres"
const SEED: int = 4242
const TEMP_DIR := "user://test_jjigi_solid_run"
const TEMP_SAVE := "user://test_jjigi_solid_run/slot.json"

var saves: Node
var real_path: String = ""


func after_each() -> void:
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_release("jump")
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


func use_temp_saves() -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)


func saved_game() -> Dictionary:
	var file: FileAccess = FileAccess.open(TEMP_SAVE, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	return (parsed as Dictionary).get("game", {}) if parsed is Dictionary else {}


func hearts() -> int:
	return int(gs.get("hearts"))


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on the kitchen_preboss_start state (what --start-at=kitchen_preboss_start sets up): debug-only, so nothing is saved.
## `real_run` clears that flag (a game that is saved), the way a normal run would be.
func open_preboss(real_run: bool = false) -> Node3D:
	use_temp_saves()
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
	var fryer: Node = tree.get_first_node_in_group("fryers")
	if fryer != null:
		fryer.spawner.set_enabled(false)
		if fryer.right_hand != null:
			fryer.right_hand.release_all()
			fryer.right_hand.set_enabled(false)
	if real_run:
		gs.set("debug_only_start", false)
	return flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D


## The quiet dining room (no tutorial, nothing walking about), temp saves.
func open_quiet_dining() -> Node3D:
	use_temp_saves()
	await open_dining()
	clear_enemies()
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	return flow.builder.jjigi_nodes[DINING_ID] as Node3D


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 240), "and came back")
	await frames(30)


## Holds right and hops (jump held for 26 frames, then let go) until he stands on the lid: how a player climbs a staircase of
## ledges. Returns the number of jumps it took, or -1 when he did not get there.
func climb_onto_lid(steamer: Node3D, max_frames: int = 900) -> int:
	if not on_top_of("k4_desk") and not on_lid(steamer) and feet_y() < plat("k4_loft").top - 0.5:
		check(await climb_route(DESK_ROUTE), "up the filing cabinet, over the loft and up the binders to the desk: " + describe())
	Input.action_press("move_right")
	var jumps: int = 0
	var since: int = -1
	var up: bool = false
	for i: int in max_frames:
		await tree.physics_frame
		if on_lid(steamer):
			up = true
			break
		if since >= 0 and i - since == 26:
			Input.action_release("jump")
		if since >= 0 and i - since > 40 and player.get("grounded"):
			since = -1
		if since < 0 and player.get("grounded"):
			Input.action_press("jump")
			since = i
			jumps += 1
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(6)
	return jumps if up else -1


## Runs right from where he is and jumps once at x, until he stands on the lid of `steamer` (the dining room's: one rise).
func hop_onto_lid(steamer: Node3D, from_left_of: float, max_frames: int = 300) -> bool:
	Input.action_press("move_right")
	var jumped: bool = false
	var jump_frame: int = 0
	var up: bool = false
	for i: int in max_frames:
		await tree.physics_frame
		if not jumped and player.global_position.x >= from_left_of:
			Input.action_press("jump")
			jumped = true
			jump_frame = i
		if jumped and i - jump_frame == 26:
			Input.action_release("jump")
		if on_lid(steamer):
			up = true
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(6)
	return up


# --- The dining room's ------------------------------------------------------------------------------

func test_the_dining_steamer_is_hopped_onto_from_the_table_and_up_beside_it_does_nothing() -> void:
	var steamer: Node3D = await open_quiet_dining()
	var table: LayoutGeometryScript.Placed = plat("r_t8")
	var body: Vector2 = steamer.call("body_span")
	check(body.x >= table.left + 1.0 and body.y <= table.right - 1.0, "it stands whole on the table with room at both ends")
	gs.call("take_damage", 9)
	# Beside it, on the table: up does nothing.
	await put_on("r_t8", body.y - table.left + 1.5)
	await frames(8)
	check(on_top_of("r_t8") and not steamer.call("standing_on_lid"), "on the table beside it: " + describe())
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 5, "up beside it heals nothing")
	check(not gs.is_jjigi_used(DINING_ID) and not FileAccess.file_exists(TEMP_SAVE), "and uses and saves nothing")
	# Solid: walking right into it from the left stops him at its wall.
	await put_on("r_t8", 0.7)
	Input.action_press("move_right")
	await frames(120)
	Input.action_release("move_right")
	check(player.global_position.x < body.x and on_top_of("r_t8"), "walking into it, he is stopped by its side: x %.2f, wall at %.2f" % [player.global_position.x, body.x])
	# Hop onto the lid and use it.
	check(await hop_onto_lid(steamer, body.x - 0.6), "hopped onto the lid from the table top: " + describe())
	check(not on_top_of("r_t8"), "(he is above the table now, on the lid)")
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 14, "up on the lid: a full heal")
	check(FileAccess.file_exists(TEMP_SAVE), "and the save was written")
	check((saved_game().get("used_jjigi", []) as Array).has(DINING_ID), "saying it is used")
	check_eq(gs.checkpoint_id, DINING_ID, "it is the respawn point")
	check(steamer.call("is_spent") and not steamer.call("steam_on"), "it looks used and the steam is off")


func test_death_after_using_the_dining_steamer_puts_him_back_standing_on_its_lid() -> void:
	var steamer: Node3D = await open_quiet_dining()
	gs.call("take_damage", 6)
	await put_on_lid(steamer)
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 14, "used from the lid")
	var spawn: Vector3 = steamer.call("spawn_point")
	var span: Vector2 = steamer.call("lid_span")
	check(spawn.x >= span.x and spawn.x <= span.y and spawn.y > steamer.call("lid_top_y"), "its respawn point is over the lid")
	await put_on("r_t10", 3.0)
	DirAccess.remove_absolute(TEMP_SAVE)
	await die_and_come_back()
	check(on_lid(steamer), "back on the lid: " + describe())
	check(not FileAccess.file_exists(TEMP_SAVE), "respawning saved nothing")
	# Up on the lid again: nothing (once per save).
	gs.call("take_damage", 4)
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 10, "a second up on the lid heals nothing")
	check(not FileAccess.file_exists(TEMP_SAVE), "and saves nothing")


# --- The pre-boss one -------------------------------------------------------------------------------

func test_the_pre_boss_steamer_is_a_wall_from_the_desk_and_a_staircase_he_climbs_with_jumps() -> void:
	var steamer: Node3D = await open_preboss()
	var body: Vector2 = steamer.call("body_span")
	check(on_top_of("k4_shelf") and plat("k4_cab_1").left - player.global_position.x > 3.0, "he starts on the shelf, before the filing cabinet: " + describe())
	check(await climb_route(DESK_ROUTE), "up the cabinet, over the loft and up the binders to the desk: " + describe())
	check(on_top_of("k4_desk") and player.global_position.x < body.x - 1.0, "on the desk, left of the 부르스타: " + describe())
	# Solid: running at it without jumping stops him at its side.
	Input.action_press("move_right")
	await frames(240)
	Input.action_release("move_right")
	check(player.global_position.x < body.x and player.get("grounded"), "a wall: x %.2f, its side at %.2f" % [player.global_position.x, body.x])
	var jumps: int = await climb_onto_lid(steamer)
	check(jumps > 0, "he climbed the tiers to the lid with real jumps: " + describe())
	check(jumps >= 5 and jumps <= 12, "five rises, a few jumps each at most (%d jumps)" % jumps)
	print("      [찜기] pre-boss climbed in %d jumps" % jumps)
	check(on_lid(steamer), "standing on the lid: " + describe())


func test_using_the_pre_boss_steamer_in_a_real_run_heals_saves_and_death_puts_him_back_on_its_lid() -> void:
	var steamer: Node3D = await open_preboss(true)
	gs.call("take_damage", 9)
	check(await climb_onto_lid(steamer) > 0, "on the lid: " + describe())
	# The steam never hurts: he stands in it for three seconds.
	var before: int = hearts()
	check(steamer.call("steam_on"), "it steams")
	await frames(180)
	check_eq(hearts(), before, "three seconds in the steam: no damage")
	check(not FileAccess.file_exists(TEMP_SAVE), "(nothing saved yet)")
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 14, "up on the lid: a full heal")
	check(FileAccess.file_exists(TEMP_SAVE), "saved")
	check((saved_game().get("used_jjigi", []) as Array).has(PREBOSS_ID), "with the 찜기 in the used list")
	check_eq(gs.checkpoint_id, PREBOSS_ID, "the kitchen's first respawn point")
	check(not steamer.call("steam_on") and steamer.call("is_spent"), "the steam stops for good")
	var billow: MeshInstance3D = steamer.get_node("Puff") as MeshInstance3D
	await frames(120)
	check(not billow.visible and hearts() == 14, "the billow ended and never hurt")
	await put_on("k4_loft", 6.0)
	DirAccess.remove_absolute(TEMP_SAVE)
	await die_and_come_back()
	check(on_lid(steamer), "dead and back: standing on the lid: " + describe())
	check(not FileAccess.file_exists(TEMP_SAVE), "respawning saved nothing")
	check_eq(gs.used_jjigi.size(), 1, "and used nothing")


func test_a_debug_only_start_moves_the_respawn_point_but_saves_nothing() -> void:
	var steamer: Node3D = await open_preboss()
	check(gs.get("debug_only_start"), "a debug-only start")
	gs.call("take_damage", 6)
	check(await climb_onto_lid(steamer) > 0, "on the lid: " + describe())
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 14, "it still heals")
	check_eq(gs.checkpoint_id, PREBOSS_ID, "and it is the respawn point")
	check(on_lid(steamer) and gs.checkpoint_position.is_equal_approx(steamer.call("spawn_point")), "on its lid")
	check(not FileAccess.file_exists(TEMP_SAVE), "but nothing was written to disk")
	await die_and_come_back()
	check(on_lid(steamer), "and death puts him back on the lid in the same run: " + describe())


func test_up_on_a_lower_tier_next_to_the_lid_does_nothing() -> void:
	var steamer: Node3D = await open_preboss(true)
	gs.call("take_damage", 6)
	var tier3_top: float = steamer.global_position.y + (load(PREBOSS_DEF).lid_top_cm() - 8.0) * flow.builder.m_per_cm
	teleport(steamer.global_position.x - 13.0 * flow.builder.m_per_cm * 0.5 - 0.4, tier3_top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)
	check(absf(feet_y() - tier3_top) < 0.15 and not on_lid(steamer), "on the top tier's ledge, beside the lid: " + describe())
	await tap("look_up")
	await frames(4)
	check_eq(hearts(), 8, "up there heals nothing")
	check(not gs.is_jjigi_used(PREBOSS_ID), "and uses nothing")


# --- An older save ----------------------------------------------------------------------------------

func test_a_save_from_before_it_was_solid_is_read_onto_the_lid() -> void:
	use_temp_saves()
	var steamer: Node3D = await open_quiet_dining()
	# What the old game wrote: used, and the respawn 1.6 m to the right of the 찜기's middle, 0.5 m up (inside it, now).
	gs.call("use_jjigi", DINING_ID, steamer.global_position + Vector3(1.6, 0.5, 0.0))
	check(not on_lid(steamer), "(the old place is not the lid)")
	flow.call("realign_respawn")
	check_eq(gs.checkpoint_position, steamer.call("spawn_point"), "the respawn point is read from the built 찜기 again: the lid")
	check(gs.is_jjigi_used(DINING_ID), "it is still used (the id is in the save's list)")
	check(not steamer.call("steam_on"), "and its steam is off (used)")
	await die_and_come_back()
	check(on_lid(steamer), "and dying puts him on the lid, not inside it: " + describe())
