extends "res://tests/base_test.gd"
## Task 3d-3a (sauce and water in the boss fight), fast checks on fresh instances (no autoload state): every new number is in data and positive and the brief's values are the ones in data; a blind boss's aim
## is always at least 4 m from him, on the fight level, in the attack's reach and clear of the lid and the cup; the soaked noodles leave the lash out of the pick; the puddles keep clear of what they must; the
## cup never blocks the way in the progress graph (it fails when the cup is too tall, too near the pan or crowds the lid); nothing new shows text. The real-input versions: physics/test_boss_sauce_run.gd
## and physics/test_boss_water_run.gd.

const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const CupDefScript := preload("res://hazards/boss_water_cup_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const GameStateScript := preload("res://systems/game_state.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const CUP_PATH := "res://data/arena/water_cup.tres"
const ARENA_PATH := "res://data/arena/kitchen_arena.tres"
const NEW_FILES: Array[String] = ["res://hazards/boss_sight.gd", "res://hazards/boss_puddles.gd", "res://hazards/boss_water_cup.gd", "res://hazards/boss_water_cup_def.gd", "res://data/arena/water_cup.tres"]


## Stands in for the lid where only its span is looked at.
class FakeLid extends Node3D:
	var size_m: Vector3 = Vector3(10.8, 1.0, 2.0)

	func is_solid() -> bool:
		return true


func _boss() -> BossDefScript:
	return load(BOSS_PATH) as BossDefScript


func _cup() -> CupDefScript:
	return load(CUP_PATH) as CupDefScript


func _arena() -> ArenaDefScript:
	return load(ARENA_PATH) as ArenaDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func _placed(layout: MapLayoutScript) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y, "thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout, _reach(), anchor)


## A context with the real layout's counter, range, pan and shelf step (no boss, no nodes).
func _context(placed: Array[LayoutGeometryScript.Placed], cup_span: Vector2) -> ContextScript:
	var arena: ArenaDefScript = _arena()
	var ctx: ContextScript = ContextScript.new()
	ctx.arena = arena
	ctx.boss_def = _boss()
	ctx.counter = LayoutGeometryScript.find(placed, arena.counter_platform_id)
	ctx.stove = LayoutGeometryScript.find(placed, arena.stove_platform_id)
	ctx.wall_l = LayoutGeometryScript.find(placed, arena.pan_wall_left_id)
	ctx.wall_r = LayoutGeometryScript.find(placed, arena.pan_wall_right_id)
	ctx.step_one = LayoutGeometryScript.find(placed, arena.shelf_step_ids[0])
	ctx.cup_span_fn = func() -> Vector2: return cup_span
	return ctx


# --- Data ------------------------------------------------------------------------------------------------

func test_the_new_values_are_in_data_and_positive() -> void:
	var boss: BossDefScript = _boss()
	check(boss != null, "the boss's data loads")
	for field: String in ["eye_reach_m", "eye_cover_s", "blind_s", "blind_immune_s", "blind_min_distance_m", "sauce_shot_s", "sauce_shot_arc_m", "splat_scale", "blind_swing_cm", "blind_swing_hz", "puddle_count",
			"puddle_life_s", "puddle_max", "puddle_gain", "puddle_width_cm", "puddle_height_cm", "puddle_margin_m", "puddle_gap_m", "puddle_fade_s", "limp_droop_cm", "slack_drop_cm", "slack_s"]:
		check(float(boss.get(field)) > 0.0, "%s is positive (%s)" % [field, str(boss.get(field))])
	check(boss.limp_scale.x > 0.0 and boss.limp_scale.y > 0.0 and boss.limp_scale.z > 0.0, "the limp scale is positive")
	check(boss.splat_color.a > 0.0 and boss.puddle_color.a > 0.0 and boss.limp_color.a > 0.0, "the splat, the puddle and the soaked noodles are drawn")
	var cup: CupDefScript = _cup()
	check(cup != null, "the cup's data loads")
	for field: String in ["cup_width_cm", "cup_height_cm", "gap_to_pan_m", "roll_reach_m", "tip_s", "pour_s", "pour_arc_m", "limp_s", "refill_s", "hand_down_s", "hand_hold_s", "hand_up_s", "hand_height_m", "stand_clear_m"]:
		check(float(cup.get(field)) > 0.0, "%s is positive (%s)" % [field, str(cup.get(field))])
	check(cup.arm != null and cup.arm.pose("reach") != null and cup.arm.pose("catch") != null, "the hand has the arm's data and the two poses it uses")
	check(_arena().water_cup == cup, "the arena's data names the cup")
	var lash: AttackDefScript = null
	for def: AttackDefScript in boss.attacks:
		if def.id == "noodle_lash":
			lash = def
		else:
			check(not def.needs_noodles, "%s does not use the noodles" % def.id)
	check(lash != null and lash.needs_noodles, "the lash uses the noodles")


func test_the_briefs_numbers() -> void:
	var boss: BossDefScript = _boss()
	check_eq(boss.eye_reach_m, 8.0, "a flick from within 8 m of the pan's outer wall reaches an eye")
	check_eq(boss.eye_cover_s, 6.0, "a covered eye clears after 6 s")
	check_eq(boss.blind_s, 5.0, "both covered = blind for 5 s")
	check_eq(boss.blind_immune_s, 6.0, "then the eyes can't be covered for 6 s")
	check_eq(boss.blind_min_distance_m, 4.0, "a blind boss aims at least 4 m from him")
	check_eq(boss.puddle_count, 2, "each wave leaves 2 puddles")
	check_eq(boss.puddle_life_s, 8.0, "for 8 s")
	check_eq(boss.puddle_max, 4, "at most 4 exist")
	check_eq(boss.puddle_gain, 1, "+1 sauce each")
	var cup: CupDefScript = _cup()
	check_eq(cup.cup_width_cm, 7.5, "the cup is 7.5 cm wide 🔍")
	check_eq(cup.cup_height_cm, 8.0, "and 8 cm high 🔍")
	check_eq(cup.limp_s, 8.0, "the noodles hang limp for 8 s")
	check_eq(cup.refill_s, 25.0, "the hand comes 25 s after the cup was tipped")
	var flick: Resource = load("res://data/sauce_tuning.tres")
	check(boss.eye_reach_m <= float(flick.get("flick_range_m")) + 0.001, "(the reach is no more than the flick's own range)")
	check_eq(GameStateScript.MAX_SAUCE, 7, "(the sauce cap is 7)")


# --- The blind aim -------------------------------------------------------------------------------------------

func test_a_blind_boss_aims_at_least_four_metres_from_him_on_the_fight_level_in_reach_and_clear_of_the_lid_and_cup() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var cup: CupDefScript = _cup()
	var m: float = _data().m_per_cm()
	var wall_l: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, _arena().pan_wall_left_id)
	var cup_right: float = wall_l.left - cup.gap_to_pan_m
	var span: Vector2 = Vector2(cup_right - cup.cup_width_cm * m, cup_right)
	var ctx: ContextScript = _context(placed, span)
	var min_d: float = ctx.boss_def.blind_min_distance_m
	var ranges: Array[Vector2] = ctx.landing_ranges(ctx.boss_def.puddle_margin_m)
	var checked: int = 0
	for seed_n: int in 4:
		ctx.aim_rng.seed = 100 + seed_n
		for reach_m: float in [0.0, 9.0, 8.0]:
			var x: float = -1.0
			while x < ctx.counter.left + 50.0:
				var spot: float = ctx.blind_spot(x, reach_m)
				checked += 1
				check(absf(spot - x) >= min_d - 0.0001, "from %.2f (reach %.0f, seed %d): the spot %.2f is %.2f m away" % [x, reach_m, seed_n, spot, absf(spot - x)])
				var on_level: bool = false
				for r: Vector2 in ranges:
					if spot >= r.x - 0.0001 and spot <= r.y + 0.0001:
						on_level = true
				check(on_level, "from %.2f: the spot %.2f is on the counter's or the range's top, not on the pan, the steps or the shelf" % [x, spot])
				check(is_equal_approx(ctx.floor_at(spot), ctx.counter.top), "from %.2f: the spot %.2f is on the fight level" % [x, spot])
				check(not (spot > span.x and spot < span.y), "from %.2f: the spot %.2f is not on the cup" % [x, spot])
				if reach_m > 0.0:
					check(ctx.reach_distance(spot) <= reach_m + 0.0001, "from %.2f: the spot %.2f is in reach (%.2f of %.0f m)" % [x, spot, ctx.reach_distance(spot), reach_m])
				x += 0.53
	check(checked > 500, "many positions were tried (%d)" % checked)


func test_the_spot_is_never_on_the_lid_and_the_draw_is_seeded() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var ranges: Array[Vector2] = [Vector2(0.6, 19.0), Vector2(21.0, 24.0)]
	var blocked: Array[Vector2] = [Vector2(5.0, 15.8)]
	for seed_n: int in 30:
		rng.seed = seed_n
		for from_x: float in [0.0, 3.0, 12.0, 17.0, 22.0]:
			var spot: float = ContextScript.pick_spot(ranges, blocked, from_x, 4.0, rng)
			check(not (spot > 5.0 and spot < 15.8), "the spot %.2f is not on the lid (from %.0f)" % [spot, from_x])
			check(absf(spot - from_x) >= 4.0 - 0.0001, "and is 4 m from %.0f" % from_x)
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	a.seed = 7
	b.seed = 7
	check_eq(ContextScript.pick_spot(ranges, blocked, 12.0, 4.0, a), ContextScript.pick_spot(ranges, blocked, 12.0, 4.0, b), "the same seed draws the same spot")
	var tiny: Array[Vector2] = [Vector2(0.0, 2.0)]
	var none: Array[Vector2] = []
	var fallback: float = ContextScript.pick_spot(tiny, none, 1.0, 4.0, a)
	check(fallback == 0.0 or fallback == 2.0, "nothing left: the end of a range, never a crash (%s)" % str(fallback))


func test_the_soaked_noodles_leave_the_lash_out_of_the_pick() -> void:
	var boss: BossDefScript = _boss()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var seen_dry: Dictionary = {}
	for seed_n: int in 80:
		rng.seed = seed_n
		var limp: AttackDefScript = AttacksScript.pick(boss.attacks, rng, PackedStringArray(), 5.0, 2, "", true)
		check(limp != null and not limp.needs_noodles, "limp: seed %d picks %s, never the lash" % [seed_n, limp.id if limp != null else "nothing"])
		rng.seed = seed_n
		var dry: AttackDefScript = AttacksScript.pick(boss.attacks, rng, PackedStringArray(), 5.0, 2, "", false)
		seen_dry[dry.id] = true
	check(seen_dry.has("noodle_lash"), "dry: the lash is picked again")


# --- The cup in the progress graph --------------------------------------------------------------------------------

func _cup_problems(cup: CupDefScript) -> Array[String]:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var def: ArenaDefScript = _arena().duplicate() as ArenaDefScript
	def.water_cup = cup
	return ProgressGraphScript.arena_cup_problems(def, layout, placed, _reach(), layout.find_fixture(def.lid_fixture_id), LayoutGeometryScript.find(placed, def.counter_platform_id),
		LayoutGeometryScript.find(placed, def.stove_platform_id), LayoutGeometryScript.find(placed, def.pan_wall_left_id))


func test_the_cup_never_blocks_the_way_and_the_check_fails_when_it_would() -> void:
	check(_cup_problems(_cup()).is_empty(), "the real cup is no problem: " + str(_cup_problems(_cup())))
	var tall: CupDefScript = _cup().duplicate() as CupDefScript
	tall.cup_height_cm = 30.0
	check(not _cup_problems(tall).is_empty(), "a cup too tall to hop onto is caught")
	var near: CupDefScript = _cup().duplicate() as CupDefScript
	near.gap_to_pan_m = 0.8
	check(not _cup_problems(near).is_empty(), "a cup so near the pan that it would lie on the wall is caught: " + str(_cup_problems(near)))
	var crowding: CupDefScript = _cup().duplicate() as CupDefScript
	crowding.gap_to_pan_m = 4.5
	check(not _cup_problems(crowding).is_empty(), "a cup that leaves no room to stand between it and the lid is caught: " + str(_cup_problems(crowding)))


# --- No text --------------------------------------------------------------------------------------------------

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
		for needle: String in ["Label.new", "Label3D", ".text =", "show_toast", "RichTextLabel"]:
			check(not source.contains(needle), "%s makes no text (%s)" % [path, needle])
