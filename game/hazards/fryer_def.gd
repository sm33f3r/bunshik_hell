extends Resource
## The K4 two-vat fryer (hazards/fryer.gd), as data. A countertop fryer on a stainless cabinet that closes the floor lane under
## it (the way on is over the top, by the baskets): three steel rims (layout platforms, left to right) with a vat of hot oil between each two of
## them. The oil surface sits below the rims; he floats at it (a solid surface just under the oil) and jumps out as usual,
## and it burns. The cook stands behind the vats (FryerCookDef) and the fryer keeps putting out 튀김 (FryerSpawnDef).
## Sizes are real centimetres (times the world scale) 🔍; every gameplay number 🟡. Data: data/fryer/fryer.tres.

const CookDefScript := preload("res://hazards/fryer_cook_def.gd")
const SpawnDefScript := preload("res://hazards/fryer_spawn_def.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const SpatterDefScript := preload("res://hazards/fryer_spatter_def.gd")

@export_group("Fryer")
## The rims, left to right (layout platforms; the spawn entry stands on the first one, at its left end). A vat is the
## space between two rims that follow each other. Each rim is a solid block from its top down to the stand.
@export var rim_platform_ids: PackedStringArray = PackedStringArray(["k4_rim_1", "k4_rim_2", "k4_rim_3"])
## The floor lane under the stand (the 튀김 land on it).
@export var floor_platform_id: String = "k4_floor"
## The fryer's height from the stand's top to the rim top (a test keeps it equal to the rims' thickness) 🔍.
@export var body_height_cm: float = 35.0
## The stand's top slab, under the fryer 🔍.
@export var stand_slab_cm: float = 3.0
## Front to back 🔍: the lane's depth in front, the rest behind it (a picture).
@export var depth_cm: float = 60.0
## The control panel at the back of the fryer, over the rims (a picture behind the lane) 🔍.
@export var panel_height_cm: float = 14.0
@export var body_color: Color = Color(0.66, 0.68, 0.72)
@export var stand_color: Color = Color(0.55, 0.57, 0.61)
@export var panel_color: Color = Color(0.36, 0.38, 0.42)

@export_group("Cabinet")
## The stand is a solid cabinet from the floor up to the fryer (the full depth of the lane): the floor route under the fryer is
## closed and the only way on is over the top, by the rims and the baskets (task 3c-ii-e1) 🟡.
@export var cabinet: bool = true
@export var cabinet_color: Color = Color(0.5, 0.52, 0.56)

@export_group("Oil")
## The oil surface is this far under the rim top 🔍 (the fill line of a fryer vat).
@export var oil_below_rim_cm: float = 7.0
## He floats this far under the oil's surface (the solid surface he stands on in the oil) 🟡.
@export var float_sink_cm: float = 1.5
## How deep the oil looks under its surface (a picture: the float surface is solid) 🔍.
@export var oil_depth_cm: float = 25.0
## In the oil: the first burn this long after he gets in, then one every `tick_interval_s` while he stays; getting out
## resets the clock 🟡.
@export var first_tick_s: float = 0.25
@export var tick_interval_s: float = 1.0
## Half-hearts per burn: 2 = 1 heart 🟡.
@export var damage_half_hearts: int = 2
## A 라면 keeps off the oil: a probe this far above the rim or below the float surface still counts as walking into it (metres).
@export var hot_band_m: float = 0.4
## The short gold flash of a re-fried piece 🟡.
@export var refry_cue_s: float = 0.45
@export var oil_color: Color = Color(0.86, 0.6, 0.12, 0.55)
@export var oil_deep_color: Color = Color(0.55, 0.32, 0.06)

@export_group("Parts")
## The cook behind the vats.
@export var cook: CookDefScript
## The 튀김 the fryer keeps putting out.
@export var spawner: SpawnDefScript
## The fry basket in each vat (null: none).
@export var basket: BasketDefScript
## The cook's right hand: the skimmer and the tongs (null: none; task 3c-ii-e2).
@export var right_hand: HandDefScript
## The oil spatter and its hot spots (null: none; task 3c-ii-f).
@export var spatter: SpatterDefScript


## From the rim top down to the surface he floats at (real cm).
func float_drop_cm() -> float:
	return oil_below_rim_cm + float_sink_cm
