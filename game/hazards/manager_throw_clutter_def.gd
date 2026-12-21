extends Resource
## One piece of the kitchen clutter the manager's throw flies over (task 3c-iii-b2a): a pot, a crate or a shelf board, a gray-box picture
## only (no collider, it stands behind the character lane). Sizes are real centimetres 🔍 (times 17.45 game m per real m); x is metres from
## the hole's middle along the flight, y real centimetres over the catching floor. Data: data/arena/manager_throw.tres.

@export_enum("pot", "crate", "shelf") var kind: String = "crate"
@export var x_m: float = 0.0
@export var y_cm: float = 0.0
@export var width_cm: float = 20.0
@export var height_cm: float = 20.0
