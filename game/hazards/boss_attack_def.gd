extends Resource
## One of the cheese-rabokki boss's attacks, as data (task 3d-2a; the boss def lists them: BossStandInDef.attacks). The scheduler (boss_attacks.gd) knows nothing about any one attack:
## it picks a def, makes `runner` (a script extending boss_attack_runner.gd) and walks it through idle -> telegraph -> active -> recovery. A new attack is a new def and a new runner, listed in
## the boss's data. Every number is a guess (🟡) until a playtest; real sizes, where a subclass has one, are marked 🔍.

## The attack's name (the debug option --boss-attack=<id> and the tests use it).
@export var id: String = ""
## The seconds of the warning (the boss shows what is coming), of the hit, and of the wind-down in which nothing hurts. The hit lasts at least `active_s` and until its runner says it is done
## (a wave runs on until it has reached the walls).
@export var telegraph_s: float = 1.0
@export var active_s: float = 0.2
@export var recovery_s: float = 0.5
## The damage in half-hearts (2 = a heart). One attack hurts him at most once.
@export var damage: int = 1
## He must be within this many metres of the pan's outer wall (either side; 0 inside the pan's span) for the attack to be picked. 0 = no limit.
@export var range_m: float = 0.0
## How likely it is to be picked, next to the others (0 = never).
@export var weight: float = 1.0
## Task 3d-3a: it uses the boss's noodles (the lash). While they hang limp (water on them) it is never picked, and one that runs is cancelled.
@export var needs_noodles: bool = false
## Task 3d-5b: a cheese attack: usable only while the cheese shell is MELTED (never picked in any other state; double weight while MELTED, `BossStandInDef.cheese_weight_mult`). One in its telegraph is cancelled
## when the shell stops being MELTED (water, time, the lid); one already in the air finishes.
@export var needs_melted: bool = false
## Task 3d-5b: in Phase 2 its telegraph and recovery run at `BossStandInDef.phase2_time_mult` times their time (the four Phase 1 attacks; the cheese attacks are Phase 2's own and keep theirs).
@export var phase2_speeds_up: bool = true
## The script that runs it (extends boss_attack_runner.gd).
@export var runner: Script


## Can it be picked with him this far from the pan's outer wall?
func usable_at(distance_m: float) -> bool:
	return weight > 0.0 and (range_m <= 0.0 or distance_m <= range_m)


## The weight in the draw: 0 for a cheese attack unless the shell is MELTED, then `melted_mult` times its weight (`needs_melted` false: its weight).
func weight_now(melted: bool, melted_mult: float) -> float:
	if needs_melted:
		return weight * melted_mult if melted else 0.0
	return weight


## This attack as it runs in Phase 2: a copy whose telegraph and recovery are `mult` times as long (itself when it does not speed up or `mult` is 1). The active time and every other number stay.
func timed(mult: float) -> Resource:
	if not phase2_speeds_up or is_equal_approx(mult, 1.0):
		return self
	var copy: Resource = duplicate()
	copy.set("telegraph_s", telegraph_s * mult)
	copy.set("recovery_s", recovery_s * mult)
	return copy
