extends "res://maps/layout/fixture_placement.gd"
## A heavy object waiting to be dropped (a fixture of kind "heavy_object", see items/heavy_object.gd).
## `mount_cm` 0 = it stands on its platform; above 0 = on a shelf on the back wall, that high over it.
## `width_cm` x `height_cm` are its def's (for the layout checks; a test keeps them equal).

const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")

@export var def: EnvSpecialDefScript
