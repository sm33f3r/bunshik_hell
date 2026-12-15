extends "res://tests/map1_base.gd"
## Task 3c-iii-a2-2 (the manager's loft rat) in the real room, with real input and the real physics: it stands in the nest, patrols on the loft's
## props, sees him and chases, telegraphs 0.5 s and bites for a heart, grabs and drags him to the nest, where it chews until he wiggles out;
## a stomp and a roll stun it; a paused world freezes it; he still reaches the 찜기; a new life puts a fresh rat in the nest; he gets past it
## (stun it and run) to the drop into the arena. The map is opened on the kitchen_k4_start state (the way --start-at sets it up); a teleport only
## puts him at the start of a test. Cleanup: the room, the music and every sound, the held buttons, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const RatScript := preload("res://enemies/loft_rat.gd")

const START_ID := "kitchen_k4_start"
const PREBOSS_ID := "map01_kitchen_preboss"
const SEED: int = 4242
const TEMP_DIR := "user://test_loft_rat_run"
const TEMP_SAVE := "user://test_loft_rat_run/slot.json"
const SHELF_UP: Array[String] = ["k4_cab_1", "k4_cab_2", "k4_cab_3", "k4_cab_4", "k4_loft"]
const DESK_UP: Array[String] = ["k4_binder_1", "k4_binder_2", "k4_binder_3", "k4_binder_4", "k4_binder_5", "k4_binder_6", "k4_binder_7", "k4_desk"]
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


## The map on the kitchen_k4_start state, the seed fixed, the 튀김 spawner off, the fryer's hand and baskets off; everything but the rat is taken away.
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


func hearts() -> int:
	return int(gs.get("hearts"))


func loft_top() -> float:
	return plat("k4_loft").top


## He stands on the loft floor at x (real input is released; he is put there).
func stand_on_loft(x: float) -> void:
	teleport(x, loft_top() + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


## Where to put him so the rat has him in sight and in reach of a lunge: `ahead` metres from its nose.
func stand_before(r: RatScript, ahead: float = 3.5, side: float = 1.0) -> void:
	await stand_on_loft(r.position.x + side * (r.half_length() + ahead))


func frame() -> int:
	return Engine.get_physics_frames()


## Wiggles left and right with real presses: one alternation about every four frames.
func wiggle(times: int) -> void:
	for i: int in times:
		var dir: String = "move_left" if i % 2 == 0 else "move_right"
		Input.action_press(dir)
		await frames(2)
		Input.action_release(dir)
		await frames(2)


# --- The rat, the nest, the patrol --------------------------------------------------------------------------------

func test_the_rat_starts_in_the_nest_and_patrols_the_loft_and_its_boxes_without_ever_leaving_the_loft() -> void:
	await open_k4()
	var r: RatScript = rat()
	check(r != null and r.is_inside_tree(), "the rat is built with the section")
	check(tree.get_first_node_in_group("rat_nests") != null, "and so is its nest")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	check(absf(r.position.x - r.home.x) < 2.0 and absf(r.position.y - loft.top) < 0.1, "it starts in the nest: x %.2f (nest %.2f), y %.2f (loft %.2f)" % [r.position.x, r.home.x, r.position.y, loft.top])
	var low: float = INF
	var high: float = -INF
	var peak: float = -INF
	var hopped: bool = false
	for i: int in 60 * 45:
		await tree.physics_frame
		low = minf(low, r.position.x)
		high = maxf(high, r.position.x)
		peak = maxf(peak, r.position.y)
		hopped = hopped or r.is_hopping()
		if r.mode != RatScript.Mode.PATROL:
			failures.append("it left PATROL with nobody near (frame %d, mode %d)" % [i, r.mode])
			break
	check(low >= r.leash_left - 0.1 and high <= r.leash_right + 0.1, "it stays between its leashes (x %.1f..%.1f, leashes %.1f..%.1f)" % [low, high, r.leash_left, r.leash_right])
	check(peak > loft.top + 2.5 and hopped, "it climbs the loft boxes (highest feet %.2f m over the loft)" % (peak - loft.top))
	check(r.position.y >= loft.top - 0.05 and r.position.x < loft.right, "and never drops off the loft")
	print("      [a2-2] patrol x %.1f..%.1f (nest %.1f), up to %.2f m over the loft floor" % [low, high, r.home.x, peak - loft.top])


# --- Sight, chase, the bite ----------------------------------------------------------------------------------------

func test_it_sees_him_chases_him_telegraphs_for_half_a_second_and_bites_for_a_heart() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 0 # the first lunge is a bite
	r.set_enabled(false)
	var wins: Array[int] = []
	r.telegraphed.connect(func(_grab: bool) -> void: wins.append(frame()))
	r.lunged.connect(func(_grab: bool) -> void: wins.append(frame()))
	await stand_on_loft(r.position.x + 12.0)
	r.set_enabled(true)
	var start_x: float = r.position.x
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHASE, 60), "he is in its sight: it chases")
	var x0: float = r.position.x
	await frames(20)
	check(r.position.x - x0 > 1.0, "toward him (%.2f m in a third of a second)" % (r.position.x - x0))
	var before: int = hearts()
	check(await until(func() -> bool: return wins.size() >= 2, 300), "it telegraphs and lunges")
	check(absi((wins[1] - wins[0]) - int(0.5 * 60.0)) <= 2, "the telegraph lasted %d frames (0.5 s = 30)" % (wins[1] - wins[0]))
	check(await until(func() -> bool: return hearts() < before, 60), "the lunge bit him: " + describe())
	check_eq(before - hearts(), 2, "for one heart (2 half-hearts)")
	check_eq(r.bites, 1, "one bite")
	check(player.get("held_by") == null, "a bite does not hold him")
	check(r.position.x > start_x, "(and it went toward him)")


func test_a_roll_or_a_jump_dodges_the_lunge_or_he_can_be_out_of_its_reach() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 0
	r.set_enabled(false)
	await stand_on_loft(r.position.x + 12.0)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.TELEGRAPH, 300), "it telegraphs")
	var before: int = hearts()
	await frames(15) # a jump that is at its top when the lunge comes, and still over it as it ends
	Input.action_press("jump")
	await frames(20)
	Input.action_release("jump")
	check(await until(func() -> bool: return r.mode == RatScript.Mode.RECOVER, 120), "it lunged")
	check_eq(hearts(), before, "he jumped over the lunge: no damage (%s)" % describe())


# --- The grab, the drag, the nest ------------------------------------------------------------------------------------

func test_a_grab_lunge_drags_him_toward_the_nest_and_he_can_wiggle_free_in_the_window() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 1 # the first lunge is a grab
	r.position.x = r.home.x + 10.0
	r.set_enabled(false)
	await stand_before(r)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.DRAG, 300), "the grab lunge caught him: " + describe())
	check(player.get("held_by") == r and r.held == player, "he is in its jaws")
	var before: int = hearts()
	var x0: float = player.global_position.x
	await frames(30)
	check(x0 - player.global_position.x > 2.0, "carried toward the nest, left: %.2f m in half a second" % (x0 - player.global_position.x))
	check(absf(player.global_position.x - r.mouth_x()) < 0.5, "at its mouth")
	check_eq(hearts(), before, "the drag costs nothing")
	await wiggle(8)
	check(player.get("held_by") == null and r.held == null, "he wiggled free in the drag (%d alternations needed): %s" % [r.rdef().drag_wiggle_required, describe()])
	check_eq(r.escapes_drag, 1, "counted")
	check_eq(r.mode, RatScript.Mode.REST, "the rat rests a moment")
	check_eq(hearts(), before, "no damage")
	var x1: float = r.position.x
	await frames(30)
	check(absf(r.position.x - x1) < 0.05, "and does not move while it rests")
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(player.global_position.x > x0 - 8.0 and state() != "held", "he can walk again: " + describe())


func test_in_the_nest_it_chews_half_a_heart_a_second_until_he_wiggles_out() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 1
	r.position.x = r.home.x + 7.0
	r.set_enabled(false)
	await stand_before(r)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.DRAG, 300), "grabbed")
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHEW, 60 * 10), "dragged into the nest: " + describe())
	check(absf(player.global_position.x - r.home.x) < 0.6, "he is held in the nest (x %.2f, nest %.2f)" % [player.global_position.x, r.home.x])
	var base: int = hearts()
	var f0: int = frame()
	await frames(60 * 3 + 5)
	var lost: int = base - hearts()
	check(lost >= 2 and lost <= 3, "3 seconds in the nest cost %d half-hearts (half a heart a second)" % lost)
	check(absf(player.global_position.x - r.home.x) < 0.6 and player.get("held_by") == r, "still held")
	check(await until(func() -> bool: return false or r.chews >= 3, 120) or r.chews >= 3, "chewed at least three times (%d)" % r.chews)
	# The harder wiggle: the drag's count does not free him here.
	await wiggle(r.rdef().drag_wiggle_required + 1)
	check(player.get("held_by") == r, "as many alternations as the drag needed are not enough in the nest")
	await wiggle(r.rdef().nest_wiggle_required)
	check(player.get("held_by") == null, "wiggled out of the nest: " + describe())
	check_eq(r.escapes_nest, 1, "counted")
	var after: int = hearts()
	await frames(90)
	check_eq(hearts(), after, "no more chewing once he is out")
	check(f0 > 0 and r.mode == RatScript.Mode.REST or r.mode == RatScript.Mode.PATROL or r.mode == RatScript.Mode.CHASE, "the rat rests, then goes on")


# --- Stun --------------------------------------------------------------------------------------------------------------

func test_a_stomp_stuns_it_and_it_cannot_be_killed_by_one() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	teleport(r.position.x, r.position.y + 5.0)
	await frames(2)
	Input.action_press("look_down")
	await frames(2)
	Input.action_release("look_down")
	check(await until(func() -> bool: return r.stuns >= 1, 90), "the stomp landed on its back: " + describe())
	check(r.is_stunned() and r.alive, "stunned, alive")
	teleport(r.position.x - 40.0, loft_top() + 0.4) # off its back, and out of its sight
	r.set_enabled(true)
	var at: float = r.position.x
	await frames(80)
	check(absf(r.position.x - at) < 0.05 and r.is_stunned(), "it stands stunned (1.5 s): no walking, no bite")
	await frames(30)
	check(not r.is_stunned() and r.alive, "then it is back")
	check_eq(hearts(), 14, "no damage from a stomp on it")


func test_a_roll_stuns_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	var skills: Dictionary = gs.get("skills")
	skills["roll"] = true
	r.set_enabled(false)
	await stand_on_loft(r.position.x - r.half_length() - 2.0)
	Input.action_press("move_right")
	await frames(2)
	await tap("roll")
	check(await until(func() -> bool: return r.stuns >= 1, 60), "his roll stunned it: " + describe())
	Input.action_release("move_right")


# --- Pause --------------------------------------------------------------------------------------------------------------

func test_a_paused_world_freezes_the_rat_in_its_chase() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	await stand_on_loft(r.position.x + 14.0)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHASE, 60), "chasing")
	await frames(10)
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	var at: Vector3 = r.position
	var mode: int = r.mode
	var timer: float = r._t
	var lost_t: float = r._lost_t
	var beat: int = hearts()
	await frames(300)
	check(r.position == at and r.mode == mode and r._t == timer and r._lost_t == lost_t, "300 frames of the menu: the rat did not move, decide or count")
	check_eq(hearts(), beat, "and nothing bit him")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	await frames(20)
	check(r.position != at, "unpaused, it carries on")


# --- The way on is still open ----------------------------------------------------------------------------------------------

func test_he_still_reaches_the_steamer_with_the_rat_about() -> void:
	await open_k4()
	var r: RatScript = rat()
	await put_on("k4_loft", 1.0)
	check(on_top_of("k4_loft"), "on the loft: " + describe())
	check(await climb_route(DESK_UP), "up the binders onto the desk, the rat about: " + describe())
	check(on_top_of("k4_desk"), "on the desk")
	check_eq(hearts(), 14, "unhurt")
	check(r.bites == 0 and r.grabs == 0, "it never got near him (the stack and the desk are between)")
	var s: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	check(await hop_up_the_steamer(s), "and onto the 찜기's lid: " + describe())
	check(r.position.y < loft_top() + 3.5, "the rat stayed on the loft floor and its boxes (feet %.2f, the floor %.2f)" % [r.position.y, loft_top()])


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


func test_he_gets_past_the_rat_by_stunning_it_and_running_to_the_drop() -> void:
	await open_k4()
	var r: RatScript = rat()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	# The rat waits right of the desk, where he lands from it; he stomps it, then runs on.
	r.set_enabled(false)
	r.position.x = desk.right + 6.0
	await stand_on_loft(r.position.x - 2.0)
	teleport(r.position.x, r.position.y + 5.0)
	await frames(2)
	Input.action_press("look_down")
	await frames(2)
	Input.action_release("look_down")
	check(await until(func() -> bool: return r.stuns >= 1, 90), "stomped: " + describe())
	r.set_enabled(true)
	Input.action_press("move_right")
	var since: int = -100
	var arrived: bool = false
	for i: int in 60 * 40:
		await tree.physics_frame
		if i - since == 26:
			Input.action_release("jump")
		if player.get("grounded") and i - since > 45 and player.global_position.x > r.position.x + 1.0 and player.global_position.x < loft.right - 1.0:
			Input.action_press("jump")
			since = i
		if player.global_position.x > loft.right + 0.5 and player.get("grounded"):
			arrived = true
			break
		if state() == "dead":
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	check(arrived, "he ran past it and off the loft's end into the arena: " + describe())
	check(hearts() > 0, "alive (%d half-hearts left; the rat may have bitten on the way)" % hearts())
	check(r.position.x <= r.leash_right + 0.2 and r.position.y >= loft.top - 0.05, "the rat did not follow him off the loft (x %.1f, leash %.1f)" % [r.position.x, r.leash_right])
	print("      [a2-2] past the rat: %d half-hearts left, %d bites, %d grabs" % [hearts(), r.bites, r.grabs])


# --- A new life ---------------------------------------------------------------------------------------------------------------

func test_a_death_builds_a_fresh_rat_in_the_nest_seeded_by_the_life() -> void:
	await open_k4()
	var first: RatScript = rat()
	var first_id: int = first.get_instance_id()
	var life: int = first.life
	first.position.x = first.home.x + 9.0
	first.set_enabled(false)
	await stand_on_loft(first.position.x + 6.0)
	first.set_enabled(true)
	await until(func() -> bool: return first.mode != RatScript.Mode.PATROL, 60)
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "and came back")
	await frames(30)
	var second: RatScript = rat()
	check(second != null and second.get_instance_id() != first_id, "a new rat was built")
	check(second.life == life + 1, "for the next life (%d -> %d)" % [life, second.life])
	check(absf(second.position.x - second.home.x) < 2.5 and second.mode == RatScript.Mode.PATROL, "in the nest, patrolling: x %.2f (nest %.2f)" % [second.position.x, second.home.x])
	var expect: RandomNumberGenerator = RandomNumberGenerator.new()
	expect.seed = RatScript.seed_for(SEED, second.life)
	check_eq(second.grab_offset, expect.randi_range(0, 1), "its grab pattern is the seed's for this life")
	check(second.held == null and second.bites == 0, "nothing carried over")
