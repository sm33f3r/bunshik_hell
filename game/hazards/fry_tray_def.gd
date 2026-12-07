extends Resource
## The tray of frozen 튀김 on the K3 range (hazards/fry_tray.gd), as data (slot k3_slot_frozen_fry_tray). A 분식집 fries 튀김 from
## frozen. Real centimetres from the range's left end 🔍 (a stainless gastronorm tray is 53 x 33 cm; a 군만두 about 6 x 3.4 cm,
## a 김말이 about 9 to 12 cm long and 3 to 4 cm thick); every number 🟡. Data: data/stove/stove_range.tres.

const FriedDefScript := preload("res://enemies/enemy_def.gd")

@export var slot_id: String = "k3_slot_frozen_fry_tray"
## The tray's left edge and its length.
@export var x_cm: float = 205.0
@export var length_cm: float = 52.0
## The empty space between two pieces.
@export var gap_cm: float = 0.4
## The pieces from the left: an EnemyDef each (fried_small, fried_medium, fried_large). A piece wakes in this order.
@export var pieces: Array[FriedDefScript] = []

@export_group("Thaw")
## Seconds until the first piece starts to shake, each next one this much later (so they wake one by one).
@export var thaw_base_s: float = 20.0
@export var thaw_stagger_s: float = 4.0
## The thaw clock runs this many times faster while a lit burner is within heat range of the tray (and back to 1 when it goes out).
@export var heat_rate: float = 3.0
## A lit burner heats the tray when its middle is at most this far (real cm) from the tray's nearest end.
@export var heat_range_cm: float = 50.0
## The shaking, ice-cracking telegraph before a piece comes alive (real time, not sped up by the heat).
@export var telegraph_s: float = 1.0
## The clocks only start once he is this close (metres) to the tray: the section is built long before he gets here.
@export var activate_range_m: float = 40.0

@export_group("Look")
@export var tray_color: Color = Color(0.7, 0.72, 0.76)
@export var tray_height_cm: float = 0.5
