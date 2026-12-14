extends Resource
## One piece of a 찜기's body, stacked from the bottom up: a burner base, a tier, the lid. All sizes are REAL
## centimetres (the section builder scales them with the world, like every other prop); every number is 🟡.
## Each part is a solid box centred on the 찜기: a part narrower than the one under it leaves a ledge he can
## stand on, so a stack of narrowing parts is a staircase up to the lid.

@export var id: String = ""
@export var width_cm: float = 10.0
@export var height_cm: float = 2.0
## The picture colour of a body part. The lid takes the def's lid colours (it glows).
@export var color: Color = Color(0.55, 0.38, 0.22, 1)
## The top of the last part of a 찜기 is its lid: the only place that works it.
@export var is_lid: bool = false
