extends Resource
## The steel rail along the hood of the K3 range, with the utensils on its hooks (slot k3_slot_utensil_rail). An upper route over
## the hood, never needed: the way on is the knob, the boil and the steam. Real cm from the range's left end; every number 🟡.
## Data: data/stove/stove_range.tres.

const UtensilDefScript := preload("res://hazards/utensil_def.gd")

@export var slot_id: String = "k3_slot_utensil_rail"
## The rail's ends and its height above the hood top (the hooks hang from it).
@export var left_cm: float = 198.0
@export var right_cm: float = 310.0
@export var height_cm: float = 38.0
@export var bar_thickness_cm: float = 1.2
@export var color: Color = Color(0.7, 0.72, 0.76)
@export var utensils: Array[UtensilDefScript] = []
