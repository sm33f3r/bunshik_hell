extends Resource
## One knob on the front rim of the K3 range top (hazards/stove_knob.gd). A stomp or a slam on it turns the burner it is
## linked to on or off. Real centimetres 🔍; every number 🟡. It never wears out: it can be toggled for ever.

@export var id: String = ""
## The burner it lights and puts out.
@export var burner_id: String = ""
## Where its middle is, from the range's left end.
@export var x_cm: float = 10.0
@export var width_cm: float = 5.0
@export var height_cm: float = 5.0
