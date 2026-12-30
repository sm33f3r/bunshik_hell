extends "res://tests/base_test.gd"
## Task 3d-5a (the cheese shell and the spare burner), fast checks on fresh instances (no autoload state): its numbers are in data (data/arena/boss_shell.tres) and not in code; the healing never takes the boss
## above 16 teeth; the states come in their order (MELTED, HARD, CRACKED, the re-melt, MELTED again) with and without the 고추장 tin on the spare burner; each state answers a hit as it should; the lid's
## stun stops the clock; the debug option --boss-shell. The real-input versions: physics/test_boss_shell_run.gd and physics/test_boss_shell_remelt_run.gd.

const DefScript := preload("res://hazards/boss_shell_def.gd")
const CycleScript := preload("res://hazards/boss_shell_cycle.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const GameStateScript := preload("res://systems/game_state.gd")

const SHELL_PATH := "res://data/arena/boss_shell.tres"
const DT: float = 1.0 / 60.0

const FORMING: int = CycleScript.State.FORMING
const MELTED: int = CycleScript.State.MELTED
const HARD: int = CycleScript.State.HARD
const CRACKED: int = CycleScript.State.CRACKED
const REMELT: int = CycleScript.State.REMELT


func _def() -> DefScript:
	return load(SHELL_PATH) as DefScript


func _cycle(initial: int = MELTED) -> CycleScript:
	var cycle: CycleScript = CycleScript.new(_def())
	cycle.start(initial as CycleScript.State)
	return cycle


## Runs `seconds` of game time in physics steps.
func _run(cycle: CycleScript, seconds: float, blocked: bool = false, frozen: bool = false) -> void:
	for i: int in roundi(seconds / DT):
		cycle.step(DT, blocked, frozen, true)


## Runs until the state is `wanted` (at most `limit` seconds); the seconds it took.
func _until(cycle: CycleScript, wanted: int, limit: float, blocked: bool = false) -> float:
	var steps: int = 0
	while int(cycle.state) != wanted and steps < roundi(limit / DT):
		cycle.step(DT, blocked, false, true)
		steps += 1
	return float(steps) * DT


# --- The values are data ----------------------------------------------------------------------------------------

func test_every_number_of_the_shell_is_in_its_data_file_and_the_boss_data_points_at_it() -> void:
	var def: DefScript = _def()
	check(def != null, "data/arena/boss_shell.tres loads")
	check_eq(def.melted_s, 10.0, "MELTED lasts 10 s")
	check_eq(def.hard_s, 6.0, "HARD lasts 6 s")
	check_eq(def.cracked_s, 12.0, "CRACKED lasts 12 s")
	check_eq(def.telegraph_s, 1.5, "the re-melt's telegraph is 1.5 s")
	check_eq(def.hold_s, 2.0, "its cheese is held in the flame 2.0 s")
	check_eq(def.heal_teeth, 2, "2 teeth grow back")
	check_eq(def.heal_cap, 16, "never above 16")
	check(def.wiggle_required >= 8 and def.wiggle_required <= 16, "the wiggle out of the seal is %d alternations: about 1.5 s of steady mashing (8 to 11 a second)" % def.wiggle_required)
	check(def.problems().is_empty(), "the numbers make sense: " + ", ".join(def.problems()))
	check(def.attack_after_s <= 1.0, "the next attack comes within 1.0 s of the re-melt")
	check(def.crack_hair_cm <= 0.2 and def.crack_hair_cm < def.crack_wide_cm, "the hairline crack is a real hairline (🔍 0.15 cm) and the cracked ones are wider")
	check(def.crack_sources.has("roll") and def.crack_sources.has("slam") and def.crack_sources.has("spit") and def.crack_sources.has("air_roll") and def.crack_sources.has("lid"), "a roll, a slam, a 떡, the mid-air roll inside and the lid all crack it")
	var boss: BossDefScript = load("res://data/arena/boss_stand_in.tres") as BossDefScript
	check(boss.shell == def or (boss.shell != null and boss.shell.resource_path == SHELL_PATH), "the boss's data points at the shell data")
	check(boss.cheese_order != null, "(and it has the order that starts phase 2)")


func test_the_shells_scripts_hold_no_game_number_of_the_cycle() -> void:
	var source: String = FileAccess.get_file_as_string("res://hazards/boss_shell_cycle.gd")
	for word: String in ["10.0", "6.0", "12.0", "1.5", "2.0"]:
		check(not source.contains(" " + word), "the cycle's code has no literal " + word)


# --- The healing -------------------------------------------------------------------------------------------------

func test_the_healing_gives_two_teeth_and_never_takes_the_boss_above_sixteen() -> void:
	var def: DefScript = _def()
	for teeth: int in range(0, 25):
		var grown: int = def.healed_teeth(teeth)
		check(grown >= 0 and grown <= 2, "%d teeth: %d grow back (never more than 2)" % [teeth, grown])
		check(teeth + grown <= 16 or grown == 0, "%d teeth + %d is not above 16" % [teeth, grown])
	check_eq(def.healed_teeth(5), 2, "5 teeth: 2")
	check_eq(def.healed_teeth(14), 2, "14 teeth: 2 (16)")
	check_eq(def.healed_teeth(15), 1, "15 teeth: only 1")
	check_eq(def.healed_teeth(16), 0, "16 teeth: none")
	check_eq(def.healed_teeth(20), 0, "20 teeth (a debug start): none, and nothing is taken away")


# --- The order of the states -------------------------------------------------------------------------------------

func test_without_the_tin_it_goes_melted_hard_remelt_melted_and_a_crack_adds_cracked() -> void:
	var def: DefScript = _def()
	var cycle: CycleScript = _cycle(FORMING)
	_run(cycle, 5.0)
	check_eq(int(cycle.state), MELTED, "the shell starts at MELTED as soon as the cheese is melted")
	cycle = _cycle(FORMING)
	var waiting: CycleScript = _cycle(FORMING)
	waiting.step(DT, false, false, false)
	check_eq(int(waiting.state), FORMING, "while the shreds still melt the shell is not there yet")
	var melted_for: float = _until(cycle, HARD, 20.0)
	check(absf(melted_for - def.melted_s - DT * 2.0) < 0.1, "MELTED lasts 10 s (%.2f)" % melted_for)
	# A HARD that is not cracked goes to the re-melt after 6 s ...
	var hard_for: float = _until(cycle, REMELT, 20.0)
	check(absf(hard_for - def.hard_s) < 0.1, "HARD lasts 6 s (%.2f)" % hard_for)
	check_eq(int(cycle.from_state), HARD, "the re-melt came from a HARD that ran out")
	var remelt_for: float = _until(cycle, MELTED, 20.0)
	check(absf(remelt_for - (def.telegraph_s + def.reach_s + def.hold_s + def.return_s)) < 0.1, "the re-melt takes the telegraph, the reach, the hold and the way back (%.2f s)" % remelt_for)
	check_eq(cycle.remelts_done, 1, "one re-melt done")
	check_eq(cycle.history.slice(1, 5), [MELTED, HARD, REMELT, MELTED] as Array[int], "the order: MELTED, HARD, the re-melt, MELTED")
	# ... a cracked one goes through CRACKED (12 s) first.
	cycle = _cycle(HARD)
	check_eq(cycle.hit("slam"), "crack", "a slam cracks it")
	check_eq(int(cycle.state), CRACKED, "CRACKED")
	var cracked_for: float = _until(cycle, REMELT, 30.0)
	check(absf(cracked_for - def.cracked_s) < 0.1, "CRACKED lasts 12 s (%.2f)" % cracked_for)
	check_eq(int(cycle.from_state), CRACKED, "the re-melt came from CRACKED")
	_until(cycle, MELTED, 20.0)
	check_eq(cycle.history, [HARD, CRACKED, REMELT, MELTED] as Array[int], "the order: HARD, CRACKED, the re-melt, MELTED")
	check_eq(cycle.remelts_done, 1, "healed once")


func test_the_remelts_phases_run_in_order_for_the_datas_seconds() -> void:
	var def: DefScript = _def()
	var cycle: CycleScript = _cycle(CRACKED)
	var seen: Array[int] = []
	cycle.remelt_phase_changed.connect(func(phase: int) -> void: seen.append(phase))
	_until(cycle, REMELT, 20.0)
	var lean: float = 0.0
	while cycle.remelt_phase == CycleScript.Remelt.LEAN:
		cycle.step(DT, false, false, true)
		lean += DT
	check(absf(lean - def.telegraph_s) < 0.05, "the lean (the telegraph) is 1.5 s (%.2f)" % lean)
	var reach: float = 0.0
	while cycle.remelt_phase == CycleScript.Remelt.REACH:
		cycle.step(DT, false, false, true)
		reach += DT
	var hold: float = 0.0
	while cycle.remelt_phase == CycleScript.Remelt.HOLD:
		cycle.step(DT, false, false, true)
		hold += DT
	check(absf(hold - def.hold_s) < 0.05, "its cheese is held in the flame 2.0 s (%.2f)" % hold)
	check(absf(reach - def.reach_s) < 0.05, "the reach is %.1f s" % def.reach_s)
	check_eq(seen, [CycleScript.Remelt.LEAN, CycleScript.Remelt.REACH, CycleScript.Remelt.HOLD, CycleScript.Remelt.RETURN] as Array[int], "lean, reach, hold, return")


func test_with_the_tin_there_is_no_remelt_ever_a_hard_lasts_until_cracked_and_a_cracked_for_good() -> void:
	# The tin landed in MELTED: it goes HARD and stays HARD.
	var cycle: CycleScript = _cycle(MELTED)
	_run(cycle, 1.0, true)
	_until(cycle, HARD, 20.0, true)
	_run(cycle, 120.0, true)
	check_eq(int(cycle.state), HARD, "a HARD stays HARD for two minutes: it lasts until it is cracked")
	check_eq(cycle.remelts_done + cycle.remelts_cancelled, 0, "and no re-melt came")
	check_eq(cycle.hit("roll_in"), "crack", "cracked")
	_run(cycle, 300.0, true)
	check_eq(int(cycle.state), CRACKED, "a CRACKED stays CRACKED for the rest of the fight")
	check_eq(cycle.history, [MELTED, HARD, CRACKED] as Array[int], "MELTED, HARD, CRACKED and no more")
	# The tin landed in CRACKED (its clock had run for a while).
	cycle = _cycle(CRACKED)
	_run(cycle, 8.0)
	_run(cycle, 100.0, true)
	check_eq(int(cycle.state), CRACKED, "the tin in CRACKED: it stays")


func test_the_tin_during_a_remelt_cancels_it_with_no_healing_and_none_comes_again() -> void:
	for from_state: int in [CRACKED, HARD]:
		var cycle: CycleScript = _cycle(from_state)
		var done: Array[int] = [0]
		var cancelled: Array[int] = [0]
		cycle.remelt_finished.connect(func() -> void: done[0] += 1)
		cycle.remelt_cancelled.connect(func() -> void: cancelled[0] += 1)
		_until(cycle, REMELT, 30.0)
		_run(cycle, 2.0) # (into the reach: it is in progress)
		check_eq(int(cycle.state), REMELT, "the re-melt is under way (from state %d)" % from_state)
		_run(cycle, 0.1, true)
		check_eq(int(cycle.state), from_state, "the tin cancels it: back to the state it came from")
		check_eq(cancelled[0], 1, "cancelled once")
		check_eq(done[0], 0, "no healing (it never finished)")
		_run(cycle, 200.0, true)
		check_eq(int(cycle.state), from_state, "and it never re-melts again")
		check_eq(cycle.remelts_done, 0, "none done")
	# A HARD that was cracked afterwards stays CRACKED for the rest of the fight.
	var hard: CycleScript = _cycle(HARD)
	_until(hard, REMELT, 30.0)
	_run(hard, 0.1, true)
	check_eq(int(hard.state), HARD, "HARD again")
	check_eq(hard.hit("air_roll"), "crack", "cracked")
	_run(hard, 100.0, true)
	check_eq(int(hard.state), CRACKED, "CRACKED for good")


func test_the_lids_stun_stops_the_clock_but_not_the_tins_answer() -> void:
	var def: DefScript = _def()
	var cycle: CycleScript = _cycle(MELTED)
	_run(cycle, 9.0)
	_run(cycle, 30.0, false, true)
	check_eq(int(cycle.state), MELTED, "30 s of stun: still MELTED")
	_run(cycle, 1.2)
	check_eq(int(cycle.state), HARD, "and the 1 s that were left finish it")
	var remelt: CycleScript = _cycle(CRACKED)
	_until(remelt, REMELT, 30.0)
	_run(remelt, 1.0)
	var phase: int = int(remelt.remelt_phase)
	var at: float = remelt.remelt_t
	_run(remelt, 20.0, false, true)
	check(int(remelt.state) == REMELT and int(remelt.remelt_phase) == phase and absf(remelt.remelt_t - at) < 0.0001, "a re-melt does not move while the lid stuns the boss")
	remelt.step(DT, true, true, true)
	check_eq(int(remelt.state), CRACKED, "(the tin still cancels it)")
	check(def.crack_grace_s > 0.0, "(a crack has its grace)")


# --- What each state does with a hit -------------------------------------------------------------------------------

func test_each_state_answers_a_hit_as_the_rules_say() -> void:
	for source: String in ["roll_in", "slam", "spit", "air_roll"]:
		check_eq(_cycle(FORMING).hit(source), "pass", "FORMING, %s: as in phase 1" % source)
		check_eq(_cycle(CRACKED).hit(source), "pass", "CRACKED, %s: the teeth are open" % source)
		check_eq(_cycle(MELTED).hit(source), "stretch", "MELTED, %s: it stretches, no tooth" % source)
		var hard: CycleScript = _cycle(HARD)
		check_eq(hard.hit(source), "crack", "HARD, %s: it cracks" % source)
		check_eq(int(hard.state), CRACKED, "and is CRACKED")
		var remelt: CycleScript = _cycle(CRACKED)
		_until(remelt, REMELT, 30.0)
		check_eq(remelt.hit(source), "none", "the re-melt, %s: nothing lands" % source)
	check_eq(_cycle(MELTED).roll_into(), "enter", "a roll in at MELTED takes him in")
	check_eq(_cycle(CRACKED).roll_into(), "enter", "a roll in at CRACKED takes him in")
	var rolled: CycleScript = _cycle(HARD)
	check_eq(rolled.roll_into(), "bounce", "a roll into HARD bounces him back")
	check_eq(int(rolled.state), CRACKED, "and cracks it")
	check(_cycle(MELTED).is_sealed() and _cycle(HARD).is_sealed() and not _cycle(CRACKED).is_sealed() and not _cycle(FORMING).is_sealed(), "he is sealed in at MELTED and HARD only")


func test_water_hardens_melted_at_once_and_the_lid_cracks_hard() -> void:
	var cycle: CycleScript = _cycle(MELTED)
	_run(cycle, 3.0)
	check(cycle.water(), "water on MELTED")
	check_eq(int(cycle.state), HARD, "turns it HARD at once")
	check_eq(cycle.t, 0.0, "with its own 6 s")
	check(not cycle.water(), "water on HARD does nothing")
	check(cycle.lid_landed(), "the lid landing on HARD")
	check_eq(int(cycle.state), CRACKED, "cracks it")
	check(not cycle.lid_landed() and not _cycle(MELTED).lid_landed(), "the lid does nothing to the others")
	check(not _cycle(CRACKED).water() and not _cycle(FORMING).water(), "nor does water")


# --- The debug option ----------------------------------------------------------------------------------------------

func test_the_debug_option_boss_shell_is_read_in_a_debug_build_only_and_never_saved() -> void:
	for state: String in ["melted", "hard", "cracked", "off"]:
		var flags: Dictionary = DebugStartScript.attack_flags(PackedStringArray(["--boss-shell=" + state]), true)
		check_eq(flags["boss_shell"], state, "--boss-shell=%s is read" % state)
	check_eq(DebugStartScript.attack_flags(PackedStringArray([]), true)["boss_shell"], "", "none given: none")
	check_eq(DebugStartScript.attack_flags(PackedStringArray(["--boss-shell=soft"]), true)["boss_shell"], "", "a state it does not know is ignored")
	check_eq(DebugStartScript.attack_flags(PackedStringArray(["--boss-shell=hard"]), false)["boss_shell"], "", "a release build ignores it")
	var state: GameStateScript = GameStateScript.new()
	DebugStartScript.apply_attack_flags(state, DebugStartScript.attack_flags(PackedStringArray(["--boss-shell=cracked"]), true))
	check_eq(state.debug_boss_shell, "cracked", "it reaches the game state")
	state.reset()
	check_eq(state.debug_boss_shell, "", "a new game clears it")
	check(not str(state.to_dict()).contains("boss_shell") and not str(state.to_dict()).contains("cracked"), "and it is never saved")
	state.free()
