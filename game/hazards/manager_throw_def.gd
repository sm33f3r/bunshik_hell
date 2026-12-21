extends Resource
## The manager's catch and throw (task 3c-iii-b2a), as data: his fist catches the 떡 in the fall through the loft rat's hole, lifts him, sniffs him, winds up and
## throws him far over the kitchen clutter; the picture then cuts to the boss arena, where he lands at a fixed point and gets his input back.
## Real sizes are 🔍 real centimetres times the world scale (17.45 game m per real m); every other number is 🟡 until a playtest.
## Data: data/arena/manager_throw.tres. The hand is hazards/manager_hand.gd.

const ClutterDefScript := preload("res://hazards/manager_throw_clutter_def.gd")

@export_group("The catch")
## The platform the hole is over and the floor below it (the catching area), and the loft whose right end the hole is behind.
@export var floor_platform_id: String = "k4_floor"
@export var loft_platform_id: String = "k4_loft"
## He is caught this far over the catching floor 🟡 (the fall is 30 m long).
@export var catch_height_m: float = 18.0
## The hand comes in from this far to the left of him and takes this long to reach him (seconds 🟡).
@export var enter_from_m: float = 30.0
@export var enter_s: float = 0.3

@export_group("The hand")
## A real fist is about 10 cm wide 🔍; its height and the forearm's width are real too 🔍 (a wrist 8 cm across). The arm's visible length is a gray-box
## stand-in 🟡: it runs off the screen. The hand stands this far in front of the lane (metres 🟡) so it is seen over the loft's block.
@export var fist_width_cm: float = 10.0
@export var fist_height_cm: float = 9.0
@export var forearm_width_cm: float = 8.0
@export var forearm_length_cm: float = 130.0
@export var hand_front_m: float = 1.0
@export var skin_color: Color = Color(0.86, 0.66, 0.52, 1)
@export var sleeve_color: Color = Color(0.28, 0.30, 0.36, 1)

@export_group("Lift, sniff and throw (seconds and metres 🟡)")
@export var lift_m: float = 8.0
@export var lift_s: float = 0.9
@export var sniff_s: float = 1.5
## The placeholder sniff puffs (no text): how many and how big (real cm).
@export var sniff_puffs: int = 3
@export var puff_cm: float = 3.0
@export var windup_s: float = 0.5
@export var windup_back_m: float = 6.0
@export var windup_up_m: float = 3.0
## The swing from the wind-up to the release.
@export var swing_s: float = 0.2
## The flight: a fixed arc, `throw_distance_m` across in `flight_s`, rising `throw_peak_m` over its straight line and ending `throw_end_dy_m` from the release height.
@export var flight_s: float = 2.0
@export var throw_distance_m: float = 130.0
@export var throw_peak_m: float = 12.0
@export var throw_end_dy_m: float = -10.0
## While he flies he is this far in front of the lane (metres 🟡), so he passes in front of the catching area's end wall, not through it.
@export var flight_front_m: float = 4.0
## After the release the hand pulls back out of the picture in this long.
@export var retreat_s: float = 0.4
## The camera follows him this fast during the flight (it is 6 at rest).
@export var camera_follow_speed: float = 14.0

@export_group("The boss arena")
## The section's floor and where on it he lands (metres from its left end), and how high above the floor he is when the picture cuts to it (he falls the last stretch).
@export var arena_floor_id: String = "boss_floor"
@export var landing_along_m: float = 12.0
@export var landing_drop_m: float = 4.0

@export_group("Kitchen clutter on the way")
@export var clutter: Array[ClutterDefScript] = []
## The clutter stands this far behind the back edge of the character lane (metres 🟡).
@export var clutter_gap_m: float = 1.0


## The flight's path as a function of u (0..1): the offset from the release point.
func arc(u: float) -> Vector2:
	var t: float = clampf(u, 0.0, 1.0)
	return Vector2(throw_distance_m * t, 4.0 * throw_peak_m * t * (1.0 - t) + throw_end_dy_m * t)


## The whole catch and throw, seconds from the catch to the cut.
func total_s() -> float:
	return enter_s + lift_s + sniff_s + windup_s + swing_s + flight_s
