extends Resource
## The loft's glue board (task 3c-iii-a2-6), as data: a sticky mouse board on a ledge. Data: data/loft/glue_trap.tres. Sizes are real centimetres 🔍
## (times the world scale); every other number is 🟡 until a playtest.

const StickDefScript := preload("res://hazards/stick_def.gd")

@export_group("Board (real cm 🔍)")
## Along the lane, across it, and its thickness.
@export var length_cm: float = 15.0
@export var depth_cm: float = 20.0
@export var thickness_cm: float = 0.3
@export var board_color: Color = Color(0.80, 0.66, 0.38, 1)
@export var glue_color: Color = Color(0.92, 0.86, 0.60, 1)
@export var fur_color: Color = Color(0.34, 0.30, 0.29, 1)

@export_group("Him")
## The stick status on him: a long wiggle (and a timeout, so that nobody stays for good) 🟡.
@export var stick: StickDefScript
## His feet count as on the board within this of its top (metres) 🟡.
@export var feet_window_m: float = 0.15

@export_group("Rat")
## It is held this long, then tears free and leaves fur 🟡.
@export var rat_hold_s: float = 5.0
## While he is stuck, a rat this near (metres along the loft) knows and comes 🟡.
@export var alert_range_m: float = 35.0


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if length_cm <= 0.0 or depth_cm <= 0.0 or thickness_cm <= 0.0:
		out.append("the board needs a size")
	if stick == null or stick.wiggle_required < 1 or stick.timeout_s <= 0.0:
		out.append("the glue needs a wiggle and a timeout")
	if rat_hold_s <= 0.0 or alert_range_m <= 0.0:
		out.append("the rat's hold and the alert range must be above 0")
	return out
