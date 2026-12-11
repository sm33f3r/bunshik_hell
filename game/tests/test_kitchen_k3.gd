extends "res://tests/base_test.gd"
## Task 3c-ii-c1 (K3, the stove range, part 1), fast checks on fresh instances: the layout numbers, the layout checks (lane
## rules, progress graph with the knob -> boil -> steam edge and its negative), the data of burners, pots and knobs, the heat
## clock, the burner and pot logic (no scene needed), the reaction row, the debug start id, and the 라면 keeping off the heat.
## Real input / real physics: physics/test_kitchen_k3_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const RangeDefScript := preload("res://hazards/stove_range_def.gd")
const BurnerScript := preload("res://hazards/stove_burner.gd")
const PotScript := preload("res://hazards/stove_pot.gd")
const KnobScript := preload("res://hazards/stove_knob.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")

const RANGE_DEF_PATH := "res://data/stove/stove_range.tres"

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), _anchor())


func _def() -> RangeDefScript:
	return load(RANGE_DEF_PATH) as RangeDefScript


func _stove_entry(layout: MapLayoutScript) -> Resource:
	for entry: Resource in layout.section("kitchen_k3").spawns:
		if entry.scene != null and entry.scene.resource_path.ends_with("stove_range.tscn"):
			return entry
	return null


## A burner and its pot, built without a scene.
func _burner(id: String, lit: bool) -> BurnerScript:
	var def: Resource = _def().burner(id).duplicate()
	def.start_on = lit
	var b: BurnerScript = BurnerScript.new()
	_nodes.append(b)
	b.setup(def, _m())
	return b


func _pot(burner: BurnerScript, pot_id: String) -> PotScript:
	var p: PotScript = PotScript.new()
	_nodes.append(p)
	p.setup(_def().pots.filter(func(d: Resource) -> bool: return d.id == pot_id)[0], burner, _m())
	return p


## A stand-in for him: a node with a position, a burn() and steam_lift().
class Dummy extends Node3D:
	var burned: int = 0
	var lift: float = 0.0
	var body_half_height: float = 0.34
	var grounded: bool = true

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		return true

	func steam_lift(speed: float) -> void:
		lift = maxf(lift, speed)


func _dummy(x: float, feet_y: float) -> Dummy:
	var d: Dummy = Dummy.new()
	_nodes.append(d)
	d.position = Vector3(x, feet_y + d.body_half_height, 0.0)
	return d


# --- The layout -----------------------------------------------------------------------------------------

func test_k3_follows_k2_and_replaces_its_end_wall() -> void:
	var layout: MapLayoutScript = _layout()
	var ids: Array[String] = []
	for section: Resource in layout.sections:
		ids.append(section.id)
	check_eq(ids.slice(-3, -1), ["kitchen_k2", "kitchen_k3"] as Array[String], "K3 comes after K2")
	check_eq(String(layout.section("kitchen_k2").end_wall_after), "", "K2's temporary end wall is gone")
	check_eq(String(layout.section("kitchen_k3").end_wall_after), "", "K3's moved on to K4 (Task 3c-ii-d)")


func test_the_range_is_85_cm_high_about_60_m_long_and_the_numbers_are_reported() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var floor_lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_floor")
	var k2_floor: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k2_floor")
	var range_p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_range")
	var dining: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "dining_floor")
	var k1: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var height_cm: float = (range_p.top - floor_lane.top) / _m()
	check(absf(height_cm - 85.0) < 1.5, "the range top is 85 cm: %.1f cm" % height_cm)
	var k3_len: float = floor_lane.right - k2_floor.right
	check(k3_len > 50.0 and k3_len < 70.0, "K3 is about 60 m: %.1f m" % k3_len)
	var kitchen: float = floor_lane.right - k1.left
	print("      [K3] the range %.1f m (%.0f cm), K3 lane %.1f m past K2, kitchen K1+K2+K3 %.1f m vs dining room %.2f m (%.0f%%)" % [
		range_p.right - range_p.left, (range_p.right - range_p.left) / _m(), k3_len, kitchen, dining.length(), kitchen / dining.length() * 100.0])
	check_eq(roundi((range_p.right - range_p.left) / _m()), int(_def().length_cm), "the range is as long as its data says")


func test_the_layout_checks_pass_with_the_stove_in() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	check(LayoutGeometryScript.validate(placed, reach, layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, reach, layout)))
	var problems: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(problems.is_empty(), "progress graph: " + str(problems))
	check(ProgressGraphScript.unreachable(layout, placed, reach, {}).is_empty(), "every table of the way through can be got to")


func test_the_stove_passes_the_lane_rules() -> void:
	await tree.process_frame
	var layout: MapLayoutScript = _layout()
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, _placed(), _m(), _data().dims().counter_depth_cm * _m())
	var offenders: Array[String] = LaneRulesScript.offenders(builder, _data().dims().counter_depth_cm * _m())
	check(offenders.is_empty(), "lane rules:\n        " + "\n        ".join(offenders))


func test_the_empty_slots_for_c2_and_c3_are_named_markers() -> void:
	var layout: MapLayoutScript = _layout()
	var ids: Array[String] = []
	for marker: Resource in layout.section("kitchen_k3").markers:
		ids.append(marker.id)
	for id: String in _def().slot_ids:
		check(ids.has(id), "slot " + id)
	check_eq(_def().slot_ids.size(), 6, "six slots: frozen tray, pot-tip splash, utensil rail, order printer, 라볶이 pan, mozzarella bag")


func test_the_debug_start_id_is_accepted_and_is_not_a_real_checkpoint() -> void:
	var layout: MapLayoutScript = _layout()
	var got: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_k3_start"]), layout, true)
	check_eq(got["id"], "kitchen_k3_start", "accepted in a debug build")
	check_eq(DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_k3_start"]), layout, false)["id"], "", "ignored in a release build")
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	flow.layout = layout
	flow.reach = _reach()
	flow.index_layout(_anchor())
	var found: bool = false
	for checkpoint: Resource in flow.get("_checkpoints"):
		if checkpoint.id == "kitchen_k3_start":
			found = true
	check(not found, "the flow does not list it as a checkpoint to reach")
	check(layout.find_checkpoint("kitchen_k3_start").debug_only, "marked debug only")


# --- The progress graph ---------------------------------------------------------------------------------

func test_the_graph_fails_when_the_required_knob_is_removed() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var entry: Resource = _stove_entry(layout)
	check(entry != null, "the K3 spawn is the stove range")
	var probe: Node = entry.scene.instantiate()
	var def: RangeDefScript = probe.get("def").duplicate(true) as RangeDefScript
	probe.free() # the scene is only read for its data
	var keep: Array = def.knobs.filter(func(k: Resource) -> bool: return k.burner_id != "b3")
	def.knobs.assign(keep)
	var problems: Array[String] = ProgressGraphScript.stove_def_problems(layout, _placed(layout), _reach(), def, entry.platform_id,
		LayoutGeometryScript.item_x(_placed(layout), entry, layout))
	check(str(problems).contains("no knob lights burner") and str(problems).contains("b3"), "named: " + str(problems))


func test_the_graph_fails_without_the_steam_the_burner_or_a_reachable_knob() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var entry: Resource = _stove_entry(layout)
	var x: float = LayoutGeometryScript.item_x(placed, entry, layout)
	var no_steam: RangeDefScript = _def().duplicate(true) as RangeDefScript
	for pot: Resource in no_steam.pots:
		pot.steam_top_cm = 1.0
	var out: String = str(ProgressGraphScript.stove_def_problems(layout, placed, _reach(), no_steam, entry.platform_id, x))
	check(out.contains("cannot be reached"), "no steam, no hood: " + out)
	var no_burner: RangeDefScript = _def().duplicate(true) as RangeDefScript
	no_burner.burners.assign(no_burner.burners.filter(func(b: Resource) -> bool: return b.id != "b3"))
	out = str(ProgressGraphScript.stove_def_problems(layout, placed, _reach(), no_burner, entry.platform_id, x))
	check(out.contains("no burner"), "a pot without its burner: " + out)
	var stuck: RangeDefScript = _def().duplicate(true) as RangeDefScript
	for pot: Resource in stuck.pots:
		pot.heat_up_s = INF
	out = str(ProgressGraphScript.stove_def_problems(layout, placed, _reach(), stuck, entry.platform_id, x))
	check(out.contains("finite times"), "a pot that never boils: " + out)


# --- The data -------------------------------------------------------------------------------------------

func test_the_burners_pots_and_knobs_are_data_and_some_burners_start_on() -> void:
	var def: RangeDefScript = _def()
	check_eq(def.burners.size(), 3, "three burners")
	var on: int = 0
	for b: Resource in def.burners:
		on += 1 if b.start_on else 0
	check(on >= 1 and on < def.burners.size(), "some on, some off: %d" % on)
	check_eq(def.pots.size(), 2, "two pots")
	for k: Resource in def.knobs:
		check(def.burner(k.burner_id) != null, "knob %s is linked to a burner in data" % k.id)
	check_eq(def.burner("b1").grate_half_hearts, 1, "the grate is a half-heart")
	check_eq(def.burner("b1").flame_half_hearts, 2, "the flame is a heart")
	check_eq(def.pots[0].heat_up_s, 4.0, "boils 4 s after the burner is lit")
	check_eq(def.pots[0].cool_down_s, 3.0, "stops 3 s after it goes off")
	check_eq(def.pots[0].side_half_hearts, 1, "its side is a half-heart")
	check_eq(def.pots[0].steam_half_hearts, 1, "its steam is a half-heart")
	check(def.pots[0].lift_speed_mps > 0.0 and def.pots[0].steam_top_cm > 0.0, "lift speed and top height are data")


func test_knobs_are_far_enough_apart_that_a_slam_cannot_toggle_two() -> void:
	var def: RangeDefScript = _def()
	var radius: float = load("res://data/player_tuning.tres").slam_radius if ResourceLoader.exists("res://data/player_tuning.tres") else 2.2
	for i: int in def.knobs.size():
		for j: int in range(i + 1, def.knobs.size()):
			var apart: float = absf(def.knobs[i].x_cm - def.knobs[j].x_cm) * _m()
			check(apart > radius * 2.0, "%s and %s are %.1f m apart" % [def.knobs[i].id, def.knobs[j].id, apart])


# --- The logic ------------------------------------------------------------------------------------------

func test_the_heat_clock_ticks_on_entry_and_then_every_interval() -> void:
	var clock: HeatClockScript = HeatClockScript.new()
	check(clock.step(true, 0.1, 1.0), "at once on entry")
	check(not clock.step(true, 0.5, 1.0), "not yet")
	check(clock.step(true, 0.6, 1.0), "a second later")
	check(not clock.step(false, 0.5, 1.0), "nothing outside")
	check(clock.step(true, 0.1, 1.0), "again on a new entry")


func test_the_lit_grate_hurts_a_half_heart_a_second_the_flame_a_heart_and_an_off_grate_nothing() -> void:
	var b: BurnerScript = _burner("b2", true)
	var d: Dummy = _dummy(b.center_x() - b.grate_half_m() + 0.5, b.top_y())
	for i: int in 90:
		b.step_heat(1.0 / 60.0, d)
	check_eq(d.burned, 2, "a half-heart on stepping on and a second later")
	check_eq(b.flame_burns, 0, "no flame there")
	var f: Dummy = _dummy(b.center_x(), b.top_y())
	b.step_heat(1.0 / 60.0, f)
	check_eq(f.burned, 2, "in the flame: a heart, at once")
	check_eq(b.grate_burns, 2, "and the grate did not add to it")
	b.set_lit(false)
	var g: Dummy = _dummy(b.center_x() - 1.0, b.top_y())
	for i: int in 200:
		b.step_heat(1.0 / 60.0, g)
	check_eq(g.burned, 0, "off: the grate is safe")
	var flame_off: Dummy = _dummy(b.center_x(), b.top_y())
	b.step_heat(0.1, flame_off)
	check_eq(flame_off.burned, 0, "and there is no flame")


func test_a_pot_boils_4_s_after_its_burner_is_lit_and_stops_3_s_after_it_is_off() -> void:
	var b: BurnerScript = _burner("b3", false)
	var pot: PotScript = _pot(b, "p3")
	for i: int in 300:
		pot.step_boil(0.01)
	check(not pot.boiling, "a cold burner: no boil")
	b.set_lit(true)
	for i: int in 390:
		pot.step_boil(0.01)
	check(not pot.boiling, "not at 3.9 s")
	for i: int in 20:
		pot.step_boil(0.01)
	check(pot.boiling, "at 4 s")
	b.set_lit(false)
	for i: int in 290:
		pot.step_boil(0.01)
	check(pot.boiling, "still at 2.9 s")
	for i: int in 20:
		pot.step_boil(0.01)
	check(not pot.boiling, "stopped at 3 s")


func test_a_pot_on_a_burner_that_is_lit_at_the_start_begins_boiling() -> void:
	var b: BurnerScript = _burner("b1", true)
	check(_pot(b, "p1").boiling, "p1")
	check(not _pot(_burner("b3", false), "p3").boiling, "and p3 on an off burner does not")


func test_sides_and_steam_burn_only_while_boiling_and_the_steam_lifts() -> void:
	var b: BurnerScript = _burner("b1", true)
	var pot: PotScript = _pot(b, "p1")
	var side: Dummy = _dummy(pot.left_x() - 0.5, pot.base_y())
	pot.step_heat(0.1, side)
	check_eq(side.burned, 1, "a hot side: a half-heart")
	pot.boiling = false
	var cold: Dummy = _dummy(pot.left_x() - 0.5, pot.base_y())
	pot.step_heat(0.1, cold)
	check_eq(cold.burned, 0, "a cold side: nothing")
	var handle: Dummy = _dummy(pot.left_x() - pot.handle_length_m() * 0.5, pot.handle_top_y())
	pot.boiling = true
	pot.step_heat(0.1, handle)
	check_eq(handle.burned, 0, "on a handle: nothing")
	var up: Dummy = _dummy(pot.center_x(), pot.lid_y() + 0.5)
	pot.step_heat(0.1, up)
	check_eq(up.burned, 1, "in the steam: a half-heart")
	check_eq(up.lift, pot.def.lift_speed_mps, "and it lifts at the data's speed")
	var beside: Dummy = _dummy(pot.center_x() + pot.steam_half_width_m() + 1.0, pot.lid_y() + 0.5)
	pot.step_heat(0.1, beside)
	check(beside.burned == 0 and beside.lift == 0.0, "out of the column: no burn, no lift")


func test_the_knob_row_toggles_on_stomp_and_slam_and_absorbs_the_rest() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	for attack: String in [ReactionTableScript.ATTACK_STOMP, ReactionTableScript.ATTACK_SLAM]:
		check_eq(table.lookup_all(attack, "stove_knob")[0]["reaction"], ReactionTableScript.REACTION_TOGGLE, attack + " toggles")
	check_eq(table.lookup_all(ReactionTableScript.ATTACK_ROLL, "stove_knob")[0]["reaction"], ReactionTableScript.REACTION_ABSORB, "a roll does not")
	check_eq(table.lookup_all(ReactionTableScript.ATTACK_LANDING, "stove_knob")[0]["reaction"], ReactionTableScript.REACTION_ABSORB, "nor does landing")


func test_a_knob_press_signals_its_burner() -> void:
	var def: RangeDefScript = _def()
	var knob: KnobScript = KnobScript.new()
	_nodes.append(knob)
	knob.configure(def.knobs[0], _m(), Color.WHITE, Color.ORANGE, Color.GRAY, def.knob_enemy_def, false)
	var got: Array[String] = []
	knob.pressed.connect(func(id: String) -> void: got.append(id))
	var result: Dictionary = knob.receive_attack(ReactionTableScript.ATTACK_STOMP, 1.0)
	check_eq(result["reaction"], ReactionTableScript.REACTION_TOGGLE, "a stomp is a toggle")
	check_eq(got, [def.knobs[0].burner_id] as Array[String], "it names its burner")
	knob.receive_attack(ReactionTableScript.ATTACK_ROLL, 1.0)
	check_eq(got.size(), 1, "a roll does nothing")
	check(knob.alive, "and it stays")


func test_a_debug_only_start_is_the_runs_respawn_but_is_never_saved() -> void:
	var layout: MapLayoutScript = _layout()
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	flow.layout = layout
	flow.reach = _reach()
	flow.index_layout(_anchor())
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	DebugStartScript.apply(gs, flow, "kitchen_k3_start")
	check(gs.debug_only_start, "the run knows it started at a debug-only point")
	var system: Node = load("res://systems/save_system.gd").new()
	_nodes.append(system)
	system.save_path = "user://test_tmp_k3_debug_save.json"
	check(not system.save_game(gs), "saving is refused")
	check(not FileAccess.file_exists(system.save_path), "and nothing is written")
	DebugStartScript.apply(gs, flow, "kitchen_start")
	check(not gs.debug_only_start, "a normal start id is not debug-only")
	gs.reset()
	check(not gs.debug_only_start, "a new game clears it")
