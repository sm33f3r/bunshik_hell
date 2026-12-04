extends "res://hazards/strike_def.gd"
## A kitchen worker's TOOTHPICK (hazards/toothpick.gd): the only stabbing hazard of the kitchen. It is the prologue
## woman's stab on a table: a ground shadow warns, the pick comes down, then it goes back up. The numbers are 🟡.
## Data: data/hazards/worker_toothpick.tres. The shared fields are strike_def.gd's (damage_half_hearts = 2 is 1 heart).

## Half the width of the body that counts as hit (metres), like the prologue's player_half_width.
@export var player_half_width_m: float = 0.45
## The pick's length in real centimetres (the prologue's, times the world scale) and its thickness.
@export var pick_length_cm: float = 7.0
@export var pick_thickness_cm: float = 0.3
## The hand that holds it, fingertip to wrist in real centimetres.
@export var hand_length_cm: float = 19.0
## The tip starts this high over the table when it comes in and goes back to (metres): within a sitting worker's reach.
@export var rest_height_m: float = 15.0
