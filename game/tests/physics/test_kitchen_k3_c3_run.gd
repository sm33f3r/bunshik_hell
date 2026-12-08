extends "res://tests/map1_base.gd"
## Task 3c-ii-c3 (K3 part 3) in the real room, with real input: the utensil rail (the swing that carries him, the loose hook, the strainer
## net, the tongs' telegraph, grab and wiggle), the order printer and its slips (range, sag, tear, the cap, the DDEOK tokens and the
## pay-once rule across a death), the mozzarella heads and the pan. A teleport only puts him at the start of a test; what happens after
## is real physics and real input. The save is a temporary one (the player's own save is never touched).

const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const RangeScript := preload("res://hazards/stove_range.gd")
const LineScript := preload("res://hazards/kimbab_line.gd")
const UtensilScript := preload("res://hazards/utensil.gd")
const SlipScript := preload("res://hazards/printed_slip.gd")
const PrinterScript := preload("res://hazards/message_printer.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const MessagePickerScript := preload("res://systems/message_picker.gd")

const SEED: int = 4242
const TEMP_DIR := "user://test_tmp_c3_run"

var _saves: SaveSystemScript = null


func after_each() -> void:
	await super()
	MessagePickerScript.forget_session()
	if _saves != null:
		DirAccess.remove_absolute(_saves.save_path)
		DirAccess.remove_absolute(TEMP_DIR)
		_saves.free()
		_saves = null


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
	# The frozen tray is not under test: its clock waits.
	stove().tray.set_physics_process(false)
	await frames(5)


func stove() -> RangeScript:
	return tree.get_first_node_in_group("stove_ranges") as RangeScript


func x_at(cm: float) -> float:
	return stove().left_x + cm * stove().m_per_cm


func hood_top() -> float:
	return plat("k3_hood").top


func utensil(utensil_id: String) -> UtensilScript:
	return stove().rail.utensil(utensil_id)


func printer() -> PrinterScript:
	return stove().printer


## A temporary save for the printer to write into (never the player's own slot).
func use_temp_save() -> SaveSystemScript:
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	_saves = SaveSystemScript.new()
	_saves.save_path = TEMP_DIR + "/slot.json"
	printer().save_system = _saves
	return _saves


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back with full hearts")
	await frames(12)


## On the hood, at `cm` from the range's left end.
func stand_on_hood(cm: float) -> void:
	teleport(x_at(cm), hood_top() + 0.5)
	await frames(2)
	await until(func() -> bool: return player.get("grounded"), 120)
	await frames(6)


## Over a utensil's surface and dropped on it, walking in from the left so that he lands with some speed (`input` "" = straight down).
func drop_onto(u: UtensilScript, input: String = "move_right", lift: float = 1.2) -> void:
	var at: Vector3 = u.surface_point()
	teleport(at.x - (0.9 if input != "" else 0.0), at.y + lift)
	if input != "":
		Input.action_press(input)
	await until(func() -> bool: return u.standing, 90)
	if input != "":
		Input.action_release(input)
	await frames(2)


# --- The room ---------------------------------------------------------------------------------------------------

func test_the_hood_things_are_built_in_the_real_room_and_the_lane_rules_pass() -> void:
	await open_k3()
	var s: RangeScript = stove()
	check(s.rail != null and s.rail.utensils.size() == 4, "the rail with four utensils")
	check(s.printer != null and s.rabokki != null and s.mozzarella != null, "the printer, the pan and the bag")
	var hood: LayoutGeometryScript.Placed = plat("k3_hood")
	for u: UtensilScript in s.rail.utensils:
		var height: float = u.surface_point().y - hood.top
		check(height > 0.6 and height < 2.0, "%s hangs %.2f m over the hood top" % [u.def.id, height])
		check(u.global_position.x > hood.left and u.global_position.x < hood.right, "%s hangs over the hood" % u.def.id)
	# The lane rules on the whole real room: other things in it (the workers' parts) are not this task's; none of the offenders may be under the range.
	var lane: float = float(flow.builder.get("depth_m"))
	var offenders: Array[String] = LaneRulesScript.offenders(flow.builder, lane)
	var mine: Array[String] = offenders.filter(func(line: String) -> bool: return line.contains("STOVE_RANGE"))
	check(mine.is_empty(), "no offender under the range:\n        " + "\n        ".join(mine))
	for scenery: Node3D in [s.rabokki, s.mozzarella, s.printer]:
		for mesh: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
			if scenery == s.printer and mesh.get_parent() != s.printer:
				continue # the slips are platforms in the lane
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(box.end.z <= -lane * 0.5 + 0.001, "%s/%s stands behind the lane" % [scenery.name, mesh.name])
	check(s.burner_lit("b1") and s.pots.has("p3"), "the stove of c1 is as it was")


# --- The utensils -------------------------------------------------------------------------------------------------

func test_landing_on_the_ladle_sets_it_swinging_and_the_swing_carries_him() -> void:
	await open_k3()
	var ladle: UtensilScript = utensil("ladle")
	await drop_onto(ladle)
	check(player.get("grounded"), "he stands in the bowl: " + describe())
	var start_x: float = player.global_position.x
	await frames(30)
	check(absf(ladle.angle) > 0.05 or absf(ladle.omega) > 0.2, "it swings (%.2f rad, %.2f rad/s)" % [ladle.angle, ladle.omega])
	var farthest: float = 0.0
	for i: int in 120:
		await tree.physics_frame
		farthest = maxf(farthest, absf(player.global_position.x - start_x))
	check(farthest > 0.8, "the swing carried him %.2f m with no input of his own" % farthest)
	check(ladle.standing or player.get("grounded"), "and he is still in the bowl: " + describe())


## A full jump (held), straight up: how far sideways he gets in the first half second.
func jump_and_measure() -> float:
	var start_x: float = player.global_position.x
	Input.action_press("jump")
	var far: float = 0.0
	for i: int in 30:
		await tree.physics_frame
		if i == 14:
			Input.action_release("jump")
		far = maxf(far, absf(player.global_position.x - start_x))
	Input.action_release("jump")
	return far


func test_jumping_off_a_swinging_ladle_goes_further_than_jumping_off_the_still_floor() -> void:
	await open_k3()
	var ladle: UtensilScript = utensil("ladle")
	# From rest: straight up off the hood, no input.
	await stand_on_hood(ladle.def.hook_x_cm - 40.0)
	var rest_far: float = await jump_and_measure()
	await until(func() -> bool: return player.get("grounded"), 120)
	# Swinging: kick it, wait for the fastest moment (the bottom of the swing), and jump straight up with no input.
	await drop_onto(ladle, "")
	ladle.omega = 1.3
	await until(func() -> bool: return absf(ladle.angle) < 0.12 and absf(ladle.omega) > 0.9 and player.get("grounded"), 240)
	var carried: float = player.get_platform_velocity().x
	var swing_far: float = await jump_and_measure()
	check(absf(carried) > 1.5, "the bowl was moving at %.1f m/s" % carried)
	check(swing_far > rest_far + 1.5, "from the swing he went %.2f m sideways, from the still floor %.2f m" % [swing_far, rest_far])


func test_the_loose_hook_drops_the_flipper_about_a_second_and_a_half_after_he_lands_and_it_lies_there_as_a_prop() -> void:
	await open_k3()
	var flipper: UtensilScript = utensil("flipper")
	check(flipper.def.loose and not utensil("ladle").def.loose, "the flipper is the loose one")
	await drop_onto(flipper, "")
	var stood_frames: int = 0
	while not flipper.is_fallen() and stood_frames < 240:
		await tree.physics_frame
		stood_frames += 1
	var seconds: float = float(stood_frames) / 60.0
	check(flipper.is_fallen(), "it let go")
	check(seconds > 1.2 and seconds < 1.9, "about 1.5 s after he landed: %.2f s" % seconds)
	check(await until(func() -> bool: return flipper.fall_state == UtensilScript.Fall.RESTING, 180), "it came to rest")
	var rest_surface: float = flipper.surface_point().y
	check(absf(rest_surface - (hood_top() + flipper._foot_below_surface())) < 0.1, "on the hood: its surface %.2f m over the hood top" % (rest_surface - hood_top()))
	check(await until(func() -> bool: return player.get("grounded"), 120), "he landed too")
	await frames(10)
	# It is solid: he can stand on it, and it hurts nothing.
	var hearts: int = gs.hearts
	teleport(flipper.surface_point().x, rest_surface + 1.0)
	check(await until(func() -> bool: return player.get("grounded"), 90), "he drops on the lying flipper")
	await frames(10)
	check(absf(feet_y() - rest_surface) < 0.15, "and stands on it: " + describe())
	check_eq(gs.hearts, hearts, "it did not hurt him")
	# A new life hangs it back on its hook.
	await die_and_come_back()
	check(not utensil("flipper").is_fallen(), "a new life: it hangs on its hook again")


func test_the_strainer_catches_him_he_sinks_slowly_and_has_to_jump_out_without_damage() -> void:
	await open_k3()
	var strainer: UtensilScript = utensil("strainer")
	var hearts: int = gs.hearts
	var rim_top: float = strainer.surface_point().y
	teleport(strainer.global_position.x, rim_top + 1.2)
	var slowest: float = 0.0
	var in_net_frames: int = 0
	for i: int in 240:
		await tree.physics_frame
		if strainer.in_net:
			in_net_frames += 1
			slowest = minf(slowest, player.velocity.y)
		if player.get("grounded"):
			break
	check(in_net_frames > 10, "he sank for %d frames (slowly)" % in_net_frames)
	check(slowest > -strainer.def.sink_speed_mps - 1.0, "never fell faster than %.2f m/s in the net" % slowest)
	check(player.get("grounded") and feet_y() < rim_top - 0.2, "he is at the bottom of the basket: " + describe())
	Input.action_press("move_right") # the sides hold him in
	await frames(60)
	Input.action_release("move_right")
	check(absf(player.global_position.x - strainer.global_position.x) < strainer.surface_half_width() + 0.5, "he cannot walk out: " + describe())
	Input.action_press("jump") # a full jump, held
	var out_high: float = -INF
	for i: int in 40:
		await tree.physics_frame
		out_high = maxf(out_high, feet_y())
		if i == 20:
			Input.action_release("jump")
	Input.action_release("jump")
	check(out_high > rim_top, "a jump gets him out over the rim (%.2f over %.2f)" % [out_high, rim_top])
	check_eq(gs.hearts, hearts, "no damage")


func test_the_tongs_telegraph_grab_him_without_damage_and_wiggling_frees_him() -> void:
	await open_k3()
	var tongs: UtensilScript = utensil("tongs")
	var hearts: int = gs.hearts
	tongs.release("lost") # whatever it was doing before the test: open, resting
	tongs.tongs_state = UtensilScript.Tongs.OPEN
	tongs.tongs_clock = 0.0
	tongs.rearm_left = 99.0
	var jaw: Vector3 = tongs.surface_point()
	teleport(jaw.x, jaw.y + 0.8)
	await frames(2) # grounded still says the old life for a frame
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)
	check(absf(feet_y() - jaw.y) < 0.2, "he stands on the lower jaw: " + describe())
	tongs.tongs_clock = tongs.def.open_s - 0.2
	tongs.rearm_left = 0.0
	await until(func() -> bool: return tongs.tongs_state == UtensilScript.Tongs.TELEGRAPH, 60)
	check_eq(tongs.tongs_state, UtensilScript.Tongs.TELEGRAPH, "the telegraph comes first")
	check(not tongs.held, "it has not shut yet")
	check(await until(func() -> bool: return tongs.held, 120), "then it snaps shut on him")
	check_eq(player.get("held_by"), tongs, "he is held by the tongs")
	# Wiggle left and right (real input): four alternations free him.
	var presses: int = 0
	while tongs.held and presses < 12:
		await tap("move_left" if presses % 2 == 0 else "move_right")
		await frames(2)
		presses += 1
	check(not tongs.held, "wiggling freed him after %d presses" % presses)
	check(presses >= 4 and presses <= 6, "four alternations (+- the first press)")
	check_eq(player.get("held_by"), null, "he is free")
	check_eq(gs.hearts, hearts, "no damage")
	# Not wiggling: it lets go by itself.
	await frames(70)
	teleport(jaw.x, jaw.y + 0.8)
	await frames(2) # grounded still says the old life for a frame
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)
	tongs.tongs_clock = tongs.def.open_s - 0.1
	tongs.rearm_left = 0.0
	check(await until(func() -> bool: return tongs.held, 150), "it caught him again")
	check(await until(func() -> bool: return not tongs.held, int((tongs.def.hold_max_s + 1.0) * 60.0)), "and let go after its time")
	check_eq(gs.hearts, hearts, "still no damage")
	# A new life: the jaws are open and hold nobody.
	await die_and_come_back()
	var fresh: UtensilScript = utensil("tongs")
	check(not fresh.held and fresh.tongs_state == UtensilScript.Tongs.OPEN, "a new life: the tongs are open")


# --- The printer --------------------------------------------------------------------------------------------------

func test_it_prints_only_in_range_with_a_card_and_never_more_than_three_hang() -> void:
	await open_k3()
	var p: PrinterScript = printer()
	check(p.pool != null and p.pool.line_count() == 50, "its pool is the 50 approved lines")
	teleport(x_at(40.0), plat("k3_range").top + 0.5) # on the range, far from the printer
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(500)
	check_eq(p.print_count, 0, "nothing printed while he is far away")
	await stand_on_hood(p.def.x_cm - 40.0)
	var beeps: Array[int] = [0]
	p.beeped.connect(func() -> void: beeps[0] += 1)
	check(await until(func() -> bool: return p.print_count >= 1, 240), "it prints once he is near")
	check_eq(beeps[0], 1, "with a beep")
	check(p.card != null and p.card.is_showing(), "and the card is up")
	check_eq(p.card.shown_text(), p.slips[0].text, "with the text of the slip")
	await frames(190)
	check(not p.card.is_showing(), "the card goes after about 3 s")
	var most: int = 0
	for i: int in 1500:
		await tree.physics_frame
		most = maxi(most, p.hanging_count())
	check(most <= p.def.max_hanging, "never more than three hang (%d)" % most)
	check(p.print_count >= 4, "it kept printing every few seconds (%d)" % p.print_count)


## A fresh slip of `category` for the printer's picker (the debug switch), with the others cleared away.
func print_one(category: String, want_token: bool = false, not_line: String = "") -> SlipScript:
	var p: PrinterScript = printer()
	p.picker.forced_category = category
	p.timer_s = 1000.0 # the clock is out of the way: this test prints by hand
	for slip: SlipScript in p.slips.duplicate():
		slip.tear_off()
		slip.step(10.0)
	for i: int in 80:
		var slip: SlipScript = p.print_slip()
		if slip == null:
			return null
		if (not want_token or slip.token_active) and slip.line_id != not_line:
			return slip
		slip.tear_off()
		slip.step(10.0)
	return null


func test_a_slip_sags_under_him_and_tears_about_three_seconds_after_he_lands() -> void:
	await open_k3()
	var p: PrinterScript = printer()
	p.beep_enabled = false
	var slip: SlipScript = print_one("A")
	check(slip != null, "a slip")
	await frames(40) # printed in
	teleport(slip.global_position.x, slip.global_position.y + 1.2)
	await until(func() -> bool: return slip.standing, 90)
	check(slip.standing, "he lands on it: " + describe())
	var landed_frames: int = 0
	var sag_at_one_second: float = 0.0
	while slip.phase == SlipScript.Phase.HANGING and landed_frames < 400:
		await tree.physics_frame
		landed_frames += 1
		if landed_frames == 60:
			sag_at_one_second = slip.sag
	check(sag_at_one_second > 0.2, "it sagged under his weight (%.2f m after 1 s)" % sag_at_one_second)
	var seconds: float = float(landed_frames) / 60.0
	check(seconds > 2.7 and seconds < 3.4, "it tore about 3 s after he landed (%.2f s)" % seconds)
	check(await until(func() -> bool: return not player.get("grounded"), 20), "and he falls with it")
	check(await until(func() -> bool: return player.get("grounded"), 120), "down to the hood")
	check(absf(feet_y() - hood_top()) < 0.2, "on the hood again: " + describe())


func test_a_slip_nobody_lands_on_drops_after_about_eight_seconds() -> void:
	await open_k3()
	var p: PrinterScript = printer()
	p.beep_enabled = false
	var slip: SlipScript = print_one("A")
	var frames_hanging: int = 0
	while slip.phase != SlipScript.Phase.FALLING and frames_hanging < 700:
		await tree.physics_frame
		frames_hanging += 1
	var seconds: float = float(frames_hanging) / 60.0
	check(seconds > 7.8 and seconds < 8.3, "it dropped after %.2f s" % seconds)


func test_a_ddeok_slip_pays_one_on_touch_saves_and_the_same_line_never_pays_twice_even_after_a_death() -> void:
	await open_k3()
	var saves: SaveSystemScript = use_temp_save()
	var p: PrinterScript = printer()
	p.beep_enabled = false
	var ddeok_before: int = gs.ddeok
	var slip: SlipScript = print_one("C", true)
	check(slip != null and slip.token_active, "a C slip with a DDEOK token")
	var line: String = slip.line_id
	await frames(40)
	teleport(slip.global_position.x, slip.global_position.y + 1.2)
	await until(func() -> bool: return slip.standing, 90)
	await frames(4)
	check_eq(gs.ddeok, ddeok_before + 1, "touching it paid one DDEOK")
	check(gs.is_reward_paid(line), "%s is marked paid" % line)
	check(not slip.token_active, "the token is gone from the slip")
	check(FileAccess.file_exists(saves.save_path), "and the game was saved")
	var reloaded: Node = (load("res://systems/game_state.gd") as GDScript).new()
	check(saves.load_game(reloaded) and reloaded.ddeok == ddeok_before + 1 and reloaded.is_reward_paid(line), "the save holds it")
	reloaded.free()
	# After a death, a new life builds a new printer: the same line shows no token and pays nothing.
	await die_and_come_back()
	var again: PrinterScript = printer()
	again.beep_enabled = false
	again.save_system = saves
	var found: SlipScript = null
	again.picker.forced_category = "C"
	again.timer_s = 1000.0
	for i: int in 120:
		var candidate: SlipScript = again.print_slip()
		if candidate == null:
			break
		if candidate.line_id == line:
			found = candidate
			break
		candidate.tear_off()
		candidate.step(10.0)
	check(found != null, "%s came up again in the new life" % line)
	if found != null:
		check(not found.token_active, "and it shows no token")
		await frames(40)
		teleport(found.global_position.x, found.global_position.y + 1.2)
		await until(func() -> bool: return found.standing, 90)
		await frames(4)
		check_eq(gs.ddeok, ddeok_before + 1, "standing on it pays nothing")
	# An A slip pays nothing either.
	var plain: SlipScript = print_one("A")
	await frames(40)
	teleport(plain.global_position.x, plain.global_position.y + 1.2)
	await until(func() -> bool: return plain.standing, 90)
	await frames(4)
	check_eq(gs.ddeok, ddeok_before + 1, "a non-reward slip pays nothing")


# --- Scenery --------------------------------------------------------------------------------------------------

func test_the_mozzarella_bag_forms_a_head_and_the_pan_bubbles_in_the_real_room() -> void:
	await open_k3()
	var bag: Node3D = stove().mozzarella
	var pan: Node3D = stove().rabokki
	var t0: float = pan.time_s
	var formed_before: int = bag.history.size()
	check(await until(func() -> bool: return bag.history.size() > formed_before, int(bag.def.form_interval_max_s * 60.0) + 60), "a head formed within 12 s")
	check(bag.is_head_shown(), "it is out of the cheese")
	check(pan.time_s > t0 + 3.0 or bag.history.size() > 0, "the pan has been bubbling")
	var t1: float = pan.time_s
	await frames(120)
	check(absf((pan.time_s - t1) - 2.0) < 0.1, "the pan's clock runs with the game (%.2f s in 2 s)" % (pan.time_s - t1))
	check(await until(func() -> bool: return not bag.is_head_shown(), 300), "and the head sinks back")
	check(not (bag.current_variant as String).is_empty(), "it was the %s head" % bag.current_variant)


func test_he_can_walk_the_whole_hood_under_the_rail_and_past_the_scenery() -> void:
	await open_k3()
	var hood: LayoutGeometryScript.Placed = plat("k3_hood")
	await stand_on_hood(stove().def.hood_left_cm + 8.0)
	stove().printer.set_physics_process(false)
	Input.action_press("move_right")
	var end_x: float = hood.right - 1.5
	await until(func() -> bool: return player.global_position.x >= end_x, 900)
	Input.action_release("move_right")
	check(player.global_position.x >= end_x, "he walked the whole hood to its far end (%.1f of %.1f): %s" % [player.global_position.x, end_x, describe()])
	check(player.get("grounded") and absf(feet_y() - hood.top) < 0.2, "on the hood the whole way: " + describe())
