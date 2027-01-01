extends "res://tests/base_test.gd"
## Task 3d-2a (the boss's attack system, the noodle lash and the boil-over wave), fast checks on fresh instances (no autoload state): both attacks are in the boss's data with positive values
## and the scheduler's timing is the brief's; the seeded picker never gives one attack three times running, never the lash out of its 9 m reach, honours weights and the forced debug attack;
## the wave is lower than a jump (and a jump is in the air long enough to cross it); the noodle bundle's strands are curved; the debug flags are read in a debug build only and never saved.
## The real-input versions (the scheduler running in the real arena): physics/test_boss_attacks_run.gd.

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const LashDefScript := preload("res://hazards/boss_lash_def.gd")
const WaveDefScript := preload("res://hazards/boss_wave_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const AttacksScript := preload("res://hazards/boss_attacks.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const BundleScript := preload("res://hazards/boss_noodle_bundle.gd")
const RunnerScript := preload("res://hazards/boss_attack_runner.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const LASH_ID := "noodle_lash"
const WAVE_ID := "boil_over"
const SPIT_ID := "tteok_spit"
const SLAM_ID := "egg_slam"


class FakePlatform:
	var left: float = 0.0
	var right: float = 0.0
	var top: float = 0.0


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


func test_both_attacks_are_in_the_boss_data_with_positive_values() -> void:
	var boss: BossDefScript = _boss_def()
	check(boss != null, "the boss data loads")
	check_eq(boss.attacks.size(), 9, "the boss lists nine attacks (3d-2b added the spit and the slam to the lash and the wave, 3d-5b the cheese grab and the blister pop, 3d-5c the cheese curtain, the cheese blanket and the rice-cake sling)")
	for id: String in [LASH_ID, WAVE_ID]:
		var def: AttackDefScript = _attack(id)
		check(def != null, id + " is listed")
		if def == null:
			continue
		check(def.telegraph_s > 0.0 and def.active_s > 0.0 and def.recovery_s > 0.0, id + ": telegraph, active and recovery times are positive")
		check(def.damage > 0 and def.weight > 0.0, id + ": damage and weight are positive")
		check(def.runner != null and def.runner.can_instantiate(), id + ": it has a runner script")
		check(def.runner.new() is RunnerScript, id + ": the runner is an attack runner")
	check(boss.attack_first_delay_s == 2.0 and boss.attack_idle_min_s == 1.5 and boss.attack_idle_max_s == 2.5, "the scheduler: 2.0 s to the first attack, a 1.5 to 2.5 s gap")
	check(boss.attack_idle_min_s <= boss.attack_idle_max_s and boss.attack_max_in_a_row == 2, "the gap is a range, and no attack runs three times running")
	var arena: ArenaDefScript = load("res://data/arena/kitchen_arena.tres") as ArenaDefScript
	check(arena.boss == boss or arena.boss.attacks.size() == 9, "the arena uses this boss data")


func test_the_noodle_lash_is_as_briefed() -> void:
	var lash: LashDefScript = _attack(LASH_ID) as LashDefScript
	check(lash != null, "the lash def is a lash def")
	check_eq(lash.telegraph_s, 0.7, "telegraph 0.7 s")
	check_eq(lash.active_s, 0.15, "whips down in 0.15 s")
	check_eq(lash.lie_s, 0.4, "lies there 0.4 s")
	check(lash.recovery_s > lash.lie_s, "then slides back (the recovery is longer than the lie)")
	check_eq(lash.hit_width_m, 1.5, "hit width 1.5 m")
	check_eq(lash.damage, 2, "1 heart")
	check_eq(lash.range_m, 9.0, "within 9 m of the pan's outer wall")
	check(lash.strand_diameter_cm * 17.45 / 100.0 < lash.hit_width_m, "a strand is thinner than the bundle")


func test_the_boil_over_wave_is_as_briefed() -> void:
	var wave: WaveDefScript = _attack(WAVE_ID) as WaveDefScript
	check(wave != null, "the wave def is a wave def")
	check_eq(wave.telegraph_s, 1.0, "telegraph 1.0 s")
	check_eq(wave.speed_m_s, 7.0, "7 m/s")
	check_eq(wave.height_m, 0.9, "0.9 m high")
	check_eq(wave.width_m, 1.2, "1.2 m wide")
	check_eq(wave.damage, 1, "half a heart")
	check(wave.range_m <= 0.0, "usable from anywhere")
	check(wave.spill_s > 0.0 and wave.fade_s > 0.0 and wave.bubble_speedup > 1.0 and wave.swell_frac > 0.0, "it spills, fades, bubbles faster and swells")


func test_the_wave_is_lower_than_a_normal_jump_and_a_jump_is_in_the_air_long_enough_to_cross_it() -> void:
	var tuning: MovementTuningScript = load("res://data/movement_tuning.tres") as MovementTuningScript
	var wave: WaveDefScript = _attack(WAVE_ID) as WaveDefScript
	var apex: float = tuning.jump_velocity * tuning.jump_velocity / (2.0 * tuning.gravity)
	check(wave.height_m < apex, "the wave (%.2f m) is lower than his jump (%.2f m)" % [wave.height_m, apex])
	check(wave.height_m < apex * 0.6, "by a margin: under 60%% of the jump")
	var above: float = 2.0 * sqrt(2.0 * (apex - wave.height_m) / tuning.gravity) # seconds with his feet over the wave's top
	var crossing: float = (wave.width_m + 2.0 * 0.32) / wave.speed_m_s # the wave and his body past each other
	check(above > crossing * 1.5, "he is over its top for %.2f s and it needs %.2f s to pass him" % [above, crossing])


func test_the_picker_never_gives_one_attack_three_times_running() -> void:
	var boss: BossDefScript = _boss_def()
	for seed_value: int in [1, 2, 31, 4242, 99999]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		var past: PackedStringArray = PackedStringArray()
		var counts: Dictionary = {}
		for i: int in 400:
			var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 3.0, boss.attack_max_in_a_row)
			check(picked != null, "something is picked (seed %d, draw %d)" % [seed_value, i])
			if picked == null:
				return
			past.append(picked.id)
			counts[picked.id] = int(counts.get(picked.id, 0)) + 1
			if past.size() >= 3 and past[past.size() - 1] == past[past.size() - 2] and past[past.size() - 2] == past[past.size() - 3]:
				check(false, "three %s in a row (seed %d, draw %d)" % [picked.id, seed_value, i])
				return
		check(counts.size() == 4, "all four attacks come up (seed %d: %s)" % [seed_value, str(counts)])


func test_the_picker_is_seeded_the_same_seed_the_same_order() -> void:
	var boss: BossDefScript = _boss_def()
	var runs: Array[PackedStringArray] = []
	for run: int in 2:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 77
		var past: PackedStringArray = PackedStringArray()
		for i: int in 40:
			past.append(AttacksScript.pick(boss.attacks, rng, past, 2.0, 2).id)
		runs.append(past)
	check(runs[0] == runs[1], "two runs of one seed pick the same attacks")


func test_the_lash_is_never_picked_out_of_reach() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for distance: float in [9.01, 12.0, 30.0]:
		var past: PackedStringArray = PackedStringArray()
		for i: int in 200:
			var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, distance, 2)
			if picked != null:
				check(picked.id != LASH_ID, "no lash at %.2f m (draw %d)" % [distance, i])
				past.append(picked.id)
			else:
				past.clear() # (the wave has run twice: the scheduler waits; here the history starts over)
	var near: int = 0
	var seen: Dictionary = {}
	var past_near: PackedStringArray = PackedStringArray()
	for i: int in 100:
		var picked_near: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past_near, 9.0, 2)
		seen[picked_near.id] = true
		past_near.append(picked_near.id)
		near += 1
	check(seen.has(LASH_ID) and seen.has(WAVE_ID), "at exactly 9 m both are used")
	check(_attack(LASH_ID).usable_at(0.0) and _attack(LASH_ID).usable_at(9.0) and not _attack(LASH_ID).usable_at(9.001), "usable_at: the lash from 0 to 9 m")
	check(_attack(WAVE_ID).usable_at(0.0) and _attack(WAVE_ID).usable_at(500.0), "usable_at: the wave from anywhere")


func test_when_only_the_wave_can_run_and_it_has_run_twice_nothing_is_picked() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var two: Array = [_attack(LASH_ID), _attack(WAVE_ID)] # (the lash and the wave alone: the spit is usable from anywhere, the slam within 9 m, so the full list is never empty)
	var picked: AttackDefScript = AttacksScript.pick(two, rng, PackedStringArray([WAVE_ID, WAVE_ID]), 20.0, 2)
	check(picked == null, "out of the lash's reach after two waves: nothing (the scheduler waits)")
	var lash_ok: AttackDefScript = AttacksScript.pick(two, rng, PackedStringArray([WAVE_ID, WAVE_ID]), 5.0, 2)
	check(lash_ok != null and lash_ok.id == LASH_ID, "in reach after two waves: the lash")


func test_weights_count_and_a_zero_weight_is_never_picked() -> void:
	var a: AttackDefScript = AttackDefScript.new()
	a.id = "a"
	a.weight = 0.0
	var b: AttackDefScript = AttackDefScript.new()
	b.id = "b"
	b.weight = 1.0
	var c: AttackDefScript = AttackDefScript.new()
	c.id = "c"
	c.weight = 3.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var counts: Dictionary = {"a": 0, "b": 0, "c": 0}
	for i: int in 2000:
		counts[AttacksScript.pick([a, b, c], rng, PackedStringArray(), 0.0, 0).id] += 1 # (no repeat rule)
	check_eq(counts["a"], 0, "weight 0 is never picked")
	check(counts["c"] > counts["b"] * 2 and counts["c"] < counts["b"] * 4, "weight 3 comes up about three times as often as weight 1 (%s)" % str(counts))


func test_a_forced_attack_is_the_only_one_and_the_repeat_rule_is_off_for_it() -> void:
	var boss: BossDefScript = _boss_def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var past: PackedStringArray = PackedStringArray([WAVE_ID, WAVE_ID, WAVE_ID])
	for i: int in 20:
		var picked: AttackDefScript = AttacksScript.pick(boss.attacks, rng, past, 3.0, 2, WAVE_ID)
		check(picked != null and picked.id == WAVE_ID, "only the wave, however often it has run")
	check(AttacksScript.pick(boss.attacks, rng, past, 30.0, 2, LASH_ID) == null, "a forced lash out of reach is still out of reach")
	check(AttacksScript.pick(boss.attacks, rng, past, 3.0, 2, "no_such_attack") == null, "an unknown id gives nothing")


func test_reach_is_measured_from_the_pans_outer_walls_either_side() -> void:
	var ctx: ContextScript = ContextScript.new()
	ctx.wall_l = _plat(10.0, 11.0, 5.0)
	ctx.wall_r = _plat(19.0, 20.0, 5.0)
	check_eq(ctx.reach_distance(15.0), 0.0, "over the pan: 0")
	check_eq(ctx.reach_distance(10.0), 0.0, "on the left wall's outer edge: 0")
	check_eq(ctx.reach_distance(4.0), 6.0, "6 m left of the pan")
	check_eq(ctx.reach_distance(29.0), 9.0, "9 m right of the pan")
	var lash: AttackDefScript = _attack(LASH_ID)
	check(lash.usable_at(ctx.reach_distance(1.0)) and not lash.usable_at(ctx.reach_distance(0.9)), "the lash reaches 9 m to the left and no further")
	check(lash.usable_at(ctx.reach_distance(29.0)) and not lash.usable_at(ctx.reach_distance(29.1)), "and 9 m to the right")


func test_surface_at_is_the_highest_top_under_him_that_is_not_above_his_feet() -> void:
	var ctx: ContextScript = ContextScript.new()
	ctx.counter = _plat(0.0, 10.0, 14.8)
	ctx.surfaces = [_plat(0.0, 10.0, 14.8), _plat(4.0, 5.0, 16.2), _plat(4.0, 5.0, 20.0)]
	check_eq(ctx.surface_at(2.0, 14.8), 14.8, "on the counter")
	check_eq(ctx.surface_at(4.5, 16.2), 16.2, "on the rim")
	check_eq(ctx.surface_at(4.5, 18.0), 16.2, "in the air over the rim: the rim, not the shelf above his feet")
	check_eq(ctx.surface_at(50.0, 3.0), 14.8, "off every surface: the counter's top")


func test_the_noodle_bundle_is_bendy_curved_strands_not_straight_rods() -> void:
	var lash: LashDefScript = _attack(LASH_ID) as LashDefScript
	var bundle: BundleScript = BundleScript.new()
	bundle.build(lash.strand_count, lash.segments, lash.strand_diameter_cm * 0.1745, lash.wiggle_m, 1.0, Color(0.9, 0.8, 0.4))
	check_eq(bundle.strand_total(), 9, "nine strands")
	check_eq(bundle.get_child_count(), 9 * lash.segments, "each in %d segments" % lash.segments)
	bundle.pose(Vector3(0, 10, 0), Vector3(0, 14, 0), Vector3(-3, 15, 0), Vector3(-3, 12, 0), 1.5)
	for i: int in bundle.strand_total():
		check(bundle.bend_of(i) > 0.25, "strand %d is curved (%.2f m off its chord)" % [i, bundle.bend_of(i)])
	bundle.pose(Vector3(0, 10, 0), Vector3(3, 10, 0), Vector3(6, 10, 0), Vector3(9, 10, 0), 1.5)
	for i: int in bundle.strand_total():
		check(bundle.bend_of(i) > 0.01, "even along a straight curve strand %d wiggles (%.3f m)" % [i, bundle.bend_of(i)])
	var first: PackedVector3Array = bundle.strand_points(0)
	var last: PackedVector3Array = bundle.strand_points(8)
	check(first[first.size() - 1].distance_to(last[last.size() - 1]) > 1.0, "the strands fan out over about the hit width at the tip")
	check(first[0].distance_to(last[0]) < 0.01, "and start together at the mass")
	bundle.free()


func test_the_debug_attack_flags_are_read_in_a_debug_build_only_and_never_saved() -> void:
	var both: Dictionary = DebugStartScript.attack_flags(PackedStringArray(["--boss-passive", "--boss-attack=boil_over"]), true)
	check_eq(both["boss_passive"], true, "--boss-passive is read")
	check_eq(both["boss_attack"], "boil_over", "--boss-attack=<id> is read")
	var none: Dictionary = DebugStartScript.attack_flags(PackedStringArray([]), true)
	check(not none["boss_passive"] and none["boss_attack"] == "", "none given: none")
	var release: Dictionary = DebugStartScript.attack_flags(PackedStringArray(["--boss-passive", "--boss-attack=boil_over"]), false)
	check(not release["boss_passive"] and release["boss_attack"] == "", "a release build ignores both")
	check_eq(DebugStartScript.flags(PackedStringArray(["--boss-passive"]), true), {"boss_defeated": false, "play_emerge": false, "boss_teeth": -1}, "the older flags are as they were")
	var state: GameStateScript = GameStateScript.new()
	DebugStartScript.apply_attack_flags(state, both)
	check(state.debug_boss_passive and state.debug_boss_attack == "boil_over", "they reach the game state")
	check(not str(state.to_dict()).contains("passive") and not str(state.to_dict()).contains("boil_over"), "and are never saved")
	state.reset()
	check(not state.debug_boss_passive and state.debug_boss_attack == "", "a new game clears them")
	state.free()
