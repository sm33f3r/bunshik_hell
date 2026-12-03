extends "res://maps/layout/fixture_placement.gd"
## A hot 라면 container standing on a table (a fixture of kind "hot_container", see hazards/hot_container.gd).
## `width_cm` x `height_cm` are its def's (for the layout checks; a test keeps them equal). `worker_id` says
## whose it is: the chopsticks of the same worker drop him into it ("" = nobody's, only a spawn point).

const HotContainerDefScript := preload("res://hazards/hot_container_def.gd")

@export var def: HotContainerDefScript
@export var worker_id: String = ""
