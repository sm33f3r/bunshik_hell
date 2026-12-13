extends "res://tests/base_test.gd"
## Task 3c-ii-e1 (K4 part 2a: the required route over the fryer, two fry baskets on a cycle, the cook's drain shake), fast checks on
## fresh instances (no autoload): the basket cycle (timing, offsets: one always standable and the lifts never overlap), a sunk
## basket is oil, the toss (seeded, repeatable, both sides), the cabinet and the route in the progress graph (and its negatives),
## the cook's left hand (the right one stays free), set_enabled. Real input / real physics: physics/test_kitchen_k4_baskets_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const FryerDefScript := preload("res://hazards/fryer_def.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")

const FRYER_DEF_PATH := "res://data/fryer/fryer.tres"
const SEED: int = 4242
const DT: float = 1.0 / 60.0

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


func _basket_def() -> BasketDefScript:
	return _def().basket


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## A stand-in for him: a node with a position, burn() and toss().
class Dummy extends Node3D:
	var burned: int = 0
	var tosses: Array[Vector2] = []
	var body_half_height: float = 0.32

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		return true

	func toss(launch: Vector2) -> bool:
		tosses.append(launch)
		return true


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
	fryer.spawner.set_enabled(false)
	return fryer


func _run(fryer: FryerScript, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		fryer.step(DT)


# --- The cycle ----------------------------------------------------------------------------------------

func test_a_baskets_cycle_is_up_4_rattle_half_sink_1_down_3_then_the_lift_and_two_shakes() -> void:
	var b: BasketDefScript = _basket_def()
	check_eq(b.up_s, 4.0, "up 4.0 s")
	check_eq(b.rattle_s, 0.5, "a small rattle of 0.5 s")
	check_eq(b.sink_s, 1.0, "sink 1.0 s")
	check_eq(b.down_s, 3.0, "down 3.0 s (fully under)")
	check_eq(b.shake_count, 2, "the drain shake: two shakes")
	check(absf(b.cycle_s() - (4.0 + 0.5 + 1.0 + 3.0 + b.rise_s())) < 0.0001, "the cycle is its phases and the rise")
	var cases: Array = [[0.0, BasketDefScript.Phase.UP], [3.99, BasketDefScript.Phase.UP], [4.0, BasketDefScript.Phase.RATTLE],
		[4.49, BasketDefScript.Phase.RATTLE], [4.5, BasketDefScript.Phase.SINK], [5.49, BasketDefScript.Phase.SINK],
		[5.5, BasketDefScript.Phase.DOWN], [8.49, BasketDefScript.Phase.DOWN], [8.5, BasketDefScript.Phase.LIFT],
		[9.19, BasketDefScript.Phase.LIFT], [9.2, BasketDefScript.Phase.SHAKE], [10.19, BasketDefScript.Phase.SHAKE],
		[10.2, BasketDefScript.Phase.UP], [14.3, BasketDefScript.Phase.RATTLE]]
	for c: Array in cases:
		check_eq(b.phase_at(float(c[0])), c[1], "at %.2f s of the cycle" % float(c[0]))
	check_eq(b.height_fraction(2.0), 1.0, "up: at its up height")
	check_eq(b.height_fraction(7.0), 0.0, "down: fully down")
	check(b.height_fraction(5.0) > 0.0 and b.height_fraction(5.0) < 1.0, "halfway through the sink: between")
	check(b.standable(BasketDefScript.Phase.UP) and b.standable(BasketDefScript.Phase.RATTLE) and b.standable(BasketDefScript.Phase.SHAKE), "up, rattling and shaking: standable")
	check(b.is_under(BasketDefScript.Phase.SINK) and b.is_under(BasketDefScript.Phase.DOWN) and b.is_under(BasketDefScript.Phase.LIFT), "sinking, down and lifting: under the oil")


func test_two_baskets_run_out_of_phase_one_is_always_standable_and_the_lifts_never_overlap() -> void:
	var b: BasketDefScript = _basket_def()
	check(b.offsets_s.size() == 2 and b.offsets_s[0] != b.offsets_s[1], "an offset per basket, in data: %s" % str(b.offsets_s))
	check(b.cycle_problems(2).is_empty(), "the data's own check: " + str(b.cycle_problems(2)))
	var none_up: int = 0
	var both_up: int = 0
	var overlap: int = 0
	var hands: int = 0
	var t: float = 0.0
	while t < b.cycle_s() * 3.0:
		var ups: int = 0
		var rises: int = 0
		var holding: int = 0
		for i: int in 2:
			var local: float = b.local_time(t, i)
			var phase: BasketDefScript.Phase = b.phase_at(local)
			ups += 1 if b.standable(phase) else 0
			rises += 1 if b.is_rising(phase) else 0
			holding += 1 if b.hand_weight(local) > 0.0 else 0
		none_up += 1 if ups == 0 else 0
		both_up += 1 if ups == 2 else 0
		overlap += 1 if rises > 1 else 0
		hands += 1 if holding > 1 else 0
		t += 0.01
	check_eq(none_up, 0, "at least one basket is up at every moment of three cycles")
	check_eq(overlap, 0, "the rises never overlap")
	check_eq(hands, 0, "the left hand is never wanted on two handles")
	check(both_up > 0, "and most of the time both are up (%d samples)" % both_up)
	# The check itself fails on offsets that break it.
	var same: BasketDefScript = b.duplicate(true) as BasketDefScript
	same.offsets_s = PackedFloat32Array([0.0, 0.0])
	check(not same.cycle_problems(2).is_empty(), "two baskets in step are caught: " + str(same.cycle_problems(2)))
	var apart: BasketDefScript = b.duplicate(true) as BasketDefScript
	apart.offsets_s = PackedFloat32Array([0.0, 2.0])
	check(not apart.cycle_problems(2).is_empty(), "offsets that leave none up (or two lifted) are caught")
	var no_time: BasketDefScript = b.duplicate(true) as BasketDefScript
	no_time.down_s = 0.0
	check(not no_time.cycle_problems(2).is_empty(), "a phase with no time is caught")


func test_a_basket_stands_near_the_rim_when_up_and_is_fully_under_the_oil_when_down() -> void:
	var fryer: FryerScript = _fryer()
	var basket: BasketScript = fryer.baskets[0]
	var vat: Node3D = fryer.vats[0]
	check_eq(fryer.baskets.size(), 2, "one basket per vat")
	var b: BasketDefScript = _basket_def()
	basket.clock = 1.0 - b.offset_for(0)
	basket.pose()
	check(absf(basket.floor_top() - (vat.rim_y - 1.5 * _m())) < 0.001, "up: its floor 1.5 cm under the rim top (%.2f m under)" % (vat.rim_y - basket.floor_top()))
	check(basket.floor_top() > vat.oil_y + 0.05, "up: its floor over the oil, so standing on it is not the oil")
	check(not fryer.vat_at(basket.center_x, basket.floor_top()), "up: a body on its floor is not in the oil")
	basket.clock = 7.0 - b.offset_for(0)
	basket.pose()
	check(basket.phase() == BasketDefScript.Phase.DOWN, "down")
	check(basket.floor_top() + b.side_height_cm * _m() < vat.float_y, "down: its sides' tops under the float surface: fully under")
	check(fryer.vat_at(basket.center_x, basket.floor_top()) != null, "down: inside the basket counts as oil")
	check(fryer.vat_at(basket.center_x, basket.floor_top() + 0.3) != null, "...and so does the space above its floor, up to the surface")
	var him: Dummy = _free_later(Dummy.new()) as Dummy
	fryer.target_player = him
	him.position = Vector3(basket.center_x, basket.floor_top() + him.body_half_height, 0.0)
	# The same first tick and rate as the open oil.
	var burns: Array[float] = []
	var elapsed: float = 0.0
	for i: int in 150:
		var before: int = him.burned
		basket.clock = 7.0 - b.offset_for(0) # held down
		fryer.step(DT)
		elapsed += DT
		if him.burned != before:
			burns.append(elapsed)
	check_eq(burns.size(), 3, "burns at 0.25, 1.25, 2.25 s in a sunk basket: %s" % str(burns))
	if burns.size() == 3:
		check(absf(burns[0] - 0.25) < 0.03 and absf(burns[1] - burns[0] - 1.0) < 0.03, "first tick 0.25 s, then every second")
		check_eq(him.burned, 6, "1 heart each")


func test_what_stands_in_a_basket_moves_with_it_the_solid_is_a_script_moved_body() -> void:
	var fryer: FryerScript = _fryer()
	var basket: BasketScript = fryer.baskets[0]
	check(basket.body is AnimatableBody3D and not basket.body.sync_to_physics, "an AnimatableBody3D moved by script (the engine carries what stands on it)")
	var start: float = basket.body.position.y
	var b: BasketDefScript = _basket_def()
	basket.clock = b.phase_start(BasketDefScript.Phase.SINK) + 0.5 - b.offset_for(0)
	basket.pose()
	check(basket.body.position.y < start - 0.3, "the body goes down with the sink: %.2f m" % (start - basket.body.position.y))
	var shapes: int = 0
	for child: Node in basket.body.get_children():
		shapes += 1 if child is CollisionShape3D else 0
	check_eq(shapes, 3, "a floor and two low sides are solid")
	check(absf(basket.width_m() - 13.0 * _m()) < 0.001 and absf(basket.depth_m() - 25.0 * _m()) < 0.001, "13 x 25 cm at true scale")


# --- The toss -----------------------------------------------------------------------------------------

func test_the_toss_is_seeded_per_shake_repeatable_and_goes_both_ways_within_the_data() -> void:
	var b: BasketDefScript = _basket_def()
	check_eq(b.toss_for(SEED, 1, 0, 3), b.toss_for(SEED, 1, 0, 3), "the same seed, life, basket and shake: the same toss")
	var differs: int = 0
	var left: int = 0
	var right: int = 0
	for shake: int in 200:
		var toss: Vector2 = b.toss_for(SEED, 1, 0, shake)
		check(absf(toss.x) >= b.toss_side_min_mps - 0.001 and absf(toss.x) <= b.toss_side_max_mps + 0.001, "sideways within the data: %.2f" % toss.x)
		check_eq(toss.y, b.toss_up_mps, "the upward kick is the data's")
		left += 1 if toss.x < 0.0 else 0
		right += 1 if toss.x > 0.0 else 0
		differs += 1 if toss != b.toss_for(SEED, 2, 0, shake) else 0
	check(left > 60 and right > 60, "both directions: %d left, %d right" % [left, right])
	check(differs > 150, "the next life rolls anew (%d of 200 differ)" % differs)
	check(b.toss_for(SEED, 1, 0, 5) != b.toss_for(SEED + 1, 1, 0, 5) or b.toss_for(SEED, 1, 0, 6) != b.toss_for(SEED + 1, 1, 0, 6), "another seed rolls anew")
	check(b.toss_for(SEED, 1, 0, 5) != b.toss_for(SEED, 1, 1, 5) or b.toss_for(SEED, 1, 0, 6) != b.toss_for(SEED, 1, 1, 6), "the other basket rolls on its own")


func test_each_shake_kicks_once_and_throws_what_is_inside_and_only_that_with_no_damage() -> void:
	var fryer: FryerScript = _fryer()
	var basket: BasketScript = fryer.baskets[0]
	var b: BasketDefScript = _basket_def()
	var him: Dummy = _free_later(Dummy.new()) as Dummy
	fryer.target_player = him
	var thrown: Array[Vector2] = []
	fryer.tossed.connect(func(_thing: Node3D, toss: Vector2) -> void: thrown.append(toss))
	# Inside the basket in its up stretch; it is then lifted and shaken (the clocks of both baskets run; only basket 0 holds him).
	him.position = Vector3(basket.center_x, basket.up_y + him.body_half_height, 0.0)
	_run(fryer, b.cycle_s() * 2.0)
	check_eq(basket.kicks, 4, "two shakes a cycle: 4 kicks in 2 cycles (no repeats)")
	check(thrown.size() >= 1 and thrown.size() <= 4, "he was thrown when the basket was up under him: %d" % thrown.size())
	check_eq(him.burned, 0, "the shake itself does no damage")
	for toss: Vector2 in thrown:
		check_eq(toss.y, b.toss_up_mps, "an upward kick")
		check(absf(toss.x) >= b.toss_side_min_mps - 0.001, "and a sideways one")
	# The toss comes from the seeded stream: the same shake numbers, the same tosses.
	var again: FryerScript = _fryer()
	var him2: Dummy = _free_later(Dummy.new()) as Dummy
	again.target_player = him2
	var thrown2: Array[Vector2] = []
	again.tossed.connect(func(_thing: Node3D, toss: Vector2) -> void: thrown2.append(toss))
	him2.position = Vector3(basket.center_x, basket.up_y + him2.body_half_height, 0.0)
	_run(again, b.cycle_s() * 2.0)
	check_eq(str(thrown2), str(thrown), "a fresh fryer with the same seed and life throws the same")
	# Beside the basket (on the rim) nothing is thrown.
	var far: FryerScript = _fryer()
	var him3: Dummy = _free_later(Dummy.new()) as Dummy
	far.target_player = him3
	him3.position = Vector3(far.vats[0].left_x - 0.5, far.rim_y + him3.body_half_height, 0.0)
	_run(far, b.cycle_s() * 2.0)
	check_eq(him3.tosses.size(), 0, "on the rim: not thrown")


# --- The route ----------------------------------------------------------------------------------------

func test_the_route_over_the_baskets_passes_the_graph_and_the_exit_rule_still_holds() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var problems: Array[String] = ProgressGraphScript.fryer_problems(layout, placed, reach)
	check(problems.is_empty(), "the fryer's checks: " + str(problems))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "progress graph: " + str(graph))
	var places: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.basket_places(_def(), placed, _m())
	check_eq(places.size(), 2, "a basket place per vat")
	var rims: Array[LayoutGeometryScript.Placed] = []
	for id: String in _def().rim_platform_ids:
		rims.append(LayoutGeometryScript.find(placed, id))
	for i: int in 2:
		var gap_in: float = places[i].left - rims[i].right
		var gap_out: float = rims[i + 1].left - places[i].right
		var drop: float = rims[i].top - places[i].top
		check(LayoutGeometryScript.can_hop(rims[i], places[i], reach) and LayoutGeometryScript.can_hop(places[i], rims[i + 1], reach), "vat %d: rim, basket, rim by plain hops" % i)
		check(not LayoutGeometryScript.can_hop(rims[i], rims[i + 1], reach), "vat %d: no hop across without the basket" % i)
		print("      [K4e1] vat %d: rim -> basket gap %.2f m, basket -> rim gap %.2f m, the basket's floor %.2f m under the rim top, its sides' tops %.2f m over it (one jump reaches %.2f m)" % [
			i, gap_in, gap_out, drop, _basket_def().side_height_cm * _m() - drop, reach.max_gap()])
	var up_calm: float = _basket_def().up_s + _basket_def().rattle_s
	check(up_calm >= 2.0 * ProgressGraphScript.hop_time_s(reach) + _basket_def().crossing_margin_s, "a basket's calm up time is enough for two hops and the margin (%.1f s)" % up_calm)


func test_without_the_cabinet_the_floor_route_is_open_and_the_check_says_so() -> void:
	var open: FryerDefScript = _def().duplicate(true) as FryerDefScript
	open.cabinet = false
	var problems: Array[String] = ProgressGraphScript.fryer_def_problems(open, "k4_rim_1", _placed(), _reach())
	check("no cabinet" in str(problems) and "not required" in str(problems), "a fryer with no cabinet is caught: " + str(problems))
	var low: FryerDefScript = _def().duplicate(true) as FryerDefScript
	low.body_height_cm = 10.0 # a stand a jump high
	var low_problems: Array[String] = ProgressGraphScript.fryer_def_problems(low, "k4_rim_1", _placed(), _reach())
	check(not low_problems.is_empty(), "a cabinet he can jump onto is caught: " + str(low_problems))


func test_a_widened_basket_gap_breaks_the_route() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_k4").platforms:
		if p.id == "k4_rim_3":
			p.gap_cm = 60.0 # the second vat: 60 cm, the basket's gaps 4.1 m each
	var problems: Array[String] = ProgressGraphScript.fryer_problems(layout, _placed(layout), _reach())
	check("is out of one hop" in str(problems), "a basket gap beyond one hop is caught: " + str(problems))
	var shy: FryerDefScript = _def().duplicate(true) as FryerDefScript
	shy.basket.up_s = 1.0
	shy.basket.rattle_s = 0.2
	var shy_problems: Array[String] = ProgressGraphScript.fryer_def_problems(shy, "k4_rim_1", _placed(), _reach())
	check("the crossing needs" in str(shy_problems), "a basket that is up too briefly to cross is caught: " + str(shy_problems))
	var jumpable: FryerDefScript = _def().duplicate(true) as FryerDefScript
	var layout2: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout2.section("kitchen_k4").platforms:
		if p.id == "k4_rim_2":
			p.gap_cm = 14.0 # a vat of 14 cm: 2.4 m, one plain hop across
	var narrow: Array[String] = ProgressGraphScript.fryer_def_problems(jumpable, "k4_rim_1", _placed(layout2), _reach())
	check("the baskets are not needed" in str(narrow), "a vat he can jump across makes the baskets optional, and it is caught: " + str(narrow))


func test_a_basket_counts_as_an_exit_only_in_its_up_phase() -> void:
	# A vat 40 cm wide has no rim within one jump of its middle; the basket would help, but only while it is up: the rule fails.
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_k4").platforms:
		if p.id == "k4_rim_2":
			p.gap_cm = 40.0
	var problems: Array[String] = ProgressGraphScript.fryer_problems(layout, _placed(layout), _reach())
	check("no quick way out" in str(problems), "the exit rule still fails for a vat too wide: " + str(problems))
	check("s of the baskets" in str(problems), "and it names the moment of the cycle when no basket was up to help: " + str(problems.slice(0, 2)))


# --- The cook's left hand ------------------------------------------------------------------------------

func test_the_left_hand_takes_the_handle_during_the_lift_and_the_shake_and_never_uses_the_right_hand() -> void:
	var fryer: FryerScript = _fryer()
	fryer.right_hand.set_enabled(false) # the right hand has its own tools since task 3c-ii-e2; here it is switched off
	var cook: Node3D = fryer.cook
	var b: BasketDefScript = _basket_def()
	var held: int = 0
	var right_used: int = 0
	var closest: float = INF
	var rested_far: float = 0.0
	var t: float = 0.0
	while t < b.cycle_s() * 2.0:
		fryer.step(DT)
		t += DT
		right_used += 1 if cook.has_hand_target(1) else 0
		var rising: BasketScript = null
		for basket: BasketScript in fryer.baskets:
			if b.is_rising(basket.phase()):
				rising = basket
		if rising != null:
			held += 1
			var grip: Vector3 = rising.grip_point() - Vector3(0.0, b.handle_thickness_cm * 0.0 + fryer.def.cook.hand_height_cm * _m() * 0.5, 0.0)
			closest = minf(closest, cook.hand_at(0).distance_to(grip))
			check(cook.has_hand_target(0), "the left hand is on a target while a basket rises")
		elif not cook.has_hand_target(0):
			rested_far = maxf(rested_far, cook.hand_at(0).distance_to(cook.rest_at(0)))
	check(held > 100, "the lift and shake were seen: %d ticks" % held)
	check(closest < 0.3, "the left hand is on the handle during the lift and the shake: %.2f m off" % closest)
	check_eq(right_used, 0, "the right hand's hooks stay clean")
	check(rested_far < 0.8, "between baskets the left hand rests again (it is within %.2f m of its rest)" % rested_far)
	check(fryer.cook.hand_anchor(1) != null and not cook.has_hand_target(1), "the right hand has its anchor and no target")


func test_the_baskets_and_the_shake_stand_still_when_the_fryer_is_off() -> void:
	var fryer: FryerScript = _fryer()
	_run(fryer, 9.5) # into the lift of basket 0
	var clocks: Array[float] = [fryer.baskets[0].clock, fryer.baskets[1].clock]
	var ys: Array[float] = [fryer.baskets[0].body.position.y, fryer.baskets[1].body.position.y]
	var hand: Vector3 = fryer.cook.hand_at(0)
	fryer.set_enabled(false)
	_run(fryer, 5.0)
	check(not fryer.baskets[0].enabled and not fryer.baskets[1].enabled, "set_enabled(false) reaches the baskets")
	check_eq([fryer.baskets[0].clock, fryer.baskets[1].clock], clocks, "the baskets' clocks stand")
	check_eq([fryer.baskets[0].body.position.y, fryer.baskets[1].body.position.y], ys, "and so do their solids")
	check_eq(fryer.cook.hand_at(0), hand, "and the cook's hand")
	fryer.set_enabled(true)
	_run(fryer, 1.0)
	check(fryer.baskets[0].clock > clocks[0] and fryer.baskets[0].enabled, "back on, they carry on")


# --- 라면, 튀김 ----------------------------------------------------------------------------------------

func test_a_ramen_treats_a_sinking_or_sunk_basket_as_a_hot_place() -> void:
	var fryer: FryerScript = _fryer()
	var basket: BasketScript = fryer.baskets[0]
	var b: BasketDefScript = _basket_def()
	for phase: BasketDefScript.Phase in [BasketDefScript.Phase.SINK, BasketDefScript.Phase.DOWN, BasketDefScript.Phase.LIFT]:
		basket.clock = b.phase_start(phase) + 0.1 - b.offset_for(0)
		check(basket.is_under() and fryer.hot_at(basket.center_x, fryer.rim_y + 3.0, 0.3), "%s: hot, whatever height he is at" % str(phase))
	basket.clock = 1.0 - b.offset_for(0)
	check(not basket.is_under(), "up: not under")
	check(not fryer.hot_at(basket.center_x, fryer.rim_y + 3.0, 0.3), "up: a probe high above is not hot")


func test_the_cabinet_is_solid_from_the_floor_to_the_stand_and_the_clogs_stand_behind_the_lane() -> void:
	var fryer: FryerScript = _fryer()
	var cabinet: StaticBody3D = fryer.get_node("Parts/Cabinet") as StaticBody3D
	check(cabinet != null, "a cabinet")
	if cabinet == null:
		return
	var box: BoxShape3D = (cabinet.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	check(absf(box.size.x - (fryer.right_x - fryer.left_x)) < 0.01, "as wide as the rims (%.2f m)" % box.size.x)
	check(absf(box.size.z - _lane_depth()) < 0.01, "the lane deep")
	var top: float = cabinet.position.y + box.size.y * 0.5
	var bottom: float = cabinet.position.y - box.size.y * 0.5
	check(absf(bottom - fryer.floor_y) < 0.01, "from the floor")
	check(absf(top + 3.0 * _m() - fryer.stand_y) < 0.01, "to the stand's slab")
	check(box.size.y > _reach().jump_height * 3.0, "far higher than a jump (%.1f m)" % box.size.y)
	check(fryer.cook_feet.position.z < -_lane_depth() * 0.5, "the cook's clogs stand behind the lane (z %.2f), not in the cabinet" % fryer.cook_feet.position.z)
