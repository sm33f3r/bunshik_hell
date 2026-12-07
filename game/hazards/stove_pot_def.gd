extends Resource
## One big stock pot of 라면 water on a burner of the K3 range (hazards/stove_pot.gd), as data. Real centimetres 🔍 (a
## 분식집 stock pot: about 26 cm across and 22 cm tall, ear handles near the rim); every number 🟡.

@export var id: String = ""
## The burner it stands on (its middle is the pot's).
@export var burner_id: String = ""
@export var width_cm: float = 26.0
@export var height_cm: float = 22.0
## The ear handles: their top is this high over the range top, each sticks out this far and is this thick. Standable.
@export var handle_height_cm: float = 17.0
@export var handle_length_cm: float = 7.0
@export var handle_thick_cm: float = 1.2

@export_group("Boiling")
## Seconds on a lit burner until it boils; seconds after the burner goes off until it stops.
@export var heat_up_s: float = 4.0
@export var cool_down_s: float = 3.0
## Its sides (and nothing else of it) hurt while it boils.
@export var side_half_hearts: int = 1
@export var side_interval_s: float = 1.0
## Touching the side: his middle is within this much (metres) of his body's end from the wall.
@export var side_margin_m: float = 0.15

@export_group("Steam")
## The steam column over the lid while it boils: this wide (a fraction of the lid) and this high over the lid (real cm).
## It carries him up at `lift_speed_mps`, and burns `steam_half_hearts` every `steam_interval_s` he is in it.
@export var steam_width_fraction: float = 0.8
@export var steam_top_cm: float = 28.5
@export var lift_speed_mps: float = 7.0
@export var steam_half_hearts: int = 1
@export var steam_interval_s: float = 1.0

@export_group("Look")
@export var color: Color = Color(0.72, 0.74, 0.78)
@export var lid_color: Color = Color(0.62, 0.65, 0.7)
@export var handle_color: Color = Color(0.14, 0.12, 0.12)
