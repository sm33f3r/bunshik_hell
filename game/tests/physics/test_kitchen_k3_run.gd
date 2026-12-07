extends "res://tests/map1_base.gd"
## Task 3c-ii-c1 (K3, the stove range, part 1) in the real room, with real input: reaching the range from K2, the knobs
## (stomp and slam), the hot grate, the flame, a pot's boil and cool-down, its handles and hot sides, the steam lift, and
## the whole knob -> boil -> ride sequence up to the hood ledge. A teleport only puts him at the start of a test.

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const RangeScript := preload("res://hazards/stove_range.gd")
const LineScript := preload("res://hazards/kimbab_line.gd")

const SEED: int = 4242


func door() -> WallDoorScript:
	return flow.builder.door_nodes["kitchen_door"] as WallDoorScript


func walk_to(x: float, max_frames: int = 600) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	await until(func() -> bool: return (x - player.global_position.x) * sign_x < 0.2, max_frames)
	Input.action_release(dir)
	await frames(8)


## The kitchen, entered by the door (W), the seed fixed, the earlier hazards and the cook stopped.
func open_k3(seed_value: int = SEED) -> void:
	await open_prompt()
	gs.set("game_seed", seed_value)
	Input.action_press("ui_cancel")
	await frames(2)
	Input.action_release("ui_cancel")
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and on_top_of("dining_1"), 240)
	await frames(10)
	clear_enemies()
	hazards_off(["chopsticks.gd", "toothpick.gd", "giant_foot.gd", "gum_patch.gd"])
	teleport(plat("chair_kf_t2_9").right + 12.0, plat("kitchen_floor").top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(10)
	await walk_to(door().global_position.x)
	await tap("look_up")
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 600)
	await until(func() -> bool: return player.get("grounded"), 90)
	for file: String in ["toothpick.gd", "worker_feet.gd", "chopsticks.gd"]:
		for node: Node3D in hazards_of(file):
			node.call("set_enabled", false)
	for spawner: Node in tree.get_nodes_in_group("ramen_spawners"):
		spawner.set_physics_process(false)
	var cook: LineScript = tree.get_first_node_in_group("kimbab_lines") as LineScript
	if cook != null:
		cook.set_enabled(false)
	await frames(5)


func stove() -> RangeScript:
	return tree.get_first_node_in_group("stove_ranges") as RangeScript


func x_at(cm: float) -> float:
	return stove().left_x + cm * stove().m_per_cm


func top() -> float:
	return plat("k3_range").top


## Puts him on the range top at `cm` and waits until he stands.
func stand_on_range(cm: float) -> void:
	teleport(x_at(cm), top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


func burners_ok() -> bool:
	return stove() != null and stove().burners.size() == 3 and stove().pots.size() == 2 and stove().knobs.size() == 3


## Holds `dir` and jumps once he is past `from_x`; waits until he lands.
func run_jump(dir: String, from_x: float, hold: int = 24) -> void:
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press(dir)
	await until(func() -> bool: return (player.global_position.x - from_x) * sign_x >= 0.0, 300)
	Input.action_press("jump")
	await frames(hold)
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 150)
	Input.action_release(dir)
	await frames(4)


## Jumps, steers toward `target_x` a moment later, lets go of the direction as he comes over it; waits until he lands.
func hop_to(target_x: float, steer_after: int = 6) -> void:
	var dir: String = "move_right" if target_x > player.global_position.x else "move_left"
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press("jump")
	for i: int in 150:
		await tree.physics_frame
		if i == steer_after:
			Input.action_press(dir)
		if i == 24:
			Input.action_release("jump")
		if i >= steer_after and (target_x - player.global_position.x) * sign_x < 0.45:
			Input.action_release(dir)
		if i > 6 and player.get("grounded"):
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await frames(20)


# --- Getting there --------------------------------------------------------------------------------------

func test_he_reaches_the_range_from_the_end_of_k2s_counter() -> void:
	await open_k3()
	check(burners_ok(), "the range is built: 3 burners, 2 pots, 3 knobs")
	var line: LayoutGeometryScript.Placed = plat("k2_counter_line")
	teleport(line.right - 2.0, line.top + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await run_jump("move_right", line.right - 0.5)
	check(player.get("grounded") and player.global_position.x > plat("k3_range").left and feet_y() < top() + 1.0, "on the range: " + describe())


# --- The knobs ------------------------------------------------------------------------------------------

func test_a_stomp_on_a_knob_toggles_its_burner_and_only_that_one() -> void:
	await open_k3()
	var s: RangeScript = stove()
	check(not s.burner_lit("b3") and s.burner_lit("b1") and s.burner_lit("b2"), "starting states: b1 and b2 on, b3 off")
	var knob: Node3D = s.knobs["k_b3"]
	teleport(knob.global_position.x, top() + 2.5)
	await frames(3)
	await tap("look_down")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(10)
	check(s.burner_lit("b3"), "b3 is lit by its knob")
	check(s.burner_lit("b1") and s.burner_lit("b2"), "the others are as they were")


func test_a_slam_next_to_a_knob_toggles_its_burner() -> void:
	await open_k3()
	var s: RangeScript = stove()
	gs.call("unlock_skill", "slam")
	var knob: Node3D = s.knobs["k_b2"]
	teleport(knob.global_position.x + 0.8, top() + 3.0)
	await frames(2)
	await tap("roll")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(20)
	check(not s.burner_lit("b2"), "b2 is out" + " (presses %d): " % knob.presses + describe())
	check(s.burner_lit("b1") and not s.burner_lit("b3"), "the other knobs are far enough: b1 on, b3 off")


# --- The burners ----------------------------------------------------------------------------------------

func test_a_lit_grate_burns_half_a_heart_a_second_and_a_put_out_grate_is_safe() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var burner: Node3D = s.burners["b2"]
	var edge: float = burner.center_x() - burner.grate_half_m() + 0.6 # on the grate, clear of the flame
	teleport(edge, top() + 0.4)
	var before: int = gs.hearts
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(80)
	check_eq(burner.grate_burns, 2, "a burn when he steps on and one a second later")
	check_eq(before - gs.hearts, 2, "two half-hearts: " + describe())
	check_eq(burner.flame_burns, 0, "no flame there")
	s.toggle_burner("b2")
	var safe: int = gs.hearts
	await frames(150)
	check_eq(gs.hearts, safe, "off: the grate is safe: " + describe())


func test_the_flame_costs_a_whole_heart() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var burner: Node3D = s.burners["b2"]
	teleport(burner.center_x(), top() + 0.4)
	var before: int = gs.hearts
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(10)
	check_eq(burner.flame_burns, 1, "the flame burned once")
	check_eq(before - gs.hearts, 2, "a heart (two half-hearts) at once: " + describe())
	check_eq(burner.grate_burns, 0, "the flame's hit replaces the grate's")


# --- The pots -------------------------------------------------------------------------------------------

func test_a_pot_boils_after_its_delay_and_stops_after_its_off_delay() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p3"]
	check(s.pot_boiling("p1"), "p1 stands on a burner that is lit from the start: it boils")
	check(not pot.boiling, "p3 starts cold")
	s.toggle_burner("b3")
	await frames(int(pot.def.heat_up_s * 60.0) - 30)
	check(not pot.boiling, "not yet, just before the delay")
	await frames(60)
	check(pot.boiling, "boiling after %.0f s" % pot.def.heat_up_s)
	s.toggle_burner("b3")
	await frames(int(pot.def.cool_down_s * 60.0) - 30)
	check(pot.boiling, "still boiling just before the off delay")
	await frames(60)
	check(not pot.boiling, "stopped %.0f s after the burner went off" % pot.def.cool_down_s)


func test_a_handle_is_standable_and_the_sides_are_hot_only_while_boiling() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p3"]
	s.toggle_burner("b3")
	await frames(int(pot.def.heat_up_s * 60.0) + 30)
	check(pot.boiling, "p3 boils")
	var before: int = gs.hearts
	teleport(pot.left_x() - pot.handle_length_m() * 0.5, pot.handle_top_y() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(100)
	check(absf(feet_y() - pot.handle_top_y()) < 0.15, "standing on the handle: " + describe())
	check_eq(gs.hearts, before, "no burn on a handle")
	teleport(pot.left_x() - 0.6, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(70)
	check(pot.side_burns >= 1, "the side of a boiling pot burns: " + describe())
	check_eq(before - gs.hearts, pot.side_burns * pot.def.side_half_hearts, "by its half-hearts")
	s.toggle_burner("b3")
	await frames(int(pot.def.cool_down_s * 60.0) + 30)
	check(not pot.boiling, "cooled")
	var cold: int = gs.hearts
	await frames(120)
	check_eq(gs.hearts, cold, "its side is safe once it stopped boiling: " + describe())


# --- The steam ------------------------------------------------------------------------------------------

func test_steam_carries_him_up_burns_half_a_heart_a_second_and_lets_him_steer_out() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	check(pot.boiling, "p1 boils from the start")
	var before: int = gs.hearts
	teleport(pot.center_x(), pot.lid_y() + 0.3)
	await frames(30)
	check(feet_y() > pot.lid_y() + 1.0, "carried up: feet %.2f over the lid %.2f" % [feet_y(), pot.lid_y()])
	check(pot.steam_burns >= 1, "it burns: " + describe())
	check_eq(before - gs.hearts, pot.steam_burns * pot.def.steam_half_hearts, "by its half-hearts")
	var out: float = pot.center_x() - pot.steam_half_width_m() - 1.2
	Input.action_press("move_left")
	await until(func() -> bool: return player.global_position.x < out, 180)
	Input.action_release("move_left")
	check(player.global_position.x < out, "he steered out of the column sideways: " + describe())
	await until(func() -> bool: return player.get("grounded"), 240)
	check(player.get("grounded"), "and came down again: " + describe())


func test_the_whole_way_light_the_burner_wait_for_the_boil_and_ride_the_steam_to_the_hood() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p3"]
	check(not pot.boiling and not s.burner_lit("b3"), "it starts cold and dark")
	# The knob: a stomp on it from above.
	var knob: Node3D = s.knobs["k_b3"]
	teleport(knob.global_position.x, top() + 2.5)
	await frames(3)
	await tap("look_down")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(10)
	check(s.burner_lit("b3"), "the knob lit burner b3: " + describe())
	await until(func() -> bool: return pot.boiling, int((pot.def.heat_up_s + 1.0) * 60.0))
	check(pot.boiling, "and the pot boiled")
	# Up the steps and the handle to the lid, then the steam.
	var steps: Array = s.world_places().filter(func(p: Dictionary) -> bool: return String(p["id"]) == "s3" or String(p["id"]) == "%s_handle_l" % "p3" or String(p["id"]) == "p3_lid")
	var s3: Dictionary = steps[0]
	for p: Dictionary in steps:
		if String(p["id"]) == "s3":
			s3 = p
	teleport(s3.left - 1.0, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	var fx: float = pot.left_x() - pot.handle_length_m() * 0.5
	var step_mid: float = (s3.left + s3.right) * 0.5
	await hop_to(step_mid)
	await hop_to(fx)
	check(absf(feet_y() - pot.handle_top_y()) < 0.2, "on the handle: " + describe())
	await hop_to(pot.center_x() - pot.steam_half_width_m() * 0.5)
	await frames(20)
	# In the column now (or just about to be): hold right until he is up on the hood ledge.
	Input.action_press("move_right")
	await until(func() -> bool: return on_top_of("k3_hood"), 300)
	Input.action_release("move_right")
	check(on_top_of("k3_hood"), "up on the hood ledge: " + describe())


# --- The later 라면 -------------------------------------------------------------------------------------

func test_a_later_ramen_stops_at_a_lit_grate_and_crosses_once_the_knob_puts_it_out() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var burner: Node3D = s.burners["b2"]
	var grate_left: float = burner.center_x() - burner.grate_half_m()
	var grate_right: float = burner.center_x() + burner.grate_half_m()
	check(s.burner_lit("b2"), "b2 is lit")
	(s.knobs["k_b3"] as Node3D).global_position.x += 60.0 # moved out of the way: the 라면 needs room on the far side of the grate
	await frames(2)
	var spawner_node: Node = tree.get_first_node_in_group("ramen_spawners")
	var ramen: Node3D = flow.builder.call("spawn_extra", spawner_node.get("def").get("ramen_scene"), "kitchen_k3",
		Vector3(grate_right + 1.6, top() + 0.2, 0.0), "ramen_later")
	check(ramen != null, "a later 라면 on the range")
	if ramen == null:
		return
	ramen.set("awake", true)
	# He stands left of the knob, on the other side of the lit grate.
	var knob: Node3D = s.knobs["k_b2"]
	teleport(knob.global_position.x - 2.4, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(300)
	check(ramen.get("alive"), "it lives")
	check(ramen.global_position.x > grate_right, "it waits at the lit grate and does not walk onto it: x %.2f, grate %.2f..%.2f" % [ramen.global_position.x, grate_left, grate_right])
	var waited: float = ramen.global_position.x
	await frames(120)
	check(absf(ramen.global_position.x - waited) < 0.3, "and stays there")
	# He puts the burner out: a stomp on its knob.
	teleport(knob.global_position.x, top() + 2.5)
	await frames(3)
	await tap("look_down")
	await until(func() -> bool: return player.get("grounded"), 120)
	check(not s.burner_lit("b2"), "the knob put b2 out: " + describe())
	await until(func() -> bool: return ramen.global_position.x < grate_left, 900)
	check(ramen.global_position.x < grate_left, "it crossed the grate: x %.2f, grate %.2f..%.2f" % [ramen.global_position.x, grate_left, grate_right])
