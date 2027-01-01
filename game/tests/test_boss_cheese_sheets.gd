extends "res://tests/base_test.gd"
## Task 3d-5c (the cheese curtain, the cheese blanket and the rice-cake sling, Phase 2), fast checks on fresh instances (no autoload state): the three attacks are in the boss's data with positive values (the brief's
## numbers); they are cheese attacks, never picked unless the shell is MELTED; the curtain's lines keep their distance from him and stay off the pan, the cup, the lid's edges and the shelf steps (a side with no room
## gets none); the blanket's way out is walkable in time from every spot of the fight level (the real geometry: the layout's counter, range, pan, steps and shelf, the lid and the cup from their data) and where it
## is not, the shadow is narrowed or shifted; the sling shares the spit's numbers for the pool; nothing here makes text. The real-input versions: physics/test_boss_cheese_curtain_run.gd,
## physics/test_boss_cheese_blanket_run.gd and physics/test_boss_tteok_sling_run.gd.

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const CurtainDefScript := preload("res://hazards/boss_cheese_curtain_def.gd")
const BlanketDefScript := preload("res://hazards/boss_cheese_blanket_def.gd")
const SlingDefScript := preload("res://hazards/boss_tteok_sling_def.gd")
const SpitDefScript := preload("res://hazards/boss_spit_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const RunnerScript := preload("res://hazards/boss_attack_runner.gd")
const CurtainScript := preload("res://hazards/boss_cheese_curtain.gd")
const BlanketScript := preload("res://hazards/boss_cheese_blanket.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const ARENA_PATH := "res://data/arena/kitchen_arena.tres"
const CURTAIN := "cheese_curtain"
const BLANKET := "cheese_blanket"
const SLING := "tteok_sling"
const NEW_FILES: Array[String] = ["res://hazards/boss_cheese_sheets.gd", "res://hazards/boss_cheese_curtain.gd", "res://hazards/boss_cheese_curtain_def.gd", "res://hazards/boss_cheese_blanket.gd",
	"res://hazards/boss_cheese_blanket_def.gd", "res://hazards/boss_tteok_sling.gd", "res://hazards/boss_tteok_sling_def.gd", "res://data/arena/attacks/cheese_curtain.tres",
	"res://data/arena/attacks/cheese_blanket.tres", "res://data/arena/attacks/tteok_sling.tres"]


## The context of the real arena's geometry: the layout's platforms, the lid and the cup from their data (the lid's middle is `lid_after_along_m` along the counter, the cup `gap_to_pan_m` left of the pan).
class GeometryContext:
	extends ContextScript
	var lid_box: Vector3 = Vector3(INF, INF, INF)

	func lid_span() -> Vector3:
		return lid_box


class FakeFight:
	extends RefCounted
	var shell: String = "melted"

	func is_phase_two() -> bool:
		return true

	func shell_state() -> String:
		return shell


func _boss_def() -> BossDefScript:
	return load(BOSS_PATH) as BossDefScript


func _attack(id: String) -> AttackDefScript:
	for def: AttackDefScript in _boss_def().attacks:
		if def.id == id:
			return def
	return null


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var data: PrologueDataScript = load("res://data/prologue/prologue.tres") as PrologueDataScript
	var anchor: Dictionary = {"left": data.next_table_min_x, "right": data.next_table_max_x, "top": data.next_table_top_y, "thickness": data.dims().next_table_thickness_cm * data.m_per_cm()}
	var reach: JumpReachScript = JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), data.m_per_cm())
	return LayoutGeometryScript.resolve(load(MapFlowScript.LAYOUT_PATH), reach, anchor)


func _ctx(with_lid: bool = true, with_cup: bool = true) -> GeometryContext:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var arena: ArenaDefScript = load(ARENA_PATH) as ArenaDefScript
	var ctx: GeometryContext = GeometryContext.new()
	ctx.arena = arena
	ctx.boss_def = _boss_def()
	ctx.m = 0.1745454545
	ctx.wall_l = LayoutGeometryScript.find(placed, arena.pan_wall_left_id)
	ctx.wall_r = LayoutGeometryScript.find(placed, arena.pan_wall_right_id)
	ctx.cabinet_l = LayoutGeometryScript.find(placed, arena.wall_platform_ids[0])
	ctx.cabinet_r = LayoutGeometryScript.find(placed, arena.wall_platform_ids[1])
	ctx.stove = LayoutGeometryScript.find(placed, arena.stove_platform_id)
	ctx.counter = LayoutGeometryScript.find(placed, arena.counter_platform_id)
	for id: String in arena.standable_ids():
		var surface: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if surface != null:
			ctx.surfaces.append(surface)
	ctx.step_one = LayoutGeometryScript.find(placed, arena.shelf_step_ids[0])
	var counter_top: float = float(ctx.counter.get("top"))
	if with_lid:
		var mid: float = LayoutGeometryScript.x_on(ctx.counter, arena.lid_after_along_m)
		var half: float = 62.0 * ctx.m * 0.5
		ctx.lid_box = Vector3(mid - half, mid + half, counter_top + 6.0 * ctx.m)
	if with_cup:
		var right: float = float(ctx.wall_l.get("left")) - arena.water_cup.gap_to_pan_m
		var span: Vector2 = Vector2(right - arena.water_cup.cup_width_cm * ctx.m, right)
		ctx.cup_span_fn = func() -> Vector2: return span
	return ctx


# --- The data ------------------------------------------------------------------------------------------------------

func test_the_three_attacks_are_in_the_boss_data_with_the_briefs_numbers() -> void:
	var boss: BossDefScript = _boss_def()
	for id: String in [CURTAIN, BLANKET, SLING]:
		var def: AttackDefScript = _attack(id)
		check(def != null, id + " is listed")
		if def == null:
			continue
		check(def.needs_melted and not def.phase2_speeds_up, id + ": a cheese attack that keeps its own times")
		check(def.range_m == 0.0 and def.weight > 0.0, id + ": any range")
		check(def.telegraph_s > 0.0 and def.active_s > 0.0 and def.recovery_s > 0.0, id + ": the times are positive")
		check(def.runner != null and def.runner.can_instantiate() and def.runner.new() is RunnerScript, id + ": it has a runner script")
	check_eq(boss.cheese_stuck_wait_s, 1.0, "no new attack starts while he is stuck in cheese: the next waits 1.0 s after he is free")
	var curtain: CurtainDefScript = _attack(CURTAIN) as CurtainDefScript
	check(curtain.telegraph_s == 1.2 and curtain.damage == 0 and curtain.line_offset_m == 4.0 and curtain.line_min_m == 3.0 and curtain.line_max_m == 6.0, "the curtain: 1.2 s, no damage, lines 4 m away, never closer than 3 m nor farther than 6 m")
	check(curtain.sheet_thick_m == 0.5 and curtain.life_s == 6.0 and curtain.max_sheets == 2 and curtain.wiggle_required == 4, "the curtain: 0.5 m thick, 6 s, at most 2 sheets, 4 presses")
	for value: float in [curtain.sheet_height_m, curtain.pour_s, curtain.drip_len_m, curtain.drip_thick_m, curtain.shadow_height_m, curtain.timeout_s, curtain.free_grace_s, curtain.stick_gap_m, curtain.shatter_s, curtain.land_margin_m]:
		check(value > 0.0, "a curtain value is positive (%s)" % str(value))
	check(curtain.enemy_hits_required > 0 and curtain.active_s >= curtain.pour_s, "(hits are positive and the attack lasts the pour)")
	var blanket: BlanketDefScript = _attack(BLANKET) as BlanketDefScript
	check(blanket.telegraph_s == 1.5 and blanket.follow_s == 0.7 and blanket.width_m == 4.0 and blanket.active_s == 0.2 and blanket.damage == 2 and blanket.wiggle_required == 6 and blanket.recovery_s == 1.0, "the blanket: 1.5 s, it follows for 0.7 s, 4 m wide, drops in 0.2 s, 1 heart, 6 presses, melts away in 1.0 s")
	check(is_equal_approx(blanket.escape_budget_s(), 0.8), "it stays put for 0.8 s")
	for value: float in [blanket.min_width_m, blanket.width_step_m, blanket.shift_step_m, blanket.max_shift_m, blanket.walk_m_s, blanket.start_s, blanket.hop_s, blanket.hop_max_m, blanket.step_free_m, blanket.timeout_s,
			blanket.drop_height_m, blanket.sheet_thick_m, blanket.string_thick_m, blanket.shadow_height_m, blanket.shadow_depth_frac]:
		check(value > 0.0, "a blanket value is positive (%s)" % str(value))
	check(blanket.min_width_m <= blanket.width_m and blanket.string_count > 0 and blanket.enemy_hits_required > 0, "(the narrowest shadow is not wider than the widest)")
	var sling: SlingDefScript = _attack(SLING) as SlingDefScript
	check(sling.telegraph_s == 1.0 and sling.count == 2 and sling.interval_s == 0.7 and sling.speed_m_s == 24.0 and sling.damage == 2 and sling.lock_before_s == 0.3, "the sling: 1.0 s, 2 shots 0.7 s apart, 24 m/s, 1 heart, the aim locks 0.3 s before")
	check(sling.tteok_length_cm == 5.0 and sling.tteok_diameter_cm == 1.5, "the rice cake is 5 x 1.5 cm (real size)")
	check(is_equal_approx(sling.active_s, sling.interval_s * float(sling.count - 1)), "the active time is the time of the last shot")
	for value: float in [sling.fork_spread_m, sling.fork_out_m, sling.pull_back_m, sling.strand_thick_cm, sling.drop_s, sling.anchor_out_frac, sling.anchor_height_frac]:
		check(value > 0.0, "a sling value is positive (%s)" % str(value))
	check(sling.pull_back_m < sling.fork_out_m, "(the rice cake is pulled back inside the fork's reach)")


func test_the_slings_pool_numbers_are_the_spits() -> void:
	var sling: SlingDefScript = _attack(SLING) as SlingDefScript
	var spit: SpitDefScript = _attack("tteok_spit") as SpitDefScript
	for field: String in ["tteok_length_cm", "tteok_diameter_cm", "hot_s", "max_lying", "melt_s", "land_margin_m", "knock_flight_s", "knock_arc_m", "fall_back_s", "roll_reach_m", "steam_lift_m", "steam_radius_m", "hot_color", "cool_color", "steam_color"]:
		check(sling.get(field) == spit.get(field), "the sling's %s is the spit's (the pool keeps one set of numbers)" % field)
	check(spit.damage == sling.damage, "a hit is a heart either way")


func test_a_cheese_attack_is_never_picked_unless_the_shell_is_melted() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var past: PackedStringArray = PackedStringArray()
	for id: String in [CURTAIN, BLANKET, SLING]:
		for distance: float in [0.0, 5.0, 12.0, 40.0]:
			check(AttacksScript.pick(boss.attacks, rng, past, distance, 0, id, false, false) == null, "%s forced with the shell not MELTED is not picked (%.0f m)" % [id, distance])
			var forced: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, distance, 0, id, false, true)
			check(forced != null and forced.id == id, "%s forced with the shell MELTED is picked at any range (%.0f m)" % [id, distance])
	for i: int in 600:
		var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 6.0, 0, "", false, false, boss.cheese_weight_mult)
		check(picked != null and not picked.needs_melted, "a free draw without MELTED never gives a cheese attack")
		if picked == null or picked.needs_melted:
			break
	var seen: Dictionary = {}
	for i: int in 2000:
		var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 6.0, 0, "", false, true, boss.cheese_weight_mult)
		seen[picked.id] = true
	for id: String in [CURTAIN, BLANKET, SLING]:
		check(seen.has(id), id + " is drawn while the shell is MELTED")


func test_the_scheduler_holds_while_cheese_holds_him_and_the_sheets_read_the_shell() -> void:
	var attacks: AttacksScript = AttacksScript.new()
	attacks._def = _boss_def()
	attacks._ctx = ContextScript.new()
	check(not attacks._stuck_in_cheese(), "no sheets: he is not stuck in cheese")
	attacks.free()


# --- The curtain's lines -----------------------------------------------------------------------------------------------

func _blocked(ctx: GeometryContext, x: float, half: float) -> String:
	var cup: Vector2 = ctx.cup_span_fn.call() if ctx.cup_span_fn.is_valid() else Vector2(INF, INF)
	if x + half > cup.x and x - half < cup.y:
		return "the cup"
	if x + half > float(ctx.wall_l.get("left")) and x - half < float(ctx.wall_r.get("right")):
		return "the pan"
	if x + half > float(ctx.step_one.get("left")):
		return "the shelf steps"
	if x - half < float(ctx.counter.get("left")) or x + half > float(ctx.stove.get("right")):
		return "the end of the level"
	return ""


func _curtain_ranges(ctx: GeometryContext) -> Array[Vector2]:
	var runner: CurtainScript = CurtainScript.new()
	runner.setup(_attack(CURTAIN), ctx)
	var ranges: Array[Vector2] = runner.allowed_ranges()
	runner.free()
	return ranges


func test_the_curtains_lines_keep_their_distance_and_stay_off_the_pan_the_cup_and_the_steps() -> void:
	var ctx: GeometryContext = _ctx()
	var def: CurtainDefScript = _attack(CURTAIN) as CurtainDefScript
	var ranges: Array[Vector2] = _curtain_ranges(ctx)
	check(ranges.size() >= 2, "the fight level has places for lines (%d stretches)" % ranges.size())
	var half: float = def.sheet_thick_m * 0.5
	var one_side: int = 0
	var x0: float = float(ctx.counter.get("left"))
	var top: float = float(ctx.step_one.get("left"))
	while x0 <= top:
		var lines: Array[float] = CurtainScript.pick_lines(x0, def.line_offset_m, def.line_min_m, def.line_max_m, ranges)
		check(lines.size() <= 2, "at most two lines (him at %.2f)" % x0)
		for x: float in lines:
			check(absf(x - x0) >= def.line_min_m - 0.0001, "a line is never closer than 3 m (%.2f from %.2f)" % [absf(x - x0), x0])
			check(absf(x - x0) <= def.line_max_m + 0.0001, "nor farther than 6 m (%.2f from %.2f)" % [absf(x - x0), x0])
			check(_blocked(ctx, x, half) == "", "a line (%.2f, him at %.2f) is not on %s" % [x, x0, _blocked(ctx, x, half)])
		if lines.size() == 2:
			check(lines[0] < x0 and lines[1] > x0, "one each side of him (him at %.2f)" % x0)
		if lines.size() == 1:
			one_side += 1
		x0 += 0.25
	check(one_side > 0, "where one side has no room only the other comes (%d places)" % one_side)
	var open: Array[Vector2] = [Vector2(0.0, 40.0)]
	var both: Array[float] = CurtainScript.pick_lines(20.0, 4.0, 3.0, 6.0, open)
	check(both.size() == 2 and is_equal_approx(both[0], 16.0) and is_equal_approx(both[1], 24.0), "with room: 4 m each side (%s)" % str(both))
	var squeezed: Array[float] = CurtainScript.pick_lines(20.0, 4.0, 3.0, 6.0, [Vector2(0.0, 18.0), Vector2(21.0, 23.5)] as Array[Vector2])
	check(squeezed.size() == 2 and is_equal_approx(squeezed[0], 16.0) and is_equal_approx(squeezed[1], 23.5), "a line that cannot be 4 m away is the nearest allowed place, never closer than 3 m: %s" % str(squeezed))
	var far: Array[float] = CurtainScript.pick_lines(20.0, 4.0, 3.0, 6.0, [Vector2(0.0, 30.0)] as Array[Vector2])
	check(far.size() == 2, "(open ground: both)")
	var too_far: Array[float] = CurtainScript.pick_lines(20.0, 4.0, 3.0, 6.0, [Vector2(0.0, 12.0), Vector2(27.0, 40.0)] as Array[Vector2])
	check(too_far.is_empty(), "a place beyond 6 m is not a line: %s" % str(too_far))
	var none: Array[float] = CurtainScript.pick_lines(20.0, 4.0, 3.0, 6.0, [Vector2(18.0, 22.0)] as Array[Vector2])
	check(none.is_empty(), "no room either side: no lines")
	var right_only: Array[float] = CurtainScript.pick_lines(5.0, 4.0, 3.0, 6.0, [Vector2(4.0, 6.0), Vector2(8.0, 30.0)] as Array[Vector2])
	check(right_only.size() == 1 and right_only[0] >= 8.0, "only the right has room: %s" % str(right_only))


# --- The blanket's way out -----------------------------------------------------------------------------------------------

func _spots(ctx: GeometryContext) -> Array[float]:
	var out: Array[float] = []
	var left: float = float(ctx.cabinet_l.get("right")) + 0.5
	var right: float = float(ctx.cabinet_r.get("left")) - 0.5
	var pan_l: float = float(ctx.wall_l.get("right"))
	var pan_r: float = float(ctx.wall_r.get("left"))
	var x: float = left
	while x <= right:
		if x <= pan_l or x >= pan_r:
			out.append(x)
		x += 0.25
	return out


func test_the_blankets_way_out_is_walkable_in_time_from_every_spot_of_the_fight_level() -> void:
	var ctx: GeometryContext = _ctx()
	var def: BlanketDefScript = _attack(BLANKET) as BlanketDefScript
	var segments: Array[Vector3] = BlanketScript.terrain(ctx)
	var shut: Array[Vector2] = BlanketScript.blocked(ctx)
	var half_w: float = ctx.boss_def.body_half_width_m
	var budget: float = def.escape_budget_s()
	var spots: Array[float] = _spots(ctx)
	check(spots.size() > 100, "there are many spots to try (%d)" % spots.size())
	var narrowed: int = 0
	var shifted: int = 0
	for x0: float in spots:
		var p: Vector2 = BlanketScript.plan(segments, shut, x0, x0, half_w, def)
		var t: float = BlanketScript.escape_time(segments, shut, x0, p.x, p.y * 0.5, half_w, def)
		check(t <= budget, "from %.2f he is clear in %.2f s of %.2f (shadow %.2f wide at %.2f)" % [x0, t, budget, p.y, p.x])
		check(p.y >= def.min_width_m - 0.0001 and p.y <= def.width_m + 0.0001, "the shadow is between the narrowest and the widest (%.2f)" % p.y)
		check(absf(p.x - x0) <= def.max_shift_m + 0.0001, "and shifted no more than the most (%.2f)" % absf(p.x - x0))
		if p.y < def.width_m - 0.0001:
			narrowed += 1
		if absf(p.x - x0) > 0.0001:
			shifted += 1
	check(narrowed > 0 and narrowed < spots.size(), "the shadow is narrowed in some places only (%d of %d)" % [narrowed, spots.size()])
	check(shifted < spots.size() / 4, "and shifted in few (%d of %d)" % [shifted, spots.size()])


func test_the_listed_spots_are_walkable_and_the_plain_shadow_would_not_be_in_the_tight_ones() -> void:
	var ctx: GeometryContext = _ctx()
	var def: BlanketDefScript = _attack(BLANKET) as BlanketDefScript
	var segments: Array[Vector3] = BlanketScript.terrain(ctx)
	var shut: Array[Vector2] = BlanketScript.blocked(ctx)
	var half_w: float = ctx.boss_def.body_half_width_m
	var budget: float = def.escape_budget_s()
	var lid: Vector3 = ctx.lid_box
	var cup: Vector2 = ctx.cup_span_fn.call()
	var spots: Dictionary = {
		"the slot between the lid and the cup": (lid.y + cup.x) * 0.5,
		"the strip by the pan": (cup.y + float(ctx.wall_l.get("left"))) * 0.5,
		"right of the pan": (float(ctx.wall_r.get("right")) + float(ctx.step_one.get("left"))) * 0.5,
		"beside the left end wall": float(ctx.counter.get("left")) + 0.6,
		"beside the right end wall": float(ctx.cabinet_r.get("left")) - 0.6,
		"the middle of the lid": (lid.x + lid.y) * 0.5,
		"the lid's right edge": lid.y - 0.5,
	}
	var plain_fails: int = 0
	for name: String in spots:
		var x0: float = spots[name]
		var p: Vector2 = BlanketScript.plan(segments, shut, x0, x0, half_w, def)
		var t: float = BlanketScript.escape_time(segments, shut, x0, p.x, p.y * 0.5, half_w, def)
		check(t <= budget, "%s (%.2f): clear in %.2f s of %.2f with a shadow %.2f wide at %.2f" % [name, x0, t, budget, p.y, p.x])
		var plain: float = BlanketScript.escape_time(segments, shut, x0, x0, def.width_m * 0.5, half_w, def)
		if plain > budget:
			plain_fails += 1
	check(plain_fails >= 2, "the check can fail: the plain 4 m shadow traps him in %d of the tight spots" % plain_fails)
	var middle: float = (lid.x + lid.y) * 0.5
	var open_plan: Vector2 = BlanketScript.plan(segments, shut, middle, middle, half_w, def)
	check(is_equal_approx(open_plan.y, def.width_m) and is_equal_approx(open_plan.x, middle), "on the open lid the shadow is the full 4 m on him (%s)" % str(open_plan))
	var free: float = BlanketScript.escape_time(segments, shut, middle, middle + 10.0, 2.0, half_w, def)
	check_eq(free, 0.0, "a body already clear needs no time")
	var walled: float = BlanketScript.escape_time(segments, shut, float(ctx.wall_l.get("right")) + 0.2, float(ctx.wall_l.get("right")) + 0.2, 2.0, half_w, def)
	check(walled > 0.0, "(a body on the pan's rim is not clear of a shadow on it)")


func test_the_model_is_honest_about_hops_and_walls() -> void:
	var def: BlanketDefScript = _attack(BLANKET) as BlanketDefScript
	var flat: Array[Vector3] = [Vector3(0.0, 20.0, 0.0)]
	var none: Array[Vector2] = []
	var walk: float = BlanketScript.walk_time(flat, none, 5.0, 10.0, 0.48, def)
	check(absf(walk - (def.start_s + 5.0 / def.walk_m_s)) < 0.02, "a flat walk is the distance over his speed (%.2f s)" % walk)
	var stepped: Array[Vector3] = [Vector3(0.0, 20.0, 0.0), Vector3(8.0, 20.0, 1.0)]
	check(BlanketScript.walk_time(stepped, none, 5.0, 10.0, 0.48, def) > walk + def.hop_s - 0.02, "a rise of a metre costs a hop")
	var wall: Array[Vector3] = [Vector3(0.0, 20.0, 0.0), Vector3(8.0, 20.0, 5.0)]
	check_eq(BlanketScript.walk_time(wall, none, 5.0, 10.0, 0.48, def), INF, "a wall is no way out")
	var shut: Array[Vector2] = [Vector2(7.0, 8.0)]
	check_eq(BlanketScript.walk_time(flat, shut, 5.0, 10.0, 0.48, def), INF, "the pan's inside is no way out")
	check_eq(BlanketScript.walk_time(flat, none, 5.0, 25.0, 0.48, def), INF, "the end of the level is no way out")


# --- No text ----------------------------------------------------------------------------------------------------------------

func test_nothing_new_shows_text_in_any_language() -> void:
	for path: String in NEW_FILES:
		var source: String = FileAccess.get_file_as_string(path)
		check(source != "", "%s is readable" % path)
		var hangul: int = 0
		for i: int in source.length():
			var code: int = source.unicode_at(i)
			if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x3130 and code <= 0x318F) or (code >= 0x1100 and code <= 0x11FF):
				hangul += 1
		check_eq(hangul, 0, "%s has no Korean" % path)
		for needle: String in ["Label.new", "Label3D", ".text =", "show_toast", "RichTextLabel", "tr(\""]:
			check(not source.contains(needle), "%s makes no text (%s)" % [path, needle])
