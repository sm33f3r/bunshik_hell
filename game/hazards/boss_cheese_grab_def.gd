extends "res://hazards/boss_attack_def.gd"
## The cheese grab (task 3d-5b, Phase 2; gray box): thick cheese strands stretch out of the melted mass on his side and sway toward him (the telegraph); the aim locks when it ends. Then they shoot at the
## locked point at `shoot_m_s` and snap back (`retract_m_s`) if they miss. A hit sticks to him and drags him toward the pan at `drag_m_s`, lifted just clear (`lift_clear_m`) of the lid and the cup. He
## breaks free by wiggling (`wiggle_required` left-right presses, the existing meter) and drops where he is, with the usual 0.5 s of invulnerability (Ddeok.release_grab); if he reaches the pan he is
## pulled inside: no tooth, the absorb meter starts, the melted shell traps him (BossInside.enter_by_grab). It never hurts him (`damage` is 0). A cheese attack: `needs_melted` is set in the data.
## Dodge: jump over the strands (the tip passes under him), roll through them (a rolling body is not caught), or be out of reach (`range_m`). Every number is 🟡 until a playtest; 🔍 marks a real size
## (real cm x 17.45 game m per real m). Data: data/arena/attacks/cheese_grab.tres.

## The strands: how many, how thick (real cm 🔍), how many round parts each is drawn in, and where on the mass's side they leave (a fraction of its half width from the middle, and of its height).
@export var strand_count: int = 5
@export var strand_thick_cm: float = 1.2
@export var segments: int = 10
@export var origin_frac: float = 0.8
@export var origin_height_frac: float = 0.55
## The strands leave this far apart (m, up and down) and sway this far (m) this many times a second; in the telegraph they reach out this far (m) toward him.
@export var spread_m: float = 0.35
@export var sway_m: float = 0.6
@export var sway_hz: float = 2.0
@export var telegraph_out_m: float = 4.0
## The tip's catch radius (m: 2.9 real cm 🔍) around its middle: a body it touches is stuck to it.
@export var tip_radius_m: float = 0.5
## The speeds (m/s): out, back when they miss (or when he is free), and dragging him to the pan.
@export var shoot_m_s: float = 14.0
@export var retract_m_s: float = 28.0
@export var drag_m_s: float = 3.0
## Dragged, his feet float this far (m) over the highest of the surface, the lid and the cup ahead of him; his height follows it at this speed (m/s).
@export var lift_clear_m: float = 0.3
@export var lift_m_s: float = 6.0
## The left-right presses that break him free.
@export var wiggle_required: int = 6
@export var strand_color: Color = Color(0.99, 0.8, 0.3, 1)
@export var tip_color: Color = Color(1, 0.62, 0.15, 1)
