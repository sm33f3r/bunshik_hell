extends Resource
## The boss's gray-box stand-in (task 3c-iii-b2b-2), as data: what rises out of the pan after the manager's throw, what stands in its place once the boss is beaten, and the
## placeholder cutscenes around them. Real sizes are marked (real) and are real centimetres times the world scale (17.45 game m per real m); every other number is a guess
## until a playtest. A real cutscene later replaces the placeholders by cutscene id: the two CutsceneDefs below carry the ids ("boss_emerge", "delivery").
## Data: data/arena/boss_stand_in.tres. Pieces: hazards/boss_stand_in.gd (the mass), hazards/boss_defeated.gd (crust, spill, zone), cutscenes/placeholder_card.gd (the card).

const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")
const AttackDefScript := preload("res://hazards/boss_attack_def.gd")
const CheeseOrderDefScript := preload("res://hazards/cheese_order_def.gd")
const ShellDefScript := preload("res://hazards/boss_shell_def.gd")

@export_group("Cutscenes (swappable by id)")
## The emerge: its duration is the whole placeholder (the heave first, then the rise); its label shows during it.
@export var emerge_cutscene: CutsceneDefScript
## The delivery after the boss: a black card for its duration, then the scene below.
@export var delivery_cutscene: CutsceneDefScript

@export_group("The cheese order at 50% (task 3d-4)")
## The scene that plays when the teeth reach its trigger (data/arena/cheese_order.tres); null = none: the fight has no phase 2 and no hit is held back.
@export var cheese_order: CheeseOrderDefScript

@export_group("The cheese shell and the spare burner (task 3d-5a)")
## The shell of cheese over the mouth in phase 2 and the re-melt at the spare burner (data/arena/boss_shell.tres); null = none: phase 2 has no shell.
@export var shell: ShellDefScript

@export_group("The emerge")
## The sauce heaves and bubbles faster for this long before the mass rises; it goes on during the rise.
@export var heave_s: float = 1.0
## Bubbles pop this many times faster at the height of it, and the sauce's surface swells and sinks by `heave_cm` (real cm) `heave_hz` times a second.
@export var bubble_speedup: float = 4.0
@export var heave_cm: float = 1.5
@export var heave_hz: float = 2.5
## The camera holds on the mass at this follow speed (the hand's flight uses 14).
@export var camera_follow_speed: float = 4.0
@export var label_font_size: int = 44
## The rise starts at this fraction of the mass's size (height and width).
@export var rise_start_height: float = 0.04
@export var rise_start_width: float = 0.8

@export_group("The lid pushed off (task 3c-iii-b2b-3)")
## While the mass rises (u = 0..1 of the rise) the lid it lifts goes from the pan to its spot on the counter: it starts to move at `lid_push_from_u` and has arrived at `lid_push_to_u`.
## On the way it is lifted `lid_lift_cm` (real cm) over a straight line between the two and tipped by up to `lid_tilt_deg` (toward the side it slides to). Nothing but a picture:
## the lid is not solid while it moves.
@export var lid_push_from_u: float = 0.15
@export var lid_push_to_u: float = 0.75
@export var lid_lift_cm: float = 14.0
@export var lid_tilt_deg: float = 16.0

@export_group("Rolling through it (task 3c-iii-b2b-3)")
## A roll into the mass (the roll input) from one of the pan's rims takes him inside: he is within `enter_reach_m` of the mass's side face (the side of his body, metres) and his
## feet are within `enter_rim_window_m` of the rim's top. Inside he is hidden, untouchable, and only the roll input does anything: it takes him out on the side the stick or
## the move keys point to (a push stronger than `exit_deadzone`), else the side he came in from, on the range's top beside the pan: `exit_gap_m` clear of the pan's outer wall,
## rolling on (`exit_rolls`). `body_half_width_m` is the half width of his body lying down (metres).
@export var enter_reach_m: float = 0.35
@export var enter_rim_window_m: float = 0.3
@export var exit_gap_m: float = 0.3
@export var exit_deadzone: float = 0.3
@export var exit_rolls: bool = true
@export var body_half_width_m: float = 0.48

@export_group("The mass (a huge sagging slug that fills the pan)")
## Its top is this far over the pan's rim (real cm).
@export var rise_above_rim_cm: float = 45.0
## The head is a second, higher lump: its centre is this fraction of the body's half width from the middle (negative = toward the player's side, left), as wide as this
## fraction of it, and the body is this fraction as high as the head.
@export var head_offset_frac: float = -0.28
@export var head_width_frac: float = 0.55
@export var body_height_frac: float = 0.6
## Its sag: lips of it hang over each rim, this far out and this far down (real cm).
@export var overhang_cm: float = 5.0
@export var sag_cm: float = 5.0
## Half of its depth, as a fraction of the character lane's depth.
@export var depth_frac: float = 0.45
## The scatter of the pieces is made from this seed (the same every time).
@export var piece_seed: int = 11

@export_group("Its pieces (real sizes, real cm)")
## Ramen-style strands: a cut strand of the noodle is 20 cm (real) long and 0.2 cm across.
@export var strand_count: int = 120
@export var strand_length_cm: float = 20.0
@export var strand_diameter_cm: float = 0.2
## Rice cakes: 5 cm long and 1.5 cm across (real). The loose scatter of them on the mass is gone (task 3d-1): the only rice cakes left on it are the teeth of the mouth (one size, these two
## numbers), and the spill after the boss.
@export var tteok_length_cm: float = 5.0
@export var tteok_diameter_cm: float = 1.5
## Melted cheese drapes: a flat tongue this wide and long (a guess, real cm), this thick as a fraction of the width.
@export var cheese_count: int = 7
@export var cheese_width_cm: float = 6.0
@export var cheese_length_cm: float = 22.0
@export var cheese_thickness_frac: float = 0.35
## The eyes: each is half a boiled egg, cut face out: the face is 4 cm wide and 5.5 cm tall (real), half an egg deep (2 cm), the yolk 2.2 by 2.6 cm. They sit this far apart (real cm)
## on the head, at this fraction of the head's height.
@export var egg_face_cm: Vector2 = Vector2(4.0, 5.5)
@export var egg_depth_cm: float = 2.0
@export var yolk_cm: Vector2 = Vector2(2.2, 2.6)
@export var eye_gap_cm: float = 20.0
@export var eye_height_frac: float = 0.62

@export_group("The mouth: its 24 captive rice-cake teeth are the boss's health (task 3d-1)")
## The teeth: this many in all, half in an upper row and half in a lower row, each a rice cake of the size above (real, 5 x 1.5 cm) standing on end like a tooth. The boss's health is the number left.
@export var teeth_total: int = 24
## A hit that lands knocks this many teeth loose.
@export var teeth_per_hit: int = 1
## After a hit the mouth cannot be hurt for this long (s); it flashes `flash_color` meanwhile.
@export var hit_invulnerable_s: float = 0.6
## Where the mouth sits on the head, below the eyes: its middle's height as a fraction of the head's height over the sauce, the distance between the teeth's middles (real cm, the
## teeth are 1.5 cm across), the gap between the rows (real cm), and how far each tooth is sunk into the mass (a fraction of its width). The dark mouth shows this far (real cm) past the teeth.
@export var mouth_height_frac: float = 0.2
@export var tooth_pitch_cm: float = 1.7
@export var mouth_gap_cm: float = 3.0
@export var tooth_sink_frac: float = 0.3
@export var mouth_margin_cm: float = 1.5
## A knocked-loose tooth flies out toward the side he hit from: it leaves at this speed (m/s) under this gravity (m/s squared) in a lob and lands on the counter or the range's top, this far
## (m) from the pan's outer wall, and each tooth after it this much (m) farther, over `landing_slots` places (then it starts again). It lies there, not solid.
@export var launch_speed_m_s: float = 18.0
@export var tooth_gravity_m_s2: float = 30.0
@export var landing_gap_m: float = 0.5
@export var landing_spacing_m: float = 0.45
@export var landing_slots: int = 4
@export var tooth_spin_rad_s: float = 9.0

@export_group("The eyes follow him (task 3d-1)")
## Each yolk shifts up to this far (real cm) toward him (toward the spot inside the pan while he is inside) and eases there at this speed (per second).
@export var yolk_shift_cm: float = 0.8
@export var eye_follow_speed: float = 8.0

@export_group("Being absorbed (task 3d-1)")
## Inside the boss the absorb meter (0..1) fills in this many seconds and drains `absorb_drain_mult` times as fast once he is out. Full: he melts into the blob for `absorb_melt_s`, then dies.
## Gray box: he is drawn as a ghost through the mass that sinks `absorb_sink_m` (m) as the meter fills and goes from `ghost_color` to `absorb_tint` with it; the melt sinks and shrinks him
## (down to `melt_end_scale` of his size, `melt_sink_m` deeper).
@export var absorb_fill_s: float = 5.0
@export var absorb_drain_mult: float = 2.0
@export var absorb_melt_s: float = 1.0
@export var absorb_sink_m: float = 0.3
@export var melt_sink_m: float = 0.3
@export var melt_end_scale: float = 0.05
@export var ghost_color: Color = Color(1.0, 1.0, 0.85, 0.95)
@export var absorb_tint: Color = Color(0.9, 0.05, 0.05, 0.8)

@export_group("The mid-air roll inside (task 3d-1b)")
## Inside the boss the roll input in the air (after a hop) is a mid-air roll, nowhere else. It drives him toward the teeth, the front of the mass (`air_roll_reach_m`, m), in
## `air_roll_duration_s`; its end (or landing first) is the impact: one tooth knocked loose if the mouth is vulnerable. Gray box, drawn on his ghost: he curls into a ball (`air_roll_curl`,
## a fraction of his size) and tumbles forward about the sideways axis at `air_roll_spin_rad_s` (radians per second, a few turns), then the impact squashes him flat by `air_roll_squash`
## (0..1) for `air_roll_squash_s`. (The slam's front flip is one slow turn in the air, the stomp a plain drop: this is a fast ball.)
@export var air_roll_duration_s: float = 0.3
@export var air_roll_reach_m: float = 0.6
@export var air_roll_spin_rad_s: float = 30.0
@export var air_roll_curl: float = 0.6
@export var air_roll_squash: float = 0.5
@export var air_roll_squash_s: float = 0.2

@export_group("The attack inside (task 3d-2c)")
## Jump then roll inside is the attack. A roll pressed on the ground waits `roll_window_s` for a jump: a jump pressed inside that window (or the roll after a jump, any time in the air) is the mid-air roll, and
## with no jump the roll is the exit, at most `roll_window_s` later than the press. The mid-air roll knocks `air_roll_teeth` teeth loose (the last one if only one is left). The roll in that
## lets him in knocks one tooth loose and its invulnerability (`hit_invulnerable_s`) does not stop the FIRST mid-air roll of the visit; after that every hit keeps the normal one.
@export var roll_window_s: float = 0.15
@export var air_roll_teeth: int = 2

@export_group("Readable inside (task 3d-2c)")
## While he is inside, the mass's core, strands and drapes on its front (toward the camera) are this opaque (1 = as outside); the teeth, the mouth and the eyes stay solid. His ghost is `ghost_color`,
## drawn over `ghost_outline_color` in a hull `ghost_outline_scale` times his size. On a hit the teeth and the mass jolt for `jolt_s`: the mass `jolt_mass_cm` (real cm) up and down, the teeth
## `jolt_teeth_cm` (real cm) forward and back, `jolt_hz` times a second, dying away.
@export var inside_front_alpha: float = 0.3
@export var ghost_outline_color: Color = Color(0.08, 0.02, 0.0, 1)
@export var ghost_outline_scale: float = 1.18
@export var jolt_s: float = 0.3
@export var jolt_mass_cm: float = 2.5
@export var jolt_teeth_cm: float = 1.2
@export var jolt_hz: float = 16.0

@export_group("The jump and roll hint (task 3d-2c)")
## Until his first successful mid-air roll of the session the key or button of the jump, and then of the roll (what the device in use calls them: no words), floats `hint_height_m` over him.
## `hint_font_size` and `hint_pixel_size` size its Label3D; `hint_color` is its colour.
@export var hint_height_m: float = 1.6
@export var hint_font_size: int = 96
@export var hint_pixel_size: float = 0.012
@export var hint_color: Color = Color(1.0, 1.0, 1.0, 1)

@export_group("The clench (task 3d-2c)")
## When he leaves the boss its mouth clenches for `clench_s`: the two rows of teeth close (`clench_close_s` to shut, each row moving `mouth_gap_cm / 2 + clench_bite_cm` toward the other), and a roll
## into it from a rim bounces him off with `clench_bounce_m_s` (sideways away from the mass, up): no entry, no tooth, no harm. In its last `clench_wobble_s` the teeth wobble (`clench_wobble_cm` real
## cm, `clench_wobble_hz` times a second) and then the mouth opens, and he can go in again. After he comes out the next attack starts `attack_after_exit_min_s`..`attack_after_exit_max_s` later.
@export var clench_s: float = 4.0
@export var clench_wobble_s: float = 0.5
@export var clench_close_s: float = 0.12
@export var clench_bite_cm: float = 0.4
@export var clench_wobble_cm: float = 0.5
@export var clench_wobble_hz: float = 22.0
@export var clench_bounce_m_s: Vector2 = Vector2(1.5, 5.0)
@export var attack_after_exit_min_s: float = 0.5
@export var attack_after_exit_max_s: float = 1.0

@export_group("Sauce on the eyes (task 3d-3a)")
## A sauce flick fired toward the boss from within `eye_reach_m` of the pan's outer wall (either side) arcs up to an uncovered eye in `sauce_shot_s` (peaking `sauce_shot_arc_m` over the straight line)
## and splats on it: the splat is `splat_scale` times the egg's face. A covered eye clears after `eye_cover_s`. Both covered: blind for `blind_s`, then both clear, and for `blind_immune_s` more the
## sauce slides off (no eye can be covered). Blind, his lash, slam and spit aim at a spot at least `blind_min_distance_m` from him; the yolks swing about `blind_swing_cm` (real cm) at `blind_swing_hz`.
@export var eye_reach_m: float = 8.0
@export var eye_cover_s: float = 6.0
@export var blind_s: float = 5.0
@export var blind_immune_s: float = 6.0
@export var blind_min_distance_m: float = 4.0
@export var sauce_shot_s: float = 0.35
@export var sauce_shot_arc_m: float = 1.2
@export var splat_scale: float = 1.2
@export var splat_color: Color = Color(0.75, 0.12, 0.08, 1)
@export var blind_swing_cm: float = 1.6
@export var blind_swing_hz: float = 2.5

@export_group("Sauce puddles from the boil-over (task 3d-3a)")
## Each wave leaves `puddle_count` small puddles on its side when it fades (`puddle_width_cm` real cm across, `puddle_height_cm` high), harmless, `puddle_life_s` long, `puddle_gain` sauce when he
## touches one (it is then used up). At most `puddle_max` exist (a new one takes the oldest's place). They keep `puddle_margin_m` clear of the pan, the shelf steps, the lid and the cup, and
## `puddle_gap_m` from each other. `puddle_fade_s` is how long one takes to shrink away at the end.
@export var puddle_count: int = 2
@export var puddle_life_s: float = 8.0
@export var puddle_max: int = 4
@export var puddle_gain: int = 1
@export var puddle_width_cm: float = 4.0
@export var puddle_height_cm: float = 0.3
@export var puddle_margin_m: float = 0.6
@export var puddle_gap_m: float = 1.2
@export var puddle_fade_s: float = 0.5
@export var puddle_color: Color = Color(0.78, 0.10, 0.07, 1)

@export_group("Soaked noodles (task 3d-3a)")
## Water makes the noodles swell and hang limp: each strand is `limp_scale` times as thick and long (x, y along it, z), sags `limp_droop_cm` and goes `limp_color`; the mouth hangs slack, its lower
## row `slack_drop_cm` lower, over `slack_s`.
@export var limp_scale: Vector3 = Vector3(1.4, 0.6, 1.4)
@export var limp_droop_cm: float = 1.5
@export var limp_color: Color = Color(0.98, 0.95, 0.80, 1)
@export var slack_drop_cm: float = 1.2
@export var slack_s: float = 0.25

@export_group("Its attacks (task 3d-2a)")
## The attacks the scheduler (boss_attacks.gd) picks from: one BossAttackDef each (3d-2b and Phase 2 add to the list). It starts `attack_first_delay_s` after the emerge ends (or after the start or
## a respawn when there is no emerge); between attacks it idles a seeded draw of `attack_idle_min_s`..`attack_idle_max_s`; no attack runs more than `attack_max_in_a_row` times running.
@export var attacks: Array[AttackDefScript] = []
@export var attack_first_delay_s: float = 2.0
@export var attack_idle_min_s: float = 1.5
@export var attack_idle_max_s: float = 2.5
@export var attack_max_in_a_row: int = 2
## The scheduler's seed (added to the run's seed).
@export var attack_seed: int = 31
## Task 3d-5b (Phase 2, all 🟡): the four Phase 1 attacks run their telegraph and recovery at this many times their time, and the idle gap is a seeded draw of the two numbers below (Phase 1 keeps `attack_idle_*`).
## The cheese attacks (needs_melted) have this many times their weight while the shell is MELTED, and are never picked in any other state.
@export var phase2_time_mult: float = 0.8
@export var phase2_idle_min_s: float = 1.2
@export var phase2_idle_max_s: float = 2.0
@export var cheese_weight_mult: float = 2.0
## Task 3d-5c: while he is stuck in cheese (a curtain's sheet, the blanket) no new attack starts; the next one waits this long (s) after he is free.
@export var cheese_stuck_wait_s: float = 1.0

@export_group("Colours")
@export var mouth_color: Color = Color(0.20, 0.03, 0.03, 1)
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 1)
@export var core_color: Color = Color(0.62, 0.20, 0.10, 1)
@export var strand_color: Color = Color(0.93, 0.82, 0.45, 1)
@export var tteok_color: Color = Color(0.96, 0.86, 0.78, 1)
@export var cheese_color: Color = Color(0.99, 0.78, 0.14, 1)
@export var egg_white_color: Color = Color(0.98, 0.97, 0.92, 1)
@export var yolk_color: Color = Color(0.98, 0.70, 0.08, 1)

@export_group("The defeated placeholder")
## A cracked cheese crust in the pan: this many plates, this thick (real cm), with cracks this wide, each tilted by up to this many degrees.
@export var crust_color: Color = Color(0.90, 0.68, 0.20, 1)
@export var crust_piece_count: int = 7
@export var crust_thickness_cm: float = 0.6
@export var crack_gap_cm: float = 1.0
@export var crust_tilt_deg: float = 7.0
## Loose rice cakes lie on the counter beside the pan (real size: tteok_length_cm and tteok_diameter_cm). The spill runs from this far left of the seam between the counter
## and the range (on the counter) to this far right of it (on the range's flat top, short of the pan), real cm.
@export var spill_count: int = 16
@export var spill_left_of_seam_cm: float = 2.0
@export var spill_right_of_seam_cm: float = 12.0
## The trigger over the spill: his feet within this height over the surface (metres) and anywhere along the spill.
@export var spill_zone_height_m: float = 3.0

@export_group("The delivery card")
## The black fade before the card, in seconds.
@export var card_fade_s: float = 0.6
@export var card_font_size: int = 64
## Where the game goes after the card ("" = the scene the game boots into: there is no title screen yet).
@export var delivery_scene_path: String = ""


## The rise's length: the cutscene's duration less the heave.
func rise_s() -> float:
	return maxf(emerge_cutscene.duration_s - heave_s, 0.1) if emerge_cutscene != null else 3.0


## Task 3d-5b: is `id` a cheese attack of this boss (it needs the MELTED shell)?
func is_cheese_attack(id: String) -> bool:
	for def: AttackDefScript in attacks:
		if def != null and def.id == id:
			return def.needs_melted
	return false


## Task 3d-5b: the shell the debug start asks for. A forced cheese attack (--boss-attack=<id>) with no --boss-shell starts phase 2 with the shell MELTED, and holds it there (see `holds_melted`).
func debug_shell(shell_arg: String, attack_id: String) -> String:
	if shell_arg == "" and attack_id != "" and is_cheese_attack(attack_id):
		return "melted"
	return shell_arg


## Task 3d-5b: --boss-attack=<cheese attack>: the shell's MELTED never times out (a hardened one comes back by the re-melt).
func holds_melted(attack_id: String) -> bool:
	return attack_id != "" and is_cheese_attack(attack_id)
