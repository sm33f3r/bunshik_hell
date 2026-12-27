extends Resource
## The steel water cup on the boss arena's counter (task 3d-3a; data/arena/water_cup.tres, hazards/boss_water_cup.gd). A real size is 🔍 real centimetres times the world scale (17.45 game m per real m);
## every other number is 🟡 until a playtest.
## It stands on the counter between the lid and the pan, `gap_to_pan_m` left of the pan's outer wall. Solid and low enough to hop onto and over. A ROLL into it from the left (the roll input, moving right,
## its left face within `roll_reach_m`) tips it over toward the pan in `tip_s`; the water pours over the pan wall onto the boss for `pour_s` and the noodles hang limp for `limp_s`. The empty cup lies on its
## side, harmless and not solid. `refill_s` after it was tipped the manager's hand comes down from above (`hand_down_s`), stands it up and fills it (`hand_hold_s`) and goes up again (`hand_up_s`);
## it never hurts him and waits (hovering `hand_height_m` over the cup) while he stands within `stand_clear_m` of the cup's footprint.

const ThrowDefScript := preload("res://hazards/manager_throw_def.gd")

@export_group("The cup")
@export var cup_width_cm: float = 7.5 # 🔍
@export var cup_height_cm: float = 8.0 # 🔍
@export var gap_to_pan_m: float = 1.45
@export var roll_reach_m: float = 0.25
@export var cup_color: Color = Color(0.72, 0.76, 0.80, 1)
@export var water_color: Color = Color(0.45, 0.70, 0.95, 0.75)

@export_group("The water")
@export var tip_s: float = 0.5
@export var pour_s: float = 0.9
@export var pour_arc_m: float = 2.5
@export var limp_s: float = 8.0

@export_group("The refill")
@export var refill_s: float = 25.0
@export var hand_down_s: float = 0.8
@export var hand_hold_s: float = 0.8
@export var hand_up_s: float = 0.8
@export var hand_height_m: float = 14.0
@export var stand_clear_m: float = 0.3
## The manager's arm, as the throw builds it (its real sizes and poses): the hand reaches down with the "reach" pose and grips with the "catch" pose.
@export var arm: ThrowDefScript
