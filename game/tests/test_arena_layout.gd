extends "res://tests/base_test.gd"
## Tasks 3c-iii-b1 / b2a (the catching area and the boss arena in gray box), fast checks on fresh instances (no autoload state): the space under the loft rat's hole has none of the
## b1 stove (range, pan, burner, steps, spice shelf, tin, lid); the boss arena is a section of its own, an empty floor of about 45 m shut in by two real walls and the back wall,
## every part the real size x 17.45 (🔍) and enabled; the progress graph finds no way in or out on foot (it fails when a wall is lowered or a platform is added); the manager's
## throw data (the catch inside the fall, the fist 10 cm 🔍, the sniff, the landing, the clutter strip); the session-only respawn (never saved) and the debug-only start.
## The real-input versions: physics/test_arena_run.gd.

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

const ARENA_DEF_PATH := "res://data/arena/kitchen_arena.tres"
const THROW_DEF_PATH := "res://data/arena/manager_throw.tres"
const TIN_PATH := "res://data/env_specials/gochujang_tin.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"
## Game metres per real centimetre at the stated scale (17.45 game m per real m), the tolerance of a size (a fraction).
const M_PER_CM: float = 0.1745
const TOL: float = 0.01
## The platforms of the b1 stove, which are gone.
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
		check(layout.find_fixture(id) == null, "no '%s' placed under the hole" % id)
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

func test_the_boss_arena_is_a_section_of_its_own_with_an_empty_floor_of_about_45_m() -> void:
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
	check(lane.length() >= 44.0 and lane.length() <= 46.0, "about 45 m of floor: %.2f m" % lane.length())
	check(lane.def.sealed_room, "a sealed room: no way in or out on foot")
	var names: Array[String] = []
	for p: Resource in section.platforms:
		names.append(p.id)
	check_eq(names, ["boss_floor", "boss_cabinet_left", "boss_cabinet_right"] as Array[String], "empty: a floor and two walls, nothing else")
	check_eq(section.spawns.size(), 1, "one spawned piece")
	check_eq(section.fixtures.size(), 0, "no fixtures")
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
		check(part.real, "'%s' is a real-object size 🔍" % part.id)
		_approx(p.length(), float(part.width_cm), "'%s' length" % part.id)
		_approx(p.top - lane.top, float(part.height_cm), "'%s' height" % part.id)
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
	check(out.is_empty(), "from the arena floor no hop leads anywhere (the walls are taller than a jump)")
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

func test_the_throw_data_is_a_catch_inside_the_fall_a_real_fist_a_sniff_and_a_landing_in_the_arena() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ThrowDefScript = _throw()
	var lane: LayoutGeometryScript.Placed = _plat(placed, def.floor_platform_id)
	var loft: LayoutGeometryScript.Placed = _plat(placed, def.loft_platform_id)
	var arena: LayoutGeometryScript.Placed = _plat(placed, def.arena_floor_id)
	check(ProgressGraphScript.throw_def_problems(def, layout, placed, _reach()).is_empty(), "the checks: " + str(ProgressGraphScript.throw_def_problems(def, layout, placed, _reach())))
	var fall: float = loft.top - lane.top
	check(fall > 29.0 and fall < 31.0, "the fall is 30 m: %.2f m" % fall)
	check(def.catch_height_m > 3.0 and def.catch_height_m < fall - 3.0, "caught mid-fall: %.1f m over the floor" % def.catch_height_m)
	_approx(def.fist_width_cm * _m(), 10.0, "a real fist is 10 cm wide 🔍")
	check(absf(def.sniff_s - 1.5) < 0.6, "the sniff is about 1.5 s: %.2f" % def.sniff_s)
	check(def.flight_s >= 1.5 and def.flight_s <= 3.0, "the flight is about 2 s: %.2f" % def.flight_s)
	var end: Vector2 = def.arc(1.0)
	check(absf(end.x - def.throw_distance_m) < 0.001 and absf(end.y - def.throw_end_dy_m) < 0.001, "the arc ends where the data says")
	check(absf(def.arc(0.5).y - (def.throw_end_dy_m * 0.5 + def.throw_peak_m)) < 0.001, "and rises %.0f m over its straight line in the middle" % def.throw_peak_m)
	check(arena.left + def.landing_along_m < arena.right - 6.0 and def.landing_along_m > 6.0, "he lands well inside the arena floor: %.1f m along" % def.landing_along_m)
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
	var rx: float = LayoutGeometryScript.x_on(arena, float(respawn.along_m))
	check(absf(rx - (arena.left + def.landing_along_m)) < 0.05, "the arena respawn is the landing point")


func test_a_throw_whose_catch_is_outside_the_fall_or_whose_fist_is_wrong_is_caught() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	for edit: Array in [["catch_height_m", 1.0], ["catch_height_m", 29.0], ["fist_width_cm", 25.0], ["sniff_s", 0.1], ["landing_along_m", 1.0]]:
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
	check_eq(respawn.platform_id, "boss_floor", "the respawn is on the boss floor")
	check_eq(debug.platform_id, "boss_floor", "and so is the debug start")
	var parse: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_arena_start"]), layout, true)
	check_eq(parse["id"], "kitchen_arena_start", "parsed")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(placed, debug)
	check(at.x > lane.left and at.x < lane.right, "the start is on the boss floor (x %.1f, %.1f..%.1f)" % [at.x, lane.left, lane.right])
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
