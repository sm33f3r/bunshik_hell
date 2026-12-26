extends "res://hazards/boss_attack_def.gd"
## The 떡 spit (task 3d-2b; Boss Sheet 3.2): the mass bulges on his side for the telegraph, then spits `count` extra rice cakes (`interval_s` apart) in arcs, each aimed at where he is as it leaves. In flight
## a rice cake is coated in boiling red sauce and steams: a hit burns him (`damage`, once per attack: the scheduler's rule). It lands on the counter, the range's top or the lid (never the pan, its rims,
## the shelf steps or the shelf) and steams `hot_s` more, then is cool. A cool one never hurts and never blocks him; a ground roll into it knocks it back in an arc into the mouth (BossSpat): one tooth
## loose when the mouth can be hurt, and the rice cake is gone; if the mouth cannot be hurt it drops back down, usable again. At most `max_lying` lie around: the oldest melts away. They are extra: the
## teeth, and so the boss's health, do not change. A red sauce coat (`cool_color`) keeps them unlike the pale loose teeth. Every number is 🟡 until a playtest; 🔍 marks a real size
## (real cm x 17.45 game m per real m). Data: data/arena/attacks/tteok_spit.tres.

## How many it spits, and the gap between them (s).
@export var count: int = 3
@export var interval_s: float = 0.25
## The rice cake's real size 🔍: 5 x 1.5 cm, as the teeth.
@export var tteok_length_cm: float = 5.0
@export var tteok_diameter_cm: float = 1.5
## The flight: horizontal speed (m/s), clamped to this long at the least and at the most (s); the arc rises this far (m) over the straight line between the bulge and the landing.
@export var speed_m_s: float = 20.0
@export var min_flight_s: float = 0.6
@export var max_flight_s: float = 1.2
@export var arc_height_m: float = 4.0
## It steams this long (s) after it lands, then is cool.
@export var hot_s: float = 1.0
## At most this many lie around; the oldest melts away over `melt_s`.
@export var max_lying: int = 3
@export var melt_s: float = 0.5
## It lands at least this far (m) from the pan's walls, the shelf's first step and the counter's far end.
@export var land_margin_m: float = 0.6
## Knocked back by a roll: it flies to the mouth in this long (s), rising this far (m); a mouth that cannot be hurt sends it back down in `fall_back_s`. The roll reaches this much (m) past his body and its length.
@export var knock_flight_s: float = 0.5
@export var knock_arc_m: float = 3.0
@export var fall_back_s: float = 0.45
@export var roll_reach_m: float = 0.15
## The bulge on his side: its size as a fraction of the mass's half width, its height on the mass (fraction of the mass's height over the sauce) and how far out it sits (fraction of the half width).
@export var bulge_frac: float = 0.3
@export var bulge_height_frac: float = 0.5
@export var bulge_out_frac: float = 0.85
## How far the steam puff sits over a hot rice cake (m) and its size (m).
@export var steam_lift_m: float = 0.5
@export var steam_radius_m: float = 0.22
@export var hot_color: Color = Color(0.95, 0.12, 0.05, 1)
@export var cool_color: Color = Color(0.5, 0.1, 0.06, 1)
@export var steam_color: Color = Color(1.0, 1.0, 1.0, 0.6)
