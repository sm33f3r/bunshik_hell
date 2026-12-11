extends Resource
## The K4 fryer cook (hazards/fryer_cook.gd), as data: a standing adult behind the vats, facing the camera, at human scale.
## His whole body is there; his feet (kitchen clogs) stand on the floor lane under the fryer and are solid and standable
## (a WorkerFootDef with `stomps` off: no stomp in task 3c-ii-d). His arms rest at the vats, a picture only (no collider,
## nothing that hurts). The spatula, tongs and basket shake are task 3c-ii-e: they hang on his hands (FryerCook.hand_anchor).
## Sizes are real centimetres 🔍; every gameplay number 🟡. Data: data/fryer/fryer.tres.

const WorkerFootDefScript := preload("res://hazards/worker_foot_def.gd")

@export_group("Where")
## The middle of his body, from the fryer's left end (real cm).
@export var center_cm: float = 40.0
## The space between the fryer's back and his chest (real cm).
@export var behind_cm: float = 6.0

@export_group("Body")
@export var height_cm: float = 170.0
@export var shoulder_height_cm: float = 142.0
@export var hip_height_cm: float = 92.0
@export var knee_height_cm: float = 48.0
@export var shoulder_breadth_cm: float = 42.0
@export var waist_breadth_cm: float = 32.0
@export var chest_depth_cm: float = 24.0
@export var head_height_cm: float = 23.0
@export var head_breadth_cm: float = 16.0
@export var upper_arm_cm: float = 31.0
@export var forearm_cm: float = 27.0
## A hand (gloved) as it rests on the back rim.
@export var hand_width_cm: float = 9.0
@export var hand_height_cm: float = 4.0
## His hands rest this far apart (middle to middle) on the fryer's back rim.
@export var hands_apart_cm: float = 36.0

@export_group("Feet")
## His clogs (solid, standable, `stomps` off).
@export var foot: WorkerFootDefScript

@export_group("Idle")
## A slow sway of his body and arms at the vats (a picture only) 🟡.
@export var idle_sway_cm: float = 1.2
@export var idle_period_s: float = 3.4

@export_group("Look")
@export var shirt_color: Color = Color(0.92, 0.92, 0.9)
@export var apron_color: Color = Color(0.2, 0.22, 0.26)
@export var trouser_color: Color = Color(0.18, 0.18, 0.22)
@export var hair_color: Color = Color(0.1, 0.08, 0.07)
@export var glove_color: Color = Color(0.25, 0.3, 0.38)
