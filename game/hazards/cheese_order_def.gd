extends Resource
## The cheese order at 50% (task 3d-4), as data: when the teeth reach `teeth_trigger` the fight freezes, the camera tilts up to the manager's face, a customer and the manager speak four lines, the camera
## returns, the manager's hand shakes out a bag of shredded cheese that melts over the boss, 4 teeth grow back held in cheese, and the fight goes on in phase 2. Real sizes are 🔍 real centimetres times
## the world scale (17.45 game m per real m); every other number is 🟡 until a playtest. Data: data/arena/cheese_order.tres. Pieces: hazards/boss_cheese_order.gd (the scene),
## hazards/boss_manager_face.gd (his head, neck, shoulders and apron), hazards/boss_stand_in.gd (the teeth and the melt value), hazards/cheese_topping.gd (the shreds, the skin, the drips and the strings).
## Task 3d-4b: his head is `head_scale` times its real size (the one deliberate exception to true scale), the cheese is shredded mozzarella that melts over `melt_s` seconds.

const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")
const LineDefScript := preload("res://hazards/cheese_line_def.gd")
const ThrowDefScript := preload("res://hazards/manager_throw_def.gd")
const PoseDefScript := preload("res://hazards/manager_pose_def.gd")

@export_group("Trigger and freeze")
## The scene starts once per life when a hit leaves this many teeth; no hit takes them lower before it (the clamp).
@export var teeth_trigger: int = 12
## The teeth that grow back, and the boss phase afterwards (3d-5 reads it).
@export var teeth_regrow: int = 4
@export var phase_after: int = 2
## He is put on his feet first: a fall at the world's gravity (a fallback value when his tuning has none), at most this long.
@export var drop_gravity_m_s2: float = 30.0
@export var drop_max_s: float = 3.0
## When the scene is over the next attack starts this soon (it must be within 1.0 s).
@export var next_attack_s: float = 0.8
## The id the scene is asked for by, and its skip guard (the skip input is ignored this long): the cutscene's duration is not used.
@export var cutscene: CutsceneDefScript

@export_group("The camera")
## It tilts up to the face over `tilt_s` and back over `return_s`. It holds on the mass at `camera_follow_speed` (5 settles in about 0.6 s).
@export var tilt_s: float = 1.0
@export var return_s: float = 0.6
@export var camera_follow_speed: float = 5.0

@export_group("The lines")
## Pause between two lines; a line lasts as long as its audio but at least `line_min_s`; with no audio file its subtitle shows `missing_subtitle_s`.
@export var line_gap_s: float = 0.3
@export var line_min_s: float = 1.0
@export var missing_subtitle_s: float = 1.5
## The subtitle, as the manager's first line shows it (hazards/manager_throw.tres): font size in pixels at 1920 x 1080 and its distance above the bottom edge.
@export var subtitle_font_size: int = 52
@export var subtitle_bottom_px: float = 120.0
@export var lines: Array[LineDefScript] = []

@export_group("The manager's face")
## A fat old man's head 🔍 (real cm), seen from the front behind the range, above the pan's rim by `face_above_rim_cm` and `face_back_m` behind the character lane's back edge.
## The head and every feature of the face (the cm below, the eyes, the nose, the jowls, the chin, the mouth) are drawn `head_scale` times their real size: his head is the one deliberate exception to true scale.
@export var head_scale: float = 3.0
@export var head_height_cm: float = 24.0
@export var head_width_cm: float = 21.0
@export var head_depth_cm: float = 20.0
@export var eye_gap_cm: float = 6.5
@export var eye_cm: Vector2 = Vector2(2.6, 1.4)
@export var pupil_cm: float = 1.0
@export var eye_height_frac: float = 0.08
@export var jowl_cm: Vector3 = Vector3(7.0, 8.0, 6.0)
@export var jowl_spread_cm: float = 7.5
@export var jowl_drop_frac: float = 0.34
@export var nose_cm: Vector3 = Vector3(3.0, 3.6, 3.0)
@export var mouth_cm: Vector2 = Vector2(7.0, 2.4)
@export var mouth_height_frac: float = 0.3
@export var mouth_open_frac: float = 1.6
@export var mouth_hz: float = 5.0
@export var chin_cm: Vector3 = Vector3(14.0, 6.0, 10.0)
@export var chin_drop_frac: float = 0.46
@export var eyebag_cm: Vector2 = Vector2(4.2, 1.8)
@export var eyebag_drop_cm: Vector2 = Vector2(0.9, 0.2)
@export var eyebag_color: Color = Color(0.74, 0.55, 0.5, 1)
## A sweaty shine: this many small glossy patches (real cm: width, height) over the brow, the cheeks and the nose, and how glossy the skin is.
@export var sweat_count: int = 9
@export var sweat_cm: Vector2 = Vector2(2.4, 1.1)
@export var sweat_color: Color = Color(1.0, 0.95, 0.88, 1)
@export var skin_roughness: float = 0.32
@export var skin_color: Color = Color(0.9, 0.72, 0.6, 1)
## He blinks every `blink_every_s` seconds, the lids shut for `blink_s`.
@export var blink_every_s: float = 3.4
@export var blink_s: float = 0.16
@export var lid_color: Color = Color(0.84, 0.64, 0.54, 1)
@export var mouth_color: Color = Color(0.25, 0.07, 0.07, 1)
@export var eye_white_color: Color = Color(0.96, 0.95, 0.92, 1)
@export var pupil_color: Color = Color(0.08, 0.06, 0.05, 1)
@export var face_above_rim_cm: float = 80.0
@export var face_back_m: float = 6.0
## He looks off to the side (-1 = screen left, +1 = right) by `look_deg` while the customer speaks; the eyes go `look_pupil_frac` of the way to the eye's edge. Eased over `look_ease_s`.
@export var look_side: float = -1.0
@export var look_deg: float = 32.0
@export var look_pupil_frac: float = 0.6
@export var look_ease_s: float = 0.25

@export_group("The manager's body")
## A thick neck, round shoulders, a belly and an apron under the head, so he stands in the kitchen behind the stove: real sizes 🔍 for an old fat man (width, height, depth in cm), times `body_scale`
## (1 = true scale; only the head is bigger). The torso reaches the floor (`torso_cm.y`: shoulders to floor). The apron hangs on the belly from two straps; it has no lettering.
@export var body_scale: float = 1.0
@export var neck_cm: Vector3 = Vector3(26.0, 14.0, 24.0)
@export var shoulders_cm: Vector3 = Vector3(58.0, 18.0, 30.0)
@export var torso_cm: Vector3 = Vector3(52.0, 115.0, 34.0)
@export var belly_cm: Vector3 = Vector3(54.0, 38.0, 24.0)
@export var arm_cm: Vector2 = Vector2(15.0, 58.0)
@export var apron_cm: Vector3 = Vector3(46.0, 76.0, 3.0)
@export var strap_cm: float = 3.0
@export var shirt_color: Color = Color(0.62, 0.66, 0.68, 1)
@export var apron_color: Color = Color(0.84, 0.82, 0.74, 1)
@export var strap_color: Color = Color(0.5, 0.48, 0.42, 1)

@export_group("The bag and the hand")
## The manager's jointed arm (its real sizes), the bag it holds (real cm: width, height, thickness) and the grip's height over the mass's top; it hangs from above the picture, `hand_z_m` behind the
## character lane's back edge. The hand comes down `hand_in_m` over the camera's return and goes up again over `hand_out_s` after the scene's end (a picture only). The poses blend from `pose_hold` to `pose_shake` and back `shake_hz` times a second for `shake_s`.
@export var arm: ThrowDefScript
@export var pose_hold: PoseDefScript
@export var pose_shake: PoseDefScript
@export var bag_cm: Vector3 = Vector3(14.0, 20.0, 4.0)
@export var bag_color: Color = Color(0.95, 0.9, 0.7, 1)
@export var hand_height_m: float = 7.0
@export var hand_in_m: float = 6.0
@export var hand_z_m: float = 0.6
@export var hand_out_s: float = 0.4
@export var shake_s: float = 1.5
@export var shake_hz: float = 6.0

@export_group("The shreds of mozzarella")
## The bag drops this many thin, slightly curled strips (real cm 🔍: 3 to 5 long, 0.3 wide, `shred_curl_cm` of curl, lying up to `shred_pile_cm` deep on one another), each falling `shred_fall_m` game metres
## in `shred_fall_s`, spread over the whole shake (one MultiMesh). They are pale ivory-yellow, `shred_color_var` apart, lie up to `shred_tilt_deg` off the surface and stay shreds until the melt.
@export var shred_count: int = 600
@export var shred_length_cm_min: float = 3.0
@export var shred_length_cm_max: float = 5.0
@export var shred_width_cm: float = 0.3
@export var shred_curl_cm: float = 0.35
@export var shred_pile_cm: float = 1.6
@export var shred_tilt_deg: float = 25.0
@export var shred_fall_s: float = 0.35
@export var shred_fall_m: float = 7.0
@export var shred_color: Color = Color(0.95, 0.9, 0.66, 1)
@export var shred_color_var: float = 0.04
@export var shred_seed: int = 77

@export_group("The melt")
## One melt value from 0 (shreds) to 1 (melted) (BossStandIn.cheese_melt; other code may set it). After the scene it runs on its own for `melt_s` seconds (physics time: it holds with the game). As it
## rises the strips slide down `melt_sag_cm`, widen (`melt_widen` times), flatten (`melt_flatten` of their curl is lost) and, from `shreds_gone_from` on, sink into the skin: from `skin_from` one smooth,
## glossy, uneven skin (`skin_thickness_cm` thick, `skin_bump_cm` uneven, ending in `skin_lobes` lobes `skin_lobe_deg` deep over `skin_min_lat_deg` of latitude) rises out of the mass, and from `drip_from`
## it hangs drips (`drip_count`, each `drip_width_cm` wide and `drip_length_cm_min` to `drip_length_cm_max` long) and thin stretchy strings (`string_count`, `string_width_cm` wide,
## `string_length_cm_min` to `string_length_cm_max` long), and `brown_spots` browned spots (`brown_spot_cm` across) show. Drips and strings stop short of the mouth and the eyes by `clear_margin_cm` (anything more than `clear_depth_cm` behind one is not in its way).
@export var melt_s: float = 12.0
@export var melt_sag_cm: float = 2.6
@export var melt_widen: float = 1.8
@export var melt_flatten: float = 0.8
@export var shreds_gone_from: float = 0.7
@export var skin_from: float = 0.35
@export var skin_thickness_cm: float = 0.9
@export var skin_hidden_cm: float = 2.0
@export var skin_bump_cm: float = 0.5
@export var skin_lobes: int = 9
@export var skin_lobe_deg: float = 14.0
@export var skin_min_lat_deg: float = 12.0
@export var skin_roughness_melted: float = 0.16
@export var cheese_skin_color: Color = Color(0.98, 0.82, 0.4, 1)
@export var drip_from: float = 0.55
@export var drip_count: int = 14
@export var drip_width_cm: float = 1.2
@export var drip_length_cm_min: float = 5.0
@export var drip_length_cm_max: float = 13.0
@export var string_count: int = 9
@export var string_width_cm: float = 0.15
@export var string_length_cm_min: float = 6.0
@export var string_length_cm_max: float = 20.0
@export var brown_spots: int = 7
@export var brown_spot_cm: float = 2.4
@export var brown_color: Color = Color(0.55, 0.3, 0.1, 1)
@export var clear_margin_cm: float = 1.0
@export var clear_depth_cm: float = 6.0
@export var topping_seed: int = 31

@export_group("The teeth that grow back")
## From `grow_delay_s` into the shake they grow back over `grow_s`, each held by `tooth_strings` thin strings of cheese (real cm: `tooth_string_width_cm` wide, reaching `tooth_string_reach_cm` out to the lip),
## not by a lump.
@export var grow_delay_s: float = 1.0
@export var grow_s: float = 0.5
@export var tooth_strings: int = 3
@export var tooth_string_width_cm: float = 0.25
@export var tooth_string_reach_cm: float = 2.4


## The whole of part 3, from the camera's return to the end of the shake.
func dump_total_s() -> float:
	return return_s + shake_s


## How long a line lasts when its audio is `audio_s` long (0 = no audio file).
func line_length_s(audio_s: float) -> float:
	return maxf(audio_s, line_min_s) if audio_s > 0.0 else missing_subtitle_s
