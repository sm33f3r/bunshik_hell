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

@export_group("Hop")
## The most it can hop up (feet to the top it lands on); anything taller stops it. It also hops down this far.
@export var chase_hop_height_m: float = 1.6
## The widest gap between two platforms it hops across.
@export var chase_hop_gap_m: float = 2.5
## The warning before each hop (it crouches).
@export var chase_hop_crouch_s: float = 0.25
## How fast it travels through a hop.
@export var chase_hop_speed_mps: float = 6.0
## From a landing to the next crouch.
@export var chase_hop_cooldown_s: float = 0.6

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

@export_group("Pin and tear")
## A heavy object that pins it tears its pin_points off these when the pin ends; none left = dead.
## What is left is only this life's (never saved).
@export var body_points: int = 10
## It is drawn (and its lash reaches) points / body_points of full size, never less than this.
@export var min_size_scale: float = 0.4
## While pinned its strands only reach this far (times the same scale).
@export var pinned_lash_range_m: float = 1.8

@export_group("Countdown")
## On: once it is down to countdown_max_points or fewer it only lives countdown_s_per_point x points.
@export var countdown_enabled: bool = false
@export var countdown_max_points: int = 5
@export var countdown_s_per_point: float = 10.0

@export_group("First appearance")
## Played the first time it is on screen (null = none).
@export var intro_cutscene: CutsceneDefScript


## The speed multiplier at a swell stage (0 = not swollen).
func speed_at(swell_stage: int) -> float:
	if swell_stage <= 0 or swell_speed.is_empty():
		return 1.0
	return swell_speed[mini(swell_stage, swell_speed.size()) - 1]


## How big it is with this many body points left (1.0 = whole).
func size_factor(points: int) -> float:
	return clampf(float(points) / float(maxi(body_points, 1)), min_size_scale, 1.0)


## Seconds it has left to live with this many points; -1 = no countdown.
func countdown_s(points: int) -> float:
	if not countdown_enabled or points <= 0 or points > countdown_max_points:
		return -1.0
	return countdown_s_per_point * float(points)


func scale_at(swell_stage: int) -> float:
	if swell_stage <= 0 or swell_scale.is_empty():
		return 1.0
	return swell_scale[mini(swell_stage, swell_scale.size()) - 1]
