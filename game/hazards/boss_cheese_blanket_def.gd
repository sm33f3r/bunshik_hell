extends "res://hazards/boss_attack_def.gd"
## The cheese blanket (task 3d-5c, Phase 2, gray box; a cheese attack: `needs_melted` is set in the data). Telegraph (`telegraph_s`): a shadow `width_m` wide, with cheese strings dripping into it, follows him
## for `follow_s` (a blind boss aims it at a spot, like its other aimed attacks), then stays put for the rest. Active (`active_s`): a molten sheet drops on it; what is under it when it lands takes `damage`
## (1 heart) and is stuck under it: `wiggle_required` left-right presses free him (the existing wiggle hint). The sheet melts away over `recovery_s` and is harmless. He can always get clear in the time the
## shadow stays put: where his way out is too long (the slot between the lid and the cup, the strip by the pan, right of the pan, beside the end walls) the shadow is narrowed down to `min_width_m`, and if that
## is not enough shifted sideways (up to `max_shift_m`), until a model of his walk (`walk_m_s`, a hop costs `hop_s` for a rise of up to `hop_max_m`) says he is clear in time. Every number is 🟡 until a playtest.
## Data: data/arena/attacks/cheese_blanket.tres.

## The shadow follows him this long (s) of the telegraph; the rest of it (telegraph_s - follow_s) it stays put.
@export var follow_s: float = 0.7
## The shadow's width (m: the widest, and the narrowest it is cut down to), the steps the search tries (m) and how far it may be shifted (m).
@export var width_m: float = 4.0
@export var min_width_m: float = 2.0
@export var width_step_m: float = 0.5
@export var shift_step_m: float = 0.5
@export var max_shift_m: float = 3.5
## The model of his way out: his walking speed (m/s; the movement tuning's), the seconds before he is moving, a hop (s) and the highest rise (m) and the rises (m) that need none.
@export var walk_m_s: float = 5.5
@export var start_s: float = 0.1
@export var hop_s: float = 0.4
@export var hop_max_m: float = 2.0
@export var step_free_m: float = 0.3
## The stick (the existing `stick` status): the left-right presses, the enemy hits that shake him loose, the fallback timer (s).
@export var wiggle_required: int = 6
@export var enemy_hits_required: int = 3
@export var timeout_s: float = 10.0
## The picture: how high the sheet hangs before it drops (m above its surface), how thick it lies (m), how many strings drip into the shadow, their thickness (m), the shadow disc's height (m), its depth as a fraction of the lane's.
@export var drop_height_m: float = 12.0
@export var sheet_thick_m: float = 0.6
@export var string_count: int = 5
@export var string_thick_m: float = 0.15
@export var shadow_height_m: float = 0.06
@export var shadow_depth_frac: float = 0.4
@export var sheet_color: Color = Color(1, 0.62, 0.15, 0.9)
@export var string_color: Color = Color(1, 0.72, 0.2, 1)
@export var shadow_color: Color = Color(0.6, 0.15, 0.02, 0.55)


## The seconds he has to get clear: the time the shadow stays put (the sheet's own 0.2 s of falling is not counted on).
func escape_budget_s() -> float:
	return maxf(telegraph_s - follow_s, 0.0)
