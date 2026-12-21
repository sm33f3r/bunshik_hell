extends "res://tests/map1_base.gd"
## Tasks 3c-iii-a2-2 and a2-3 (the manager's loft rat, its passage and its hole) in the real room, with real input and the real physics: it stands in the
## nest at the end of the passage, patrols there, sees him and chases, telegraphs 0.5 s and bites for a heart (sauce squirts out of him), grabs and drags him to
## the nest, where it chews until he wiggles out; walking into it is a grab; a stomp and a roll bounce off it; he cannot jump over it under the low shelf; a flick
## in its face blinds it; blind, he slips past it and drops through the hole into the arena; a paused world freezes it; he still reaches the 찜기; a death puts him
## back on the 찜기's lid and a fresh rat in the nest. The map is opened on the kitchen_k4_start state (the way --start-at sets it up); a teleport only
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

func test_the_rat_sits_at_home_by_the_nest_on_the_hole_and_never_leaves_it_with_nobody_near() -> void:
	await open_k4()
	var r: RatScript = rat()
	check(r != null and r.is_inside_tree(), "the rat is built with the section")
	var nest: Node3D = tree.get_first_node_in_group("rat_nests") as Node3D
	check(nest != null, "and so is its nest")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var wall: LayoutGeometryScript.Placed = plat("k4_loft_end")
	check(nest != null and absf(nest.position.x - 0.5 * (loft.right + wall.left)) < 0.05, "the nest stands on the hole (x %.2f, the hole %.2f..%.2f)" % [nest.position.x, loft.right, wall.left])
	check(absf(r.position.x - r.home.x) < 0.5 and absf(r.position.y - loft.top) < 0.1, "it starts at home, by the hole: x %.2f (home %.2f), y %.2f (loft %.2f)" % [r.position.x, r.home.x, r.position.y, loft.top])
	var low: float = INF
	var high: float = -INF
	for i: int in 60 * 20:
		await tree.physics_frame
		low = minf(low, r.position.x)
		high = maxf(high, r.position.x)
		if r.mode != RatScript.Mode.HOME:
			failures.append("it left HOME with nobody near (frame %d, mode %d)" % [i, r.mode])
			break
	check(high - low < 0.3 and r.is_home(), "it sits where it is: x %.2f..%.2f (home %.2f, the guard radius %.2f m from the hole's middle)" % [low, high, r.home.x, r.guard_radius()])
	check(r.position.x < loft.right, "and it is on the loft")
	print("      [a2-5] home x %.2f (the loft ends %.2f, the hole's middle %.2f, the shelf from %.2f)" % [r.home.x, loft.right, r.hole_center(), plat("k4_loft_shelf").left])


# --- Sight, chase, the bite ----------------------------------------------------------------------------------------

func test_it_sees_him_chases_him_telegraphs_for_half_a_second_and_bites_for_a_heart_and_he_squirts_sauce() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 0 # the first lunge is a bite
	r.set_enabled(false)
	var wins: Array[int] = []
	r.telegraphed.connect(func(_grab: bool) -> void: wins.append(frame()))
	r.lunged.connect(func(_grab: bool) -> void: wins.append(frame()))
	await stand_on_loft(r.position.x - 12.0)
	r.set_enabled(true)
	var start_x: float = r.position.x
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHASE, 60), "he is in its sight: it chases")
	var x0: float = r.position.x
	await frames(20)
	check(x0 - r.position.x > 1.0, "toward him (%.2f m in a third of a second)" % (x0 - r.position.x))
	var before: int = hearts()
	check(await until(func() -> bool: return wins.size() >= 2, 300), "it telegraphs and lunges")
	check(absi((wins[1] - wins[0]) - int(0.5 * 60.0)) <= 2, "the telegraph lasted %d frames (0.5 s = 30)" % (wins[1] - wins[0]))
	check(await until(func() -> bool: return hearts() < before, 60), "the lunge bit him: " + describe())
	check_eq(before - hearts(), 2, "for one heart (2 half-hearts)")
	check_eq(r.bites, 1, "one bite")
	check(player.get("held_by") == null, "a bite does not hold him")
	check(r.position.x < start_x, "(and it went toward him)")
	check_eq(r.squirts, 1, "sauce squirted out of him")
	check(tree.get_nodes_in_group("sauce_squirts").size() == 1 and r.last_squirt != null and r.last_squirt.is_inside_tree(), "a squirt stands in the room")
	r.set_enabled(false) # (no second bite while the splats age)
	await frames(60 * 4)
	check(tree.get_nodes_in_group("sauce_squirts").is_empty() or tree.get_nodes_in_group("sauce_squirts").all(func(n: Node) -> bool: return n.is_queued_for_deletion()), "and its splats are gone after a few seconds")


func test_a_jump_dodges_the_lunge_where_there_is_room_to_jump() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 0
	r.set_enabled(false)
	r.position.x = plat("k4_loft").left + 36.0 * 1.0 # open floor between the desk and the boxes, no shelf over it
	await stand_on_loft(r.position.x - 11.0)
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
	r.position.x = r.home.x - 10.0
	r.set_enabled(false)
	await stand_before(r, 3.5, -1.0)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.DRAG, 300), "the grab lunge caught him: " + describe())
	check(player.get("held_by") == r and r.held == player, "he is in its jaws")
	var before: int = hearts()
	var x0: float = player.global_position.x
	await frames(30)
	check(player.global_position.x - x0 > 2.0, "carried toward the nest, right: %.2f m in half a second" % (player.global_position.x - x0))
	check(absf(player.global_position.x - r.mouth_x()) < 0.5, "at its mouth")
	check_eq(hearts(), before, "the drag costs nothing")
	check_eq(r.squirts, 0, "and squirts nothing")
	await wiggle(8)
	check(player.get("held_by") == null and r.held == null, "he wiggled free in the drag (%d alternations needed): %s" % [r.rdef().drag_wiggle_required, describe()])
	check_eq(r.escapes_drag, 1, "counted")
	check_eq(r.mode, RatScript.Mode.REST, "the rat rests a moment")
	check_eq(hearts(), before, "no damage")
	var x1: float = r.position.x
	await frames(30)
	check(absf(r.position.x - x1) < 0.05, "and does not move while it rests")
	var walked_from: float = player.global_position.x
	Input.action_press("move_left")
	await frames(40)
	Input.action_release("move_left")
	check(player.global_position.x < walked_from - 1.0 and state() != "held", "he can walk again: " + describe())


func test_in_the_nest_it_chews_half_a_heart_a_second_squirting_sauce_until_he_wiggles_out() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.grab_offset = 1
	r.position.x = r.home.x - 7.0
	r.set_enabled(false)
	await stand_before(r, 3.5, -1.0)
	r.set_enabled(true)
	check(await until(func() -> bool: return r.mode == RatScript.Mode.DRAG, 300), "grabbed")
	check(await until(func() -> bool: return r.mode == RatScript.Mode.CHEW, 60 * 10), "dragged into the nest: " + describe())
	check(absf(player.global_position.x - r.mouth_x()) < 0.8, "he is held in the nest, in its mouth (x %.2f, mouth %.2f, nest %.2f)" % [player.global_position.x, r.mouth_x(), r.home.x])
	var base: int = hearts()
	await frames(60 * 3 + 5)
	var lost: int = base - hearts()
	check(lost >= 2 and lost <= 3, "3 seconds in the nest cost %d half-hearts (half a heart a second)" % lost)
	check(absf(player.global_position.x - r.mouth_x()) < 0.8 and player.get("held_by") == r, "still held")
	check(r.chews >= 3, "chewed at least three times (%d)" % r.chews)
	check_eq(r.squirts, r.chews, "and sauce squirted out of him at every chew (%d of %d)" % [r.squirts, r.chews])
	# The harder wiggle: the drag's count does not free him here.
	await wiggle(r.rdef().drag_wiggle_required + 1)
	check(player.get("held_by") == r, "as many alternations as the drag needed are not enough in the nest")
	await wiggle(r.rdef().nest_wiggle_required)
	check(player.get("held_by") == null, "wiggled out of the nest: " + describe())
	check_eq(r.escapes_nest, 1, "counted")
	var after: int = hearts()
	await frames(90)
	check_eq(hearts(), after, "no more chewing once he is out")
	check(r.mode == RatScript.Mode.REST or r.mode == RatScript.Mode.HOME or r.mode == RatScript.Mode.CHASE, "the rat rests, then goes on")


# --- No brute force --------------------------------------------------------------------------------------------------------

## A faraway stand-in he is "hunting" so the rat never sees the real him (touch, not sight, is what these tests are about).
func look_away(r: RatScript) -> void:
	var far: Node3D = Node3D.new()
	far.name = "FarAway"
	room.add_child(far)
	far.global_position = Vector3(r.position.x - 500.0, r.position.y, 0.0)
	r.target = far


func test_he_cannot_jump_over_it_in_the_passage() -> void:
	await open_k4()
	var r: RatScript = rat()
	var shelf: LayoutGeometryScript.Placed = plat("k4_loft_shelf")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	r.set_enabled(false)
	await stand_on_loft(shelf.left + 1.0)
	var peak: float = 0.0
	var peak_at: float = 0.0
	var topped: bool = false
	Input.action_press("move_right")
	for round: int in 6:
		Input.action_press("jump")
		for i: int in 30:
			await tree.physics_frame
			if feet_y() - loft.top > peak:
				peak = feet_y() - loft.top
				peak_at = player.global_position.x
			topped = topped or feet_y() > loft.top + 1.0
		Input.action_release("jump")
		await frames(25)
	Input.action_release("move_right")
	var rat_back: float = r.body_size().y
	check(peak < rat_back - 0.12, "under the shelf his feet got %.2f m up, the rat's back is %.2f m: no jump over it, no landing on it" % [peak, rat_back])
	check(peak <= shelf.top - shelf.thickness - loft.top - 0.64 + 0.05, "his feet never get above what the shelf allows (best %.2f m at x %.2f, the shelf %.2f..%.2f)" % [peak, peak_at, shelf.left, shelf.right])
	# From before the passage: a running jump at the shelf's face does not get him on top of it either.
	await stand_on_loft(shelf.left - 3.0)
	var top_peak: float = 0.0
	Input.action_press("move_right")
	for round: int in 4:
		Input.action_press("jump")
		for i: int in 30:
			await tree.physics_frame
			top_peak = maxf(top_peak, feet_y() - loft.top)
		Input.action_release("jump")
		await frames(25)
	Input.action_release("move_right")
	check(top_peak < shelf.top - loft.top and feet_y() < shelf.top - 0.5, "and the shelf's top (%.2f m over the floor) is out of every jump (his best %.2f m)" % [shelf.top - loft.top, top_peak])
	print("      [a2-3] can't jump over it: under the shelf his feet reach %.2f m (the rat's back %.2f m); at the shelf's face %.2f m (its top %.2f m)" % [peak, rat_back, top_peak, shelf.top - loft.top])


func test_walking_into_it_is_a_grab() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.grab_offset = 1
	var shelf: LayoutGeometryScript.Placed = plat("k4_loft_shelf")
	await stand_on_loft(shelf.left - 1.0)
	var before: int = hearts()
	Input.action_press("move_right")
	check(await until(func() -> bool: return r.grabs >= 1, 60 * 20), "he walked into it and it has him: " + describe())
	Input.action_release("move_right")
	check(player.get("held_by") == r, "he is in its jaws (a grab, not a bite)")
	check(r.mode == RatScript.Mode.DRAG or r.mode == RatScript.Mode.CHEW, "dragged (or already in the nest, at its end of the passage)")
	check_eq(r.bites, 0, "no bite")
	check_eq(hearts(), before, "the touch itself costs nothing")
	check_eq(r.squirts, 0, "no sauce yet")


func test_a_stomp_does_nothing_to_it_and_he_bounces_off() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.set_enabled(false)
	for trap: Node in tree.get_nodes_in_group("snap_traps"):
		trap.call("set_enabled", false) # (a2-4: the snap trap lies just right of this spot; a rat walking over it would die in it, that is not what is tested here)
	r.position.x = plat("k4_loft").left + 40.0 # open floor between the trap and the first box (the paper cup stands left of it), no shelf over it
	var got: Array[String] = []
	player.connect("attacked", func(attack: String, reaction: String) -> void: got.append(attack + ":" + reaction))
	teleport(r.position.x, r.position.y + 5.0)
	await frames(2)
	Input.action_press("look_down")
	await frames(2)
	Input.action_release("look_down")
	check(await until(func() -> bool: return got.has("stomp:bounce_off"), 90), "the stomp landed on its back and bounced off: %s %s" % [got, describe()])
	check(r.alive and not r.is_blind() and r.mode == RatScript.Mode.HOME and r.blinds == 0, "it is not stunned, blind or hurt")
	check_eq(hearts(), 14, "no damage either way")
	check(player.get("velocity").y > 0.0 or not player.get("grounded"), "and he went up again (a bounce): " + describe())
	var at: float = r.position.x
	r.set_enabled(true)
	teleport(r.position.x - 30.0, loft_top() + 0.4)
	await frames(60 * 5)
	check(r.mode == RatScript.Mode.HOME and absf(r.position.x - at) > 0.5, "it walks on: no stun (moved %.2f m)" % absf(r.position.x - at))


func test_a_roll_into_it_bounces_off_too() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	var skills: Dictionary = gs.get("skills")
	skills["roll"] = true
	r.set_enabled(false)
	r.position.x = plat("k4_loft").left + 36.0
	var got: Array[String] = []
	player.connect("attacked", func(attack: String, reaction: String) -> void: got.append(attack + ":" + reaction))
	await stand_on_loft(r.position.x - r.half_length() - 2.0)
	Input.action_press("move_right")
	await frames(2)
	await tap("roll")
	check(await until(func() -> bool: return got.has("roll:bounce_off"), 60), "his roll bounced off it: %s %s" % [got, describe()])
	Input.action_release("move_right")
	check(r.alive and not r.is_blind() and r.blinds == 0, "no stun, no blindness")


# --- Sauce blinds it ---------------------------------------------------------------------------------------------------------

## He flicks sauce at its face with the real button: it is held still facing him, he stands 3 m before its nose looking at it.
func flick_it(r: RatScript, nose_gap: float = 3.0, from_left: bool = true) -> bool:
	var skills: Dictionary = gs.get("skills")
	skills["sauce_flick"] = true
	gs.set("sauce", 7)
	r.facing = -1.0 if from_left else 1.0
	r._apply_facing()
	var side: float = -1.0 if from_left else 1.0
	await stand_on_loft(r.position.x + side * (r.half_length() + nose_gap))
	player.set("facing", -side)
	await frames(2)
	var hits: int = r.blinds
	await tap("sauce_attack")
	return await until(func() -> bool: return r.blinds > hits, 60)


func test_a_flick_in_its_face_blinds_it_for_four_seconds_and_a_second_one_renews_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.set_enabled(false)
	check(await flick_it(r), "the flick blinded it: " + describe())
	check(r.alive and r.mode == RatScript.Mode.BLIND and r.blinds == 1, "blind, alive")
	check(r.blind_left > 3.8 and r.blind_left <= 4.0, "for 4.0 s (%.2f left)" % r.blind_left)
	check_eq(gs.get("sauce"), 6, "the flick cost one sauce")
	check((r.get_node("Visual/Flip/Head/EyeSauce") as Node3D).visible, "sauce over its eyes")
	r.set_enabled(true)
	await frames(60 * 2)
	check(absf(r.blind_left - 1.9) < 0.3, "two seconds later about two are left (%.2f)" % r.blind_left)
	r.set_enabled(false) # (held still for the aim: a blind rat wanders)
	check(await flick_it(r), "a second flick hit (he stands before its face again)")
	r.set_enabled(true)
	check_eq(r.blinds, 2, "two hits")
	check(r.blind_left > 3.7, "it is back at 4.0 s, not 6 (%.2f)" % r.blind_left)
	await frames(60 * 4 + 20)
	check(not r.is_blind(), "and it is over four seconds after the last hit")


func test_a_flick_from_behind_does_not_blind_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.set_enabled(false)
	var skills: Dictionary = gs.get("skills")
	skills["sauce_flick"] = true
	gs.set("sauce", 7)
	r.facing = 1.0 # it faces right, away from him
	r._apply_facing()
	await stand_on_loft(r.position.x - r.half_length() - 3.0)
	player.set("facing", 1.0)
	await frames(2)
	await tap("sauce_attack")
	await frames(30)
	check(not r.is_blind() and r.blinds == 0, "sauce on its rump runs off it")


func test_blind_it_does_not_chase_and_he_walks_through_it_unharmed_to_the_hole_and_drops_into_the_arena() -> void:
	await open_k4()
	gs.set("manager_throw_played", true) # (3c-iii-b2a: the manager's hand catches him in the hole; it has its own suite, here only the hole: the throw counts as played)
	var r: RatScript = rat()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	r.set_enabled(false)
	check(await flick_it(r, 4.0), "blinded: " + describe())
	var before: int = hearts()
	r.set_enabled(true)
	Input.action_press("move_right")
	var started: int = frame()
	var through: int = -1
	var arrived: bool = false
	for i: int in 60 * 12:
		await tree.physics_frame
		if through < 0 and player.global_position.x > r.position.x + r.half_length() + 0.5:
			through = frame() - started
		if player.global_position.x > loft.right + 0.5 and player.get("grounded") and feet_y() < loft.top - 5.0:
			arrived = true
			break
		if state() == "dead":
			break
	Input.action_release("move_right")
	check(arrived, "he walked through the blind rat, past its nest and fell through the hole into the arena: " + describe())
	check(through >= 0 and through < 60 * 4, "past its body %.1f s after the flick, inside its 4.0 s" % (float(through) / 60.0))
	check(r.grabs == 0 and r.lunges == 0, "it never grabbed or lunged (%d grabs, %d lunges)" % [r.grabs, r.lunges])
	check(absf(feet_y() - lane.top) < 0.2, "he stands on the arena floor: " + describe())
	check(player.global_position.x > loft.right and player.global_position.x < lane.right, "in the arena, past the loft's last board (x %.2f)" % player.global_position.x)
	check(hearts() >= before - 4 and hearts() > 0, "alive (%d of %d half-hearts: a random snap may have bitten)" % [hearts(), before])
	print("      [a2-3] slipped past: %d half-hearts lost, %d snaps (%d bites), %.1f s past its body, landed x=%.2f" % [before - hearts(), r.snaps, r.bites, float(through) / 60.0, player.global_position.x])


func test_the_hole_is_only_reached_past_the_rat_and_there_is_no_other_way_over_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.set_enabled(false)
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var wall: LayoutGeometryScript.Placed = plat("k4_loft_end")
	check(wall.left > loft.right and wall.top - loft.top > 3.0, "the end wall stands past the hole: no open edge at the loft's end")
	# Walking right from the passage's foot he reaches the hole only through the rat's place.
	await stand_on_loft(plat("k4_loft_shelf").left - 1.0)
	Input.action_press("move_right")
	var crossed_rat: bool = false
	var fell: bool = false
	for i: int in 60 * 20:
		await tree.physics_frame
		crossed_rat = crossed_rat or player.global_position.x > r.position.x
		if feet_y() < loft.top - 3.0:
			fell = true
			break
	Input.action_release("move_right")
	check(fell and crossed_rat, "he fell through the hole after passing the rat's place (the rat was held still): " + describe())


func test_the_blindness_runs_out_and_the_rat_goes_back_to_patrolling() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	check(await flick_it(r, 6.0), "blinded")
	r.set_enabled(true)
	var chased: bool = false
	for i: int in 60 * 6:
		await tree.physics_frame
		if r.is_blind():
			if r.mode == RatScript.Mode.CHASE or r.mode == RatScript.Mode.TELEGRAPH:
				chased = true
	check(not chased, "blind it never chased him")
	check(not r.is_blind() and r.mode != RatScript.Mode.BLIND, "four seconds on it sees again: mode %d" % r.mode)
	check(r.mode == RatScript.Mode.CHASE or r.mode == RatScript.Mode.TELEGRAPH or r.mode == RatScript.Mode.LUNGE or r.mode == RatScript.Mode.RECOVER or r.mode == RatScript.Mode.HOME, "(and hunts or patrols again)")


# --- Pause --------------------------------------------------------------------------------------------------------------

func test_a_paused_world_freezes_the_rat_in_its_chase() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	await stand_on_loft(r.position.x - 14.0)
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


func test_a_paused_world_freezes_a_blind_rat_and_a_squirt() -> void:
	await open_k4()
	var r: RatScript = rat()
	look_away(r)
	r.set_enabled(false)
	check(await flick_it(r, 3.0), "blinded")
	r.set_enabled(true)
	r._squirt(player) # a squirt stands in the room
	var squirt: Node3D = r.last_squirt
	await frames(30)
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	var left: float = r.blind_left
	var snap_t: float = r._snap_t
	var at: Vector3 = r.position
	var age: float = float(squirt.get("age"))
	await frames(300)
	check(r.blind_left == left and r._snap_t == snap_t and r.position == at, "the blind rat's time, its snap clock and its place stand still")
	check_eq(float(squirt.get("age")), age, "so does the squirt")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	await frames(20)
	check(r.blind_left < left, "unpaused, the blindness runs on")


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
	check(r.position.y < loft_top() + 0.3, "the rat stayed on the loft floor (feet %.2f, the floor %.2f)" % [r.position.y, loft_top()])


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


func test_the_dish_on_the_desk_refills_his_sauce_and_keeps_doing_it() -> void:
	await open_k4()
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	var found: Node3D = null
	var todo: Array[Node] = [flow.builder]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		todo.append_array(node.get_children())
		if node.get_script() != null and (node.get_script() as Script).resource_path.ends_with("items/sauce_pool.gd"):
			found = node as Node3D
	check(found != null and found.is_inside_tree(), "the dish is built with the section")
	check(found.global_position.x > desk.left and found.global_position.x < desk.right and absf(found.global_position.y - desk.top) < 0.2, "on the desk (x %.2f of %.2f..%.2f)" % [found.global_position.x, desk.left, desk.right])
	for round: int in 2:
		gs.set("sauce", 0)
		teleport(found.global_position.x, desk.top + 0.4)
		check(await until(func() -> bool: return int(gs.get("sauce")) >= 7, 60 * 6), "round %d: standing in it he is full again (%d)" % [round, int(gs.get("sauce"))])
		teleport(found.global_position.x - 6.0, desk.top + 0.4)
		await frames(30)


# --- A new life ---------------------------------------------------------------------------------------------------------------

func test_a_death_puts_him_back_on_the_steamers_lid_and_builds_a_fresh_rat_in_the_nest() -> void:
	await open_k4()
	var first: RatScript = rat()
	var first_id: int = first.get_instance_id()
	var life: int = first.life
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	# He uses the 찜기 (the kitchen's first respawn point) ...
	await put_on_lid(steamer)
	await tap("look_up")
	await frames(4)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the 찜기 is his respawn point")
	# ... goes down to the rat and blinds it, so it has something of its own to forget.
	first.set_enabled(false)
	first.position.x = first.home.x - 9.0
	check(await flick_it(first, 3.0), "he blinded it")
	first.set_enabled(true)
	var squirted: int = tree.get_nodes_in_group("sauce_squirts").size()
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "and came back")
	await frames(30)
	check(on_lid(steamer), "on the 찜기's lid: " + describe())
	var second: RatScript = rat()
	check(second != null and second.get_instance_id() != first_id, "a new rat was built")
	check(second.life == life + 1, "for the next life (%d -> %d)" % [life, second.life])
	check(absf(second.position.x - second.home.x) < 2.5 and second.mode == RatScript.Mode.HOME and not second.is_blind(), "in the nest, patrolling, not blind: x %.2f (nest %.2f)" % [second.position.x, second.home.x])
	var expect: RandomNumberGenerator = RandomNumberGenerator.new()
	expect.seed = RatScript.seed_for(SEED, second.life)
	check_eq(second.grab_offset, expect.randi_range(0, 1), "its grab pattern is the seed's for this life")
	check(second.held == null and second.bites == 0 and second.blinds == 0 and squirted >= 0, "nothing carried over")


# --- Task 3c-iii-a2-5: the climbing hunter, the guarded hole, the safe desk -------------------------------------------------

## Seconds a chasing rat gets to follow him to his next ledge (data 🟡 of this test: its hop is about 1.2 s, the way over the boxes two or three hops).
const FOLLOW_S: float = 8.0

func cup() -> Node3D:
	return tree.get_first_node_in_group("hiding_cups") as Node3D


## The rat on the loft floor at x, hunting him (what it does about him is what is tested; where it starts is set up).
func rat_hunts_from(x: float) -> void:
	var r: RatScript = rat()
	r.position = Vector3(x, loft_top(), 0.0)
	r.velocity = Vector3.ZERO
	r.target = player
	r.mode = RatScript.Mode.CHASE
	var d: Resource = r.rdef().duplicate()
	d.set("lose_sight_s", 30.0)
	r.def = d


## A jump with real input: jump pressed, `dir` pressed after `delay` frames (so he is over the edge first) and held `walk_frames`, then until he is grounded.
func hop(dir: String, walk_frames: int, delay: int = 18) -> void:
	Input.action_press("jump")
	await frames(delay)
	Input.action_press(dir)
	await frames(walk_frames)
	Input.action_release(dir)
	await frames(maxi(26 - delay - walk_frames, 1))
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(4)


## Walks until his x is within `tol` of x (real input).
func walk_to(x: float, tol: float = 0.15, max_frames: int = 300) -> void:
	for i: int in max_frames:
		var dx: float = x - player.global_position.x
		if absf(dx) <= tol:
			break
		Input.action_press("move_right" if dx > 0.0 else "move_left")
		Input.action_release("move_left" if dx > 0.0 else "move_right")
		await tree.physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	await frames(3)


## Has the rat reached a spot level with `top`, within `reach_x` of him, standing (not in a hop)?
func rat_at_level(top: float, reach_x: float = 9.0) -> bool:
	var r: RatScript = rat()
	return absf(r.position.y - top) < 0.12 and absf(r.position.x - player.global_position.x) < reach_x and not r.is_hopping()


func cup_left_rim_stand(c: Node3D, gap: float = 0.08) -> float:
	return c.global_position.x - float(c.call("rim_width")) * 0.5 - 0.32 - gap


func test_walking_into_the_paper_cup_is_blocked_and_he_can_stand_on_it() -> void:
	await open_k4()
	rat().set_enabled(false)
	var c: Node3D = cup()
	check(c != null and c.is_in_group("hiding_cups"), "the loft has its cup")
	var left: float = c.global_position.x - float(c.call("rim_width")) * 0.5
	await stand_on_loft(left - 0.32 - 0.15) # (the snap trap is further left: his body stays clear of it)
	Input.action_press("move_right")
	await frames(90)
	Input.action_release("move_right")
	check(player.global_position.x <= left - 0.2 and feet_y() < loft_top() + 0.3, "walking into it stops him at its rim (x %.2f, the rim %.2f): %s" % [player.global_position.x, left, describe()])
	await walk_to(cup_left_rim_stand(c), 0.1)
	await hop("move_right", 10)
	check(on_cup(c), "he jumps onto it and stands on its top (feet %.2f m over the floor, the cup %.2f m): %s" % [feet_y() - loft_top(), float(c.call("cup_height")), describe()])


func test_w_beside_the_cup_ducks_him_under_it_and_w_again_comes_out_beside_it() -> void:
	await open_k4()
	rat().set_enabled(false)
	var c: Node3D = cup()
	var left_rim: float = c.global_position.x - float(c.call("rim_width")) * 0.5
	await stand_on_loft(left_rim - 0.32 - 0.1)
	var entry: float = player.global_position.x
	await tap("look_up")
	await frames(4)
	check(bool(c.call("is_hiding")) and player.get("held_by") == c, "W beside it: he is under the cup: " + describe())
	check(absf(player.global_position.x - c.global_position.x) < 0.05, "under its middle")
	await tap("look_up")
	await frames(4)
	check(not bool(c.call("is_hiding")) and player.get("held_by") == null, "W again: out")
	check(player.global_position.x < left_rim and absf(player.global_position.x - entry) < 0.4, "beside it on the side he went in from (x %.2f, in at %.2f)" % [player.global_position.x, entry])
	await stand_on_loft(left_rim - 2.5)
	await tap("look_up")
	await frames(4)
	check(not bool(c.call("is_hiding")), "two metres off it W does nothing")


func test_the_rat_follows_him_up_onto_the_first_box_with_real_hops() -> void:
	await open_k4()
	var r: RatScript = rat()
	var box1: LayoutGeometryScript.Placed = plat("k4_loft_box_1")
	gs.set("hearts", 40)
	await stand_on_loft(box1.left - 0.32 - 0.1)
	rat_hunts_from(box1.right + 6.0) # (it has to come over the boxes to reach him)
	await hop("move_right", 10)
	check(on_top_of("k4_loft_box_1"), "he hops onto the first box (%.2f m up): %s" % [box1.top - loft_top(), describe()])
	var reached: bool = await until(func() -> bool: return rat_at_level(box1.top), int(FOLLOW_S * 60.0) * 2)
	check(reached, "the rat follows onto the first box: rat x %.2f y %.2f over the floor: %s" % [r.position.x, r.position.y - loft_top(), describe()])
	r.set_enabled(false)


func test_the_rat_hops_up_onto_the_cup_when_he_stands_on_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	var c: Node3D = cup()
	var cup_top: float = loft_top() + float(c.call("cup_height"))
	gs.set("hearts", 40)
	await stand_on_loft(cup_left_rim_stand(c))
	rat_hunts_from(c.global_position.x - 9.0) # (on the open floor under the desk: the snap trap lies the other way, where it would kill it)
	await hop("move_right", 10)
	check(on_cup(c), "he stands on the cup: " + describe())
	var up: bool = await until(func() -> bool: return absf(r.position.y - cup_top) < 0.12 and not r.is_hopping() and absf(r.position.x - c.global_position.x) < 0.5 * float(c.call("rim_width")) + 1.5, int(FOLLOW_S * 60.0) * 2)
	check(up, "the rat hops up onto the paper cup and stands on it (rat x %.2f y %.2f over the floor, the cup %.2f m): %s" % [r.position.x, r.position.y - loft_top(), cup_top - loft_top(), describe()])
	r.set_enabled(false)


func test_the_rat_hops_down_off_the_boxes_after_him() -> void:
	await open_k4()
	var r: RatScript = rat()
	var box1: LayoutGeometryScript.Placed = plat("k4_loft_box_1")
	var box2: LayoutGeometryScript.Placed = plat("k4_loft_box_2")
	gs.set("hearts", 40)
	await stand_on_loft(box1.right + 7.0) # (he is on the floor beyond the boxes, in its sight: real input is not needed to be a target)
	rat_hunts_from(box2.left + 1.0)
	r.position.y = box2.top # (it starts on the second box: a set-up, the descent is its own)
	check(await until(func() -> bool: return rat_at_level(loft_top(), 12.0), int(FOLLOW_S * 60.0)), "the rat hops down off the boxes after him: rat x %.2f y %.2f over the floor: %s" % [r.position.x, r.position.y - loft_top(), describe()])
	r.set_enabled(false)


func on_cup(c: Node3D) -> bool:
	return player.get("grounded") and absf(feet_y() - (loft_top() + float(c.call("cup_height")))) < 0.15 and absf(player.global_position.x - c.global_position.x) < float(c.call("rim_width")) * 0.5 + 0.35


func test_climbing_the_binders_onto_the_desk_stops_the_rat_at_the_flame_and_standing_on_it_is_safe() -> void:
	await open_k4()
	var r: RatScript = rat()
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var b1: LayoutGeometryScript.Placed = plat("k4_binder_1")
	gs.set("hearts", 40)
	await stand_on_loft(b1.left - 1.5)
	rat_hunts_from(b1.left + 12.0)
	var arrived: bool = await climb_route(DESK_UP, 60 * 40)
	check(arrived and on_top_of("k4_desk"), "he climbs the binder steps onto the desk with real input: " + describe())
	var before: int = hearts()
	var peak: float = r.position.y
	var on_desk: bool = false
	var near: float = INF
	for i: int in 60 * 20:
		await tree.physics_frame
		peak = maxf(peak, r.position.y)
		near = minf(near, absf(r.position.x - player.global_position.x))
		on_desk = on_desk or (r.position.x > desk.left and r.position.y > desk.top - 0.5)
		if state() == "dead":
			break
	check(not on_desk and peak < desk.top - 2.0, "in 20 s it never climbed the desk (highest feet %.2f m over the loft floor; the desk is %.2f m up)" % [peak - loft.top, desk.top - loft.top])
	check_eq(hearts(), before, "he lost nothing standing on the desk (it came as near as %.1f m)" % near)
	check(r.grabs == 0 and player.get("held_by") == null, "no grab")
	print("      [a2-8] on the desk for 20 s after a real climb: nearest %.1f m, highest rat feet %.2f m over the floor" % [near, peak - loft.top])
	r.set_enabled(false)


func test_the_rat_never_climbs_the_desk_even_with_the_steamer_used() -> void:
	await open_k4()
	var r: RatScript = rat()
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	check(bool(steamer.call("flame_lit")), "the 부르스타 burns")
	await put_on_lid(steamer)
	await tap("look_up")
	await frames(4)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "he used the 찜기")
	check(bool(steamer.call("flame_lit")), "and it still burns after use")
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	var fear: Rect2 = steamer.call("fear_zone") as Rect2
	check(fear.position.x <= desk.left and fear.end.x >= desk.right, "its fear zone covers the desk (%.1f..%.1f against %.1f..%.1f)" % [fear.position.x, fear.end.x, desk.left, desk.right])
	await frames(60 * 20)
	check(r.position.y < loft_top() + 0.3, "the rat stayed on the floor (feet %.2f m over it)" % (r.position.y - loft_top()))


func test_respawning_on_the_lid_is_safe() -> void:
	await open_k4()
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	await put_on_lid(steamer)
	await tap("look_up")
	await frames(4)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the 찜기 is his respawn point")
	var first: RatScript = rat()
	first.set_enabled(false)
	first.position.x = first.home.x - 9.0
	await stand_on_loft(first.position.x - 8.0)
	first.set_enabled(true)
	check(await until(func() -> bool: return first.mode == RatScript.Mode.CHASE or first.mode == RatScript.Mode.TELEGRAPH, 120), "the rat was hunting him")
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "and came back")
	await frames(30)
	check(on_lid(steamer), "on the lid: " + describe())
	var second: RatScript = rat()
	var before: int = hearts()
	var peak: float = -INF
	for i: int in 60 * 20:
		await tree.physics_frame
		peak = maxf(peak, second.position.y)
	check_eq(hearts(), before, "20 s on the lid cost nothing")
	check(on_lid(steamer) and peak < loft_top() + 0.3, "he is still on the lid and the new rat never left the floor (highest feet %.2f m over it)" % (peak - loft_top()))


func test_walking_toward_the_guarded_hole_is_a_grab_and_not_a_way_in() -> void:
	await open_k4()
	var r: RatScript = rat()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	await stand_on_loft(r.hole_center() - r.guard_radius() - 1.5)
	gs.set("hearts", 40)
	Input.action_press("move_right")
	var arrived: bool = false
	for i: int in 60 * 14:
		await tree.physics_frame
		if player.global_position.x > loft.right + 0.5 and feet_y() < loft.top - 5.0:
			arrived = true
			break
		if player.get("held_by") != null or state() == "dead":
			break
	Input.action_release("move_right")
	check(not arrived, "he did not get through the hole past the guard: " + describe())
	check(r.grabs >= 1 or r.lunges >= 1, "it lunged at him (%d lunges, %d grabs)" % [r.lunges, r.grabs])


func test_rolling_toward_the_guarded_hole_does_not_get_him_through_either() -> void:
	await open_k4()
	var r: RatScript = rat()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	await stand_on_loft(r.hole_center() - r.guard_radius() - 1.5)
	gs.set("hearts", 40)
	Input.action_press("move_right")
	var arrived: bool = false
	var held: bool = false
	for i: int in 60 * 14:
		await tree.physics_frame
		if i % 24 == 0:
			Input.action_press("roll")
		elif i % 24 == 3:
			Input.action_release("roll")
		if player.global_position.x > loft.right + 0.5 and feet_y() < loft.top - 5.0:
			arrived = true
			break
		if player.get("held_by") != null:
			held = true
			break
		if state() == "dead":
			break
	Input.action_release("move_right")
	Input.action_release("roll")
	check(not arrived, "rolling in he was not through before the guard had him: " + describe())
	check(held or r.lunges >= 1, "it caught or struck at him (%d lunges, held %s)" % [r.lunges, str(held)])


func test_blinded_away_from_the_nest_he_gets_through_to_the_hole_before_it_is_back() -> void:
	await open_k4()
	var r: RatScript = rat()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var shelf: LayoutGeometryScript.Placed = plat("k4_loft_shelf")
	r.set_enabled(false)
	r.position.x = shelf.left + 4.0
	r.velocity = Vector3.ZERO
	check(await flick_it(r, 3.0), "blinded at the passage's mouth, %.1f m from the hole: %s" % [loft.right - r.position.x, describe()])
	gs.set("hearts", 14)
	var before: int = hearts()
	r.set_enabled(true)
	Input.action_press("move_right")
	var arrived: bool = false
	for i: int in 60 * 14:
		await tree.physics_frame
		if player.global_position.x > loft.right + 0.5 and feet_y() < loft.top - 5.0:
			arrived = true
			break
		if state() == "dead" or player.get("held_by") != null:
			break
	Input.action_release("move_right")
	check(arrived, "he walked through it and on to the hole, which was open, and fell into the arena: " + describe())
	check(r.grabs == 0, "it never grabbed him (%d grabs)" % r.grabs)
	check(hearts() >= before - 2, "at most a bite's worth lost (%d of %d)" % [hearts(), before])

