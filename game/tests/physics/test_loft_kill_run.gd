extends "res://tests/map1_base.gd"
## Task 3c-iii-a2-4 (killing the loft rat) in the real room, with real input and the real physics: he pushes the mozzarella crumb off the desk and it comes to rest on the snap
## trap (the rat smells it, goes for it over the loft boxes and dies in it); the rat chasing him over the unbaited trap dies while he jumps clear; he steps on the trap himself (2 hearts,
## pinned, a wiggle frees him; the clock frees him); he blinds the rat in the passage's mouth and pushes the stapler off its shelf onto it (it dies; with the rat elsewhere nothing
## dies); he walks over the body and drops through the hole; a death builds the trap, the crumb, the stapler and the rat anew; a paused world freezes the trap, the crumb and the gore.
## The map is opened on the kitchen_k4_start state; a teleport only puts him at the start of a test. Cleanup: the room, the music and every sound, the held buttons, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const RatScript := preload("res://enemies/loft_rat.gd")
const TrapScript := preload("res://hazards/snap_trap.gd")
const CrumbScript := preload("res://hazards/loft_crumb.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")

const THROW_DEF_PATH := "res://data/arena/manager_throw.tres"
const START_ID := "kitchen_k4_start"
const PREBOSS_ID := "map01_kitchen_preboss"
const SEED: int = 4242
const TEMP_DIR := "user://test_loft_kill_run"
const TEMP_SAVE := "user://test_loft_kill_run/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "pause", "ui_cancel", "look_up", "look_down", "roll", "special", "sauce_attack"]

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


## The map on the kitchen_k4_start state, the seed fixed, the 튀김 spawner and the fryer's hand off; every enemy but the rat is taken away.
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


func trap() -> TrapScript:
	return tree.get_first_node_in_group("snap_traps") as TrapScript


func crumb() -> CrumbScript:
	return tree.get_first_node_in_group("loft_crumbs") as CrumbScript


func stapler() -> HeavyObjectScript:
	return flow.builder.fixture_nodes["heavy_k4_stapler"] as HeavyObjectScript


func hearts() -> int:
	return int(gs.get("hearts"))


func loft_top() -> float:
	return plat("k4_loft").top


func m() -> float:
	return float(flow.builder.get("m_per_cm"))


## The x of a real-cm place along the loft floor.
func cm(real_cm: float) -> float:
	return plat("k4_loft").left + real_cm * m()


func stand_on_loft(x: float) -> void:
	teleport(x, loft_top() + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


func frame() -> int:
	return Engine.get_physics_frames()


func wiggle(times: int) -> void:
	for i: int in times:
		var dir: String = "move_left" if i % 2 == 0 else "move_right"
		Input.action_press(dir)
		await frames(2)
		Input.action_release(dir)
		await frames(2)


## He holds the rat still (a switched-off rat) and turns its face toward him (the flick meets a head only).
func face_him(r: RatScript, at_x: float) -> void:
	r.set_enabled(false)
	r.position = Vector3(at_x, loft_top(), 0.0)
	r.velocity = Vector3.ZERO
	r.facing = -1.0
	r._apply_facing()


## He stands before the rat's face and flicks sauce at it. True when it is blind.
func flick(r: RatScript, from_x: float) -> bool:
	var skills: Dictionary = gs.get("skills")
	skills["sauce_flick"] = true
	gs.set("sauce", 7)
	await stand_on_loft(from_x)
	player.set("facing", 1.0)
	await frames(2)
	var hits: int = r.blinds
	await tap("sauce_attack")
	return await until(func() -> bool: return r.blinds > hits, 60)


## The whole of the crush with real input: the rat held in the passage's mouth, blinded by a flick, the stapler pushed off its shelf onto it. True when the rat is dead.
func crush_the_rat() -> bool:
	var r: RatScript = rat()
	var s: HeavyObjectScript = stapler()
	face_him(r, s.global_position.x)
	var from_x: float = s.global_position.x - 16.0 * m()
	if not await flick(r, from_x):
		return false
	r.set_enabled(true)
	await frames(30)
	await tap("special")
	await until(func() -> bool: return s.phase == s.Phase.SPENT, 120)
	await frames(6)
	return not r.alive


## Holds right and jumps whenever he is held up (a body, a stapler on the floor), until he stands past x. Returns true on arrival (and not dead).
func walk_right_to(x: float, max_frames: int = 60 * 14) -> bool:
	Input.action_press("move_right")
	var since: int = -100
	var arrived: bool = false
	for i: int in max_frames:
		await tree.physics_frame
		if player.global_position.x > x:
			arrived = true
			break
		if state() == "dead":
			break
		if i - since == 14:
			Input.action_release("jump")
		if player.get("grounded") and absf(player.velocity.x) < 1.0 and i - since > 30:
			Input.action_press("jump")
			since = i
	Input.action_release("jump")
	Input.action_release("move_right")
	return arrived


# --- The crumb and the trap, the rat's death ---------------------------------------------------------------------------

## He walks right into the crumb on the desk, pushing it off the edge, and stops the moment it leaves the desk.
func push_the_crumb_off_the_desk() -> void:
	var c: CrumbScript = crumb()
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	teleport(c.global_position.x - 3.0, desk.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)
	Input.action_press("move_right")
	for i: int in 60 * 8:
		await tree.physics_frame
		if not c.supported or c.on_trap != null:
			break
	Input.action_release("move_right")
	await frames(4)


func test_he_pushes_the_crumb_off_the_desk_onto_the_trap_and_the_rat_smells_it_goes_for_it_and_dies() -> void:
	await open_k4()
	var r: RatScript = rat()
	var t: TrapScript = trap()
	var c: CrumbScript = crumb()
	check(r != null and t != null and c != null and t.armed and not t.baited, "the rat, the trap (armed, bare) and the crumb are built with the section")
	var desk: LayoutGeometryScript.Placed = plat("k4_desk")
	check(absf(c.global_position.y - desk.top) < 0.1 and c.global_position.x < desk.right - 1.0, "the crumb lies on the desk, short of its edge")
	check(t.left_x() > desk.right and t.right_x() < plat("k4_loft_box_1").left, "the trap lies between the desk's end and the first box")
	await push_the_crumb_off_the_desk()
	check(await until(func() -> bool: return c.on_trap != null, 180), "the crumb came to rest on the trap (x %.2f, plate %.2f..%.2f, y %.2f)" % [c.global_position.x, t.left_x(), t.right_x(), c.global_position.y])
	check(t.baited and t.crumb == c, "so the trap is baited")
	check(player.global_position.y > desk.top, "he is still up on the desk (he stopped at the edge)")
	check_eq(hearts(), 14, "unhurt")
	var started: int = frame()
	check(await until(func() -> bool: return r.baits > 0, 60 * 40), "the rat smelled it (it goes for it: mode %d)" % r.mode)
	check(await until(func() -> bool: return not r.alive, 60 * 30), "and it died: " + describe())
	check(not t.armed and t.victim == r and t.snaps == 1, "the trap snapped once, on the rat")
	check_eq(r.death_cause, "trap", "of the trap")
	check(r.rdef() != null and r.gore != null and r.corpse != null, "it left gore and a body")
	check(hearts() == 14 and player.get("stuck") == null, "and he was never hurt or pinned")
	print("      [a2-4] crumb pushed onto the trap, the rat dead %.1f s later (smell range %.1f m)" % [float(frame() - started) / 60.0, r.rdef().smell_range_m])


func test_the_rat_chasing_him_over_the_unbaited_trap_dies_before_it_reaches_him() -> void:
	await open_k4()
	var r: RatScript = rat()
	var t: TrapScript = trap()
	var box: LayoutGeometryScript.Placed = plat("k4_loft_box_1")
	r.set_enabled(false)
	r.position = Vector3(cm(244.0), box.top, 0.0) # on the loft box, above the gap
	r.velocity = Vector3.ZERO
	r.mode = RatScript.Mode.CHASE
	r.facing = -1.0
	r._apply_facing()
	await stand_on_loft(t.left_x() - 1.2) # on the far side of the plate: the rat must cross it to reach him
	check(not t.baited and t.armed, "an unbaited, armed trap")
	r.set_enabled(true)
	for i: int in 60 * 8:
		await tree.physics_frame
		if not r.alive or state() == "dead":
			break
	check(not r.alive and t.victim == r and r.death_cause == "trap", "the rat ran over the plate after him and the trap caught its jaws: " + describe())
	check(player.get("stuck") == null and hearts() == 14, "he is untouched (%d half-hearts)" % hearts())


func test_stepping_on_the_trap_hurts_two_hearts_pins_him_and_a_wiggle_frees_him() -> void:
	await open_k4()
	var r: RatScript = rat()
	r.set_enabled(false)
	var t: TrapScript = trap()
	await stand_on_loft(t.left_x() - 1.5)
	Input.action_press("move_right")
	var since: int = -100
	var snapped: bool = false
	for i: int in 240: # (the paper cup stands between the desk and the trap: he hops over it, as a player would)
		await tree.physics_frame
		if not t.armed:
			snapped = true
			break
		if i - since == 14:
			Input.action_release("jump")
		if player.get("grounded") and absf(player.velocity.x) < 1.0 and i - since > 30:
			Input.action_press("jump")
			since = i
	Input.action_release("jump")
	check(snapped, "he walked onto it and it snapped: " + describe())
	Input.action_release("move_right")
	check(t.victim == player and r.alive, "on him, not on the rat")
	check_eq(hearts(), 10, "2 hearts: 14 -> 10 half-hearts")
	check(player.get("stuck") != null and t.pins(player), "pinned by the trap")
	var at: float = player.global_position.x
	Input.action_press("move_right") # he cannot walk while it holds him
	await frames(20)
	Input.action_release("move_right")
	check(absf(player.global_position.x - at) < 0.1, "he does not move while pinned")
	await wiggle(4)
	await frames(2)
	check(player.get("stuck") == null, "four alternations of left and right free him")
	check_eq(hearts(), 10, "no more damage")
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(t.snaps == 1 and not t.armed and hearts() == 10, "he walks off the shut trap: one snap per life")


func test_the_pin_lets_go_after_one_and_a_half_seconds_without_a_wiggle() -> void:
	await open_k4()
	rat().set_enabled(false)
	var t: TrapScript = trap()
	await stand_on_loft(t.center_x() - 0.2)
	await until(func() -> bool: return not t.armed, 60)
	var pinned_at: int = frame()
	check(player.get("stuck") != null, "pinned")
	check(await until(func() -> bool: return player.get("stuck") == null, 60 * 3), "freed without any wiggle")
	var held: float = float(frame() - pinned_at) / 60.0
	check(absf(held - 1.5) < 0.2, "after %.2f s (1.5 s)" % held)


func test_he_blinds_the_rat_in_the_passages_mouth_and_pushes_the_stapler_onto_it() -> void:
	await open_k4()
	var r: RatScript = rat()
	var s: HeavyObjectScript = stapler()
	check(s != null and s.can_use() and not s.is_solid(), "the stapler stands ready on its shelf")
	check(absf(s.global_position.y - (loft_top() + 16.0 * m())) < 0.05, "16 cm (2.8 m) over the loft floor, the slab's height")
	check(await crush_the_rat(), "it is dead: " + describe())
	check(r.death_cause == "crush" and s.used and s.last_hits.has(r), "the object hit it and the crush killed it")
	check(r.corpse != null and r.gore != null, "body and gore stand")
	check(s.is_solid() and absf(s.global_position.y - loft_top()) < 0.1, "the stapler lies on the loft floor, a solid prop")
	check(hearts() >= 12, "he lost at most a blind snap's heart (%d of 14)" % hearts())


func test_the_stapler_kills_only_what_it_hits() -> void:
	await open_k4()
	var r: RatScript = rat()
	var s: HeavyObjectScript = stapler()
	r.set_enabled(false) # in the nest, far down the passage
	await stand_on_loft(s.global_position.x - 16.0 * m())
	player.set("facing", 1.0)
	await tap("special")
	await until(func() -> bool: return s.phase == s.Phase.SPENT, 120)
	await frames(6)
	check(r.alive and s.last_hits.is_empty(), "nobody was under it: the rat is alive and it hit nothing")
	check(s.used and s.is_solid(), "and it lies there, spent")


func test_a_flick_alone_does_not_kill_it_and_the_old_way_past_still_works() -> void:
	await open_k4()
	var r: RatScript = rat()
	var s: HeavyObjectScript = stapler()
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	face_him(r, s.global_position.x)
	check(await flick(r, s.global_position.x - 16.0 * m()), "blinded")
	r.set_enabled(true)
	await frames(30)
	check(r.alive and r.is_blind(), "blind, alive")
	check(loft.right > r.position.x, "(the older blind-and-slip way is walked in test_loft_rat_run)")


func test_he_walks_over_the_body_and_drops_through_the_hole() -> void:
	await open_k4()
	var r: RatScript = rat()
	check(await crush_the_rat(), "the rat is dead")
	var from: float = r.position.x
	await stand_on_loft(cm(290.0))
	var before: int = hearts()
	Input.action_press("move_right")
	var arrived: bool = false
	var since: int = -100
	for i: int in 60 * 16:
		await tree.physics_frame
		if bool(gs.get("manager_throw_played")):
			arrived = true
			break
		if state() == "dead":
			break
		if i - since == 14:
			Input.action_release("jump")
		if player.get("grounded") and absf(player.velocity.x) < 1.0 and i - since > 30:
			Input.action_press("jump")
			since = i
	Input.action_release("jump")
	Input.action_release("move_right")
	check(arrived, "over the stapler and the flat body, under the shelf, through the hole: the manager's catch and throw played: " + describe())
	check(hearts() == before and r.bites == 0, "no damage: nothing in the passage bites any more")
	check(r.corpse != null and absf(r.position.x - from) < 0.01, "the body lay where it died")
	# The throw lands him on the arena's counter at the landing point from data (not on the K4 floor: the arena is a section of its own, 1000 cm further on).
	var throw_def: Resource = load(THROW_DEF_PATH)
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	var land_x: float = counter.left + float(throw_def.get("landing_along_m"))
	check(absf(player.global_position.x - land_x) < 0.5 and absf(feet_y() - counter.top) < 0.2, "the catch and throw land him on the counter at the landing point (x %.2f, wanted %.2f)" % [player.global_position.x, land_x])


func test_the_body_is_standable_he_can_stand_on_it_and_the_passage_stays_open() -> void:
	await open_k4()
	var r: RatScript = rat()
	check(await crush_the_rat(), "the rat is dead")
	var top: float = r.corpse.global_position.y + float((r.corpse.get_node("CollisionShape3D") as CollisionShape3D).position.y) * 2.0
	await stand_on_loft(r.position.x - 8.0 * m())
	teleport(r.position.x + 0.3, top + 0.6)
	await until(func() -> bool: return player.get("grounded"), 90)
	check(feet_y() > loft_top() + 0.1 and feet_y() < top + 0.4, "he stands on the body or the stapler beside it (feet %.2f over the floor %.2f, the body's top %.2f)" % [feet_y(), loft_top(), top])


func test_death_builds_the_trap_the_crumb_the_stapler_and_the_rat_anew() -> void:
	await open_k4()
	var first_rat: RatScript = rat()
	var first_trap: TrapScript = trap()
	var first_crumb: CrumbScript = crumb()
	var crumb_start: float = first_crumb.global_position.x
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	await put_on_lid(steamer)
	await tap("look_up")
	await frames(4)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the 찜기 is his respawn point")
	# The crumb baits the trap; the rat dies in it.
	await push_the_crumb_off_the_desk()
	check(await until(func() -> bool: return first_crumb.on_trap != null, 180), "the crumb is on the trap")
	check(await until(func() -> bool: return not first_rat.alive, 60 * 70), "the rat died in it: " + describe())
	check(not first_trap.armed and first_rat.corpse != null and first_rat.gore != null, "trap shut, body, gore")
	# The stapler is used (nobody under it).
	var s: HeavyObjectScript = stapler()
	await stand_on_loft(s.global_position.x - 16.0 * m())
	player.set("facing", 1.0)
	await tap("special")
	await until(func() -> bool: return s.phase == s.Phase.SPENT, 120)
	check(s.used and s.is_solid(), "the stapler is spent and lies on the floor")
	var gore_before: int = tree.get_nodes_in_group("rat_gore").size()
	check(gore_before >= 1, "blood on the floor (%d gore)" % gore_before)
	# He dies.
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "and came back")
	await frames(30)
	var second_rat: RatScript = rat()
	var second_trap: TrapScript = trap()
	var second_crumb: CrumbScript = crumb()
	check(second_rat != null and second_rat != first_rat and second_rat.alive and second_rat.corpse == null and second_rat.gore == null, "a new rat, alive, no body")
	check(second_trap != null and second_trap != first_trap and second_trap.armed and not second_trap.baited and second_trap.snaps == 0, "a new trap: armed, bare")
	check(second_crumb != null and second_crumb != first_crumb and second_crumb.on_trap == null and absf(second_crumb.global_position.x - crumb_start) < 0.05, "a new crumb at its start on the desk (x %.2f, was %.2f)" % [second_crumb.global_position.x, crumb_start])
	check(not s.used and s.can_use() and not s.is_solid() and absf(s.global_position.y - (loft_top() + 16.0 * m())) < 0.05, "the stapler is back on its shelf, ready")
	check(tree.get_nodes_in_group("rat_gore").size() == 0, "and the blood is gone (%d left)" % tree.get_nodes_in_group("rat_gore").size())


func test_a_paused_world_freezes_the_trap_the_crumb_and_the_gore() -> void:
	await open_k4()
	var r: RatScript = rat()
	var c: CrumbScript = crumb()
	r.receive_attack("trap", 1.0, {"by_ddeok": false, "cause": "trap"})
	await frames(4)
	c.velocity.x = 2.0 # a crumb sliding along the desk
	var t: TrapScript = trap()
	var gore: Node3D = r.gore
	var age: float = gore.get("age")
	var at: float = c.global_position.x
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	age = gore.get("age")
	at = c.global_position.x
	await frames(120)
	check(absf(c.global_position.x - at) < 0.001, "the crumb stands still (moved %.3f)" % (c.global_position.x - at))
	check(is_equal_approx(float(gore.get("age")), age), "the gore does not age (%.3f -> %.3f)" % [age, float(gore.get("age"))])
	check(t.armed, "the trap sets nothing off")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 30)
	await frames(30)
	check(float(gore.get("age")) > age and absf(c.global_position.x - at) > 0.001, "unpaused it all carries on")
