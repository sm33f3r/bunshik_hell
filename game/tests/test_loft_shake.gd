extends "res://tests/base_test.gd"
## Tasks 3c-iii-a2-7 and a2-8 (the desk shakes every 2, 3 or 4 s: a picture only; the splatter of drops is gone), fast checks on fresh instances (no autoload,
## a stand-in for him): the shake's intervals (2, 3 or 4 s, seeded per life, running only while he is in the loft), the desk's jiggle (and the 찜기
## on it staying still), that no fluid code or data is left anywhere, and standing still when switched off. Real input / physics:
## physics/test_manager_loft_run.gd and physics/test_loft_pause.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const LoftScript := preload("res://hazards/manager_loft.gd")
const LoftDefScript := preload("res://hazards/manager_loft_def.gd")

const LOFT_DEF_PATH := "res://data/loft/manager_loft.tres"
const DT: float = 1.0 / 60.0
const SEED: int = 4242


## A stand-in for him: where he is and how tall.
class Him extends Node3D:
	var body_half_height: float = 0.32
	var dead: bool = false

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
	for id: String in def.shake_surface_ids:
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


# --- Data -----------------------------------------------------------------------------------------------

func test_the_data_has_the_shake_and_passes_its_own_checks() -> void:
	var def: LoftDefScript = _def()
	check(def.shake_problems().is_empty(), "shake problems: " + str(def.shake_problems()))
	var gaps: Array[float] = [2.0, 3.0, 4.0]
	check_eq(def.shake_intervals_s, gaps, "the pause between shakes is one of 2, 3 or 4 s")
	for id: String in def.shake_surface_ids:
		check(_plat(id) != null, "surface '%s' is a platform of the layout" % id)
	check(def.shake_surface_ids.has("k4_loft") and def.shake_surface_ids.has("k4_desk") and def.shake_surface_ids.has("k4_loft_box_1"), "the floor, the boxes and the desk")
	var broken: LoftDefScript = def.duplicate(true) as LoftDefScript
	broken.shake_intervals_s = [0.2]
	check(not broken.shake_problems().is_empty(), "a shake interval shorter than the shake is caught")
	broken.shake_intervals_s = []
	check(not broken.shake_problems().is_empty(), "no interval is caught")
	print("      [a2-8] real cm: shake %.1f cm (%.3f m) for %.2f s; the desk top is %.1f m over the loft floor" % [def.shake_amp_cm, def.shake_amp_cm * _m(), def.shake_duration_s, _plat("k4_desk").top - _plat("k4_loft").top])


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
	check(loft.shake_offset_m() == 0.0, "the desk stands still")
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


# --- No fluid -------------------------------------------------------------------------------------------------------

## No code or data of the loft's desk shake is left of the splatter (a2-8): not the script, not a field, not a group, not a test.
func test_no_splatter_code_or_data_remains() -> void:
	check(not FileAccess.file_exists("res://hazards/loft_splat.gd"), "the splat script is deleted")
	check(not FileAccess.file_exists("res://hazards/loft_splat.gd.uid"), "and its .uid")
	check(not FileAccess.file_exists("res://tests/test_loft_splatter.gd"), "and its test")
	for path: String in ["res://hazards/manager_loft.gd", "res://hazards/manager_loft_def.gd", "res://data/loft/manager_loft.tres"]:
		var text: String = FileAccess.get_file_as_string(path).to_lower()
		check(not text.contains("splat") and not text.contains("slip") and not text.contains("keepout"), "%s has no splat, slip or keep-out left" % path)
	var names: Array[String] = []
	for prop: Dictionary in _def().get_property_list():
		names.append(String(prop["name"]))
	for name: String in names:
		check(not name.begins_with("splat"), "the def has no field '%s'" % name)
	var loft: LoftScript = LoftScript.new()
	_nodes.append(loft)
	for member: String in ["splats", "keepouts", "burst", "splat_spots", "_apply_slip", "_step_splats"]:
		check(not (member in loft) and not loft.has_method(member), "the loft has no '%s'" % member)
	check(not (loft.is_in_group("loft_splats")), "and no group of splats")
	for file: String in ["res://hazards/manager_loft.gd", "res://hazards/manager_loft_def.gd", "res://data/loft/manager_loft.tres"]:
		check(FileAccess.file_exists(file), "(%s exists)" % file)


## Switched off, the desk stands still; the shake is a picture only: nothing is made, nothing is added to the room.
func test_switched_off_the_desk_stands_still_and_the_shake_adds_no_node() -> void:
	var loft: LoftScript = _loft()
	_stand(loft, _floor_x(10.0), _plat("k4_loft").top)
	var children: int = loft.get_child_count()
	loft.set_enabled(false)
	_run(loft, 30.0)
	check(loft.events == 0 and loft.clock == 0.0 and loft.shake_offset_m() == 0.0, "off: nothing runs (clock %.2f, %d events)" % [loft.clock, loft.events])
	loft.set_enabled(true)
	_run(loft, 30.0)
	check(loft.events > 3, "on: it shakes again (%d events)" % loft.events)
	check_eq(loft.get_child_count(), children, "and a shake adds nothing to the room (no drops, no splashes)")
