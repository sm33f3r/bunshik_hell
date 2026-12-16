extends Resource
## The sauce that squirts out of him like blood when the loft rat bites or chews him (task 3c-iii-a2-3), as data: how many droplets fly, how fast,
## how far they scatter, and the splats they leave on the floor and how long those stay. Visual only: nothing here hurts, blocks or heals.
## Data: data/hazards/sauce_squirt.tres. Sizes are real centimetres (times the world scale); every number is 🟡 until a playtest.

@export_group("Droplets")
## Particles per squirt (a random count between the two, seeded) and how long each flies, seconds.
@export var droplets_min: int = 14
@export var droplets_max: int = 22
@export var droplet_life_s: float = 0.7
## Launch speed (m/s), the cone it scatters in (degrees either side of the launch direction), and how much of the launch points up (0 flat, 1 straight up).
@export var speed_min_mps: float = 4.0
@export var speed_max_mps: float = 9.5
@export var spread_deg: float = 55.0
@export var up_bias: float = 0.8
@export var gravity_mps2: float = 22.0
@export var droplet_cm: float = 0.9
@export var color: Color = Color(0.7, 0.09, 0.05, 1.0)

@export_group("Splats")
## Splats left on the floor under it (a random count, seeded): how far (metres) either side they land, their size (real cm, the long side),
## how thin they are, how long they stay (seconds; the last fifth of it they fade out) 🟡.
@export var splats_min: int = 2
@export var splats_max: int = 4
@export var splat_spread_m: float = 1.6
@export var splat_cm_min: float = 1.4
@export var splat_cm_max: float = 3.4
@export var splat_thickness_cm: float = 0.12
@export var splat_life_s: float = 3.2
@export var splat_color: Color = Color(0.5, 0.06, 0.04, 1.0)

@export_group("Limits")
## At most this many squirts stand in one place at once; a new one takes the oldest one's place 🟡.
@export var max_alive: int = 8


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if droplets_min < 1 or droplets_max < droplets_min:
		out.append("droplets %d..%d are not a count" % [droplets_min, droplets_max])
	if splats_min < 1 or splats_max < splats_min:
		out.append("splats %d..%d are not a count: a bite leaves a mark on the floor" % [splats_min, splats_max])
	if droplet_life_s <= 0.0 or splat_life_s <= droplet_life_s:
		out.append("the splats (%.1f s) must outlast the droplets (%.1f s)" % [splat_life_s, droplet_life_s])
	if speed_max_mps < speed_min_mps or speed_min_mps <= 0.0:
		out.append("the launch speed %.1f..%.1f is not a range" % [speed_min_mps, speed_max_mps])
	if max_alive < 1:
		out.append("max_alive is less than 1")
	return out
