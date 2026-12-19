extends "res://tests/base_test.gd"
## Task 3c-iii-a2-7 (the desk shakes every 2, 3 or 4 s and spatters creamy slippery drops around him), fast checks on fresh instances (no autoload,
## a stand-in for him): the shake's intervals (2, 3 or 4 s, seeded per life, running only while he is in the loft), the desk's jiggle (and the 찜기
## on it staying still), where the splats land (within the radius, on the surface he is on, never at the hole, the passage's lip, under the cup or
## on the 찜기), their fade, the cap, the slippery switch, clearing, and standing still when switched off. Real input / physics:
## physics/test_manager_loft_run.gd and physics/test_loft_pause.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const LoftScript := preload("res://hazards/manager_loft.gd")
const LoftDefScript := preload("res://hazards/manager_loft_def.gd")
const SplatScript := preload("res://hazards/loft_splat.gd")

const LOFT_DEF_PATH := "res://data/loft/manager_loft.tres"
const DT: float = 1.0 / 60.0
const SEED: int = 4242


## A stand-in for him: where he is, how tall, whether he has been told the floor is slippery.
class Him extends Node3D:
	var body_half_height: float = 0.32
	var slip_told: float = 0.0
	var slip_calls: int = 0
	var dead: bool = false

	func apply_slip(seconds: float) -> void:
		slip_told = maxf(slip_told, seconds)
		slip_calls += 1

	func state_name() -> String:
		return "dead" if dead else "idle"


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


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	var reach: JumpReachScript = JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())
	return LayoutGeometryScript.resolve(_layout(), reach, anchor)


func _def() -> LoftDefScript:
	return load(LOFT_DEF_PATH) as LoftDefScript


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


func _plat(id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(_placed(), id)


## The surfaces of the data's list as the section builder hands them over.
func _surfaces(def: LoftDefScript) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	for id: String in def.splat_surface_ids:
		var p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		list.append({"id": id, "left": p.left, "right": p.right, "top": p.top})
	return list


## A loft of its own (not in the tree) with the layout's surfaces, a stand-in for him, the run seeded.
func _loft(def: LoftDefScript = null, p_seed: int = SEED, life: int = 1) -> LoftScript:
	var use: LoftDefScript = def if def != null else _def()
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var loft: LoftScript = _free_later(LoftScript.new()) as LoftScript
	loft.def = use
	loft.m_per_cm = _m()
	loft.setup(p.left, p.top, _lane_depth())
	loft.start_run(_surfaces(use), p_seed, life)
	loft.target = _free_later(Him.new()) as Him
	return loft


## The real section's loft (built by the builder, in the tree), with a stand-in for him.
func _built_loft() -> Array:
	var builder: SectionBuilderScript = _free_later(SectionBuilderScript.new()) as SectionBuilderScript
	tree.root.add_child(builder)
	builder.build(_layout(), _placed(), _m(), _lane_depth())
	builder.spawn_section("kitchen_k4")
	return [builder, _loft_of(builder)]


func _loft_of(builder: SectionBuilderScript) -> LoftScript:
	for node: Node in tree.get_nodes_in_group("manager_loft"):
		if builder.is_ancestor_of(node) and not node.is_queued_for_deletion():
			return node as LoftScript
	return null


func _stand(loft: LoftScript, x: float, floor_top: float) -> Him:
	var him: Him = loft.target as Him
	him.position = Vector3(x, floor_top + him.body_half_height, 0.0)
	return him


func _run(loft: LoftScript, seconds: float) -> void:
	for i: int in int(seconds / DT):
		loft.step(DT)


func _floor_x(offset_m: float) -> float:
	return _plat("k4_loft").left + offset_m


func _surface_under(loft: LoftScript, him: Him) -> Dictionary:
	return loft.surface_of(him.position.x, him.position.y - him.body_half_height)


## `bursts` bursts around him on the surface he is on; every drop counts as landed.
func _all_splats(loft: LoftScript, him: Him, bursts: int) -> Array[SplatScript]:
	var out: Array[SplatScript] = []
	var surface: Dictionary = _surface_under(loft, him)
	check(not surface.is_empty(), "he is on a surface at %.1f, %.2f" % [him.position.x, him.position.y])
	for i: int in bursts:
		out.append_array(loft.burst(surface, him.position.x))
		for splat: SplatScript in loft.splats:
			splat.landed = true
	return out


func _clear_splats(loft: LoftScript) -> void:
	for splat: SplatScript in loft.splats:
		if is_instance_valid(splat):
			splat.free()
	loft.splats.clear()


# --- Data -----------------------------------------------------------------------------------------------

func test_the_data_has_the_shake_and_the_splatter_and_passes_its_own_checks() -> void:
	var def: LoftDefScript = _def()
	check(def.shake_problems().is_empty(), "shake problems: " + str(def.shake_problems()))
	var gaps: Array[float] = [2.0, 3.0, 4.0]
	check_eq(def.shake_intervals_s, gaps, "the pause between shakes is one of 2, 3 or 4 s")
	check(def.splat_slippery, "slippery by default")
	check_eq(def.splat_life_s, 8.0, "a splat fades over 8 s")
	for id: String in def.splat_surface_ids:
		check(_plat(id) != null, "surface '%s' is a platform of the layout" % id)
	check(def.splat_surface_ids.has("k4_loft") and def.splat_surface_ids.has("k4_desk") and def.splat_surface_ids.has("k4_loft_box_1"), "the floor, the boxes and the desk")
	var broken: LoftDefScript = def.duplicate(true) as LoftDefScript
	broken.shake_intervals_s = [0.2]
	check(not broken.shake_problems().is_empty(), "a shake interval shorter than the shake is caught")
	broken.shake_intervals_s = []
	check(not broken.shake_problems().is_empty(), "no interval is caught")
	print("      [a2-7] real cm: radius %.0f cm (%.1f m), splat %.1f..%.1f cm wide (%.2f..%.2f m), drop from %.0f cm (%.2f m), shake %.1f cm (%.3f m) for %.2f s; the desk top is %.1f m over the loft floor" % [
		def.splat_radius_cm, def.splat_radius_cm * _m(), def.splat_width_cm_min, def.splat_width_cm_max, def.splat_width_cm_min * _m(), def.splat_width_cm_max * _m(),
		def.splat_drop_height_cm, def.splat_drop_height_cm * _m(), def.shake_amp_cm, def.shake_amp_cm * _m(), def.shake_duration_s, _plat("k4_desk").top - _plat("k4_loft").top])


# --- The interval -----------------------------------------------------------------------------------------

func test_the_pause_between_shakes_is_always_2_3_or_4_s_each_picked_at_random_and_seeded() -> void:
	var loft: LoftScript = _loft()
	_stand(loft, _floor_x(10.0), _plat("k4_loft").top)
	var times: Array[float] = []
	var last: int = 0
	for i: int in int(160.0 / DT):
		loft.step(DT)
		if loft.events != last:
			last = loft.events
			times.append(loft.clock)
	check(times.size() >= 40, "about 53 events in 160 s (%d)" % times.size())
	var seen: Dictionary = {}
	var prev: float = 0.0
	for t: float in times:
		var gap: float = t - prev
		prev = t
		var near: float = roundf(gap)
		check(absf(gap - near) <= DT * 1.5 and near >= 2.0 and near <= 4.0, "a gap of %.3f s is 2, 3 or 4" % gap)
		seen[int(near)] = true
	check(seen.has(2) and seen.has(3) and seen.has(4), "all three occur: " + str(seen.keys()))
	for gap: float in loft.intervals:
		check(gap in [2.0, 3.0, 4.0], "the picked pause %.2f is one of the three" % gap)
	# The same seed and life: the same timeline. Another life or another run seed: another.
	var again: LoftScript = _loft()
	_stand(again, _floor_x(10.0), _plat("k4_loft").top)
	_run(again, 160.0)
	check_eq(again.intervals.slice(0, 40), loft.intervals.slice(0, 40), "the same seed and life give the same pauses")
	var other_life: LoftScript = _loft(null, SEED, 2)
	var other_run: LoftScript = _loft(null, SEED + 1, 1)
	_stand(other_life, _floor_x(10.0), _plat("k4_loft").top)
	_stand(other_run, _floor_x(10.0), _plat("k4_loft").top)
	_run(other_life, 160.0)
	_run(other_run, 160.0)
	check(other_life.intervals.slice(0, 30) != loft.intervals.slice(0, 30), "another life has other pauses")
	check(other_run.intervals.slice(0, 30) != loft.intervals.slice(0, 30), "another run has other pauses")


func test_a_different_list_in_the_data_gives_different_pauses() -> void:
	var def: LoftDefScript = _def().duplicate(true) as LoftDefScript
	def.shake_intervals_s = [5.0]
	var loft: LoftScript = _loft(def)
	_stand(loft, _floor_x(10.0), _plat("k4_loft").top)
	_run(loft, 4.9)
	check_eq(loft.events, 0, "nothing before 5 s")
	_run(loft, 0.2)
	check_eq(loft.events, 1, "the first one at 5 s")


func test_nothing_runs_while_he_is_outside_the_loft_and_the_timer_waits_for_him() -> void:
	var loft: LoftScript = _loft()
	var top: float = _plat("k4_loft").top
	var him: Him = _stand(loft, _plat("k4_loft").left - 5.0, top)
	_run(loft, 30.0)
	check_eq(loft.events, 0, "in front of the loft: no event")
	check(loft.splats.is_empty() and loft.shake_offset_m() == 0.0, "no splat and the desk stands still")
	him.position = Vector3(_plat("k4_loft").right + 0.6, top + 0.32, 0.0)
	_run(loft, 30.0)
	check_eq(loft.events, 0, "over the hole: no event")
	him.position = Vector3(_floor_x(10.0), top - 3.0, 0.0)
	_run(loft, 30.0)
	check_eq(loft.events, 0, "under the loft floor (the crawl passage, a fall): no event")
	him.position = Vector3(_floor_x(10.0), top + 20.0, 0.0)
	_run(loft, 30.0)
	check_eq(loft.events, 0, "far over it: no event")
	var first: float = loft.intervals[0]
	_stand(loft, _floor_x(10.0), top)
	_run(loft, first - 0.1)
	check_eq(loft.events, 0, "back in the loft the timer starts from where it was: not yet")
	_run(loft, 0.2)
	check_eq(loft.events, 1, "then the first event, after its own %.0f s" % first)
	him.dead = true
	var events: int = loft.events
	_run(loft, 30.0)
	check_eq(loft.events, events, "no event while he is dead")


# --- The desk -----------------------------------------------------------------------------------------------

func test_the_desk_pieces_jiggle_a_little_on_every_event_and_come_to_rest() -> void:
	var def: LoftDefScript = _def()
	var loft: LoftScript = _loft()
	_stand(loft, _floor_x(10.0), _plat("k4_loft").top)
	check_eq(loft.shake_offset_m(), 0.0, "at rest at the start")
	var widest: float = 0.0
	var shaking: int = 0
	for i: int in int(20.0 / DT):
		loft.step(DT)
		widest = maxf(widest, absf(loft.shake_offset_m()))
		if loft.shake_t >= 0.0:
			shaking += 1
	check(widest > 0.0, "the desk moved")
	check(widest <= def.shake_amp_cm * _m() + 0.0001, "never more than %.2f cm = %.3f m (it moved %.3f)" % [def.shake_amp_cm, def.shake_amp_cm * _m(), widest])
	check(widest >= def.shake_amp_cm * _m() * 0.3, "but visibly: %.3f m" % widest)
	check(shaking > 0 and shaking < int(20.0 / DT) / 3, "the shake is short (%d frames of %d)" % [shaking, int(20.0 / DT)])
	var desk_piece: Node3D = loft.piece_node("desk_pedestal")
	var wall: Node3D = loft.piece_node("wall_back")
	var wall_x: float = wall.global_position.x if wall.is_inside_tree() else wall.position.x
	loft.shake_t = 0.03
	loft.step(0.0)
	check(loft.shake_offset_m() != 0.0, "mid-shake the desk is off its place")
	check_eq(wall.position.x, wall_x, "the wall did not move")
	check_eq(loft.piece_node("sofa_seat").get_parent(), loft, "nor the sofa")
	check_eq(str(desk_piece.get_parent().name), "Desk", "the desk pieces hang on the desk node")
	for i: int in 40:
		loft.step(DT)
	check(loft.shake_t < 0.0 or loft.events > 0, "it ends")
	loft.shake_t = -1.0
	loft.step(0.0)
	check_eq(loft.shake_offset_m(), 0.0, "and back exactly where it stood")


func test_the_shake_moves_neither_the_steamer_nor_the_desk_platform_and_the_desk_top_picture_comes_back() -> void:
	await tree.process_frame
	var built: Array = _built_loft()
	var builder: SectionBuilderScript = built[0] as SectionBuilderScript
	var loft: LoftScript = built[1] as LoftScript
	check(loft != null, "the loft is built")
	if loft == null:
		return
	loft.target = _free_later(Him.new()) as Him
	var desk_p: LayoutGeometryScript.Placed = _plat("k4_desk")
	_stand(loft, desk_p.left + 2.0, desk_p.top)
	var steamer: Node3D = builder.jjigi_nodes[loft.def.steamer_id] as Node3D
	var steamer_at: Vector3 = steamer.global_position
	var body: StaticBody3D = builder.platform_nodes["k4_desk"] as StaticBody3D
	var body_at: Vector3 = body.global_position
	var meshes: Array[MeshInstance3D] = []
	var rest: Array[float] = []
	for child: Node in body.get_children():
		if child is MeshInstance3D:
			meshes.append(child as MeshInstance3D)
			rest.append((child as MeshInstance3D).position.x)
	check(not meshes.is_empty(), "the desk top has a picture")
	loft.set_physics_process(false)
	var moved: bool = false
	var picture_moved: bool = false
	for i: int in int(12.0 / DT):
		loft.step(DT)
		if absf(loft.shake_offset_m()) > 0.0:
			moved = true
			check_eq(steamer.global_position, steamer_at, "the 찜기 stands still while the desk shakes")
			check_eq(body.global_position, body_at, "and so does the desk's collider")
			if absf(meshes[0].position.x - rest[0]) > 0.0:
				picture_moved = true
	check(moved, "the desk shook")
	check(picture_moved, "the desk top's picture jiggled")
	loft.shake_t = -1.0
	loft.step(0.0)
	for i: int in meshes.size():
		check(absf(meshes[i].position.x - rest[i]) < 0.0001, "the picture is back at rest afterwards")
	# Mid-shake the loft goes (a death builds a new one): the desk top is put back.
	loft.shake_t = 0.03
	loft.step(0.0)
	check(absf(meshes[0].position.x - rest[0]) > 0.0, "mid-shake")
	builder.spawn_section("kitchen_k4")
	await tree.process_frame
	await tree.process_frame
	for i: int in meshes.size():
		check(absf(meshes[i].position.x - rest[i]) < 0.0001, "the loft's rebuild leaves the desk top at rest")


# --- The splatter -----------------------------------------------------------------------------------------

func test_the_drops_land_within_the_radius_of_him_on_the_surface_he_stands_on() -> void:
	var def: LoftDefScript = _def()
	var radius: float = def.splat_radius_cm * _m()
	var cases: Array = [["k4_loft", 12.0], ["k4_loft_box_1", 1.5], ["k4_binder_3", 1.0], ["k4_desk", 8.0]]
	for case: Array in cases:
		var p: LayoutGeometryScript.Placed = _plat(case[0])
		var loft: LoftScript = _loft()
		var him: Him = _stand(loft, p.left + float(case[1]), p.top)
		var splats: Array[SplatScript] = _all_splats(loft, him, 30)
		check(splats.size() >= 30 * def.splat_drops_min * 0.6, "%s: drops fell (%d)" % [case[0], splats.size()])
		var lo: float = INF
		var hi: float = -INF
		for splat: SplatScript in splats:
			check(absf(splat.centre_x - him.position.x) <= radius + 0.0001, "%s: %.2f m from him is within %.2f" % [case[0], splat.centre_x - him.position.x, radius])
			check(absf(splat.top_y - p.top) < 0.0001, "%s: on its own top, not another surface" % case[0])
			check(splat.centre_x - splat.width_m * 0.5 >= p.left and splat.centre_x + splat.width_m * 0.5 <= p.right, "%s: wholly on the surface" % case[0])
			check(absf(splat.position.y - (p.top - loft.position.y)) < 0.0001, "%s: placed at the surface's height" % case[0])
			lo = minf(lo, splat.centre_x)
			hi = maxf(hi, splat.centre_x)
		check(hi - lo > minf(radius, p.length()) * 0.3, "%s: spread around him (%.2f m)" % [case[0], hi - lo])
		var one: LoftScript = _loft()
		var him2: Him = _stand(one, p.left + float(case[1]), p.top)
		var count: int = one.burst(_surface_under(one, him2), him2.position.x).size()
		check(count >= 1 and count <= def.splat_drops_max, "%s: a burst is %d drops (data %d..%d)" % [case[0], count, def.splat_drops_min, def.splat_drops_max])


func test_in_the_air_over_the_desk_the_surface_is_the_desk_and_on_the_floor_under_it_the_floor() -> void:
	var loft: LoftScript = _loft()
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var floor_p: LayoutGeometryScript.Placed = _plat("k4_loft")
	check_eq(loft.surface_of(desk.center_x(), desk.top + 1.5).get("id"), "k4_desk", "jumping over the desk: the desk")
	check_eq(loft.surface_of(desk.center_x(), floor_p.top).get("id"), "k4_loft", "on the floor under the desk: the floor")
	check_eq(loft.surface_of(desk.center_x(), floor_p.top - 2.0).size(), 0, "under the floor: none")
	check_eq(loft.surface_of(floor_p.right + 0.5, floor_p.top).size(), 0, "past the last board, over the hole: none")
	check_eq(loft.surface_of(floor_p.left - 1.0, floor_p.top).size(), 0, "before the loft: none")


func test_the_drops_stay_out_of_the_hole_the_cup_the_passage_lip_and_the_steamer() -> void:
	await tree.process_frame
	var built: Array = _built_loft()
	var loft: LoftScript = built[1] as LoftScript
	var builder: SectionBuilderScript = built[0] as SectionBuilderScript
	check(loft != null, "the loft is built")
	if loft == null:
		return
	loft.target = _free_later(Him.new()) as Him
	var floor_p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var margin: float = loft.def.splat_edge_margin_cm * _m()
	# The hole: him at the last board.
	var him: Him = _stand(loft, floor_p.right - 0.4, floor_p.top)
	for splat: SplatScript in _all_splats(loft, him, 60):
		check(splat.centre_x + splat.width_m * 0.5 <= floor_p.right - margin + 0.0001, "never over the hole (right edge %.2f of %.2f)" % [splat.centre_x + splat.width_m * 0.5, floor_p.right])
	_clear_splats(loft)
	# The cup.
	var cups: Array[Node] = tree.get_nodes_in_group("hiding_cups")
	check_eq(cups.size(), 1, "one cup")
	var cup: Node3D = cups[0] as Node3D
	var half: float = float(cup.get("def").get("rim_width_cm")) * _m() * 0.5
	him = _stand(loft, cup.global_position.x + 0.5, floor_p.top)
	var near_cup: int = 0
	for splat: SplatScript in _all_splats(loft, him, 60):
		check(splat.centre_x + splat.width_m * 0.5 <= cup.global_position.x - half or splat.centre_x - splat.width_m * 0.5 >= cup.global_position.x + half, "never under the cup (splat %.2f, cup %.2f)" % [splat.centre_x, cup.global_position.x])
		near_cup += 1
	check(near_cup > 20, "(drops fell around it)")
	_clear_splats(loft)
	# The passage's lip.
	var crawl: Node3D = tree.get_first_node_in_group("crawl_passages") as Node3D
	var lip_left: float = float(crawl.get("lip_left"))
	var lip_right: float = float(crawl.get("lip_right"))
	check(lip_right > lip_left, "the passage has a lip")
	him = _stand(loft, minf(lip_left, floor_p.right - 0.4), floor_p.top)
	for splat: SplatScript in _all_splats(loft, him, 60):
		check(splat.centre_x + splat.width_m * 0.5 <= lip_left or splat.centre_x - splat.width_m * 0.5 >= lip_right, "never on the lip")
	_clear_splats(loft)
	# The 찜기: on the desk beside it, and on its lid.
	var steamer: Node3D = builder.jjigi_nodes[loft.def.steamer_id] as Node3D
	var span: Vector2 = steamer.call("lid_span")
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var widest: float = float(steamer.get("def").call("widest_cm")) * _m() * 0.5
	var centre: float = (span.x + span.y) * 0.5
	for on_lid: bool in [false, true]:
		var feet: float = float(steamer.call("lid_top_y")) if on_lid else desk.top
		var at: float = span.y - 0.5 if on_lid else centre + widest + 0.3
		him = _stand(loft, at, feet)
		var splats: Array[SplatScript] = _all_splats(loft, him, 60)
		check(on_lid or splats.size() > 0, "drops fell on the desk beside it")
		for splat: SplatScript in splats:
			check(absf(splat.top_y - desk.top) < 0.0001, "on the desk's top")
			check(splat.centre_x + splat.width_m * 0.5 <= centre - widest or splat.centre_x - splat.width_m * 0.5 >= centre + widest, "never on the 찜기 (splat %.2f, 찜기 %.2f +- %.2f)" % [splat.centre_x, centre, widest])
		_clear_splats(loft)
	# Standing in the middle of the lid every drop within the radius would be on the 찜기: none falls.
	him = _stand(loft, centre, float(steamer.call("lid_top_y")))
	check_eq(_all_splats(loft, him, 20).size(), 0, "in the middle of the lid nothing falls (all of it is 찜기)")
	_clear_splats(loft)
	# The floor under the desk is not the desk: a drop may land under the 찜기's x there.
	him = _stand(loft, centre, floor_p.top)
	var any_under: bool = false
	for splat: SplatScript in _all_splats(loft, him, 30):
		if absf(splat.centre_x - centre) < widest:
			any_under = true
	check(any_under, "on the loft floor the 찜기's x is no keep-out (it is on the desk)")
	_clear_splats(loft)
	# In the passage (feet down in it): nothing.
	var events: int = loft.events
	him.position = Vector3(floor_p.left + 1.0, floor_p.top - 2.0, 0.0)
	loft.set_physics_process(false)
	_run(loft, 30.0)
	check(loft.splats.is_empty() and loft.events == events, "in the crawl passage nothing falls")


func test_the_splats_are_seeded_per_life() -> void:
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var xs: Array = []
	for life: int in [1, 1, 2]:
		var loft: LoftScript = _loft(null, SEED, life)
		var him: Him = _stand(loft, p.left + 12.0, p.top)
		var line: Array[float] = []
		for splat: SplatScript in loft.burst(_surface_under(loft, him), him.position.x):
			line.append(splat.centre_x)
		xs.append(line)
	check(xs[0].size() > 0, "drops fell")
	check_eq(xs[0], xs[1], "the same life, the same drops")
	check(xs[0] != xs[2], "another life, other drops")


# --- Fade, cap, slippery --------------------------------------------------------------------------------

func test_a_splat_is_translucent_creamy_white_and_fades_over_8_s_then_goes() -> void:
	var def: LoftDefScript = _def()
	check(def.splat_color.a > 0.2 and def.splat_color.a < 0.9, "translucent")
	check(def.splat_color.r > 0.9 and def.splat_color.g > 0.88 and def.splat_color.b > 0.7 and def.splat_color.b < def.splat_color.r, "creamy white")
	var loft: LoftScript = _loft()
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: Him = _stand(loft, p.left + 12.0, p.top)
	var splat: SplatScript = loft.burst(_surface_under(loft, him), him.position.x)[0]
	check(not splat.landed and splat.alpha() == 0.0, "first it falls")
	var fall_frames: int = 0
	while not splat.landed and fall_frames < 600:
		splat.step(DT)
		fall_frames += 1
	check(absf(fall_frames * DT - def.splat_fall_s) < 0.05, "it lands after %.2f s (%.2f)" % [def.splat_fall_s, fall_frames * DT])
	check(absf(splat.alpha() - def.splat_color.a) < 0.001, "fresh: the data's opacity")
	var mat: StandardMaterial3D = splat.get_node("Splat").material_override as StandardMaterial3D
	check(mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "a translucent material")
	var alphas: Array[float] = []
	for second: int in 8:
		for i: int in 60:
			splat.step(DT)
		alphas.append(splat.alpha())
	check(absf(alphas[3] - def.splat_color.a * 0.5) < 0.01, "half gone after 4 s (%.3f)" % alphas[3])
	for i: int in alphas.size() - 1:
		check(alphas[i] > alphas[i + 1], "fading all the time")
	for i: int in 6:
		splat.step(DT)
	check(splat.is_gone(), "gone after 8 s")
	check(absf(mat.albedo_color.a - splat.alpha()) < 0.001, "the picture follows")
	# In the loft it is removed once gone.
	var loft2: LoftScript = _loft()
	var him2: Him = _stand(loft2, p.left + 12.0, p.top)
	loft2.burst(_surface_under(loft2, him2), him2.position.x)
	check(loft2.splats.size() > 0, "a burst")
	him2.position.x = p.left - 10.0 # out of the loft: no new bursts
	_run(loft2, def.splat_fall_s + def.splat_life_s + 0.5)
	check(loft2.splats.is_empty(), "all of them fade out and go")


func test_over_the_cap_the_oldest_fades_first_and_the_cap_is_in_the_data() -> void:
	var def: LoftDefScript = _def().duplicate(true) as LoftDefScript
	def.splat_cap = 6
	def.splat_drops_min = 3
	def.splat_drops_max = 3
	var loft: LoftScript = _loft(def)
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: Him = _stand(loft, p.left + 12.0, p.top)
	var surface: Dictionary = _surface_under(loft, him)
	var first: Array[SplatScript] = loft.burst(surface, him.position.x)
	_age(loft, him, 0.5)
	for splat: SplatScript in first:
		check(splat.landed and not splat.is_evicting(), "inside the cap nothing fades early")
	var second: Array[SplatScript] = loft.burst(surface, him.position.x)
	_age(loft, him, 0.5)
	var third: Array[SplatScript] = loft.burst(surface, him.position.x)
	check(loft.solid_count() <= 6, "never more than the cap (%d)" % loft.solid_count())
	for splat: SplatScript in first:
		check(splat.is_evicting(), "the oldest burst fades first")
	for splat: SplatScript in second + third:
		check(not splat.is_evicting(), "the newer ones stay")
	_age(loft, him, def.splat_evict_fade_s + 0.1)
	for splat: SplatScript in first:
		check(not is_instance_valid(splat) or splat.is_queued_for_deletion(), "and is gone within %.1f s" % def.splat_evict_fade_s)
	for i: int in 30:
		loft.burst(surface, him.position.x)
		_age(loft, him, 0.4)
		check(loft.solid_count() <= 6, "still within the cap after burst %d (%d)" % [i, loft.solid_count()])
	var bigger: LoftDefScript = def.duplicate(true) as LoftDefScript
	bigger.splat_cap = 100
	var loose: LoftScript = _loft(bigger)
	var him2: Him = _stand(loose, p.left + 12.0, p.top)
	for i: int in 10:
		loose.burst(_surface_under(loose, him2), him2.position.x)
	check(loose.solid_count() == loose.splats.size() and loose.splats.size() == 30, "a bigger cap in the data keeps them all (%d)" % loose.splats.size())


## Ages the splats only (him far from the loft, so no new event comes), then puts him back.
func _age(loft: LoftScript, him: Him, seconds: float) -> void:
	var at: Vector3 = him.position
	him.position.x = -999.0
	_run(loft, seconds)
	him.position = at


func test_standing_on_a_splat_makes_the_floor_slippery_and_the_data_switches_it_off() -> void:
	var def: LoftDefScript = _def()
	var loft: LoftScript = _loft()
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: Him = _stand(loft, p.left + 12.0, p.top)
	var splat: SplatScript = loft.burst(_surface_under(loft, him), him.position.x)[0]
	for other: SplatScript in loft.splats:
		if other != splat:
			other.free()
	loft.splats = [splat] as Array[SplatScript]
	him.position.x = splat.centre_x
	loft.step(0.0)
	check_eq(him.slip_calls, 0, "while it is still falling the floor is not slippery")
	for i: int in 30:
		splat.step(DT)
	loft.step(0.0)
	check(him.slip_calls > 0 and absf(him.slip_told - def.splat_slip_linger_s) < 0.0001, "on it: apply_slip(%.2f) like the 시금치 patch" % def.splat_slip_linger_s)
	him.slip_calls = 0
	him.position.x = splat.centre_x + splat.width_m * 0.5 + 1.0
	loft.step(0.0)
	check_eq(him.slip_calls, 0, "beside it: not slippery")
	him.position = Vector3(splat.centre_x, p.top + 3.0, 0.0)
	loft.step(0.0)
	check_eq(him.slip_calls, 0, "high over it (a jump): not slippery")
	# Switched off in the data: a picture only.
	var off_def: LoftDefScript = def.duplicate(true) as LoftDefScript
	off_def.splat_slippery = false
	var off: LoftScript = _loft(off_def)
	var him2: Him = _stand(off, p.left + 12.0, p.top)
	var splat2: SplatScript = off.burst(_surface_under(off, him2), him2.position.x)[0]
	him2.position.x = splat2.centre_x
	for i: int in 30:
		splat2.step(DT)
	off.step(0.0)
	check_eq(him2.slip_calls, 0, "slippery = false: nothing slips")
	check(splat2.landed and splat2.alpha() > 0.0, "(the splat is still there)")


func test_a_splat_hurts_nothing_blocks_nothing_and_is_nothing_the_rat_looks_at() -> void:
	var loft: LoftScript = _loft()
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: Him = _stand(loft, p.left + 12.0, p.top)
	var splats: Array[SplatScript] = loft.burst(_surface_under(loft, him), him.position.x)
	check(splats.size() > 0, "drops")
	for splat: SplatScript in splats:
		var todo: Array[Node] = [splat]
		while not todo.is_empty():
			var node: Node = todo.pop_back()
			todo.append_array(node.get_children())
			check(not (node is CollisionObject3D or node is CollisionShape3D), "no collider")
			check(not (node is Label3D or node is AudioStreamPlayer or node is AudioStreamPlayer3D), "no text, no sound")
		for group: String in ["enemies", "player", "dropped_loot", "loft_crumbs", "snap_traps", "glue_traps", "hiding_cups", "hazards"]:
			check(not splat.is_in_group(group), "not in '%s' (nothing reacts to it)" % group)
		check(splat.has_method("set_enabled"), "it has set_enabled")
	var source: String = (load("res://enemies/loft_rat.gd") as GDScript).source_code
	check(not "loft_splat" in source, "the rat's script knows nothing of them")


# --- Switched off, cleared -------------------------------------------------------------------------------

func test_switched_off_the_shake_the_drops_and_the_splats_stand_still_and_carry_on_when_on() -> void:
	var loft: LoftScript = _loft()
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	_stand(loft, p.left + 12.0, p.top)
	_run(loft, 8.0)
	check(loft.events > 0 and not loft.splats.is_empty(), "it ran")
	loft.shake_t = 0.05
	loft.step(0.0)
	var events: int = loft.events
	var clock: float = loft.clock
	var offset: float = loft.shake_offset_m()
	var alphas: Array[float] = []
	var ages: Array[float] = []
	for splat: SplatScript in loft.splats:
		alphas.append(splat.alpha())
		ages.append(splat.age)
	var count: int = loft.splats.size()
	loft.set_enabled(false)
	_run(loft, 20.0)
	check_eq(loft.events, events, "no new event")
	check_eq(loft.clock, clock, "the clock stands still")
	check_eq(loft.shake_offset_m(), offset, "the desk stands where it was")
	check_eq(loft.splats.size(), count, "no splat added or removed")
	for i: int in loft.splats.size():
		check_eq(loft.splats[i].age, ages[i], "a splat did not age")
		check_eq(loft.splats[i].alpha(), alphas[i], "or fade")
		check(not loft.splats[i].enabled, "each splat is switched off too")
	loft.set_enabled(true)
	_run(loft, 5.0)
	check(loft.clock > clock and loft.events > events, "on again it carries on")


func test_a_loft_built_anew_has_no_splats_and_its_own_timeline() -> void:
	await tree.process_frame
	var built: Array = _built_loft()
	var builder: SectionBuilderScript = built[0] as SectionBuilderScript
	var loft: LoftScript = built[1] as LoftScript
	check(loft != null, "the loft is built")
	if loft == null:
		return
	loft.target = _free_later(Him.new()) as Him
	var p: LayoutGeometryScript.Placed = _plat("k4_loft")
	_stand(loft, p.left + 12.0, p.top)
	loft.set_physics_process(false)
	_run(loft, 10.0)
	check(not loft.splats.is_empty() and tree.get_nodes_in_group("loft_splats").size() > 0, "splats in the room")
	builder.spawn_section("kitchen_k4") # a death
	await tree.process_frame
	await tree.process_frame
	check_eq(tree.get_nodes_in_group("loft_splats").size(), 0, "a new life: no splat left")
	var fresh: LoftScript = _loft_of(builder)
	check(fresh != null and fresh != loft and fresh.splats.is_empty() and fresh.events == 0, "a fresh loft: nothing yet")
	check_eq(builder.life_of("kitchen_k4"), 2, "it is the second life")
	check(fresh != null and fresh.intervals.size() == 1, "and its own timeline starts")
