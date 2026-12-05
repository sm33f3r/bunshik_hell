extends Resource
## One pile of filling strips on the fillings tray: a solid stepping platform. `name` is the ingredient (Korean, data only,
## never shown). Real centimetres.

@export var name: String = ""
@export_enum("none", "slippery", "springy") var effect: String = "none"
@export var width_cm: float = 10.0
@export var height_cm: float = 4.0
@export var color: Color = Color(1, 1, 1)
