extends "res://tests/base_test.gd"
## Task 3c-ii-d (K4 part 1: the curtain doorway, the fryer room, the fryer oil, the fryer's spawner and re-fry), fast checks on
## fresh instances (no autoload): the layout numbers and checks, the oil exit rule (and its negatives), the data values, the
## spawner (cap, interval, weights, seed, a new roll per life), the oil's tick timing, re-fry through the table, the curtain
## (no collider, the sway, the reveal), the cook (no stomp, nothing solid above the floor), the debug start and set_enabled.
## Real input / real physics: physics/test_kitchen_k4_run.gd.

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
const FryerScript := preload("res://hazards/fryer.gd")
const FryerDefScript := preload("res://hazards/fryer_def.gd")
const SpawnerScript := preload("res://hazards/fryer_spawner.gd")
const CurtainScript := preload("res://hazards/kitchen_curtain.gd")
const CurtainDefScript := preload("res://hazards/kitchen_curtain_def.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const FriedScript := preload("res://enemies/fried.gd")
const EnemyDefScript := preload("res://enemies/enemy_def.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")

const FRYER_DEF_PATH := "res://data/fryer/fryer.tres"
const CURTAIN_DEF_PATH := "res://data/fryer/kitchen_curtain.tres"
const DINING_ROOM_M: float = 275.81
const SEED: int = 4242

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _lane_depth() -> float:
	return _data().dims().counter_depth_cm * _m()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), _anchor())


func _def() -> FryerDefScript:
	return load(FRYER_DEF_PATH) as FryerDefScript


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## A stand-in for him: a node with a position and a burn().
class Dummy extends Node3D:
	var burned: int = 0
	var burns: Array[float] = []
	var clock: float = 0.0
	var body_half_height: float = 0.32

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		burns.append(clock)
		return true


## The fryer built without a scene at the layout's places.
func _fryer(def: FryerDefScript = null, seed_value: int = SEED, life: int = 1) -> FryerScript:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var fryer: FryerScript = _free_later(FryerScript.new()) as FryerScript
	fryer.def = def if def != null else _def()
	fryer.m_per_cm = _m()
	var rims: Array[Vector2] = []
	for id: String in fryer.def.rim_platform_ids:
		var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		rims.append(Vector2(rim.left, rim.right))
	fryer.setup(rims, LayoutGeometryScript.find(placed, "k4_rim_1").top, 0.0, _lane_depth(), seed_value, life)
	return fryer


func _piece(path: String) -> FriedScript:
	var piece: FriedScript = _free_later(FriedScript.new()) as FriedScript
	piece.configure(load(path) as EnemyDefScript, _m())
	return piece


## A spawner on its own, with the fryer's vats and landing ranges.
func _spawner(seed_value: int, life: int) -> SpawnerScript:
	var fryer: FryerScript = _fryer(null, seed_value, life)
	return fryer.spawner


func _drive(sp: SpawnerScript, seconds: float, alive: int = 0) -> void:
	for i: int in roundi(seconds * 60.0):
		sp.step(1.0 / 60.0, true, alive)


# --- The layout -------------------------------------------------------------------------------------

func test_k4_follows_k3_with_the_end_wall_and_adds_the_fryers_the_loft_and_the_arena_floor_and_the_numbers_are_reported() -> void:
	var layout: MapLayoutScript = _layout()
	var ids: Array[String] = []
	for section: Resource in layout.sections:
		ids.append(section.id)
	check_eq(ids.slice(-3), ["kitchen_k3", "kitchen_k4", "kitchen_arena"] as Array[String], "K4 comes after K3 and the arena (3c-iii-b1) after K4")
	check_eq(String(layout.section("kitchen_k3").end_wall_after), "", "K3's temporary end wall is gone")
	check_eq(String(layout.section("kitchen_k4").end_wall_after), "", "K4 has none any more: the arena (3c-iii-b1) holds the wall, after K4's floor")
	check_eq(String(layout.section("kitchen_arena").end_wall_after), "k4_floor", "the arena has it, after K4's floor")
	check_eq(layout.section("kitchen_arena").end_wall_text, "", "a plain wall now: the kitchen's real back wall (3c-iii-b1), no dev sign")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var k3: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_floor")
	var k4: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_floor")
	var start: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var added: float = k4.right - k3.right
	# K4 itself was 294 cm of floor (49.9 m); 3c-iii-a added 177 cm on the right; 3c-iii-a2-1 made the floor 880 cm (the manager's loft of 450 cm, then
	# 86 cm = 15 m of open arena), so the curtain and fryers part is the first 294 cm.
	check(absf(added - (1052.0 - 8.0) * _m()) < 0.01, "K4 is 1052 cm of floor (8 cm overlapping K3's; 3c-iii-b1 added the 45 m arena): %.1f m" % added)
	var fryers_part: float = added - (1052.0 - 294.0) * _m()
	check(fryers_part >= 45.0 and fryers_part <= 55.0, "the curtain and fryers still add 45-55 m: %.1f m" % fryers_part)
	check(absf(k4.left - (k3.right - 8.0 * _m())) < 0.01, "its floor carries on from K3's (8 cm overlap)")
	check_eq(k4.top, k3.top, "at the same height")
	var kitchen: float = k4.right - start.left
	print("      [K4] adds %.1f m; kitchen K1-K4 %.1f m vs dining room %.2f m (%.0f%%)" % [added, kitchen, DINING_ROOM_M, kitchen / DINING_ROOM_M * 100.0])
	check(kitchen >= DINING_ROOM_M, "the kitchen is at least as long as the dining room")


func test_the_fryer_is_two_vats_at_true_scale_on_a_cabinet() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var m: float = _m()
	var rims: Array[LayoutGeometryScript.Placed] = []
	for id: String in _def().rim_platform_ids:
		rims.append(LayoutGeometryScript.find(placed, id))
	check_eq(rims.size(), 3, "three rims")
	for rim: LayoutGeometryScript.Placed in rims:
		check(absf(rim.top - 90.0 * m) < 0.01, "%s: the rim top 90 cm over the floor" % rim.def.id)
		check(absf(rim.length() - 8.0 * m) < 0.01, "%s: 8 cm wide" % rim.def.id)
		check(absf(rim.thickness - _def().body_height_cm * m) < 0.01, "%s: solid down to the stand" % rim.def.id)
		check(not rim.def.main_path and not rim.chain, "%s: not on the chain (no plain hop crosses a vat)" % rim.def.id)
	for i: int in 2:
		check(absf(rims[i + 1].left - rims[i].right - 28.0 * m) < 0.01, "vat %d: 28 cm" % i)
	check(absf(rims[2].right - rims[0].left - 80.0 * m) < 0.01, "80 cm in all")
	var stand: float = rims[0].top - _def().body_height_cm * m
	check(absf(stand - 55.0 * m) < 0.01, "the stand's top at 55 cm")
	check(stand - _def().stand_slab_cm * m >= _layout().headroom_m + 9.0 * m, "the floor lane runs on under the cabinet (task 3c-ii-e1 fills it with the cabinet's solid)")
	check(_reach().jump_distance < rims[1].left - rims[0].right, "a vat is wider than his longest jump: no plain hop across")


func test_the_whole_map_still_validates_and_passes_the_progress_graph() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var problems: Array[String] = LayoutGeometryScript.validate(placed, _reach(), layout)
	check(problems.is_empty(), "layout: " + str(problems))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "progress graph: " + str(graph))
	check(ProgressGraphScript.fryer_problems(layout, placed, _reach()).is_empty(), "the fryer's own checks")
	check(ProgressGraphScript.floor_way_up(layout, placed, _reach(), "k4_floor", "k4_rim_1"), "the boxes lead up from the floor to the fryer")


func test_the_k4_section_passes_the_lane_rules() -> void:
	await tree.process_frame
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(_layout(), _placed(), _m(), _lane_depth())
	builder.spawn_section("kitchen_k4")
	await tree.process_frame
	var offenders: Array[String] = LaneRulesScript.offenders(builder, _lane_depth())
	check(offenders.is_empty(), "lane rules:\n        " + "\n        ".join(offenders))
	check(builder.end_walls.get("kitchen_arena") != null and builder.end_walls.get("kitchen_k4") == null, "the kitchen's back wall stands after the arena floor (K4's floor), as the arena section's")
	check(builder.end_walls.get("kitchen_k3") == null, "and not after K3")
	var fryer: FryerScript = null
	var curtain: CurtainScript = null
	for node: Node3D in builder.enemies_of("kitchen_k4"):
		if node is FryerScript:
			fryer = node as FryerScript
		elif node is CurtainScript:
			curtain = node as CurtainScript
	check(fryer != null and curtain != null, "the section puts out the curtain and the fryer")
	if fryer == null or curtain == null:
		return
	# Decor of the fryer and the curtain that is not the oil, a strip or his legs stands behind the lane.
	var half: float = _lane_depth() * 0.5
	var allowed: Array[String] = ["Oil", "OilFloor", "Cloth", "Thigh", "Shin", "Bubble", "Occluder", "Lintel", "WallAbove", "Rod", "Shadow", "Droplet", "Spot"]
	for root: Node3D in [fryer, curtain]:
		var todo: Array[Node] = [root]
		while not todo.is_empty():
			var node: Node = todo.pop_back()
			if node == fryer.cook_feet or node.is_in_group("fryer_baskets"):
				continue # his clogs stand behind the cabinet; a basket is a solid he stands in (its pieces are its picture)
			todo.append_array(node.get_children())
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh == null or node.get_parent() is CollisionObject3D or node.get_parent() is FriedScript or mesh.get_parent().get_parent() is FriedScript:
				continue
			var named: bool = false
			for prefix: String in allowed:
				if String(mesh.name).begins_with(prefix):
					named = true
			if String(mesh.name).begins_with("Bubble") or mesh.get_parent().name.begins_with("Strip"):
				named = true
			if named:
				continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(box.end.z <= -half + 0.01 or box.position.y >= _placed()[0].top + 30.0, "%s of %s is behind the lane (z up to %.2f)" % [mesh.name, root.name, box.end.z])
	# Nothing of the curtain is a collider: it never blocks.
	var todo2: Array[Node] = [curtain]
	while not todo2.is_empty():
		var node: Node = todo2.pop_back()
		todo2.append_array(node.get_children())
		check(not node is CollisionObject3D, "the curtain has no collider: " + str(node.name))
	# Above the floor, nothing of the cook is a collider; his clogs are.
	var cook_solids: int = 0
	var todo3: Array[Node] = [fryer.cook]
	while not todo3.is_empty():
		var node: Node = todo3.pop_back()
		todo3.append_array(node.get_children())
		if node is CollisionObject3D:
			cook_solids += 1
	check_eq(cook_solids, 0, "the cook's body, arms and hands are no collider")
	check(fryer.cook_feet != null and fryer.cook_feet.feet.size() == 2, "his two clogs stand on the floor")


# --- The data -------------------------------------------------------------------------------------------

func test_every_value_of_the_task_is_in_data() -> void:
	var def: FryerDefScript = _def()
	check_eq(def.first_tick_s, 0.25, "first burn 0.25 s after getting in")
	check_eq(def.tick_interval_s, 1.0, "then every 1.0 s")
	check_eq(def.damage_half_hearts, 2, "1 heart a burn (2 half-hearts)")
	check(def.oil_below_rim_cm > 0.0, "the oil is under the rim")
	var sp: Resource = def.spawner
	check_eq(sp.max_alive, 3, "cap 3 alive")
	check_eq(sp.interval_min_s, 6.0, "interval from 6 s")
	check_eq(sp.interval_max_s, 10.0, "to 10 s")
	check_eq(sp.telegraph_s, 1.0, "1 s of bubbles")
	check_eq(float(sp.weights["fried_small"]), 60.0, "군만두 60")
	check_eq(float(sp.weights["fried_medium"]), 30.0, "medium 김말이 30")
	check_eq(float(sp.weights["fried_large"]), 10.0, "large 김말이 10")
	for id: String in sp.weights:
		check(sp.piece_def(id) != null, "a def for " + id)
	check(def.cook != null and def.cook.foot != null and not def.cook.foot.stomps, "the cook's clogs do not stomp")
	var curtain: CurtainDefScript = load(CURTAIN_DEF_PATH) as CurtainDefScript
	check(curtain.fade_s > 0.0, "the reveal's fade time is data")
	check(curtain.strip_length_cm < curtain.height_cm, "the strips hang from the lintel, clear of the floor")
	check(curtain.height_cm - curtain.strip_length_cm < 0.6 / _m() * 1.0, "low enough to brush him on the floor (his height)")


# --- The oil: the exit rule ---------------------------------------------------------------------------

func test_every_point_of_the_oil_has_a_rim_within_one_jump() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var vats: Array[Dictionary] = ProgressGraphScript.fryer_vats(_def(), placed, _m())
	check_eq(vats.size(), 2, "two vats")
	var exits: Array[LayoutGeometryScript.Placed] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor":
			exits.append(p)
	for vat: Dictionary in vats:
		var rise: float = float(vat["rim_y"]) - float(vat["float_y"])
		check(rise > 0.0 and rise <= reach.max_rise("jump"), "the rim is within his jump from the oil: %.2f of %.2f m" % [rise, reach.max_rise("jump")])
		var x: float = float(vat["left"])
		while x <= float(vat["right"]):
			check(ProgressGraphScript.oil_exit(x, float(vat["float_y"]), exits, reach) != "", "an exit from x=%.2f" % x)
			x += 0.25
		var mid: float = (float(vat["left"]) + float(vat["right"])) * 0.5
		print("      [K4] oil: the rim %.2f m over the float surface, the middle %.2f m from a rim, one jump reaches %.2f m" % [
			rise, mid - float(vat["left"]), JumpReachScript.SAFETY * reach.distance_for_rise(rise)])


func test_the_exit_rule_catches_a_vat_too_wide_or_oil_too_deep() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var rim2: Resource = null
	for p: Resource in layout.section("kitchen_k4").platforms:
		if p.id == "k4_rim_2":
			rim2 = p
	rim2.gap_cm = 40.0
	var wide: Array[String] = ProgressGraphScript.fryer_problems(layout, _placed(layout), _reach())
	check(not wide.is_empty() and "no quick way out" in str(wide), "a 40 cm vat is caught: " + str(wide))
	var deep: FryerDefScript = _def().duplicate(true) as FryerDefScript
	deep.oil_below_rim_cm = 12.0
	var problems: Array[String] = ProgressGraphScript.fryer_def_problems(deep, "k4_rim_1", _placed(), _reach())
	check(not problems.is_empty() and "no quick way out" in str(problems), "oil 12 cm down is caught: " + str(problems))
	var landing: FryerDefScript = _def().duplicate(true) as FryerDefScript
	landing.spawner.landing_ranges_cm = [Vector2(10.0, 30.0)] as Array[Vector2]
	check("under the fryer" in str(ProgressGraphScript.fryer_def_problems(landing, "k4_rim_1", _placed(), _reach())), "a landing under the fryer is caught")
	landing.spawner.landing_ranges_cm = [Vector2(-60.0, -40.0)] as Array[Vector2]
	check("not open floor" in str(ProgressGraphScript.fryer_def_problems(landing, "k4_rim_1", _placed(), _reach())), "a landing on the boxes is caught")


# --- The oil: burns -----------------------------------------------------------------------------------------

func test_the_heat_clock_with_a_first_delay_ticks_at_0_25_then_every_second_and_resets_on_leaving() -> void:
	var clock: HeatClockScript = HeatClockScript.new()
	var ticks: Array[float] = []
	var t: float = 0.0
	for i: int in 200: # 3.33 s inside
		t += 1.0 / 60.0
		if clock.step(true, 1.0 / 60.0, 1.0, 0.25):
			ticks.append(t)
	check_eq(ticks.size(), 4, "ticks at about 0.25, 1.25, 2.25 and 3.25 s: %s" % str(ticks))
	if ticks.size() >= 3:
		check(absf(ticks[0] - 0.25 - 1.0 / 60.0) < 0.02, "the first at 0.25 s (%.3f)" % ticks[0])
		check(absf(ticks[1] - ticks[0] - 1.0) < 0.02 and absf(ticks[2] - ticks[1] - 1.0) < 0.02, "then one a second")
	clock.step(false, 1.0 / 60.0, 1.0, 0.25)
	var again: int = 0
	for i: int in 14: # 0.23 s back in
		if clock.step(true, 1.0 / 60.0, 1.0, 0.25):
			again += 1
	check_eq(again, 0, "leaving reset the clock: nothing for the first 0.25 s back in")
	var plain: HeatClockScript = HeatClockScript.new()
	check(plain.step(true, 1.0 / 60.0, 1.0), "without a first delay the first tick still comes at once (the cups, the grates)")


func test_in_the_oil_he_burns_1_heart_at_0_25_s_then_every_second_and_not_on_the_rim() -> void:
	var fryer: FryerScript = _fryer()
	var vat: Node = fryer.vats[0]
	var him: Dummy = _free_later(Dummy.new()) as Dummy
	fryer.target_player = him
	fryer.spawner.set_enabled(false)
	fryer.spatter.set_enabled(false) # this counts the oil's burns only (spots: test_kitchen_k4_spatter.gd)
	him.position = Vector3((vat.left_x + vat.right_x) * 0.5, vat.float_y + him.body_half_height, 0.0)
	for i: int in 150: # 2.5 s
		him.clock += 1.0 / 60.0
		fryer.step(1.0 / 60.0)
	check_eq(him.burns.size(), 3, "burns at 0.25, 1.25, 2.25 s: %s" % str(him.burns))
	check_eq(him.burned, 6, "1 heart each (2 half-hearts)")
	if him.burns.size() == 3:
		check(absf(him.burns[0] - 0.25) < 0.03, "the first 0.25 s in (%.3f)" % him.burns[0])
		check(absf(him.burns[2] - him.burns[1] - 1.0) < 0.03, "then every second")
	him.position = Vector3(vat.left_x - 0.5, vat.rim_y + him.body_half_height, 0.0)
	var before: int = him.burned
	for i: int in 120:
		fryer.step(1.0 / 60.0)
	check_eq(him.burned, before, "on the rim: nothing")
	him.position = Vector3(vat.left_x + 0.6, vat.float_y + him.body_half_height, 0.0)
	for i: int in 12: # 0.2 s back in
		fryer.step(1.0 / 60.0)
	check_eq(him.burned, before, "back in: the clock started over (nothing before 0.25 s)")
	fryer.set_enabled(false)
	for i: int in 120:
		fryer.step(1.0 / 60.0)
	check_eq(him.burned, before, "a fryer that is off burns nothing")


func test_a_ramen_keeps_off_the_oil_as_off_a_lit_grate() -> void:
	var fryer: FryerScript = _fryer()
	var vat: Node = fryer.vats[0]
	var mid: float = (vat.left_x + vat.right_x) * 0.5
	check(fryer.hot_at(mid, vat.rim_y, 0.3), "walking from the rim into the oil is walking into heat")
	check(fryer.hot_at(mid, vat.float_y, 0.3), "so is standing in it")
	check(fryer.hot_at(vat.left_x - 0.25, vat.rim_y, 0.3), "the rim's inner edge, its body over the oil")
	check(not fryer.hot_at(vat.left_x - 1.0, vat.rim_y, 0.2), "the middle of the rim is not")
	check(not fryer.hot_at(mid, 0.0, 0.3), "nor is the floor under the stand")
	check(fryer.is_in_group("hot_places") or not fryer.is_inside_tree(), "it joins hot_places in a scene (ramen.gd asks that group)")
	var src: String = (load("res://enemies/ramen.gd") as GDScript).source_code
	check("hot_places" in src, "the later 라면 asks the hot_places group")


# --- Re-fry ------------------------------------------------------------------------------------------------

func test_a_worn_fried_piece_in_the_oil_is_refried_to_full_and_a_whole_one_is_left_alone() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	check_eq(table.lookup_all("fryer_oil", "fried")[0]["reaction"], "refry", "fried x fryer_oil: refry")
	check_eq(table.lookup_all("fryer_oil", "fried_frozen")[0]["reaction"], "refry", "a frozen one too")
	check_eq(table.lookup_all("fryer_oil", "noodle")[0]["reaction"], "absorb", "a 라면 in the oil: nothing")
	check_eq(table.lookup_all("boiling_water", "fried")[0]["reaction"], "kill", "boiling water still kills 튀김")
	var fryer: FryerScript = _fryer()
	for path: String in ["res://data/enemies/fried_small.tres", "res://data/enemies/fried_medium.tres", "res://data/enemies/fried_large.tres"]:
		var piece: FriedScript = _piece(path)
		piece.wake_now()
		check(not fryer.refry(piece), "%s: a whole one: nothing to re-fry" % path.get_file())
		piece.receive_attack("stomp", 1.0)
		piece.receive_attack("stomp", 1.0)
		check(piece.durability_lost() > 0 and piece.alive, "%s: worn by two stomps" % path.get_file())
		var signalled: Array[bool] = [false]
		piece.refried.connect(func() -> void: signalled[0] = true)
		check(fryer.refry(piece), "%s: re-fried" % path.get_file())
		check_eq(piece.durability_lost(), 0, "%s: back to full durability" % path.get_file())
		check_eq(piece.stage, 0, "%s: fresh again" % path.get_file())
		check(signalled[0], "%s: the cue's signal" % path.get_file())
	check_eq(fryer.refries, 3, "three re-fries counted")


# --- The spawner ---------------------------------------------------------------------------------------------

func test_the_spawner_rolls_its_interval_in_6_to_10_s_telegraphs_1_s_and_lands_in_the_ranges() -> void:
	var sp: SpawnerScript = _spawner(SEED, 1)
	var fryer: FryerScript = sp.get_parent() as FryerScript
	var events: Array[Dictionary] = []
	sp.telegraph_started.connect(func(vat: int, x: float) -> void: events.append({"t": sp.elapsed, "vat": vat, "x": x, "e": "tele"}))
	sp.spawn_due.connect(func(kind: String, vat: int, x: float, land_x: float) -> void: events.append({"t": sp.elapsed, "kind": kind, "land": land_x, "e": "spawn"}))
	_drive(sp, 120.0)
	check(sp.spawned_total >= 10, "about one every 7-11 s in 120 s: %d" % sp.spawned_total)
	for interval: float in sp.rolled_intervals:
		check(interval >= 6.0 and interval <= 10.0, "interval %.2f in 6..10 s" % interval)
	var last_spawn: float = 0.0
	for i: int in events.size():
		var e: Dictionary = events[i]
		if e["e"] == "tele":
			var vat: Node = fryer.vats[int(e["vat"])]
			var margin: float = _def().spawner.wall_margin_cm * _m()
			check(float(e["x"]) >= vat.left_x + margin - 0.001 and float(e["x"]) <= vat.right_x - margin + 0.001, "bubbles inside the vat, off its walls")
			check(float(e["t"]) - last_spawn >= 6.0 - 0.02, "a telegraph at least 6 s after the last spawn")
			check(i + 1 < events.size() and events[i + 1]["e"] == "spawn" and absf(float(events[i + 1]["t"]) - float(e["t"]) - 1.0) < 0.03,
				"the spawn 1.0 s after its bubbles")
		else:
			last_spawn = float(e["t"])
			var inside: bool = false
			for r: Vector2 in fryer.landings:
				if float(e["land"]) >= r.x and float(e["land"]) <= r.y:
					inside = true
			check(inside, "a landing x in the data's ranges: %.2f" % float(e["land"]))


func test_the_spawner_waits_at_the_cap_and_only_counts_while_he_is_near() -> void:
	var sp: SpawnerScript = _spawner(SEED, 1)
	_drive(sp, 30.0, 3)
	check_eq(sp.spawned_total, 0, "3 alive: no spawn, it waits for a place")
	check_eq(sp.phase, SpawnerScript.Phase.WAITING, "waiting")
	_drive(sp, 1.1, 2)
	check_eq(sp.spawned_total, 1, "a place came free: bubbles, then the spawn")
	var sp2: SpawnerScript = _spawner(SEED, 1)
	var t0: float = sp2.timer
	for i: int in 600:
		sp2.step(1.0 / 60.0, false, 0)
	check_eq(sp2.timer, t0, "he is far: the clock stands")
	check_eq(sp2.spawned_total, 0, "and nothing comes")
	sp2.set_enabled(false)
	for i: int in 900:
		sp2.step(1.0 / 60.0, true, 0)
	check_eq(sp2.timer, t0, "off (set_enabled): the clock stands too")


func test_the_weights_are_60_30_10() -> void:
	var sp: SpawnerScript = _spawner(SEED, 1)
	var counts: Dictionary = {"fried_small": 0, "fried_medium": 0, "fried_large": 0}
	for i: int in 3000:
		var kind: String = sp.pick_weighted(_def().spawner.weights)
		counts[kind] = int(counts[kind]) + 1
	check(absf(float(counts["fried_small"]) / 3000.0 - 0.6) < 0.04, "군만두 about 60%%: %s" % str(counts))
	check(absf(float(counts["fried_medium"]) / 3000.0 - 0.3) < 0.04, "medium about 30%%")
	check(absf(float(counts["fried_large"]) / 3000.0 - 0.1) < 0.03, "large about 10%%")


func test_the_same_seed_and_life_roll_the_same_and_a_new_life_or_seed_rolls_anew() -> void:
	var a: SpawnerScript = _spawner(SEED, 1)
	var b: SpawnerScript = _spawner(SEED, 1)
	var c: SpawnerScript = _spawner(SEED, 2)
	var d: SpawnerScript = _spawner(SEED + 1, 1)
	for sp: SpawnerScript in [a, b, c, d]:
		_drive(sp, 60.0)
	check_eq(str(a.history), str(b.history), "same seed, same life: the same spawns")
	check(str(a.history) != str(c.history), "the next life rolls anew")
	check(str(a.history) != str(d.history), "another seed rolls anew")


func test_a_spawned_piece_arcs_out_of_the_oil_over_the_rims_and_lands_on_the_floor_alive() -> void:
	var fryer: FryerScript = _fryer()
	fryer.spawner.set_enabled(false)
	var vat: Node = fryer.vats[1]
	var land_x: float = fryer.landings[1].x + 1.0
	var piece: FriedScript = fryer.spawn_piece("fried_medium", 1, (vat.left_x + vat.right_x) * 0.5, land_x)
	check(piece != null and piece.phase == FriedScript.Phase.ALIVE, "it comes out alive (not frozen)")
	check_eq(fryer.alive_count(), 1, "one fryer piece alive")
	var top: float = -INF
	for i: int in 240:
		fryer.step(1.0 / 60.0)
		top = maxf(top, piece.position.y + fryer.position.y)
		if fryer.flights_left() == 0:
			break
	check_eq(fryer.flights_left(), 0, "it has landed")
	check(top > fryer.rim_y + 0.5, "over the rims (top %.2f, rims %.2f)" % [top, fryer.rim_y])
	var at: Vector3 = piece.position + fryer.position
	check(absf(at.x - land_x) < 0.01 and absf(at.y - fryer.floor_y) < 0.01, "on the floor at its landing spot")


# --- The curtain and the cook -------------------------------------------------------------------------------

func _curtain() -> CurtainScript:
	var curtain: CurtainScript = _free_later(CurtainScript.new()) as CurtainScript
	curtain.def = load(CURTAIN_DEF_PATH) as CurtainDefScript
	curtain.m_per_cm = _m()
	curtain.setup(100.0, 0.0, _lane_depth(), 150.0)
	return curtain


class Walker extends CharacterBody3D:
	var body_half_height: float = 0.32


func test_the_strips_sway_when_he_pushes_through_and_settle_and_the_room_is_revealed_halfway() -> void:
	var curtain: CurtainScript = _curtain()
	var him: Walker = _free_later(Walker.new()) as Walker
	curtain.target_player = him
	him.position = Vector3(95.0, 0.32, 0.0)
	him.velocity = Vector3(5.5, 0.0, 0.0)
	check(curtain.is_hidden(), "the room starts hidden")
	var swung: float = 0.0
	for i: int in 120: # 2 s at a run
		him.position.x += 5.5 / 60.0
		curtain.step(1.0 / 60.0)
		swung = maxf(swung, curtain.max_swing())
	check(curtain.contacts > 0, "he brushed the strips")
	check(swung > 0.02, "they swung (%.3f rad)" % swung)
	check(curtain.revealing and curtain.cover == 0.0, "past halfway the room is revealed and the cover is gone")
	him.velocity = Vector3.ZERO
	for i: int in 900: # 15 s
		curtain.step(1.0 / 60.0)
	check(curtain.max_swing() < 0.005, "they settle behind him (%.4f rad)" % curtain.max_swing())
	check(not curtain.is_hidden(), "and the room stays revealed")


func test_the_reveal_waits_until_he_is_halfway_and_takes_the_datas_fade() -> void:
	var curtain: CurtainScript = _curtain()
	var him: Walker = _free_later(Walker.new()) as Walker
	curtain.target_player = him
	him.position = Vector3(99.9, 0.32, 0.0)
	for i: int in 60:
		curtain.step(1.0 / 60.0)
	check(curtain.is_hidden(), "just short of halfway: still hidden")
	him.position.x = 100.05
	var frames: int = 0
	while curtain.cover > 0.0 and frames < 300:
		curtain.step(1.0 / 60.0)
		frames += 1
	check(absi(frames - roundi(curtain.def.fade_s * 60.0)) <= 1, "it fades in fade_s (%d frames)" % frames)
	var off: CurtainScript = _curtain()
	off.target_player = him
	off.set_enabled(false)
	for i: int in 60:
		off.step(1.0 / 60.0)
	check(off.is_hidden(), "a curtain that is off does nothing")


func test_the_cooks_clogs_never_stomp_and_the_fryer_turns_every_piece_off() -> void:
	var fryer: FryerScript = _fryer()
	var feet: Node3D = fryer.cook_feet
	check(feet != null, "his clogs")
	var stomps: int = 0
	feet.stomped.connect(func(_i: int, _c: int) -> void: stomps += 1)
	for i: int in 1800: # 30 s
		fryer.step(1.0 / 60.0)
		feet.call("step", 1.0 / 60.0)
		for foot: Variant in feet.get("feet"):
			check(float(foot.rise) == 0.0, "a clog never lifts")
	check_eq(stomps, 0, "no stomp in 30 s")
	check(fryer.cook.clock > 0.0, "the cook idles")
	fryer.set_enabled(false)
	check(not fryer.spawner.enabled and not fryer.cook.enabled and not fryer.vats[0].enabled and not fryer.vats[1].enabled
		and not bool(feet.get("enabled")), "set_enabled(false) reaches the spawner, the cook, both vats and his clogs")
	var clock: float = fryer.cook.clock
	fryer.step(1.0)
	check_eq(fryer.cook.clock, clock, "off, the cook holds still")
	fryer.set_enabled(true)
	check(fryer.spawner.enabled and fryer.cook.enabled and fryer.vats[0].enabled, "and back on")


# --- The debug start --------------------------------------------------------------------------------------------

func test_kitchen_k4_start_is_debug_only_just_before_the_curtain_and_never_saved() -> void:
	var layout: MapLayoutScript = _layout()
	var got: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_k4_start"]), layout, true)
	check_eq(got["id"], "kitchen_k4_start", "accepted in a debug build")
	check(layout.find_checkpoint("kitchen_k4_start").debug_only, "marked debug only")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(placed, layout.find_checkpoint("kitchen_k4_start"))
	var curtain_x: float = 0.0
	for entry: Resource in layout.section("kitchen_k4").spawns:
		if entry.group == "curtain":
			curtain_x = LayoutGeometryScript.item_x(placed, entry, layout)
	check(at.x < curtain_x and curtain_x - at.x < 6.0, "just before the curtain (%.2f m)" % (curtain_x - at.x))
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	flow.layout = layout
	flow.reach = _reach()
	flow.index_layout(_anchor())
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	DebugStartScript.apply(gs, flow, "kitchen_k4_start")
	check(gs.debug_only_start, "the run knows it started at a debug-only point")
	check_eq(gs.checkpoint_id, "kitchen_k4_start", "its respawn for the run")
	var system: Node = load("res://systems/save_system.gd").new()
	_nodes.append(system)
	system.save_path = "user://test_tmp_k4_debug_save.json"
	check(not system.save_game(gs), "saving is refused")
	check(not FileAccess.file_exists(system.save_path), "and nothing is written")
