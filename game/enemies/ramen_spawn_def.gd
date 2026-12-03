class_name RamenSpawnDef
extends Resource
## How the later 라면 turn up in a stretch of the kitchen (enemies/ramen_spawner.gd). All of it random within
## the ranges below, from the run's seed. Data: data/spawns/ramen_spawn_k1.tres. All numbers 🟡.
##
## Every spawn: wait a random INTERVAL; then a random TRIGGER (timer: at once; zone: the next time he enters one
## of the zones; grab_end: the next time a worker's chopsticks let go of him) releases it; a random SOURCE (a cup,
## a bowl or a pair of chopsticks, each with its weight) gets a one-second telegraph (the lid rattles / a strand
## dangles); then the 라면 comes out. At most `max_alive` at once and `total` per life, both rolled/kept per life.

## The 라면 that is spawned (a scene with a RamenDef that has the countdown on).
@export var ramen_scene: PackedScene

@export_group("Rolls")
## Seconds from one spawn (or from the start) to the moment the next may be released.
@export var interval_min_s: float = 8.0
@export var interval_max_s: float = 20.0
## How many come in one life (rolled once per life, both ends included).
@export var total_min: int = 3
@export var total_max: int = 6
## No more than this many alive at once: a spawn waits for a free place.
@export var max_alive: int = 2
## The warning before every spawn.
@export var telegraph_s: float = 1.0

@export_group("Weights")
## Weighted picks (a weight of 0 never comes up). Source kinds: "cup", "bowl", "chopsticks".
@export var source_weights: Dictionary = {"cup": 3.0, "bowl": 3.0, "chopsticks": 2.0}
## Trigger kinds: "timer", "zone", "grab_end".
@export var trigger_weights: Dictionary = {"timer": 3.0, "zone": 2.0, "grab_end": 1.0}
## A zone or grab trigger that has not come in this long is a timer after all (so nothing waits for ever).
@export var trigger_fallback_s: float = 20.0

@export_group("Where")
## The floor lane the spawner works on, and the tables whose x ranges are its zones (entering one is the "zone" trigger).
@export var lane_platform_id: String = ""
@export var zone_platform_ids: PackedStringArray = PackedStringArray()
