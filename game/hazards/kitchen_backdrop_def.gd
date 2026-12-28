extends Resource
## The boss arena's background (task 3d-4b), as data: a small Korean snack-shop kitchen behind the character lane, picture only (no collider, no text of any kind). Real sizes are 🔍 real
## centimetres times the world scale (17.45 game m per real m); every position and colour is 🟡 until a playtest. Positions along the arena (`*_x_m`) are game metres from the arena floor's
## left end; heights (`*_cm`) are real centimetres over the arena floor; depths are real centimetres behind the character lane's back edge. Data: data/arena/kitchen_backdrop.tres. The piece:
## hazards/kitchen_backdrop.gd. The colours are darker and less saturated than the fight's, so the attacks stay easy to read.

@export_group("The room")
## The tiled wall stands this far behind the lane's back edge (cm 🟡: well back, so the picture has depth), is `ceiling_cm` high (a kitchen's 270 cm 🔍) and runs `margin_m` past each end of the
## arena floor (game metres 🟡: more than the widest picture sees from the floor's end). The ceiling and the floor close the room over and under the view.
@export var wall_gap_cm: float = 200.0
@export var ceiling_cm: float = 270.0
@export var margin_m: float = 100.0
## How far in front of the lane the ceiling and the floor reach (game metres 🟡: past the camera).
@export var front_reach_m: float = 30.0
@export var wall_color: Color = Color(0.37, 0.4, 0.39, 1)
@export var floor_color: Color = Color(0.2, 0.2, 0.19, 1)
@export var ceiling_color: Color = Color(0.16, 0.16, 0.15, 1)
## The tiles: one tile's size and the grout between them (cm 🔍: a 15 cm wall tile), the grout's colour and how much each tile's shade varies.
@export var tile_cm: float = 15.0
@export var grout_cm: float = 0.4
@export var grout_color: Color = Color(0.2, 0.21, 0.2, 1)
@export var tile_variation: float = 0.04
@export var tile_seed: int = 5
## The back counter along the wall (cm 🔍: length, height, depth): the tiles run behind it, its top is a 90 cm worktop. It is centred on the arena floor.
@export var counter_cm: Vector3 = Vector3(380.0, 90.0, 60.0)
@export var counter_color: Color = Color(0.3, 0.31, 0.32, 1)

@export_group("The steel extractor hood")
## Over the back counter: width, height and depth (cm 🔍: a 90 cm hood) with its lower edge `hood_bottom_cm` over the floor, a chimney `chimney_cm` wide up to the ceiling.
@export var hood_x_m: float = 10.0
@export var hood_cm: Vector3 = Vector3(90.0, 30.0, 55.0)
@export var hood_bottom_cm: float = 150.0
@export var chimney_cm: float = 30.0
@export var steel_color: Color = Color(0.42, 0.43, 0.44, 1)
@export var dark_steel_color: Color = Color(0.27, 0.28, 0.29, 1)

@export_group("The rail with ladles and strainers")
## A rail along the wall (length in cm 🔍, height over the floor) with this many ladles and strainers hung on it, evenly along it.
@export var rail_x_m: float = 58.0
@export var rail_length_cm: float = 110.0
@export var rail_height_cm: float = 175.0
@export var rail_radius_cm: float = 0.8
@export var ladle_count: int = 4
@export var strainer_count: int = 3
## A ladle: handle length, bowl diameter (cm 🔍); a strainer: its bowl diameter and handle length (cm 🔍).
@export var ladle_cm: Vector2 = Vector2(32.0, 9.0)
@export var strainer_cm: Vector2 = Vector2(16.0, 24.0)

@export_group("The shelves, bowls and pots")
## Two wall shelves: where (along the arena, game metres), how high (cm 🔍), how long and deep (cm 🔍). On each, stacks of steel bowls (diameter and height of one bowl, cm 🔍; how many in a
## stack) and pots (diameter and height, cm 🔍).
@export var shelf_a_x_m: float = 36.0
@export var shelf_b_x_m: float = -10.0
@export var shelf_a_height_cm: float = 115.0
@export var shelf_b_height_cm: float = 135.0
@export var shelf_cm: Vector2 = Vector2(120.0, 25.0)
@export var shelf_thickness_cm: float = 3.0
@export var bowl_cm: Vector2 = Vector2(22.0, 7.0)
@export var bowl_stack: int = 4
@export var pot_cm: Vector2 = Vector2(24.0, 20.0)

@export_group("The gas pipe and its valve")
## A pipe up the wall from the floor then along it (radius, cm 🔍), its run's height and length, the valve's handle (cm 🔍).
@export var pipe_x_m: float = -3.0
@export var pipe_radius_cm: float = 2.0
@export var pipe_run_height_cm: float = 105.0
@export var pipe_run_cm: float = 150.0
@export var valve_cm: Vector3 = Vector3(9.0, 4.0, 4.0)
@export var pipe_color: Color = Color(0.38, 0.34, 0.24, 1)
@export var valve_color: Color = Color(0.36, 0.2, 0.18, 1)

@export_group("The steamed-up window")
## A small window (cm 🔍) with its middle at `window_x_m` and its sill `window_sill_cm` over the floor: a frosted pane, a frame, and a soft light (`light_energy`, `light_range_m`, game metres) that
## lights only the background (its own render layer), so the fight is lit as before.
@export var window_x_m: float = 40.0
@export var window_cm: Vector2 = Vector2(80.0, 60.0)
@export var window_sill_cm: Vector2 = Vector2(125.0, 4.0)
@export var frame_color: Color = Color(0.22, 0.22, 0.21, 1)
@export var pane_color: Color = Color(0.62, 0.66, 0.64, 1)
@export var pane_glow: float = 0.55
@export var light_color: Color = Color(0.85, 0.9, 0.88, 1)
@export var light_energy: float = 1.2
@export var light_range_m: float = 60.0
## The bit of the visual layers only the background and its light share (1..20).
@export var light_layer: int = 20


## The room's real height in game metres, given the world scale.
func ceiling_m(m_per_cm: float) -> float:
	return ceiling_cm * m_per_cm
