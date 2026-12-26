extends "res://hazards/boss_attack_def.gd"
## The egg stare slam (task 3d-2b; Boss Sheet 3.2): both egg eyes lock on him and glow, and a shadow on the surface under him follows him. `lock_before_impact_s` before impact the spot is locked and the
## shadow stops there; the upper mass stretches out of the pan and slams the spot in `active_s`, hurting what is in `hit_width_m` as it lands (once), knocking him away from the pan (the hurt's own
## knockback). It lies there harmless for `lie_s` and pulls back into the pan (the rest of `recovery_s`). The boss's own collider in the pan never changes. Used only with him within 9 m of the pan's outer
## wall, either side (`range_m`). Every number is 🟡 until a playtest; a real size 🔍 is real cm x 17.45 game m per real m. Data: data/arena/attacks/egg_slam.tres.

## The width where it lands (m): 3 m is 17.2 real cm 🔍. It hurts feet lower than `hit_height_m` over the surface it lands on.
@export var hit_width_m: float = 3.0
@export var hit_height_m: float = 1.2
## The spot is locked this long (s) before the impact (the impact is the end of the telegraph plus `active_s`).
@export var lock_before_impact_s: float = 0.6
## Of `recovery_s`, this long it lies there harmless (s); the rest it pulls back.
@export var lie_s: float = 0.5
## The stretch: it rises this far (m) over the mass's top before it comes down, is this thick at the pan (m) and this thick at the tip (m), and is drawn in this many round parts. It starts this fraction of
## the mass's half width from the middle, on his side.
@export var arch_rise_m: float = 3.5
@export var arm_base_width_m: float = 3.0
@export var arm_tip_width_m: float = 1.6
@export var segments: int = 14
@export var origin_frac: float = 0.4
## The shadow: a flat disc (m high) as wide as the hit, it darkens as the slam nears; the eyes glow with this colour and strength.
@export var shadow_height_m: float = 0.06
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.5)
@export var glow_color: Color = Color(1.0, 0.85, 0.2, 1)
@export var glow_energy: float = 2.5
@export var arm_color: Color = Color(0.62, 0.20, 0.10, 1)
