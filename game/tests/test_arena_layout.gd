extends "res://tests/base_test.gd"
## Task 3c-iii-b1 (the 치즈라볶이 arena in gray box), fast checks on fresh instances (no autoload state): the arena is about 45 m of floor past the loft, every part is
## its real size x 17.45 (🔍) and enabled, the progress graph reaches the range top, the pan rim and the spice shelf from the arena floor and finds no way out (the
## loft's block, the range cabinet and the kitchen's back wall are taller than a jump; it fails when one is lowered), the burner / tin / lid data, and the
## session-only respawn (never saved) with the debug-only start. The real-input versions: physics/test_arena_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const KitchenArenaScript := preload("res://hazards/kitchen_arena.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")

const ARENA_DEF_PATH := "res://data/arena/kitchen_arena.tres"
const TIN_PATH := "res://data/env_specials/gochujang_tin.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"
## Game metres per real centimetre at the stated scale (17.45 game m per real m), the tolerance of a size (a fraction).
const M_PER_CM: float = 0.1745
const TOL: float = 0.01

var _nodes: Array[Object] = []


## A heavy object that only says it landed, and a builder that only holds the game state and the fixtures.
class LandingStub extends Node3D:
	signal landed(pinned: Node3D)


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


func _plat(placed: Array[LayoutGeometryScript.Placed], id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, id)


func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.arena_problems(layout, _placed(layout), _reach())


## A copy of the layout whose arena platform `id` is changed by `edit`.
func _edited(id: String, edit: Callable) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_arena").platforms:
		if p.id == id:
			edit.call(p)
	return layout


func _approx(actual: float, real_cm: float, what: String) -> void:
	var want: float = real_cm * M_PER_CM
	check(absf(actual - want) <= want * TOL, "%s: %.3f m, %.1f real cm x 17.45 is %.3f m" % [what, actual, real_cm, want])


# --- The floor and the parts -------------------------------------------------------------------------------

func test_the_arena_is_about_45_m_of_floor_past_the_loft_and_the_kitchens_back_wall_closes_it() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var length: float = lane.right - loft.right
	check(length >= 44.0 and length <= 46.0, "about 45 m of floor past the loft's right end: %.2f m" % length)
	check_eq(layout.section("kitchen_arena").end_wall_after, "k4_floor", "the arena's section holds the wall after the floor")
	check_eq(layout.section("kitchen_arena").end_wall_text, "", "a plain wall: the kitchen's real back wall, not a dev sign")
	check_eq(layout.section("kitchen_k4").end_wall_after, "", "K4 has no end wall of its own any more")
	check_eq(layout.section("kitchen_k4").end_wall_text, "", "and no dev sign")


func test_every_part_is_its_real_size_times_the_world_scale() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	check(absf(_m() - M_PER_CM) < M_PER_CM * 0.005, "the world scale is 17.45 game m per real m (%.4f m per cm)" % _m())
	var range_p: LayoutGeometryScript.Placed = _plat(placed, "arena_range")
	_approx(range_p.top - lane.top, 40.0, "the low stockpot range is 40 cm tall 🔍")
	var rim_l: LayoutGeometryScript.Placed = _plat(placed, "arena_pan_rim_l")
	var rim_r: LayoutGeometryScript.Placed = _plat(placed, "arena_pan_rim_r")
	var pan_floor: LayoutGeometryScript.Placed = _plat(placed, "arena_pan_floor")
	_approx(rim_r.right - rim_l.left, 60.0, "the pan is 60 cm across 🔍")
	_approx(rim_l.top - range_p.top, 8.0, "the pan's wall is 8 cm high 🔍 (left)")
	_approx(rim_r.top - range_p.top, 8.0, "the pan's wall is 8 cm high 🔍 (right)")
	check(pan_floor.top > range_p.top and pan_floor.top < rim_l.top, "the pan floor is between the range top and the rims")
	check(pan_floor.left >= rim_l.right - LayoutGeometryScript.EPS and pan_floor.right <= rim_r.left + LayoutGeometryScript.EPS, "the pan floor is between the rims")
	var tin: EnvSpecialDefScript = load(TIN_PATH) as EnvSpecialDefScript
	var lid: EnvSpecialDefScript = load(LID_PATH) as EnvSpecialDefScript
	check(tin.is_heavy_object() and lid.is_heavy_object(), "the tin and the lid are heavy objects")
	check(absf(tin.width_cm - 15.0) < 0.01 and absf(tin.height_cm - 17.0) < 0.01, "the 고추장 tin is 15 x 17 cm 🔍")
	check(absf(lid.width_cm - 30.0) < 0.01, "the cast-iron lid is 30 cm across 🔍")
	var def: ArenaDefScript = _def()
	for part: Resource in def.parts:
		var p: LayoutGeometryScript.Placed = _plat(placed, part.id)
		check(p != null, "'%s' is placed" % part.id)
		if p == null:
			continue
		_approx(p.length(), float(part.width_cm), "'%s' length" % part.id)
		var base: LayoutGeometryScript.Placed = _plat(placed, part.above_id) if part.above_id != "" else lane
		_approx(p.top - base.top, float(part.height_cm), "'%s' height over '%s'" % [part.id, base.def.id])
		check(p.left >= _plat(placed, "k4_loft").right - LayoutGeometryScript.EPS and p.right <= lane.right + LayoutGeometryScript.EPS, "'%s' stands inside the arena" % part.id)


func test_the_burner_has_its_own_id_and_the_range_pan_and_shelf_are_solid_platforms() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	check_eq(def.burner_id, "arena_burner", "the burner's id (3d uses it)")
	for id: String in def.arena_part_ids():
		check(_plat(placed, id) != null, "'%s' is a platform (solid and standable)" % id)
	var burner: LayoutGeometryScript.Placed = _plat(placed, "arena_burner")
	var pan_floor: LayoutGeometryScript.Placed = _plat(placed, "arena_pan_floor")
	check(burner.left >= _plat(placed, "arena_pan_rim_r").right, "the burner is beside the pan, not under it")
	check(pan_floor != null and burner != null, "pan floor and burner are there")


func test_every_new_piece_is_enabled_and_answers_set_enabled() -> void:
	var layout: MapLayoutScript = _layout()
	var spawns: Array = layout.section("kitchen_arena").spawns
	check_eq(spawns.size(), 1, "one spawned piece in the arena section")
	var node: Node = (spawns[0].scene as PackedScene).instantiate()
	_nodes.append(node)
	check(node.has_method("set_enabled"), "the piece has set_enabled")
	check_eq(node.get("enabled"), true, "enabled by default")
	node.call("set_enabled", false)
	check_eq(node.get("enabled"), false, "off")
	node.call("set_enabled", true)
	check_eq(node.get("enabled"), true, "and on again")
	for fixture: Resource in layout.section("kitchen_arena").fixtures:
		check(fixture.def != null and fixture.kind == "heavy_object", "'%s' is a heavy object with its def" % fixture.id)


# --- The progress graph ------------------------------------------------------------------------------------

func test_the_whole_map_and_the_arena_pass_the_progress_graph() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	check(LayoutGeometryScript.validate(placed, _reach(), layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, _reach(), layout)))
	check(_problems(layout).is_empty(), "arena checks: " + str(_problems(layout)))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "the progress graph: " + str(graph))


func test_the_range_top_the_pan_rim_and_the_spice_shelf_are_hops_from_the_arena_floor_and_nothing_leads_out() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "k4_floor")
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var floor_part: LayoutGeometryScript.Placed = ProgressGraphScript.lane_part(lane, loft.right, lane.right)
	var reached: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(floor_part, placed, reach)
	var ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in reached:
		ids.append(p.def.id)
	for id: String in ["arena_range", "arena_pan_rim_l", "arena_pan_rim_r", "arena_pan_floor", "arena_burner", "arena_spice_shelf"]:
		check(ids.has(id), "'%s' is reachable by hops from the arena floor" % id)
	var arena_ids: Array[String] = ProgressGraphScript.arena_ids(layout)
	for id: String in ids:
		check(arena_ids.has(id), "from the arena floor he reaches only the arena's own parts, not '%s'" % id)
	for id: String in ["k4_loft", "k4_loft_end", "k4_desk", "k4_loft_shelf", "arena_range_cabinet"]:
		check(not ids.has(id), "no hop leads up to '%s' (the loft, the hole's end block, the cabinet)" % id)
	check(loft.top - lane.top > reach.jump_height, "the loft's block (the entry side) is taller than a jump: %.1f m" % (loft.top - lane.top))
	check(_plat(placed, "arena_range_cabinet").top - lane.top > reach.jump_height * 5.0, "the range cabinet is far taller than a jump")
	# The steps are temporary and the only way up: without them the range top is out of a jump from the floor.
	var no_steps: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(floor_part, placed, reach, _def().floor_step_ids)
	for p: LayoutGeometryScript.Placed in no_steps:
		check(p.def.id != "arena_range" and p.def.id != "arena_spice_shelf", "'%s' needs the temporary steps" % p.def.id)
	for id: String in _def().floor_step_ids:
		check(_plat(placed, id).def.temporary_step, "'%s' is flagged temporary_step" % id)
	check(_plat(placed, "arena_step_1").def.temporary_step and not _plat(placed, "k4_loft").def.temporary_step, "only steps carry the flag")


func test_a_lowered_wall_or_a_missing_step_or_a_stray_platform_is_caught() -> void:
	var low: MapLayoutScript = _edited("arena_range_cabinet", func(p: Resource) -> void: p.rise_cm = 6.0)
	check(not _problems(low).is_empty(), "a cabinet only a hop high is caught: " + str(_problems(low).slice(0, 2)))
	var no_step: MapLayoutScript = _edited("arena_step_2", func(p: Resource) -> void: p.rise_cm = 40.0)
	check(not _problems(no_step).is_empty(), "a step too high to hop is caught: " + str(_problems(no_step).slice(0, 2)))
	var unflagged: MapLayoutScript = _edited("arena_step_1", func(p: Resource) -> void: p.temporary_step = false)
	check("temporary_step" in " ".join(_problems(unflagged)), "an unflagged floor step is caught")
	var small_pan: MapLayoutScript = _edited("arena_pan_rim_r", func(p: Resource) -> void: p.rise_cm = 12.0)
	check(not _problems(small_pan).is_empty(), "a pan wall that is not 8 cm is caught: " + str(_problems(small_pan).slice(0, 2)))
	var short_range: MapLayoutScript = _edited("arena_range", func(p: Resource) -> void: p.rise_cm = 6.0)
	check(not _problems(short_range).is_empty(), "a range that is not 40 cm is caught")
	# A way out: a stack of crates the arena floor can climb to the loft's level would show as a hop out of the arena.
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_arena")
	var spare: Resource = section.platforms[0].duplicate()
	spare.id = "arena_loose_crate"
	spare.host = "k4_floor"
	spare.anchor = "at"
	spare.along_cm = 820.0
	spare.length_cm = 10.0
	spare.rise_cm = 10.0
	section.platforms.append(spare)
	check(not _problems(layout).is_empty(), "a platform that is not an arena part is caught as a way out or a stray part: " + str(_problems(layout).slice(0, 2)))


func test_the_tin_falls_on_the_burner_and_the_lid_blocks_nothing() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var tin: Resource = layout.find_fixture("arena_tin")
	var lid: Resource = layout.find_fixture("arena_lid")
	check_eq(tin.platform_id, "arena_spice_shelf", "the tin is on the spice shelf")
	check_eq(tin.drop_platform_id, "arena_burner", "it falls on arena_burner (heavy_object_placement.drop_platform_id)")
	var burner: LayoutGeometryScript.Placed = _plat(placed, "arena_burner")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "arena_spice_shelf")
	var x: float = LayoutGeometryScript.item_x(placed, tin, layout)
	check(x - tin.width_cm * _m() * 0.5 >= burner.left and x + tin.width_cm * _m() * 0.5 <= burner.right, "over the burner (x %.2f, burner %.2f..%.2f)" % [x, burner.left, burner.right])
	check(shelf.left <= burner.left and shelf.right >= burner.right, "the shelf is above the whole burner")
	check(shelf.top - shelf.thickness - burner.top > 0.96 + 1.0, "room to stand between the burner and the shelf")
	check_eq(lid.platform_id, "k4_floor", "the lid lies on the arena floor")
	check_eq(lid.drop_platform_id, "", "and falls nowhere: it is no burner blocker")
	check(lid.def != tin.def, "its def is its own")
	check_eq(GameStateScript.FLAG_DEFAULTS.get("burner_blocked"), false, "burner_blocked starts off")
	check(GameStateScript.FLAGS_SET_BY_GAME.has("burner_blocked"), "the game sets it")


func test_the_arena_piece_sets_burner_blocked_once_and_a_new_life_clears_it() -> void:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	var tin: LandingStub = LandingStub.new()
	_nodes.append(tin)
	var builder: BuilderStub = BuilderStub.new()
	builder.game_state = state
	builder.fixture_nodes = {"arena_tin": tin}
	_nodes.append(builder)
	var piece: KitchenArenaScript = KitchenArenaScript.new()
	piece.def = _def()
	_nodes.append(piece)
	state.set_flag("burner_blocked", true)
	piece.bind_section(builder, "kitchen_arena", 1)
	check(not state.has_flag("burner_blocked"), "a new life starts with the flag cleared")
	tin.emit_signal("landed", null)
	check(state.has_flag("burner_blocked") and piece.burner_blocked, "the first landing sets it")
	state.set_flag("burner_blocked", false)
	tin.emit_signal("landed", null)
	check(not state.has_flag("burner_blocked"), "it is one-shot: a second landing in the same life does nothing")
	piece.bind_section(builder, "kitchen_arena", 2)
	tin.emit_signal("landed", null)
	check(state.has_flag("burner_blocked"), "after a new life it can be set again")
	state.set_flag("burner_blocked", false)
	piece.bind_section(builder, "kitchen_arena", 3)
	piece.set_enabled(false)
	tin.emit_signal("landed", null)
	check(not state.has_flag("burner_blocked"), "switched off, nothing is set")


# --- The session-only respawn and the debug start ------------------------------------------------------------

func test_the_arena_respawn_is_session_only_and_the_debug_start_is_debug_only() -> void:
	var layout: MapLayoutScript = _layout()
	var respawn: Resource = layout.find_checkpoint("arena_respawn")
	var debug: Resource = layout.find_checkpoint("kitchen_arena_start")
	check(respawn != null and respawn.session_only and not respawn.debug_only, "arena_respawn is a session-only checkpoint")
	check(debug != null and debug.debug_only and not debug.session_only, "kitchen_arena_start is debug-only")
	check(DebugStartScript.start_ids(layout).has("kitchen_arena_start"), "--start-at accepts kitchen_arena_start")
	check(not DebugStartScript.start_ids(layout).has("arena_respawn"), "but the session respawn is no start")
	check(layout.section_of_respawn("kitchen_arena_start").id == "kitchen_arena", "the start belongs to the arena section")
	var parse: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_arena_start"]), layout, true)
	check_eq(parse["id"], "kitchen_arena_start", "parsed")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LayoutGeometryScript.Placed = _plat(placed, "k4_loft")
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(placed, debug)
	var at_respawn: Vector3 = LayoutGeometryScript.checkpoint_position(placed, respawn)
	check(at.x > loft.right and at.x < loft.right + 10.0, "the start is just inside the arena entry (%.1f m past the loft)" % (at.x - loft.right))
	check(at_respawn.x > loft.right and at_respawn.x < loft.right + 10.0, "and so is the respawn (%.1f m past the loft)" % (at_respawn.x - loft.right))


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
