extends Resource
## The loft's snap trap and its mozzarella crumb (task 3c-iii-a2-4), as data. A wooden snap trap lies on the open loft floor between the desk and the
## loft boxes, out of the rat's patrol. A crumb of mozzarella on the desk can be pushed off its edge and along the floor onto the trap (a baited trap:
## the rat smells it, goes for it and snaps it: it dies). Without bait the rat still sets it off when it crosses it chasing him (his jaws on the plate);
## so does he, if he steps on it. One snap per life: a death builds a new trap and a new crumb.
## Data: data/loft/snap_trap.tres. Sizes are real centimetres 🔍 (times the world scale); every other number is 🟡 until a playtest.

const StickDefScript := preload("res://hazards/stick_def.gd")

@export_group("Trap (real cm 🔍)")
## A wooden snap trap for a mouse or a small rat: about 10 x 5 cm and 2 cm high.
@export var trap_length_cm: float = 10.0
@export var trap_depth_cm: float = 5.0
@export var trap_height_cm: float = 2.2
## The bait pad in the middle of the plate, and the swinging bar (thickness) that snaps shut.
@export var pad_width_cm: float = 2.4
@export var bar_thickness_cm: float = 0.5
## How long the bar takes to swing shut (seconds).
@export var snap_s: float = 0.08
@export var wood_color: Color = Color(0.72, 0.55, 0.32, 1)
@export var bar_color: Color = Color(0.62, 0.64, 0.68, 1)
@export var pad_color: Color = Color(0.45, 0.33, 0.2, 1)

@export_group("Trigger")
## A body whose feet are lower than the trap's top plus this (real cm) sets it off: a jump clears it.
@export var trigger_margin_cm: float = 0.3
## His footprint along the lane (half of his 0.96 m body), metres.
@export var body_half_width_m: float = 0.48
## On him: this much damage (half-hearts: 2 hearts), then he is pinned (the stick status: it frees him after the timeout or a wiggle).
@export var damage_half_hearts: int = 4
@export var pin: StickDefScript
## How far in the height the rat may stand off the trap's floor and still set it off (it never does while hopping), metres.
@export var rat_height_slack_m: float = 0.8

@export_group("Crumb (real cm 🔍)")
@export var crumb_width_cm: float = 1.6
@export var crumb_height_cm: float = 1.0
@export var crumb_depth_cm: float = 1.4
@export var crumb_color: Color = Color(0.98, 0.9, 0.55, 1)
## Pushing: while he walks into it, it moves with him and keeps this part of his speed when he stops pushing; never faster than the cap (m/s) 🟡.
@export var push_gain: float = 0.5
@export var push_max_mps: float = 6.0
## He pushes it only with his feet within this of its base (metres), and from this close (metres) past his footprint 🟡.
@export var push_feet_window_m: float = 0.35
@export var push_contact_m: float = 0.05
## It slides to a stop (m/s^2), falls (m/s^2) and keeps this part of its sideways speed when it lands; it never falls faster than the cap (m/s) 🟡.
@export var friction_mps2: float = 14.0
@export var gravity_mps2: float = 30.0
@export var land_keep: float = 0.7
@export var fall_cap_mps: float = 25.0
## It is put back at its start when it has fallen this far below it (metres).
@export var lost_below_m: float = 60.0


func trap_length_m(m_per_cm: float) -> float:
	return trap_length_cm * m_per_cm


## Where a crumb pushed at the speed `walk_mps` off a desk `fall_m` above the floor lands, metres past the desk's edge (the push's sideways speed times the fall time).
func landing_past_edge_m(walk_mps: float, fall_m: float) -> float:
	var speed: float = minf(walk_mps * push_gain, push_max_mps)
	return speed * sqrt(2.0 * maxf(fall_m, 0.0) / maxf(gravity_mps2, 0.001))


## One line per problem of the numbers (empty = none).
func problems() -> Array[String]:
	var out: Array[String] = []
	if absf(trap_length_cm - 10.0) > 3.0 or absf(trap_depth_cm - 5.0) > 2.0:
		out.append("the trap is %.1f x %.1f cm (a wooden snap trap is about 10 x 5)" % [trap_length_cm, trap_depth_cm])
	if damage_half_hearts != 4:
		out.append("the trap costs him 2 hearts (4 half-hearts), not %d" % damage_half_hearts)
	if pin == null or absf(pin.timeout_s - 1.5) > 0.001 or pin.wiggle_required < 1:
		out.append("he is pinned for 1.5 s and may wiggle free (a pin with a 1.5 s timeout and a wiggle)")
	if push_gain <= 0.0 or push_gain > 1.0 or friction_mps2 <= 0.0 or gravity_mps2 <= 0.0:
		out.append("the crumb's push, friction and gravity need real values")
	if pad_width_cm <= 0.0 or pad_width_cm >= trap_length_cm:
		out.append("the bait pad (%.1f cm) must be narrower than the trap (%.1f cm)" % [pad_width_cm, trap_length_cm])
	return out
