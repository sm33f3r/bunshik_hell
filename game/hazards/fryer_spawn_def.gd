extends Resource
## How the K4 fryer keeps putting out 튀김 (hazards/fryer_spawner.gd), as data. Every number 🟡. Random within the ranges
## below, from the run's seed and the life's number (--seed fixes it; every life rolls anew).
##
## Each spawn: wait a random INTERVAL (counted only while he is within `active_range_m` of the fryer); if `max_alive`
## fryer 튀김 are alive it waits for a place; then a BUBBLE cluster in the oil of a random vat for `telegraph_s` (the
## telegraph); then a 튀김 (a weighted pick) arcs out of the oil (a ballistic arc, its top `apex_over_rim_cm` over the
## rims) to a random landing spot in one of the landing ranges. Not destroyable, no shutoff.

const EnemyDefScript := preload("res://enemies/enemy_def.gd")

@export_group("Rolls")
## Seconds from one spawn (or from the start) to the next telegraph.
@export var interval_min_s: float = 6.0
@export var interval_max_s: float = 10.0
## No more than this many fryer 튀김 alive at once (the frozen tray's do not count).
@export var max_alive: int = 3
## The bubble cluster before every spawn.
@export var telegraph_s: float = 1.0

@export_group("Pieces")
## What may come out: the EnemyDef ids of `piece_defs` -> weight (a weight of 0 never comes up).
@export var weights: Dictionary = {"fried_small": 60.0, "fried_medium": 30.0, "fried_large": 10.0}
@export var piece_defs: Array[EnemyDefScript] = []

@export_group("Where")
## Where a 튀김 may land: x ranges in real cm from the fryer's left end (negative: left of it), on the floor lane. A range is
## picked with a weight equal to its length, then a spot in it. The progress graph checks they are open floor.
@export var landing_ranges_cm: Array[Vector2] = [Vector2(-115.0, -90.0), Vector2(90.0, 125.0)]
## The top of the arc, over the rim top (real cm).
@export var apex_over_rim_cm: float = 30.0
## A bubble cluster (and the launch) keeps this far from a vat's walls (real cm).
@export var wall_margin_cm: float = 5.0
## The spawner's clock only runs while he is this close (metres) to the fryer's ends: the section is built long before.
@export var active_range_m: float = 45.0

@export_group("Look")
@export var bubble_count: int = 7
@export var bubble_size_cm: float = 1.4
@export var bubble_spread_cm: float = 6.0
@export var bubble_color: Color = Color(1.0, 0.86, 0.45, 0.9)


## The EnemyDef with this id (null when there is none).
func piece_def(id: String) -> EnemyDefScript:
	for def: EnemyDefScript in piece_defs:
		if def != null and def.id == id:
			return def
	return null
