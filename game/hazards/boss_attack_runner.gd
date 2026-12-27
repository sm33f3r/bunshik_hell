extends Node3D
## The base of an attack's runner (task 3d-2a): the scheduler (boss_attacks.gd) makes one per attack, a child of itself, and calls these in order. `t` is the seconds the phase has run.
## Whatever a runner builds is its own child (or reset in `cancel`), so freeing it leaves nothing behind. It is frozen with the scheduler (the game paused, the arena switched off).

const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")

var attack: AttackDefScript
var ctx: ContextScript


func setup(def: AttackDefScript, context: ContextScript) -> void:
	attack = def
	ctx = context


## Task 3d-3a: a blind boss aims at a spot, not at him: the x this attack aims at. His own x while the boss sees; else a spot at least `blind_min_distance_m` from him on the fight level and in this attack's
## reach, kept for the attack (drawn again when he has come within that distance of it, or when `fresh` asks for a new one: each rice cake of the spit).
var _blind_x: float = INF


func aim_x(him_x: float, fresh: bool = false) -> float:
	if ctx == null or not ctx.is_blind():
		_blind_x = INF
		return him_x
	if fresh or _blind_x == INF or absf(_blind_x - him_x) < ctx.boss_def.blind_min_distance_m:
		_blind_x = ctx.blind_spot(him_x, attack.range_m)
	return _blind_x


func begin_telegraph() -> void:
	pass


func step_telegraph(_t: float, _delta: float) -> void:
	pass


func begin_active() -> void:
	pass


func step_active(_t: float, _delta: float) -> void:
	pass


## The hit is over (the scheduler also waits for `active_s`).
func active_done() -> bool:
	return true


func begin_recovery() -> void:
	pass


func step_recovery(_t: float, _delta: float) -> void:
	pass


## Cut short (he went inside the boss, died, the boss is beaten) or finished: undo what was changed outside this node (the sauce's agitation, the mass's swell).
func cancel() -> void:
	pass


func _exit_tree() -> void:
	cancel()
