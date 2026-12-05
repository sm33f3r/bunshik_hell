extends Resource
## The kimbab prep line of K2 (hazards/kimbab_line.gd): the stations in order, the one cook behind the counter, and
## every timing and size. Sizes are real centimetres (times the world scale) 🔍; every number 🟡.
## Data: data/kimbab/kimbab_line.tres.

const StationDefScript := preload("res://hazards/kimbab_station_def.gd")
const StripDefScript := preload("res://hazards/kimbab_strip_def.gd")
const StickDefScript := preload("res://hazards/stick_def.gd")
const WorkerFootDefScript := preload("res://hazards/worker_foot_def.gd")

@export_group("Line")
@export var stations: Array[StationDefScript] = []
## The ways in, for the soft-lock check: from this table by a hop onto the landing counter and on to the line's
## counter, and from this floor lane up the boxes.
@export var entry_table_id: String = ""
@export var landing_platform_id: String = ""
@export var floor_platform_id: String = ""

@export_group("Rice")
@export var tub_width_cm: float = 20.0
@export var tub_height_cm: float = 7.0
@export var patch_width_cm: float = 13.0
@export var stick: StickDefScript

@export_group("Fillings")
@export var strips: Array[StripDefScript] = []
@export var strip_gap_cm: float = 3.0
## Times the usual bounce boost off the springy strip.
@export var spring_multiplier: float = 1.0
@export var slip_linger_s: float = 0.25

@export_group("Mat (김발)")
@export var mat_width_cm: float = 24.0
@export var sheet_width_cm: float = 20.0
## Seconds: the hands take the mat's edge (the telegraph), roll it up, press it.
@export var mat_telegraph_s: float = 1.5
@export var mat_roll_s: float = 0.8
@export var mat_press_s: float = 1.2
## How high above the counter the roll is carried to the knife.
@export var carry_height_cm: float = 11.0
## Left/right alternations to wiggle out of a roll he was rolled into.
@export var wiggle_required: int = 12
## Still inside when the knife comes down: true = death; false = damage and spat onto the floor lane.
@export var sliced_kills: bool = true
@export var sliced_damage_half_hearts: int = 4
@export var spit_s: float = 1.2

@export_group("Roll and knife")
@export var roll_length_cm: float = 20.0
@export var roll_diameter_cm: float = 5.5
@export var board_width_cm: float = 42.0
@export var knife_blade_cm: float = 20.0
@export var knife_set_s: float = 0.8
@export var chops: int = 6
## One beat: the shadow warns for `knife_warn_s`, the blade strikes in `knife_strike_s`, stays and lifts for the rest.
@export var knife_beat_s: float = 1.1
@export var knife_warn_s: float = 0.75
@export var knife_strike_s: float = 0.12
@export var knife_raise_cm: float = 18.0
@export var knife_zone_cm: float = 3.0
@export var knife_damage_half_hearts: int = 4
## Cut slices stand as platforms this long after the last cut, then the cook's hand sweeps them off in `sweep_s`.
@export var slice_lifetime_s: float = 5.0
@export var sweep_s: float = 1.4
@export var slice_thickness_cm: float = 2.0
@export var slice_width_cm: float = 5.5

@export_group("Uncut roll")
## Each time the knife work begins: the chance the finished roll on the tray comes alive.
@export var uncut_chance: float = 0.4
@export var uncut_telegraph_s: float = 1.2
@export var uncut_scene: PackedScene
@export var train_scene: PackedScene

@export_group("Cook")
## Random + or - on each phase, and on each knife beat (seeded: the run's seed and the life).
@export var jitter_s: float = 0.25
@export var beat_jitter_s: float = 0.1
@export var start_delay_s: float = 2.0
## One stride of a clog, and how far a shift on the spot goes (+ or -).
@export var stride_cm: float = 55.0
@export var shift_cm: float = 3.0
@export var clog: WorkerFootDefScript
## A hand (solid, harmless): x by y, and how high over the counter it travels (its underside).
@export var hand_width_cm: float = 9.0
@export var hand_height_cm: float = 5.0
@export var hover_cm: float = 12.0
@export var hand_speed_cm_s: float = 90.0
## A standing adult, behind the counter, facing the camera.
@export var shoulder_height_cm: float = 138.0
@export var hip_height_cm: float = 88.0
@export var knee_height_cm: float = 48.0
@export var shoulder_breadth_cm: float = 44.0
@export var waist_breadth_cm: float = 33.0
@export var chest_depth_cm: float = 23.0
@export var head_height_cm: float = 23.0
@export var head_breadth_cm: float = 15.5
@export var upper_arm_cm: float = 32.0
@export var forearm_cm: float = 27.0
@export var counter_clear_cm: float = 3.0
@export var shirt_color: Color = Color(0.86, 0.87, 0.9)
@export var apron_color: Color = Color(0.2, 0.34, 0.5)
@export var trouser_color: Color = Color(0.2, 0.2, 0.24)
@export var hair_color: Color = Color(0.09, 0.07, 0.06)


## The stations' places along the counter as x ranges, in order, from the line's left end (real cm).
func station_spans_cm() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var x: float = 0.0
	for i: int in stations.size():
		if i > 0:
			x += stations[i].gap_before_cm
		out.append(Vector2(x, x + stations[i].width_cm))
		x += stations[i].width_cm
	return out


func length_cm() -> float:
	var spans: Array[Vector2] = station_spans_cm()
	return spans[-1].y if not spans.is_empty() else 0.0


func station_index(kind: String) -> int:
	for i: int in stations.size():
		if stations[i].kind == kind:
			return i
	return -1


## The longest the knife is busy in one cycle, and the shortest a whole cycle can be (walking not counted).
func knife_busy_max_s() -> float:
	return float(chops) * (knife_beat_s + beat_jitter_s)


func mat_busy_max_s() -> float:
	return mat_roll_s + jitter_s


func cycle_min_s() -> float:
	var total: float = 0.0
	for s: StationDefScript in stations:
		match s.kind:
			"mat":
				total += maxf(mat_telegraph_s - jitter_s, 0.0) + mat_roll_s + maxf(mat_press_s - jitter_s, 0.0)
			"knife":
				total += knife_set_s + float(chops) * (knife_beat_s - beat_jitter_s) + slice_lifetime_s + sweep_s
			_:
				total += maxf(s.work_s - jitter_s, 0.0)
	return total
