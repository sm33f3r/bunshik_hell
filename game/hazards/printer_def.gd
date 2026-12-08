extends Resource
## A message printer on the K3 range (hazards/message_printer.gd), as data: it prints slips from a message pool (a JSON file, see
## systems/message_pool.gd) while he is near. The slips curl down as paper platforms (hazards/printed_slip.gd). Generic: a fax
## or a ticket machine in a later scene is another def with another pool file. Real centimetres 🔍 (a kitchen order printer is about
## 15 x 19 x 15 cm; thermal paper is 8 cm wide); every number 🟡. Data: data/stove/stove_range.tres.

@export var slot_id: String = "k3_slot_order_printer"
## The JSON pool file it prints from.
@export_file("*.json") var pool_path: String = "res://data/messages/ep01_k3_order_slips.json"

@export_group("Place")
## The machine's middle, real cm from the range's left end; the slips hang to its left (`first_slot_gap_cm` from its middle,
## then `slot_spacing_cm` apart). It stands behind the lane, on the hood: nothing of it is in his way.
@export var x_cm: float = 314.0
@export var width_cm: float = 15.0
@export var height_cm: float = 15.0
## The slips' top surface above the hood top.
@export var slip_height_cm: float = 6.0
@export var first_slot_gap_cm: float = 8.0
@export var slot_spacing_cm: float = 10.0

@export_group("Printing")
## It only prints while he is within this many metres (sideways) of it.
@export var range_m: float = 16.0
@export var interval_min_s: float = 4.0
@export var interval_max_s: float = 7.0
## At most this many slips hang at once.
@export var max_hanging: int = 3
## The first slip comes this long after he gets in range.
@export var first_print_s: float = 1.0
## The beep before a slip (an existing catalog id; "" = none).
@export var beep_sfx_id: String = "special_refused"

@export_group("Slip")
@export var slip_width_cm: float = 8.0
@export var slip_thickness_cm: float = 0.8
## It comes out of the machine in this long.
@export var print_in_s: float = 0.5
## It sags this far while he stands on it (metres, over `sag_s`), and tears off this long after he first lands on it.
@export var sag_m: float = 0.5
@export var sag_s: float = 1.5
@export var tear_after_s: float = 3.0
## A slip nobody lands on drops after this long.
@export var drop_unused_s: float = 8.0
## A torn slip falls (metres per second squared) and is gone after this long.
@export var fall_gravity: float = 30.0
@export var fall_life_s: float = 1.5

@export_group("Slip card")
## Also show the text on screen for this long when a slip prints (a switch for the card).
@export var show_slip_card: bool = true
@export var slip_card_s: float = 3.0

@export_group("DDEOK token")
@export var token_radius_cm: float = 3.0
@export var token_color: Color = Color(1.0, 0.85, 0.3)

@export_group("Look")
@export var body_color: Color = Color(0.22, 0.23, 0.26)
@export var paper_color: Color = Color(0.96, 0.96, 0.9)
@export var rail_color: Color = Color(0.7, 0.72, 0.76)
