extends "res://hazards/boss_attack_def.gd"
## The blister pop (task 3d-5b, Phase 2; gray box): `blister_count` blisters swell on the melted cheese while as many shadows mark the spots they will land on: one at his place when the telegraph
## starts, the others `spacing_m` apart to both sides, all on surfaces of the fight level (the lid included), never on the pan, the cup or the shelf. Then the blisters pop `pop_interval_s` apart in a seeded
## random order, and each throws a glob of hot cheese onto its spot, which lands `flight_s` later: a splash `splash_half_m` to each side that hurts what stands in it (`damage`, once per attack). The splats
## are harmless and fade `splat_life_s` after they land. `spacing_m` leaves a gap between two splashes (spacing - 2 x splash_half_m) wider than his body (2 x BossStandInDef.body_half_width_m), so standing
## between the shadows is always safe; a roll out of the spot is the other dodge. A cheese attack: `needs_melted` is set in the data. Every number is 🟡 until a playtest. Data: data/arena/attacks/blister_pop.tres.

@export var blister_count: int = 5
## The distance between two neighbouring spots (m). 2.5 m would leave 0.9 m between two splashes: less than his body (0.96 m), so it is 3.0.
@export var spacing_m: float = 3.0
@export var pop_interval_s: float = 0.2
@export var flight_s: float = 0.5
@export var arc_height_m: float = 3.0
## The splash: this far (m) to each side of the spot, and this high (m) over the surface it lands on.
@export var splash_half_m: float = 0.8
@export var splash_height_m: float = 0.6
## A spot is at least this far (m) from the pan's walls, the shelf's first step, the counter's far end, the cup and the lid's edges.
@export var land_margin_m: float = 0.6
@export var splat_life_s: float = 1.0
## The blisters: their size (m), where they sit on the mass (the fraction of its half width they spread over, and of its height), and the glob and the shadow.
@export var blister_radius_m: float = 0.7
@export var blister_span_frac: float = 0.75
@export var blister_height_frac: float = 0.6
@export var glob_radius_m: float = 0.3
@export var shadow_height_m: float = 0.06
@export var blister_color: Color = Color(1, 0.72, 0.2, 1)
@export var glob_color: Color = Color(1, 0.55, 0.1, 1)
@export var shadow_color: Color = Color(0.6, 0.15, 0.02, 0.55)
@export var splat_color: Color = Color(0.99, 0.75, 0.25, 0.9)
