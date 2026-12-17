extends Resource
## What the loft rat leaves when it dies (task 3c-iii-a2-4), as data: a red spray of blood, its teeth flying out as short-lived pieces, blood splats on the
## floor that stay until his next death, and the body: the jaw crushed (the trap) or the body flattened (the heavy object). Visual only: nothing here
## hurts him or blocks him except the body, which is a low standable prop (see LoftRatDef). Data: data/hazards/rat_gore.tres. Sizes are real cm
## (times the world scale); every number is 🟡 until a playtest.

@export_group("Blood spray")
@export var spray_droplets_min: int = 26
@export var spray_droplets_max: int = 36
@export var spray_life_s: float = 0.9
@export var spray_speed_min_mps: float = 4.0
@export var spray_speed_max_mps: float = 12.0
@export var spray_spread_deg: float = 70.0
@export var spray_up_bias: float = 0.7
@export var spray_gravity_mps2: float = 22.0
@export var spray_droplet_cm: float = 1.1
@export var blood_color: Color = Color(0.62, 0.04, 0.05, 1)

@export_group("Teeth")
## How many teeth fly out, how fast (m/s), how long each piece lasts (seconds), how hard it spins (degrees per second) and the gravity it falls with.
@export var teeth_count: int = 6
@export var teeth_speed_min_mps: float = 4.0
@export var teeth_speed_max_mps: float = 9.0
@export var teeth_life_s: float = 1.6
@export var teeth_spin_deg_s: float = 540.0
@export var teeth_gravity_mps2: float = 24.0

@export_group("Splats")
## Blood splats on the floor (they stay until his next death): a count, how far (metres) either side they land, their size (real cm, the long side) and thickness.
@export var splats_min: int = 9
@export var splats_max: int = 13
@export var splat_spread_m: float = 2.6
@export var splat_cm_min: float = 1.6
@export var splat_cm_max: float = 4.6
@export var splat_thickness_cm: float = 0.12
@export var splat_color: Color = Color(0.42, 0.03, 0.04, 1)

@export_group("Body")
## The jaw crushed by the trap: the jaw's length is this part of itself, the head droops this many degrees. The crush flattens the body: its height and
## depth scale (the picture; the standable prop is the corpse of the rat's def).
@export var crushed_jaw_scale: float = 0.55
@export var crushed_head_droop_deg: float = 24.0
@export var flatten_scale: Vector3 = Vector3(1.18, 0.15, 1.3)
@export var trap_lie_scale_y: float = 0.3


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if spray_droplets_min < 1 or spray_droplets_max < spray_droplets_min:
		out.append("the spray's droplets %d..%d are not a count" % [spray_droplets_min, spray_droplets_max])
	if teeth_count < 1 or teeth_life_s <= 0.0:
		out.append("teeth fly out as short-lived pieces: a count and a life above 0")
	if splats_min < 1 or splats_max < splats_min:
		out.append("the splats %d..%d are not a count" % [splats_min, splats_max])
	if teeth_life_s >= spray_life_s * 4.0:
		out.append("the teeth (%.1f s) must be short-lived next to the spray (%.1f s)" % [teeth_life_s, spray_life_s])
	return out
