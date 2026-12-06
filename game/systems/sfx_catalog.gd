class_name SfxCatalog
extends Resource
## Every sound effect of the game by id (data/audio/sfx_catalog.tres), and the few numbers that decide
## which sound an event is and whether it is heard.

const SfxDefScript := preload("res://systems/sfx_def.gd")

@export var sounds: Array[SfxDefScript] = []

@export_group("Events")
## Enemies, hazards and props farther than this from him make no sound (the sounds are flat, not
## positional, and the whole map runs at once). 0 = no limit.
@export var hearing_range_m: float = 30.0
## A landing slower than this is silent; at or above hard_landing_speed_mps it is "land_hard".
@export var land_min_speed_mps: float = 2.0
@export var hard_landing_speed_mps: float = 18.0


## The def with this id, or null.
func find(id: String) -> SfxDefScript:
	for def: SfxDefScript in sounds:
		if def != null and def.id == id:
			return def
	return null
