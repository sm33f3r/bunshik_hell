extends "res://tests/base_test.gd"
## Task 3c-ii-b (K2, the kimbab prep table), fast checks on fresh instances: the layout (the counter at 90 cm, both
## ways in, the end wall, the length), the soft-lock check of the line, the cycle's order and seeding, the cook's clogs,
## the mat, the knife and the uncut roll's reaction row. Real input / real physics: physics/test_kitchen_k2_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const LineScript := preload("res://hazards/kimbab_line.gd")
const LineDefScript := preload("res://hazards/kimbab_line_def.gd")
const StationDefScript := preload("res://hazards/kimbab_station_def.gd")
const FeetScript := preload("res://hazards/kimbab_cook_feet.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DdeokScript := preload("res://player/ddeok.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")

const DEF_PATH: String = "res://data/kimbab/kimbab_line.tres"
const DT: float = 1.0 / 60.0
const M: float = 0.17454545
const COUNTER_Y: float = 15.709

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _def() -> LineDefScript:
	return load(DEF_PATH) as LineDefScript


func _copy() -> LineDefScript:
	return _def().duplicate() as LineDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(_layout(), _reach(), anchor)


func _line(seed_value: int = 4242, def: LineDefScript = null, life: int = 0) -> LineScript:
	var line: LineScript = LineScript.new()
	line.def = def if def != null else _def()
	line.m_per_cm = M
	line.setup(0.0, COUNTER_Y, 0.0, -6.98, seed_value, life)
	_nodes.append(line)
	return line


func _player(line: LineScript) -> DdeokScript:
	var state: GameStateScript = GameStateScript.new()
	var player: DdeokScript = DdeokScript.new()
	player.game_state = state
	player.tuning = load("res://data/movement_tuning.tres") as MovementTuningScript
	player.grounded = true
	_nodes.append(state)
	_nodes.append(player)
	line.target_player = player
	return player


func _run(line: LineScript, seconds: float) -> void:
	for i: int in ceili(seconds / DT):
		line.feet.step(DT)
		line.step(DT)


## Steps until `cond`, at most `seconds`.
func _until(line: LineScript, cond: Callable, seconds: float = 60.0) -> bool:
	for i: int in ceili(seconds / DT):
		if cond.call():
			return true
		line.feet.step(DT)
		line.step(DT)
	return cond.call()


## A line standing still (before its first phase) with nothing but the wanted phase to happen.
func _put_on_sheet(line: LineScript, player: DdeokScript) -> void:
	var sheet: Vector2 = line.sheet_span()
	player.position = Vector3((sheet.x + sheet.y) * 0.5, COUNTER_Y + 0.32, 0.0)


# --- The layout --------------------------------------------------------------------------------------

func test_k2_is_a_90_cm_counter_after_table_4_and_60_m_longer_than_k1() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var m: float = _data().m_per_cm()
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var k2: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k2_floor")
	var t4: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t4")
	var landing: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k2_counter_in")
	var counter: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k2_counter_line")
	check(landing != null and counter != null and k2 != null, "the K2 platforms")
	check(absf((counter.top - lane.top) / m - 90.0) < 0.2, "90 cm high: %.2f" % ((counter.top - lane.top) / m))
	check_eq(landing.top, counter.top, "one height")
	check(landing.left > t4.right and landing.left - t4.right < _reach().max_gap(), "a short hop from table 4")
	check(counter.top - t4.top > 0.0 and counter.top - t4.top <= _reach().max_rise("jump"), "a little up: %.2f m" % (counter.top - t4.top))
	check_eq(k2.top, lane.top, "the same floor")
	check(k2.left < lane.right, "the floor goes on without a gap")
	check(absf(k2.right - lane.right - 60.0) < 0.5, "K2 is about 60 m: %.2f" % (k2.right - lane.right))
	var dining: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "dining_floor")
	print("      [K2] K2 %.2f m past K1, K1+K2 %.2f m, dining room %.2f m (%.0f%%)" % [k2.right - lane.right, k2.right - lane.left,
		dining.length(), 100.0 * (k2.right - lane.left) / dining.length()])
	for i: int in range(1, 9):
		check(LayoutGeometryScript.find(placed, "k2_boxes_%d" % i) != null, "box step %d" % i)


func test_k2_passes_the_layout_and_progress_checks_with_both_ways_in() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var wrong: Array[String] = LayoutGeometryScript.validate(placed, reach, layout)
	check(wrong.is_empty(), "layout: " + str(wrong))
	var stuck: Array[String] = ProgressGraphScript.prep_line_problems(layout, placed, reach)
	check(stuck.is_empty(), "prep line: " + str(stuck))
	var all: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(all.is_empty(), "progress: " + str(all))
	check(ProgressGraphScript.unreachable(layout, placed, reach, {}).is_empty(), "everything is reachable")
	for id: String in ["k2_counter_in", "k2_counter_line"]:
		check(ProgressGraphScript.floor_way_up(layout, placed, reach, "k2_floor", id), "up from the floor to " + id)


func test_without_the_boxes_the_floor_has_no_way_up_and_the_check_says_so() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_k2")
	var keep: Array = section.platforms.filter(func(p: Resource) -> bool: return p.id != "k2_boxes")
	section.platforms.assign(keep)
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	var placed: Array[LayoutGeometryScript.Placed] = LayoutGeometryScript.resolve(layout, _reach(), anchor)
	var stuck: Array[String] = ProgressGraphScript.prep_line_problems(layout, placed, _reach())
	check(str(stuck).contains("no way up from the floor"), "named: " + str(stuck))


func test_the_soft_lock_check_names_a_line_that_cannot_be_crossed() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: LineDefScript = _def()
	var tall: float = def.tub_height_cm
	var patch: float = def.patch_width_cm
	var life: float = def.slice_lifetime_s
	def.tub_height_cm = 60.0
	def.patch_width_cm = 60.0
	def.slice_lifetime_s = INF
	var stuck: String = str(ProgressGraphScript.prep_line_problems(layout, placed, _reach()))
	def.tub_height_cm = tall
	def.patch_width_cm = patch
	def.slice_lifetime_s = life
	check(stuck.contains("rice tub"), "too tall: " + stuck)
	check(stuck.contains("too wide"), "too wide")
	check(stuck.contains("no window"), "no window")


# --- The cycle ----------------------------------------------------------------------------------------

func test_the_hands_visit_the_stations_in_the_data_order_and_again() -> void:
	var line: LineScript = _line()
	var def: LineDefScript = _def()
	var want: Array[String] = []
	for station: StationDefScript in def.stations:
		want.append(station.kind)
	check_eq(want, ["rice", "fillings", "mat", "knife", "uncut"] as Array[String], "the data's order, left to right")
	check(_until(line, func() -> bool: return line.cycles >= 2, 150.0), "two cycles")
	check_eq(line.visited.slice(0, 10), want + want, "visited in order, twice")
	for i: int in range(1, line.spans.size()):
		check(line.spans[i].x > line.spans[i - 1].y, "left to right")


func test_the_order_can_be_switched_in_data() -> void:
	var def: LineDefScript = _copy()
	var order: Array[StationDefScript] = [def.stations[1], def.stations[0], def.stations[2], def.stations[4], def.stations[3]]
	def.stations = order
	var line: LineScript = _line(1, def)
	check(_until(line, func() -> bool: return line.cycles >= 1, 90.0), "a cycle")
	check_eq(line.visited.slice(0, 5), ["fillings", "rice", "mat", "uncut", "knife"] as Array[String], "the new order")
	check(line.chops_done == def.chops, "the roll carried past the tray is still chopped: %d" % line.chops_done)
	check(line.station_span("fillings").x < line.station_span("rice").x, "and they stand in that order")


func test_the_same_seed_rolls_the_same_life_and_another_seed_or_life_does_not() -> void:
	var a: LineScript = _line(4242)
	var b: LineScript = _line(4242)
	var c: LineScript = _line(77)
	var d: LineScript = _line(4242, null, 1)
	for line: LineScript in [a, b, c, d]:
		_run(line, 40.0)
	check_eq(a.rolled_durations, b.rolled_durations, "the same seed, the same timings")
	check_eq(a.feet.feet[0].stomps, b.feet.feet[0].stomps, "the same steps")
	check_eq(a.feet.center_x(), b.feet.center_x(), "the same place")
	check(a.rolled_durations != c.rolled_durations, "another seed")
	check(a.rolled_durations != d.rolled_durations, "another life")


# --- The cook's feet ---------------------------------------------------------------------------------

func test_the_clogs_are_there_at_once_at_real_size_and_walk_with_him() -> void:
	var line: LineScript = _line()
	var feet: FeetScript = line.feet
	check_eq(feet.feet.size(), 2, "two clogs, from the start")
	check(absf(feet.width_m() - 20.0 * M) < 0.01 and absf(feet.height_m() - 10.0 * M) < 0.01, "20 x 10 cm")
	check(feet.height_m() < _reach().max_rise("jump"), "he can jump onto one")
	var start: float = feet.center_x()
	check(_until(line, func() -> bool: return line.kind_now() == "mat" and line.phase == LineScript.Phase.MAT_TELEGRAPH), "to the mat")
	check(feet.center_x() > start + 10.0, "the clogs walked there: %.1f -> %.1f" % [start, feet.center_x()])
	check(absf(feet.center_x() - line.stand_x(2)) < 1.0, "under the mat")
	check(feet.feet[0].stomps > 0 and feet.feet[1].stomps > 0, "stride by stride, each clog stomping")
	check(feet.feet[1].offset_x > feet.feet[0].offset_x + feet.width_m(), "never one inside the other")


func test_a_clog_step_lifts_first_and_costs_one_heart_and_a_flat_stun() -> void:
	var line: LineScript = _line()
	line.set_enabled(false)
	var feet: FeetScript = line.feet
	feet.set_enabled(true)
	var player: DdeokScript = _player(line)
	feet.target_player = player
	player.position = Vector3(500.0, 0.32, 0.0)
	var foot: FeetScript.Foot = feet.feet[0]
	check(_until(line, func() -> bool: return foot.phase == FeetScript.Phase.LIFT, 30.0), "it lifts")
	var hearts: int = player.game_state.hearts
	var lifted_for: float = 0.0
	while foot.phase != FeetScript.Phase.STOMP and lifted_for < 5.0:
		feet.step(DT)
		lifted_for += DT
	check(lifted_for >= 0.8, "the telegraph lasts: %.2f s" % lifted_for)
	check_eq(player.game_state.hearts, hearts, "no hurt yet")
	player.position = Vector3(feet.foot_x(foot), 0.32, 0.0)
	while foot.phase == FeetScript.Phase.STOMP:
		player.position = Vector3(feet.foot_x(foot), 0.32, 0.0)
		feet.step(DT)
	check_eq(hearts - player.game_state.hearts, 2, "one heart")


# --- The mat -----------------------------------------------------------------------------------------

func test_on_the_sheet_when_it_rolls_he_is_inside_and_wiggles_out() -> void:
	var line: LineScript = _line()
	var player: DdeokScript = _player(line)
	player.position = Vector3(500.0, COUNTER_Y + 0.32, 0.0)
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_TELEGRAPH), "the telegraph")
	_put_on_sheet(line, player)
	check(player.held_by == null, "nothing yet during the telegraph")
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_PRESS, 5.0), "rolled")
	check_eq(line.captive, player, "inside")
	check_eq(player.held_by, line, "held")
	_run(line, DT)
	check(line.outline_shown(), "his outline shows")
	for i: int in _def().wiggle_required:
		line.wiggle_press(1 if i % 2 == 0 else -1)
	check(line.captive == null and player.held_by == null, "free")
	check_eq(line.wiggle_outs, 1, "once")
	check(absf(player.position.x - line.roll_center().x) > line.roll_length_m() * 0.5, "out of an end")


func test_off_the_sheet_or_high_over_it_he_is_not_rolled() -> void:
	var line: LineScript = _line()
	var player: DdeokScript = _player(line)
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_ROLL), "rolling")
	_put_on_sheet(line, player)
	player.position.y += 2.0
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_PRESS, 3.0), "rolled")
	check(line.captive == null, "jumping over it")


func test_still_inside_at_the_knife_is_death() -> void:
	var line: LineScript = _line()
	var player: DdeokScript = _player(line)
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_ROLL), "rolling")
	_put_on_sheet(line, player)
	check(_until(line, func() -> bool: return line.captive != null, 3.0), "inside")
	check(_until(line, func() -> bool: return line.times_sliced > 0, 20.0), "the knife comes down")
	check(player.game_state.is_dead(), "dead (sliced_kills)")
	check(player.held_by == null, "let go")
	check_eq(line.chops_done, 1, "at the first chop")


func test_with_sliced_kills_off_it_is_two_hearts_and_spat_onto_the_floor() -> void:
	var def: LineDefScript = _copy()
	def.sliced_kills = false
	var line: LineScript = _line(4242, def)
	var player: DdeokScript = _player(line)
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.MAT_ROLL), "rolling")
	_put_on_sheet(line, player)
	check(_until(line, func() -> bool: return line.captive != null, 3.0), "inside")
	var hearts: int = player.game_state.hearts
	check(_until(line, func() -> bool: return line.times_sliced > 0, 20.0), "the knife")
	check_eq(hearts - player.game_state.hearts, 4, "two hearts")
	check(_until(line, func() -> bool: return not line.spitting(), 3.0), "spat")
	check(player.held_by == null, "free")
	check(absf(player.position.y - 0.37) < 0.05, "on the floor lane: %.2f" % player.position.y)
	check(absf(player.position.x - line.feet.center_x()) > line.feet.half_pair_m(), "beside the clogs")


# --- The knife ---------------------------------------------------------------------------------------

func test_each_chop_is_shadowed_first_and_a_hit_is_two_hearts() -> void:
	var line: LineScript = _line()
	var player: DdeokScript = _player(line)
	player.position = Vector3(500.0, COUNTER_Y + 0.32, 0.0)
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.KNIFE_CHOP), "chopping")
	var warned: float = 0.0
	var before: int = line.chops_done
	player.position = Vector3(line.chop_x(0), COUNTER_Y + 0.32, 0.0)
	var hearts: int = player.game_state.hearts
	while line.chops_done == before and warned < 3.0:
		if line.shadow_shown():
			warned += DT
		line.step(DT)
		player.position = Vector3(line.chop_x(0), player.position.y, 0.0)
	check(warned >= _def().knife_warn_s, "the shadow warned for %.2f s" % warned)
	check_eq(hearts - player.game_state.hearts, 4, "two hearts")


func test_the_cut_slices_are_platforms_for_their_lifetime_then_swept() -> void:
	var line: LineScript = _line()
	check(_until(line, func() -> bool: return line.phase == LineScript.Phase.KNIFE_LINGER), "all cut")
	check_eq(line.slices.size(), _def().chops, "a slice per chop")
	for slice: StaticBody3D in line.slices:
		check(slice.get_node_or_null("CollisionShape3D") != null, "solid")
	var lasted: float = 0.0
	while not line.slices.is_empty() and lasted < 20.0:
		_run(line, DT)
		lasted += DT
	var def: LineDefScript = _def()
	check(lasted >= def.slice_lifetime_s - 0.05 and lasted <= def.slice_lifetime_s + def.sweep_s + 0.1, "gone after %.2f s" % lasted)


# --- The uncut roll -----------------------------------------------------------------------------------

func test_the_uncut_roll_is_seeded_and_chance_zero_or_one_is_obeyed() -> void:
	var never: LineDefScript = _copy()
	never.uncut_chance = 0.0
	var a: LineScript = _line(4242, never)
	_run(a, 90.0)
	check_eq(a.uncut_wakes, 0, "never")
	var always: LineDefScript = _copy()
	always.uncut_chance = 1.0
	var b: LineScript = _line(4242, always)
	check(_until(b, func() -> bool: return b.uncut_wakes > 0, 60.0), "always: at the first knife work")
	check(b.uncut_roll != null and b.uncut_roll.direction < 0.0, "charging back toward the knife")
	check(not b.tray_has_roll, "the tray is empty")


func test_the_uncut_rolls_row_of_the_reaction_table() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	var want: Dictionary = {"stab": "break_line", "roll": "absorb", "landing": "bounce_off", "stomp": "damage",
		"slam": "damage", "heavy_object": "kill", "foot": "kill", "water": "absorb", "sauce": "damage"}
	for attack: String in want:
		var entry: Dictionary = table.entries["uncut_roll"][attack]
		check_eq(String(entry["reaction"]), String(want[attack]), attack)
	var roll: Resource = load("res://data/enemies/kimbab_roll.tres")
	check_eq(roll.material, "uncut_roll", "its material")
	check_eq(roll.contact_damage_half_hearts, 2, "one heart")


func test_every_value_of_the_line_is_in_data() -> void:
	var def: LineDefScript = _def()
	check_eq(def.strips.size(), 5, "five fillings")
	var effects: Dictionary = {}
	for strip: Resource in def.strips:
		effects[strip.name] = strip.effect
	check_eq(effects, {"단무지": "springy", "시금치": "slippery", "햄": "none", "계란": "none", "우엉": "none"}, "which does what")
	check(def.sliced_kills, "death by default")
	check_eq(def.stick.timeout_s, 10.0, "the rice lets go after 10 s")
	check_eq(def.clog.damage_half_hearts, 2, "a step is one heart")
	check_eq(def.knife_damage_half_hearts, 4, "the knife two")
