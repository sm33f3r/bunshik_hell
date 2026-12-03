extends Resource
## A hot 라면 container of the kitchen (styrofoam, like a 편의점 라면): a tall CUP or a wide BOWL. Standing on it
## or inside it hurts, a little every second. Its walls and base are solid, so he can stand on the rim, drop
## in and jump out again. Data: data/hazards/hot_cup.tres and hot_bowl.tres. All numbers 🟡.

## "cup" or "bowl": the sources a ramen spawn def weighs ("cup", "bowl").
@export var kind: String = "cup"
## Real centimetres (times the world scale). The outside width and height, the wall's and the base's thickness.
@export var width_cm: float = 8.5
@export var height_cm: float = 11.0
@export var wall_cm: float = 1.5
@export var base_cm: float = 1.5
## Hot this far above the rim as well (metres): standing on top of it burns.
@export var heat_band_m: float = 0.3
## Half-hearts every `damage_interval_s` seconds he is on or in it.
@export var damage_half_hearts: int = 1
@export var damage_interval_s: float = 1.0
## Half-hearts when a worker's chopsticks drop him in and he lands.
@export var landing_half_hearts: int = 2
## The look.
@export var color: Color = Color(0.93, 0.92, 0.86)
@export var heat_color: Color = Color(0.95, 0.45, 0.12)
## The coloured band round the middle of the styrofoam (the cup's red, the bowl's blue) and the inside's shade.
@export var band_color: Color = Color(0.84, 0.2, 0.16)
@export var inner_color: Color = Color(0.82, 0.8, 0.72)
