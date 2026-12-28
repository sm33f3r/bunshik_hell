extends Resource
## The cheese order at 50% (task 3d-4), as data: when the teeth reach `teeth_trigger` the fight freezes, the camera tilts up to the manager's face, a customer and the manager speak four lines, the camera
## returns, the manager's hand shakes out a bag of shredded cheese that melts over the boss, 4 teeth grow back held in cheese, and the fight goes on in phase 2. Real sizes are 🔍 real centimetres times
## the world scale (17.45 game m per real m); every other number is 🟡 until a playtest. Data: data/arena/cheese_order.tres. Pieces: hazards/boss_cheese_order.gd (the scene),
## hazards/boss_manager_face.gd (his face), hazards/boss_stand_in.gd (the cheese on the mass and the teeth).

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
@export var skin_color: Color = Color(0.9, 0.72, 0.6, 1)
@export var mouth_color: Color = Color(0.25, 0.07, 0.07, 1)
@export var eye_white_color: Color = Color(0.96, 0.95, 0.92, 1)
@export var pupil_color: Color = Color(0.08, 0.06, 0.05, 1)
@export var face_above_rim_cm: float = 70.0
@export var face_back_m: float = 2.0
## He looks off to the side (-1 = screen left, +1 = right) by `look_deg` while the customer speaks; the eyes go `look_pupil_frac` of the way to the eye's edge. Eased over `look_ease_s`.
@export var look_side: float = -1.0
@export var look_deg: float = 32.0
@export var look_pupil_frac: float = 0.6
@export var look_ease_s: float = 0.25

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

@export_group("The shreds of cheese")
## A strand of shredded cheese 🔍 (real cm), this many a second while the bag shakes, falling this fast onto the mass.
@export var shred_length_cm: float = 4.0
@export var shred_diameter_cm: float = 0.4
@export var shred_per_s: float = 40.0
@export var shred_speed_m_s: float = 9.0
@export var shred_color: Color = Color(1.0, 0.85, 0.3, 1)

@export_group("The cheese that melts over it")
## `melt_s` after `melt_delay_s` from the shake's start: up to this many thick drapes grow down the mass to their full length and stay for the rest of the fight. A drape stops short of the mouth and the eyes (`drape_margin_cm` clear of them), is at least `drape_min_length_cm` long and never covers either; the mass is small (44 cm across), so a few of the drapes are short.
@export var melt_delay_s: float = 0.4
@export var melt_s: float = 1.1
@export var drape_count: int = 9
@export var drape_width_cm: float = 9.0
@export var drape_length_cm: float = 34.0
@export var drape_min_length_cm: float = 6.0
@export var drape_margin_cm: float = 1.0
@export var drape_thickness_frac: float = 0.8
@export var drape_seed: int = 77
@export var cheese_color: Color = Color(1.0, 0.8, 0.18, 1)

@export_group("The teeth that grow back")
## From `grow_delay_s` into the shake they grow back over `grow_s`, each held in a lump of cheese (real cm: width, height, depth).
@export var grow_delay_s: float = 1.0
@export var grow_s: float = 0.5
@export var hold_cm: Vector3 = Vector3(3.6, 2.4, 3.0)


## The whole of part 3, from the camera's return to the end of the shake.
func dump_total_s() -> float:
	return return_s + shake_s


## How long a line lasts when its audio is `audio_s` long (0 = no audio file).
func line_length_s(audio_s: float) -> float:
	return maxf(audio_s, line_min_s) if audio_s > 0.0 else missing_subtitle_s
