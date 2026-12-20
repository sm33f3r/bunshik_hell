extends Resource
## One part of the kitchen arena (task 3c-iii-b1) and the real-world size it stands for: the check in ProgressGraph.arena_problems compares the
## layout's placed platform with `width_cm` x `height_cm` times the world scale (17.45 game m per real m). Data: data/arena/kitchen_arena.tres.

## The layout platform (id of map01_layout.tres).
@export var id: String = ""
## Its length along the lane, real centimetres.
@export var width_cm: float = 0.0
## Its top this high (real cm) over the top of `above_id` ("" = over the arena floor).
@export var height_cm: float = 0.0
@export var above_id: String = ""
## true: a real-world size 🔍 (checked against a real object); false: a gray-box stand-in 🟡 (a step, a rim wide enough to stand on).
@export var real: bool = false
