extends Resource
## The cast-iron lid's steam stun (task 3d-3b; data/arena/lid_stun.tres, hazards/boss_lid.gd). The special beside the lid (cost: data/env_specials/cast_iron_lid.tres, 2 나트륨) sends it sliding off the
## counter in an arc over the water cup, and it comes down on the boss, pressing the mass down. It rattles, steam jets out round its edge (harmless) and the boss is stunned for `stun_s`: a running
## attack is cancelled and none starts, a clench ends and none starts, the mouth hangs open below the lid (still reachable from both rims) and every hit takes `teeth_multiplier` times its teeth.
## Then the boss throws the lid off: it flies back to its home on the counter in `throw_s`, a shadow marks the spot for `shadow_s`, and it never hurts or traps him (if he stands there he is nudged to
## the nearest side). The next attack starts `attack_after_land_s` after it lands, and it can be used again `cooldown_s` after it landed. Every number is a guess (🟡) until a playtest; the lid's real size
## (62 cm across 🟡, 6 cm high 🟡) is in its own data (cast_iron_lid.tres).

@export_group("Its flight to the boss")
## Seconds from the use to the lid resting on the mass, and how far over the straight line its arc rises (m): high enough to clear the water cup (8 cm real, 1.4 m).
@export var fly_s: float = 0.9
@export var fly_arc_m: float = 4.0
## The lid tips this much (degrees) on its way.
@export var tilt_deg: float = 14.0
## The mass is pressed down by this fraction of its height under the lid.
@export var press_fraction: float = 0.1

@export_group("The stun")
@export var stun_s: float = 4.0
## Every hit on the mouth takes this many times its teeth while stunned (a roll in, a slam and a knocked-back rice cake 1 x 2, the mid-air roll inside 2 x 2).
@export var teeth_multiplier: int = 2
## The lid rattles on the mass: this far (cm real), this fast (Hz), and this much (degrees) of tilt.
@export var rattle_cm: float = 0.4
@export var rattle_hz: float = 22.0
@export var rattle_tilt_deg: float = 1.6

@export_group("The steam round its edge (harmless)")
## `steam_puffs` white puffs in all, half at each edge of the lid; each rises `steam_rise_m` and drifts out `steam_out_m` in `steam_period_s`, fading as it goes.
@export var steam_puffs: int = 12
@export var steam_period_s: float = 1.0
@export var steam_rise_m: float = 3.0
@export var steam_out_m: float = 1.2
@export var steam_puff_m: float = 0.45
@export var steam_color: Color = Color(1.0, 1.0, 1.0, 0.55)

@export_group("The throw back")
## The lid flies home in `throw_s` (its arc rises `throw_arc_m`); the shadow on the counter shows for `shadow_s` before it lands. If he stands where it lands he is moved to the nearest side, leaving
## `nudge_margin_m` free beside the lid.
@export var throw_s: float = 0.8
@export var throw_arc_m: float = 5.0
@export var shadow_s: float = 0.8
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.5)
@export var nudge_margin_m: float = 0.15

@export_group("After it landed")
@export var attack_after_land_s: float = 1.0
@export var cooldown_s: float = 10.0
