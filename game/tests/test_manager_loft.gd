extends "res://tests/base_test.gd"
## Task 3c-iii-a2-1 (the manager's office loft: the shelf route is required, the pre-boss 찜기 on the manager's desk on a 부르스타, the
## manager and an employee behind a folding screen, the one-way drop toward the arena), fast checks on fresh instances (no autoload): the
## route is required (and the graph fails without the flick), the floor past the fryer can climb back to rim 3, every rise is within a safe
## jump, the 찜기 on the desk passes the checks, the temporary step is flagged and the only way up to the desk, the drop is one way, the staging
## (whole bodies behind the screen, only legs and feet showing, nothing in the lane, no collider, no text), the rocking is data-driven and
## stands still when switched off. Real input / real physics: physics/test_manager_loft_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const LoftScript := preload("res://hazards/manager_loft.gd")
const LoftDefScript := preload("res://hazards/manager_loft_def.gd")
const PieceDefScript := preload("res://hazards/manager_loft_piece_def.gd")

const LOFT_DEF_PATH := "res://data/loft/manager_loft.tres"
const FRYER_DEF_PATH := "res://data/fryer/fryer.tres"
const ROUTE_IDS: Array[String] = ["k4_shelf", "k4_cab_1", "k4_cab_2", "k4_cab_3", "k4_cab_4", "k4_loft",
	"k4_binder_1", "k4_binder_2", "k4_binder_3", "k4_binder_4", "k4_binder_5", "k4_binder_6", "k4_binder_7", "k4_desk"]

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


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), anchor)


func _def() -> LoftDefScript:
	return load(LOFT_DEF_PATH) as LoftDefScript


func _plat(placed: Array[LayoutGeometryScript.Placed], id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, id)


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## The loft built on its own at the layout's place (not in the tree).
func _loft(def: LoftDefScript = null) -> LoftScript:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LoftScript = _free_later(LoftScript.new()) as LoftScript
	loft.def = def if def != null else _def()
	loft.m_per_cm = _m()
	var p: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	loft.setup(p.left, p.top, _lane_depth())
	return loft


func _loft_problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())


func _without_platforms(ids: Array[String]) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_k4")
	var kept: Array = []
	for p: Resource in section.platforms:
		if not ids.has(p.id):
			kept.append(p)
	section.platforms.clear()
	for p: Resource in kept:
		section.platforms.append(p)
	return layout


func _without_marker(id: String) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_k4")
	var kept: Array = []
	for marker: Resource in section.markers:
		if marker.id != id:
			kept.append(marker)
	section.markers.clear()
	for marker: Resource in kept:
		section.markers.append(marker)
	return layout


# --- Idea 1: the shelf route is required -------------------------------------------------------------------

func test_the_whole_map_passes_with_the_loft_checks_in() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	check(LayoutGeometryScript.validate(placed, _reach(), layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, _reach(), layout)))
	check(ProgressGraphScript.loft_problems(layout, placed, _reach()).is_empty(), "the loft checks: " + str(ProgressGraphScript.loft_problems(layout, placed, _reach())))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "progress graph: " + str(graph))
	check(ProgressGraphScript.fryer_problems(layout, placed, _reach()).is_empty(), "the fryer's checks: " + str(ProgressGraphScript.fryer_problems(layout, placed, _reach())))


func test_the_way_on_is_the_flick_then_the_shelf_the_filing_cabinet_the_loft_the_binder_steps_and_the_desk() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var route: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.loft_route(_def(), placed, _reach(), "k4_shelf")
	var ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in route:
		ids.append(p.def.id)
	check_eq(ids, ROUTE_IDS, "the hops from the shelf to the desk")


func test_the_graph_fails_when_the_flick_is_removed() -> void:
	var fryer: Resource = load(FRYER_DEF_PATH)
	var hand: Resource = fryer.right_hand
	fryer.right_hand = null
	var problems: Array[String] = _loft_problems(_layout())
	fryer.right_hand = hand
	check(not problems.is_empty() and "skimmer's flick" in " ".join(problems), "no flick, no way to the loft: " + str(problems.slice(0, 2)))
	check(_loft_problems(_layout()).is_empty(), "and back to normal once it is back")


func test_a_weakened_flick_that_misses_the_shelf_is_caught() -> void:
	var fryer: Resource = load(FRYER_DEF_PATH)
	var hand: Resource = fryer.right_hand
	var launch: Vector2 = hand.launch_mps
	hand.launch_mps = Vector2(3.0, 8.0)
	var problems: Array[String] = ProgressGraphScript.fryer_problems(_layout(), _placed(), _reach())
	hand.launch_mps = launch
	check(not problems.is_empty(), "a flick that does not reach the shelf is caught: " + str(problems.slice(0, 2)))


func test_nothing_but_the_flick_gets_onto_the_shelf_the_loft_or_the_desk() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var baskets: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.basket_places(load(FRYER_DEF_PATH), placed, _m())
	var reached: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(ProgressGraphScript.lane_part(lane, lane.left, loft.left), placed, reach, [] as Array[String], baskets)
	var names: Array[String] = []
	for p: LayoutGeometryScript.Placed in reached:
		names.append(p.def.id)
	for id: String in ROUTE_IDS:
		check(not names.has(id), "'%s' is not reachable by hops from the floor, the rims or the baskets" % id)
	check(names.has("k4_rim_3") and names.has("k4_rim_1"), "(the rims are, through the boxes and the baskets)")
	# And a shelf lowered into a jump's reach breaks the 'only the flick' rule.
	var low: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in low.section("kitchen_k4").platforms:
		if p.id == "k4_shelf":
			p.rise_cm = 12.0
	check(not _loft_problems(low).is_empty(), "a shelf a jump away makes the route not required: " + str(_loft_problems(low).slice(0, 2)))


func test_the_floor_past_the_fryer_closes_ahead_and_can_climb_back_up_to_rim_3() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var rim3: LayoutGeometryScript.Placed = _plat(placed, "k4_rim_3")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	check(loft.def.closes_floor, "the loft block is flagged closes_floor")
	check(loft.top - lane.top > reach.jump_height + 10.0 * _m(), "it is %.1f m tall: no jump gets onto it from the floor (jump %.2f m)" % [loft.top - lane.top, reach.jump_height])
	var past: LayoutGeometryScript.Placed = ProgressGraphScript.lane_part(lane, rim3.right, loft.left)
	check(ProgressGraphScript.hop_reach(past, placed, reach).has(rim3), "from the floor past the fryer he can hop back up to rim 3 (the boxes)")
	# Without the boxes the floor past the fryer is a dead end, and the check says so.
	var no_boxes: MapLayoutScript = _without_platforms(["k4_stairs_r"])
	check("dead end" in " ".join(_loft_problems(no_boxes)), "no boxes: caught as a dead end: " + str(_loft_problems(no_boxes).slice(0, 2)))
	# The boxes' rises.
	var steps: Array[LayoutGeometryScript.Placed] = []
	for p: LayoutGeometryScript.Placed in placed:
		if String(p.def.id).begins_with("k4_stairs_r_"):
			steps.append(p)
	check_eq(steps.size(), 8, "eight boxes")
	var line: String = ""
	var previous_top: float = rim3.top
	for step: LayoutGeometryScript.Placed in steps:
		var rise: float = absf(previous_top - step.top)
		line += " %.2f" % rise
		check(rise <= reach.max_rise("jump"), "'%s': a rise of %.2f m is within a safe jump (%.2f m)" % [step.def.id, rise, reach.max_rise("jump")])
		previous_top = step.top
	check(absf(steps[-1].top - lane.top - 8.0 * _m()) < 0.01, "the lowest box is 8 cm over the floor")
	print("      [a2-1] boxes back up to rim 3: rises (m):%s (safe %.2f m)" % [line, reach.max_rise("jump")])
	# The 튀김 land clear of them, in the open floor before the loft.
	var fryer: Resource = load(FRYER_DEF_PATH)
	var rim1: LayoutGeometryScript.Placed = _plat(placed, "k4_rim_1")
	for r: Vector2 in fryer.spawner.landing_ranges_cm:
		var a: float = rim1.left + minf(r.x, r.y) * _m()
		var b: float = rim1.left + maxf(r.x, r.y) * _m()
		for step: LayoutGeometryScript.Placed in steps:
			check(not (step.right > a and step.left < b), "a landing range %.0f..%.0f cm is not on '%s'" % [r.x, r.y, step.def.id])
		check(b <= loft.left or a >= rim1.right, "and it is not on the loft")


func test_every_new_rise_is_within_a_safe_jump_and_they_are_reported() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var line: String = ""
	var worst: float = 0.0
	for i: int in ROUTE_IDS.size() - 1:
		var a: LayoutGeometryScript.Placed = _plat(placed, ROUTE_IDS[i])
		var b: LayoutGeometryScript.Placed = _plat(placed, ROUTE_IDS[i + 1])
		var rise: float = b.top - a.top
		var gap: float = maxf(0.0, b.left - a.right)
		worst = maxf(worst, rise)
		check(rise > 0.0 and rise <= reach.max_rise("jump"), "'%s' -> '%s': %.2f m (%.2f cm) is within a safe jump (%.2f m)" % [a.def.id, b.def.id, rise, rise / _m(), reach.max_rise("jump")])
		check(LayoutGeometryScript.can_hop(a, b, reach), "'%s' -> '%s' is a real hop (gap %.2f m)" % [a.def.id, b.def.id, gap])
		line += "\n        %s -> %s: %.2f m (%.2f cm, gap %.2f m)" % [a.def.id, b.def.id, rise, rise / _m(), gap]
	# The 찜기's own rises: the 부르스타 first, then each tier and the lid.
	var def: Resource = load("res://data/jjigi/jjigi_preboss.tres")
	for cm: float in def.rises_cm():
		check(cm * _m() <= reach.max_rise("jump"), "the 찜기's rise of %.2f m is within a safe jump" % (cm * _m()))
	print("      [a2-1] every rise up from the shelf to the desk (m, real cm):%s\n        the 찜기: %s cm; worst of the route %.2f m (safe %.2f m)" % [line, str(def.rises_cm()), worst, reach.max_rise("jump")])


# --- Idea 2: the desk, the 부르스타 and the temporary step ------------------------------------------------------

func test_the_steamer_on_the_desk_passes_the_checks_and_stands_on_a_burner() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var steamer: Resource = null
	for section: Resource in layout.sections:
		for placement: Resource in section.jjigi:
			if placement.id == "map01_kitchen_preboss":
				steamer = placement
	check(steamer != null and steamer.platform_id == "k4_desk", "the same id, on the desk")
	check(steamer.def == load("res://data/jjigi/jjigi_preboss.tres"), "the same def")
	check(ProgressGraphScript.jjigi_problems(layout, placed, _reach()).is_empty(), "jjigi_problems: " + str(ProgressGraphScript.jjigi_problems(layout, placed, _reach())))
	var parts: Array = steamer.def.built_parts()
	check(parts[0].id == "burner" and absf(parts[0].height_cm - 10.5) < 0.001, "the first part is the 부르스타, 10.5 cm tall (🔍)")
	check(parts[0].width_cm == 45.0, "45 cm wide, the same body as before")
	# The desk: 72..75 cm over the loft floor, 130 cm wide (🔍).
	var desk: LayoutGeometryScript.Placed = _plat(placed, "k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var cm: float = (desk.top - loft.top) / _m()
	check(cm >= 72.0 and cm <= 75.0, "the desk top is %.1f cm over the loft floor" % cm)
	check(absf(desk.length() - 130.0 * _m()) < 0.01, "130 cm wide")
	print("      [a2-1] desk: top %.1f cm over the loft floor (%.2f m), %.0f cm wide (%.2f m); the 부르스타 %.1f cm (%.2f m), the 찜기 %.1f cm tall in all" % [
		cm, desk.top - loft.top, desk.length() / _m(), desk.length(), parts[0].height_cm, parts[0].height_cm * _m(), steamer.def.lid_top_cm()])
	# A 찜기 on a desk that is too narrow is caught.
	var narrow: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in narrow.section("kitchen_k4").platforms:
		if p.id == "k4_desk":
			p.length_cm = 50.0
	check(not ProgressGraphScript.jjigi_problems(narrow, _placed(narrow), _reach()).is_empty(), "a narrow desk is caught")


func test_the_binder_stack_up_to_the_desk_is_flagged_temporary_and_is_the_only_way_up() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var flagged: Array[String] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.temporary_step:
			flagged.append(p.def.id)
	check_eq(flagged, ["k4_binder_1", "k4_binder_2", "k4_binder_3", "k4_binder_4", "k4_binder_5", "k4_binder_6", "k4_binder_7"] as Array[String], "the stack of binders carries temporary_step")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var desk: LayoutGeometryScript.Placed = _plat(placed, "k4_desk")
	check(ProgressGraphScript.hop_reach(loft, placed, reach).has(desk), "with the steps he hops from the loft floor up to the desk")
	check(not ProgressGraphScript.hop_reach(loft, placed, reach, flagged).has(desk), "without them he cannot")
	check(not _loft_problems(_without_platforms(flagged)).is_empty(), "a layout without the stack is caught")
	# An unflagged stack is caught (the stand-in must be findable).
	var unflagged: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in unflagged.section("kitchen_k4").platforms:
		p.temporary_step = false
	check("temporary_step" in " ".join(_loft_problems(unflagged)), "no flag: caught")
	check(not desk.def.temporary_step and not loft.def.temporary_step, "the desk and the loft are real, not stand-ins")


func test_the_rat_nest_and_the_cable_have_empty_named_spots_and_nothing_is_built_for_them() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var nest: Resource = null
	var cable: Resource = null
	for marker: Resource in layout.section("kitchen_k4").markers:
		if marker.id == "k4_slot_rat_nest":
			nest = marker
		if marker.id == "k4_slot_desk_cable":
			cable = marker
	check(nest != null and nest.platform_id == "k4_loft", "the rat's nest is a named spot on the loft floor")
	check(cable != null and cable.platform_id == "k4_desk", "the cable is a named spot on the desk")
	# Since a2-3 the nest stands at the end of the passage, under the low shelf and just before the hole (it was under the desk in a2-2).
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_shelf")
	var loft_end: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var x: float = LayoutGeometryScript.item_x(placed, nest, layout)
	check(x > shelf.left and x < loft_end.right, "the nest is in the passage under the shelf (%.2f m of %.2f..%.2f)" % [x, shelf.left, loft_end.right])
	var loft: LoftScript = _loft()
	for node_name: String in ["rat", "nest", "cable"]:
		check(loft.find_child("*%s*" % node_name, true, false) == null, "nothing is built for '%s'" % node_name)
	check(_loft_problems(_without_marker("k4_slot_rat_nest")).size() > 0, "a layout without the nest's spot is caught")


# --- Idea 4: the one-way drop and the arena -----------------------------------------------------------------

func test_the_drop_off_the_loft_is_one_way_into_about_15_m_of_empty_floor_and_the_kitchen_length_is_reported() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var arena: LayoutGeometryScript.Placed = ProgressGraphScript.lane_part(lane, loft.right, lane.right)
	check(ProgressGraphScript.hop_reach(arena, placed, reach).is_empty(), "from the arena floor no hop leads anywhere: the drop is one way")
	var open: float = lane.right - loft.right
	check(open >= 14.5 and open <= 15.5, "about 15 m of open floor beyond the loft (%.2f m)" % open)
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor" and p.def.kind != "existing" and p.def.id != "k4_loft_end": # the end wall stands over the arena (a2-3), past the hole
			check(p.right <= loft.right + LayoutGeometryScript.EPS, "'%s' is not in or over the arena" % p.def.id)
	check(loft.top - lane.top > reach.jump_height * 5.0, "the drop is %.1f m: no climbing back" % (loft.top - lane.top))
	# A platform put in the arena is caught.
	var cluttered: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var extra: Resource = (cluttered.section("kitchen_k4").platforms[0] as Resource).duplicate()
	extra.id = "k4_arena_crate"
	extra.kind = "prop"
	extra.host = "k4_floor"
	extra.anchor = "at"
	extra.along_cm = 820.0
	extra.length_cm = 20.0
	extra.rise_basis = "cm"
	extra.rise_cm = 8.0
	extra.thickness_cm = 8.0
	extra.chain = false
	extra.main_path = false
	cluttered.section("kitchen_k4").platforms.append(extra)
	check(not _loft_problems(cluttered).is_empty(), "a crate in the arena is caught: " + str(_loft_problems(cluttered).slice(0, 2)))
	var start: LayoutGeometryScript.Placed = _plat(placed, "kitchen_room_floor")
	var kitchen: float = lane.right - start.left
	var k4_length: float = lane.right - lane.left
	print("      [a2-1] kitchen K1-K4 %.1f m = %.0f%% of the dining room (275.81 m); K4 %.1f m (%.0f cm of floor), the loft %.1f m (%.0f cm), the arena %.2f m; the loft floor %.2f m over the floor" % [
		kitchen, kitchen / 275.81 * 100.0, k4_length, k4_length / _m(), loft.length(), loft.length() / _m(), open, loft.top - lane.top])


# --- Idea 3: the staging ------------------------------------------------------------------------------------

func test_the_staging_data_passes_and_catches_a_foot_from_nowhere_a_body_in_the_open_and_a_piece_in_the_lane() -> void:
	var def: LoftDefScript = _def()
	check(def.staging_problems().is_empty(), "the data passes: " + str(def.staging_problems()))
	# A foot with no body: the manager's torso removed.
	var headless: LoftDefScript = def.duplicate(true) as LoftDefScript
	var kept: Array[PieceDefScript] = []
	for piece: PieceDefScript in headless.pieces:
		if not (piece.owner == "manager" and piece.tag == "torso"):
			kept.append(piece)
	headless.pieces = kept
	check("manager: no torso" in " ".join(headless.staging_problems()), "legs without a body are caught")
	# A head outside the screen.
	var open: LoftDefScript = def.duplicate(true) as LoftDefScript
	for piece: PieceDefScript in open.pieces:
		if piece.id == "emp_head":
			piece.pos_cm.x = 400.0
	check("not hidden by the screen" in " ".join(open.staging_problems()), "a body part in the open is caught")
	# A piece in the lane.
	var lane: LoftDefScript = def.duplicate(true) as LoftDefScript
	for piece: PieceDefScript in lane.pieces:
		if piece.id == "shoe_m1":
			piece.pos_cm.z = 2.0
	check("character lane" in " ".join(lane.staging_problems()), "a piece in the lane is caught")
	# No rocking.
	var still: LoftDefScript = def.duplicate(true) as LoftDefScript
	still.rock_amp_cm = 0.0
	check("rocking" in " ".join(still.staging_problems()), "no amplitude is caught")


func test_two_adults_whole_bodies_behind_the_screen_and_only_their_legs_and_feet_stick_out() -> void:
	var def: LoftDefScript = _def()
	var screen: Rect2 = def.screen_box_cm()
	var right_end: float = screen.position.x + screen.size.x
	check(def.pieces_tagged("screen").size() >= 4, "a folding screen of several panels")
	var report: String = ""
	for who: String in ["manager", "employee"]:
		for tag: String in ["head", "torso", "arm"]:
			check(not def.pieces_tagged(tag, who).is_empty(), "%s has a %s behind the screen" % [who, tag])
		var count: int = 0
		for piece: PieceDefScript in def.pieces:
			if piece.owner != who or piece.tag in ["shoe", "clothes"]:
				continue
			count += 1
			var visible: bool = piece.x_range().y > right_end
			if piece.tag in ["head", "torso", "arm"]:
				check(not visible, "%s: '%s' is hidden" % [who, piece.id])
			if visible:
				check(piece.tag in ["thigh", "shin", "foot"], "%s: only legs and feet show (%s)" % [who, piece.id])
		var shown: int = 0
		for piece: PieceDefScript in def.pieces_tagged("foot", who):
			if piece.x_range().y > right_end:
				shown += 1
		check_eq(shown, 2, "%s: both feet stick out" % who)
		report += " %s: %d body pieces," % [who, count]
	# The legs: the manager's in slacks and socks, the employee's in kitchen-uniform trousers.
	check(def.pieces_tagged("shin", "manager")[0].color != def.pieces_tagged("shin", "employee")[0].color, "the two pairs of trousers differ")
	check(def.pieces_tagged("foot", "manager")[0].color.v > 0.4 and def.pieces_tagged("foot", "employee")[0].color.v > 0.8, "grey socks, white socks")
	check(def.pieces_tagged("shoe").size() == 4 and def.pieces_tagged("clothes").size() >= 4, "shoes kicked off, clothes dropped on the floor")
	for piece: PieceDefScript in def.pieces_tagged("shoe") + def.pieces_tagged("clothes"):
		check(piece.y_range().y < 15.0 and piece.y_range().x > -0.01, "'%s' lies on the floor" % piece.id)
	print("      [a2-1] staging:%s %d pieces in all; screen %.0f..%.0f cm, %.0f cm tall; legs show past x=%.0f cm" % [
		report, def.pieces.size(), screen.position.x, right_end, screen.position.y, right_end])


func test_nothing_of_the_loft_is_solid_text_or_in_the_lane_and_the_legs_are_not_standable() -> void:
	await tree.process_frame
	var loft: LoftScript = _loft()
	tree.root.add_child(loft)
	await tree.process_frame
	loft.remove_from_group("hazards") # the lane rules skip hazards: look at its pictures as if it were decor
	var offenders: Array[String] = LaneRulesScript.offenders(loft, _lane_depth())
	check(offenders.is_empty(), "lane rules: " + "\n        ".join(offenders.slice(0, 6)))
	var bodies: int = 0
	var labels: int = 0
	var todo: Array[Node] = [loft]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		todo.append_array(node.get_children())
		if node is CollisionObject3D or node is CollisionShape3D:
			bodies += 1
		if node is Label3D or node is AudioStreamPlayer or node is AudioStreamPlayer3D:
			labels += 1
	check_eq(bodies, 0, "no collider anywhere: nothing traps him and no foot is standable")
	check_eq(labels, 0, "no text and no sound")
	check(loft.get_node_or_null("SteamGlow") != null, "the steam glow is there")
	# Everything stands behind the lane.
	var half: float = _lane_depth() * 0.5
	for piece: PieceDefScript in loft.def.pieces:
		var box: AABB = loft.piece_box(piece.id)
		check(box.end.z <= -half + 0.02, "'%s' is behind the lane (z up to %.2f m, the lane's back edge %.2f)" % [piece.id, box.end.z, -half])
	# The glow spans the 찜기 and reaches out left over the shelf and the filing cabinet and down under the loft floor: the camera sees about 8 m to
	# each side and 5.6 m up from his feet, so from the shelf only that part can be seen (the loft's front is a wall).
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var desk: LayoutGeometryScript.Placed = _plat(placed, "k4_desk")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "k4_shelf")
	var glow: MeshInstance3D = loft.get_node("SteamGlow") as MeshInstance3D
	var steamer_x: float = LayoutGeometryScript.x_on(desk, 11.3)
	var box: AABB = glow.mesh.get_aabb()
	var left_x: float = loft.position.x + glow.position.x + box.position.x
	var right_x: float = left_x + box.size.x
	check(steamer_x > left_x and steamer_x < right_x, "the glow spans the 찜기 (%.1f..%.1f m, the 찜기 at %.1f)" % [left_x, right_x, steamer_x])
	check(left_x < loft.position.x - 8.0, "and reaches %.1f m out left of the loft's front, over the shelf and the cabinet" % (loft.position.x - left_x))
	check(left_x < shelf.right - 8.0 and loft.position.y + glow.position.y + box.position.y < shelf.top + 3.0, "so it is in view from the shelf (shelf top %.1f m; the glow starts %.1f m)" % [shelf.top, loft.position.y + box.position.y])


func test_the_loft_is_a_section_piece_built_with_the_section_that_can_be_switched_off() -> void:
	await tree.process_frame
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(_layout(), _placed(), _m(), _lane_depth())
	builder.spawn_section("kitchen_k4")
	await tree.process_frame
	var found: Array[Node] = []
	for node: Node in tree.get_nodes_in_group("manager_loft"):
		if builder.is_ancestor_of(node):
			found.append(node)
	check_eq(found.size(), 1, "one loft in K4")
	var loft: LoftScript = found[0] as LoftScript
	check(loft.has_method("set_enabled"), "it has set_enabled")
	var p: LayoutGeometryScript.Placed = _plat(builder.placed, "k4_loft")
	check(absf(loft.global_position.x - p.left) < 0.001 and absf(loft.global_position.y - p.top) < 0.001, "its origin is the loft floor's left end")
	check(loft.is_in_group("hazards"), "it is a hazard-group piece like the curtain and the fryer")
	check(builder.process_mode == Node.PROCESS_MODE_PAUSABLE, "the builder pauses with the game")


# --- The rocking ----------------------------------------------------------------------------------------

func test_the_rocking_is_slow_rhythmic_and_follows_the_data() -> void:
	var def: LoftDefScript = _def()
	var loft: LoftScript = _loft()
	check(absf(loft.rock_offset().x) < 0.0001, "it starts at rest")
	var xs: Array[float] = []
	for i: int in 400:
		loft.step(1.0 / 60.0)
		xs.append(loft.rock_offset().x)
	var lo: float = xs.min()
	var hi: float = xs.max()
	var amp_m: float = def.rock_amp_cm * _m()
	check(absf(hi - amp_m) < 0.02 * amp_m and absf(lo + amp_m) < 0.02 * amp_m, "it slides +/- %.2f cm (%.3f m): %.3f..%.3f" % [def.rock_amp_cm, amp_m, lo, hi])
	# The period: the time between two upward zero crossings.
	var crossings: Array[int] = []
	for i: int in range(1, xs.size()):
		if xs[i - 1] < 0.0 and xs[i] >= 0.0:
			crossings.append(i)
	check(crossings.size() >= 2, "it swings back and forth")
	if crossings.size() >= 2:
		var period: float = float(crossings[1] - crossings[0]) / 60.0
		check(absf(period - def.rock_period_s) < 0.05, "the period is the data's %.2f s (measured %.2f s)" % [def.rock_period_s, period])
	check(def.rock_period_s >= 2.0, "slow: a swing takes %.1f s" % def.rock_period_s)
	# The legs swing about their hips, a little behind.
	var shin: Node3D = loft.piece_node("man_shin_1")
	check(shin != null and shin.name.begins_with("Pivot_"), "a leg hangs on its hip's pivot")
	var angles: Array[float] = []
	for i: int in 200:
		loft.step(1.0 / 60.0)
		angles.append(shin.rotation.z)
	check(angles.max() > 0.0 and angles.min() < 0.0 and angles.max() < deg_to_rad(5.0), "the legs swing a few degrees (max %.1f deg)" % rad_to_deg(angles.max()))
	# A different amplitude and period in the data: different motion.
	var other: LoftDefScript = def.duplicate(true) as LoftDefScript
	other.rock_amp_cm = 6.0
	other.rock_period_s = 5.0
	var loft2: LoftScript = _loft(other)
	loft2.apply_at(1.25)
	check(absf(loft2.rock_offset().x - 6.0 * _m()) < 0.001, "a quarter of a 5 s period at 6 cm: %.3f m" % loft2.rock_offset().x)
	loft2.apply_at(0.0)
	check(absf(loft2.rock_offset().x) < 0.001, "and at rest at the start of the period")


func test_the_rocking_stands_still_when_switched_off_or_the_game_is_paused() -> void:
	var loft: LoftScript = _loft()
	for i: int in 100:
		loft.step(1.0 / 60.0)
	var before: Vector2 = loft.rock_offset()
	var clock: float = loft.clock
	check(before.x != 0.0, "it was moving")
	loft.set_enabled(false)
	for i: int in 300:
		loft.step(1.0 / 60.0)
	check_eq(loft.rock_offset(), before, "switched off: nothing moves")
	check_eq(loft.clock, clock, "and its clock stands still")
	loft.set_enabled(true)
	for i: int in 30:
		loft.step(1.0 / 60.0)
	check(loft.rock_offset() != before, "on again: it carries on from where it stopped")
	# In a tree, a paused game does not call its physics step.
	await tree.process_frame
	var in_tree: LoftScript = _loft()
	tree.root.add_child(in_tree)
	in_tree.process_mode = Node.PROCESS_MODE_PAUSABLE
	await tree.physics_frame
	await tree.physics_frame
	tree.paused = true
	var held: float = in_tree.clock
	for i: int in 20:
		await tree.physics_frame
	tree.paused = false
	check_eq(in_tree.clock, held, "paused: the clock does not run")
	await tree.physics_frame
	await tree.physics_frame
	check(in_tree.clock > held, "unpaused: it runs again")
