extends Resource
## The manager's catch and throw (task 3c-iii-b2a), as data: his fist catches the 떡 in the fall through the loft rat's hole, lifts him, holds him while he speaks, winds up and
## throws him far over the kitchen clutter; the picture then cuts to the boss arena, where he lands at a fixed point and gets his input back.
## Real sizes are 🔍 real centimetres times the world scale (17.45 game m per real m); every other number is 🟡 until a playtest.
## Data: data/arena/manager_throw.tres. The hand is hazards/manager_hand.gd; its jointed arm is hazards/manager_arm.gd.

const ClutterDefScript := preload("res://hazards/manager_throw_clutter_def.gd")
const PoseDefScript := preload("res://hazards/manager_pose_def.gd")

## The pose ids the arm needs, and the pose it blends from and into during each phase (a pose is the arm at the END of its phase; reach is the start of the catch).
const POSE_IDS: Array[String] = ["reach", "cup", "catch", "lift", "hold", "windup", "swing", "follow", "retreat"]
const PHASE_POSES: Dictionary = {
	"cup": ["reach", "cup"], "enter": ["cup", "catch"], "lift": ["catch", "lift"], "hold": ["lift", "hold"], "windup": ["hold", "windup"],
	"swing": ["windup", "swing"], "follow": ["swing", "follow"], "retreat": ["follow", "retreat"],
}

@export_group("The catch")
## The platform the hole is over and the floor below it (the catching area), and the loft whose right end the hole is behind.
@export var floor_platform_id: String = "k4_floor"
@export var loft_platform_id: String = "k4_loft"
## He is caught this far over the catching floor 🟡 (the fall is 30 m long).
@export var catch_height_m: float = 18.0
## The hand comes in from this far to the left of him and takes this long to reach him (seconds 🟡).
@export var enter_from_m: float = 30.0
## The contact (the "enter" phase): the fingers close and the hand dips with the impact; its length (seconds 🟡) is the dip's way down and its way back up.
@export var enter_s: float = 0.31

@export_group("The cup (the hand first, then the fall)")
## The hand begins its entry when he falls through the hole and reaches the palm's waiting point (the catch height) before him; it comes in from `enter_from_m` to his left in `cup_in_s`
## (seconds 🟡), palm up, and may follow his x at most `cup_track_speed_m_s` (metres per second 🟡; he walks at 5.5). Contact = his feet meet the palm.
@export var cup_in_s: float = 0.35
@export var cup_track_speed_m_s: float = 12.0
## At contact the hand dips `dip_m` (metres 🟡) in `dip_down_s`, then back up in `dip_up_s` (seconds 🟡); together they are `enter_s`.
@export var dip_m: float = 2.0
@export var dip_down_s: float = 0.06
@export var dip_up_s: float = 0.25

@export_group("The hand and arm (real sizes 🔍, centimetres)")
## A fat old man's arm, a chain of joints: shoulder (off the picture) -> upper arm -> elbow -> forearm -> wrist -> hand. Real sizes 🔍 times 17.45 game m per real m:
## upper arm about 30 cm long and 14 across, forearm about 27 long and 11 across, the hand about 19 long (the palm 10.4 plus the middle finger 8.6) and 10 wide.
@export var upper_arm_cm: float = 30.0
@export var upper_arm_width_cm: float = 14.0
@export var forearm_length_cm: float = 27.0
@export var forearm_width_cm: float = 11.0
## The palm: width (kept as `fist_width_cm`, the b2a check: about 10 cm 🔍), length and thickness.
@export var fist_width_cm: float = 10.0
@export var palm_length_cm: float = 10.4
@export var palm_thickness_cm: float = 3.2
## Four fingers (index, middle, ring, little): each is three bones with a joint between (a base knuckle, a middle and a tip joint), as long as listed here (joint to
## tip), split by `phalanx_fractions`, as thick as `finger_width_cm`. Each finger's curl is the pose's finger angles times its entry in `finger_curl_scale`.
@export var finger_length_cm: PackedFloat32Array = PackedFloat32Array([8.0, 8.6, 8.0, 6.6])
@export var finger_curl_scale: PackedFloat32Array = PackedFloat32Array([0.95, 1.0, 1.0, 1.08])
@export var phalanx_fractions: Vector3 = Vector3(0.46, 0.30, 0.24)
@export var finger_width_cm: float = 2.2
## The thumb: two bones (base, tip) with two joints, on the side facing the picture; it starts `thumb_base_deg` toward the palm side.
@export var thumb_length_cm: Vector2 = Vector2(3.6, 3.0)
@export var thumb_width_cm: float = 2.6
@export var thumb_base_deg: float = 25.0
## Where the 떡 is held, in the wrist's frame: along the palm and over it (cm 🟡), inside the curled fingers. The shoulder follows so this point keeps the b2a path.
@export var grip_cm: Vector2 = Vector2(8.0, 3.3)
## The sleeve over the upper arm: how much fatter than the arm and how much of its length 🟡.
@export var sleeve_width_scale: float = 1.25
@export var sleeve_fraction: float = 0.8
## The hand stands this far in front of the lane (metres 🟡) so it is seen over the loft's block.
@export var hand_front_m: float = 1.0
## A skin tone apart from the kitchen clutter (pots gray, crates and shelves brown) 🟡; the fingers are this much darker (0..1).
@export var skin_color: Color = Color(0.96, 0.72, 0.64, 1)
@export var finger_darken: float = 0.06
@export var sleeve_color: Color = Color(0.28, 0.30, 0.36, 1)

@export_group("Poses 🟡 (angles in manager_pose_def.gd)")
## The wrist tips him back and forth by this much (degrees) twice during the hold, and the arm goes on from the swing into the follow-through in this long (seconds).
@export var hold_wrist_tip_deg: float = 10.0
@export var follow_s: float = 0.15
## One pose for each of: reach, catch, lift, hold, windup, swing, follow, retreat.
@export var poses: Array[PoseDefScript] = []

@export_group("Lift, hold and throw (seconds and metres 🟡)")
@export var lift_m: float = 8.0
@export var lift_s: float = 0.9
## The hold (he looks at what he caught): at least this long, and until his line has finished playing, whichever is longer.
@export var hold_s: float = 1.5
@export var windup_s: float = 0.5
@export var windup_back_m: float = 6.0
@export var windup_up_m: float = 3.0
## The swing from the wind-up to the release.
@export var swing_s: float = 0.2
## The flight: a fixed arc, `throw_distance_m` across in `flight_s`, rising `throw_peak_m` over its straight line and ending `throw_end_dy_m` from the release height.
@export var flight_s: float = 2.0
@export var throw_distance_m: float = 130.0
@export var throw_peak_m: float = 12.0
@export var throw_end_dy_m: float = -10.0
## While he flies he is this far in front of the lane (metres 🟡), so he passes in front of the catching area's end wall, not through it.
@export var flight_front_m: float = 4.0
## After the release the hand pulls back out of the picture in this long.
@export var retreat_s: float = 0.4
## The camera follows him this fast during the flight (it is 6 at rest).
@export var camera_follow_speed: float = 14.0

@export_group("The manager's line (voice and subtitle)")
## The voice file (a missing file plays nothing) and when it starts after the catch moment, the fingers closing (seconds 🟡); the catch moment is `enter_s` times the
## catch pose's `finger_start`. It plays on the Dialogue bus (the project's voice bus), through the AudioManager's voice player.
@export_file("*.ogg") var line_audio_path: String = "res://audio/voice/manager_ya_ige_mwonya.ogg"
@export var line_delay_s: float = 1.0
## The subtitle, exactly as written (the approved line): shown from the voice's start until the audio ends, for at least `subtitle_min_s` seconds 🟡.
@export var line_text: String = "야!! 이게 뭐냐?!"
@export var subtitle_min_s: float = 1.5
## The subtitle label: font size (pixels at 1920 x 1080) and its distance above the bottom edge 🟡.
@export var subtitle_font_size: int = 52
@export var subtitle_bottom_px: float = 120.0

@export_group("The boss arena")
## The section's floor, the platform he lands on (the counter, 3c-iii-b2b-1) and where on it (metres from its left end), and how high above it he is when the picture cuts to it
## (he falls the last stretch). He lands at least `landing_pan_clearance_m` from the pan's near wall 🟡 (a safe distance).
@export var arena_floor_id: String = "boss_floor"
@export var landing_platform_id: String = "arena_counter"
@export var landing_along_m: float = 2.5
@export var landing_drop_m: float = 4.0
@export var landing_pan_id: String = "arena_pan_wall_l"
@export var landing_pan_clearance_m: float = 8.0

@export_group("Kitchen clutter on the way")
@export var clutter: Array[ClutterDefScript] = []
## The clutter stands this far behind the back edge of the character lane (metres 🟡).
@export var clutter_gap_m: float = 1.0


## The flight's path as a function of u (0..1): the offset from the release point.
func arc(u: float) -> Vector2:
	var t: float = clampf(u, 0.0, 1.0)
	return Vector2(throw_distance_m * t, 4.0 * throw_peak_m * t * (1.0 - t) + throw_end_dy_m * t)


## The pose with this id (null = none in the data).
func pose(pose_id: String) -> PoseDefScript:
	for entry: PoseDefScript in poses:
		if entry != null and entry.id == pose_id:
			return entry
	return null


## The catch moment, seconds into the "enter" phase.
## It is now the contact itself (his feet meet the palm): 0 s into the "enter" phase.
func catch_moment_s() -> float:
	return 0.0


## The whole catch and throw, seconds from the catch to the cut, with the shortest hold (a longer line stretches it).
func total_s() -> float:
	return enter_s + lift_s + hold_s + windup_s + swing_s + flight_s
