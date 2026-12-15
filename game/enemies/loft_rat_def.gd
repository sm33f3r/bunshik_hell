extends "res://enemies/enemy_def.gd"
## The manager's loft rat (task 3c-iii-a2-2), as data: how big it is (real centimetres 🔍, times the world scale), where it patrols, how it
## sees, chases, bites and grabs, how it drags him to its nest and chews him there, and how long a hit stuns it. It cannot be killed yet
## (the trap comes in a2-3): the stomp, the roll, the slam, the landing and the sauce only stun it (reaction table row "rat").
## Data: data/enemies/loft_rat.tres. Every number is 🟡 until a playtest; the sizes are 🔍 (a real brown rat: body ~22 cm, tail ~20 cm).

@export_group("Places")
## The loft platform it lives on (an id of map01_layout.tres) and the nest's spot on it (a marker id of the layout).
@export var loft_platform_id: String = "k4_loft"
@export var nest_marker_id: String = "k4_slot_rat_nest"

@export_group("Body (real cm 🔍)")
## Nose to rump, jaw included; the height of the torso with its legs; the tail behind it; the depth (z) of the body.
@export var body_length_cm: float = 22.0
@export var body_height_cm: float = 8.0
@export var tail_length_cm: float = 20.0
@export var tail_thickness_cm: float = 1.3
@export var depth_cm: float = 7.0
## The very long jaw: this part of the body length is jaw (the head is a short block behind it) 🟡.
@export var jaw_ratio: float = 0.40
@export var jaw_thickness_cm: float = 1.9
## Where the jaw's hinge is over the feet.
@export var mouth_height_cm: float = 4.6
## How far the mouth is open at rest and at its widest (the telegraph and the bite), degrees between the jaws 🟡.
@export var mouth_rest_deg: float = 8.0
@export var mouth_open_deg: float = 62.0
## The oversized teeth: two long incisors on each jaw, and a row of big teeth behind them.
@export var incisor_length_cm: float = 2.8
@export var incisor_width_cm: float = 1.0
@export var tooth_count: int = 4
@export var tooth_length_cm: float = 1.5
@export var tooth_width_cm: float = 0.9
@export var leg_height_cm: float = 1.6
@export var body_color: Color = Color(0.34, 0.30, 0.29, 1.0)
@export var jaw_color: Color = Color(0.42, 0.36, 0.34, 1.0)
@export var mouth_color: Color = Color(0.55, 0.14, 0.16, 1.0)
@export var tooth_color: Color = Color(0.96, 0.93, 0.78, 1.0)
@export var tail_color: Color = Color(0.74, 0.58, 0.56, 1.0)

@export_group("Sight")
## It sees him within this many metres along the lane, from this far under to this far over its feet, with nothing solid between (line of sight) 🟡.
@export var sight_range_m: float = 16.0
@export var sight_down_m: float = 3.0
@export var sight_up_m: float = 6.0
## How long it keeps chasing after it has lost sight of him, then it goes back to patrolling 🟡.
@export var lose_sight_s: float = 3.0

@export_group("Patrol")
## The stretch of the loft it patrols, real cm from the loft floor's left end: from the wall of the desk's pocket out to the loft boxes 🟡.
@export var patrol_from_cm: float = 76.0
@export var patrol_to_cm: float = 330.0
## How high over the loft floor the far end of the patrol stands (real cm): the top of the loft boxes, the props it climbs 🟡.
@export var patrol_to_rise_cm: float = 16.0
@export var patrol_speed_mps: float = 2.5
@export var patrol_pause_s: float = 1.5
## It never goes nearer than this to the loft floor's right end (the one-way drop to the arena) 🟡.
@export var right_end_margin_m: float = 3.0

@export_group("Chase")
## Faster than his walk (5.5 m/s), slower than his roll (12 m/s) 🟡.
@export var chase_speed_mps: float = 8.0
## Props: it hops up and down no more than this, across no wider a gap (the 라면's hop route) 🟡.
@export var hop_height_m: float = 1.65
@export var hop_gap_m: float = 2.5
@export var hop_crouch_s: float = 0.2
@export var hop_speed_mps: float = 7.0
@export var hop_rest_s: float = 0.4
@export var hop_arc_m: float = 0.9

@export_group("Bite")
## The jaw opens wide this long (the telegraph), then the lunge; it starts when he is within this far of its nose 🟡.
@export var bite_range_m: float = 5.5
@export var bite_telegraph_s: float = 0.5
@export var lunge_dash_mps: float = 16.0
@export var lunge_dash_s: float = 0.3
## The jaws reach this far past its nose in the lunge, and this high over its feet (real cm).
@export var lunge_slack_m: float = 0.5
@export var bite_height_cm: float = 9.5
@export var bite_damage_half_hearts: int = 2
## After a lunge that did not grab him; and between two lunges 🟡.
@export var bite_recover_s: float = 0.9
@export var bite_cooldown_s: float = 0.4

@export_group("Grab and drag")
## Every this-many-th lunge is a grab (the first one of a life is picked by the seed: the lunge number plus the seed's 0 or 1) 🟡.
@export var grab_every: int = 2
## The drag toward the nest, and the window he may wiggle free in (alternations of left and right).
@export var drag_speed_mps: float = 6.0
@export var drag_wiggle_s: float = 2.0
@export var drag_wiggle_required: int = 5
## Free of the jaws: it rests this long before it patrols again 🟡.
@export var freed_pause_s: float = 1.5

@export_group("Nest")
## The nest (a dark pile of shredded invoices under the desk, behind the character lane): size in real cm.
@export var nest_width_cm: float = 70.0
@export var nest_height_cm: float = 5.0
@export var nest_depth_cm: float = 14.0
@export var nest_color: Color = Color(0.17, 0.16, 0.15, 1.0)
## It has him when its mouth is this near the nest's middle (metres).
@export var nest_arrive_m: float = 0.4
## Held in the nest: this much every second (half-hearts), and the harder wiggle 🟡.
@export var chew_interval_s: float = 1.0
@export var chew_damage_half_hearts: int = 1
@export var nest_wiggle_required: int = 10
## After he wiggles out of the nest it rests this long before it patrols 🟡.
@export var nest_release_pause_s: float = 2.0

@export_group("Stun")
## Seconds a stomp, a roll, a slam, a landing or a sauce hit stuns it 🟡.
@export var stun_s: float = 1.5


func scale_cm(cm: float, m_per_cm: float) -> float:
	return cm * m_per_cm


func jaw_length_cm() -> float:
	return body_length_cm * jaw_ratio


## One line per problem of the numbers (empty = none): the chase between his walk and his roll, a jaw that is a good part of the body,
## a mouth that opens wide, teeth that are big, a stun and a window that are not instant.
func problems(walk_mps: float, roll_mps: float) -> Array[String]:
	var out: Array[String] = []
	if chase_speed_mps <= walk_mps or chase_speed_mps >= roll_mps:
		out.append("the chase (%.1f m/s) must be faster than his walk (%.1f) and slower than his roll (%.1f)" % [chase_speed_mps, walk_mps, roll_mps])
	if jaw_ratio < 0.3 or jaw_ratio > 0.5:
		out.append("the jaw is %.0f%% of the body (a very long jaw is about 40%%)" % (jaw_ratio * 100.0))
	if mouth_open_deg < 45.0:
		out.append("the mouth opens only %.0f degrees (a huge mouth opens wide)" % mouth_open_deg)
	if incisor_length_cm < 2.0 or tooth_count < 3:
		out.append("the teeth are not oversized (incisors %.1f cm, %d big teeth)" % [incisor_length_cm, tooth_count])
	if bite_telegraph_s < 0.3 or stun_s <= 0.0 or drag_wiggle_s <= 0.0:
		out.append("the telegraph, the stun and the wiggle window need real time")
	if nest_wiggle_required <= drag_wiggle_required:
		out.append("the wiggle out of the nest (%d) must be harder than in the drag (%d)" % [nest_wiggle_required, drag_wiggle_required])
	if grab_every < 2:
		out.append("not every lunge may be a grab")
	if bite_damage_half_hearts != 2:
		out.append("a bite is 1 heart (2 half-hearts)")
	if chew_damage_half_hearts != 1 or absf(chew_interval_s - 1.0) > 0.001:
		out.append("the chew is half a heart a second")
	if contact_damage_half_hearts != 0:
		out.append("only the bite and the chew hurt (contact damage 0)")
	return out
