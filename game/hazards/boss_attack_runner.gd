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
