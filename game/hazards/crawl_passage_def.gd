extends Resource
## The secret crawl passage under the loft's floorboards (task 3c-iii-a2-6), as data. Data: data/loft/crawl_passage.tres. Sizes are real
## centimetres 🔍; every number is 🟡 until a playtest.

@export_group("Places (ids of map01_layout.tres)")
## The cabinet step whose top is the crawl space's floor (its mouth is in the loft's left face behind the drawers), the loft block it runs through and
## the end wall past the hole.
@export var step_platform_id: String = "k4_cab_4"
@export var loft_platform_id: String = "k4_loft"
@export var end_wall_platform_id: String = "k4_loft_end"

@export_group("Crawl space (real cm 🔍)")
## Its height: over him (5.5 cm) and under the rat (8 cm). The boards over it are what is left up to the loft floor.
@export var height_cm: float = 6.0
## The drawer front left of it at the loft's face, and the solid it keeps before the loft's last board.
@export var mouth_wall_cm: float = 0.4
@export var end_margin_cm: float = 2.0
## W takes him through a mouth from this near it (real cm).
@export var use_reach_cm: float = 8.0
## The lip he comes out on, at the hole's far edge, against the end wall: one-way (look_down drops through it).
@export var lip_width_cm: float = 4.0
@export var lip_thickness_cm: float = 1.0
@export var dark_color: Color = Color(0.05, 0.04, 0.04, 1)
@export var lip_color: Color = Color(0.36, 0.28, 0.2, 1)
