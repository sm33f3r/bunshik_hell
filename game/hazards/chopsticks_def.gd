extends "res://hazards/strike_def.gd"
## Chopsticks. Data: data/hazards/chopsticks.tres (the dining room customers' metal ones, Roster §5) and
## worker_chopsticks.tres. The pinch only GRABS, it never stabs: damage_half_hearts is 0 in both.

## Alternations of the wiggle that free him (the prologue's pick needs more: this is the easy one).
@export var wiggle_required: int = 4
## If he does not get free by himself they let go after this long (so nobody is stuck for good).
@export var hold_max_s: float = 6.0
## While holding him they lift him this high (metres) at this speed.
@export var lift_m: float = 2.5
@export var lift_speed_mps: float = 5.0
## They also pick up enemies of these EnemyDef ids that stand in the strike: removed, lifted off-screen.
@export var takes_enemy_ids: PackedStringArray = PackedStringArray(["mandu"])
@export var enemy_lift_m: float = 8.0
@export var enemy_lift_s: float = 0.7

@export_group("Throw (a kitchen worker)")
## More than 0: if he is still held after this long (he has not wiggled free) they carry him over their worker hot
## container and let go. 0 = never (the dining room customers just let him go after hold_max_s).
@export var throw_after_s: float = 0.0
## The carry to the middle of the container takes this long.
@export var throw_carry_s: float = 0.35
## They let go this far above the container rim (metres).
@export var throw_clearance_m: float = 1.0
@export_group("A strand off the chopsticks")
## A strand hangs this far below the tip while it dangles as the telegraph of a later ramen (metres).
@export var strand_length_m: float = 1.4
@export_group("Look")
## The sticks' colour and thickness (metres). The dining room's are thin steel; a worker's are wooden disposable
## ones (나무젓가락): light wood, square-ish, a little thicker.
@export var stick_color: Color = Color(0.72, 0.74, 0.78)
@export var stick_thickness_m: float = 0.12
## The length of the sticks as drawn (real cm). Above 0 they are a person's: held by a worker and staying on whoever
## they hold. 0 = the old long sticks coming down out of the picture.
@export var stick_length_cm: float = 0.0
