extends "res://tests/base_test.gd"
## Task 3c-iii-a2-3 (the passage and the hole, fast, fresh instances, no autoload): the low shelf over the passage leaves room for the rat and for him
## but not for a jump over it; the drop to the arena is a hole in the floorboards just behind the rat's nest, with the end wall past it and no open
## drop at the loft's end any more; the hole is reachable only past the rat, and the graph catches every layout that opens another way (and passes the real
## one); the 간장 dish on the desk refills his sauce (always, never used up), switched off it gives nothing. The rat's own behaviour: test_loft_rat.gd.
## Real input, the real room and the real physics: physics/test_loft_rat_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const LoftDefScript := preload("res://hazards/manager_loft_def.gd")
const RatDefScript := preload("res://enemies/loft_rat_def.gd")
const SaucePoolScript := preload("res://items/sauce_pool.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const RatScript := preload("res://enemies/loft_rat.gd")

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), anchor)


func _plat(placed: Array[LayoutGeometryScript.Placed], id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, id)


func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())


func _rat_def() -> RatDefScript:
	return load("res://data/enemies/loft_rat.tres") as RatDefScript


func _loft_def() -> LoftDefScript:
	return load("res://data/loft/manager_loft.tres") as LoftDefScript


## A private copy of the layout with one platform of the K4 section changed by `edit`.
func _edited(id: String, edit: Callable) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_k4").platforms:
		if p.id == id:
			edit.call(p)
	return layout


func _with_extra_platform(id: String, edit: Callable) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var extra: Resource = (layout.section("kitchen_k4").platforms[0] as Resource).duplicate()
	extra.id = id
	extra.chain = false
	extra.main_path = false
	extra.rise_basis = "cm"
	edit.call(extra)
	layout.section("kitchen_k4").platforms.append(extra)
	return layout


func test_the_real_layout_passes_every_check_of_the_passage() -> void:
	check(_problems(_layout()).is_empty(), "loft problems: " + str(_problems(_layout())))


func test_the_shelf_leaves_room_for_the_rat_and_him_but_not_for_a_jump_over_the_rat() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_shelf")
	var reach: JumpReachScript = _reach()
	var clearance: float = shelf.top - shelf.thickness - loft.top
	var rat: RatDefScript = _rat_def()
	var rat_back: float = rat.body_height_cm * _m()
	var rat_ears: float = (rat.body_height_cm + ProgressGraphScript.RAT_EARS_CM) * _m()
	check(clearance > rat_ears, "the rat (%.2f m with its ears) fits under it (%.2f m)" % [rat_ears, clearance])
	check(clearance > ProgressGraphScript.STANDING_HEIGHT_M, "he walks under it standing (%.2f m)" % ProgressGraphScript.STANDING_HEIGHT_M)
	var feet_most: float = clearance - ProgressGraphScript.STANDING_HEIGHT_M
	check(feet_most < rat_back - reach.tuning.above_tolerance, "his feet get %.2f m up under it, the rat's back is %.2f m: no jump over it, no landing on it" % [feet_most, rat_back])
	check(feet_most + ProgressGraphScript.STANDING_HEIGHT_M < reach.jump_height, "(and his head would hit the shelf before the top of a jump, %.2f m)" % reach.jump_height)
	check(absf(clearance / _m() - 10.0) < 0.01, "the clearance is 10.0 cm = %.2f m" % clearance)
	print("      [a2-3] the passage: the shelf's underside %.2f m (%.1f cm) over the floor, the rat %.2f m (%.2f m with ears), he is %.2f m, feet at most %.2f m, shelf %.1f m long (%.0f cm)" % [
		clearance, clearance / _m(), rat_back, rat_ears, ProgressGraphScript.STANDING_HEIGHT_M, feet_most, shelf.length(), shelf.length() / _m()])


func test_the_shelf_and_the_end_wall_cannot_be_climbed_or_hopped_onto() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var desk: LayoutGeometryScript.Placed = _plat(placed, "k4_desk")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_shelf")
	var wall: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_end")
	check(shelf.top - loft.top > reach.jump_height and wall.top - loft.top > reach.jump_height, "both stand taller than a jump over the loft floor (%.2f m and %.2f m, a jump is %.2f m)" % [shelf.top - loft.top, wall.top - loft.top, reach.jump_height])
	for from: LayoutGeometryScript.Placed in [loft, desk]:
		var got: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(from, placed, reach)
		check(not got.has(shelf) and not got.has(wall), "from '%s' no hop reaches either" % from.def.id)
	var box2: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_box_2")
	check(shelf.left - box2.right > reach.jump_distance, "the shelf is %.1f m from the last box, a jump is %.1f m" % [shelf.left - box2.right, reach.jump_distance])
	check(shelf.left - desk.right > reach.jump_distance * 3.0, "and %.1f m from the desk's end" % (shelf.left - desk.right))


func test_the_drop_to_the_arena_is_a_hole_in_the_floorboards_behind_the_nest() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var wall: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_end")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "k4_loft_shelf")
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var hole_cm: float = (wall.left - loft.right) / _m()
	check(hole_cm >= _loft_def().hole_min_cm and hole_cm <= _loft_def().hole_max_cm, "the hole is %.1f cm = %.2f m wide" % [hole_cm, wall.left - loft.right])
	check(absf(shelf.right - loft.right) < 0.001, "the shelf runs to the last board")
	check(wall.top - wall.thickness <= loft.top + 0.001 and wall.top - loft.top > _reach().jump_height, "the end wall stands from the floor's level up past a jump: no open edge at the loft's end")
	check(wall.right < lane.right - 10.0, "the arena floor runs on past it (%.1f m)" % (lane.right - wall.right))
	var nest: Resource = null
	for marker: Resource in layout.section("kitchen_k4").markers:
		if marker.id == "k4_slot_rat_nest":
			nest = marker
	var nest_x: float = LayoutGeometryScript.item_x(placed, nest, layout)
	check(nest_x > shelf.left and nest_x < loft.right and loft.right - nest_x < 8.0, "the nest (x %.2f) is in the passage and %.1f m before the hole: the hole is just behind it" % [nest_x, loft.right - nest_x])
	var fall: float = loft.top - lane.top
	check(fall > _reach().jump_height * 5.0, "the hole drops %.1f m: no climbing back" % fall)
	print("      [a2-3] the hole: %.0f cm = %.2f m wide, from %.2f to %.2f m, the end wall %.0f cm = %.1f m high; the nest %.1f m before it; the drop %.1f m" % [
		hole_cm, wall.left - loft.right, loft.right, wall.left, (wall.top - loft.top) / _m(), wall.top - loft.top, loft.right - nest_x, fall])


func test_the_graph_catches_a_layout_that_opens_another_way_to_the_hole() -> void:
	# A shelf too high: he could jump over the rat.
	var high: MapLayoutScript = _edited("k4_loft_shelf", func(p: Resource) -> void: p.rise_cm = 24.0)
	check("jump over it" in " ".join(_problems(high)) or "shelf's underside" in " ".join(_problems(high)), "a shelf 18 cm up is caught: " + str(_problems(high).slice(0, 2)))
	# A shelf so low the rat does not fit.
	var low: MapLayoutScript = _edited("k4_loft_shelf", func(p: Resource) -> void: p.rise_cm = 12.0)
	check(not _problems(low).is_empty(), "a shelf the rat does not fit under is caught: " + str(_problems(low).slice(0, 2)))
	# A shelf that stops short of the last board: the hole is open from above.
	var short: MapLayoutScript = _edited("k4_loft_shelf", func(p: Resource) -> void: p.length_cm = 100.0)
	check("must run to the loft's last board" in " ".join(_problems(short)), "a shelf that stops short is caught: " + str(_problems(short).slice(0, 2)))
	# A box right beside the shelf: hop onto it and walk over the rat.
	var step: MapLayoutScript = _with_extra_platform("k4_cheat_box", func(p: Resource) -> void:
		p.kind = "prop"
		p.host = "k4_loft"
		p.anchor = "at"
		p.along_cm = 300.0
		p.length_cm = 14.0
		p.thickness_cm = 8.0
		p.rise_cm = 8.0)
	check("from the shelf" in " ".join(_problems(step)) or "hop onto" in " ".join(_problems(step)), "a box next to the shelf is caught: " + str(_problems(step).slice(0, 2)))
	# A platform standing in the passage.
	var inside: MapLayoutScript = _with_extra_platform("k4_cheat_ledge", func(p: Resource) -> void:
		p.kind = "prop"
		p.host = "k4_loft"
		p.anchor = "at"
		p.along_cm = 350.0
		p.length_cm = 10.0
		p.thickness_cm = 4.0
		p.rise_cm = 4.0)
	check("in or over the passage" in " ".join(_problems(inside)), "a platform in the passage is caught: " + str(_problems(inside).slice(0, 2)))
	# The end wall gone / a hole too wide.
	var wide: MapLayoutScript = _edited("k4_loft_end", func(p: Resource) -> void: p.along_cm = 500.0)
	check("the hole is" in " ".join(_problems(wide)), "a hole 50 cm wide is caught: " + str(_problems(wide).slice(0, 2)))
	var no_wall: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var kept: Array = []
	for p: Resource in no_wall.section("kitchen_k4").platforms:
		if p.id != "k4_loft_end":
			kept.append(p)
	no_wall.section("kitchen_k4").platforms.clear()
	for p: Resource in kept:
		no_wall.section("kitchen_k4").platforms.append(p)
	check(not _problems(no_wall).is_empty(), "no end wall: caught")


func test_the_graph_catches_a_nest_that_is_not_in_the_passage_and_a_rat_that_is_not_there() -> void:
	var far: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for marker: Resource in far.section("kitchen_k4").markers:
		if marker.id == "k4_slot_rat_nest":
			marker.along_m = 23.7 # the old place under the desk
	check("not at the loft's last board" in " ".join(_problems(far)), "a nest under the desk is caught (it must be over the hole): " + str(_problems(far).slice(0, 2)))
	var no_rat: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var kept: Array = []
	for entry: Resource in no_rat.section("kitchen_k4").spawns:
		if entry.scene == null or not entry.scene.resource_path.ends_with("loft_rat.tscn"):
			kept.append(entry)
	no_rat.section("kitchen_k4").spawns.clear()
	for entry: Resource in kept:
		no_rat.section("kitchen_k4").spawns.append(entry)
	check("no loft rat" in " ".join(_problems(no_rat)), "no rat, no way to be blocked: caught")


func test_the_graph_catches_a_missing_dish_and_a_rat_that_is_blind_too_briefly() -> void:
	var no_dish: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var kept: Array = []
	for entry: Resource in no_dish.section("kitchen_k4").spawns:
		if not ["loft_dish", "loft_trap", "loft_crumb", "loft_crawl"].has(entry.group): # (a2-4, a2-6: the trap, the crush and the crawl passage are ways past too: without them the dish is the only way)
			kept.append(entry)
	no_dish.section("kitchen_k4").spawns.clear()
	for entry: Resource in kept:
		no_dish.section("kitchen_k4").spawns.append(entry)
	no_dish.section("kitchen_k4").fixtures.clear()
	check("no 간장 dish" in " ".join(_problems(no_dish)), "no dish and no other way past: caught")
	var wrong: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in wrong.section("kitchen_k4").spawns:
		if entry.group == "loft_dish":
			entry.platform_id = "k4_loft"
	check("not on the desk" in " ".join(_problems(wrong)), "a dish on the floor instead of the desk: caught")
	check(_rat_def().blind_s >= ProgressGraphScript.BLIND_MIN_S, "the rat is blind for %.1f s, at least %.1f s are needed" % [_rat_def().blind_s, ProgressGraphScript.BLIND_MIN_S])


func test_the_dish_is_on_the_desk_right_of_the_steamer() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var dish: Resource = null
	var steamer: Resource = null
	for entry: Resource in layout.section("kitchen_k4").spawns:
		if entry.group == "loft_dish":
			dish = entry
	for jj: Resource in layout.section("kitchen_k4").jjigi:
		steamer = jj
	check(dish != null and dish.platform_id == "k4_desk" and dish.scene.resource_path.ends_with("sauce_pool.tscn"), "a sauce pool on the desk")
	var desk: LayoutGeometryScript.Placed = _plat(placed, "k4_desk")
	var dish_x: float = LayoutGeometryScript.item_x(placed, dish, layout)
	var steamer_x: float = LayoutGeometryScript.x_on(desk, steamer.along_m)
	var half: float = 45.0 * _m() * 0.5
	check(dish_x > steamer_x + half + 1.2 and dish_x + 1.25 < desk.right, "right of the 찜기 (its right edge %.2f m) and on the desk (the dish %.2f m, ends %.2f m)" % [steamer_x + half, dish_x, desk.right])


func test_the_dish_refills_his_sauce_every_time_and_is_never_used_up() -> void:
	var gs: GameStateScript = GameStateScript.new()
	var pool: SaucePoolScript = SaucePoolScript.new()
	_nodes.append(gs)
	_nodes.append(pool)
	pool.game_state = gs
	pool.tuning = load("res://data/sauce_tuning.tres")
	gs.sauce = 0
	var added: int = 0
	for i: int in 400:
		added += pool.step(1.0 / 60.0, true)
	check_eq(gs.sauce, GameStateScript.MAX_SAUCE, "standing in it he is full again: %d" % gs.sauce)
	check_eq(added, GameStateScript.MAX_SAUCE, "from nothing to the cap, one at a time")
	for round: int in 3:
		gs.sauce = 0
		var refill: int = 0
		for i: int in 400:
			refill += pool.step(1.0 / 60.0, true)
		check_eq(refill, GameStateScript.MAX_SAUCE, "round %d: refilled again, the dish is never used up" % round)
	gs.sauce = 0
	pool.step(0.0, true)
	pool.set_enabled(false)
	var off: int = 0
	for i: int in 120:
		off += pool.step(1.0 / 60.0, true) if pool.enabled else 0
	check_eq(off, 0, "switched off it gives nothing")
	check_eq(pool.enabled, false, "and says so")
	print("      [a2-3] the 간장 dish refills ALWAYS (never used up): +1 sauce every %.1f s while he stands in it, 0 to %d in %.1f s" % [pool.tuning.pool_refill_interval_s, GameStateScript.MAX_SAUCE, pool.tuning.pool_refill_interval_s * GameStateScript.MAX_SAUCE])


func test_the_loft_def_and_the_rat_def_pass_their_own_checks() -> void:
	var tuning: Resource = load(MapFlowScript.TUNING_PATH)
	check(_rat_def().problems(float(tuning.get("max_speed")), float(tuning.get("roll_speed"))).is_empty(), "rat def: " + str(_rat_def().problems(float(tuning.get("max_speed")), float(tuning.get("roll_speed")))))
	check(_rat_def().squirt != null and _rat_def().squirt.problems().is_empty(), "the squirt data is there and sound")
	check(_loft_def().staging_problems().is_empty(), "the loft def's staging still passes: " + str(_loft_def().staging_problems()))
	check(_rat_def().blind_s == 4.0 and _rat_def().touch_grabs and _rat_def().blind_head_only, "the blindness is 4.0 s, touch grabs, head only: all data")
	var broken: RatDefScript = _rat_def().duplicate() as RatDefScript
	broken.squirt = null
	check(not broken.problems(5.5, 12.0).is_empty(), "a rat without a squirt is caught")
	var short: RatDefScript = _rat_def().duplicate() as RatDefScript
	short.blind_s = 0.0
	check(not short.problems(5.5, 12.0).is_empty(), "a rat that is never blind is caught")
