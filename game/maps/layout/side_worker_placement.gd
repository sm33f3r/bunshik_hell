extends Resource
## One side worker of a section, as data: between two tables, over a floor lane. The builder makes him
## (hazards/side_worker.gd); the layout checks and the soft-lock check count his hand and shoulder as the way across.
## `enabled` false or no def: an empty slot for a later worker (nothing is built, nothing is counted).

const SideWorkerDefScript := preload("res://maps/layout/side_worker_def.gd")

@export var id: String = ""
@export var enabled: bool = true
@export var floor_platform_id: String = ""
## The table the hand rests beside, and the table behind his back.
@export var left_platform_id: String = ""
@export var right_platform_id: String = ""
@export var def: SideWorkerDefScript


func active() -> bool:
	return enabled and def != null
