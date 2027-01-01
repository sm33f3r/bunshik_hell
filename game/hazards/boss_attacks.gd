extends Node
## The boss's attack scheduler (task 3d-2a; data: BossStandInDef "Its attacks", one BossAttackDef per attack). It knows no attack by name: it picks a def from the boss's list and walks its runner
## (a child node, `def.runner`) through idle -> telegraph -> active -> recovery -> idle, one at a time.
## - Task 3d-5b: in Phase 2 the idle gap is `phase2_idle_min_s`..`phase2_idle_max_s`, the four Phase 1 attacks run their telegraph and recovery at `phase2_time_mult` times their time, and the cheese attacks
##   (`needs_melted`) are picked only while the shell is MELTED.
## - Idle gap: `idle_min_s`..`idle_max_s` (a seeded draw). The first attack comes `first_delay_s` after `arm()` (the emerge's end, or the start of a life where the emerge does not play).
## - The pick: weighted among the attacks usable at his distance from the pan; never the same attack more than `max_in_a_row` times running. Nothing usable: it waits and looks again.
## - Inside the boss no new attack starts and a running one is cancelled (its runner freed: no noodles, no waves); the gap restarts when he comes out.
## - Stops for good when the boss is beaten. His death cancels everything (the arena is built anew with the next life, and with it this node: the wait starts over).
## - Each attack can hurt him at most once (`hurt_player`); his i-frames and the roll's apply (Ddeok.hurt refuses). Frozen with the game: it runs on physics frames and `set_enabled(false)` holds it.
## Debug: GameState.debug_boss_passive (--boss-passive): no attacks. debug_boss_attack (--boss-attack=<id>): only that attack (the repeat rule is off).

signal attack_started(id: String)
signal attack_ended(id: String, completed: bool)

enum Phase { IDLE, TELEGRAPH, ACTIVE, RECOVERY, STOPPED }

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const RunnerScript := preload("res://hazards/boss_attack_runner.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")

var enabled: bool = true
var phase: Phase = Phase.IDLE
## It counts down to the first attack only once armed.
var armed: bool = false
## The seconds left of the idle gap, and the seconds the phase has run.
var idle_left: float = 0.0
var phase_t: float = 0.0
## The attack running (null when idle) and its runner.
var current: AttackDefScript = null
## The ids of the attacks that have run, in order.
var history: PackedStringArray = PackedStringArray()
## Debug.
var passive: bool = false
var only_id: String = ""
## Task 3d-3b: the lid's steam stun (hazards/boss_lid.gd; null = none). While it is in use no attack starts, and while it stuns the boss a running one is cancelled.
var lid_stun: Object = null

var _def: BossDefScript
var _ctx: ContextScript
var _inside: InsideScript
var _game_state: Object = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _runner: RunnerScript = null
## Task 3d-5b: the attack as it runs (Phase 2: its telegraph and recovery scaled, `AttackDefScript.timed`); `current` stays the data's own.
var _live: AttackDefScript = null
var _hurt_this_attack: bool = false
var _was_inside: bool = false
## Task 3d-5c: he was stuck in cheese last frame; the next attack's wait (`cheese_stuck_wait_s`) is owed once the running one is over.
var _was_stuck: bool = false
var _owes_wait: bool = false


## Built with the fight. Returns false when the arena's parts are not there.
## `spat` is the pool of spat 떡 (boss_spat.gd) and `lid_fn` gives the arena's lid (both optional: the 떡 spit and the surfaces he stands on use them).
func build(builder: Node, arena_def: ArenaDefScript, boss_def: BossDefScript, boss: BossScript, inside_node: InsideScript, cooking: Object, game_state: Object,
		spat: Object = null, lid_fn: Callable = Callable(), fight: Object = null, sight: Object = null, puddles: Object = null, cup_span_fn: Callable = Callable(), sheets: Object = null) -> bool:
	_def = boss_def
	_inside = inside_node
	_game_state = game_state
	if _def == null or boss == null or not builder.has_method("platform"):
		return false
	_ctx = ContextScript.new()
	_ctx.arena = arena_def
	_ctx.boss_def = boss_def
	_ctx.boss = boss
	_ctx.inside = inside_node
	_ctx.cooking = cooking
	_ctx.wall_l = builder.call("platform", arena_def.pan_wall_left_id)
	_ctx.wall_r = builder.call("platform", arena_def.pan_wall_right_id)
	_ctx.cabinet_l = builder.call("platform", arena_def.wall_platform_ids[0])
	_ctx.cabinet_r = builder.call("platform", arena_def.wall_platform_ids[1])
	_ctx.stove = builder.call("platform", arena_def.stove_platform_id)
	_ctx.counter = builder.call("platform", arena_def.counter_platform_id)
	if _ctx.wall_l == null or _ctx.wall_r == null or _ctx.cabinet_l == null or _ctx.cabinet_r == null or _ctx.stove == null or _ctx.counter == null:
		return false
	for id: String in arena_def.standable_ids():
		var surface: Object = builder.call("platform", id)
		if surface != null:
			_ctx.surfaces.append(surface)
	if not arena_def.shelf_step_ids.is_empty():
		_ctx.step_one = builder.call("platform", arena_def.shelf_step_ids[0])
	_ctx.spat = spat
	_ctx.lid_fn = lid_fn
	_ctx.fight = fight
	_ctx.sight = sight
	_ctx.puddles = puddles
	_ctx.cup_span_fn = cup_span_fn
	_ctx.sheets = sheets
	_ctx.m = float(builder.get("m_per_cm"))
	_ctx.depth = float(builder.get("depth_m"))
	_ctx.player_fn = Callable(self, "_player")
	_ctx.hurt_fn = Callable(self, "hurt_player")
	_rng.seed = _def.attack_seed + (int(game_state.get("game_seed")) if game_state != null else 0)
	_ctx.aim_rng.seed = _rng.seed * 3 + 11
	if game_state != null:
		passive = bool(game_state.get("debug_boss_passive"))
		only_id = String(game_state.get("debug_boss_attack"))
		if only_id != "" and not _ids().has(only_id):
			push_warning("--boss-attack=%s: the boss has no such attack (%s)" % [only_id, ", ".join(_ids())])
	add_to_group("boss_attacks")
	return true


func set_enabled(on: bool) -> void:
	enabled = on


## The first attack comes `first_delay_s` from now.
func arm() -> void:
	if armed or phase == Phase.STOPPED:
		return
	armed = true
	idle_left = _def.attack_first_delay_s


func _ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for def: AttackDefScript in _def.attacks:
		out.append(def.id)
	return out


func phase_name() -> String:
	return String(Phase.keys()[phase]).to_lower()


func runner() -> RunnerScript:
	return _runner


func current_id() -> String:
	return current.id if current != null else ""


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


# --- The pick (static: the fast tests use it) --------------------------------------------------------------------

## The attack to run next, or null: of `attacks`, those usable at `distance_m` (and equal to `only` when it is given), minus the one that has run `max_in_a_row` times in a row at the end of
## `past` (the repeat rule does not apply to a forced `only`); a weighted draw by `rng`. Task 3d-5b: a cheese attack (`needs_melted`) is in the draw only while the shell is `melted`, with `melted_mult` times its weight.
static func pick(attacks: Array, rng: RandomNumberGenerator, past: PackedStringArray, distance_m: float, max_in_a_row: int, only: String = "", limp: bool = false, melted: bool = false, melted_mult: float = 2.0) -> AttackDefScript:
	var pool: Array[AttackDefScript] = []
	var total: float = 0.0
	for entry: Variant in attacks:
		var def: AttackDefScript = entry as AttackDefScript
		if def == null or not def.usable_at(distance_m) or (limp and def.needs_noodles) or def.weight_now(melted, melted_mult) <= 0.0:
			continue
		if only != "":
			if def.id != only:
				continue
		elif _repeated(past, def.id, max_in_a_row):
			continue
		pool.append(def)
		total += def.weight_now(melted, melted_mult)
	if pool.is_empty():
		return null
	var roll: float = rng.randf() * total
	for def: AttackDefScript in pool:
		roll -= def.weight_now(melted, melted_mult)
		if roll <= 0.0:
			return def
	return pool[pool.size() - 1]


## `id` has been the last `max_in_a_row` attacks.
static func _repeated(past: PackedStringArray, id: String, max_in_a_row: int) -> bool:
	if max_in_a_row <= 0 or past.size() < max_in_a_row:
		return false
	for i: int in max_in_a_row:
		if past[past.size() - 1 - i] != id:
			return false
	return true


# --- Hurting him ---------------------------------------------------------------------------------------------

## The runner's hit: his own rules decide (i-frames, a roll, held inside); a hit that lands is the attack's only one.
func hurt_player(half_hearts: int, source_x: float) -> bool:
	if _hurt_this_attack:
		return false
	var body: Node3D = _player()
	if body == null or not body.has_method("hurt"):
		return false
	var landed: bool = bool(body.call("hurt", half_hearts, source_x))
	if landed:
		_hurt_this_attack = true
	return landed


# --- Each frame ----------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or _def == null or phase == Phase.STOPPED:
		return
	if _beaten():
		stop()
		return
	var body: Node3D = _player()
	if body == null:
		return
	if _dead(body) or _inside_now():
		_pause_for_inside(body)
		return
	if _was_inside:
		_was_inside = false
		idle_left = _gap_after_exit() # he came out: a short gap (task 3d-2c), not the full idle one
	if _lid_stunned():
		if phase != Phase.IDLE:
			_finish(false) # the lid is on the mass: a running attack is cancelled, none starts
		return
	if _remelting():
		if phase != Phase.IDLE:
			_finish(false) # task 3d-5a: the re-melt at the spare burner: a running attack is cancelled and none starts while it lasts
		return
	var stuck_now: bool = _stuck_in_cheese()
	if stuck_now:
		_was_stuck = true
	elif _was_stuck:
		_was_stuck = false # task 3d-5c: he is free: the next attack waits `cheese_stuck_wait_s`
		if phase == Phase.IDLE:
			idle_left = _def.cheese_stuck_wait_s
		else:
			_owes_wait = true
	if phase == Phase.IDLE and stuck_now:
		return # task 3d-5c: no new attack starts while he is stuck in cheese (the wait does not count)
	if phase == Phase.IDLE and _lid_in_use():
		return # the lid flies to the boss or back: no attack starts (the wait counts again once it has landed)
	if current != null and current.needs_noodles and phase != Phase.IDLE and _limp_now():
		_finish(false) # the noodles hang limp: a running lash is cancelled (nothing of it is left)
	if current != null and current.needs_melted and phase == Phase.TELEGRAPH and not _melted_now():
		_finish(false) # task 3d-5b: the shell stopped being MELTED (water, time, the lid): a cheese attack still in its telegraph is cancelled (one already in the air finishes)
	if passive or not armed:
		return
	match phase:
		Phase.IDLE:
			_step_idle(body, delta)
		Phase.TELEGRAPH:
			phase_t += delta
			_runner.step_telegraph(phase_t, delta)
			if phase_t >= _live.telegraph_s:
				_enter(Phase.ACTIVE)
				_runner.begin_active()
		Phase.ACTIVE:
			phase_t += delta
			_runner.step_active(phase_t, delta)
			if phase_t >= _live.active_s and _runner.active_done():
				_enter(Phase.RECOVERY)
				_runner.begin_recovery()
		Phase.RECOVERY:
			phase_t += delta
			_runner.step_recovery(phase_t, delta)
			if phase_t >= _live.recovery_s:
				_finish(true)


func _step_idle(body: Node3D, delta: float) -> void:
	idle_left -= delta
	if idle_left > 0.0:
		return
	var picked: AttackDefScript = pick(_def.attacks, _rng, history, _ctx.reach_distance(body.global_position.x), _def.attack_max_in_a_row, only_id, _limp_now(), _melted_now(), _def.cheese_weight_mult)
	if picked == null or picked.runner == null:
		return # nothing can be used right now: it looks again next frame
	current = picked
	_live = (picked.timed(_def.phase2_time_mult) as AttackDefScript) if _phase_two() else picked # task 3d-5b: Phase 2 runs the Phase 1 attacks faster
	_hurt_this_attack = false
	_runner = picked.runner.new() as RunnerScript
	_runner.name = "Run_" + picked.id
	add_child(_runner)
	_runner.setup(_live, _ctx)
	_enter(Phase.TELEGRAPH)
	_runner.begin_telegraph()
	attack_started.emit(picked.id)


func _enter(next: Phase) -> void:
	phase = next
	phase_t = 0.0


## He is inside the boss (or dead): a running attack is cancelled, and the gap starts again when he is out.
func _pause_for_inside(body: Node3D) -> void:
	if phase != Phase.IDLE:
		_finish(false)
	if _dead(body):
		return
	_was_inside = true


## The attack is over (done, or cancelled): its runner goes, nothing of it is left.
func _finish(completed: bool) -> void:
	var id: String = current.id if current != null else ""
	if _runner != null:
		_runner.cancel()
		remove_child(_runner)
		_runner.free()
		_runner = null
	if completed and id != "":
		history.append(id)
	current = null
	_live = null
	phase = Phase.IDLE
	phase_t = 0.0
	idle_left = _gap()
	if _owes_wait:
		_owes_wait = false
		idle_left = maxf(idle_left, _def.cheese_stuck_wait_s)
	if id != "":
		attack_ended.emit(id, completed)


## The next attack starts `seconds` from now (the lid has landed: task 3d-3b).
func set_idle_left(seconds: float) -> void:
	idle_left = maxf(seconds, 0.0)


func _lid_stunned() -> bool:
	return lid_stun != null and is_instance_valid(lid_stun) and bool(lid_stun.call("is_stunned"))


func _lid_in_use() -> bool:
	return lid_stun != null and is_instance_valid(lid_stun) and bool(lid_stun.call("in_use"))


## Stops for good (the boss is beaten): whatever runs is cancelled.
func stop() -> void:
	if phase != Phase.IDLE:
		_finish(false)
	phase = Phase.STOPPED


## Cancels what runs and goes back to idle (a death).
func cancel_all() -> void:
	if phase != Phase.IDLE and phase != Phase.STOPPED:
		_finish(false)


## After he comes out of the boss: the next attack starts this soon (`attack_after_exit_min_s`..`attack_after_exit_max_s`).
func _gap_after_exit() -> float:
	return _rng.randf_range(_def.attack_after_exit_min_s, maxf(_def.attack_after_exit_max_s, _def.attack_after_exit_min_s))


func _gap() -> float:
	if _phase_two():
		return _rng.randf_range(_def.phase2_idle_min_s, maxf(_def.phase2_idle_max_s, _def.phase2_idle_min_s)) # task 3d-5b
	return _rng.randf_range(_def.attack_idle_min_s, maxf(_def.attack_idle_max_s, _def.attack_idle_min_s))


## Task 3d-5b: the fight is in Phase 2 (the cheese order is over).
func _phase_two() -> bool:
	return _ctx != null and _ctx.fight != null and is_instance_valid(_ctx.fight) and bool(_ctx.fight.call("is_phase_two"))


## Task 3d-5b: the cheese shell is MELTED (no shell, or none yet: false).
func _melted_now() -> bool:
	return _ctx != null and _ctx.fight != null and is_instance_valid(_ctx.fight) and String(_ctx.fight.call("shell_state")) == "melted"


func _beaten() -> bool:
	return _game_state != null and bool(_game_state.get("boss_defeated"))


## Task 3d-3a: the noodles hang limp (water): the lash is not picked, and one that runs is cancelled.
func _limp_now() -> bool:
	return _ctx != null and _ctx.fight != null and is_instance_valid(_ctx.fight) and bool(_ctx.fight.call("is_limp"))


## Task 3d-5a: the boss is re-melting its cheese at the spare burner (the shell's cycle): no attack runs.
func _remelting() -> bool:
	return _ctx != null and _ctx.fight != null and is_instance_valid(_ctx.fight) and bool(_ctx.fight.call("is_remelting"))


## Task 3d-5c: cheese holds him (a curtain's sheet or the blanket): BossCheeseSheets says so.
func _stuck_in_cheese() -> bool:
	return _ctx != null and _ctx.sheets != null and is_instance_valid(_ctx.sheets) and bool(_ctx.sheets.call("holds_him"))


func _inside_now() -> bool:
	return is_instance_valid(_inside) and _inside.inside


func _dead(body: Node3D) -> bool:
	return String(body.call("state_name")) == "dead"


func _exit_tree() -> void:
	if _runner != null and is_instance_valid(_runner):
		_runner.cancel()
