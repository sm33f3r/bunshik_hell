extends "res://hazards/boss_spit_def.gd"
## The rice cake sling (task 3d-5c, Phase 2, gray box; a cheese attack: `needs_melted` is set in the data). It is a rice cake spit with its own aim: it shares the spit's fields (`count` shots `interval_s` apart, `speed_m_s`, `damage`,
## the rice cake's real size 🔍 5 x 1.5 cm, `hot_s`, `max_lying`, the roll knock-back ...) because the shots are the same spat rice cake of the same pool (BossSpat): they land on the counter, the range or the lid, steam `hot_s`,
## then are cool, at most `max_lying` lie around, and a ground roll into a cool one knocks it back as before. The spit's arc and bulge fields are not used here. Telegraph: two thick cheese strands stretch into a
## slingshot on his side of the mass with a rice cake pulled back in it; the aim follows him and locks `lock_before_s` before each shot. Active: `count` shots `interval_s` apart, each with its own lock, each flying flat and
## fast (`speed_m_s`) at the locked point: `damage` (the scheduler's one hurt per attack). Dodge: jump it, or move after the lock. At the locked point it falls `drop_s` onto the surface.
## Every number is 🟡 until a playtest; 🔍 marks a real size (real cm x 17.45 game m per real m). Data: data/arena/attacks/tteok_sling.tres.

## Seconds before each shot that its aim locks.
@export var lock_before_s: float = 0.3
## The sling: where it sits on the mass (fractions of the mass's half width and height, like the spit's bulge), how far apart its two fork tips are (m, up and down), how far out they reach (m) and how far the
## rice cake is pulled back from them (m), and the strands' thickness (real cm 🔍).
@export var anchor_out_frac: float = 0.85
@export var anchor_height_frac: float = 0.5
@export var fork_spread_m: float = 0.9
@export var fork_out_m: float = 1.8
@export var pull_back_m: float = 1.2
@export var strand_thick_cm: float = 1.2
## A rice cake that reached its locked point falls onto the surface in this long (s).
@export var drop_s: float = 0.15
@export var strand_color: Color = Color(0.99, 0.8, 0.3, 1)
