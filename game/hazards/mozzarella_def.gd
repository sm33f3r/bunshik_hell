extends Resource
## The bag of shredded mozzarella on a shelf above the pan (slot k3_slot_mozzarella_bag): scenery that foreshadows the boss. Every
## few seconds a HEAD forms out of the cheese, holds, and sinks back; a different one each time. Gray-box shapes from primitives, no
## text. Real cm; every number 🟡. Data: data/stove/stove_range.tres.

@export var slot_id: String = "k3_slot_mozzarella_bag"
@export var x_cm: float = 283.0
## The shelf's height above the hood top, and the gap (metres) between the lane's back edge and the bag.
@export var shelf_height_cm: float = 30.0
@export var behind_m: float = 0.3
## A 1 kg food-service bag.
@export var bag_width_cm: float = 22.0
@export var bag_height_cm: float = 30.0
@export var head_width_cm: float = 14.0
@export var form_interval_min_s: float = 8.0
@export var form_interval_max_s: float = 12.0
@export var form_s: float = 0.6
@export var hold_s: float = 2.0
@export var sink_s: float = 0.6
## The head shapes it picks from (ids of hazards/mozzarella_heads.gd); never the same one twice in a row.
@export var variants: PackedStringArray = PackedStringArray(["scream", "toothy_grin", "eyeless", "two_faced", "cow", "melting", "ddeok_dude", "boss_maw", "many_eyes", "long_jaw"])
@export var cheese_color: Color = Color(0.97, 0.93, 0.78)
@export var bag_color: Color = Color(0.9, 0.92, 0.95, 0.35)
