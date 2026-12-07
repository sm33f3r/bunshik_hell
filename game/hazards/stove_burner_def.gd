extends Resource
## One burner of the K3 gas range (hazards/stove_burner.gd), as data. Sizes are real centimetres (times the world scale) 🔍
## (a 분식집 commercial range: grates about 30 cm square, a flame ring about 10 cm across); every number 🟡.
## Where it stands: `x_cm` is the middle of its grate, from the range's left end. Part of data/stove/stove_range.tres.

@export var id: String = ""
@export var x_cm: float = 50.0
@export var grate_width_cm: float = 30.0
## true: it is lit when the section starts (the stove has run all through the break).
@export var start_on: bool = true
## The flame: this wide and this high over the grate (real cm). Touching it is `flame_half_hearts`, every `flame_interval_s`.
@export var flame_width_cm: float = 10.0
@export var flame_height_cm: float = 4.0
@export var flame_half_hearts: int = 2
@export var flame_interval_s: float = 1.0
## Standing on the hot grate (outside the flame) is `grate_half_hearts` every `grate_interval_s`.
@export var grate_half_hearts: int = 1
@export var grate_interval_s: float = 1.0
## Its colour tag: the knob that lights it wears the same one.
@export var color: Color = Color(0.95, 0.75, 0.2)
