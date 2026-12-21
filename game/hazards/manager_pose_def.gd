extends Resource
## One pose of the manager's arm (task 3c-iii-b2a-fix), as data: the joint angles the arm blends into. Every number is 🟡 until a playtest.
## Angles are degrees seen from the front, counter-clockwise positive, 0 = pointing right (the throw goes right). The shoulder angle is the upper arm's direction;
## the elbow, the wrist and the finger angles are bends relative to the part before them (elbow 0 = straight arm). Data: data/arena/manager_throw.tres (poses).

## Which pose: reach, catch, lift, sniff, windup, swing, follow or retreat. Each is the pose at the END of its phase (reach: the start of the catch).
@export var id: String = "reach"
@export var shoulder_deg: float = 0.0
@export var elbow_deg: float = 0.0
@export var wrist_deg: float = 0.0
## The four fingers' three joints (base knuckle, middle, tip), the same for each finger before its own curl scale.
@export var finger_deg: Vector3 = Vector3.ZERO
## The thumb's two joints (base, tip).
@export var thumb_deg: Vector2 = Vector2.ZERO
## When the fingers move while blending INTO this pose: 0 = with the arm, 0.8 = only in the last fifth of the phase (a snap).
@export_range(0.0, 0.95) var finger_start: float = 0.0
