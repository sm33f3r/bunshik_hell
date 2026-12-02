extends "res://tests/map1_base.gd"
## Task 3c-i-c, real Map 1 scene, REAL input for everything he does (`special` at the objects and the 정수기,
## walking, W at the door): drop an object on the 라면, pin and tear, the death by tear, a drop on nothing, no
## 나트륨, the reset at death, the pinned lash, water on a torn one, a countdown def, the door.
## (Teleports, putting the 라면 somewhere, setting its points, taking other enemies and hazards away and
## refilling hearts or 나트륨 only set a scene up.)

const RamenScript := preload("res://enemies/ramen.gd")
const RamenDefScript := preload("res://enemies/ramen_def.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const DispenserScript := preload("res://items/water_dispenser.gd")
const UsableScript := preload("res://items/usable_object.gd")

const FLAG: String = "ramen1_defeated"
const CUT: String = "ep01_ramen_first_intro"


# --- Helpers ----------------------------------------------------------------------------------------

func ramen() -> RamenScript:
	var found: Array[Node3D] = flow.builder.enemies_in_group("kitchen_front", "ramen")
	return found[0] as RamenScript if not found.is_empty() else null


func heavy(id: String) -> HeavyObjectScript:
	return flow.builder.fixture_nodes["heavy_" + id] as HeavyObjectScript


func dispenser() -> DispenserScript:
	return flow.builder.fixture_nodes["water_dispenser_1"] as DispenserScript


func floor_y() -> float:
	return plat("kitchen_floor").top


func torn_pieces() -> int:
	return tree.get_nodes_in_group("torn_pieces").size()


func quiet() -> void:
	for node: Node in tree.get_nodes_in_group("enemies"):
		var file: String = (node.get_script() as Script).resource_path.get_file()
		if file != "ramen.gd" and node.get("alive"):
			node.call("take_away", 0.0, 0.01)
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])


func setup_fight() -> void:
	await open_dining()
	(gs.get("seen_cutscenes") as Array).append(CUT)
	quiet()
	gs.set("sodium", 6)
	await frames(3)


## Stands him on the floor lane at x.
func place(x: float) -> void:
	teleport(x, floor_y() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Stands him on the last dining table at x.
func place_on_table(x: float) -> void:
	teleport(x, plat("kf_t2").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Sets the 라면 down at x, already after him, not lashing yet.
func put_ramen(x: float) -> void:
	var r: RamenScript = ramen()
	r.cancel_hop()
	r.global_position = Vector3(x, floor_y() + 0.02, 0.0)
	r.velocity = Vector3.ZERO
	r.awake = true
	r.lash_cooldown = 1000.0
	r.reset_physics_interpolation()


## `special` under the shelf object, the 라면 under it too; waits until it has landed.
func drop_shelf(id: String, ramen_there: bool = true) -> void:
	var object: HeavyObjectScript = heavy(id)
	var x: float = object.global_position.x
	await place(x - 1.5)
	if ramen_there:
		put_ramen(x)
		await frames(1)
	check_eq(player.get("special_target"), object, id + " is the thing in reach")
	check_eq(object.highlight, UsableScript.Highlight.BRIGHT, id + " highlighted")
	await tap("special")
	check(object.used, id + " set off: " + describe())
	check(await until(func() -> bool: return object.phase == UsableScript.Phase.SPENT, 150), id + " landed")


func recover() -> void:
	gs.set("hearts", 14)
	await until(func() -> bool: return state() != "hurt" and not player.call("is_invulnerable"), 200)


# --- Pin and tear -----------------------------------------------------------------------------------

func test_the_ttukbaegi_pins_it_then_it_tears_to_two_of_ten_and_is_smaller() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	var whole: float = r.body_height
	await drop_shelf("ttukbaegi")
	var object: HeavyObjectScript = heavy("ttukbaegi")
	check(r.is_pinned(), "pinned")
	check_eq(gs.sodium, 5, "1 나트륨")
	check_eq(object.holding, r, "the object is on it")
	await frames(20)
	check(absf(object.global_position.x - r.global_position.x) < 0.05, "over its middle")
	check(object.global_position.y > floor_y() + 0.3, "on top, not on the floor (%.2f)" % object.global_position.y)
	check(r.get_node("Writhe").visible, "its strands writhe")
	var at: float = r.global_position.x
	var arm: Node3D = r.get_node("Writhe/Arm0")
	var angle: float = arm.rotation.z
	r.lash_cooldown = 0.0
	await recover()
	Input.action_press("move_left")
	await frames(90) # about 8 m away
	Input.action_release("move_left")
	check(absf(r.global_position.x - at) < 0.05, "it cannot chase (moved %.2f)" % (r.global_position.x - at))
	check(arm.rotation.z != angle, "still writhing")
	check_eq(torn_pieces(), 0, "nothing torn yet")
	check(await until(func() -> bool: return not r.is_pinned(), 700), "the pin ends")
	await frames(30)
	check(r.alive, "it got away")
	check_eq(r.current_points, 2, "10 - 8")
	check(r.body_height < whole * 0.5, "smaller (%.2f of %.2f)" % [r.body_height, whole])
	check_eq(torn_pieces(), 1, "the torn part stays")
	var piece: Node3D = tree.get_nodes_in_group("torn_pieces")[0]
	check(piece.find_children("*", "CollisionObject3D", true, false).is_empty(), "no hitbox")
	check(absf(object.global_position.y - floor_y()) < 0.05 and object.holding == null, "the object lies on the floor")
	check(not r.get_node("Writhe").visible, "no more writhing")
	check(r.global_position.x < at - 0.5, "and it comes after him again")


func test_a_spoon_from_the_table_kills_one_at_two_of_ten_with_the_drop_flag_and_flick() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	r.current_points = 2 # as after the 뚝배기
	r.call("_apply_size")
	var spoon: HeavyObjectScript = heavy("spoon")
	var x: float = spoon.global_position.x
	await place_on_table(x + 0.8)
	put_ramen(x)
	r.set_physics_process(false) # with him up on the table it would head for the stairs: it holds still while the spoon falls
	await frames(1)
	check_eq(player.get("special_target"), spoon, "the spoon is the nearest: " + describe())
	var drops: Array = []
	r.drops_rolled.connect(func(d: Array[Dictionary]) -> void: drops.append_array(d))
	check(not gs.call("has_skill", "sauce_flick"), "no flick yet")
	await tap("special")
	await frames(30)
	check(spoon.phase == UsableScript.Phase.MOVING and absf(spoon.global_position.x - x) < 0.01, "straight down")
	check(await until(func() -> bool: return spoon.phase == UsableScript.Phase.SPENT, 180), "it reaches the floor")
	r.set_physics_process(true)
	check(r.is_pinned(), "pinned")
	check(await until(func() -> bool: return not r.alive, 400), "dead when the pin ends")
	check_eq(drops.size(), 1, "one drop")
	check(drops.size() == 1 and drops[0]["kind"] == "natrium" and drops[0]["amount"] == 5, "the larger 나트륨")
	check(gs.call("has_flag", FLAG), "the flag")
	check(gs.call("has_skill", "sauce_flick"), "the flick")
	await frames(3)
	check(flow.ui.toast_visible() and flow.ui.toast_text().begins_with("New skill: Sauce Flick"),
		"the toast: " + flow.ui.toast_text())


# --- Nothing under it, no 나트륨 -------------------------------------------------------------------------

func test_a_drop_with_nothing_under_it_lands_and_pins_nothing_but_costs() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	var home: float = r.global_position.x
	await drop_shelf("pot", false)
	var pot: HeavyObjectScript = heavy("pot")
	check_eq(gs.sodium, 5, "나트륨 spent")
	check(pot.holding == null and not r.is_pinned(), "no pin")
	check(absf(pot.global_position.y - floor_y()) < 0.05 and absf(pot.global_position.z) < 0.01, "on the floor in the lane")
	check_eq(r.current_points, 10, "untouched")
	check(absf(r.global_position.x - home) < 0.1, "it never moved")
	# A harmless solid prop (more in test_heavy_props_run.gd), and it is used up.
	check(pot.is_solid(), "solid")
	await recover()
	var hearts: int = gs.hearts
	await place(pot.global_position.x - 2.0)
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(player.global_position.x < pot.global_position.x, "stopped by it: " + describe())
	check_eq(gs.hearts, hearts, "unhurt")
	await place(pot.global_position.x)
	await tap("special")
	await frames(3)
	check_eq(gs.sodium, 5, "single use")


func test_without_natrium_it_is_dim_and_does_not_drop() -> void:
	await setup_fight()
	gs.set("sodium", 0)
	var bowl: HeavyObjectScript = heavy("steel_bowl")
	var home: Vector3 = bowl.global_position
	await place(bowl.global_position.x)
	check_eq(player.get("special_target"), bowl, "in reach")
	check_eq(bowl.highlight, UsableScript.Highlight.DIM, "dim")
	await tap("special")
	await frames(60)
	check(not bowl.used and bowl.global_position.is_equal_approx(home), "it stays on the shelf")
	# And from the floor the table's things are out of reach.
	await place(heavy("spoon").global_position.x)
	check(player.get("special_target") != heavy("spoon"), "not from under the table")


# --- Reset ------------------------------------------------------------------------------------------

func test_dying_puts_the_objects_and_the_ramen_back() -> void:
	await setup_fight()
	await put_on("kf_t1", 2.0)
	check(await until(func() -> bool: return gs.checkpoint_id == "kitchen_front_start", 60), "checkpoint")
	var home: Vector3 = heavy("ttukbaegi").global_position
	await drop_shelf("ttukbaegi")
	var old: RamenScript = ramen()
	check(await until(func() -> bool: return not old.is_pinned(), 700), "torn")
	await drop_shelf("pot", false)
	check_eq(torn_pieces(), 1, "a torn piece lies there")
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back")
	await frames(6)
	for id: String in ["ttukbaegi", "pot"]:
		check(not heavy(id).used and heavy(id).holding == null, id + ": usable again")
	check(heavy("ttukbaegi").global_position.is_equal_approx(home), "back on the shelf")
	var fresh: RamenScript = ramen()
	check(fresh != old and fresh.alive and fresh.current_points == 10 and not fresh.is_pinned(), "a whole 라면")
	check_eq(torn_pieces(), 0, "no torn piece")


# --- Pinned: only close -----------------------------------------------------------------------------

func test_pinned_it_only_hurts_him_when_he_is_close() -> void:
	await setup_fight()
	await drop_shelf("ttukbaegi")
	var r: RamenScript = ramen()
	await recover()
	await place(r.global_position.x - 3.0) # inside the free lash's 4 m
	await recover()
	r.lash_cooldown = 0.0
	var warned: Array[int] = [0]
	r.lash_warned.connect(func() -> void: warned[0] += 1)
	await frames(180)
	check_eq(gs.hearts, 14, "3 m away: safe")
	check_eq(warned[0], 0, "it does not even try")
	check(r.is_pinned(), "still pinned")
	Input.action_press("move_right")
	await until(func() -> bool: return r.global_position.x - player.global_position.x <= 1.6, 60)
	Input.action_release("move_right")
	check(await until(func() -> bool: return gs.hearts < 14, 150), "close: it hurts him: " + describe())
	check(warned[0] > 0, "with its short lash")


# --- Water on a torn one ------------------------------------------------------------------------------

func test_three_pours_still_kill_a_torn_one() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await drop_shelf("ttukbaegi")
	check(await until(func() -> bool: return not r.is_pinned(), 700), "torn")
	check_eq(r.current_points, 2, "2 / 10")
	var spout: float = dispenser().spout_x
	for pour: int in [1, 2, 3]:
		put_ramen(spout + 15.0) # out of his way between pours
		await until(func() -> bool: return not dispenser().pouring(), 150)
		put_ramen(spout + 15.0)
		await recover()
		await place(spout - 2.5)
		put_ramen(spout)
		await tap("special")
		await frames(4)
		check_eq(dispenser().pours, pour, "pour %d: %s" % [pour, describe()])
		check_eq(r.alive, pour < 3, "after pour %d" % pour)
	check(gs.call("has_flag", FLAG), "the flag")


# --- A countdown def ----------------------------------------------------------------------------------

func test_a_countdown_def_dies_ten_seconds_a_point_after_the_tear() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	var on: RamenDefScript = r.rdef().duplicate() as RamenDefScript
	on.countdown_enabled = true
	r.def = on
	await drop_shelf("ttukbaegi")
	check(await until(func() -> bool: return not r.is_pinned(), 700), "torn")
	check_eq(r.current_points, 2, "2 points")
	await place(dispenser().spout_x - 40.0)
	put_ramen(player.global_position.x - 30.0)
	await frames(1080) # 18 s and the few frames above
	check(r.alive, "alive at about 18 s (%.1f s left)" % r.countdown_left)
	check(await until(func() -> bool: return not r.alive, 180), "dead by 20 s")
	check(gs.call("has_flag", FLAG), "the same death")


# --- The door -----------------------------------------------------------------------------------------

func test_a_pinned_one_does_not_follow_through_the_door() -> void:
	await setup_fight()
	var door: Node3D = flow.builder.door_nodes["kitchen_door"]
	put_ramen(door.global_position.x - 20.0) # it waits in the door's middle
	await frames(3)
	await place(door.global_position.x)
	await until(func() -> bool: return door.get("near"), 60)
	var r: RamenScript = ramen()
	put_ramen(door.global_position.x - 5.0)
	r.receive_attack("heavy_object", 1.0, {"pin_s": 10.0, "pin_points": 1}) # no object hangs this near the door
	await frames(2)
	await tap("look_up")
	await frames(2)
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 180)
	check(player.global_position.x > plat("kitchen_room_floor").left, "he went through: " + describe())
	await frames(150)
	check(not r.in_transit and r.visible and r.is_pinned(), "it stayed")
	check(r.global_position.x < plat("kitchen_floor").right, "on its side of the door")
