extends "res://hazards/boss_attack_def.gd"
## The boil-over wave (task 3d-2a; Boss Sheet 3.2): the sauce bubbles faster (`bubble_speedup`) and the mass swells (`swell_frac` of its height) for the telegraph; then red sauce spills over both pan
## walls and one wave runs left along the counter, one right along the range top, to the arena's walls at `speed_m_s`, where it fades out. A wave is a rounded dome `width_m` wide and `height_m`
## high: a normal jump (2.2 m) clears it, and so does standing on the lid, the shelf steps or the shelf. It touches nothing but him. Data: data/arena/attacks/boil_over.tres.

@export var speed_m_s: float = 7.0
@export var height_m: float = 0.9
@export var width_m: float = 1.2
## The telegraph: bubbles pop this many times faster at the end, the sauce under the mass heaves this far (real cm) this often (Hz), and the mass swells up to this fraction of its height.
@export var bubble_speedup: float = 5.0
@export var heave_cm: float = 1.5
@export var heave_hz: float = 2.5
@export var swell_frac: float = 0.12
## The swell goes down over this long (s) as the sauce spills; each wave grows out of its wall in `spill_s` and fades in `fade_s` at the arena's wall.
@export var swell_release_s: float = 0.4
@export var spill_s: float = 0.25
@export var fade_s: float = 0.35
@export var wave_color: Color = Color(0.85, 0.08, 0.06, 0.85)
