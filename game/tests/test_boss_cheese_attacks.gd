extends "res://tests/base_test.gd"
## Task 3d-5b (Phase 2: speed, the cheese grab and the blister pop), fast checks on fresh instances (no autoload state): both cheese attacks are in the boss's data with positive values; they are never picked
## unless the shell is MELTED and have double weight then; Phase 2 runs the four Phase 1 attacks at 0.8x their telegraph and recovery (and Phase 1 does not change), the egg slam still locks 0.6 s before its
## impact, and the idle gap is 1.2 to 2.0 s; the blister pop's splashes always leave a gap wider than his body; the debug start holds the shell MELTED for a forced cheese attack.
## The real-input versions: physics/test_boss_cheese_grab_run.gd and physics/test_boss_blister_run.gd.

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const GrabDefScript := preload("res://hazards/boss_cheese_grab_def.gd")
const BlisterDefScript := preload("res://hazards/boss_blister_def.gd")
const SlamDefScript := preload("res://hazards/boss_slam_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const RunnerScript := preload("res://hazards/boss_attack_runner.gd")
const BlisterRunnerScript := preload("res://hazards/boss_blister_pop.gd")
const CycleScript := preload("res://hazards/boss_shell_cycle.gd")
const ShellDefScript := preload("res://hazards/boss_shell_def.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const GRAB_ID := "cheese_grab"
const BLISTER_ID := "blister_pop"
const PHASE_ONE: Array[String] = ["noodle_lash", "boil_over", "tteok_spit", "egg_slam"]


class FakeFight:
	extends RefCounted
	var phase_two: bool = false
	var shell: String = "off"

	func is_phase_two() -> bool:
		return phase_two

	func shell_state() -> String:
		return shell


func _boss_def() -> BossDefScript:
	return load(BOSS_PATH) as BossDefScript


func _attack(id: String) -> AttackDefScript:
	for def: AttackDefScript in _boss_def().attacks:
		if def.id == id:
			return def
	return null


func test_both_cheese_attacks_are_in_the_boss_data_with_positive_values() -> void:
	var boss: BossDefScript = _boss_def()
	for id: String in [GRAB_ID, BLISTER_ID]:
		var def: AttackDefScript = _attack(id)
		check(def != null, id + " is listed")
		if def == null:
			continue
		check(def.needs_melted, id + ": a cheese attack (usable only while the shell is MELTED)")
		check(not def.phase2_speeds_up, id + ": it keeps its own times in Phase 2")
		check(def.telegraph_s > 0.0 and def.active_s > 0.0 and def.recovery_s > 0.0 and def.weight > 0.0, id + ": the times and the weight are positive")
		check(def.runner != null and def.runner.can_instantiate() and def.runner.new() is RunnerScript, id + ": it has a runner script")
	var grab: GrabDefScript = _attack(GRAB_ID) as GrabDefScript
	check_eq(grab.damage, 0, "the grab does no heart damage")
	check(grab.range_m == 12.0 and grab.telegraph_s == 0.9 and grab.shoot_m_s == 14.0 and grab.drag_m_s == 3.0 and grab.wiggle_required == 6, "the grab: 12 m, 0.9 s, 14 m/s, 3 m/s, 6 presses")
	for value: float in [grab.strand_thick_cm, grab.tip_radius_m, grab.retract_m_s, grab.lift_clear_m, grab.lift_m_s, grab.telegraph_out_m, grab.sway_m, grab.sway_hz, grab.origin_frac, grab.spread_m]:
		check(value > 0.0, "a grab value is positive (%s)" % str(value))
	check(grab.strand_count > 0 and grab.segments > 0, "strands and parts are positive")
	var blister: BlisterDefScript = _attack(BLISTER_ID) as BlisterDefScript
	check(blister.range_m == 0.0 and blister.telegraph_s == 1.0 and blister.blister_count == 5 and blister.pop_interval_s == 0.2 and blister.flight_s == 0.5, "the blister pop: any range, 1.0 s, 5 blisters, 0.2 s apart, 0.5 s flight")
	check(blister.splash_half_m == 0.8 and blister.damage == 1 and blister.splat_life_s == 1.0, "the splash 0.8 m to each side, half a heart, the splat fades after 1 s")
	for value: float in [blister.spacing_m, blister.arc_height_m, blister.splash_height_m, blister.land_margin_m, blister.blister_radius_m, blister.blister_span_frac, blister.glob_radius_m, blister.shadow_height_m]:
		check(value > 0.0, "a blister value is positive (%s)" % str(value))
	check(blister.recovery_s >= blister.splat_life_s, "the recovery lets the last splat fade")
	check(boss.phase2_time_mult > 0.0 and boss.phase2_idle_min_s > 0.0 and boss.phase2_idle_max_s >= boss.phase2_idle_min_s and boss.cheese_weight_mult > 0.0, "the Phase 2 numbers are positive")


func test_a_cheese_attack_is_never_picked_unless_the_shell_is_melted() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var past: PackedStringArray = PackedStringArray()
	for distance: float in [0.0, 3.0, 9.0, 12.0, 30.0]:
		for i: int in 400:
			var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, distance, 0, "", false, false, boss.cheese_weight_mult)
			check(picked != null and not picked.needs_melted, "no cheese attack with the shell not MELTED (distance %.0f)" % distance)
			if picked == null or picked.needs_melted:
				return
	for id: String in [GRAB_ID, BLISTER_ID]:
		check(AttacksScript.pick(boss.attacks, rng, past, 3.0, 2, id, false, false) == null, id + " forced with the shell not MELTED is not picked")
		var forced: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 3.0, 2, id, false, true)
		check(forced != null and forced.id == id, id + " forced with the shell MELTED is picked")
	check(AttacksScript.pick(boss.attacks, rng, past, 13.0, 2, GRAB_ID, false, true) == null, "the grab is still out of reach beyond 12 m")
	check(AttacksScript.pick(boss.attacks, rng, past, 12.0, 2, GRAB_ID, false, true) != null, "and in reach at 12 m")


func test_cheese_attacks_have_double_weight_while_melted() -> void:
	var boss: BossDefScript = _boss_def()
	var grab: AttackDefScript = _attack(GRAB_ID)
	var lash: AttackDefScript = _attack("noodle_lash")
	check_eq(grab.weight_now(true, boss.cheese_weight_mult), 2.0 * grab.weight, "the grab weighs double while MELTED")
	check_eq(grab.weight_now(false, boss.cheese_weight_mult), 0.0, "and nothing otherwise")
	check_eq(lash.weight_now(true, boss.cheese_weight_mult), lash.weight, "a Phase 1 attack is unchanged")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var counts: Dictionary = {}
	var past: PackedStringArray = PackedStringArray()
	var draws: int = 12000
	for i: int in draws:
		var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 3.0, 0, "", false, true, boss.cheese_weight_mult)
		counts[picked.id] = int(counts.get(picked.id, 0)) + 1
	var unit: float = float(draws) / 14.0 # four of weight 1 and five of weight 2 (the lash needs 9 m or less: 3 m; 3d-5c added three cheese attacks)
	for id: String in PHASE_ONE:
		check(absf(float(counts.get(id, 0)) - unit) < unit * 0.12, "%s is drawn about once per unit weight (%d of %d)" % [id, int(counts.get(id, 0)), draws])
	for id: String in [GRAB_ID, BLISTER_ID, "cheese_curtain", "cheese_blanket", "tteok_sling"]:
		check(absf(float(counts.get(id, 0)) - 2.0 * unit) < unit * 0.2, "%s is drawn about twice as often (%d of %d)" % [id, int(counts.get(id, 0)), draws])


func test_phase_two_runs_the_four_phase_one_attacks_at_0_8_times_their_telegraph_and_recovery() -> void:
	var boss: BossDefScript = _boss_def()
	check_eq(boss.phase2_time_mult, 0.8, "one multiplier in data: 0.8")
	for id: String in PHASE_ONE:
		var def: AttackDefScript = _attack(id)
		var fast: AttackDefScript = def.timed(boss.phase2_time_mult) as AttackDefScript
		check(fast != def, id + ": Phase 2 runs a copy")
		check(is_equal_approx(fast.telegraph_s, def.telegraph_s * 0.8) and is_equal_approx(fast.recovery_s, def.recovery_s * 0.8), id + ": telegraph and recovery are 0.8x (%.3f, %.3f)" % [fast.telegraph_s, fast.recovery_s])
		check(fast.active_s == def.active_s and fast.damage == def.damage and fast.range_m == def.range_m and fast.weight == def.weight and fast.id == def.id, id + ": nothing else changes")
		check(fast.runner == def.runner, id + ": the same runner")
		check(def.timed(1.0) == def, id + ": Phase 1 (1x) runs the data itself")
	var baseline: Dictionary = {"noodle_lash": [0.7, 0.7], "boil_over": [1.0, 0.6], "tteok_spit": [0.8, 0.5], "egg_slam": [1.2, 0.9]}
	for id: String in PHASE_ONE:
		check(_attack(id).telegraph_s == float((baseline[id] as Array)[0]) and _attack(id).recovery_s == float((baseline[id] as Array)[1]), id + ": the data's own times did not change")
	for id: String in [GRAB_ID, BLISTER_ID]:
		check(_attack(id).timed(0.8) == _attack(id), id + ": the cheese attacks keep their times")


func test_the_egg_slam_still_locks_its_spot_0_6_s_before_the_impact_in_phase_two() -> void:
	var boss: BossDefScript = _boss_def()
	var slam: SlamDefScript = _attack("egg_slam").timed(boss.phase2_time_mult) as SlamDefScript
	var impact: float = slam.telegraph_s + slam.active_s
	var lock_at: float = slam.telegraph_s + slam.active_s - slam.lock_before_impact_s # (the runner's own formula)
	check(is_equal_approx(impact - lock_at, 0.6), "the spot locks %.2f s before the impact" % (impact - lock_at))
	check(lock_at > 0.0, "and the lock comes after the telegraph begins (%.2f s)" % lock_at)
	check(slam.recovery_s > slam.lie_s * 0.0 and slam.recovery_s - slam.lie_s > 0.0, "the pull back still has time after the lie (%.2f s)" % (slam.recovery_s - slam.lie_s))


func _scheduler(phase_two: bool) -> AttacksScript:
	var attacks: AttacksScript = AttacksScript.new()
	attacks._def = _boss_def()
	attacks._ctx = ContextScript.new()
	var fight: FakeFight = FakeFight.new()
	fight.phase_two = phase_two
	attacks._ctx.fight = fight
	attacks._rng.seed = 5
	return attacks


func test_the_idle_gap_is_1_2_to_2_0_s_in_phase_two_and_unchanged_in_phase_one() -> void:
	var one: AttacksScript = _scheduler(false)
	var two: AttacksScript = _scheduler(true)
	check(not one._phase_two() and two._phase_two(), "the scheduler reads the fight's phase")
	var lo_one: float = INF
	var hi_one: float = -INF
	var lo_two: float = INF
	var hi_two: float = -INF
	for i: int in 500:
		var a: float = one._gap()
		var b: float = two._gap()
		lo_one = minf(lo_one, a)
		hi_one = maxf(hi_one, a)
		lo_two = minf(lo_two, b)
		hi_two = maxf(hi_two, b)
	check(lo_one >= 1.5 and hi_one <= 2.5 and hi_one > 2.3, "Phase 1: 1.5 to 2.5 s (%.2f to %.2f)" % [lo_one, hi_one])
	check(lo_two >= 1.2 and hi_two <= 2.0 and lo_two < 1.3 and hi_two > 1.9, "Phase 2: 1.2 to 2.0 s (%.2f to %.2f)" % [lo_two, hi_two])
	one.free()
	two.free()


func test_the_scheduler_reads_the_shell_for_the_cheese_attacks() -> void:
	var attacks: AttacksScript = _scheduler(true)
	var fight: FakeFight = attacks._ctx.fight
	for state: String in ["off", "forming", "hard", "cracked", "remelt"]:
		fight.shell = state
		check(not attacks._melted_now(), "%s is not MELTED" % state)
	fight.shell = "melted"
	check(attacks._melted_now(), "melted is")
	attacks.free()


func test_two_splashes_always_leave_a_gap_wider_than_his_body() -> void:
	var boss: BossDefScript = _boss_def()
	var blister: BlisterDefScript = _attack(BLISTER_ID) as BlisterDefScript
	var body: float = 2.0 * boss.body_half_width_m
	var gap: float = blister.spacing_m - 2.0 * blister.splash_half_m
	check(gap > body, "the gap between two splashes (%.2f m) is wider than his body (%.2f m)" % [gap, body])
	# Standing midway between two spots is safe: his body does not reach either splash.
	check(blister.spacing_m * 0.5 > blister.splash_half_m + boss.body_half_width_m, "midway between two spots his body is clear of both (%.2f > %.2f)" % [blister.spacing_m * 0.5, blister.splash_half_m + boss.body_half_width_m])
	var ranges: Array[Vector2] = [Vector2(0.0, 17.0), Vector2(27.0, 31.0)]
	for x0: float in [0.5, 3.3, 8.0, 16.9, 28.0, 22.0, -4.0]:
		var spots: Array[float] = BlisterRunnerScript.pick_spots(x0, blister.blister_count, blister.spacing_m, ranges)
		check_eq(spots.size(), blister.blister_count, "five spots (from %.1f)" % x0)
		for i: int in range(1, spots.size()):
			check(spots[i] - spots[i - 1] >= blister.spacing_m - 0.0001, "two spots are at least the spacing apart (%.2f)" % (spots[i] - spots[i - 1]))
			check((spots[i] - blister.splash_half_m) - (spots[i - 1] + blister.splash_half_m) > body, "and a body fits between their splashes")
		for x: float in spots:
			check((x >= 0.0 and x <= 17.0) or (x >= 27.0 and x <= 31.0), "a spot is on the fight level, never over the gap where the pan is (%.2f)" % x)


func test_the_first_spot_is_at_his_place_and_the_rest_are_a_spacing_apart_on_both_sides() -> void:
	var ranges: Array[Vector2] = [Vector2(0.0, 40.0)]
	var spots: Array[float] = BlisterRunnerScript.pick_spots(20.0, 5, 3.0, ranges)
	check_eq(spots, [14.0, 17.0, 20.0, 23.0, 26.0] as Array[float], "his place and two to each side, 3 m apart")
	var edge: Array[float] = BlisterRunnerScript.pick_spots(1.0, 5, 3.0, ranges)
	check(edge.has(1.0) and edge.size() == 5, "at the edge the rest go to the side that has room: %s" % str(edge))
	var cut: Array[Vector2] = BlisterRunnerScript.subtract(ranges, [Vector2(10.0, 12.0), Vector2(30.0, 50.0)] as Array[Vector2])
	check_eq(cut, [Vector2(0.0, 10.0), Vector2(12.0, 30.0)] as Array[Vector2], "subtract takes spans out of the ranges")
	var off: Array[float] = BlisterRunnerScript.pick_spots(11.0, 3, 3.0, cut)
	check(off.size() == 3 and not off.has(11.0), "his place on the cup (not allowed) moves to the nearest allowed place: %s" % str(off))
	check_eq(BlisterRunnerScript.pick_spots(5.0, 5, 3.0, [] as Array[Vector2]).size(), 0, "no ranges, no spots")


func test_the_debug_start_holds_the_shell_melted_for_a_forced_cheese_attack() -> void:
	var boss: BossDefScript = _boss_def()
	check_eq(boss.debug_shell("", GRAB_ID), "melted", "--boss-attack=cheese_grab starts phase 2 with the shell MELTED")
	check_eq(boss.debug_shell("", BLISTER_ID), "melted", "(and the blister pop)")
	check_eq(boss.debug_shell("hard", GRAB_ID), "hard", "an explicit --boss-shell wins")
	check_eq(boss.debug_shell("", "noodle_lash"), "", "a Phase 1 attack changes nothing")
	check_eq(boss.debug_shell("", ""), "", "no flags change nothing")
	check(boss.holds_melted(GRAB_ID) and boss.holds_melted(BLISTER_ID) and not boss.holds_melted("egg_slam") and not boss.holds_melted(""), "only a forced cheese attack holds it")
	var def: ShellDefScript = load("res://data/arena/boss_shell.tres") as ShellDefScript
	var cycle: CycleScript = CycleScript.new(def)
	cycle.hold_melted = true
	cycle.start(CycleScript.State.MELTED)
	for i: int in int((def.melted_s + 5.0) * 60.0):
		cycle.step(1.0 / 60.0, false, false, true)
	check_eq(cycle.state_name(), "melted", "a held MELTED never times out into HARD")
	var free: CycleScript = CycleScript.new(def)
	free.start(CycleScript.State.MELTED)
	for i: int in int((def.melted_s + 1.0) * 60.0):
		free.step(1.0 / 60.0, false, false, true)
	check_eq(free.state_name(), "hard", "and an unheld one does")
	cycle.water()
	check_eq(cycle.state_name(), "hard", "water still hardens a held one (it comes back by the re-melt)")
