extends Resource
## A worker who sits at a table's end, in profile, IN the lane plane, facing LEFT: his hand rests palm-up beside the
## table on his left, he lifts it to look at who landed on it, and his shoulder is the way on to the table behind him.
## Body sizes are a real adult sitting, in real centimetres (times the world scale) 🔍; distances along the gap are
## from the right end of the left table (+ to the right). Data: data/workers/gap_worker.tres. All numbers 🟡.

@export_group("Body (real cm) 🔍")
## The chair seat above the floor.
@export var seat_height_cm: float = 45.0
## The top of the shoulder above the seat.
@export var shoulder_above_seat_cm: float = 59.0
## The shoulder joint below the top of the shoulder.
@export var shoulder_joint_drop_cm: float = 4.6
## The mouth and the top of the head above the seat.
@export var mouth_above_seat_cm: float = 69.0
@export var head_top_above_seat_cm: float = 89.0
@export var head_depth_cm: float = 19.0
@export var thigh_thickness_cm: float = 15.0
@export var upper_arm_cm: float = 33.0
@export var forearm_cm: float = 26.0
@export var hand_length_cm: float = 18.5
@export var hand_thickness_cm: float = 3.0
@export var hand_breadth_cm: float = 8.5
@export var forearm_thickness_cm: float = 6.3
## Shoulder to shoulder.
@export var shoulder_breadth_cm: float = 45.0

@export_group("Where he sits (real cm from the left table's right end)")
## The shoulder joint.
@export var shoulder_x_cm: float = 52.0
## The front (chest and upper arm) and the back of the torso, from the shoulder joint.
@export var torso_front_cm: float = 15.5
@export var torso_back_cm: float = 11.0
## The knee's front, and the width of the shin below it.
@export var knee_x_cm: float = 5.7
@export var shin_width_cm: float = 10.0
## The chair, either side of the shoulder joint.
@export var chair_front_cm: float = 13.5
@export var chair_back_cm: float = 13.8
## Empty space between the table's end and the resting palm.
@export var hand_gap_cm: float = 1.7
## The palm's top when raised, above the table top; its right end stays this far short of the chest.
@export var raise_above_table_cm: float = 17.2
@export var palm_clear_cm: float = 0.3
## The palm's top at the mouth, this far under the mouth.
@export var palm_under_mouth_cm: float = 3.4
## Where he is spat to: on the floor lane, this far from the left table's right end (negative: under that table).
@export var spit_x_cm: float = -8.6

@export_group("Sequence")
@export var raise_s: float = 1.2
## At the top: the time to jump to the shoulder.
@export var window_s: float = 2.0
## The hand goes to the mouth and the mouth opens: the telegraph. Jumping off escapes.
@export var telegraph_s: float = 0.8
@export var return_s: float = 1.0
@export var cooldown_s: float = 1.0
## Being eaten: the half-hearts, then he is spat out (the flight takes spit_s); eaten_kills true: it kills instead.
@export var damage_half_hearts: int = 4
@export var spit_s: float = 0.7
@export var eaten_kills: bool = false

@export_group("Look")
@export var shirt_color: Color = Color(0.25, 0.42, 0.55)
@export var trouser_color: Color = Color(0.2, 0.2, 0.26)
@export var chair_color: Color = Color(0.45, 0.33, 0.22)
@export var hair_color: Color = Color(0.1, 0.08, 0.07)
