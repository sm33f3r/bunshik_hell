extends "res://tests/base_test.gd"
## Task 3c-i-c, fast checks (no physics): the heavy object defs and where they stand, the pin and tear
## arithmetic on a fresh 라면, the countdown switch, size from body points, and the toast in en / ko.
## The real-input versions are in tests/physics/test_heavy_objects_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const RamenScript := preload("res://enemies/ramen.gd")
const RamenDefScript := preload("res://enemies/ramen_def.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const ActionGlyphsScript := preload("res://systems/action_glyphs.gd")

const RAMEN_SCENE: String = "res://enemies/ramen.tscn"
const DEF_PATH: String = "res://data/enemies/ramen_first.tres"
const FLAG: String = "ramen1_defeated"
## id, pin_points
const OBJECTS: Array = [["ttukbaegi", 8], ["pot", 6], ["steel_bowl", 4], ["ladle", 3], ["spoon", 2], ["chopsticks", 1]]
const SHELF: Array[String] = ["ttukbaegi", "pot", "steel_bowl"]

var _nodes: Array[Object] = []


func after_each() -> void:
	TranslationServer.set_locale("en")
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _def(id: String) -> EnvSpecialDefScript:
	return load("res://data/env_specials/heavy_%s.tres" % id) as EnvSpecialDefScript


func _rdef() -> RamenDefScript:
	return load(DEF_PATH) as RamenDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	return LayoutGeometryScript.resolve(_layout(), _reach(), {"left": d.next_table_min_x, "right": d.next_table_max_x,
		"top": d.next_table_top_y, "thickness": d.dims().next_table_thickness_cm * d.m_per_cm()})


func _lane_depth() -> float:
	return _data().dims().counter_depth_cm * _data().m_per_cm()


func _ramen(def: RamenDefScript = null) -> RamenScript:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var ramen: RamenScript = (load(RAMEN_SCENE) as PackedScene).instantiate() as RamenScript
	_nodes.append(ramen)
	if def != null:
		ramen.def = def
	ramen.game_state = gs
	ramen.m_per_cm = _data().m_per_cm()
	ramen.setup()
	return ramen


func _drop_on(ramen: RamenScript, id: String) -> void:
	var def: EnvSpecialDefScript = _def(id)
	ramen.receive_attack("heavy_object", 1.0, {"pin_s": def.pin_s(), "pin_points": def.pin_points})


## Pins it with the object and runs the pin out.
func _tear_with(ramen: RamenScript, id: String) -> void:
	_drop_on(ramen, id)
	ramen.tick_status(_def(id).pin_s() + 0.01)


# --- Defs --------------------------------------------------------------------------------------------

func test_the_six_defs_and_their_values() -> void:
	var last_time: float = INF
	for pair: Array in OBJECTS:
		var d: EnvSpecialDefScript = _def(pair[0])
		check_eq(d.id, "heavy_" + str(pair[0]), "id")
		check(d.is_heavy_object(), "%s: a heavy object" % pair[0])
		check_eq(d.natrium_cost, 1, "%s: 1 나트륨" % pair[0])
		check_eq(d.pin_points, pair[1], "%s: pin_points" % pair[0])
		check(d.pin_time_s > 0.0 and d.pin_s() == d.pin_time_s, "%s: pins by its own time" % pair[0])
		check(d.pin_time_s < last_time, "%s: fewer points, shorter pin (%.1f s)" % [pair[0], d.pin_time_s])
		last_time = d.pin_time_s
	var pot_small: EnvSpecialDefScript = load("res://data/env_specials/pot_small.tres")
	check_eq(pot_small.pin_s(), 3.0, "the test room's pots still pin by size")


func test_the_ramen_numbers_and_the_countdown_is_off() -> void:
	var d: RamenDefScript = _rdef()
	check_eq(d.body_points, 10, "10 body points")
	check(d.min_size_scale > 0.0 and d.min_size_scale < 1.0, "a smallest size")
	check(d.pinned_lash_range_m < d.lash_range_m, "pinned: a short lash")
	check(not d.countdown_enabled, "no countdown for the first one")
	check_eq(d.countdown_max_points, 5, "from 5 points")
	check_eq(d.countdown_s_per_point, 10.0, "10 s a point")


func test_countdown_arithmetic_off_and_on() -> void:
	for points: int in range(0, 11):
		check_eq(_rdef().countdown_s(points), -1.0, "off: %d points" % points)
	var on: RamenDefScript = _rdef().duplicate() as RamenDefScript
	on.countdown_enabled = true
	check_eq(on.countdown_s(6), -1.0, "6 points: not yet")
	check_eq(on.countdown_s(5), 50.0, "5 points: 50 s")
	check_eq(on.countdown_s(2), 20.0, "2 points: 20 s")


func test_a_countdown_def_dies_when_the_time_is_up_and_the_first_one_never_does() -> void:
	var on: RamenDefScript = _rdef().duplicate() as RamenDefScript
	on.countdown_enabled = true
	var r: RamenScript = _ramen(on)
	check_eq(r.countdown_left, -1.0, "10 points: not counting")
	_tear_with(r, "ttukbaegi")
	check_eq(r.countdown_left, 20.0, "2 points: 20 s")
	r.tick_status(19.9)
	check(r.alive, "alive at 19.9 s")
	r.tick_status(0.2)
	check(not r.alive, "dead at 20 s")
	check(r.game_state.has_flag(FLAG) and r.game_state.has_skill("sauce_flick"), "the same death")
	check_eq(r.last_drops.size(), 1, "and drop")
	var later: RamenScript = _ramen(on)
	_tear_with(later, "pot") # 4 points: 40 s
	later.tick_status(35.0)
	_tear_with(later, "chopsticks") # 3 points would be 30 s, but it only had about 2
	check(later.countdown_left <= 5.0, "a later tear never adds time: %.1f" % later.countdown_left)
	var first: RamenScript = _ramen()
	_tear_with(first, "ttukbaegi")
	first.tick_status(1000.0)
	check(first.alive, "ramen_first never counts down")


# --- Tear arithmetic --------------------------------------------------------------------------------

func test_ten_minus_eight_leaves_two_and_three_minus_four_dies() -> void:
	var r: RamenScript = _ramen()
	_drop_on(r, "ttukbaegi")
	check(r.is_pinned() and r.current_points == 10, "pinned, nothing torn yet")
	r.tick_status(_def("ttukbaegi").pin_s() - 0.1)
	check(r.is_pinned() and r.current_points == 10, "still pinned just before the end")
	r.tick_status(0.2)
	check(not r.is_pinned() and r.alive, "free")
	check_eq(r.current_points, 2, "10 - 8")
	check(r.pin_points_held == 0, "nothing held")
	var other: RamenScript = _ramen()
	other.current_points = 3
	_tear_with(other, "steel_bowl")
	check(not other.alive, "3 - 4: dead")
	check(other.game_state.has_flag(FLAG), "the flag")
	check(other.game_state.has_skill("sauce_flick") and other.first_defeat, "the flick")
	check_eq(other.last_drops[0]["amount"], _rdef().drops[0].amount, "the drop")
	var exact: RamenScript = _ramen()
	exact.current_points = 2
	_tear_with(exact, "spoon")
	check(not exact.alive, "2 - 2: dead")
	r.reset()
	check_eq(r.current_points, 10, "a new life: whole again")


func test_a_pinned_one_does_not_move_a_second_object_does_nothing_and_water_still_swells_it() -> void:
	var r: RamenScript = _ramen()
	_drop_on(r, "pot")
	r.velocity.x = 3.0
	r.run_ai(0.1)
	check_eq(r.velocity.x, 0.0, "held")
	var left: float = r.pin_left
	_drop_on(r, "ttukbaegi")
	check(r.pin_left == left and r.pin_points_held == 6, "the second object changes nothing")
	r.receive_attack("water")
	check_eq(r.swell_stage, 1, "water swells a pinned one")
	r.receive_attack("water")
	r.receive_attack("water")
	check(not r.alive, "three pours kill it while pinned")


func test_water_takes_three_pours_at_any_size() -> void:
	var r: RamenScript = _ramen()
	_tear_with(r, "ttukbaegi")
	for stage: int in [1, 2]:
		r.receive_attack("water")
		check(r.alive and r.swell_stage == stage, "stage %d" % stage)
	r.receive_attack("water")
	check(not r.alive, "the third kills")


func test_size_and_lash_range_follow_the_points() -> void:
	var d: RamenDefScript = _rdef()
	check_eq(d.size_factor(10), 1.0, "whole")
	check_eq(d.size_factor(6), 0.6, "6 / 10")
	check_eq(d.size_factor(2), d.min_size_scale, "never under the minimum")
	var r: RamenScript = _ramen()
	var whole: Vector2 = r.body_size()
	check_eq(r.lash_range(), d.lash_range_m, "full reach")
	var speed: float = r.speed_factor()
	_drop_on(r, "pot")
	check_eq(r.lash_range(), d.pinned_lash_range_m, "pinned: the short reach")
	r.tick_status(_def("pot").pin_s() + 0.01)
	check_eq(r.current_points, 4, "4 left")
	check(r.body_size().is_equal_approx(whole * d.size_factor(4)), "smaller")
	check(r.body_height < whole.y, "lower")
	check(is_equal_approx(r.lash_range(), d.lash_range_m * d.size_factor(4)), "shorter reach")
	check_eq(r.speed_factor(), speed, "as fast as before")


# --- Toast ------------------------------------------------------------------------------------------

func test_the_toast_is_translated_english_by_default() -> void:
	var d: RamenDefScript = _rdef()
	check_eq(TranslationServer.get_locale(), "en", "the default language")
	check_eq(String(TranslationServer.translate(d.first_defeat_toast)), "New skill: Sauce Flick", "en")
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	var button: String = ActionGlyphsScript.glyph("sauce_attack", false)
	check_eq(flow.first_defeat_text(d), "New skill: Sauce Flick (%s)" % button, "en, with the button")
	TranslationServer.set_locale("ko")
	check_eq(String(TranslationServer.translate(d.first_defeat_toast)), "새 기술: 소스 튕기기", "ko")
	check_eq(flow.first_defeat_text(d), "새 기술: 소스 튕기기 (%s)" % button, "ko, with the button")


# --- Layout -----------------------------------------------------------------------------------------

func test_where_they_stand_and_the_map_still_validates() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var m: float = _data().m_per_cm()
	var spout: float = LayoutGeometryScript.item_x(placed, layout.find_fixture("water_dispenser_1"), layout)
	var stairs_end: float = LayoutGeometryScript.find(placed, "chair_kf_t2_9").right
	var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kf_t2")
	for pair: Array in OBJECTS:
		var item: Resource = layout.find_fixture("heavy_" + str(pair[0]))
		check(item != null, "%s placed" % pair[0])
		if item == null:
			continue
		var def: EnvSpecialDefScript = item.get("def")
		check_eq(def.id, "heavy_" + str(pair[0]), "its def")
		check_eq(item.get("width_cm"), def.width_cm, "%s: width as the def" % pair[0])
		check_eq(item.get("height_cm"), def.height_cm, "%s: height as the def" % pair[0])
		check(not item.get("required_for_progress"), "%s: optional" % pair[0])
		var x: float = LayoutGeometryScript.item_x(placed, item, layout)
		if SHELF.has(pair[0]):
			check(item.get("mount_cm") > 0.0 and item.get("platform_id") == "kitchen_floor", "%s: on the shelf" % pair[0])
			check(x - def.use_range_m > stairs_end and x < spout, "%s: between the last stair and the 정수기" % pair[0])
			check(x + def.use_range_m < spout - 4.0, "%s: out of reach where he works the 정수기" % pair[0])
		else:
			check(item.get("mount_cm") == 0.0 and item.get("platform_id") == "kf_t2", "%s: on the last table" % pair[0])
			var half: float = def.width_cm * m * 0.5
			check(x + half <= table.right and x > table.center_x(), "%s: near its edge" % pair[0])
	var problems: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(problems.is_empty(), "progress graph: " + str(problems))
	check(LayoutGeometryScript.validate(placed, _reach(), layout).is_empty(), "layout")
	await tree.process_frame
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, placed, m, _lane_depth())
	builder.spawn_section("kitchen_front")
	var lane: Array[String] = LaneRulesScript.offenders(builder, _lane_depth())
	check(lane.is_empty(), "lane rules: " + str(lane))
	check(builder.get_node_or_null("Shelf_kitchen_floor") != null, "a shelf")
	for id: String in SHELF:
		var node: HeavyObjectScript = builder.fixture_nodes["heavy_" + id]
		for child: Node in node.get_node("Visual").get_children():
			var mesh: MeshInstance3D = child as MeshInstance3D
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(box.end.z <= -_lane_depth() * 0.5 + 0.001, "%s rests behind the lane (z %.2f)" % [id, box.end.z])
	for id: String in ["ladle", "spoon", "chopsticks"]:
		var node: HeavyObjectScript = builder.fixture_nodes["heavy_" + id]
		check(absf(node.global_position.y - table.top) < 0.01, "%s stands on the table" % id)
		check_eq(node.floor_y, LayoutGeometryScript.find(placed, "kitchen_floor").top, "%s drops to the floor lane" % id)
