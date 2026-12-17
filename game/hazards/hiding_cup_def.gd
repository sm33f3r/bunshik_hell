extends Resource
## The overturned paper cup on the loft floor (task 3c-iii-a2-6), as data. Data: data/loft/hiding_cup.tres. Sizes are real centimetres 🔍; every other
## number is 🟡 until a playtest.

@export_group("Cup (real cm 🔍)")
## The wide rim (on the floor), the narrow bottom (on top) and the height of an overturned paper cup.
@export var rim_width_cm: float = 7.0
@export var top_width_cm: float = 5.3
@export var height_cm: float = 9.0
@export var color: Color = Color(0.93, 0.91, 0.86, 1)

@export_group("Hiding")
## He ducks under it from this far past its rim, and with his feet within this of its floor (metres) 🟡.
@export var reach_m: float = 0.2
@export var feet_window_m: float = 0.2

@export_group("Rat")
## It saw him duck in when the gap between its body and the cup's middle is no more than this (metres) 🟡.
@export var saw_range_m: float = 2.0
## Then it flips the cup after this telegraph 🟡.
@export var flip_telegraph_s: float = 0.5
## A chasing rat that did not see it: sniffs about the cup this long, this far either side, this fast, then goes home 🟡.
@export var sniff_s: float = 4.0
@export var sniff_radius_m: float = 1.5
@export var sniff_speed_mps: float = 2.0


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if rim_width_cm <= 0.0 or top_width_cm <= 0.0 or height_cm <= 0.0:
		out.append("the cup needs a size")
	if saw_range_m < 0.0 or flip_telegraph_s <= 0.0 or sniff_s <= 0.0 or sniff_speed_mps <= 0.0:
		out.append("the flip and the sniff need real times")
	return out
