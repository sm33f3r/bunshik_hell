extends "res://tests/base_test.gd"
## Task 3d-2b (the 떡 spit, the egg stare slam, the solid lid), fast checks on fresh instances (no autoload state): both attacks are in the boss's data with positive values and the brief's numbers; the
## slam is never picked out of its 9 m reach; the spit's landing never reaches the pan, its rims or the shelf's steps; the lid's top is a normal hop (below his safe jump height) and the solid lid is
## a surface the attacks land on. The real-input versions: physics/test_boss_spit_run.gd, test_boss_slam_run.gd and test_arena_lid_run.gd.

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const SpitDefScript := preload("res://hazards/boss_spit_def.gd")
const SlamDefScript := preload("res://hazards/boss_slam_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const RunnerScript := preload("res://hazards/boss_attack_runner.gd")
const SpatScript := preload("res://hazards/boss_spat.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"
const SPIT_ID := "tteok_spit"
const SLAM_ID := "egg_slam"
const M: float = 0.1745


class FakePlatform:
	var left: float = 0.0
	var right: float = 0.0
	var top: float = 0.0


## A context whose lid is a fixed span (the real one is a node of the arena).
class LidContext extends ContextScript:
	var span: Vector3 = Vector3(INF, INF, INF)

	func lid_span() -> Vector3:
		return span


## How far apart two colours are (the sum of the channel gaps).
func _gap(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _boss_def() -> BossDefScript:
	return load(BOSS_PATH) as BossDefScript


func _attack(id: String) -> AttackDefScript:
	for def: AttackDefScript in _boss_def().attacks:
		if def.id == id:
			return def
	return null


func _plat(left: float, right: float, top: float) -> FakePlatform:
	var p: FakePlatform = FakePlatform.new()
	p.left = left
	p.right = right
	p.top = top
	return p


func test_both_attacks_are_in_data_with_positive_values() -> void:
	for id: String in [SPIT_ID, SLAM_ID]:
		var def: AttackDefScript = _attack(id)
		check(def != null, id + " is in the boss's list")
		if def == null:
			continue
		check(def.telegraph_s > 0.0 and def.active_s > 0.0 and def.recovery_s > 0.0, id + ": telegraph, active and recovery are positive")
		check(def.damage > 0 and def.weight > 0.0, id + ": damage and weight are positive")
		check(def.runner != null and def.runner.can_instantiate() and def.runner.new() is RunnerScript, id + ": it has a runner")
	var spit: SpitDefScript = _attack(SPIT_ID) as SpitDefScript
	check(spit != null, "the spit def is a spit def")
	check_eq(spit.telegraph_s, 0.8, "spit telegraph 0.8 s")
	check_eq(spit.count, 3, "three 떡")
	check_eq(spit.interval_s, 0.25, "0.25 s apart")
	check_eq(spit.tteok_length_cm, 5.0, "5 cm long 🔍")
	check_eq(spit.tteok_diameter_cm, 1.5, "1.5 cm across 🔍")
	check_eq(spit.damage, 2, "1 heart")
	check_eq(spit.hot_s, 1.0, "they steam 1.0 s after landing")
	check_eq(spit.max_lying, 3, "at most 3 lie around")
	check(spit.range_m <= 0.0 and spit.usable_at(0.0) and spit.usable_at(500.0), "any range")
	check(spit.count > 0 and spit.speed_m_s > 0.0 and spit.min_flight_s > 0.0 and spit.max_flight_s >= spit.min_flight_s and spit.arc_height_m > 0.0, "a flight with a speed and an arc")
	check(spit.melt_s > 0.0 and spit.land_margin_m > 0.0 and spit.knock_flight_s > 0.0 and spit.fall_back_s > 0.0 and spit.knock_arc_m > 0.0 and spit.roll_reach_m >= 0.0, "melt, margin, knock-back and drop-back are positive")
	check(spit.active_s >= float(spit.count - 1) * spit.interval_s, "the active time covers the last shot")
	check(spit.hot_color != spit.cool_color, "hot and cool 떡 look different")
	check(_gap(spit.cool_color, _boss_def().tteok_color) > 0.5, "even cool they keep a red coat: not the pale of a loose tooth")
	var slam: SlamDefScript = _attack(SLAM_ID) as SlamDefScript
	check(slam != null, "the slam def is a slam def")
	check_eq(slam.telegraph_s, 1.2, "slam telegraph 1.2 s")
	check_eq(slam.lock_before_impact_s, 0.6, "the spot locks 0.6 s before impact")
	check_eq(slam.active_s, 0.15, "slams in 0.15 s")
	check_eq(slam.hit_width_m, 3.0, "hit width 3 m")
	check_eq(slam.damage, 2, "1 heart")
	check_eq(slam.range_m, 9.0, "within 9 m of the pan's outer wall")
	check_eq(slam.lie_s, 0.5, "it lies there 0.5 s")
	check(slam.recovery_s > slam.lie_s, "then pulls back (the recovery is longer than the lie)")
	check(slam.lock_before_impact_s < slam.telegraph_s + slam.active_s, "the lock comes after the telegraph begins")
	check(slam.hit_height_m > 0.0 and slam.arch_rise_m > 0.0 and slam.arm_base_width_m > 0.0 and slam.arm_tip_width_m > 0.0 and slam.segments > 1 and slam.glow_energy > 0.0, "its look has sizes")


func test_the_slam_is_never_picked_out_of_reach_and_the_spit_always_can_be() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for distance: float in [9.01, 12.0, 30.0, 400.0]:
		var past: PackedStringArray = PackedStringArray()
		var seen_spit: bool = false
		for i: int in 300:
			var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, distance, 2)
			check(picked != null, "something is picked at %.2f m (draw %d)" % [distance, i])
			if picked == null:
				return
			check(picked.id != SLAM_ID and picked.id != "noodle_lash", "no slam and no lash at %.2f m (draw %d)" % [distance, i])
			seen_spit = seen_spit or picked.id == SPIT_ID
			past.append(picked.id)
		check(seen_spit, "the spit is used at %.2f m" % distance)
	var near: Dictionary = {}
	var past_near: PackedStringArray = PackedStringArray()
	for i: int in 300:
		var picked_near: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past_near, 9.0, 2)
		near[picked_near.id] = true
		past_near.append(picked_near.id)
	check(near.has(SLAM_ID) and near.has(SPIT_ID), "at exactly 9 m the slam is used")
	var slam: AttackDefScript = _attack(SLAM_ID)
	check(slam.usable_at(0.0) and slam.usable_at(9.0) and not slam.usable_at(9.001), "usable_at: the slam from 0 to 9 m")
	check(AttacksScript.pick(boss.attacks, rng, PackedStringArray(), 30.0, 2, SLAM_ID) == null, "a forced slam out of reach is still out of reach")
	check(AttacksScript.pick(boss.attacks, rng, PackedStringArray(), 3.0, 2, SLAM_ID).id == SLAM_ID, "and in reach it is picked")


func test_no_attack_runs_three_times_running_with_four_attacks() -> void:
	var boss: BossDefScript = _boss_def()
	for seed_value: int in [3, 31, 777]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		var past: PackedStringArray = PackedStringArray()
		for i: int in 400:
			var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 4.0, boss.attack_max_in_a_row)
			past.append(picked.id)
			if past.size() >= 3 and past[past.size() - 1] == past[past.size() - 2] and past[past.size() - 2] == past[past.size() - 3]:
				check(false, "three %s in a row (seed %d, draw %d)" % [picked.id, seed_value, i])
				return
	check(true, "never three in a row")


## A flat arena like the real one: the counter 0..20, the range 20..45 with the pan 24..30 (rims 24..25 and 29..30), the first step at 38.
func _arena_context() -> LidContext:
	var ctx: LidContext = LidContext.new()
	ctx.counter = _plat(0.0, 20.0, 14.8)
	ctx.stove = _plat(20.0, 45.0, 14.8)
	ctx.wall_l = _plat(24.0, 25.0, 16.6)
	ctx.wall_r = _plat(29.0, 30.0, 16.6)
	ctx.step_one = _plat(38.0, 39.0, 15.4)
	return ctx


func test_a_spat_tteok_never_lands_on_the_pan_its_rims_or_the_steps() -> void:
	var ctx: LidContext = _arena_context()
	var margin: float = (_attack(SPIT_ID) as SpitDefScript).land_margin_m
	var ranges: Array[Vector2] = ctx.landing_ranges(margin)
	check_eq(ranges.size(), 2, "two stretches: the counter and the range up to the pan, and the range from the pan to the steps")
	check(ranges[0].x >= 0.0 and ranges[0].y <= 24.0 - margin + 0.001, "the first stretch ends short of the near rim")
	check(ranges[1].x >= 30.0 + margin - 0.001 and ranges[1].y <= 38.0 - margin + 0.001, "the second starts past the far rim and ends short of the first step")
	var x: float = -3.0
	while x < 60.0:
		var land: float = ContextScript.landing_x(x, ranges)
		var inside: bool = false
		for r: Vector2 in ranges:
			inside = inside or (land >= r.x - 0.0001 and land <= r.y + 0.0001)
		check(inside, "aimed at %.1f m it lands on a stretch (%.2f)" % [x, land])
		check(not (land > 24.0 - margin and land < 30.0 + margin) and land < 38.0 - margin + 0.001, "and never on the pan, the rims or the steps (%.2f)" % land)
		for r: Vector2 in ranges:
			if x >= r.x and x <= r.y:
				check_eq(land, x, "a spot on a stretch is kept (%.1f)" % x)
		x += 0.7
	check(is_equal_approx(ContextScript.landing_x(26.0, ranges), 24.0 - margin), "aimed over the pan (on the near rim's side): the near edge")
	check(is_equal_approx(ContextScript.landing_x(29.6, ranges), 30.0 + margin), "aimed over the far rim: the far side of the pan")
	check(is_equal_approx(ContextScript.landing_x(41.0, ranges), 38.0 - margin), "aimed at the shelf's steps: short of them")


func test_a_arc_goes_over_its_ends_and_lands_where_it_was_aimed() -> void:
	var from: Vector3 = Vector3(27.0, 20.0, 0.0)
	var to: Vector3 = Vector3(10.0, 14.9, 0.0)
	check(SpatScript.arc_point(from, to, 0.0, 4.0).is_equal_approx(from), "it leaves the bulge")
	check(SpatScript.arc_point(from, to, 1.0, 4.0).is_equal_approx(to), "and lands on the spot")
	var apex: float = SpatScript.arc_point(from, to, 0.5, 4.0).y
	check(absf(apex - (from.y + to.y) * 0.5 - 4.0) < 0.001, "in between it rises 4 m over the straight line: a visible arc (%.2f)" % apex)
	check(SpatScript.arc_point(from, to, 0.5, 0.0).y < apex - 3.9, "and without the arc it would be straight")


func test_the_lid_is_solid_to_stand_on_and_a_normal_hop_high() -> void:
	var lid: EnvSpecialDefScript = load(LID_PATH) as EnvSpecialDefScript
	check(lid != null and lid.shape == "lid", "the lid def loads")
	var tuning: MovementTuningScript = load("res://data/movement_tuning.tres") as MovementTuningScript
	var apex: float = tuning.jump_velocity * tuning.jump_velocity / (2.0 * tuning.gravity)
	var top: float = lid.height_cm * M
	check(top > 0.5, "the lid is a real obstacle (%.2f m)" % top)
	check(top < apex * 0.85, "its top (%.2f m) is below his safe jump height (85%% of %.2f m)" % [top, apex])
	check(top < apex * 0.6, "by a margin: under 60%% of a jump")
	check(lid.use_range_m >= lid.width_cm * M * 0.5 + 0.5, "he can push it from beside it: the use range (%.1f m) reaches from its edge" % lid.use_range_m)


func test_the_solid_lid_is_a_surface_the_attacks_land_on() -> void:
	var ctx: LidContext = _arena_context()
	ctx.surfaces = [ctx.counter, ctx.stove]
	var top: float = 14.8 + 1.05
	ctx.span = Vector3(5.0, 15.8, top)
	check(is_equal_approx(ctx.surface_at(8.0, top), top), "standing on the lid: the lid's top")
	check(is_equal_approx(ctx.surface_at(8.0, top - 0.3), top), "a hop that has nearly reached it: the lid's top (within the small step)")
	check(is_equal_approx(ctx.surface_at(8.0, 14.8), 14.8), "on the counter level beside or under it, the lid is above his feet: the counter")
	check(is_equal_approx(ctx.surface_at(2.0, 14.8), 14.8), "left of the lid: the counter")
	check(is_equal_approx(ctx.surface_at(8.0, 20.0), top), "in the air over the lid: its top")
	check(is_equal_approx(ctx.walk_top(8.0), top), "a rice cake aimed at the lid lands on it")
	check(is_equal_approx(ctx.walk_top(16.5), 14.8), "and one aimed past its edge lands on the counter")
	ctx.span = Vector3(INF, INF, INF)
	check(is_equal_approx(ctx.surface_at(8.0, 14.8), 14.8), "with no solid lid (the pan's cover, or none) the counter")
	check(is_equal_approx(ctx.walk_top(8.0), 14.8), "and a rice cake lands on the counter")
