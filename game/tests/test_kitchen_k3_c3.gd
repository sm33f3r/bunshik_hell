extends "res://tests/base_test.gd"
## Task 3c-ii-c3 (K3 part 3), fast checks on fresh instances: the utensil rail (swing, the loose hook, the strainer net, the tongs), the
## order printer and its slips (range, sag and tear, the cap of three, the DDEOK tokens and the pay-once rule), the mozzarella bag
## (the heads, their timing, no repeat), the 라볶이 pan, and that the data fits the layout and keeps everything optional.
## Real input / real physics: physics/test_kitchen_k3_c3_run.gd. The message system itself: test_message_system.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const RangeDefScript := preload("res://hazards/stove_range_def.gd")
const RangeScript := preload("res://hazards/stove_range.gd")
const UtensilScript := preload("res://hazards/utensil.gd")
const SlipScript := preload("res://hazards/printed_slip.gd")
const PrinterScript := preload("res://hazards/message_printer.gd")
const MozzarellaScript := preload("res://hazards/mozzarella_bag.gd")
const HeadsScript := preload("res://hazards/mozzarella_heads.gd")
const RabokkiScript := preload("res://hazards/rabokki_pan.gd")
const RailScript := preload("res://hazards/utensil_rail.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const MessagePickerScript := preload("res://systems/message_picker.gd")

const RANGE_DEF_PATH := "res://data/stove/stove_range.tres"
const TEMP_DIR := "user://test_tmp_c3"
const DT: float = 1.0 / 60.0

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	MessagePickerScript.forget_session()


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


func _placed() -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(_layout(), _reach(), _anchor())


func _def() -> RangeDefScript:
	return load(RANGE_DEF_PATH) as RangeDefScript


func _add(node: Node) -> Node:
	tree.root.add_child(node)
	_nodes.append(node)
	return node


## A stand-in for him with what the hazards ask of him.
class Dummy extends Node3D:
	var body_half_height: float = 0.32
	var grounded: bool = true
	var velocity: Vector3 = Vector3.ZERO
	var facing: float = 1.0
	var held_by: Node = null
	var invulnerable: bool = false
	var hurt_count: int = 0

	func is_invulnerable() -> bool:
		return invulnerable

	func grab(by: Node) -> bool:
		if held_by != null:
			return false
		held_by = by
		return true

	func release_grab() -> void:
		held_by = null

	func hurt(_half_hearts: int, _source_x: float) -> bool:
		hurt_count += 1
		return true


## Him standing with his feet at `feet_y`.
func _dummy(x: float, feet_y: float) -> Dummy:
	var d: Dummy = _add(Dummy.new()) as Dummy
	d.global_position = Vector3(x, feet_y + d.body_half_height, 0.0)
	return d


func _utensil(utensil_id: String, player: Node3D = null) -> UtensilScript:
	var u: UtensilScript = UtensilScript.new()
	for d: Resource in _def().rail.utensils:
		if d.id == utensil_id:
			u.position = Vector3(float(d.hook_x_cm) * _m(), 40.0, 0.0)
			_add(u)
			u.setup(d, _m())
			break
	u.target_player = player
	return u


func _printer(seed_value: int, player: Node3D, gs: GameStateScript = null, printer_def: Resource = null) -> PrinterScript:
	var p: PrinterScript = PrinterScript.new()
	p.beep_enabled = false
	_add(p)
	p.setup(printer_def if printer_def != null else _def().printer, _m(), seed_value, -5.0)
	p.target_player = player
	p.game_state = gs
	return p


func _printer_x() -> float:
	return _def().printer.x_cm * _m()


func _run(node: Object, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		node.call("step", DT)


func _stand_on(player: Dummy, u: UtensilScript) -> void:
	player.global_position = Vector3(u.surface_point().x, u.surface_point().y + player.body_half_height, 0.0)


# --- The data and the layout --------------------------------------------------------------------------------

func test_the_hood_data_matches_the_layout_platform_and_covers_its_slot_markers() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var layout: MapLayoutScript = _layout()
	var range_p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_range")
	var hood: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_hood")
	var def: RangeDefScript = _def()
	check(absf((hood.left - range_p.left) / _m() - def.hood_left_cm) < 0.5, "the hood starts where the data says: %.1f cm" % ((hood.left - range_p.left) / _m()))
	check(absf((hood.right - hood.left) / _m() - def.hood_length_cm) < 0.5, "the hood is as long as the data says")
	check(absf((hood.top - range_p.top) / _m() - def.hood_rise_cm) < 0.5, "the hood is as high as the data says")
	var spans: Dictionary = {
		def.rail.slot_id: Vector2(def.rail.left_cm, def.rail.right_cm),
		def.printer.slot_id: Vector2(def.printer.x_cm - def.printer.width_cm * 0.5, def.printer.x_cm + def.printer.width_cm * 0.5),
		def.rabokki.slot_id: Vector2(def.rabokki.x_cm - def.rabokki.pan_diameter_cm * 0.5, def.rabokki.x_cm + def.rabokki.pan_diameter_cm * 0.5),
		def.mozzarella.slot_id: Vector2(def.mozzarella.x_cm - def.mozzarella.bag_width_cm * 0.5, def.mozzarella.x_cm + def.mozzarella.bag_width_cm * 0.5),
	}
	for marker: Resource in layout.section("kitchen_k3").markers:
		if spans.has(marker.id):
			var x_cm: float = (LayoutGeometryScript.item_x(placed, marker, layout) - range_p.left) / _m()
			var span: Vector2 = spans[marker.id]
			check(x_cm >= span.x and x_cm <= span.y, "the slot marker %s (%.0f cm) is on its thing (%s)" % [marker.id, x_cm, str(span)])
			spans.erase(marker.id)
	check(spans.is_empty(), "every slot has its marker: %s" % str(spans.keys()))
	check_eq(def.rail.utensils.size(), 4, "four utensils")
	var kinds: Array[String] = []
	var loose: Array[String] = []
	for u: Resource in def.rail.utensils:
		kinds.append(u.kind)
		if u.loose:
			loose.append(u.id)
	check_eq(kinds, ["ladle", "flipper", "strainer", "tongs"] as Array[String], "국자, 뒤집개, 뜰채, 집게")
	check_eq(loose, ["flipper"] as Array[String], "one loose hook: the 뒤집개")


func test_the_utensils_can_be_reached_from_the_hood_and_from_each_other() -> void:
	var reach: JumpReachScript = _reach()
	var rail: Resource = _def().rail
	var surfaces: Array[Dictionary] = []
	for u: Resource in rail.utensils:
		var top: float = (rail.height_cm - u.drop_cm) * _m()
		surfaces.append({"id": u.id, "left": (u.hook_x_cm - u.width_cm * 0.5) * _m(), "right": (u.hook_x_cm + u.width_cm * 0.5) * _m(), "top": top})
		var lowest: float = top - maxf(u.thickness_cm * _m(), 0.2) - (u.net_depth_cm * _m() if u.kind == "strainer" else 0.0)
		check(lowest >= 0.64 + 0.3, "he can walk under %s: its lowest solid is %.2f m over the hood (his height is 0.64 m)" % [u.id, lowest])
		check(top <= reach.jump_height - 0.4, "%s can be jumped onto from the hood (%.2f m of %.2f m)" % [u.id, top, reach.jump_height])
	for i: int in surfaces.size() - 1:
		var gap: float = float(surfaces[i + 1]["left"]) - float(surfaces[i]["right"])
		var rise: float = float(surfaces[i + 1]["top"]) - float(surfaces[i]["top"])
		check(gap > 0.5, "%s and %s do not overlap" % [surfaces[i]["id"], surfaces[i + 1]["id"]])
		check(gap < reach.distance_for_rise(maxf(rise, 0.0)) * 0.7, "%s to %s is a jump (gap %.2f m)" % [surfaces[i]["id"], surfaces[i + 1]["id"], gap])
	var printer: Resource = _def().printer
	var utensils_right: float = 0.0
	for u: Resource in rail.utensils:
		utensils_right = maxf(utensils_right, u.hook_x_cm + u.width_cm * 0.5)
	for i: int in printer.max_hanging:
		var left_edge: float = printer.x_cm - printer.first_slot_gap_cm - float(i) * printer.slot_spacing_cm - printer.slip_width_cm * 0.5
		check(left_edge > utensils_right, "slip place %d is clear of the utensils" % i)
	check(printer.x_cm + printer.width_cm * 0.5 <= _def().hood_left_cm + _def().hood_length_cm, "the printer is on the hood")


func test_nothing_of_the_hood_is_required_and_the_layout_checks_pass() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	check(LayoutGeometryScript.validate(placed, reach, layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, reach, layout)))
	var problems: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(problems.is_empty(), "progress graph: " + str(problems))
	check(ProgressGraphScript.unreachable(layout, placed, reach, {}).is_empty(), "every table of the way through can be got to")
	for section: Resource in layout.sections:
		for platform: Resource in section.platforms:
			check(not String(platform.id).contains("utensil") and not String(platform.id).contains("slip"), "no layout platform for the hood things")
	var range_def: RangeDefScript = _def()
	check(range_def.optional_platform_ids.has("k3_rack"), "the old optional ledge is still there")
	check_eq(range_def.exit_platform_id, "k3_hood", "the required route still ends on the hood")
	check_eq(int(range_def.burners.size()), 3, "the three burners are as before")


func test_the_lane_rules_pass_and_the_scenery_stands_behind_the_lane() -> void:
	await tree.process_frame
	var layout: MapLayoutScript = _layout()
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	_add(builder)
	builder.build(layout, _placed(), _m(), _data().dims().counter_depth_cm * _m())
	var offenders: Array[String] = LaneRulesScript.offenders(builder, _data().dims().counter_depth_cm * _m())
	check(offenders.is_empty(), "lane rules:\n        " + "\n        ".join(offenders))
	# The range is a hazard node, so the rules skip it: check its decor here. The printer, the pan and the bag stand entirely behind the lane.
	var lane_depth: float = _data().dims().counter_depth_cm * _m()
	var range_node: RangeScript = RangeScript.new()
	range_node.def = _def()
	_add(range_node)
	range_node.setup(0.0, 0.0, -10.0, lane_depth, 6.0)
	await tree.process_frame
	for scenery: Node3D in [range_node.rabokki, range_node.mozzarella]:
		for mesh: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(box.end.z <= -lane_depth * 0.5 + 0.001, "%s/%s is behind the lane (z up to %.2f)" % [scenery.name, mesh.name, box.end.z])
	for mesh: MeshInstance3D in range_node.printer.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() == range_node.printer:
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(box.end.z <= -lane_depth * 0.5 + 0.001, "the printer's %s is behind the lane (z up to %.2f)" % [mesh.name, box.end.z])


func test_a_range_built_again_has_everything_back_on_its_hook() -> void:
	var range_node: RangeScript = RangeScript.new()
	range_node.def = _def()
	_add(range_node)
	range_node.life = 2
	range_node.setup(0.0, 0.0, -10.0)
	check(range_node.rail != null and range_node.printer != null and range_node.rabokki != null and range_node.mozzarella != null, "all four are built")
	var flipper: UtensilScript = range_node.rail.utensil("flipper")
	flipper.let_go()
	range_node.reset()
	check(not flipper.is_fallen(), "reset hangs the flipper back")
	var other: RangeScript = RangeScript.new()
	other.def = _def()
	_add(other)
	other.life = 3
	other.setup(0.0, 0.0, -10.0)
	check(other.mozzarella.next_in_s != range_node.mozzarella.next_in_s or other.printer.picker.rng.seed != range_node.printer.picker.rng.seed, "a new life has its own seeds")


# --- The utensils ----------------------------------------------------------------------------------------

func test_a_landing_sets_the_ladle_swinging_and_it_dies_down_by_itself() -> void:
	var player: Dummy = _dummy(0.0, 0.0)
	var ladle: UtensilScript = _utensil("ladle", player)
	player.grounded = false
	ladle.step(DT)
	check_eq(ladle.angle, 0.0, "it hangs still")
	player.grounded = true
	_stand_on(player, ladle)
	player.velocity.x = 4.0
	player.facing = 1.0
	ladle.step(DT)
	check(ladle.standing, "he stands on it")
	check(ladle.omega > 0.4, "his landing kicks it: %.2f rad/s" % ladle.omega)
	var peak: float = 0.0
	for i: int in 240:
		ladle.step(DT)
		_stand_on(player, ladle)
		peak = maxf(peak, absf(ladle.angle))
	check(peak > 0.1, "it swings (%.2f rad)" % peak)
	check(peak <= deg_to_rad(ladle.def.max_angle_deg) + 0.001, "never past its limit")
	player.grounded = false
	_run(ladle, 120.0)
	check_eq(ladle.angle, 0.0, "after two minutes it hangs still again")


func test_a_standing_still_landing_still_gives_the_minimum_kick_the_way_he_faces() -> void:
	var player: Dummy = _dummy(0.0, 0.0)
	var ladle: UtensilScript = _utensil("flipper", player)
	player.facing = -1.0
	_stand_on(player, ladle)
	ladle.step(DT)
	check(ladle.omega < -ladle.def.min_kick * 0.9, "facing left it swings left: %.2f" % ladle.omega)


func test_only_the_loose_hook_lets_go_and_not_before_one_and_a_half_seconds() -> void:
	var player: Dummy = _dummy(0.0, 0.0)
	var flipper: UtensilScript = _utensil("flipper", player)
	flipper.set_test_ground(30.0)
	var ladle: UtensilScript = _utensil("ladle", player)
	_stand_on(player, flipper)
	var fell_at: float = -1.0
	for i: int in 200:
		flipper.step(DT)
		_stand_on(player, flipper)
		if flipper.is_fallen() and fell_at < 0.0:
			fell_at = float(i) * DT
	check(fell_at > 1.4 and fell_at < 1.65, "it lets go about 1.5 s after he starts standing on it (%.2f s)" % fell_at)
	_stand_on(player, ladle)
	_run(ladle, 10.0)
	check(not ladle.is_fallen(), "the ladle's hook holds")
	var flipper2: UtensilScript = _utensil("flipper", player)
	_stand_on(player, flipper2)
	_run(flipper2, 1.0)
	player.global_position = Vector3(100.0, 0.0, 0.0)
	_run(flipper2, 0.2)
	check_eq(flipper2.stood_s, 0.0, "the clock starts over when he is off it")
	check(not flipper2.is_fallen(), "and it still hangs")


func test_a_fallen_utensil_lies_where_it_lands_as_a_solid_prop() -> void:
	var flipper: UtensilScript = _utensil("flipper")
	flipper.set_test_ground(31.5)
	flipper.let_go()
	check(flipper.is_fallen(), "it let go")
	_run(flipper, 3.0)
	check_eq(flipper.fall_state, UtensilScript.Fall.RESTING, "it lies still")
	var surface_y: float = flipper.surface_point().y
	check(absf(surface_y - (31.5 + flipper._foot_below_surface())) < 0.01, "its surface is on the ground, its blade's thickness above it (%.2f)" % surface_y)
	check_eq(flipper.body.collision_layer, 1, "it is solid (the world layer)")
	check(not flipper.is_in_group("enemies"), "it is not an enemy: it never hurts")
	flipper.reset()
	check(not flipper.is_fallen() and absf(flipper.surface_point().y - (40.0 - flipper.drop_m())) < 0.01, "a new life hangs it back")


func test_the_strainer_slows_a_fall_and_never_hurts() -> void:
	var strainer: UtensilScript = _utensil("strainer")
	var player: Dummy = _dummy(strainer.global_position.x, 0.0)
	strainer.target_player = player
	var inside_y: float = strainer.global_position.y - strainer.drop_m() - 0.2
	player.global_position = Vector3(strainer.global_position.x, inside_y + player.body_half_height, 0.0)
	player.velocity = Vector3(0.0, -12.0, 0.0)
	strainer.step(DT)
	check(strainer.in_net, "he is in the net")
	check(player.velocity.y >= -strainer.def.sink_speed_mps - 0.001, "his fall is slowed to the sink speed: %.2f" % player.velocity.y)
	player.velocity = Vector3(0.0, 9.0, 0.0)
	strainer.step(DT)
	check_eq(player.velocity.y, 9.0, "a jump out is not slowed")
	player.global_position = Vector3(strainer.global_position.x + 30.0, inside_y, 0.0)
	strainer.step(DT)
	check(not strainer.in_net, "beside it he is free")
	check_eq(player.hurt_count, 0, "no damage")


func test_the_tongs_telegraph_snap_hold_and_let_go_without_damage() -> void:
	var tongs: UtensilScript = _utensil("tongs")
	var player: Dummy = _dummy(tongs.global_position.x, tongs.global_position.y - tongs.drop_m())
	tongs.target_player = player
	var grabbed: Array[bool] = [false]
	tongs.grabbed.connect(func() -> void: grabbed[0] = true)
	var releases: Array[String] = []
	tongs.released.connect(func(reason: String) -> void: releases.append(reason))
	_run(tongs, tongs.def.open_s - 0.1)
	check_eq(tongs.tongs_state, UtensilScript.Tongs.OPEN, "open at first")
	_run(tongs, 0.3)
	check_eq(tongs.tongs_state, UtensilScript.Tongs.TELEGRAPH, "then the telegraph")
	check(not grabbed[0], "it has not snapped yet")
	_run(tongs, tongs.def.telegraph_s + 0.1)
	check(grabbed[0] and tongs.held, "it snapped shut on him")
	check_eq(player.held_by, tongs, "he is held by it")
	check_eq(player.hurt_count, 0, "no damage")
	tongs.wiggle_press(-1)
	tongs.wiggle_press(1)
	tongs.wiggle_press(-1)
	check(tongs.held, "three presses are not enough")
	tongs.wiggle_press(1)
	check(not tongs.held and releases == ["wiggle"], "four alternations free him: %s" % str(releases))
	check_eq(player.held_by, null, "he is let go")
	player.invulnerable = false
	tongs.tongs_clock = tongs.def.open_s
	tongs.rearm_left = 0.0
	_run(tongs, tongs.def.telegraph_s + 0.3)
	check(tongs.held, "it caught him again")
	_run(tongs, tongs.def.hold_max_s + 0.2)
	check(not tongs.held and releases.back() == "timeout", "it lets go after its time: %s" % str(releases))
	player.global_position = Vector3(tongs.global_position.x + 20.0, player.global_position.y, 0.0)
	tongs.tongs_clock = tongs.def.open_s
	tongs.rearm_left = 0.0
	_run(tongs, tongs.def.telegraph_s + 0.3)
	check(not tongs.held, "nobody in the jaws: nothing held")
	player.global_position = Vector3(tongs.global_position.x, tongs.global_position.y - tongs.drop_m() + player.body_half_height, 0.0)
	player.invulnerable = true
	tongs.tongs_clock = tongs.def.open_s
	tongs.rearm_left = 0.0
	_run(tongs, tongs.def.telegraph_s + 0.3)
	check(not tongs.held, "it does not grab him in his i-frames")


func test_resetting_the_tongs_lets_him_go() -> void:
	var tongs: UtensilScript = _utensil("tongs")
	var player: Dummy = _dummy(tongs.global_position.x, tongs.global_position.y - tongs.drop_m())
	tongs.target_player = player
	tongs.tongs_clock = tongs.def.open_s
	_run(tongs, tongs.def.telegraph_s + 0.2)
	check(tongs.held, "held")
	tongs.reset()
	check(not tongs.held and player.held_by == null, "reset lets go")


# --- The printer and its slips ---------------------------------------------------------------------------

func test_it_prints_only_while_he_is_in_range_every_four_to_seven_seconds() -> void:
	var far: Dummy = _dummy(_printer_x() + _def().printer.range_m + 5.0, 0.0)
	var printer: PrinterScript = _printer(11, far)
	_run(printer, 30.0)
	check_eq(printer.print_count, 0, "nothing printed while he is out of range")
	var near: Dummy = _dummy(_printer_x() - 6.0, 0.0)
	near.grounded = false
	printer.target_player = near
	var times: Array[float] = []
	var clock: float = 0.0
	var seen: int = 0
	for i: int in roundi(70.0 / DT):
		printer.step(DT)
		clock += DT
		if printer.print_count != seen:
			seen = printer.print_count
			times.append(clock)
		for slip: SlipScript in printer.slips.duplicate():
			slip.tear_off() # nobody uses them: they go at once, so the printer is never held up by a full rail
			slip.step(10.0)
	check(times.size() >= 8, "it printed %d slips in 70 s" % times.size())
	check(times[0] <= _def().printer.first_print_s + 0.1, "the first comes soon after he arrives (%.2f s)" % times[0])
	for i: int in range(1, times.size()):
		var gap: float = times[i] - times[i - 1]
		check(gap >= _def().printer.interval_min_s - 0.05 and gap <= _def().printer.interval_max_s + 0.05,
			"slip %d came %.2f s after the one before" % [i, gap])


func test_never_more_than_three_hang_at_once_and_a_slot_frees_when_one_drops() -> void:
	var near: Dummy = _dummy(_printer_x() - 6.0, 0.0)
	near.grounded = false
	# Slips that stay a long while, so the rail fills up.
	var slow_def: Resource = _def().printer.duplicate()
	slow_def.drop_unused_s = 40.0
	var printer: PrinterScript = _printer(12, near, null, slow_def)
	var most: int = 0
	for i: int in roundi(35.0 / DT):
		printer.step(DT)
		for slip: SlipScript in printer.slips.duplicate():
			slip.step(DT)
		most = maxi(most, printer.hanging_count())
	check_eq(most, _def().printer.max_hanging, "three at most, and three did hang")
	check_eq(printer.print_count, 3, "the fourth waits: nothing more was printed while three hang")
	var first: SlipScript = printer.slips[0]
	first.tear_off()
	check_eq(printer.hanging_count(), 2, "a torn slip is not hanging any more")
	for i: int in roundi(10.0 / DT):
		printer.step(DT)
		for slip: SlipScript in printer.slips.duplicate():
			slip.step(DT)
		most = maxi(most, printer.hanging_count())
	check(printer.print_count > 3, "when one is gone a new one prints (%d)" % printer.print_count)
	check_eq(most, _def().printer.max_hanging, "still never more than three")
	var spots: Dictionary = {}
	for slip: SlipScript in printer.slips:
		if slip.is_hanging():
			check(not spots.has(roundf(slip.position.x * 10.0)), "no two hanging slips on one spot")
			spots[roundf(slip.position.x * 10.0)] = true


func test_a_slip_sags_under_him_and_tears_three_seconds_after_he_lands() -> void:
	var printer: PrinterScript = _printer(13, null)
	var slip: SlipScript = printer.print_slip()
	check(slip != null, "a slip was printed")
	slip.step(0.6)
	var player: Dummy = _dummy(slip.global_position.x, slip.global_position.y)
	slip.target_player = player
	var rest_y: float = slip.position.y
	var torn: Array[float] = [-1.0]
	var clock: Array[float] = [0.0]
	slip.torn.connect(func() -> void: torn[0] = clock[0])
	for i: int in 400:
		slip.step(DT)
		clock[0] += DT
		if slip.phase == SlipScript.Phase.HANGING:
			player.global_position = Vector3(slip.global_position.x, slip.global_position.y + player.body_half_height, 0.0)
		if i == 45:
			check(slip.position.y < rest_y - 0.2 and slip.sag > 0.2, "it sags under his weight (%.2f m after 0.75 s)" % slip.sag)
	check(torn[0] > 2.9 and torn[0] < 3.2, "it tears about 3 s after he landed (%.2f s)" % torn[0])
	check(slip.phase == SlipScript.Phase.FALLING or slip.phase == SlipScript.Phase.GONE, "and falls")
	check_eq(slip.collision_layer, 0, "a torn slip is no platform")
	_run(slip, 2.0)
	check_eq(slip.phase, SlipScript.Phase.GONE, "then it is gone")


func test_a_slip_springs_back_when_he_steps_off_and_unused_slips_drop_after_eight_seconds() -> void:
	var printer: PrinterScript = _printer(14, null)
	var slip: SlipScript = printer.print_slip()
	slip.step(0.6)
	var player: Dummy = _dummy(slip.global_position.x, slip.global_position.y)
	slip.target_player = player
	_run(slip, 1.0)
	check(slip.sag > 0.2, "sagging")
	player.global_position = Vector3(500.0, 0.0, 0.0)
	_run(slip, 2.0)
	check_eq(slip.sag, 0.0, "it springs back up when he is off it")
	var fresh: SlipScript = printer.print_slip()
	var torn: Array[float] = [-1.0]
	var clock: Array[float] = [0.0]
	fresh.torn.connect(func() -> void: torn[0] = clock[0])
	for i: int in 600:
		fresh.step(DT)
		clock[0] += DT
	check(torn[0] > 0.0 and absf(torn[0] - 8.0) < 0.2, "unused, it drops after 8 s (%.2f s)" % torn[0])


func test_a_slip_with_a_ddeok_line_shows_a_token_only_while_the_line_is_unpaid() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	var gs: GameStateScript = _add(GameStateScript.new()) as GameStateScript
	var saves: SaveSystemScript = _add(SaveSystemScript.new()) as SaveSystemScript
	saves.save_path = TEMP_DIR + "/slot.json"
	var player: Dummy = _dummy(_printer_x() - 6.0, 0.0)
	player.grounded = false
	var printer: PrinterScript = _printer(15, player, gs)
	printer.save_system = saves
	printer.picker.forced_category = "C"
	var paid: Array[String] = []
	printer.reward_paid.connect(func(id: String, _amount: int) -> void: paid.append(id))
	var by_line: Dictionary = {}
	for i: int in 80:
		printer.reset()
		var slip: SlipScript = printer.print_slip()
		by_line[slip.line_id] = slip
		if by_line.size() == 10:
			break
	check_eq(by_line.size(), 10, "all ten C lines came up")
	for id: String in by_line:
		var slip: SlipScript = by_line[id]
		var has_reward: bool = ["C02", "C04", "C06", "C08", "C10"].has(id)
		check_eq(slip.token_active, has_reward, "%s: a token only on the DDEOK lines" % id)
		check(slip.text.begins_with("주문번호 #"), "%s: the header comes first" % id)
	var c2: SlipScript = by_line["C02"]
	player.global_position = Vector3(c2.global_position.x, c2.global_position.y + 0.9, 0.0)
	c2.step(DT)
	check(not c2.token_active, "touched: the token is taken")
	check_eq(gs.ddeok, 1, "one DDEOK")
	check_eq(paid, ["C02"] as Array[String], "the printer said so")
	check(gs.is_reward_paid("C02"), "and the line is marked paid")
	check(FileAccess.file_exists(saves.save_path), "the game was saved")
	var reloaded: GameStateScript = _add(GameStateScript.new()) as GameStateScript
	check(saves.load_game(reloaded) and reloaded.ddeok == 1 and reloaded.is_reward_paid("C02"), "the payment is in the save")
	printer.reset()
	var shown_again: bool = false
	for i: int in 60:
		var slip: SlipScript = printer.print_slip()
		if slip.line_id == "C02":
			shown_again = true
			check(not slip.token_active, "C02 shows no token any more")
			slip.take_token()
			check_eq(gs.ddeok, 1, "and pays nothing")
		printer.reset()
	check(shown_again, "C02 did come up again")
	var plain: SlipScript = printer.print_slip()
	var tries: int = 0
	while plain.token_amount > 0 and tries < 50:
		printer.reset()
		plain = printer.print_slip()
		tries += 1
	plain.take_token()
	check_eq(gs.ddeok, 1, "a slip without DDEOK pays nothing")
	DirAccess.remove_absolute(saves.save_path)
	DirAccess.remove_absolute(TEMP_DIR)


func test_the_card_shows_the_slip_text_for_three_seconds_and_can_be_switched_off() -> void:
	var printer: PrinterScript = _printer(16, null) # nobody near: only the one slip I print by hand
	check(printer.card != null, "the card exists by default")
	var slip: SlipScript = printer.print_slip()
	check_eq(printer.card.shown_text(), slip.text, "the card says what the slip says")
	printer.step(2.9)
	check(printer.card.is_showing(), "still up at 2.9 s")
	printer.step(0.2)
	check(not printer.card.is_showing(), "gone after 3 s")
	var def: Resource = _def().printer.duplicate()
	def.show_slip_card = false
	var quiet: PrinterScript = PrinterScript.new()
	_add(quiet)
	quiet.setup(def, _m(), 3, -5.0)
	check(quiet.card == null, "the data switch turns the card off")


func test_a_bad_pool_file_leaves_a_silent_printer_not_a_crash() -> void:
	var def: Resource = _def().printer.duplicate()
	def.pool_path = "res://data/messages/does_not_exist.json"
	var printer: PrinterScript = PrinterScript.new()
	printer.report_errors = false # the error is expected here
	_add(printer)
	printer.setup(def, _m(), 1, -5.0)
	check(printer.pool == null, "no pool")
	check(not printer.pool_errors.is_empty() and String(printer.pool_errors[0]).contains("does_not_exist.json"), "it knows what went wrong: %s" % str(printer.pool_errors))
	check(printer.print_slip() == null, "it prints nothing")
	printer.step(5.0)
	check_eq(printer.print_count, 0, "and keeps quiet")


# --- Scenery: the mozzarella bag and the pan ------------------------------------------------------------------

func _bag(seed_value: int) -> MozzarellaScript:
	var bag: MozzarellaScript = MozzarellaScript.new()
	_add(bag)
	bag.setup(_def().mozzarella, _m(), seed_value, -5.0)
	return bag


func test_a_head_forms_every_eight_to_twelve_seconds_and_never_the_same_twice_in_a_row() -> void:
	var bag: MozzarellaScript = _bag(21)
	var starts: Array[float] = []
	var clock: float = 0.0
	var seen: int = 0
	var shown_frames: int = 0
	var frames: int = 0
	for i: int in roundi(600.0 / DT):
		bag.step(DT)
		clock += DT
		frames += 1
		if bag.is_head_shown():
			shown_frames += 1
		if bag.history.size() != seen:
			seen = bag.history.size()
			starts.append(clock)
	check(starts.size() >= 40, "about 50 heads in 10 minutes (%d)" % starts.size())
	check(starts[0] >= 8.0 - 0.05 and starts[0] <= 12.0 + 0.05, "the first one comes at 8-12 s (%.2f s)" % starts[0])
	for i: int in range(1, starts.size()):
		var gap: float = starts[i] - starts[i - 1]
		check(gap >= 8.0 - 0.05 and gap <= 12.0 + 0.05, "head %d came %.2f s after the one before" % [i, gap])
		check(bag.history[i] != bag.history[i - 1], "head %d is not the head before (%s)" % [i, bag.history[i]])
	var distinct: Dictionary = {}
	for id: String in bag.history:
		distinct[id] = true
	check(distinct.size() >= 8, "at least eight different heads showed up (%d)" % distinct.size())
	var share: float = float(shown_frames) / float(frames)
	check(share > 0.2 and share < 0.4, "a head is out about 3 of every 10 s (%.2f)" % share)


func test_the_head_holds_two_seconds_and_sinks_back_into_the_cheese() -> void:
	var bag: MozzarellaScript = _bag(22)
	_run(bag, bag.next_in_s + 0.05)
	check_eq(bag.phase, MozzarellaScript.Phase.FORM, "forming")
	check(bag.is_head_shown(), "a head is there")
	_run(bag, _def().mozzarella.form_s + 0.05)
	check_eq(bag.phase, MozzarellaScript.Phase.HOLD, "holding")
	check(absf(bag.head.scale.x - _def().mozzarella.head_width_cm * _m()) < 0.01, "at full size")
	_run(bag, _def().mozzarella.hold_s + 0.05)
	check_eq(bag.phase, MozzarellaScript.Phase.SINK, "sinking")
	_run(bag, _def().mozzarella.sink_s + 0.1)
	check_eq(bag.phase, MozzarellaScript.Phase.WAIT, "back in the cheese")
	check(not bag.is_head_shown(), "no head left")


func test_the_heads_are_gray_box_shapes_with_no_text() -> void:
	var ids: PackedStringArray = _def().mozzarella.variants
	check(ids.size() >= 8, "at least eight variants in data (%d)" % ids.size())
	var sigs: Dictionary = {}
	for id: String in ids:
		check(HeadsScript.IDS.has(id), "%s has a builder" % id)
		var head: Node3D = HeadsScript.build(id, Color(0.97, 0.93, 0.78))
		_add(head)
		check(head.find_children("*", "MeshInstance3D", true, false).size() >= 3, "%s is made of several parts" % id)
		var text_nodes: int = 0
		var signature: String = ""
		for child: Node in head.get_children():
			if child is Label3D:
				text_nodes += 1
			var mesh: MeshInstance3D = child as MeshInstance3D
			if mesh != null:
				signature += "%s:%s;" % [mesh.name, str(mesh.position.snapped(Vector3.ONE * 0.01))]
		check_eq(text_nodes, 0, "%s has no text" % id)
		check(not sigs.has(signature), "%s looks different from the others" % id)
		sigs[signature] = true


func test_the_pan_bubbles_and_the_bag_is_seeded_per_life() -> void:
	var pan: RabokkiScript = RabokkiScript.new()
	_add(pan)
	pan.setup(_def().rabokki, _m(), -6.0)
	check_eq(pan.bubbles.size(), _def().rabokki.bubbles, "the bubbles are there")
	pan.step(0.35)
	var sizes: Array[float] = []
	for b: MeshInstance3D in pan.bubbles:
		sizes.append(b.scale.x)
	pan.step(0.35)
	var changed: bool = false
	for i: int in pan.bubbles.size():
		changed = changed or not is_equal_approx(pan.bubbles[i].scale.x, sizes[i])
	check(changed, "they swell and pop")
	check(absf(pan.position.x - _def().rabokki.x_cm * _m()) < 0.01 and pan.position.z < -3.5, "it stands behind the lane")
	var a: MozzarellaScript = _bag(1)
	var b: MozzarellaScript = _bag(1)
	_run(a, 100.0)
	_run(b, 100.0)
	check_eq(a.history, b.history, "the same seed, the same heads")
	var c: MozzarellaScript = _bag(2)
	_run(c, 100.0)
	check(c.history != a.history, "another seed, other heads")


# --- Every piece the section builds answers set_enabled ---------------------------------------------------------

func test_every_k3_c3_node_answers_set_enabled_and_stops_its_clock_while_off() -> void:
	var rail: RailScript = RailScript.new()
	_add(rail)
	rail.setup(_def().rail, _m())
	var printer: PrinterScript = _printer(31, null)
	var slip: SlipScript = printer.print_slip()
	var bag: MozzarellaScript = _bag(31)
	var pan: RabokkiScript = RabokkiScript.new()
	_add(pan)
	pan.setup(_def().rabokki, _m(), -6.0)
	var nodes: Array[Node] = [rail, printer, slip, bag, pan]
	nodes.append_array(rail.utensils)
	check(slip != null, "the printer printed a slip to test")
	check(rail.utensils.size() >= 3, "the rail carries its utensils")
	for node: Node in nodes:
		check(node.has_method("set_enabled"), "%s has set_enabled" % node.name)
		node.call("set_enabled", false)
	for node: Node in nodes:
		if node != rail:
			check(not node.is_physics_processing(), "%s does not tick while off" % node.name)
	var timer_before: float = printer.timer_s
	printer.set_enabled(false)
	var late: SlipScript = printer.print_slip()
	if late != null:
		check(not late.is_physics_processing(), "a slip printed while off stays still")
	check_eq(printer.timer_s, timer_before, "the print timer is untouched while off")
	for node: Node in nodes:
		node.call("set_enabled", true)
	for node: Node in nodes:
		if node != rail:
			check(node.is_physics_processing(), "%s ticks again once on" % node.name)
	if late != null:
		check(late.is_physics_processing(), "the late slip ticks again too")
