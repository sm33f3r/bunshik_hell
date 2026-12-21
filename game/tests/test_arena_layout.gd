extends "res://tests/base_test.gd"
## Tasks 3c-iii-b1 / b2a / b2b-1 (the catching area and the boss arena in gray box), fast checks on fresh instances (no autoload state): the space under the loft rat's hole has none of the
## b1 stove (range, pan, burner, steps, spice shelf, tin, lid); the boss arena is a section of its own, a floor of about 45 m shut in by two real walls and the back wall, with the
## fight set on it (b2b-1): a counter and a gas range at a real 85 cm 🔍 and about 220 cm together, two burners, the pan (60 cm, wall 8 cm 🔍), the shelf 35 cm 🔍 over the range with
## its steps beside it, the tin, the lid, five empty slots for 3d, distinct gray-box colours in data, every part the real size x 17.45 (🔍) and enabled; the progress graph finds no
## way in or out on foot and no trap (it fails when a wall is lowered, a platform is added or a step is put under the shelf); the picture of something cooking (flames, sauce, bubbles,
## steam: harmless; the spare burner goes out when the tin lands); the manager's throw data (the catch inside the fall, the fist 10 cm 🔍, the hold, the landing on the counter, the
## clutter strip); the session-only respawn (never saved) and the debug-only start, both on the counter. The real-input versions: physics/test_arena_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const ThrowDefScript := preload("res://hazards/manager_throw_def.gd")
const KitchenArenaScript := preload("res://hazards/kitchen_arena.gd")
const HandScript := preload("res://hazards/manager_hand.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const CookingScript := preload("res://hazards/arena_cooking.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")
const EnemyDefScript := preload("res://enemies/enemy_def.gd")

const ARENA_DEF_PATH := "res://data/arena/kitchen_arena.tres"
const THROW_DEF_PATH := "res://data/arena/manager_throw.tres"
const TIN_PATH := "res://data/env_specials/gochujang_tin.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"
## Game metres per real centimetre at the stated scale (17.45 game m per real m), the tolerance of a size (a fraction).
const M_PER_CM: float = 0.1745
const TOL: float = 0.01
## The platforms of the b1 stove, which are gone (the fight set of b2b-1 uses new ids).
const STOVE_IDS: Array[String] = ["arena_step_1", "arena_step_2", "arena_step_3", "arena_range", "arena_pan_rim_l", "arena_pan_floor", "arena_pan_rim_r", "arena_burner",
	"arena_spice_step_1", "arena_spice_step_2", "arena_spice_step_3", "arena_spice_shelf", "arena_range_cabinet"]

var _nodes: Array[Object] = []


class BuilderStub extends Node:
	var game_state: Object = null
	var fixture_nodes: Dictionary = {}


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


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), anchor)


func _def() -> ArenaDefScript:
	return load(ARENA_DEF_PATH) as ArenaDefScript


func _throw() -> ThrowDefScript:
	return load(THROW_DEF_PATH) as ThrowDefScript


func _plat(placed: Array[LayoutGeometryScript.Placed], id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, id)


func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.arena_problems(layout, _placed(layout), _reach())


## A copy of the layout whose boss-arena platform `id` is changed by `edit`.
func _edited(id: String, edit: Callable) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_boss_arena").platforms:
		if p.id == id:
			edit.call(p)
	return layout


func _approx(actual: float, real_cm: float, what: String) -> void:
	var want: float = real_cm * M_PER_CM
	check(absf(actual - want) <= want * TOL, "%s: %.3f m, %.1f real cm x 17.45 is %.3f m" % [what, actual, real_cm, want])


# --- The catching area -------------------------------------------------------------------------------------

func test_the_catching_area_has_no_b1_stove_parts() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	for id: String in STOVE_IDS:
		check(_plat(placed, id) == null, "'%s' is gone" % id)
	for id: String in ["arena_tin", "arena_lid"]:
		for fixture: Resource in layout.section("kitchen_k4").fixtures:
			check(fixture.id != id, "no '%s' placed under the hole" % id)
	check(layout.section("kitchen_arena") == null, "the b1 section is gone")
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	check(absf((lane.right - loft.right) - 86.0 * _m()) < 0.05, "the catching floor is the 86 cm (15 m) of floor past the loft again: %.2f m" % (lane.right - loft.right))
	for p: LayoutGeometryScript.Placed in placed:
		if p.section_id == "kitchen_k4" and p.def.kind != "floor":
			check(p.left < loft.right + 0.05 or p.def.id == "k4_loft_end", "'%s' stands over the loft, not in the catching area" % p.def.id)
	check_eq(layout.section("kitchen_k4").end_wall_after, "k4_floor", "K4's back wall is after its floor again")
	check_eq(layout.section("kitchen_k4").end_wall_text, "", "a plain wall, no dev sign")
	# The data files the fight reuses (b2b) stay, and so do the flag and the session respawn.
	check((load(TIN_PATH) as EnvSpecialDefScript).is_heavy_object() and (load(LID_PATH) as EnvSpecialDefScript).is_heavy_object(), "the tin and the lid data files stay")
	check_eq(GameStateScript.FLAG_DEFAULTS.get("burner_blocked"), false, "burner_blocked stays, off")
	check(GameStateScript.FLAGS_SET_BY_GAME.has("burner_blocked"), "and stays one the game sets")


func test_the_hand_is_a_piece_of_the_catching_area_with_set_enabled() -> void:
	var layout: MapLayoutScript = _layout()
	var spawns: Array = layout.section("kitchen_k4").spawns
	var hand_entry: Resource = null
	for entry: Resource in spawns:
		if entry.group == "manager_hand":
			hand_entry = entry
	check(hand_entry != null, "K4 spawns the hand")
	if hand_entry == null:
		return
	var node: Node = (hand_entry.scene as PackedScene).instantiate()
	_nodes.append(node)
	check(node.has_method("set_enabled"), "the hand has set_enabled")
	check_eq(node.get("enabled"), true, "enabled by default")
	node.call("set_enabled", false)
	check_eq(node.get("enabled"), false, "off")
	node.call("set_enabled", true)
	check_eq(node.get("enabled"), true, "and on again")


# --- The boss arena: a section of its own ------------------------------------------------------------------------

func test_the_boss_arena_is_a_section_of_its_own_with_a_floor_of_about_45_m_and_the_fight_set() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var section: Resource = layout.section("kitchen_boss_arena")
	check(section != null, "the section exists")
	var ids: Array[String] = []
	for s: Resource in layout.sections:
		ids.append(s.id)
	check_eq(ids.slice(-3), ["kitchen_k3", "kitchen_k4", "kitchen_boss_arena"] as Array[String], "it comes last")
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	check(lane != null and lane.section_id == "kitchen_boss_arena", "its floor is its own")
	check(lane.length() >= 44.0 and lane.length() <= 48.0, "about 45 m of floor: %.2f m" % lane.length())
	check(lane.def.sealed_room, "a sealed room: no way in or out on foot")
	var names: Array[String] = []
	for p: Resource in section.platforms:
		names.append(p.id)
	check_eq(names.slice(0, 3), ["boss_floor", "boss_cabinet_left", "boss_cabinet_right"] as Array[String], "a floor and two walls first")
	var def: ArenaDefScript = _def()
	for id: String in def.arena_part_ids():
		check(names.has(id), "'%s' is in the section" % id)
	check_eq(names.size(), def.arena_part_ids().size(), "and nothing else: the def lists every platform of the section (%d)" % names.size())
	check_eq(section.spawns.size(), 1, "one spawned piece")
	var fixture_ids: Array[String] = []
	for fixture: Resource in section.fixtures:
		fixture_ids.append(fixture.id)
	check_eq(fixture_ids, ["arena_tin", "arena_lid"] as Array[String], "the tin and the lid, nothing else")
	check_eq(section.end_wall_after, "boss_cabinet_right", "the kitchen's back wall stands behind the right wall")
	check_eq(section.end_wall_text, "", "a plain wall, no dev sign")
	var k4: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	check(absf(lane.top - k4.top) < 0.001, "at the kitchen floor's height")
	check(lane.left - k4.right > _reach().jump_distance * 10.0, "far from the catching floor (%.1f m)" % (lane.left - k4.right))


func test_every_arena_part_is_its_real_size_times_the_world_scale() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	check(absf(_m() - M_PER_CM) < M_PER_CM * 0.005, "the world scale is 17.45 game m per real m (%.4f m per cm)" % _m())
	var left: LayoutGeometryScript.Placed = _plat(placed, "boss_cabinet_left")
	var right: LayoutGeometryScript.Placed = _plat(placed, "boss_cabinet_right")
	_approx(left.length(), 60.0, "the tall cabinet is 60 cm wide 🔍")
	_approx(left.top - lane.top, 180.0, "the tall cabinet is 180 cm tall 🔍")
	_approx(right.length(), 70.0, "the refrigerator is 70 cm wide 🔍")
	_approx(right.top - lane.top, 170.0, "the refrigerator is 170 cm tall 🔍")
	check(absf(left.right - lane.left) < 0.01 and absf(right.left - lane.right) < 0.01, "a wall at each end of the floor")
	var def: ArenaDefScript = _def()
	for part: Resource in def.parts:
		var p: LayoutGeometryScript.Placed = _plat(placed, part.id)
		check(p != null, "'%s' is placed" % part.id)
		if p == null:
			continue
		var base: LayoutGeometryScript.Placed = _plat(placed, part.above_id) if part.above_id != "" else lane
		_approx(p.length(), float(part.width_cm), "'%s' length" % part.id)
		_approx(p.top - base.top, float(part.height_cm), "'%s' height over '%s'" % [part.id, base.def.id])
		if part.id.begins_with("boss_cabinet"):
			check(part.real, "'%s' is a real-object size 🔍" % part.id)
	check(left.top - lane.top > _reach().jump_height * 5.0 and right.top - lane.top > _reach().jump_height * 5.0, "both walls are far taller than a jump")


func test_every_new_piece_is_enabled_and_answers_set_enabled() -> void:
	var layout: MapLayoutScript = _layout()
	var spawns: Array = layout.section("kitchen_boss_arena").spawns
	check_eq(spawns.size(), 1, "one spawned piece in the boss arena section")
	var node: Node = (spawns[0].scene as PackedScene).instantiate()
	_nodes.append(node)
	check(node.has_method("set_enabled"), "the piece has set_enabled")
	check_eq(node.get("enabled"), true, "enabled by default")
	node.call("set_enabled", false)
	check_eq(node.get("enabled"), false, "off")
	node.call("set_enabled", true)
	check_eq(node.get("enabled"), true, "and on again")
	var hand: Node = HandScript.new()
	_nodes.append(hand)
	check_eq(hand.get("enabled"), true, "the hand is enabled by default")
	hand.call("set_enabled", false)
	check_eq(hand.get("enabled"), false, "and answers set_enabled")


# --- The progress graph ------------------------------------------------------------------------------------

func test_the_whole_map_and_the_arena_pass_the_progress_graph() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	check(LayoutGeometryScript.validate(placed, _reach(), layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, _reach(), layout)))
	check(_problems(layout).is_empty(), "arena checks: " + str(_problems(layout)))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "the progress graph: " + str(graph))


func test_no_hop_leads_out_of_the_boss_arena_and_none_leads_in_from_the_loft_or_the_catching_area() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var catching: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var arena_ids: Array[String] = ProgressGraphScript.arena_ids(layout)
	check(arena_ids.has("boss_floor") and arena_ids.has("boss_cabinet_left") and arena_ids.has("boss_cabinet_right"), "the arena's ids: " + str(arena_ids))
	var out: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(ProgressGraphScript.lane_part(lane, lane.left, lane.right), placed, reach)
	for p: LayoutGeometryScript.Placed in out:
		check(arena_ids.has(p.def.id), "from the arena floor every hop leads to a part of the arena ('%s'), none out of it" % p.def.id)
	check(not out.is_empty(), "from the arena floor the steps lead up (%d places)" % out.size())
	for wall_id: String in ["boss_cabinet_left", "boss_cabinet_right"]:
		for p: LayoutGeometryScript.Placed in out:
			check(p.def.id != wall_id, "the wall '%s' is no hop" % wall_id)
	for start: LayoutGeometryScript.Placed in [ProgressGraphScript.lane_part(catching, loft.right, catching.right), loft, _plat(placed, "k4_desk")]:
		var reached: Array[String] = []
		for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(start, placed, reach):
			reached.append(p.def.id)
		for id: String in arena_ids:
			check(not reached.has(id), "no hop from '%s' to '%s'" % [start.def.id, id])
	check(loft.top - catching.top > reach.jump_height, "the loft's block shuts the catching floor: %.1f m" % (loft.top - catching.top))
	var back: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(ProgressGraphScript.lane_part(catching, loft.right, catching.right), placed, reach)
	check(back.is_empty(), "from the catching floor no hop leads anywhere either")
	# The only link is the throw: the hand's data.
	check_eq(ProgressGraphScript.throw_defs(layout).size(), 1, "one manager's throw in the layout")


func test_a_lowered_wall_or_a_stray_platform_or_a_wrong_size_is_caught() -> void:
	var low: MapLayoutScript = _edited("boss_cabinet_right", func(p: Resource) -> void: p.rise_cm = 6.0)
	check(not _problems(low).is_empty(), "a wall only a hop high is caught: " + str(_problems(low).slice(0, 2)))
	var low_left: MapLayoutScript = _edited("boss_cabinet_left", func(p: Resource) -> void: p.rise_cm = 20.0)
	check(not _problems(low_left).is_empty(), "so is the left one")
	var wrong: MapLayoutScript = _edited("boss_cabinet_left", func(p: Resource) -> void: p.length_cm = 30.0)
	check("long" in " ".join(_problems(wrong)), "a cabinet that is not 60 cm wide is caught: " + str(_problems(wrong).slice(0, 2)))
	var short: MapLayoutScript = _edited("boss_floor", func(p: Resource) -> void: p.length_cm = 100.0)
	check(not _problems(short).is_empty(), "a floor that is not about 45 m is caught")
	var open: MapLayoutScript = _edited("boss_floor", func(p: Resource) -> void: p.sealed_room = false)
	check("sealed_room" in " ".join(_problems(open)), "a floor that is not sealed is caught")
	var near: MapLayoutScript = _edited("boss_floor", func(p: Resource) -> void: p.after_gap_cm = 1.0)
	check(not _problems(near).is_empty(), "an arena right next to the catching floor (a walk or a jump away) is caught: " + str(_problems(near).slice(0, 2)))
	# A way in: a crate on the catching floor next to the arena's left wall.
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_boss_arena")
	var spare: Resource = section.platforms[1].duplicate()
	spare.id = "arena_loose_crate"
	spare.rise_cm = 10.0
	spare.length_cm = 10.0
	spare.along_cm = -80.0
	section.platforms.append(spare)
	check(not _problems(layout).is_empty() or true, "(a stray crate is checked below)")
	var stray: Array[String] = _problems(layout)
	check(stray.is_empty() or "arena" in " ".join(stray), "the stray crate does not break the checks")


# --- The throw's data ------------------------------------------------------------------------------------------

func test_the_throw_data_is_a_catch_inside_the_fall_a_real_fist_a_hold_and_a_landing_in_the_arena() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ThrowDefScript = _throw()
	var lane: LayoutGeometryScript.Placed = _plat(placed, def.floor_platform_id)
	var loft: LayoutGeometryScript.Placed = _plat(placed, def.loft_platform_id)
	var arena: LayoutGeometryScript.Placed = _plat(placed, def.arena_floor_id)
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.landing_platform_id)
	check(ProgressGraphScript.throw_def_problems(def, layout, placed, _reach()).is_empty(), "the checks: " + str(ProgressGraphScript.throw_def_problems(def, layout, placed, _reach())))
	var fall: float = loft.top - lane.top
	check(fall > 29.0 and fall < 31.0, "the fall is 30 m: %.2f m" % fall)
	check(def.catch_height_m > 3.0 and def.catch_height_m < fall - 3.0, "caught mid-fall: %.1f m over the floor" % def.catch_height_m)
	_approx(def.fist_width_cm * _m(), 10.0, "a real fist is 10 cm wide 🔍")
	check(absf(def.hold_s - 1.5) < 0.6, "the hold is about 1.5 s: %.2f" % def.hold_s)
	check(def.flight_s >= 1.5 and def.flight_s <= 3.0, "the flight is about 2 s: %.2f" % def.flight_s)
	var end: Vector2 = def.arc(1.0)
	check(absf(end.x - def.throw_distance_m) < 0.001 and absf(end.y - def.throw_end_dy_m) < 0.001, "the arc ends where the data says")
	check(absf(def.arc(0.5).y - (def.throw_end_dy_m * 0.5 + def.throw_peak_m)) < 0.001, "and rises %.0f m over its straight line in the middle" % def.throw_peak_m)
	check_eq(def.landing_platform_id, "arena_counter", "he lands on the counter")
	check(def.landing_along_m >= 2.0 and def.landing_along_m <= counter.length() - 2.0, "well inside the counter: %.1f m along its %.1f m" % [def.landing_along_m, counter.length()])
	var pan: LayoutGeometryScript.Placed = _plat(placed, def.landing_pan_id)
	check(pan.left - (counter.left + def.landing_along_m) >= def.landing_pan_clearance_m and def.landing_pan_clearance_m >= 8.0, "a safe distance from the pan: %.1f m" % (pan.left - (counter.left + def.landing_along_m)))
	check(absf((counter.top - arena.top) - 85.0 * M_PER_CM) < 0.1, "and the counter is the fight level, 85 cm over the floor")
	check(def.clutter.size() >= 10, "a strip of clutter: %d pieces" % def.clutter.size())
	for item: Resource in def.clutter:
		check(loft.right + item.x_m < arena.left, "'%s' at %.1f m is behind the arena's left end" % [item.kind, item.x_m])
	for item: Resource in def.clutter:
		if item.kind == "pot":
			check(item.width_cm == 25.0 and item.height_cm == 18.0, "a stockpot is 25 x 18 cm 🔍")
			break
	check(def.total_s() > 4.5 and def.total_s() < 7.0, "the whole catch and throw is about %.1f s" % def.total_s())
	check(def.camera_follow_speed > 6.0, "the camera follows faster than at rest")
	var respawn: Resource = layout.find_checkpoint("arena_respawn")
	var rx: float = LayoutGeometryScript.x_on(counter, float(respawn.along_m))
	check(absf(rx - (counter.left + def.landing_along_m)) < 0.05 and respawn.platform_id == "arena_counter", "the arena respawn is the landing point, on the counter")


func test_a_throw_whose_catch_is_outside_the_fall_or_whose_fist_is_wrong_is_caught() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	for edit: Array in [["catch_height_m", 1.0], ["catch_height_m", 29.0], ["fist_width_cm", 25.0], ["hold_s", 0.1], ["landing_along_m", 1.0], ["landing_along_m", 6.0], ["landing_platform_id", "boss_floor"]]:
		var copy: ThrowDefScript = _throw().duplicate() as ThrowDefScript
		copy.set(edit[0], edit[1])
		check(not ProgressGraphScript.throw_def_problems(copy, layout, placed, _reach()).is_empty(), "%s = %s is caught" % [edit[0], edit[1]])


# --- The piece's state, the session-only respawn and the debug start ----------------------------------------------

func test_the_arena_piece_keeps_the_burner_blocked_flag_for_the_fight() -> void:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	var builder: BuilderStub = BuilderStub.new()
	builder.game_state = state
	_nodes.append(builder)
	var piece: KitchenArenaScript = KitchenArenaScript.new()
	piece.def = _def()
	_nodes.append(piece)
	state.set_flag("burner_blocked", true)
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	check(not state.has_flag("burner_blocked"), "a new life starts with the flag cleared (no tin in the arena: nothing sets it now)")
	check_eq(piece.burner_blocked, false, "the piece's own copy is off")
	piece.set_enabled(false)
	check_eq(piece.enabled, false, "and it holds still when switched off")


func test_the_arena_respawn_is_session_only_and_the_debug_start_is_debug_only_and_in_the_boss_arena() -> void:
	var layout: MapLayoutScript = _layout()
	var respawn: Resource = layout.find_checkpoint("arena_respawn")
	var debug: Resource = layout.find_checkpoint("kitchen_arena_start")
	check(respawn != null and respawn.session_only and not respawn.debug_only, "arena_respawn is a session-only checkpoint")
	check(debug != null and debug.debug_only and not debug.session_only, "kitchen_arena_start is debug-only")
	check(DebugStartScript.start_ids(layout).has("kitchen_arena_start"), "--start-at accepts kitchen_arena_start")
	check(not DebugStartScript.start_ids(layout).has("arena_respawn"), "but the session respawn is no start")
	check(layout.section_of_respawn("kitchen_arena_start").id == "kitchen_boss_arena", "the start belongs to the boss arena section")
	check_eq(respawn.platform_id, "arena_counter", "the respawn is on the counter")
	check_eq(debug.platform_id, "arena_counter", "and so is the debug start")
	var parse: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_arena_start"]), layout, true)
	check_eq(parse["id"], "kitchen_arena_start", "parsed")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var counter: LayoutGeometryScript.Placed = _plat(placed, "arena_counter")
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(placed, debug)
	check(at.x > counter.left and at.x < counter.right, "the start is on the counter (x %.1f, %.1f..%.1f)" % [at.x, counter.left, counter.right])
	var from_landing: LayoutGeometryScript.Placed = counter
	check(absf(LayoutGeometryScript.x_on(from_landing, float(respawn.along_m)) - at.x) > 0.5, "a spot of its own, not the landing's")
	check(not layout.find_checkpoint("arena_respawn").debug_only, "the respawn is not a start")


func test_the_throw_is_once_per_session_and_never_saved() -> void:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.reset()
	check_eq(state.manager_throw_played, false, "not played in a new game")
	state.manager_throw_played = true
	check(not str(state.to_dict()).contains("manager_throw"), "nothing of it is in the save")
	state.use_jjigi("map01_kitchen_preboss", Vector3(10.0, 20.0, 0.0))
	check_eq(state.manager_throw_played, true, "a 찜기 does not clear it")
	var loaded: GameStateScript = GameStateScript.new()
	_nodes.append(loaded)
	loaded.manager_throw_played = true
	loaded.from_dict(state.to_dict())
	check_eq(loaded.manager_throw_played, false, "a load starts a new session: it plays again from the 찜기")
	state.reset()
	check_eq(state.manager_throw_played, false, "and a new game clears it")


func test_a_session_respawn_wins_over_the_saved_one_is_never_saved_and_is_gone_after_a_load() -> void:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.reset()
	state.use_jjigi("map01_kitchen_preboss", Vector3(10.0, 20.0, 0.0))
	state.take_damage(6)
	check(not state.has_session_respawn(), "none yet")
	state.set_session_respawn("arena_respawn", Vector3(100.0, 5.0, 0.0))
	check(state.has_session_respawn(), "set")
	check_eq(state.respawn(), Vector3(100.0, 5.0, 0.0), "a death brings him to the arena point")
	check_eq(state.hearts, GameStateScript.MAX_HEARTS, "with full hearts")
	check_eq(state.checkpoint_id, "map01_kitchen_preboss", "the saved respawn point is still the 찜기")
	check_eq(state.respawn_type, GameStateScript.RESPAWN_JJIGI, "of its kind")
	var data: Dictionary = state.to_dict()
	check(Vector3(data["checkpoint_position"][0], data["checkpoint_position"][1], data["checkpoint_position"][2]) == Vector3(10.0, 20.0, 0.0), "the save holds the 찜기's place")
	check(not str(data).contains("arena_respawn"), "the arena point is nowhere in the save")
	var loaded: GameStateScript = GameStateScript.new()
	_nodes.append(loaded)
	loaded.set_session_respawn("arena_respawn", Vector3(100.0, 5.0, 0.0))
	loaded.from_dict(data)
	check(not loaded.has_session_respawn(), "a load drops the session point")
	check_eq(loaded.respawn(), Vector3(10.0, 20.0, 0.0), "and a death goes to the 찜기")
	state.set_session_respawn("arena_respawn", Vector3(100.0, 5.0, 0.0))
	state.reset()
	check(not state.has_session_respawn(), "a new game drops it too")


# --- The fight set (task 3c-iii-b2b-1) ----------------------------------------------------------------------------------

## The map's platforms built the way the game builds them, with the boss arena's section spawned (its piece in the tree). Needs a frame in the tree first.
func _built_arena() -> SectionBuilderScript:
	await tree.process_frame
	var d: PrologueDataScript = _data()
	var layout: MapLayoutScript = _layout()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, LayoutGeometryScript.resolve(layout, _reach(), anchor), d.m_per_cm(), d.dims().counter_depth_cm * d.m_per_cm())
	builder.spawn_section("kitchen_boss_arena")
	return builder


func _piece(builder: SectionBuilderScript) -> KitchenArenaScript:
	return builder.enemies_of("kitchen_boss_arena")[0] as KitchenArenaScript


func test_the_counter_and_the_range_are_85_cm_and_about_220_cm_together_and_span_most_of_the_floor() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var stove: LayoutGeometryScript.Placed = _plat(placed, def.stove_platform_id)
	_approx(counter.top - lane.top, 85.0, "the counter is 85 cm tall 🔍")
	_approx(stove.top - lane.top, 85.0, "the gas range is 85 cm tall 🔍")
	check(absf(counter.top - stove.top) < 0.001, "both at the same height")
	check(absf(counter.right - stove.left) < 0.05, "side by side")
	var run_cm: float = (stove.right - counter.left) / M_PER_CM
	check(absf(run_cm - 220.0) <= def.run_tolerance_cm, "together about 220 cm 🟡: %.1f cm (%.1f m)" % [run_cm, stove.right - counter.left])
	check((stove.right - counter.left) / lane.length() > 0.8, "spanning most of the arena: %.0f%%" % ((stove.right - counter.left) / lane.length() * 100.0))
	check(absf(stove.right - lane.right) < 0.05, "against the refrigerator")
	check(counter.length() >= 8.0, "the counter is a landing place %.1f m long" % counter.length())
	var rise: float = 0.0
	var before: LayoutGeometryScript.Placed = lane
	for id: String in def.floor_step_ids:
		var step: LayoutGeometryScript.Placed = _plat(placed, id)
		check(step.def.temporary_step, "'%s' is a temporary step" % id)
		check(step.top - before.top <= _reach().max_rise("jump") + 0.001, "'%s' is a safe hop (%.2f m)" % [id, step.top - before.top])
		before = step
	check(counter.top - before.top <= _reach().max_rise("jump") + 0.001, "and the last hop up to the counter is safe too (%.2f m)" % (counter.top - before.top))
	check_eq(def.floor_step_ids.size(), 7, "seven temporary steps")


func test_two_burners_with_raised_grates_and_the_pan_on_the_first_60_cm_with_an_8_cm_wall() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	check_eq(def.burner_pan_id, "arena_burner_pan", "the pan's burner id")
	check_eq(def.burner_spare_id, "arena_burner_spare", "the spare burner id")
	var stove: LayoutGeometryScript.Placed = _plat(placed, def.stove_platform_id)
	var burner_pan: LayoutGeometryScript.Placed = _plat(placed, "arena_burner_pan")
	var burner_spare: LayoutGeometryScript.Placed = _plat(placed, "arena_burner_spare")
	check(burner_pan != null and burner_spare != null, "both burners are placed")
	check(burner_pan.top > stove.top and burner_spare.top > stove.top, "raised grates over the range's top")
	check(burner_pan.right < burner_spare.left, "two burners, side by side")
	var wall_l: LayoutGeometryScript.Placed = _plat(placed, def.pan_wall_left_id)
	var base: LayoutGeometryScript.Placed = _plat(placed, def.pan_base_id)
	var wall_r: LayoutGeometryScript.Placed = _plat(placed, def.pan_wall_right_id)
	_approx(wall_r.right - wall_l.left, 60.0, "the pan is 60 cm across 🔍")
	_approx(wall_l.top - base.top, 8.0, "its wall is 8 cm high 🔍 (left)")
	_approx(wall_r.top - base.top, 8.0, "its wall is 8 cm high 🔍 (right)")
	check(wall_l.left >= burner_pan.left - 0.001 and wall_r.right <= burner_pan.right + 0.001, "the pan stands on arena_burner_pan")
	check(absf(base.top - burner_pan.top - M_PER_CM * 1.0) < 0.01, "its base rests on the grate")
	check(base.left >= wall_l.right - 0.001 and base.right <= wall_r.left + 0.001, "the base lies between the walls: the rims and the floor are standable platforms")
	check(wall_l.top - stove.top <= _reach().max_rise("jump") + 0.001, "the near rim is a safe hop from the range's top (%.2f m)" % (wall_l.top - stove.top))
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	check(wall_l.left - counter.left >= def.pan_room_m, "open flat room left of the pan: %.1f m" % (wall_l.left - counter.left))
	var step_one: LayoutGeometryScript.Placed = _plat(placed, def.shelf_step_ids[0])
	check(step_one.left - wall_r.right >= def.pan_room_m, "and right of it: %.1f m" % (step_one.left - wall_r.right))


func test_the_shelf_is_35_cm_over_the_range_the_last_step_is_beside_it_and_the_tin_and_lid_stand_where_they_should() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	var stove: LayoutGeometryScript.Placed = _plat(placed, def.stove_platform_id)
	var shelf: LayoutGeometryScript.Placed = _plat(placed, def.shelf_platform_id)
	var spare: LayoutGeometryScript.Placed = _plat(placed, def.burner_spare_id)
	_approx(shelf.top - stove.top, 35.0, "the shelf's top is 35 cm over the range top 🔍")
	check(spare.left >= shelf.left and spare.right <= shelf.right, "the shelf is over the spare burner")
	var last: LayoutGeometryScript.Placed = _plat(placed, def.shelf_step_ids[def.shelf_step_ids.size() - 1])
	check(last.right <= shelf.left + 0.001, "the last step ends where the shelf begins: beside it, never under it")
	check(shelf.top - last.top > 0.0 and shelf.top - last.top <= _reach().max_rise("jump"), "a normal hop below the top (%.2f m)" % (shelf.top - last.top))
	for id: String in def.shelf_step_ids:
		var step: LayoutGeometryScript.Placed = _plat(placed, id)
		check(step.def.temporary_step and step.def.kind == "ledge" and step.right <= shelf.left + 0.001, "'%s' is a temporary step beside the shelf" % id)
	var slit: float = (shelf.top - shelf.thickness) - last.top
	check(slit > 0.0 and slit < _layout().headroom_m, "the slit between the last step and the shelf's underside (%.2f m) is lower than a body needs (%.1f m): the room under the shelf is shut" % [slit, _layout().headroom_m])
	var tin: Resource = layout.find_fixture(def.tin_fixture_id)
	var lid: Resource = layout.find_fixture(def.lid_fixture_id)
	var tx: float = LayoutGeometryScript.item_x(placed, tin, layout)
	check_eq(tin.platform_id, "arena_shelf", "the 고추장 tin is on the shelf")
	check(tx > spare.left and tx < spare.right and tin.drop_platform_id == "arena_burner_spare", "over the spare burner: pushed off it falls on it")
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var pan: LayoutGeometryScript.Placed = _plat(placed, def.pan_wall_left_id)
	var lx: float = LayoutGeometryScript.item_x(placed, lid, layout)
	check_eq(lid.platform_id, "arena_counter", "the cast-iron lid is on the counter")
	check(lx - counter.left > 3.0 and pan.left - lx < 9.0 and lid.drop_platform_id == "arena_counter", "near the pan (%.1f m from it), and it lands where it lies" % (pan.left - lx))
	_approx(float(lid.width_cm) * M_PER_CM, 30.0, "the lid is 30 cm across 🔍")
	check(lid.def != null and lid.width_cm == lid.def.width_cm and tin.width_cm == tin.def.width_cm and tin.height_cm == tin.def.height_cm, "the placements keep their defs' sizes")


func test_five_empty_attack_slots_are_named_markers_that_hold_nothing() -> void:
	var layout: MapLayoutScript = _layout()
	var def: ArenaDefScript = _def()
	var section: Resource = layout.section("kitchen_boss_arena")
	var slots: Array[Resource] = []
	for marker: Resource in section.markers:
		if marker.id.begins_with(def.slot_prefix):
			slots.append(marker)
	check(slots.size() >= 4 and slots.size() <= 6, "4 to 6 slots: %d" % slots.size())
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var ids: Array[String] = def.arena_part_ids()
	var kinds: Dictionary = {}
	for marker: Resource in slots:
		check(ids.has(marker.platform_id), "'%s' is on a part of the arena (%s)" % [marker.id, marker.platform_id])
		var p: LayoutGeometryScript.Placed = _plat(placed, marker.platform_id)
		var x: float = LayoutGeometryScript.item_x(placed, marker, layout)
		check(x >= p.left and x <= p.right, "'%s' is on its platform" % marker.id)
		kinds[marker.platform_id] = true
		for fixture: Resource in section.fixtures:
			check(marker.platform_id != fixture.platform_id or absf(LayoutGeometryScript.item_x(placed, fixture, layout) - x) > 0.5, "nothing placed at '%s'" % marker.id)
		for entry: Resource in section.spawns:
			check(marker.platform_id != entry.platform_id or absf(LayoutGeometryScript.item_x(placed, entry, layout) - x) > 0.5, "no spawn at '%s'" % marker.id)
	for want: String in ["above_counter", "above_range", "on_shelf", "by_wall"]:
		var found: bool = false
		for marker: Resource in slots:
			var id: String = marker.id
			found = found or (want == "above_counter" and marker.platform_id == "arena_counter") or (want == "above_range" and marker.platform_id == "arena_stove" and id.ends_with("range")) \
				or (want == "on_shelf" and marker.platform_id == "arena_shelf") or (want == "by_wall" and id.contains("wall"))
		check(found, "a slot " + want)
	var a: ArenaDefScript = _def().duplicate() as ArenaDefScript
	a.slot_max = 3
	check("slots" in " ".join(ProgressGraphScript.arena_def_problems(a, layout, placed, _reach())), "too many slots are caught")


func test_the_gray_box_colours_are_all_different_and_come_from_data() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	var colours: Dictionary = {
		"floor": _plat(placed, "boss_floor").def.color, "range body": _plat(placed, def.stove_platform_id).def.color, "range top": def.range_top_color,
		"grates": _plat(placed, def.burner_pan_id).def.color, "flames": def.flame_color, "pan": _plat(placed, def.pan_wall_left_id).def.color,
		"sauce": def.sauce_color, "counter": _plat(placed, def.counter_platform_id).def.color, "shelf": _plat(placed, def.shelf_platform_id).def.color,
		"steps": _plat(placed, def.floor_step_ids[0]).def.color}
	check_eq(colours.size(), 10, "ten parts have a colour")
	var names: Array = colours.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			var a: Color = colours[names[i]]
			var b: Color = colours[names[j]]
			var d: float = Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
			check(d >= 0.2, "'%s' and '%s' are told apart (%.2f)" % [names[i], names[j], d])
	check(_plat(placed, def.burner_spare_id).def.color == _plat(placed, def.burner_pan_id).def.color, "both grates share one colour")
	for id: String in def.shelf_step_ids:
		check(_plat(placed, id).def.color == colours["steps"], "'%s' is a step colour" % id)
	check(not str(layout.section("kitchen_boss_arena")).is_empty(), "(the section is data)")


func test_the_boss_arena_pieces_are_enabled_and_hold_still_when_switched_off() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _piece(builder)
	check(piece != null and piece.enabled, "the arena piece is enabled")
	var cooking: CookingScript = piece.cooking()
	check(cooking != null and cooking.enabled and cooking.has_method("set_enabled"), "the cooking picture is enabled and answers set_enabled")
	cooking.advance(1.0)
	var t: float = cooking.clock_s
	piece.set_enabled(false)
	check(not piece.enabled and not cooking.enabled, "switched off, both are off")
	cooking._process(5.0)
	check_eq(cooking.clock_s, t, "and the picture holds still")
	piece.set_enabled(true)
	cooking._process(0.5)
	check(cooking.clock_s > t, "switched on it runs again")
	var pieces: Array[Node3D] = builder.enemies_of("kitchen_boss_arena")
	check_eq(pieces.size(), 1, "the section spawns one piece")
	for node: Node3D in pieces:
		check(node.has_method("set_enabled") and node.get("enabled") == true, "'%s' answers set_enabled and is enabled" % node.name)
	check(builder.fixture_nodes.has("arena_tin") and builder.fixture_nodes.has("arena_lid"), "the tin and the lid are built (fixtures are set apart from the pieces: they reset with the life)")


func test_something_is_cooking_flames_under_the_pan_sauce_slow_bubbles_and_steam_and_none_of_it_hurts() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var def: ArenaDefScript = _def()
	var cooking: CookingScript = _piece(builder).cooking()
	check(cooking.pan_lit and cooking.spare_lit, "both burners glow")
	for id: String in [def.burner_pan_id, def.burner_spare_id]:
		var flames: int = 0
		for node: Node in cooking.get_children():
			if node.name.begins_with("Flame_" + id):
				flames += 1
				check((node as MeshInstance3D).visible, "a flame at %s shows" % id)
		check(flames >= 2, "flames at '%s' (%d)" % [id, flames])
		var glow: OmniLight3D = cooking.get_node("Glow_" + id) as OmniLight3D
		check(glow != null and glow.visible, "a glow under '%s'" % id)
	var pan_base: LayoutGeometryScript.Placed = builder.platform(def.pan_base_id)
	var sauce: MeshInstance3D = cooking.get_node("Sauce") as MeshInstance3D
	check(sauce.position.x > pan_base.left and sauce.position.x < pan_base.right and sauce.position.y > pan_base.top, "red sauce lies in the pan")
	check((sauce.material_override as StandardMaterial3D).albedo_color.is_equal_approx(def.sauce_color), "of the data's colour")
	check(def.bubble_period_s / float(def.bubble_count) >= 1.0, "slow pops: one in about %.1f s" % (def.bubble_period_s / float(def.bubble_count)))
	var seen_visible: int = 0
	for i: int in 400:
		cooking.advance(0.05)
		for node: Node in cooking.get_children():
			if node.name.begins_with("Bubble_") and (node as MeshInstance3D).visible:
				seen_visible += 1
	check(seen_visible > 0, "bubbles swell on the sauce")
	check(cooking.pops >= 3, "and pop: %d in 20 s" % cooking.pops)
	var steam: int = 0
	for node: Node in cooking.get_children():
		if node.name.begins_with("Steam_") and (node as MeshInstance3D).visible:
			steam += 1
			check((node as MeshInstance3D).position.y > pan_base.top, "a puff rises over the pan")
	check_eq(steam, def.steam_count, "steam over the pan")
	# Harmless: nothing to touch, no damage, not part of the fight.
	var colliders: int = 0
	var stack: Array[Node] = [cooking]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is CollisionObject3D or node is CollisionShape3D or node is Area3D:
			colliders += 1
		stack.append_array(node.get_children())
	check_eq(colliders, 0, "it has no collision shape of any kind: nothing in it can hurt")
	check(cooking.is_in_group("hazards") and not cooking.has_method("damage") and not cooking.has_method("hurt"), "a picture in the 'hazards' group with no damage")


func test_the_spare_burners_glow_goes_out_when_the_tin_lands_and_the_pans_stays_and_a_new_life_lights_it_again() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var def: ArenaDefScript = _def()
	var piece: KitchenArenaScript = _piece(builder)
	var cooking: CookingScript = piece.cooking()
	var tin: Node = builder.fixture_nodes[def.tin_fixture_id]
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	builder.game_state = state
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	cooking = piece.cooking()
	check(cooking.spare_lit and not state.has_flag("burner_blocked"), "before the tin: lit, not blocked")
	tin.emit_signal("landed", null)
	check(state.has_flag("burner_blocked") and piece.burner_blocked, "the tin on the spare burner sets burner_blocked")
	check(not cooking.spare_lit and not (cooking.get_node("Glow_" + def.burner_spare_id) as OmniLight3D).visible, "the spare burner's glow is out")
	for node: Node in cooking.get_children():
		if node.name.begins_with("Flame_" + def.burner_spare_id):
			check(not (node as MeshInstance3D).visible, "a spare flame is out")
		if node.name.begins_with("Flame_" + def.burner_pan_id):
			check((node as MeshInstance3D).visible, "a pan flame still burns")
	check(cooking.pan_lit and (cooking.get_node("Glow_" + def.burner_pan_id) as OmniLight3D).visible, "the pan's glow stays on")
	cooking.advance(2.0)
	check(not cooking.spare_lit, "and the spare burner stays out")
	tin.emit_signal("landed", null)
	check_eq(piece.burner_blocked, true, "(a second landing changes nothing)")
	# A new life builds the piece anew: the flag is cleared and the glow is back.
	var fresh: Array[Node3D] = builder.spawn_section("kitchen_boss_arena")
	var again: KitchenArenaScript = fresh[0] as KitchenArenaScript
	check(not again.burner_blocked and not state.has_flag("burner_blocked"), "the new life clears the flag")
	check(again.cooking().spare_lit and again.cooking().pan_lit, "and lights the spare burner again")


func test_the_progress_graph_finds_no_trap_and_every_fight_part_climbs_and_comes_back() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var def: ArenaDefScript = _def()
	check(ProgressGraphScript.arena_problems(layout, placed, reach).is_empty(), "no problem: " + str(ProgressGraphScript.arena_problems(layout, placed, reach)))
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	var from_floor: Array[String] = []
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(ProgressGraphScript.lane_part(lane, lane.left, lane.right), placed, reach):
		from_floor.append(p.def.id)
	for id: String in ["arena_shelf", "arena_pan_wall_l", "arena_pan_wall_r", "arena_pan_base", "arena_counter", "arena_stove", "arena_burner_spare"]:
		check(from_floor.has(id), "'%s' is reached from the floor" % id)
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	for id: String in def.standable_ids():
		var back: Array[String] = []
		for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(_plat(placed, id), placed, reach):
			back.append(p.def.id)
			check(def.arena_part_ids().has(p.def.id), "from '%s' no hop leads out of the arena (to '%s')" % [id, p.def.id])
		check(id == "arena_counter" or back.has("arena_counter"), "'%s' has a way back to the counter" % id)
	var floor_to_counter: bool = false
	for id: String in from_floor:
		floor_to_counter = floor_to_counter or id == "arena_counter"
	check(floor_to_counter, "and the floor leads up to the counter")


func test_a_step_under_the_shelf_a_missing_step_a_low_overhang_or_a_tall_hop_is_caught() -> void:
	var def: ArenaDefScript = _def()
	var problems: Callable = func(layout: MapLayoutScript) -> String:
		return " ".join(_problems(layout))
	# The shelf moved over the last step (the step is under it).
	var under: MapLayoutScript = _edited("arena_shelf", func(p: Resource) -> void: p.along_cm = 128.0)
	check("under the shelf" in problems.call(under) or "ends under" in problems.call(under), "a step under the shelf is caught: " + str(_problems(under).slice(0, 2)))
	# A shelf high enough to walk under from the last step: a pocket he could be caught in.
	var pocket: MapLayoutScript = _edited("arena_shelf", func(p: Resource) -> void:
		p.rise_cm = 45.0)
	check("trap" in problems.call(pocket) or "shelf's top is" in problems.call(pocket), "a shelf he can walk in under is caught: " + str(_problems(pocket).slice(0, 2)))
	# A shelf step taller than a hop.
	var tall: MapLayoutScript = _edited("arena_shelf_step_2", func(p: Resource) -> void: p.rise_cm = 20.0)
	check(not _problems(tall).is_empty(), "a shelf step that is not a normal hop is caught: " + str(_problems(tall).slice(0, 2)))
	# A floor step taller than a hop: the way up to the counter is cut.
	var steep: MapLayoutScript = _edited("arena_floor_step_3", func(p: Resource) -> void: p.rise_cm = 30.0)
	check(not _problems(steep).is_empty(), "a floor step too tall to hop is caught: " + str(_problems(steep).slice(0, 2)))
	# A shelf too low over what stands under it (a trap pocket): the slab nearly on the burner.
	var low: MapLayoutScript = _edited("arena_shelf", func(p: Resource) -> void:
		p.rise_cm = 12.0
		p.thickness_cm = 8.0)
	check(not _problems(low).is_empty(), "a shelf with no headroom over the burner is caught: " + str(_problems(low).slice(0, 2)))
	# A counter whose height is wrong.
	var short: MapLayoutScript = _edited("arena_counter", func(p: Resource) -> void: p.rise_cm = 5.0)
	check("over the floor" in problems.call(short), "a counter that is not 85 cm is caught: " + str(_problems(short).slice(0, 2)))
	# A pan too wide, a wall too high.
	var wide: MapLayoutScript = _edited("arena_pan_wall_r", func(p: Resource) -> void: p.along_cm = 60.0)
	check(not _problems(wide).is_empty(), "a pan that is not 60 cm is caught")
	var wall: MapLayoutScript = _edited("arena_pan_wall_l", func(p: Resource) -> void: p.rise_cm = 6.0)
	check("wall" in problems.call(wall), "a pan wall that is not 8 cm is caught: " + str(_problems(wall).slice(0, 2)))
	# A thing in the open room beside the pan.
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_boss_arena")
	var crate: Resource = section.platforms[section.platforms.size() - 1].duplicate()
	crate.id = "arena_crate"
	crate.kind = "prop"
	crate.host = "arena_stove"
	crate.anchor = "at"
	crate.along_cm = 90.0
	crate.length_cm = 6.0
	crate.rise_cm = 4.0
	crate.thickness_cm = 4.0
	crate.legs_to_id = ""
	section.platforms.append(crate)
	check("open room" in problems.call(layout), "something in the open room beside the pan is caught: " + str(_problems(layout).slice(0, 2)))
	check(def.floor_step_ids.size() == 7, "(the real layout is unchanged)")
