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

@export_group("Tip")
## Can a slam on its handle or a roll into its side tip it over? (Only while it boils, and once per life unless `reusable`.)
## The pot of the way up (the required steam) must stay false: tipping it would take the way on away.
@export var tippable: bool = false
## Which way it tips and pours: +1 right, -1 left (toward the tray along the splash path).
@export var tip_direction: float = 1.0
## How long it takes to go over (the telegraph of the wave), and its footprint and height lying on its side (real cm; a real
## 26 cm pot would lie 26 cm high and wall off the climb, so it is drawn dented and low). Lying, it is a solid step.
@export var tip_time_s: float = 0.6
@export var tipped_width_cm: float = 26.0
@export var tipped_height_cm: float = 16.0
## A slam only tips it when he lands this close (real cm) to a handle, sideways and in height.
@export var slam_reach_x_cm: float = 6.0
@export var slam_reach_y_cm: float = 6.0
## The slab against each wall that a roll hits: this thick (real cm).
@export var side_slab_cm: float = 0.9
## Data switch for later: true = after the puddle is gone the pot stands up full again and can be tipped again.
@export var reusable: bool = false
## The EnemyDefs of the handle and side parts (materials "pot_handle", "pot_side" in the reaction table).
@export var handle_enemy_def: Resource
@export var side_enemy_def: Resource

@export_group("Splash")
## The wave runs from the pot along the range top to this x (real cm from the range's left end), at this speed. It is this
## tall over the range top (real cm): it hurts and kills what stands on the top or on a step, not on a handle, a lid or a ledge.
@export var splash_end_cm: float = 258.0
@export var splash_speed_mps: float = 9.0
@export var splash_height_cm: float = 12.0
## The wave's hit on him, in half-hearts (a whole heart).
@export var splash_half_hearts: int = 2
## The boiling puddle it leaves, for `puddle_phase_end_s.back()` seconds after the wave has arrived, cooling in phases. Phase i
## lasts until puddle_phase_end_s[i] and hurts `puddle_phase_half_hearts[i]` every `puddle_phase_interval_s[i]` seconds he is in
## it (the first the moment he steps in). It kills fried food that is in it until `puddle_kill_until_s`.
@export var puddle_phase_end_s: PackedFloat32Array = PackedFloat32Array([10.0, 20.0, 30.0])
@export var puddle_phase_half_hearts: PackedInt32Array = PackedInt32Array([1, 1, 1])
@export var puddle_phase_interval_s: PackedFloat32Array = PackedFloat32Array([1.0, 2.0, 3.0])
@export var puddle_kill_until_s: float = 10.0
@export var puddle_color: Color = Color(0.85, 0.93, 1.0, 0.55)
