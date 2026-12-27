extends Resource
## The slow drip of dark 간장 that falls from the hidden shelf onto the spice shelf (task 3d-3b; data/arena/soy_drip.tres, hazards/soy_drip.gd): a clue that something stands up there. Harmless: a picture
## only, nothing here hurts or collides. One drop of `drop_cm` (real cm, 🔍 a drop of sauce) leaves the shelf's underside `x_fraction` of the way along it every `period_s`, falls under `gravity` and
## splashes flat on the spice shelf's top for `splash_s`; a stain of `stain_cm` stays where it lands. Every other number is 🟡.

@export var drop_cm: float = 0.8
@export var period_s: float = 2.6
@export var gravity: float = 22.0
@export var x_fraction: float = 0.35
@export var splash_s: float = 0.5
@export var splash_scale: float = 3.0
@export var stain_cm: float = 2.0
@export var color: Color = Color(0.09, 0.04, 0.02, 1)
