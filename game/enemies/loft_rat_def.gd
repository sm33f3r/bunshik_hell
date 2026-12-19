extends "res://enemies/enemy_def.gd"
## The manager's loft rat (tasks 3c-iii-a2-2, a2-3 and a2-5), as data: how big it is (real centimetres 🔍, times the world scale), where its home is,
## how it sees, chases, bites and grabs, how it drags him to its nest and chews him there, and how long sauce in its face blinds it. It cannot
## be killed yet (the trap comes in a2-4): the stomp, the roll, the slam and the landing bounce off it (no stun, reaction table row "rat"), and
## touching it grabs him; only sauce in its face has an effect: it blinds it.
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
## It NOTICES him within this many metres along the lane (from its home it sees the last stretch of the loft only), from this far under to this far over
## its feet (the window reaches the desk: a2-8, he climbs, and it must see him up on the binder steps and on the boxes), with nothing solid between (line of
## sight; what HE stands on never hides him from it: the ledge he climbed is not a wall) 🟡.
@export var sight_range_m: float = 16.0
@export var sight_down_m: float = 14.0
@export var sight_up_m: float = 14.0
## Once it hunts him (chasing, biting, recovering) it keeps him in sight this far (metres): across the whole loft, so that it follows him wherever he goes 🟡.
@export var chase_range_m: float = 90.0
## How long it keeps chasing after it has lost sight of him (he is out of the window, hidden, or a taller wall is between), then it goes home. Long enough
## for a few hops (each is a crouch, an arc and a rest) 🟡.
@export var lose_sight_s: float = 6.0

@export_group("Home (the nest on the hole, a2-5)")
## The platform's end wall, past the hole (an id of the layout): the hole is between the loft floor's last board and its left face.
@export var end_wall_platform_id: String = "k4_loft_end"
## It never goes nearer than this to the loft floor's right end (the hole): its nose stops this far short of the edge. That spot is its home (metres) 🟡.
@export var edge_margin_m: float = 0.8
## The farthest left its middle ever goes (chasing him), real cm from the loft floor's left end: half its body (11 cm), so that it never steps off the end
## and can still hop onto the first binder step (a2-8: it follows him up the binder steps, it only stops at the desk's flame).
@export var leash_left_cm: float = 11.0
## It is home when its middle is within the guard radius of the hole's middle, and the hole is guarded while it is home and not blind (real cm) 🟡.
@export var guard_radius_cm: float = 40.0
## A guard grab: when he comes into the guarded zone the jaws open this long (seconds, the usual 0.5 s is far too slow for a guard), then the lunge is a grab.
@export var guard_telegraph_s: float = 0.12
## After he is spat out of the nest or the jaws it does not guard for this long (he may get away) 🟡.
@export var guard_grace_s: float = 0.7
## Coming home: this fast (faster than his walk, 5.5 m/s) 🟡.
@export var home_speed_mps: float = 8.0
## Spat out (free of the jaws, drag or nest): thrown away from the hole at this speed, this high (metres per second) 🟡.
@export var spit_speed_mps: float = 9.0
@export var spit_rise_mps: float = 3.0

@export_group("Look behind (a2-6)")
## At home it faces the loft and checks behind (the hole's side) after a random time between these two, for this long; the head turns first, this long
## (the telegraph), and is lifted this far (real cm) while turned so that it shows over its back 🟡.
@export var look_behind_min_s: float = 3.0
@export var look_behind_max_s: float = 6.0
@export var look_behind_s: float = 1.5
@export var look_turn_s: float = 0.3
@export var look_lift_cm: float = 3.0

@export_group("Jump (a real rat 🔍)")
## How high and how far a rat jumps (real cm 🔍: a brown rat clears about 90 cm up and 120 cm across), times the world scale. The route and the hop are made from these.
@export var jump_height_cm: float = 90.0
@export var jump_gap_cm: float = 120.0
## The crouch before a jump, the rest after it landing (seconds) 🟡.
@export var hop_crouch_s: float = 0.2
@export var hop_rest_s: float = 0.4
## The arc is a real one: gravity (m/s², the game's world is not at real time: 🟡), the least room over the higher end (real cm), and the fastest it
## travels along the way (m/s: a long jump goes higher, not faster).
@export var hop_gravity_mps2: float = 60.0
@export var hop_clear_cm: float = 3.0
@export var hop_air_speed_max_mps: float = 30.0
## The picture of a jump: in the crouch the body squashes to this share of its height, in the air it tilts its nose along the arc up to this many degrees 🟡.
@export var hop_squash: float = 0.55
@export var hop_pitch_deg: float = 28.0

@export_group("Chase")
## Faster than his walk (5.5 m/s), slower than his roll (12 m/s) 🟡.
@export var chase_speed_mps: float = 8.0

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
## Free of the jaws: it rests this long before it goes home again 🟡.
@export var freed_pause_s: float = 1.5

@export_group("Nest")
## The nest (a dark pile of shredded invoices over the hole at the end of the passage, behind the character lane): size in real cm.
@export var nest_width_cm: float = 32.0
@export var nest_height_cm: float = 5.0
@export var nest_depth_cm: float = 14.0
@export var nest_color: Color = Color(0.17, 0.16, 0.15, 1.0)
## It has him in the nest when its middle is this near its home (metres).
@export var nest_arrive_m: float = 0.4
## Held in the nest: this much every second (half-hearts), and the harder wiggle 🟡.
@export var chew_interval_s: float = 1.0
@export var chew_damage_half_hearts: int = 1
@export var nest_wiggle_required: int = 10
## After he wiggles out of the nest it rests this long before it goes home 🟡.
@export var nest_release_pause_s: float = 2.0

@export_group("Touch")
## Touching it (from the side or below, not rolling) starts a grab: it is not a bite, so no jaw telegraph first. Never while it rests,
## hops, is blind or already holds him.
@export var touch_grabs: bool = true

@export_group("Blind")
## Sauce in its face (any sauce type: the reaction is keyed by the attack "sauce") blinds it for this long; a new hit starts the time again (never stacks) 🟡.
@export var blind_s: float = 4.0
## A flick counts as hitting its head when it comes from the side it faces (it meets the jaw and the eyes first) 🟡.
@export var blind_head_only: bool = true
## Blind: it stops chasing, sniffs about this far (metres) either side of where it was hit, at this speed, pausing between wanders 🟡.
@export var blind_sniff_radius_m: float = 3.0
@export var blind_sniff_speed_mps: float = 1.6
@export var blind_wander_min_s: float = 0.6
@export var blind_wander_max_s: float = 1.6
## It snaps at random: this long between two snaps (a random time between the two), this long with the jaw opening, and the jaws close on whatever
## is in reach (a bite: 1 heart; never a grab) 🟡. The snap faces a random way.
@export var blind_snap_min_s: float = 0.8
@export var blind_snap_max_s: float = 2.0
@export var blind_snap_telegraph_s: float = 0.25
@export var blind_snap_hold_s: float = 0.2
## The head shakes: the angle either way (degrees) and how often it swings (per second) 🟡.
@export var blind_shake_deg: float = 14.0
@export var blind_shake_hz: float = 3.0
## The sauce over its eyes (real cm, a blob on each side of the head) and its colour.
@export var blind_eye_blob_cm: float = 2.4
@export var blind_sauce_color: Color = Color(0.62, 0.1, 0.07, 1.0)

@export_group("Bait (the snap trap, a2-4)")
## It smells a baited snap trap this far away (metres along the loft, measured from its middle to the trap's middle) while it is home or resting (from its home to the trap is the whole passage and more), goes for it
## at this speed so that its jaws come over the plate, and gives up after this long (seconds), not smelling that trap again for the retry time 🟡.
@export var smell_range_m: float = 40.0
@export var bait_speed_mps: float = 6.0
@export var bait_give_up_s: float = 25.0
@export var bait_retry_s: float = 10.0
## A rat on its way to a bait is only pulled off it by him when he is within this many metres above or below it (the old, short window; the long hunting window is for when it has no smell to follow).
@export var bait_notice_height_m: float = 6.0

@export_group("Death (a2-4)")
## What it leaves (blood, teeth, splats; hazards/rat_gore_def.gd) and the body that stays: a low standable prop, never in the way. The trap leaves it
## lying with its jaw crushed, the heavy object flat: length and height in real cm 🟡 (the body is lower than he can ever be blocked by: 2.4 cm = 0.42 m).
@export var gore: Resource
@export var corpse_trap_length_cm: float = 17.0
@export var corpse_trap_height_cm: float = 2.4
@export var corpse_crush_length_cm: float = 26.0
@export var corpse_crush_height_cm: float = 1.2

@export_group("Squirt")
## Every bite and every chew squirts sauce out of him like blood (visual only): the effect's data 🟡.
@export var squirt: Resource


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
	if bite_telegraph_s < 0.3 or blind_s <= 0.0 or drag_wiggle_s <= 0.0:
		out.append("the telegraph, the blindness and the wiggle window need real time")
	if blind_snap_telegraph_s <= 0.0 or blind_snap_max_s < blind_snap_min_s or blind_wander_max_s < blind_wander_min_s or blind_sniff_radius_m <= 0.0:
		out.append("the blind rat's snaps, wanders and sniffing radius need real values")
	if squirt == null:
		out.append("no squirt effect: a bite and a chew squirt sauce out of him")
	if gore == null:
		out.append("no gore: its death leaves blood, teeth and splats")
	elif gore.has_method("problems"):
		out.append_array(gore.call("problems"))
	if smell_range_m <= 0.0 or bait_speed_mps <= 0.0 or bait_give_up_s <= 0.0:
		out.append("the bait needs a smell range, a speed and a give-up time above 0")
	if corpse_trap_height_cm <= 0.0 or corpse_crush_height_cm <= 0.0 or corpse_trap_height_cm > 3.0 or corpse_crush_height_cm > 3.0:
		out.append("the body is a low prop (a few cm: he can always hop it, even under the shelf)")
	if nest_wiggle_required <= drag_wiggle_required:
		out.append("the wiggle out of the nest (%d) must be harder than in the drag (%d)" % [nest_wiggle_required, drag_wiggle_required])
	if hop_squash <= 0.1 or hop_squash >= 1.0 or hop_pitch_deg < 0.0 or hop_pitch_deg > 60.0:
		out.append("the crouch squashes the body (%.2f of its height) and the arc tilts it (%.0f degrees)" % [hop_squash, hop_pitch_deg])
	if sight_range_m <= 0.0 or chase_range_m < sight_range_m or sight_up_m <= 0.0 or sight_down_m <= 0.0 or lose_sight_s <= 0.0:
		out.append("its sight needs a range, a window, a hunting range at least as long and a time to lose him")
	if jump_height_cm < 60.0 or jump_height_cm > 120.0 or jump_gap_cm < 80.0 or jump_gap_cm > 160.0 or hop_gravity_mps2 <= 0.0 or hop_air_speed_max_mps <= 0.0 or hop_clear_cm <= 0.0 or hop_crouch_s <= 0.0:
		out.append("a rat jumps about 90 cm up and 120 cm across (%.0f, %.0f), with a real arc and a crouch before it" % [jump_height_cm, jump_gap_cm])
	if home_speed_mps <= walk_mps or guard_radius_cm <= 0.0 or guard_telegraph_s <= 0.0 or guard_telegraph_s >= bite_telegraph_s or guard_grace_s < 0.0 or edge_margin_m <= 0.0:
		out.append("the way home (%.1f m/s) must be faster than his walk (%.1f), and the guard needs a radius, a quick (but real) telegraph and an edge margin" % [home_speed_mps, walk_mps])
	if spit_speed_mps <= 0.0:
		out.append("the rat spits him out away from the hole")
	if grab_every < 2:
		out.append("not every lunge may be a grab")
	if bite_damage_half_hearts != 2:
		out.append("a bite is 1 heart (2 half-hearts)")
	if chew_damage_half_hearts != 1 or absf(chew_interval_s - 1.0) > 0.001:
		out.append("the chew is half a heart a second")
	if contact_damage_half_hearts != 0:
		out.append("only the bite and the chew hurt (contact damage 0)")
	return out
