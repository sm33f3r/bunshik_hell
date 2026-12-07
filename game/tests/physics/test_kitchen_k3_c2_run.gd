extends "res://tests/map1_base.gd"
## Task 3c-ii-c2 (K3 part 2) in the real room, with real input: the frozen tray (solid, slippery, inert), its thaw clock and the
## heat of burner b3, the telegraph and the refreeze, the reactions of the 군만두 and 김말이튀김, the pot tip (a slam on a handle, a
## roll into a side, never a cold pot), the wave, the puddle and its phases, one use per life, and the way on after a tip.
## A teleport only puts him at the start of a test; pieces that a test wants to hit are woken at once and parked (their AI is off,
## their reactions are the real ones). To keep a puddle test short its age is moved on (noted where it is).

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const RangeScript := preload("res://hazards/stove_range.gd")
const LineScript := preload("res://hazards/kimbab_line.gd")
const FriedScript := preload("res://enemies/fried.gd")
const TrayScript := preload("res://hazards/fry_tray.gd")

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


## The kitchen, entered by the door (W), the seed fixed, the earlier hazards and the cook stopped. The tray keeps its pieces.
func open_k3(seed_value: int = SEED) -> void:
	await open_prompt()
	gs.set("game_seed", seed_value)
	Input.action_press("ui_cancel")
	await frames(2)
	Input.action_release("ui_cancel")
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and on_top_of("dining_1"), 240)
	await frames(10)
	for node: Node in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node.get("alive") and (node.get_script() as Script).resource_path.get_file() != "fried.gd":
			node.call("debug_defeat")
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
	for skill: String in ["landing", "stomp", "roll", "slam", "sauce_flick"]:
		gs.call("unlock_skill", skill)
	await frames(5)


func stove() -> RangeScript:
	return tree.get_first_node_in_group("stove_ranges") as RangeScript


func tray() -> TrayScript:
	return stove().tray


func x_at(cm: float) -> float:
	return stove().left_x + cm * stove().m_per_cm


func top() -> float:
	return plat("k3_range").top


func stand_on_range(cm: float) -> void:
	teleport(x_at(cm), top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


## A tray piece woken at once and parked where it is: it stays, its reactions are the real ones.
func wake_parked(piece: FriedScript) -> void:
	tray().set_physics_process(false)
	piece.begin_shake(0.05)
	await until(func() -> bool: return piece.phase == FriedScript.Phase.ALIVE, 60)
	piece.set_physics_process(false)


func move_piece(piece: FriedScript, cm: float) -> void:
	piece.global_position = Vector3(x_at(cm), top() + 0.02, 0.0)
	piece.velocity = Vector3.ZERO
	await frames(2)


func press_knob_from_above(knob_id: String, lift: float = 2.5) -> void:
	var knob: Node3D = stove().knobs[knob_id]
	teleport(knob.global_position.x, top() + lift)
	await frames(3)
	await tap("look_down")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(10)


## Holds `dir` and jumps once he is past `from_x`; waits until he lands.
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


## Over a handle of p1 (`side` +1 right, -1 left), in the air.
func above_handle(pot: Node3D, side: float) -> void:
	var x: float = pot.center_x() + side * (pot.width_m() * 0.5 + pot.handle_length_m() * 0.5)
	teleport(x, pot.handle_top_y() + 2.6)
	await frames(3)


## A slam on the right handle of p1, the way he does it: in the air over it, the roll button. Waits until the pot has gone over.
func slam_the_handle() -> void:
	var pot: Node3D = stove().pots["p1"]
	await above_handle(pot, 1.0)
	await tap("roll")
	await until(func() -> bool: return pot.is_tipped(), 150)
	await frames(40)


## A roll into p1's right side from the gap between it and the step.
func roll_into_the_side() -> void:
	var pot: Node3D = stove().pots["p1"]
	teleport(pot.right_x() + 1.05, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	Input.action_press("move_left")
	await frames(4)
	await tap("roll")
	await frames(30)
	Input.action_release("move_left")
	await frames(10)


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back with full hearts")
	await frames(12)


# --- The tray -------------------------------------------------------------------------------------------

func test_the_tray_has_seven_frozen_pieces_of_the_right_types_and_they_are_inert_solid_and_slippery() -> void:
	await open_k3()
	var t: TrayScript = tray()
	check(t != null and t.pieces.size() == 7, "seven pieces on the tray")
	var ids: Array[String] = []
	for piece: FriedScript in t.pieces:
		ids.append(piece.def.id)
		check(piece.phase == FriedScript.Phase.FROZEN and piece.alive, "%s starts frozen" % piece.name)
	check_eq(ids, ["fried_small", "fried_medium", "fried_small", "fried_large", "fried_small", "fried_medium", "fried_small"] as Array[String], "types in tray order")
	t.set_physics_process(false) # the clock waits: this test is about the ice
	var piece: FriedScript = t.pieces[0]
	teleport(piece.global_position.x, piece.global_position.y + piece.height_m + 2.0)
	await frames(60)
	check(absf(feet_y() - (piece.global_position.y + piece.height_m)) < 0.15, "he stands on top of a frozen piece (it is solid): " + describe())
	check(player.get("slip_left") > 0.0, "and the ice is slippery under him")
	var before: int = gs.hearts
	await frames(90)
	check_eq(gs.hearts, before, "it does not hurt him")
	check(piece.alive and piece.stage == 0, "and he does not hurt it: landing, standing on it: " + str(piece.stage))


func test_the_thaw_takes_20_s_then_a_second_of_shaking_and_the_next_piece_waits() -> void:
	await open_k3()
	var t: TrayScript = tray()
	await stand_on_range(10.0)
	check(t.activated, "the clock runs once he is on the range")
	var start: float = t.progress[0]
	await frames(int((19.0 - start) * 60.0))
	check(t.pieces[0].phase == FriedScript.Phase.FROZEN and t.progress[0] < 20.0, "frozen at %.1f s" % t.progress[0])
	await until(func() -> bool: return t.pieces[0].phase == FriedScript.Phase.SHAKING, 180)
	check(t.pieces[0].phase == FriedScript.Phase.SHAKING and t.progress[0] >= 20.0 and t.progress[0] < 20.3, "it shakes at 20 s: %.2f s" % t.progress[0])
	check(t.pieces[0].is_harmless(), "the telegraph is still inert")
	var shaking_frames: int = 0
	await frames(30)
	check(t.pieces[0].phase == FriedScript.Phase.SHAKING and t.pieces[0].shake_left > 0.3, "half a second later still shaking")
	while t.pieces[0].phase == FriedScript.Phase.SHAKING and shaking_frames < 120:
		await tree.physics_frame
		shaking_frames += 1
	check(t.pieces[0].phase == FriedScript.Phase.ALIVE, "alive")
	check(shaking_frames + 30 >= 57 and shaking_frames + 30 <= 63, "a second of telegraph: %d frames" % (shaking_frames + 30))
	check(t.pieces[1].phase == FriedScript.Phase.FROZEN, "the next piece is still frozen (staggered)")


func test_a_lit_b3_makes_the_thaw_three_times_faster_and_putting_it_out_by_its_knob_slows_it_back() -> void:
	await open_k3()
	var t: TrayScript = tray()
	check(not stove().burner_lit("b3") and t.rate() == 1.0, "b3 starts dark: x1")
	await press_knob_from_above("k_b3")
	check(stove().burner_lit("b3") and t.rate() == 3.0, "its knob lit it: x3")
	var from: float = t.progress[0]
	await frames(120)
	var gained: float = t.progress[0] - from
	check(gained > 5.7 and gained < 6.3, "2 s of real time = 6 s of thaw: %.2f" % gained)
	await press_knob_from_above("k_b3")
	check(not stove().burner_lit("b3") and t.rate() == 1.0, "the knob put it out: back to x1")
	var again: float = t.progress[0]
	await frames(120)
	gained = t.progress[0] - again
	check(gained > 1.8 and gained < 2.2, "2 s = 2 s of thaw: %.2f" % gained)


func test_dying_refreezes_everything_and_resets_the_clocks_and_the_pot() -> void:
	await open_k3()
	await press_knob_from_above("k_b3") # x3: the first piece wakes in about 7 s
	var t: TrayScript = tray()
	await until(func() -> bool: return t.pieces[0].phase == FriedScript.Phase.ALIVE, 700)
	check(t.pieces[0].phase == FriedScript.Phase.ALIVE, "a piece is alive")
	teleport(x_at(240.0), top() + 3.0) # out of its way
	await frames(5)
	await die_and_come_back()
	var fresh: TrayScript = tray()
	check(fresh != null and fresh.pieces.size() == 7, "the tray is built again")
	for piece: FriedScript in fresh.pieces:
		check(piece.alive and piece.phase == FriedScript.Phase.FROZEN, "%s frozen again" % piece.name)
	check(fresh.progress[0] < 5.0 and not fresh.started[0], "the clocks start from zero: %.1f" % fresh.progress[0])
	check(not stove().burner_lit("b3"), "b3 is dark again")


# --- The reactions --------------------------------------------------------------------------------------

## He drops on `piece` and keeps still: every landing on it bounces him and deteriorates it, until it is soggy. Returns the
## number of times it deteriorated and the highest he was thrown.
func bounce_on_it_until_it_is_gone(piece: FriedScript) -> Dictionary:
	var count: Array[int] = [0]
	piece.reacted.connect(func(reaction: String) -> void:
		if reaction == "deteriorate":
			count[0] += 1)
	var best: float = 0.0
	teleport(piece.global_position.x, piece.global_position.y + piece.height_m + 4.0)
	await frames(2)
	for i: int in 1500:
		await tree.physics_frame
		best = maxf(best, player.velocity.y)
		if not piece.alive:
			break
		if player.get("grounded") or player.global_position.y < top() - 1.0:
			teleport(piece.global_position.x, piece.global_position.y + piece.height_m + 3.0) # he drifted off it: back over it
			await frames(2)
	await frames(4)
	return {"hits": count[0], "bounce": best, "alive": piece.alive}


func test_landing_on_each_size_bounces_him_and_deteriorates_it_and_size_sets_how_many_it_takes() -> void:
	await open_k3()
	var expected: Dictionary = {0: 3, 1: 6, 3: 9}
	for index: int in expected:
		var piece: FriedScript = tray().pieces[index]
		await wake_parked(piece)
		await move_piece(piece, 12.0)
		var got: Dictionary = await bounce_on_it_until_it_is_gone(piece)
		check(got["bounce"] > 6.0, "%s: he bounced off it (%.1f m/s up)" % [piece.def.id, got["bounce"]])
		check_eq(got["hits"], expected[index], "%s: %d landings and it is soggy" % [piece.def.id, expected[index]])
		check(not got["alive"] and piece.stage == 3, "%s is gone: soggy" % piece.def.id)
		await stand_on_range(4.0)


func test_stomp_slam_roll_and_sauce_each_deteriorate_it() -> void:
	await open_k3()
	var small: FriedScript = tray().pieces[2]
	await wake_parked(small)
	await move_piece(small, 14.0)
	# Stomp: the look-down button in the air over it.
	teleport(small.global_position.x, small.global_position.y + small.height_m + 2.0)
	await frames(3)
	await tap("look_down")
	await frames(20)
	check_eq(small.stage, 1, "a stomp deteriorated it (fresh -> broken)")
	# Slam: the roll button in the air over it.
	teleport(small.global_position.x, small.global_position.y + small.height_m + 2.4)
	await frames(3)
	await tap("roll")
	await frames(20)
	check_eq(small.stage, 2, "a slam did too (-> crumbling)")
	small.debug_defeat()
	await frames(30)
	# The roll, along the top.
	var other: FriedScript = tray().pieces[4]
	await stand_on_range(3.0)
	await wake_parked(other)
	await move_piece(other, 14.0)
	await frames(20)
	Input.action_press("move_right")
	await frames(4)
	await tap("roll")
	await frames(40)
	Input.action_release("move_right")
	check_eq(other.stage, 1, "a roll into it deteriorated it")
	# The sauce flick, from the left.
	await stand_on_range(3.0)
	var sauce: int = gs.sauce
	Input.action_press("move_right")
	await frames(3)
	Input.action_release("move_right")
	await tap("sauce_attack")
	await frames(60)
	check(gs.sauce < sauce, "the flick was spent")
	check_eq(other.stage, 2, "the sauce deteriorated it too")


func test_touching_a_live_piece_costs_a_heart() -> void:
	await open_k3()
	var piece: FriedScript = tray().pieces[0]
	await wake_parked(piece)
	await move_piece(piece, 14.0)
	await stand_on_range(2.0)
	var before: int = gs.hearts
	Input.action_press("move_right")
	await until(func() -> bool: return gs.hearts < before, 90)
	Input.action_release("move_right")
	check_eq(before - gs.hearts, 2, "one heart (two half-hearts): " + describe())




# --- The pot tip ----------------------------------------------------------------------------------------

func test_a_slam_on_the_handle_tips_the_boiling_pot_and_it_pours_toward_the_tray() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	check(pot.boiling and not pot.is_tipped(), "p1 boils, upright")
	check(s.pots["p3"].def.tippable == false, "p3 (the required steam) is not tippable")
	await slam_the_handle()
	check(pot.is_tipped(), "a slam on its handle tipped it: " + describe())
	check(not pot.boiling and pot.emptied, "the water is out")
	check_eq(s.splashes.size(), 1, "the wave started")
	var splash: Node3D = s.splashes[0]
	check(splash.dir > 0.0 and splash.end_x > pot.center_x(), "toward the tray (right)")
	check(feet_y() < top() + 0.6 and player.get("grounded"), "he is on the lying pot or the top, not hurt by the wave up on the handle: " + describe())


func test_a_roll_into_its_side_tips_it_and_the_wave_hits_him_for_a_heart() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	var before: int = gs.hearts
	await roll_into_the_side()
	check(pot.is_tipped(), "a roll into its side tipped it: " + describe())
	check(gs.hearts <= before - 2, "and the wave hit him for a heart at least (14 -> %d)" % gs.hearts)
	check(s.splashes.size() == 1 and s.splashes[0].wave_hit, "the wave's hit was the one")


func test_a_pot_that_is_not_boiling_does_not_tip() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	await press_knob_from_above("k_b1", 1.5)
	check(not s.burner_lit("b1"), "b1 is out")
	await until(func() -> bool: return not pot.boiling, 400)
	check(not pot.boiling, "and the water has stopped boiling")
	await above_handle(pot, 1.0)
	await tap("roll")
	await frames(60)
	check(not pot.is_tipped() and pot.tip_state == 0, "a slam on its handle does nothing: " + describe())
	await roll_into_the_side()
	check(not pot.is_tipped(), "nor does a roll into its side")
	check(s.splashes.is_empty(), "no wave")


func test_a_slam_by_the_knob_under_a_handle_but_not_at_it_does_not_tip_the_pot() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	var knob: Node3D = s.knobs["k_b1"]
	teleport(knob.global_position.x, top() + 1.5)
	await frames(3)
	await tap("roll")
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(30)
	check(pot.tips_refused >= 1, "the slam reached the handle part but the pot refused it (not at the handle): " + describe())
	check(not pot.is_tipped() and pot.tip_state == 0, "so it is still upright")
	check(not s.burner_lit("b1"), "(the knob took the slam: b1 is out)")

# --- The wave and the puddle ---------------------------------------------------------------------------------

func test_the_wave_kills_every_fried_piece_it_reaches_on_the_tray_and_he_is_safe_up_on_a_handle() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var t: TrayScript = tray()
	await wake_parked(t.pieces[1])
	await wake_parked(t.pieces[3])
	check(t.alive_count() == 2 and t.pieces[0].phase == FriedScript.Phase.FROZEN, "two awake, five frozen")
	await slam_the_handle()
	await until(func() -> bool: return s.splashes.is_empty() == false and s.splashes[0].wave_done, 600)
	await frames(10)
	for piece: FriedScript in t.pieces:
		check(not piece.alive, "%s was killed by the boiling water (%s)" % [piece.name, piece.def.id])
	check(not s.splashes[0].wave_hit, "he, up on the handle when the wave went by, was not hit by it")


func test_the_puddle_hurts_less_as_it_cools_and_is_gone_at_30_s() -> void:
	await open_k3()
	var s: RangeScript = stove()
	await slam_the_handle()
	await until(func() -> bool: return s.splashes.size() == 1 and s.splashes[0].wave_done, 600)
	var splash: Node3D = s.splashes[0]
	await frames(30)
	teleport(x_at(225.0), top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	var windows: Array[Array] = [[1.0, 6.0, 6, 7], [12.0, 6.0, 3, 4], [21.0, 6.0, 2, 3]]
	for window: Array in windows:
		splash.age = window[0] # the puddle's age is moved on to the phase (a real 30 s would be 1800 frames per phase test)
		splash.puddle_clock.reset()
		gs.hearts = 14
		await frames(int(window[1] * 60.0))
		var lost: int = 14 - gs.hearts
		check(lost >= window[2] and lost <= window[3], "age %.0f-%.0f s: %d half-hearts lost in 6 s, expected %d-%d" % [window[0], window[0] + window[1], lost, window[2], window[3]])
	splash.age = 29.0
	gs.hearts = 14
	await frames(120)
	check(s.splashes.is_empty() and not is_instance_valid(splash) or splash.is_queued_for_deletion(), "at 30 s the puddle is gone")
	var after: int = gs.hearts
	await frames(120)
	check_eq(gs.hearts, after, "and nothing burns there any more")
	check(not s.hot_at(x_at(225.0), top(), 0.5), "a 라면 would walk there again")


func test_the_puddle_kills_a_fried_piece_that_enters_it_only_in_the_first_10_s() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var t: TrayScript = tray()
	var early: FriedScript = t.pieces[2]
	var late: FriedScript = t.pieces[6]
	await wake_parked(early)
	await wake_parked(late)
	await slam_the_handle()
	await until(func() -> bool: return s.splashes.size() == 1 and s.splashes[0].wave_done, 600)
	var splash: Node3D = s.splashes[0]
	# The wave already killed what was on the tray; two fresh ones are woken and brought in by hand.
	var a: FriedScript = t.pieces[0]
	var b: FriedScript = t.pieces[4]
	splash.age = 15.0 # nothing is killed while they are put back and woken
	a.reset()
	b.reset()
	await wake_parked(a)
	await wake_parked(b)
	await move_piece(a, 10.0)
	await move_piece(b, 12.0)
	splash.age = 3.0
	a.global_position = Vector3(x_at(160.0), top() + 0.02, 0.0)
	await frames(20)
	check(not a.alive, "a piece that enters the puddle at 3 s is killed")
	splash.age = 12.0
	b.global_position = Vector3(x_at(160.0), top() + 0.02, 0.0)
	await frames(30)
	check(b.alive, "one that enters at 12 s is not")


func test_one_use_per_life_and_a_new_life_puts_the_pot_back_upright_and_full() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	await slam_the_handle()
	check(pot.is_tipped(), "tipped")
	check(not pot.can_tip() and not pot.tip_by("side") and not pot.tip_by("handle"), "it cannot be tipped again")
	await above_handle(pot, 1.0)
	await tap("roll")
	await frames(60)
	check_eq(s.splashes.size(), 1, "a second slam on the spot does not start a second wave")
	await die_and_come_back()
	var fresh: RangeScript = stove()
	var pot2: Node3D = fresh.pots["p1"]
	check(pot2 != pot and not pot2.is_tipped() and pot2.boiling and pot2.can_tip(), "upright, full, boiling and ready")
	check(fresh.splashes.is_empty(), "no puddle")
	check(not fresh.hot_at(x_at(225.0), top(), 0.5), "the top is dry")


func test_the_way_on_works_after_a_tip_over_the_lying_pot_and_up_the_steam_to_the_hood() -> void:
	await open_k3()
	var s: RangeScript = stove()
	var pot: Node3D = s.pots["p1"]
	await roll_into_the_side()
	check(pot.is_tipped(), "p1 is over")
	await until(func() -> bool: return s.splashes.size() == 1 and s.splashes[0].wave_done, 600)
	s.splashes[0].age = 29.5 # the puddle's last half second: the walk is not a test of the puddle
	await frames(60)
	check(s.splashes.is_empty(), "the puddle is gone")
	# Across the lying pot: from the left stretch up the step, onto the pot, down onto the step on its other side.
	var places: Array[Dictionary] = s.world_places()
	var s1: Dictionary = {}
	var s2: Dictionary = {}
	var tipped: Dictionary = {}
	for place: Dictionary in places:
		if place["id"] == "s1":
			s1 = place
		if place["id"] == "s2":
			s2 = place
		if place["id"] == "p1_tipped":
			tipped = place
	check(not tipped.is_empty(), "the lying pot is a place")
	teleport(s1["left"] - 1.0, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	await hop_to((s1["left"] + s1["right"]) * 0.5)
	check(absf(feet_y() - s1["top"]) < 0.2, "on the first step: " + describe())
	await hop_to((tipped["left"] + tipped["right"]) * 0.5)
	check(absf(feet_y() - tipped["top"]) < 0.2, "up on the lying pot: " + describe())
	await walk_to(tipped["right"] - 0.5)
	await hop_to((s2["left"] + s2["right"]) * 0.5)
	check(absf(feet_y() - s2["top"]) < 0.2, "and over it, on the step beyond: " + describe())
	# The required way: knob, boil, steam, hood.
	gs.hearts = 14
	var p3: Node3D = s.pots["p3"]
	await press_knob_from_above("k_b3")
	check(s.burner_lit("b3"), "the knob lit burner b3: " + describe())
	await until(func() -> bool: return p3.boiling, int((p3.def.heat_up_s + 1.0) * 60.0))
	check(p3.boiling, "and p3 boiled")
	var s3: Dictionary = {}
	for place: Dictionary in s.world_places():
		if String(place["id"]) == "s3":
			s3 = place
	teleport(s3["left"] - 1.0, top() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	await hop_to((s3["left"] + s3["right"]) * 0.5)
	await hop_to(p3.left_x() - p3.handle_length_m() * 0.5)
	check(absf(feet_y() - p3.handle_top_y()) < 0.2, "on p3's handle: " + describe())
	await hop_to(p3.center_x() - p3.steam_half_width_m() * 0.5)
	await frames(20)
	Input.action_press("move_right")
	await until(func() -> bool: return on_top_of("k3_hood"), 300)
	Input.action_release("move_right")
	check(on_top_of("k3_hood"), "up on the hood ledge after the tip: " + describe())
