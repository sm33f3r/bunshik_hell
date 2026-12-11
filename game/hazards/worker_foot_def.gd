extends Resource
## A kitchen worker's feet under a break table (hazards/worker_feet.gd). Each foot is a solid block on the floor
## lane from the start of the scene: he can land on it, stand on it and jump off. Now and then a foot lifts (the
## telegraph), holds a moment, then stomps. Under it: 1 heart and a flat stun, and it crushes enemies (the reaction
## table's "foot" row). Stomp timing differs per foot: each waits a random time in [interval_min_s, interval_max_s].
## Data: data/hazards/worker_foot.tres. All numbers 🟡.

## One foot, real centimetres (times the world scale). He must be able to jump onto it from the floor.
@export var width_cm: float = 12.0
@export var height_cm: float = 8.0
## The two feet of a pair stand this far apart (edge to edge).
@export var pair_gap_cm: float = 5.0
## The telegraph: the foot rises this high (metres) over `lift_s`, holds for `hold_s`, then comes down in `stomp_s`.
@export var lift_m: float = 1.2
@export var lift_s: float = 1.0
@export var hold_s: float = 0.2
@export var stomp_s: float = 0.1
## It stays down this long after the stomp.
@export var down_s: float = 0.5
## Seconds between a stomp (its end) and the next lift: a random value in this range, per foot.
@export var interval_min_s: float = 3.0
@export var interval_max_s: float = 7.0
## false: the feet never lift or stomp (always there, solid and standable): the K4 fryer cook's clogs (task 3c-ii-d) 🟡.
@export var stomps: bool = true
## Half-hearts and the flat stun (seconds) of a stomp on him.
@export var damage_half_hearts: int = 2
@export var stun_s: float = 0.6
## Shoe colours (gray box).
@export var shoe_color: Color = Color(0.25, 0.2, 0.3)
@export var sole_color: Color = Color(0.9, 0.9, 0.85)
