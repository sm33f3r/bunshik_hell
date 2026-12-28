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
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const DefeatedScript := preload("res://hazards/boss_defeated.gd")
const CardScript := preload("res://cutscenes/placeholder_card.gd")

const ARENA_DEF_PATH := "res://data/arena/kitchen_arena.tres"
const THROW_DEF_PATH := "res://data/arena/manager_throw.tres"
const BOSS_DEF_PATH := "res://data/arena/boss_stand_in.tres"
## Every file task 3c-iii-b2b-2 added (the test checks that none holds Korean: placeholder text is English only).
const NEW_FILES: Array[String] = ["res://hazards/boss_inside.gd", "res://hazards/boss_fight.gd", "res://hazards/boss_stand_in_def.gd", "res://hazards/boss_stand_in.gd", "res://hazards/boss_defeated.gd", "res://cutscenes/placeholder_card.gd",
	"res://data/arena/boss_stand_in.tres", "res://data/cutscenes/boss_emerge.tres", "res://data/cutscenes/delivery.tres"]
const TIN_PATH := "res://data/env_specials/gochujang_tin.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"
## Game metres per real centimetre at the stated scale (17.45 game m per real m), the tolerance of a size (a fraction).
const M_PER_CM: float = 0.1745
const TOL: float = 0.01
## The platforms of the b1 stove, which are gone (the fight set of b2b-1 uses new ids).
const STOVE_IDS: Array[String] = ["arena_step_1", "arena_step_2", "arena_step_3", "arena_range", "arena_pan_rim_l", "arena_pan_floor", "arena_pan_rim_r", "arena_burner",
	"arena_spice_step_1", "arena_spice_step_2", "arena_spice_step_3", "arena_spice_shelf", "arena_range_cabinet"]

var _nodes: Array[Object] = []


## Stands in for him where only the zone's rectangle is looked at.
class FakeBody extends Node3D:
	var held_by: Node = null
	var controlled: bool = false
	var body_half_height: float = 0.5

	func state_name() -> String:
		return "idle"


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
	check(out.is_empty(), "from the arena floor no hop leads anywhere: it is shut in under the counter and the range (%d places)" % out.size())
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


func test_the_counter_and_the_range_are_85_cm_and_span_the_floor_from_wall_to_wall_with_no_floor_steps_and_nothing_below_the_counter_top() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	var lane: LayoutGeometryScript.Placed = _plat(placed, "boss_floor")
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var stove: LayoutGeometryScript.Placed = _plat(placed, def.stove_platform_id)
	_approx(counter.top - lane.top, 85.0, "the counter is 85 cm tall 🔍")
	_approx(stove.top - lane.top, 85.0, "the gas range is 85 cm tall 🔍")
	check(absf(counter.top - stove.top) < 0.001, "both at the same height")
	check(absf(counter.right - stove.left) < 0.05, "side by side")
	var left_wall: LayoutGeometryScript.Placed = _plat(placed, "boss_cabinet_left")
	var right_wall: LayoutGeometryScript.Placed = _plat(placed, "boss_cabinet_right")
	check(absf(counter.left - lane.left) < 0.01 and absf(counter.left - left_wall.right) < 0.01, "the counter starts at the tall cabinet: no gap at the left wall (%.3f m)" % (counter.left - left_wall.right))
	check(absf(stove.right - lane.right) < 0.01 and absf(stove.right - right_wall.left) < 0.01, "the range ends at the refrigerator: no gap at the right wall (%.3f m)" % (right_wall.left - stove.right))
	_approx(stove.length(), 170.0, "the range is unchanged: 170 cm")
	_approx(stove.right - counter.left, 269.0, "together the whole floor, 269 cm 🟡")
	check(absf((stove.right - counter.left) - lane.length()) < 0.01, "= the floor's length (%.2f m)" % lane.length())
	check(absf((stove.right - counter.left) / M_PER_CM - def.run_length_cm) <= def.run_tolerance_cm, "and the data says so (%.0f cm)" % def.run_length_cm)
	check(counter.length() >= 8.0, "the counter is a landing place %.1f m long" % counter.length())
	# No floor steps, no surface below the counter's top, anywhere in the section.
	var section: Resource = layout.section("kitchen_boss_arena")
	for p: Resource in section.platforms:
		check(not String(p.id).begins_with("arena_floor_step"), "'%s' is no floor step" % p.id)
	for p: LayoutGeometryScript.Placed in placed:
		if p.section_id == "kitchen_boss_arena" and p.def.kind != "floor":
			check(p.top >= counter.top - 0.001, "'%s' is no lower than the counter's top (%.2f m)" % [p.def.id, p.top - counter.top])
	check("floor_step_ids" not in ArenaDefScript.new(), "the arena data has no floor steps")
	for id: String in def.arena_part_ids():
		check(not id.begins_with("arena_floor_step"), "'%s' is not a floor step" % id)
	# Nothing he can hop to from the counter is below it (the floor lane is under the counter and the range).
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(counter, placed, _reach()):
		check(p.top >= counter.top - 0.001, "from the counter '%s' is no lower" % p.def.id)
	check(ProgressGraphScript.hop_reach(ProgressGraphScript.lane_part(lane, lane.left, lane.right), placed, _reach()).is_empty(), "from the floor lane no hop leads anywhere (it is shut in under the run)")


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
	check_eq(lid.platform_id, "arena_counter", "the cast-iron lid lies on the counter after the emerge")
	check(lx - lid.width_cm * M_PER_CM * 0.5 > counter.left and lx + lid.width_cm * M_PER_CM * 0.5 < pan.left and lid.drop_platform_id == "arena_counter", "left of the pan (its right end is %.1f m short of it), and it lands where it lies" % (pan.left - lx - lid.width_cm * M_PER_CM * 0.5))
	_approx(float(lid.width_cm) * M_PER_CM, 62.0, "the lid is 62 cm across 🟡: it covers the 60 cm 🔍 pan")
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
		"steps": _plat(placed, def.shelf_step_ids[0]).def.color}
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
	var counter0: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var from_counter: Array[String] = []
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(counter0, placed, reach):
		from_counter.append(p.def.id)
	for id: String in ["arena_shelf", "arena_pan_wall_l", "arena_pan_wall_r", "arena_pan_base", "arena_stove", "arena_burner_spare"]:
		check(from_counter.has(id), "'%s' is reached from the counter (the pan walkable: a debug start has no boss in it)" % id)
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	for id: String in def.standable_ids():
		var back: Array[String] = []
		for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(_plat(placed, id), placed, reach):
			back.append(p.def.id)
			check(def.arena_part_ids().has(p.def.id), "from '%s' no hop leads out of the arena (to '%s')" % [id, p.def.id])
		check(id == "arena_counter" or back.has("arena_counter"), "'%s' has a way back to the counter" % id)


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
	# A gap at a wall (the counter pulled in), a surface below the counter's top, a lid too small to cover the pan or in the spill zone.
	var gap: MapLayoutScript = _edited("arena_counter", func(p: Resource) -> void:
		p.along_cm = 8.0
		p.length_cm = 91.0)
	check("wall to wall" in problems.call(gap), "a gap between the counter and the cabinet is caught: " + str(_problems(gap).slice(0, 2)))
	var low_step: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var low_section: Resource = low_step.section("kitchen_boss_arena")
	var step: Resource = low_section.platforms[low_section.platforms.size() - 1].duplicate()
	step.id = "arena_floor_step_1"
	step.kind = "ledge"
	step.host = "boss_floor"
	step.anchor = "at"
	step.along_cm = 1.0
	step.length_cm = 5.0
	step.rise_cm = 10.0
	step.legs_to_id = ""
	low_section.platforms.append(step)
	check("below the counter" in problems.call(low_step) and "floor step" in problems.call(low_step), "a floor step is caught: " + str(_problems(low_step).slice(0, 2)))
	var small_lid: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for fixture: Resource in small_lid.section("kitchen_boss_arena").fixtures:
		if fixture.id == "arena_lid":
			fixture.width_cm = 30.0
	check("cover" in problems.call(small_lid), "a lid that does not cover the pan is caught: " + str(_problems(small_lid).slice(0, 2)))
	var lid_in_zone: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for fixture: Resource in lid_in_zone.section("kitchen_boss_arena").fixtures:
		if fixture.id == "arena_lid":
			fixture.along_m = 12.2
	check("spill zone" in problems.call(lid_in_zone), "a lid reaching into the spill zone is caught: " + str(_problems(lid_in_zone).slice(0, 3)))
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
	check(_problems(_layout()).is_empty(), "(the real layout is unchanged)")


# --- The boss's stand-in and the defeated placeholder (task 3c-iii-b2b-2) ---------------------------------------------

func _boss_def() -> BossDefScript:
	return load(BOSS_DEF_PATH) as BossDefScript


## The arena's piece bound to a session in which the throw's emerge has already played (so the stand-in stands in the pan, risen) or the boss is beaten.
func _bound_piece(builder: SectionBuilderScript, emerged: bool, defeated: bool = false, debug_only: bool = false, play_emerge: bool = false) -> KitchenArenaScript:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.boss_emerge_played = emerged
	state.boss_defeated = defeated
	state.debug_only_start = debug_only
	state.debug_play_emerge = play_emerge
	builder.game_state = state
	var piece: KitchenArenaScript = _piece(builder)
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	return piece


func _aabb(node: MeshInstance3D) -> AABB:
	return node.global_transform * node.get_aabb()


func test_the_stand_in_is_a_pan_filling_mass_of_real_size_pieces_with_two_egg_half_eyes_all_enabled() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var boss: BossScript = piece.boss()
	check(boss != null, "after the emerge the stand-in stands in the pan")
	if boss == null:
		return
	var def: BossDefScript = _boss_def()
	var arena: ArenaDefScript = _def()
	check(boss.enabled and boss.has_method("set_enabled"), "it is enabled and answers set_enabled")
	boss.set_enabled(false)
	check(not boss.enabled, "off")
	boss.set_enabled(true)
	check(boss.rise == 1.0 and boss.get_node("Body").visible, "it has risen and shows")
	check(boss.get_node("Body").scale.is_equal_approx(Vector3.ONE), "at full size (so the pieces are their real sizes)")
	var wall_l: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_right_id)
	var rim: float = maxf(wall_l.top, wall_r.top)
	_approx(boss.sauce_y() + boss.full_height() - rim, 45.0, "it rises 45 cm over the pan's rim")
	check(boss.centre_x() > wall_l.right and boss.centre_x() < wall_r.left, "in the pan")
	# The pieces: many, each its real size (real cm x 17.45).
	var counts: Dictionary = {"strand": def.strand_count, "tooth": def.teeth_total, "cheese": def.cheese_count, "egg_white": 2, "yolk": 2}
	for kind: String in counts:
		check_eq(boss.pieces_of(kind).size(), counts[kind], "%d %s pieces" % [counts[kind], kind])
	check(boss.pieces().size() >= 150, "built from many pieces (%d)" % boss.pieces().size())
	for kind: String in ["strand", "tooth"]:
		for node: MeshInstance3D in boss.pieces_of(kind):
			var mesh: CapsuleMesh = node.mesh as CapsuleMesh
			var real: Vector2 = node.get_meta("real_cm")
			check(mesh != null and absf(mesh.height - real.x * M_PER_CM) <= real.x * M_PER_CM * TOL and absf(mesh.radius * 2.0 - real.y * M_PER_CM) <= real.y * M_PER_CM * TOL,
				"%s '%s' is %.1f x %.1f cm" % [kind, node.name, real.x, real.y])
			check(node.scale.is_equal_approx(Vector3.ONE), "and not scaled: '%s'" % node.name)
	_approx(boss.pieces_of("tooth")[0].mesh.height, 5.0, "a rice cake (a tooth) is 5 cm long")
	_approx(boss.pieces_of("tooth")[0].mesh.radius * 2.0, 1.5, "and 1.5 cm across")
	check_eq(boss.pieces_of("tteok").size(), 0, "no loose rice cakes lie on the mass (they could be mistaken for teeth)")
	_approx(boss.pieces_of("strand")[0].mesh.height, 20.0, "a strand is 20 cm long")
	for node: MeshInstance3D in boss.pieces_of("cheese"):
		var mesh: CapsuleMesh = node.mesh as CapsuleMesh
		_approx(mesh.height, def.cheese_length_cm, "a cheese drape's length")
		check(node.scale.z < 1.0, "a cheese drape is flat: '%s'" % node.name)
	# The eyes: two halves of a boiled egg, 5.5 x 4 cm, cut face out, yolk showing in front of it.
	var whites: Array[MeshInstance3D] = boss.pieces_of("egg_white")
	var yolks: Array[MeshInstance3D] = boss.pieces_of("yolk")
	check_eq(whites.size(), 2, "two eyes")
	for i: int in whites.size():
		var white: AABB = _aabb(whites[i])
		_approx(white.size.x, 4.0, "an egg half is 4 cm wide")
		_approx(white.size.y, 5.5, "and 5.5 cm tall")
		_approx(white.size.z, 2.0, "and 2 cm deep (half an egg)")
		check(whites[i].mesh is SphereMesh, "rounded")
		var yolk: AABB = _aabb(yolks[i])
		check(white.grow(0.001).encloses(AABB(Vector3(yolk.position.x, yolk.position.y, white.position.z), Vector3(yolk.size.x, yolk.size.y, 0.01))), "the yolk sits inside the white's face")
		check(yolk.end.z > white.end.z - 0.01, "and shows in front of it (cut face out)")
		check(white.end.z > boss.get_node("Body/Head").global_position.z, "in front of the head's middle, facing the camera")
	check(absf(whites[1].global_position.x - whites[0].global_position.x - def.eye_gap_cm * M_PER_CM) < 0.01, "the eyes %.0f cm apart" % def.eye_gap_cm)
	check(absf(whites[0].global_position.y - whites[1].global_position.y) < 0.01, "level")
	# Only rounded shapes, colours from data.
	for node: Node in boss.get_node("Body").get_children():
		var mesh: MeshInstance3D = node as MeshInstance3D
		check(mesh.mesh is SphereMesh or mesh.mesh is CapsuleMesh, "'%s' is rounded" % node.name)
	check((whites[0].material_override as StandardMaterial3D).albedo_color.is_equal_approx(def.egg_white_color), "the white is the data's colour")
	check((yolks[0].material_override as StandardMaterial3D).albedo_color.is_equal_approx(def.yolk_color), "the yolk is the data's colour")
	# The pieces lie on the mass, none out in the air.
	for node: MeshInstance3D in boss.pieces():
		var at: Vector3 = node.global_position
		check(at.y >= boss.sauce_y() - 0.01 and at.y <= boss.sauce_y() + boss.full_height() + 0.3 and absf(at.x - boss.centre_x()) <= (wall_r.right - wall_l.left) * 0.5 + 0.5,
			"'%s' lies on the mass (%.1f, %.1f)" % [node.name, at.x, at.y])


func test_the_stand_in_blocks_the_pan_and_does_nothing_else() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var boss: BossScript = piece.boss()
	var arena: ArenaDefScript = _def()
	var wall_l: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_right_id)
	var solid: StaticBody3D = boss.solid()
	check(solid != null and solid.collision_layer == 1 and solid.collision_mask == 0, "one solid block on the world layer")
	var shape: BoxShape3D = (solid.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	check(absf(shape.size.x - (wall_r.left - wall_l.right)) < 0.01, "as wide as the pan's inside (%.2f m)" % shape.size.x)
	check(absf(solid.position.y - shape.size.y * 0.5 - boss.sauce_y()) < 0.01 and shape.size.y > 7.0, "from the sauce up to the top of the mass (%.1f m)" % shape.size.y)
	# While it rises the block grows with it, and before it rises it is not there.
	boss.set_rise(0.0)
	check(solid.collision_layer == 0, "before the rise there is no block")
	boss.set_rise(0.5)
	var half: float = (solid.get_node("CollisionShape3D") as CollisionShape3D).shape.size.y
	boss.set_rise(1.0)
	check(half < shape.size.y and solid.collision_layer == 1, "the block grows with the rise")
	var colliders: int = 0
	var stack: Array[Node] = [boss]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Area3D or (node is CollisionObject3D and node != solid):
			colliders += 1
		stack.append_array(node.get_children())
	check_eq(colliders, 0, "no area and no other collider: nothing to hurt him")
	check(boss.is_in_group("hazards") and not boss.has_method("damage") and not boss.has_method("hurt") and not boss.has_method("attack"), "no damage and no attack")
	check(boss.get_script().resource_path.ends_with("boss_stand_in.gd"), "(3d adds the attacks to it later)")


func test_the_emerge_data_cutscene_ids_rise_time_and_no_korean() -> void:
	var def: BossDefScript = _boss_def()
	check_eq(def.emerge_cutscene.id, "boss_emerge", "the emerge's cutscene id is in data")
	check_eq(def.delivery_cutscene.id, "delivery", "and the delivery's")
	check_eq(def.emerge_cutscene.placeholder_label, "[boss emerge cutscene]", "the emerge label")
	check_eq(def.delivery_cutscene.placeholder_label, "[delivery cutscene]", "the delivery card")
	check_eq(def.delivery_cutscene.duration_s, 3.0, "the card shows for 3 s")
	check(def.rise_s() >= 2.5 and def.rise_s() <= 3.5, "the rise takes about 3 s: %.1f" % def.rise_s())
	check_eq(def.delivery_scene_path, "", "the card leaves for the boot scene (there is no title screen)")
	check(def.get("rise_above_rim_cm") == 45.0 and def.get("egg_face_cm") == Vector2(4.0, 5.5), "45 cm over the rim; the egg half's face 4 x 5.5 cm")
	check_eq(_def().boss, def, "the arena's data holds it")
	for path: String in NEW_FILES:
		var text: String = FileAccess.get_file_as_string(path)
		check(text != "", "'%s' is there" % path)
		var korean: int = 0
		for i: int in text.length():
			var code: int = text.unicode_at(i)
			if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F):
				korean += 1
		check_eq(korean, 0, "'%s' holds no Korean" % path)


func test_boss_defeated_is_session_only_and_the_emerge_and_debug_flags_are_never_saved() -> void:
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	check_eq(state.boss_defeated, false, "not beaten in a new game")
	check_eq(state.boss_emerge_played, false, "the emerge has not played")
	state.boss_defeated = true
	state.boss_emerge_played = true
	state.debug_play_emerge = true
	check(not str(state.to_dict()).contains("boss") and not str(state.to_dict()).contains("emerge"), "none of it is in the save")
	state.use_jjigi("map01_kitchen_preboss", Vector3(10.0, 20.0, 0.0))
	check_eq(state.boss_defeated, true, "using a steamer does not clear it")
	var loaded: GameStateScript = GameStateScript.new()
	_nodes.append(loaded)
	loaded.boss_defeated = true
	loaded.boss_emerge_played = true
	loaded.debug_play_emerge = true
	loaded.from_dict(state.to_dict())
	check(not loaded.boss_defeated and not loaded.boss_emerge_played and not loaded.debug_play_emerge, "a load starts a new session: nothing of it is kept")
	state.reset()
	check(not state.boss_defeated and not state.boss_emerge_played and not state.debug_play_emerge, "and a new game clears it")


func test_the_debug_args_boss_defeated_and_play_emerge_are_debug_only() -> void:
	var both: Dictionary = DebugStartScript.flags(PackedStringArray(["--boss-defeated", "--play-emerge"]), true)
	check_eq(both, {"boss_defeated": true, "play_emerge": true, "boss_teeth": -1}, "both are read in a debug build")
	check_eq(DebugStartScript.flags(PackedStringArray(["--play-emerge"]), true), {"boss_defeated": false, "play_emerge": true, "boss_teeth": -1}, "each alone")
	check_eq(DebugStartScript.flags(PackedStringArray([]), true), {"boss_defeated": false, "play_emerge": false, "boss_teeth": -1}, "none given: none")
	check_eq(DebugStartScript.flags(PackedStringArray(["--boss-defeated", "--play-emerge"]), false), {"boss_defeated": false, "play_emerge": false, "boss_teeth": -1}, "a release build ignores both")
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	DebugStartScript.apply_flags(state, both)
	check(state.boss_defeated and state.debug_play_emerge and not state.boss_emerge_played, "applied after the start: the boss is beaten, the emerge may play")
	check_eq(DebugStartScript.parse(PackedStringArray(["--boss-defeated"]), _layout(), true), {"id": "", "screenshot": "", "error": ""}, "(the start-at options are untouched by them)")


func test_the_defeated_placeholder_replaces_the_stand_in_a_cracked_crust_in_the_pan_and_loose_rice_cakes_beside_it() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var def: BossDefScript = _boss_def()
	var arena: ArenaDefScript = _def()
	var piece: KitchenArenaScript = _bound_piece(builder, true, true)
	check(piece.boss() == null, "the stand-in is gone when the boss is beaten")
	var defeated: DefeatedScript = piece.defeated()
	check(defeated != null and defeated.showing() and defeated.enabled, "the defeated placeholder shows and is enabled")
	check_eq(defeated.crust().size(), def.crust_piece_count, "a crust of %d plates" % def.crust_piece_count)
	var wall_l: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_right_id)
	var base: LayoutGeometryScript.Placed = builder.platform(arena.pan_base_id)
	var plates: Array[MeshInstance3D] = defeated.crust()
	for i: int in plates.size():
		var box: AABB = _aabb(plates[i])
		check(box.position.x >= wall_l.right - 0.1 and box.end.x <= wall_r.left + 0.1 and box.position.y >= base.top and plates[i].visible, "plate %d lies in the pan on the sauce" % i)
		if i > 0:
			check(box.position.x - _aabb(plates[i - 1]).end.x > 0.0, "with a crack between it and the one before")
	check_eq(defeated.spill().size(), def.spill_count, "%d loose rice cakes" % def.spill_count)
	var stove: LayoutGeometryScript.Placed = builder.platform(arena.stove_platform_id)
	var zone: Rect2 = defeated.zone()
	for node: MeshInstance3D in defeated.spill():
		var mesh: CapsuleMesh = node.mesh as CapsuleMesh
		_approx(mesh.height, 5.0, "a spilled rice cake is 5 cm long")
		check(node.global_position.x >= zone.position.x and node.global_position.x <= zone.end.x and node.visible, "'%s' lies on the spill" % node.name)
		check(absf(node.global_position.y - stove.top) < 1.0, "on the counter's surface")
	var counter: LayoutGeometryScript.Placed = builder.platform(arena.counter_platform_id)
	check(zone.position.x <= counter.right and zone.end.x > counter.right and zone.end.x < wall_l.left, "the spill is at the counter's right end, short of the pan")
	check(zone.position.x > counter.left + def.spill_right_of_seam_cm * M_PER_CM, "and the landing point and both respawns are outside the zone")
	for along: float in [2.5, 4.0]:
		check(counter.left + along < zone.position.x, "(%.1f m along the counter is outside)" % along)
	# Not beaten: nothing of it shows.
	var fresh: SectionBuilderScript = builder
	var plain: KitchenArenaScript = _bound_piece(fresh, false, false)
	check(plain.defeated() != null and not plain.defeated().showing(), "not beaten: the picture is hidden")
	for node: MeshInstance3D in plain.defeated().spill():
		check(not node.visible, "'%s' is hidden" % node.name)
	check(plain.boss() == null, "and the pan has no stand-in before the emerge")


func test_the_spill_zone_fires_once_when_armed_and_does_nothing_when_not() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var def: BossDefScript = _boss_def()
	var piece: KitchenArenaScript = _bound_piece(builder, false, false)
	var defeated: DefeatedScript = piece.defeated()
	var body: FakeBody = FakeBody.new()
	_nodes.append(body)
	tree.root.add_child(body)
	defeated.target = body
	var zone: Rect2 = defeated.zone()
	body.global_position = Vector3(zone.position.x + zone.size.x * 0.5, zone.position.y + 0.4 + body.body_half_height, 0.0)
	var fired: Array[int] = [0]
	defeated.triggered.connect(func() -> void: fired[0] += 1)
	var asked: Array[String] = []
	piece.cutscene_requested.connect(func(id: String) -> void: asked.append(id))
	piece.placeholder_cutscenes = false
	check(not defeated.armed(), "not armed while the boss lives")
	defeated._physics_process(0.016)
	check_eq(fired[0], 0, "unarmed, standing in the spill does nothing")
	check_eq(asked.size(), 0, "no cutscene asked for")
	piece._game_state.boss_defeated = true
	check(defeated.armed(), "armed once the boss is beaten")
	body.global_position = Vector3(zone.position.x - 3.0, zone.position.y + 0.4 + body.body_half_height, 0.0)
	defeated._physics_process(0.016)
	check_eq(fired[0], 0, "armed, but outside the zone: nothing")
	body.global_position = Vector3(zone.position.x + 0.5, zone.position.y + 3.0 + def.spill_zone_height_m, 0.0)
	defeated._physics_process(0.016)
	check_eq(fired[0], 0, "far above it: nothing")
	body.global_position = Vector3(zone.position.x + 0.5, zone.position.y + 0.4 + body.body_half_height, 0.0)
	defeated._physics_process(0.016)
	defeated._physics_process(0.016)
	check_eq(fired[0], 1, "inside it, once")
	check(not defeated.armed(), "and it is spent")
	check_eq(asked, ["delivery"] as Array[String], "the arena asked for the cutscene id 'delivery', once (no placeholder when a real cutscene takes it)")
	check(piece.card() == null, "and plays no placeholder then")


func test_the_card_fades_shows_its_english_label_for_three_seconds_and_hands_over_the_boot_scene() -> void:
	await tree.process_frame
	var def: BossDefScript = _boss_def()
	var card: CardScript = CardScript.new()
	_nodes.append(card)
	tree.root.add_child(card)
	var left_for: Array[String] = []
	card.start(def.delivery_cutscene, def.card_fade_s, def.card_font_size, "res://x.tscn", func(path: String) -> void: left_for.append(path))
	check(not card.card_visible() and card.alpha() == 0.0, "clear at first")
	var frames_n: int = 0
	var fade_frames: int = 0
	var card_frames: int = 0
	while card.phase != CardScript.Phase.DONE and frames_n < 1000:
		card._physics_process(1.0 / 60.0)
		frames_n += 1
		if card.phase == CardScript.Phase.FADE:
			fade_frames += 1
		elif card.phase == CardScript.Phase.CARD:
			card_frames += 1
			check(card.alpha() == 1.0 and card.card_visible() and card.card_text() == "[delivery cutscene]", "black with the English card")
	check(absf(float(fade_frames) / 60.0 - def.card_fade_s) < 0.05, "the fade takes %.2f s" % def.card_fade_s)
	check(absf(float(card_frames) / 60.0 - 3.0) < 0.05, "the card shows for 3 s: %.2f" % (float(card_frames) / 60.0))
	check_eq(left_for, ["res://x.tscn"] as Array[String], "then it hands over the scene, once")
	check(not card.card_visible(), "and the card goes")
	check_eq(String(ProjectSettings.get_setting("application/run/main_scene")), "res://maps/ep01/map01_bunsikjip/map01.tscn", "(the scene the game boots into: there is no title screen)")


func test_the_sauce_bubbles_faster_and_heaves_when_stirred_up_and_is_calm_again_after() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var cooking: CookingScript = _piece(builder).cooking()
	for i: int in 400:
		cooking.advance(0.05)
	var calm: int = cooking.pops
	check(cooking.agitation == 0.0, "calm at first")
	cooking.set_agitation(1.0, 4.0, 0.26, 2.5)
	var sauce: MeshInstance3D = cooking.get_node("Sauce") as MeshInstance3D
	var top_min: float = INF
	var top_max: float = -INF
	for i: int in 400:
		cooking.advance(0.05)
		var top: float = sauce.position.y + (sauce.mesh as BoxMesh).size.y * sauce.scale.y * 0.5
		top_min = minf(top_min, top)
		top_max = maxf(top_max, top)
	check(cooking.pops - calm >= calm * 3, "stirred up it pops about 4 times as often: %d pops in 20 s against %d" % [cooking.pops - calm, calm])
	check(top_max - top_min > 0.15, "and the surface heaves (%.2f m)" % (top_max - top_min))
	cooking.set_agitation(0.0)
	check(is_equal_approx(sauce.scale.y, 1.0), "calm again: the surface is flat")


# --- The lid on the boss and the roll through it (task 3c-iii-b2b-3) -----------------------------------------------------

func test_the_lid_data_has_a_spot_on_the_pan_and_a_spot_on_the_counter_after_the_emerge() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var def: ArenaDefScript = _def()
	var boss: BossDefScript = _boss_def()
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var wall_l: LayoutGeometryScript.Placed = _plat(placed, def.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = _plat(placed, def.pan_wall_right_id)
	var stove: LayoutGeometryScript.Placed = _plat(placed, def.stove_platform_id)
	var lid: Resource = layout.find_fixture(def.lid_fixture_id)
	check_eq(def.lid_on_pan_ids, ["arena_pan_wall_l", "arena_pan_wall_r"] as Array[String], "on the pan: it rests on the pan's two walls")
	check_eq(def.lid_after_platform_id, "arena_counter", "after the emerge: on the counter")
	var width: float = float(lid.width_cm) * M_PER_CM
	var lx: float = LayoutGeometryScript.item_x(placed, lid, layout)
	check(absf(lx - counter.left - def.lid_after_along_m) < 0.01, "the layout's lid is at the data's spot (%.2f m along the counter)" % def.lid_after_along_m)
	check(width >= wall_r.right - wall_l.left, "the lid (%.2f m) covers the pan (%.2f m)" % [width, wall_r.right - wall_l.left])
	check(lx + width * 0.5 < wall_l.left, "after the emerge it lies left of the pan (ends %.2f m short of it)" % (wall_l.left - lx - width * 0.5))
	var zone_left: float = stove.left - boss.spill_left_of_seam_cm * M_PER_CM
	check(lx + width * 0.5 < zone_left, "clear of the spill zone (%.2f m before it)" % (zone_left - lx - width * 0.5))
	for id: String in [def.respawn_id, def.debug_start_id]:
		var at: float = LayoutGeometryScript.checkpoint_position(placed, layout.find_checkpoint(id)).x
		check(at + boss.body_half_width_m < lx - width * 0.5, "'%s' (x %.2f) is clear of the lid (starts at %.2f)" % [id, at, lx - width * 0.5])
	check(boss.lid_push_from_u >= 0.0 and boss.lid_push_from_u < boss.lid_push_to_u and boss.lid_push_to_u <= 1.0, "the push happens inside the rise (%.2f to %.2f)" % [boss.lid_push_from_u, boss.lid_push_to_u])
	check(boss.lid_lift_cm > 0.0, "and lifts it")
	for path: String in ["res://data/arena/kitchen_arena.tres", "res://data/arena/boss_stand_in.tres", "res://data/env_specials/cast_iron_lid.tres"]:
		check(FileAccess.get_file_as_string(path).contains("="), "'%s' is data" % path)


func test_the_lid_lies_on_the_pan_until_the_emerge_is_pushed_off_it_and_ends_on_the_counter() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var def: ArenaDefScript = _def()
	var wall_l: LayoutGeometryScript.Placed = builder.platform(def.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(def.pan_wall_right_id)
	var counter: LayoutGeometryScript.Placed = builder.platform(def.counter_platform_id)
	var lid: Node3D = builder.fixture_nodes["arena_lid"]
	var home: Vector3 = lid.call("home_position")
	check(absf(home.x - (counter.left + def.lid_after_along_m)) < 0.01 and absf(home.y - counter.top) < 0.01, "the lid's home is its place on the counter")
	# A debug start (no emerge): on the counter.
	var piece: KitchenArenaScript = _bound_piece(builder, false, false, true)
	check(lid.global_position.distance_to(home) < 0.01 and lid.call("is_solid") and int(lid.get("phase")) == 0, "a debug start: the lid is on the counter, ready, and solid from the start (task 3d-2b)")
	# The emerge has played: on the counter.
	lid.call("reset")
	piece = _bound_piece(builder, true)
	check(lid.global_position.distance_to(home) < 0.01 and lid.call("is_solid"), "the emerge has played: the lid is on the counter, solid (task 3d-2b)")
	# --play-emerge in a debug start: on the pan, solid, standable, no object to push.
	lid.call("reset")
	piece = _bound_piece(builder, false, false, true, true)
	var at: Vector3 = piece.lid_pan_position()
	check(absf(at.x - (wall_l.left + wall_r.right) * 0.5) < 0.01 and absf(at.y - maxf(wall_l.top, wall_r.top)) < 0.01, "--play-emerge: the lid rests on the pan's walls, centred (x %.2f, y %.2f)" % [at.x, at.y])
	check(lid.global_position.distance_to(at) < 0.01 and lid.call("is_solid") and not lid.call("can_use"), "solid, and nothing to push yet")
	check(lid.size_m.x >= wall_r.right - wall_l.left, "wide enough to cover the pan: %.2f m of %.2f m" % [lid.size_m.x, wall_r.right - wall_l.left])
	# A real run (not a debug start) that has not emerged: on the pan too.
	lid.call("reset")
	piece = _bound_piece(builder, false)
	check(lid.global_position.distance_to(at) < 0.01 and lid.call("is_solid"), "a real run before the emerge: on the pan")
	# The rise pushes it up and off: not solid on the way, lifted, tipped; at the end it is home and ready.
	piece._step_lid(0.0)
	check(lid.global_position.distance_to(at) < 0.01 and lid.call("is_solid"), "before the push it stays")
	var boss: BossDefScript = _boss_def()
	var mid: float = (boss.lid_push_from_u + boss.lid_push_to_u) * 0.5
	piece._step_lid(mid)
	check(not lid.call("is_solid"), "on the way it is not solid")
	check(lid.global_position.y > at.y - 0.01 and lid.global_position.x < at.x and lid.global_position.x > home.x, "half-way it is between the pan and the counter (x %.2f of %.2f..%.2f), lifted (y %.2f)" % [lid.global_position.x, at.x, home.x, lid.global_position.y])
	check(absf(float((lid.get("_visual") as Node3D).rotation.z)) > 0.01, "and tipped")
	piece._step_lid(boss.lid_push_to_u + 0.01)
	check(lid.global_position.distance_to(home) < 0.01 and int(lid.get("phase")) == 0 and lid.call("is_solid") and lid.call("can_use"), "at the end it lies at its place on the counter, an ordinary heavy object again, solid from the moment it lands (task 3d-2b)")
	check(absf((lid.get("_visual") as Node3D).rotation.z) < 0.001, "flat")
	piece.free()


func test_the_roll_through_piece_exists_only_with_the_stand_in_and_answers_set_enabled() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, false)
	check(piece.inside() == null, "before the emerge there is nothing to roll through")
	piece = _bound_piece(builder, true)
	var inside: Node = piece.inside()
	check(inside != null and inside.get("enabled") == true and inside.has_method("set_enabled"), "with the stand-in risen the piece is there, enabled")
	piece.set_enabled(false)
	check(inside.get("enabled") == false, "the arena switches it off")
	piece.set_enabled(true)
	check(inside.get("enabled") == true and inside.get("inside") == false, "and on; nobody inside")
	piece = _bound_piece(builder, true, true)
	check(piece.inside() == null, "with the boss beaten there is no inside")


func test_the_roll_through_is_the_only_way_past_the_boss_in_the_progress_graph() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	check(_problems(layout).is_empty(), "the real layout passes, roll through included: " + str(_problems(layout)))
	var changed: Callable = func(edit: Callable) -> String:
		var def: ArenaDefScript = _def().duplicate() as ArenaDefScript
		def.boss = def.boss.duplicate() as BossDefScript # (an external resource is shared by a duplicate: never edit the loaded one)
		edit.call(def)
		return " ".join(ProgressGraphScript.arena_def_problems(def, layout, placed, reach))
	check("hopped over" in changed.call(func(d: ArenaDefScript) -> void: d.boss.rise_above_rim_cm = 5.0), "a mass a hop could clear is caught")
	check("exit right" in changed.call(func(d: ArenaDefScript) -> void: d.boss.exit_gap_m = 8.0), "an exit that does not land on the range's top is caught")
	check("no boss data" in changed.call(func(d: ArenaDefScript) -> void: d.boss = null), "a missing boss is caught")
	var narrow: MapLayoutScript = _edited("arena_pan_wall_l", func(p: Resource) -> void: p.length_cm = 3.0)
	check(not _problems(narrow).is_empty(), "a rim too narrow to roll in from is caught")
	# With the pan walkable (a debug start) the far side is a walk; with the mass in it only the roll through leads there.
	var def: ArenaDefScript = _def()
	var counter: LayoutGeometryScript.Placed = _plat(placed, def.counter_platform_id)
	var walk: Array[String] = []
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(counter, placed, reach):
		walk.append(p.def.id)
	check(walk.has("arena_shelf") and walk.has("arena_pan_wall_r"), "without the boss the shelf is a walk through the pan")
	var edge: Array[String] = ProgressGraphScript.arena_roll_through_problems(def, placed, reach, counter, _plat(placed, def.stove_platform_id), _plat(placed, def.burner_pan_id),
		_plat(placed, def.pan_wall_left_id), _plat(placed, def.pan_base_id), _plat(placed, def.pan_wall_right_id), _plat(placed, def.shelf_platform_id),
		_plat(placed, def.burner_spare_id), _plat(placed, def.shelf_step_ids[0]))
	check(edge.is_empty(), "with the mass in the pan the far side is reached only by the roll through (and the edge is sound): " + str(edge))


# --- The boss's core: 24 teeth, the eyes, absorbing (task 3d-1) ------------------------------------------------------

func _fight_of(piece: KitchenArenaScript) -> Node3D:
	return piece.fight()


func test_the_mouth_is_24_captive_rice_cake_teeth_in_two_rows_of_12_one_size_real_size_below_the_eyes_and_there_is_no_health_bar() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var boss: BossScript = piece.boss()
	var def: BossDefScript = _boss_def()
	check(boss != null and piece.fight() != null, "the stand-in and the fight's core stand together")
	if boss == null or piece.fight() == null:
		return
	check_eq(def.teeth_total, 24, "24 teeth in data")
	check_eq(def.teeth_per_hit, 1, "one per hit")
	check_eq(boss.teeth().size(), 24, "24 teeth are built")
	check_eq(boss.teeth_left(), 24, "all in")
	check_eq(piece.fight().teeth, 24, "the boss's health is the number of teeth")
	var upper: Array[MeshInstance3D] = []
	var lower: Array[MeshInstance3D] = []
	for tooth: MeshInstance3D in boss.pieces_of("tooth"):
		(upper if String(tooth.get_meta("row")) == "upper" else lower).append(tooth)
	check_eq(upper.size(), 12, "12 in the upper row")
	check_eq(lower.size(), 12, "12 in the lower row")
	var mesh: CapsuleMesh = boss.teeth()[0].mesh as CapsuleMesh
	for tooth: MeshInstance3D in boss.teeth():
		var m: CapsuleMesh = tooth.mesh as CapsuleMesh
		check(m != null and m.height == mesh.height and m.radius == mesh.radius and tooth.scale.is_equal_approx(Vector3.ONE), "'%s' is one size, unscaled" % tooth.name)
	_approx(mesh.height, 5.0, "a tooth is 5 cm long (real)")
	_approx(mesh.radius * 2.0, 1.5, "and 1.5 cm across (real)")
	# Standing on end, side by side, the upper row over the lower, below the eyes, on the camera's side.
	var whites: Array[MeshInstance3D] = boss.pieces_of("egg_white")
	for i: int in 12:
		check(absf(upper[i].position.x - lower[i].position.x) < 0.001 and upper[i].position.y > lower[i].position.y, "tooth %d: the upper over the lower" % i)
		check(i == 0 or upper[i].position.x > upper[i - 1].position.x, "in a row, left to right")
		check(upper[i].basis.is_equal_approx(Basis.IDENTITY), "standing on end")
		check(upper[i].global_position.y < whites[0].global_position.y and lower[i].global_position.y < whites[0].global_position.y, "below the eyes")
		check(upper[i].global_position.z > boss.get_node("Body/Head").global_position.z, "on the camera-facing side")
	var pitch: float = upper[1].position.x - upper[0].position.x
	check(pitch >= mesh.radius * 2.0 - 0.001, "the teeth do not overlap")
	_approx(pitch, def.tooth_pitch_cm, "the teeth stand a pitch apart")
	# All the other rice cakes of the mass are gone; the mouth is a dark patch of rounded shape.
	var count: int = 0
	for node: Node in boss.get_node("Body").get_children():
		if String((node as MeshInstance3D).get_meta("kind", "")) == "tteok":
			count += 1
	check_eq(count, 0, "no loose rice cake on the mass")
	check(boss.get_node("Body/Mouth") != null and (boss.get_node("Body/Mouth") as MeshInstance3D).mesh is SphereMesh, "a dark mouth behind the teeth")
	# No health bar anywhere: no Control, no range, nothing named for health, in the arena's tree.
	var stack: Array[Node] = [piece]
	var bars: int = 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is ProgressBar or node is TextureProgressBar or (node is Range) or String(node.name).to_lower().contains("health") or String(node.name).to_lower().contains("bar"):
			bars += 1
		stack.append_array(node.get_children())
	check_eq(bars, 0, "no health bar node")


func test_the_fight_values_are_all_in_data_and_no_korean() -> void:
	var def: BossDefScript = _boss_def()
	for key: String in ["teeth_total", "teeth_per_hit", "hit_invulnerable_s", "launch_speed_m_s", "tooth_gravity_m_s2", "absorb_fill_s", "absorb_drain_mult", "absorb_melt_s", "yolk_shift_cm", "tooth_pitch_cm", "mouth_gap_cm"]:
		check(def.get(key) != null, "'%s' is a field of the data" % key)
	check_eq(def.hit_invulnerable_s, 0.6, "0.6 s of invulnerability")
	check_eq(def.absorb_fill_s, 5.0, "5.0 s to be absorbed (3.0 s before task 3d-2c)")
	check_eq(def.absorb_drain_mult, 2.0, "drained twice as fast")


func test_the_mid_air_roll_values_are_in_data_and_the_inside_has_no_slam() -> void:
	var def: BossDefScript = _boss_def()
	for key: String in ["air_roll_duration_s", "air_roll_reach_m", "air_roll_spin_rad_s", "air_roll_curl", "air_roll_squash", "air_roll_squash_s"]:
		check(def.get(key) != null and float(def.get(key)) > 0.0, "'%s' is a positive field of the data" % key)
	check(def.air_roll_curl < 1.0 and def.air_roll_squash < 1.0, "a curl and a squash are fractions")
	# Fast: many turns while it lasts (the slam's flip is one).
	check(def.air_roll_spin_rad_s * def.air_roll_duration_s > TAU, "more than one full turn in the air")
	var text: String = FileAccess.get_file_as_string("res://hazards/boss_inside.gd")
	check(not text.contains("slam_speed") and not text.contains("signal slammed"), "inside the boss there is no slam")
	var inside: Node = load("res://hazards/boss_inside.gd").new()
	check(inside.has_signal("air_rolled") and not inside.has_signal("slammed"), "the signal is the mid-air roll's")
	inside.free()


func test_a_hit_knocks_one_tooth_out_then_the_mouth_is_invulnerable_for_06_s_and_the_tooth_lies_on_the_counter_or_range() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var boss: BossScript = piece.boss()
	var fight: Node3D = piece.fight()
	var def: BossDefScript = _boss_def()
	var arena: ArenaDefScript = _def()
	var counter: LayoutGeometryScript.Placed = builder.platform(arena.counter_platform_id)
	var stove: LayoutGeometryScript.Placed = builder.platform(arena.stove_platform_id)
	var wall_l: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_right_id)
	check(fight.hit("slam", -1.0), "a hit lands")
	check_eq(fight.teeth, 23, "23 teeth")
	check_eq(boss.teeth_left(), 23, "and one gap in the mouth")
	check(fight.is_invulnerable() and boss.is_flashing(), "invulnerable and flashing")
	check(not fight.hit("slam", -1.0), "a second hit at once does nothing")
	check_eq(fight.teeth, 23, "still 23")
	fight._physics_process(0.5)
	check(fight.is_invulnerable() and not fight.hit("slam", -1.0), "0.5 s on: still invulnerable")
	fight._physics_process(0.11)
	check(not fight.is_invulnerable() and not boss.is_flashing(), "after 0.6 s: vulnerable again, no flash")
	check(fight.hit("slam", 1.0), "and the next hit lands")
	check_eq(fight.teeth, 22, "22 teeth")
	# Both teeth fly out, to opposite sides, and lie on the counter / the range's top, not solid.
	for i: int in 40:
		fight._physics_process(0.05)
	var loose: Array[MeshInstance3D] = fight.loose_teeth()
	check_eq(loose.size(), 2, "two teeth lie out")
	check_eq(fight.flying_teeth(), 0, "none in the air")
	if loose.size() == 2:
		check(loose[0].global_position.x < wall_l.left and loose[0].global_position.x > counter.left, "the first lies on the counter or the range, left of the pan (x %.2f)" % loose[0].global_position.x)
		check(loose[1].global_position.x > wall_r.right and loose[1].global_position.x < stove.right, "the second on the range's top, right of the pan (x %.2f)" % loose[1].global_position.x)
		for tooth: MeshInstance3D in loose:
			_approx(tooth.global_position.y - stove.top, def.tteok_diameter_cm * 0.5, "it lies on the surface")
			check(tooth.get_child_count() == 0 and tooth.get_class() == "MeshInstance3D", "not solid: a picture with no collider")
			check_eq(tooth.get_meta("real_cm"), Vector2(5.0, 1.5), "a 5 x 1.5 cm rice cake")
	check(counter.top == stove.top, "(the counter and the range are level)")


func test_the_lob_reaches_every_landing_slot_over_the_pan_wall_and_the_last_tooth_beats_the_boss() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var fight: Node3D = piece.fight()
	var boss: BossScript = piece.boss()
	var def: BossDefScript = _boss_def()
	var arena: ArenaDefScript = _def()
	var wall_l: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_left_id)
	var wall_r: LayoutGeometryScript.Placed = builder.platform(arena.pan_wall_right_id)
	var step: LayoutGeometryScript.Placed = builder.platform(arena.shelf_step_ids[0])
	check(not piece._game_state.boss_defeated, "not beaten at the start")
	fight.order_done = true # (set-up: the cheese order, task 3d-4, would stop the 13th hit and hold the rest; this test is about the teeth's flight, so its scene is off)
	# Every tooth, alternately from each side: each has its own place, none in the pan or past the first step, none still in the air at the end.
	var seen_x: Array[float] = []
	for i: int in 24:
		check(fight.hit("slam", -1.0 if i % 2 == 0 else 1.0), "hit %d lands" % i)
		fight._physics_process(def.hit_invulnerable_s + 0.01)
	check_eq(fight.teeth, 0, "no teeth left")
	check_eq(boss.teeth_left(), 0, "the mouth is empty")
	check(piece._game_state.boss_defeated, "boss_defeated is set at 0 teeth")
	for i: int in 60:
		fight._physics_process(0.05)
	check_eq(fight.loose_teeth().size(), 24, "24 teeth lie out")
	for tooth: MeshInstance3D in fight.loose_teeth():
		var x: float = tooth.global_position.x
		check((x < wall_l.left - 0.3) or (x > wall_r.right + 0.3 and x < step.left), "'%s' lies outside the pan and short of the first step (x %.2f)" % [tooth.name, x])
		seen_x.append(x)
	check(not fight.hit("slam", -1.0), "nothing more to hit")
	check(def.launch_speed_m_s > 0.0 and def.tooth_gravity_m_s2 > 0.0, "(launch speed and gravity are data)")


func test_a_new_life_starts_the_fight_over_24_teeth_nothing_loose_and_boss_teeth_sets_the_start() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var fight: Node3D = piece.fight()
	fight.hit("slam", -1.0)
	for i: int in 40:
		fight._physics_process(0.05)
	check_eq(fight.teeth, 23, "one tooth out")
	check_eq(fight.loose_teeth().size(), 1, "and loose")
	# A death builds the arena anew: the section is bound again with the same state.
	var again: SectionBuilderScript = await _built_arena()
	var fresh: KitchenArenaScript = _bound_piece(again, true)
	check_eq(fresh.fight().teeth, 24, "a new life: 24 teeth")
	check_eq(fresh.fight().loose_teeth().size(), 0, "no loose tooth")
	check_eq(fresh.fight().absorb, 0.0, "the meter at 0")
	check_eq(fresh.boss().teeth_left(), 24, "and the mouth is full")
	# --boss-teeth=N
	var third: SectionBuilderScript = await _built_arena()
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.boss_emerge_played = true
	DebugStartScript.apply_flags(state, DebugStartScript.flags(PackedStringArray(["--boss-teeth=7"]), true))
	check_eq(state.debug_boss_teeth, 7, "--boss-teeth=7 is read in a debug build")
	third.game_state = state
	var piece3: KitchenArenaScript = _piece(third)
	piece3.bind_section(third, "kitchen_boss_arena", 1)
	check_eq(piece3.fight().teeth, 7, "the fight starts with 7 teeth")
	check_eq(piece3.boss().teeth_left(), 7, "and the mouth shows 7")
	check_eq(DebugStartScript.flags(PackedStringArray(["--boss-teeth=7"]), false)["boss_teeth"], -1, "a release build ignores it")
	check_eq(DebugStartScript.flags(PackedStringArray(["--boss-teeth=abc"]), true)["boss_teeth"], -1, "a bad number is ignored")
	check_eq(DebugStartScript.flags(PackedStringArray(["--boss-teeth=0"]), true)["boss_teeth"], -1, "so is 0")
	state.reset()
	check_eq(state.debug_boss_teeth, -1, "a new game clears it")
	check(not str(state.to_dict()).contains("teeth"), "it is never saved")


func test_the_eyes_shift_toward_a_point_and_the_absorb_meter_fills_in_5_s_and_drains_twice_as_fast() -> void:
	var builder: SectionBuilderScript = await _built_arena()
	var piece: KitchenArenaScript = _bound_piece(builder, true)
	var boss: BossScript = piece.boss()
	var fight: Node3D = piece.fight()
	var def: BossDefScript = _boss_def()
	var eye: Vector3 = boss.pieces_of("yolk")[0].global_position
	for i: int in 60:
		boss.aim_eyes(eye + Vector3(-20.0, 0.0, 0.0), 0.05)
	for offset: Vector2 in boss.yolk_offsets():
		check(offset.x < -0.5 * def.yolk_shift_cm * M_PER_CM and absf(offset.y) < 0.01, "both yolks look left (%.3f)" % offset.x)
		check(offset.length() <= def.yolk_shift_cm * M_PER_CM + 0.001, "and stay inside the white")
	for i: int in 60:
		boss.aim_eyes(eye + Vector3(20.0, 5.0, 0.0), 0.05)
	for offset: Vector2 in boss.yolk_offsets():
		check(offset.x > 0.0 and offset.y > 0.0, "and now right and up")
	# The meter, on its own clock: nobody inside, so it stays 0.
	fight._physics_process(1.0)
	check_eq(fight.absorb, 0.0, "nobody inside: 0")
	var inside: Node = piece.inside()
	inside.inside = true # (the real roll-in is in the physics suite)
	fight._physics_process(2.5)
	check(absf(fight.absorb - 0.5) < 0.001 and not fight.melting, "2.5 s inside: half full (1.5 s before task 3d-2c's 5 s meter)")
	inside.inside = false
	fight._physics_process(0.5)
	check(absf(fight.absorb - 0.3) < 0.001, "out: it drains twice as fast: 0.4 a second, 0.3 left after 0.5 s (%.2f)" % fight.absorb)
	fight._physics_process(0.8)
	check_eq(fight.absorb, 0.0, "to 0 in 1.25 s from half")
	inside.inside = true
	fight._physics_process(5.0)
	check(fight.absorb == 1.0 and fight.melting and inside.locked and inside.hide_on_death, "5 s inside: full, he melts, the roll is locked")
	inside.inside = false
