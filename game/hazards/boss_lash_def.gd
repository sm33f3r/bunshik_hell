extends "res://hazards/boss_attack_def.gd"
## The noodle lash (task 3d-2a; Boss Sheet 3.2): a thick bundle of noodles rises from the mass on his side and coils back (the telegraph, with a puff of steam), his x is locked as it ends, and the
## bundle whips down onto that spot in `active_s`, hurting what is in its `hit_width_m` at the moment it lands. It then lies there harmless for `lie_s` and slides back (the rest of `recovery_s`).
## Real sizes 🔍 are real centimetres times 17.45 game m per real m. Data: data/arena/attacks/noodle_lash.tres.

## The bundle's width where it lands (m): 1.5 m is 8.6 real cm 🔍. It hurts feet lower than `hit_height_m` over the surface it lands on (the bundle's thickness there).
@export var hit_width_m: float = 1.5
@export var hit_height_m: float = 0.7
## Of `recovery_s`, this long it lies there; the rest it slides back.
@export var lie_s: float = 0.4
## The bundle: this many strands (a strand is 0.8 real cm 🔍 across) in this many segments each, wiggling this far (m) off the curve, spread over `hit_width_m` at the tip. It starts this fraction
## of the mass's half width from the middle, on his side.
@export var strand_count: int = 9
@export var strand_diameter_cm: float = 0.8
@export var segments: int = 14
@export var wiggle_m: float = 0.35
@export var depth_spread_frac: float = 0.25
@export var origin_frac: float = 0.35
## The coil: the bundle rises this far (m) over the mass's top and curls back this far (m) toward its middle.
@export var coil_rise_m: float = 4.0
@export var coil_back_m: float = 3.0
## The puff of steam over the coil: its size (m) and its colour.
@export var puff_radius_m: float = 0.9
@export var puff_color: Color = Color(1.0, 1.0, 1.0, 0.55)
