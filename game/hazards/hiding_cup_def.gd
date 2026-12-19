extends Resource
## The overturned paper cup on the loft floor (task 3c-iii-a2-6; solid since a2-8), as data. Data: data/loft/hiding_cup.tres. Sizes are real centimetres 🔍; every other
## number is 🟡 until a playtest.

@export_group("Cup (real cm 🔍)")
## The wide rim (on the floor), the narrow bottom (on top) and the height of an overturned paper cup.
@export var rim_width_cm: float = 7.0
@export var top_width_cm: float = 5.3
@export var height_cm: float = 9.0
@export var color: Color = Color(0.93, 0.91, 0.86, 1)

## The collider is the cup's own shape (a cut cone) with this many sides; it is solid: he and the rat walk into it, stand on it and hop onto it (a2-8).
@export var collider_sides: int = 12

@export_group("Hiding")
## W works when his side is within this gap (metres) of the cup's side (he stands beside it: it is solid), and his feet are within the window of its floor 🟡.
@export var reach_m: float = 0.3
@export var feet_window_m: float = 0.2
## His half width (metres): the player's size is fixed (his capsule is 0.64 m wide).
@export var body_half_width_m: float = 0.32
## The rim on his side tips up this far while he is under it, in this long (a picture only) 🟡.
@export var tip_deg: float = 14.0
@export var tip_s: float = 0.15
## Coming out he stands this far (metres) from the cup's side, on the side he went in from 🟡.
@export var exit_gap_m: float = 0.1

@export_group("Rat")
## It saw him duck in when the gap between its body and the cup's middle is no more than this (metres) 🟡.
@export var saw_range_m: float = 2.0
## Then it flips the cup after this telegraph 🟡.
@export var flip_telegraph_s: float = 0.5
## A chasing rat that did not see it: sniffs about the cup this long, this far either side, this fast, then goes home 🟡.
@export var sniff_s: float = 4.0
@export var sniff_radius_m: float = 1.5
@export var sniff_speed_mps: float = 2.0
## It sniffs on its own side of the cup (it is solid): its nose comes this near (metres) to the cup's side and goes back to the radius, again and again 🟡.
@export var sniff_near_m: float = 0.5


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if rim_width_cm <= 0.0 or top_width_cm <= 0.0 or height_cm <= 0.0:
		out.append("the cup needs a size")
	if collider_sides < 3:
		out.append("the cup's collider needs at least three sides")
	if reach_m <= 0.0 or body_half_width_m <= 0.0 or tip_s <= 0.0 or exit_gap_m < 0.0:
		out.append("hiding needs a reach, his width, a tip time and an exit gap")
	if saw_range_m < 0.0 or flip_telegraph_s <= 0.0 or sniff_s <= 0.0 or sniff_speed_mps <= 0.0:
		out.append("the flip and the sniff need real times")
	return out
