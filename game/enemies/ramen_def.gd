class_name RamenDef
extends "res://enemies/enemy_def.gd"
## A 라면 that fights back (the first one is a mini-boss): its size, its lash, how water swells it and
## its first appearance. It creeps at `creep_speed_mps` (EnemyDef). All numbers 🟡.

const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")

@export_group("Body")
## Real centimetres (times the world scale), before any swell.
@export var width_cm: float = 8.0
@export var height_cm: float = 7.0

@export_group("Notice")
## It waits at its spot until it is on screen AND the 떡 is within this many metres along the lane
## (the second part only keeps a camera that is still catching up from waking it); then it never stops.
@export var notice_max_distance_m: float = 20.0

@export_group("Lash")
@export var lash_range_m: float = 4.0
## The warning before the strands strike (steam puff, strands coiling back).
@export var lash_telegraph_s: float = 0.6
## How long the strands stay out (they hurt once).
@export var lash_strike_s: float = 0.2
## From the end of one lash to the next warning.
@export var lash_cooldown_s: float = 1.8
@export var lash_damage_half_hearts: int = 2
## The strands reach from the floor up to here: a jump over them is a dodge.
@export var lash_height_m: float = 1.1

@export_group("Swell")
## Pours that make it collapse.
@export var swell_stages: int = 3
## Speed multiplier and size at stage 1, 2, ... (the stages before the collapse).
@export var swell_speed: PackedFloat32Array = PackedFloat32Array([0.7, 0.45])
@export var swell_scale: PackedFloat32Array = PackedFloat32Array([1.3, 1.6])
## A stage wears off after this long without a new pour.
@export var swell_wear_off_s: float = 8.0
## How long it takes to slump into the soggy heap.
@export var collapse_s: float = 1.2

@export_group("First appearance")
## Played the first time it is on screen (null = none).
@export var intro_cutscene: CutsceneDefScript


## The speed multiplier at a swell stage (0 = not swollen).
func speed_at(swell_stage: int) -> float:
	if swell_stage <= 0 or swell_speed.is_empty():
		return 1.0
	return swell_speed[mini(swell_stage, swell_speed.size()) - 1]


func scale_at(swell_stage: int) -> float:
	if swell_stage <= 0 or swell_scale.is_empty():
		return 1.0
	return swell_scale[mini(swell_stage, swell_scale.size()) - 1]
