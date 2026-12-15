extends "res://tests/base_test.gd"
## Task 3c-ii-e2 (K4 part 2b: the cook's right hand, the skimmer's sweep and flick onto the high shelf, the tongs), fast checks on
## fresh instances (no autoload): the timeline (order, timing, the loop is one basket cycle), the skimmer is not oil, the skimmer
## never meets its basket, the fixed flick reaches the shelf (and the check fails when the launch is weakened), the shelf is an
## optional branch with a way down and a slot for the DDEOK, the tongs' targeting (him before a 튀김, the 0.6 s aimed at the start,
## the grab, the wiggle, the drop into the nearest vat), the basket route is still required, set_enabled. Real input / real
## physics: physics/test_kitchen_k4_hand_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const FryerDefScript := preload("res://hazards/fryer_def.gd")
const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const RightHandScript := preload("res://hazards/fryer_right_hand.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const FriedScript := preload("res://enemies/fried.gd")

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


func _hand_def() -> HandDefScript:
	return _def().right_hand


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## A stand-in for him: burn(), toss(), grab() and release_grab().
class Dummy extends Node3D:
	var burned: int = 0
	var tosses: Array[Vector2] = []
	var body_half_height: float = 0.32
	var held_by: Node = null
	var released: int = 0
	var invulnerable: bool = false

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		return true

	func toss(launch: Vector2) -> bool:
		tosses.append(launch)
		return true

	func grab(by: Node) -> bool:
		if held_by != null:
			return false
		held_by = by
		return true

	func release_grab() -> void:
		held_by = null
		released += 1

	func is_invulnerable() -> bool:
		return invulnerable


func _fryer(def: FryerDefScript = null) -> FryerScript:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var fryer: FryerScript = _free_later(FryerScript.new()) as FryerScript
	fryer.def = def if def != null else _def()
	fryer.m_per_cm = _m()
	var rims: Array[Vector2] = []
	for id: String in fryer.def.rim_platform_ids:
		var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		rims.append(Vector2(rim.left, rim.right))
	fryer.setup(rims, LayoutGeometryScript.find(placed, "k4_rim_1").top, LayoutGeometryScript.find(placed, "k4_floor").top, _lane_depth(), SEED, 1)
	fryer.spawner.set_enabled(false)
	return fryer


func _dummy(at: Vector3) -> Dummy:
	var d: Dummy = _free_later(Dummy.new()) as Dummy
	d.position = at
	return d


## A 튀김 of the fryer's def, standing at `at` (the origin is its feet), alive.
func _piece(fryer: FryerScript, at: Vector3) -> FriedScript:
	var piece: FriedScript = fryer.spawn_piece("fried_small", 0, at.x, at.x)
	fryer._flights.clear()
	piece.set_physics_process(true)
	fryer._place(piece, at)
	return piece


## Puts the right hand's clock `into` seconds into `kind`'s segment of the loop (loop number 0), ready for the next step.
func _seek(fryer: FryerScript, kind: int, into: float) -> void:
	var hand: RightHandScript = fryer.right_hand
	hand.clock = _hand_def().segment_start(kind) + into - _hand_def().loop_offset_s
	hand._seg_key = -1


func _on_rim(fryer: FryerScript, index: int, along: float = 0.5) -> Vector3:
	var rim: Vector2 = fryer.right_hand.rims[index]
	return Vector3(lerpf(rim.x, rim.y, along), fryer.rim_y + 0.32, 0.0)


# --- The timeline --------------------------------------------------------------------------------------

func test_the_loop_is_sweep_pause_tongs_pause_and_one_basket_cycle_long() -> void:
	var h: HandDefScript = _hand_def()
	check_eq(h.sweep_s, 2.7, "the sweep 2.7 s")
	check_eq(h.pause_after_sweep_s, 2.0, "pause 2.0 s")
	check_eq(h.tongs_s, 3.5, "the tongs' turn 3.5 s")
	check_eq(h.pause_after_tongs_s, 2.0, "pause 2.0 s")
	check(absf(h.loop_s() - 10.2) < 0.0001, "10.2 s a loop: %.3f" % h.loop_s())
	check(absf(h.loop_s() - _def().basket.cycle_s()) < 0.0001, "the same as one basket cycle (the skimmer meets vat B only while its basket is sunk)")
	check(h.problems(_def().basket).is_empty(), "the data's own check: " + str(h.problems(_def().basket)))
	var cases: Array = [[0.0, HandDefScript.Kind.SWEEP], [2.69, HandDefScript.Kind.SWEEP], [2.7, HandDefScript.Kind.PAUSE_A],
		[4.69, HandDefScript.Kind.PAUSE_A], [4.7, HandDefScript.Kind.TONGS], [8.19, HandDefScript.Kind.TONGS],
		[8.2, HandDefScript.Kind.PAUSE_B], [10.19, HandDefScript.Kind.PAUSE_B], [10.2, HandDefScript.Kind.SWEEP], [17.0, HandDefScript.Kind.TONGS],
		[25.0, HandDefScript.Kind.PAUSE_A]]
	for c: Array in cases:
		check_eq(int(h.segment_at(float(c[0]))["kind"]), int(c[1]), "at %.2f s of the clock" % float(c[0]))
	var seg: Dictionary = h.segment_at(6.0)
	check(absf(float(seg["local"]) - 1.3) < 0.0001 and absf(float(seg["length"]) - 3.5) < 0.0001, "6.0 s is 1.3 s into the tongs' turn: " + str(seg))


func test_a_run_of_the_fryer_does_one_sweep_and_one_tongs_turn_per_loop_in_that_order() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var player: Dummy = _dummy(Vector3(-50.0, fryer.rim_y + 0.32, 0.0)) # far away: no target
	fryer.target_player = player
	var order: Array[int] = []
	for i: int in roundi(_hand_def().loop_s() * 2.0 * 60.0) - 3:
		fryer.step(DT)
		var kind: int = int(_hand_def().segment_at(hand.clock)["kind"])
		if order.is_empty() or order[-1] != kind:
			order.append(kind)
	check_eq(order.slice(0, 6), [0, 1, 2, 3, 0, 1] as Array[int], "sweep, pause, tongs, pause, sweep, pause")
	check_eq(hand.sweeps, 2, "two sweeps in two loops")
	check_eq(hand.turns, 2, "two tongs turns in two loops (the second just started)")


func test_one_tool_is_in_the_hand_at_a_time_and_the_other_rests_on_the_panel_behind_the_lane() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var player: Dummy = _dummy(_on_rim(fryer, 1))
	fryer.target_player = player
	var panel_top: float = fryer.rim_y + fryer.def.panel_height_cm * _m()
	var worst_both: int = 0
	var skimmer_rest: Vector3 = Vector3.ZERO
	var tongs_rest: Vector3 = Vector3.ZERO
	var half: float = _lane_depth() * 0.5
	for i: int in roundi(_hand_def().loop_s() * 60.0):
		fryer.step(DT)
		var seg: Dictionary = _hand_def().segment_at(hand.clock)
		var kind: int = int(seg["kind"])
		if i == 0:
			skimmer_rest = hand.skimmer.head_top
			tongs_rest = hand.tongs.tip
		var skimmer_away: bool = hand.skimmer.head_top.distance_to(skimmer_rest) > 0.05
		var tongs_away: bool = hand.tongs.tip.distance_to(tongs_rest) > 0.05
		if skimmer_away and tongs_away:
			worst_both += 1
		if kind == HandDefScript.Kind.PAUSE_A or kind == HandDefScript.Kind.PAUSE_B:
			check(not skimmer_away and not tongs_away, "in a pause both tools rest")
		if not skimmer_away:
			check(hand.skimmer.head_top.z + hand.skimmer.head_width_m() * 0.5 < -half + 0.01, "the resting skimmer is behind the lane")
			check(hand.skimmer.head_top.y >= panel_top - 0.02, "and on the panel's top: y %.2f, panel %.2f" % [hand.skimmer.head_top.y, panel_top])
		if not tongs_away:
			check(hand.tongs.tip.z < -half and hand.tongs.tip.y >= panel_top - 0.02, "the resting tongs lie on the panel behind the lane")
	check_eq(worst_both, 0, "never both tools away from the panel at once")


# --- The skimmer ---------------------------------------------------------------------------------------

func test_standing_on_the_skimmer_is_not_being_in_the_oil_and_it_carries_him_across() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	var vat = fryer.vats[h.vat_index]
	var player: Dummy = _dummy(Vector3.ZERO)
	fryer.target_player = player
	_seek(fryer, HandDefScript.Kind.SWEEP, h.reach_s + h.carry_s + h.lower_s + 0.3)
	hand.step(DT, player)
	var head: Vector3 = hand.skimmer.head_top
	check(absf(head.y - (vat.oil_y + h.head_over_oil_cm * _m())) < 0.02, "skimming: its top is the data's %.1f cm over the oil" % h.head_over_oil_cm)
	check(head.y - vat.oil_y > 0.05 + 0.005, "more than the oil's own band (0.05 m) over it: %.3f m" % (head.y - vat.oil_y))
	check(fryer.vat_at(head.x, head.y) == null, "a body with its feet on the head is not in the vat's oil")
	check(fryer.vat_at(head.x, vat.float_y) != null, "(while one floating in the oil is)")
	player.position = Vector3(head.x, head.y + player.body_half_height, 0.0)
	var first_x: float = head.x
	for i: int in 25:
		hand.step(DT, player)
		player.position.x = hand.skimmer.head_top.x # he rides: the head carries him (the physics test does it for real)
		fryer._step_oil(DT, player)
	check(hand.skimmer.head_top.x > first_x + 0.5, "the head moves across the oil: %.2f m" % (hand.skimmer.head_top.x - first_x))
	check_eq(player.burned, 0, "riding it, no burn at all")
	check(absf(hand.skimmer.head_top.y - head.y) < 0.02, "at the oil's surface the whole way")


func test_the_skimmer_head_never_meets_its_basket_and_a_loop_out_of_step_would() -> void:
	var def: FryerDefScript = _def()
	var problems: Array[String] = ProgressGraphScript.fryer_hand_problems(def, _placed(), _reach(), _rims(_placed()), "fryer")
	check(problems.is_empty(), "the data's sweep clears the basket: " + str(problems))
	var late: FryerDefScript = def.duplicate(true) as FryerDefScript
	late.right_hand.loop_offset_s = 4.0 # the sweep would come while basket B is up
	var caught: Array[String] = ProgressGraphScript.fryer_hand_problems(late, _placed(), _reach(), _rims(_placed()), "fryer")
	check("basket's sides" in " ".join(caught), "a sweep over a basket that is up is caught: " + str(caught))
	var longer: FryerDefScript = def.duplicate(true) as FryerDefScript
	longer.right_hand.pause_after_tongs_s = 3.0
	check("whole number of basket cycles" in " ".join(longer.right_hand.problems(longer.basket)), "a loop that is not a basket cycle is caught: " + str(longer.right_hand.problems(longer.basket)))


func _rims(placed: Array[LayoutGeometryScript.Placed]) -> Array[LayoutGeometryScript.Placed]:
	var out: Array[LayoutGeometryScript.Placed] = []
	for id: String in _def().rim_platform_ids:
		out.append(LayoutGeometryScript.find(placed, id))
	return out


func test_the_flick_throws_what_is_on_the_head_on_one_fixed_arc_and_only_that() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	var on: Dummy = _dummy(Vector3.ZERO)
	var off: Dummy = _dummy(Vector3(-5.0, 3.0, 0.0))
	fryer.target_player = on
	var thrown: Array = []
	hand.flicked.connect(func(things: Array) -> void: thrown.append_array(things))
	_seek(fryer, HandDefScript.Kind.SWEEP, h.launch_time() - 1.5 * DT)
	hand.step(DT, on) # the tick before the flick
	on.position = Vector3(hand.skimmer.head_top.x, hand.skimmer.head_top.y + on.body_half_height, 0.0)
	var piece: FriedScript = _piece(fryer, Vector3(hand.skimmer.head_top.x - 0.5, hand.skimmer.head_top.y, 0.0))
	var far: FriedScript = _piece(fryer, Vector3(hand.skimmer.head_top.x + 40.0, hand.skimmer.head_top.y, 0.0))
	check(on.tosses.is_empty(), "not thrown before the flick")
	hand.step(DT, on) # the flick
	check_eq(on.tosses.size(), 1, "thrown once")
	check_eq(on.tosses[0], h.launch_mps, "with the launch of the data")
	check(piece.velocity.is_equal_approx(Vector3(h.launch_mps.x, h.launch_mps.y, 0.0)), "a 튀김 on the head is thrown on the same arc: " + str(piece.velocity))
	check(far.velocity.length() < 0.01, "one that is not on it stays")
	check_eq(thrown.size(), 2, "the signal names the two it threw")
	check_eq(hand.flicks, 1, "one flick")
	for i: int in 12:
		hand.step(DT, on)
	check_eq(on.tosses.size(), 1, "and once only")
	# The same flick again does the same.
	_seek(fryer, HandDefScript.Kind.SWEEP, h.launch_time() - 1.5 * DT)
	hand.step(DT, on)
	on.position = Vector3(hand.skimmer.head_top.x, hand.skimmer.head_top.y + on.body_half_height, 0.0)
	hand.step(DT, on)
	check_eq(on.tosses.size(), 2, "thrown again")
	check_eq(on.tosses[1], on.tosses[0], "every flick is the same arc")
	check(off.tosses.is_empty(), "(a body off the head is not touched)")


# --- The shelf -----------------------------------------------------------------------------------------

func test_the_fixed_flick_reaches_the_shelf_from_anywhere_on_the_head_and_a_weaker_one_does_not() -> void:
	var def: FryerDefScript = _def()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var rims: Array[LayoutGeometryScript.Placed] = _rims(placed)
	check(ProgressGraphScript.fryer_hand_problems(def, placed, _reach(), rims, "fryer", _layout()).is_empty(), "the data's flick lands on the shelf")
	var h: HandDefScript = def.right_hand
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, h.shelf_platform_id)
	var m: float = _m()
	var vl: float = (rims[1].right - rims[0].left) / m
	var vr: float = (rims[2].left - rims[0].left) / m
	var pose: Dictionary = h.skimmer_at(h.launch_time(), vl, vr, def.oil_below_rim_cm + h.rest_over_rim_cm)
	var oil_y: float = rims[0].top - def.oil_below_rim_cm * m
	var feet: float = oil_y + float(pose["y"]) * m
	var x: float = rims[0].left + float(pose["x"]) * m
	var middle: Dictionary = HandDefScript.flick_landing(_reach().tuning, h.launch_mps, x, feet, shelf.left, shelf.right, shelf.top)
	check(bool(middle["lands"]), "from the middle of the head he lands on the shelf: " + str(middle))
	print("      [K4e2] the flick lands %.2f m from the fryer's left end (%.0f cm), on the shelf %.0f..%.0f cm; in the air %.2f s; feet %.2f m over its top at its side" % [
		float(middle["x"]) - rims[0].left, (float(middle["x"]) - rims[0].left) / m, (shelf.left - rims[0].left) / m, (shelf.right - rims[0].left) / m, float(middle["t"]), float(middle["clear"])])
	var weaker: Array[Vector2] = [h.launch_mps * 0.7, Vector2(h.launch_mps.x, h.launch_mps.y * 0.6), Vector2(h.launch_mps.x * 0.5, h.launch_mps.y), Vector2(h.launch_mps.x * 1.6, h.launch_mps.y)]
	for launch: Vector2 in weaker:
		var weak: FryerDefScript = def.duplicate(true) as FryerDefScript
		weak.right_hand.launch_mps = launch
		var caught: Array[String] = ProgressGraphScript.fryer_hand_problems(weak, placed, _reach(), rims, "fryer", _layout())
		check(not caught.is_empty() and ("does not land" in " ".join(caught) or "shelf's side" in " ".join(caught) or "very end" in " ".join(caught)), "a launch of %s is caught: %s" % [str(launch), str(caught)])
	var same: Dictionary = HandDefScript.flick_landing(_reach().tuning, h.launch_mps, x, feet, shelf.left, shelf.right, shelf.top)
	check_eq(same["x"], middle["x"], "the arc is the same every time (no random)")


func test_the_shelf_is_the_required_way_on_out_of_every_jump_with_the_loft_up_from_it_and_a_slot_for_the_ddeok() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var reach: JumpReachScript = _reach()
	var def: FryerDefScript = _def()
	var h: HandDefScript = def.right_hand
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, h.shelf_platform_id)
	var rims: Array[LayoutGeometryScript.Placed] = _rims(placed)
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_floor")
	var m: float = _m()
	check(shelf != null and not shelf.chain and not shelf.def.main_path, "the shelf is off the hop chain (only the flick gets there; since 3c-iii-a2-1 it is the way on)")
	check(absf((shelf.top - rims[0].top) - 40.0 * m) < 0.01, "its top is 40 cm over the rims (130 cm over the floor)")
	check(shelf.top - rims[0].top > reach.jump_height + def.basket.toss_up_mps * def.basket.toss_up_mps / (2.0 * reach.tuning.gravity) + 1.0,
		"out of a jump and a basket's toss: %.2f m over the rim, jump %.2f m" % [shelf.top - rims[0].top, reach.jump_height])
	for p: LayoutGeometryScript.Placed in placed:
		if p != shelf and p.def.kind != "floor" and p.def.kind != "existing" and p.top <= shelf.top:
			check(not LayoutGeometryScript.can_hop(p, shelf, reach), "no plain hop onto the shelf from '%s'" % p.def.id)
	check(shelf.left > rims[2].right and shelf.right > rims[2].right + 1.0, "it starts right of the fryer and runs past it")
	check(shelf.length() > 36.0 * m, "longer than before (96 cm): the filing cabinet's drawers stand on its right end")
	var cab: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_cab_1")
	check(cab != null and cab.left >= shelf.left and cab.right <= shelf.right, "the first drawer is on the shelf")
	print("      [K4e2] the shelf: top %.0f cm over the floor, %.0f cm long, %.0f..%.0f cm from the fryer's left end; the way on is up the filing cabinet to the loft (%.2f m over the floor)" % [
		(shelf.top - lane.top) / m, shelf.length() / m, (shelf.left - rims[0].left) / m, (shelf.right - rims[0].left) / m,
		LayoutGeometryScript.find(placed, "k4_loft").top - lane.top])
	var slot: Resource = null
	for marker: Resource in layout.section("kitchen_k4").markers:
		if marker.id == h.shelf_marker_id:
			slot = marker
	check(slot != null and slot.platform_id == "k4_shelf", "an empty named slot on the shelf for the DDEOK: " + str(slot))
	var no_slot: MapLayoutScript = layout.duplicate(true) as MapLayoutScript
	no_slot.section("kitchen_k4").markers.clear()
	check("hidden-spot slot" in " ".join(ProgressGraphScript.fryer_problems(no_slot, _placed(no_slot), reach)), "a layout without the slot is caught")
	# The whole map passes with the shelf as the way on.
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "the progress graph passes: " + str(graph))
	# A shelf that is too low is caught (a jump from a basket's toss gets there).
	var low: MapLayoutScript = layout.duplicate(true) as MapLayoutScript
	for p: Resource in low.section("kitchen_k4").platforms:
		if p.id == "k4_shelf":
			p.rise_cm = 12.0
	check(not ProgressGraphScript.fryer_problems(low, _placed(low), reach).is_empty(), "a low shelf is caught: " + str(ProgressGraphScript.fryer_problems(low, _placed(low), reach).slice(0, 2)))
	# A shelf on the hop chain would be counted as reachable by hops: caught.
	var chained: MapLayoutScript = layout.duplicate(true) as MapLayoutScript
	for p: Resource in chained.section("kitchen_k4").platforms:
		if p.id == "k4_shelf":
			p.main_path = true
	check("hop chain" in " ".join(ProgressGraphScript.fryer_problems(chained, _placed(chained), reach)), "a shelf on the hop chain is caught")
	# A shelf pushed past the floor's end is not over the floor lane.
	var closed: MapLayoutScript = layout.duplicate(true) as MapLayoutScript
	for p: Resource in closed.section("kitchen_k4").platforms:
		if p.id == "k4_shelf":
			p.length_cm = 900.0 # runs past the floor's end (880 cm)
	check("not over the floor lane" in " ".join(ProgressGraphScript.fryer_problems(closed, _placed(closed), reach)), "a shelf beyond the floor is caught")


func test_the_basket_route_is_still_required_and_the_oil_exit_rule_still_holds() -> void:
	var def: FryerDefScript = _def()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var rims: Array[LayoutGeometryScript.Placed] = _rims(placed)
	check(ProgressGraphScript.fryer_route_problems(def, placed, _reach(), rims, "fryer").is_empty(), "the route over the baskets passes")
	check(ProgressGraphScript.fryer_def_problems(def, "k4_rim_1", placed, _reach(), _layout()).is_empty(), "the fryer's own checks, the exit rule among them, pass: " + str(ProgressGraphScript.fryer_def_problems(def, "k4_rim_1", placed, _reach(), _layout())))
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, _hand_def().shelf_platform_id)
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_floor")
	check(not LayoutGeometryScript.can_hop(rims[2], shelf, _reach()) and not LayoutGeometryScript.can_hop(rims[1], shelf, _reach()), "the shelf is no way past the baskets by hops")
	check(rims[0].top - def.body_height_cm * _m() - lane.top > _reach().jump_height, "the cabinet still closes the floor under the fryer")
	var jumpable: FryerDefScript = def.duplicate(true) as FryerDefScript
	var layout2: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout2.section("kitchen_k4").platforms:
		if p.id == "k4_rim_2":
			p.gap_cm = 14.0
	check("the baskets are not needed" in " ".join(ProgressGraphScript.fryer_def_problems(jumpable, "k4_rim_1", _placed(layout2), _reach())), "a vat he can jump across still makes the baskets optional, and it is caught")


# --- The tongs: targeting --------------------------------------------------------------------------------

func test_the_tongs_go_for_him_when_he_is_on_a_rim_a_basket_or_in_the_skimmers_reach_before_any_튀김() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var piece: FriedScript = _piece(fryer, _on_rim(fryer, 2, 0.5) - Vector3(0.0, 0.32, 0.0))
	# On rim 2: him.
	var d: Dummy = _dummy(_on_rim(fryer, 1))
	var t: Dictionary = hand.choose_target(d)
	check_eq(String(t["kind"]), "ddeok", "he is on rim 2: him, though a 튀김 stands on rim 3")
	check(absf(float((t["at"] as Vector3).x) - d.position.x) < 0.001 and absf(float((t["at"] as Vector3).y) - fryer.rim_y) < 0.001, "at his spot, on the rim's top: " + str(t["at"]))
	# On basket A.
	var basket = fryer.baskets[0]
	d.position = Vector3(basket.center_x, basket.floor_top() + 0.32, 0.0)
	check_eq(String(hand.choose_target(d)["kind"]), "ddeok", "on a basket: him")
	check_eq(String(hand.choose_target(d)["zone"]), "basket", "(the basket)")
	# In the swept vat's reach (floating in the oil, or on the skimmer).
	var vat = fryer.vats[_hand_def().vat_index]
	d.position = Vector3(vat.left_x + 0.4, vat.float_y + 0.32, 0.0)
	check_eq(String(hand.choose_target(d)["zone"]), "skimmer", "in the skimmer's reach zone: him")
	# In the air high up (on the shelf), or far away: not him; the 튀김 on the rim.
	d.position = Vector3(_on_rim(fryer, 2).x, fryer.rim_y + 9.0, 0.0)
	var t2: Dictionary = hand.choose_target(d)
	check_eq(String(t2["kind"]), "fried", "not on anything the tongs go for (up on the shelf): the 튀김 on rim 3")
	check(t2["piece"] == piece, "that very 튀김")
	d.position = Vector3(-60.0, fryer.rim_y + 0.32, 0.0)
	check_eq(String(hand.choose_target(d)["kind"]), "fried", "out of the tongs' reach: the 튀김 too")
	piece.alive = false
	check_eq(String(hand.choose_target(d)["kind"]), "none", "and with no 튀김 either: nothing, the turn is skipped")


func test_the_tongs_cannot_reach_the_floor_or_the_far_left_rim_at_the_true_scale_of_the_cook() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var shoulder: Vector3 = fryer.cook.shoulder(1)
	check(hand.reach_m() > 0.0 and hand.reach_m() < 20.0, "his arm and the tongs reach %.1f m together" % hand.reach_m())
	check(not hand.reachable(shoulder.x, fryer.floor_y), "the floor is %.1f m under his shoulder: out of reach" % (shoulder.y - fryer.floor_y))
	check(not hand.reachable(fryer.left_x + 4.0 * _m(), fryer.rim_y), "the first rim, far from him: out of reach")
	check(hand.reachable(fryer.baskets[1].center_x, fryer.baskets[1].floor_top()), "a basket is within reach")
	var piece: FriedScript = _piece(fryer, Vector3(shoulder.x, fryer.floor_y, 0.0))
	check_eq(String(hand.choose_target(null)["kind"]), "none", "a 튀김 on the floor is not a target here: out of reach")
	piece.alive = false


func test_the_target_is_chosen_at_the_start_of_the_turn_and_the_telegraph_is_the_datas_0_6_s() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	var d: Dummy = _dummy(_on_rim(fryer, 1, 0.3))
	fryer.target_player = d
	var start_x: float = d.position.x
	_seek(fryer, HandDefScript.Kind.TONGS, 0.0)
	hand.step(DT, d)
	check_eq(hand.aim_kind, "ddeok", "aimed at him")
	check(absf(hand.aim_at.x - start_x) < 0.001, "at where he was when the turn started")
	d.position.x += 4.0 # he walks away
	var shown_at: float = -1.0
	var hidden_at: float = -1.0
	for i: int in 120:
		hand.step(DT, d)
		var local: float = float(h.segment_at(hand.clock)["local"])
		if shown_at < 0.0 and hand.tongs.shadow_shown:
			shown_at = local
		if shown_at >= 0.0 and hidden_at < 0.0 and not hand.tongs.shadow_shown:
			hidden_at = local
	check(absf(hand.aim_at.x - start_x) < 0.001, "the spot did not follow him")
	check(absf(shown_at - h.t_arrive()) < 0.03, "the shadow appears as the tongs open over the spot (%.2f s)" % shown_at)
	check(absf((hidden_at - shown_at) - (h.aim_s + h.close_s)) < 0.06, "it stays for the 0.6 s telegraph and the snap: %.2f s" % (hidden_at - shown_at))
	check_eq(h.aim_s, 0.6, "the telegraph is 0.6 s in the data")
	check_eq(hand.grabs, 0, "he moved: the jaws shut on nothing")
	check_eq(d.burned, 0, "(no damage)")
	check_eq(hand.misses, 1, "a miss")
	check(d.held_by == null, "and he is free")


# --- The tongs: the grab, the wiggle, the drop -------------------------------------------------------------

## Runs the tongs' turn from its start until `seconds` into it, with him standing still.
func _run_turn(fryer: FryerScript, d: Dummy, seconds: float) -> void:
	_seek(fryer, HandDefScript.Kind.TONGS, 0.0)
	fryer.right_hand.step(DT, d)
	for i: int in roundi(seconds * 60.0):
		fryer.right_hand.step(DT, d)


func test_the_tongs_hold_him_without_damage_and_wiggling_in_time_frees_him_where_he_is() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	var d: Dummy = _dummy(_on_rim(fryer, 1, 0.3))
	fryer.target_player = d
	_run_turn(fryer, d, h.t_grip_end() + 0.1)
	check_eq(hand.grabs, 1, "the jaws shut on him")
	check(d.held_by == hand, "held by the tongs")
	check_eq(d.burned, 0, "no damage")
	check(d.position.y > fryer.rim_y + 0.32 + 0.3, "lifted a little off the rim: %.2f m" % (d.position.y - fryer.rim_y - 0.32))
	var at: Vector3 = d.position
	# Wiggle: left, right, left, right (4 alternations) well inside the 2.0 s window.
	for dir: int in [-1, 1, -1, 1]:
		for i: int in 6:
			hand.step(DT, d)
		hand.wiggle_press(dir)
	check_eq(hand.escapes, 1, "four alternations free him")
	check(d.held_by == null and d.released == 1, "released")
	check(absf(d.position.x - at.x) < 0.001, "he drops where he is (his x: %.2f)" % d.position.x)
	check_eq(hand.drops, 0, "not dropped into the oil")
	for i: int in 90:
		hand.step(DT, d)
	check_eq(d.burned, 0, "and nothing hurts him")
	check(hand.tongs_state == RightHandScript.Tongs.IDLE, "the tongs went back")


func test_failing_to_wiggle_in_2_s_drops_him_into_the_nearest_vats_oil_beside_the_basket() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	check_eq(h.wiggle_s, 2.0, "the wiggle window is 2.0 s")
	for case: Array in [[1, 0.3, 0], [2, 0.7, 1]]: # a rim, along it; the vat that is nearest
		var d: Dummy = _dummy(_on_rim(fryer, int(case[0]), float(case[1])))
		fryer.target_player = d
		var vat_index: int = int(case[2])
		var dropped: Array = []
		var cb: Callable = func(thing: Node3D, vat: int) -> void: dropped.append([thing, vat])
		hand.dropped.connect(cb)
		_run_turn(fryer, d, h.t_wiggle_end() - 0.05)
		check(d.held_by == hand and d.released == 0, "case %s: still held at the end of the window" % str(case))
		for i: int in 40:
			hand.step(DT, d)
		check_eq(dropped.size(), 1, "case %s: dropped once" % str(case))
		check(d.held_by == null, "and let go")
		check_eq(int(dropped[0][1]), vat_index, "into the nearest vat (%d)" % vat_index)
		var vat = fryer.vats[vat_index]
		var basket = fryer.baskets[vat_index]
		check(d.position.x > vat.left_x and d.position.x < vat.right_x, "over that vat: x %.2f in %.2f..%.2f" % [d.position.x, vat.left_x, vat.right_x])
		check(d.position.x < basket.left_x() - 0.3 or d.position.x > basket.right_x() + 0.3, "in the free strip beside the basket (he does not land on it)")
		check(d.position.y > fryer.rim_y, "over the rim, he will fall into the oil: y %.2f" % d.position.y)
		check_eq(d.burned, 0, "the cook's grab itself never hurts")
		hand.dropped.disconnect(cb)
		hand.release_all()
		hand.clock = 0.0
		hand._seg_key = -1
		hand.tongs_state = RightHandScript.Tongs.IDLE
		d.position = Vector3(500.0, 0.0, 0.0)


func test_a_튀김_the_tongs_catch_is_dropped_into_the_nearest_vat_and_refried() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var h: HandDefScript = _hand_def()
	var piece: FriedScript = _piece(fryer, Vector3(_on_rim(fryer, 2, 0.5).x, fryer.rim_y, 0.0))
	piece.receive_attack("stomp", 1.0)
	piece.receive_attack("stomp", 1.0)
	check(piece.durability_lost() > 0, "worn")
	var far: Dummy = _dummy(Vector3(-60.0, fryer.rim_y, 0.0)) # he is out of reach
	fryer.target_player = far
	var dropped: Array = []
	hand.dropped.connect(func(thing: Node3D, vat: int) -> void: dropped.append([thing, vat]))
	_run_turn(fryer, far, h.t_grip_end() + 0.05)
	check_eq(hand.aim_kind, "fried", "aimed at the 튀김 (he is out of reach)")
	check_eq(hand.grabs, 1, "caught")
	check(hand.held == piece and not piece.is_physics_processing(), "held by the tongs (not him), frozen in them")
	for i: int in 40:
		hand.step(DT, far)
	check_eq(dropped.size(), 1, "dropped without a wiggle (a 튀김 does not wiggle)")
	var vat_index: int = int(dropped[0][1])
	check_eq(vat_index, 1, "into the nearest vat, the one by rim 3")
	var vat = fryer.vats[vat_index]
	var at: Vector3 = fryer._world_pos(piece)
	check(at.x > vat.left_x and at.x < vat.right_x and at.y > fryer.rim_y, "over that vat: " + str(at))
	check(fryer.refry(piece), "and the oil re-fries it: its durability is back")
	check_eq(piece.durability_lost(), 0, "full")
	check(piece.alive, "alive")


func test_nothing_to_grab_means_a_skipped_turn_and_a_grab_of_him_needs_no_i_frames() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var d: Dummy = _dummy(Vector3(-60.0, fryer.rim_y, 0.0))
	fryer.target_player = d
	_run_turn(fryer, d, 1.0)
	check_eq(hand.skipped, 1, "no target: the turn is skipped")
	check(not hand.tongs.shadow_shown and hand.tongs.tip.z < 0.0, "the tongs stay on the panel")
	var d2: Dummy = _dummy(_on_rim(fryer, 1, 0.3))
	d2.invulnerable = true
	fryer.target_player = d2
	_run_turn(fryer, d2, _hand_def().t_grip_end() + 0.05)
	check(d2.held_by == null and hand.grabs == 0, "he is in his i-frames: the jaws close on nothing")


# --- set_enabled -------------------------------------------------------------------------------------------

func test_the_right_hand_and_its_tools_stand_still_when_the_fryer_is_off() -> void:
	var fryer: FryerScript = _fryer()
	var hand: RightHandScript = fryer.right_hand
	var d: Dummy = _dummy(_on_rim(fryer, 1, 0.3))
	fryer.target_player = d
	for i: int in 100:
		fryer.step(DT)
	var clock: float = hand.clock
	var head: Vector3 = hand.skimmer.head_top
	var tip: Vector3 = hand.tongs.tip
	var target: Vector3 = fryer.cook.hand_at(1)
	fryer.set_enabled(false)
	check(not hand.enabled, "set_enabled(false) reaches the right hand")
	for i: int in 600:
		fryer.step(DT)
		hand.step(DT, d)
	check_eq(hand.clock, clock, "its clock stands")
	check_eq(hand.skimmer.head_top, head, "and the skimmer")
	check_eq(hand.tongs.tip, tip, "and the tongs")
	check_eq(fryer.cook.hand_at(1), target, "and the cook's hand")
	fryer.set_enabled(true)
	for i: int in 30:
		fryer.step(DT)
	check(hand.clock > clock, "on again, it carries on")


func test_the_left_hand_and_the_baskets_are_not_touched_by_the_right_hand() -> void:
	var fryer: FryerScript = _fryer()
	var quiet: FryerScript = _fryer()
	quiet.right_hand.set_enabled(false)
	var d: Dummy = _dummy(Vector3(-60.0, 0.0, 0.0))
	fryer.target_player = d
	quiet.target_player = d
	var worst: float = 0.0
	for i: int in roundi(_def().basket.cycle_s() * 60.0):
		fryer.step(DT)
		quiet.step(DT)
		worst = maxf(worst, fryer.cook.hand_at(0).distance_to(quiet.cook.hand_at(0)))
		for k: int in 2:
			worst = maxf(worst, fryer.baskets[k].body.position.distance_to(quiet.baskets[k].body.position))
	check(worst < 0.0001, "with and without the right hand, the left hand and both baskets do exactly the same (%.5f m apart)" % worst)
