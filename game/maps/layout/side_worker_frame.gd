extends RefCounted
## Where the parts of a side worker are (game metres), worked out from his def, the world scale and the place:
## the right end of the table on his left, the table top and the floor. A pure function: the builder, the layout
## checks, the soft-lock check and the tests all use these numbers. All rects: position = (left, bottom).

const SideWorkerDefScript := preload("res://maps/layout/side_worker_def.gd")

## The palm's poses: x = its middle, y = its top.
var rest: Vector2
var raised: Vector2
var mouth_pose: Vector2
var palm_length: float = 0.0
var palm_thickness: float = 0.0
var table_y: float = 0.0
var floor_y: float = 0.0
## The shoulder joint, the mouth, and where he is spat to (feet).
var shoulder_joint: Vector2
var mouth: Vector2
var spit: Vector2
var shoulder_top: float = 0.0
var seat_top: float = 0.0
## The solid parts of the body (they never move).
var torso: Rect2
var thigh: Rect2
var shin: Rect2
var chair: Rect2
## Arm lengths and thickness.
var upper_arm: float = 0.0
var forearm: float = 0.0
var forearm_thickness: float = 0.0


func setup(def: SideWorkerDefScript, m: float, table_right: float, p_table_y: float, p_floor_y: float) -> void:
	table_y = p_table_y
	floor_y = p_floor_y
	palm_length = def.hand_length_cm * m
	palm_thickness = def.hand_thickness_cm * m
	upper_arm = def.upper_arm_cm * m
	forearm = def.forearm_cm * m
	forearm_thickness = def.forearm_thickness_cm * m
	seat_top = p_floor_y + def.seat_height_cm * m
	shoulder_top = seat_top + def.shoulder_above_seat_cm * m
	var sx: float = table_right + def.shoulder_x_cm * m
	shoulder_joint = Vector2(sx, shoulder_top - def.shoulder_joint_drop_cm * m)
	var torso_left: float = sx - def.torso_front_cm * m
	torso = Rect2(torso_left, seat_top, (def.torso_front_cm + def.torso_back_cm) * m, shoulder_top - seat_top)
	var knee: float = table_right + def.knee_x_cm * m
	thigh = Rect2(knee, seat_top, torso_left - knee, def.thigh_thickness_cm * m)
	shin = Rect2(knee, p_floor_y, def.shin_width_cm * m, seat_top - p_floor_y)
	chair = Rect2(sx - def.chair_front_cm * m, p_floor_y, (def.chair_front_cm + def.chair_back_cm) * m, seat_top - p_floor_y)
	var raised_x: float = torso_left - def.palm_clear_cm * m - palm_length * 0.5
	rest = Vector2(table_right + def.hand_gap_cm * m + palm_length * 0.5, p_table_y)
	raised = Vector2(raised_x, p_table_y + def.raise_above_table_cm * m)
	mouth = Vector2(sx - def.head_depth_cm * m * 0.75, seat_top + def.mouth_above_seat_cm * m)
	mouth_pose = Vector2(raised_x, mouth.y - def.palm_under_mouth_cm * m)
	spit = Vector2(table_right + def.spit_x_cm * m, p_floor_y)


## The x range of the floor lane that his chair and legs close.
func floor_block() -> Vector2:
	return Vector2(minf(shin.position.x, chair.position.x), maxf(shin.end.x, chair.end.x))


## The wrist joint for a palm at `pose` (the forearm joins under the right end of the palm).
func wrist(pose: Vector2) -> Vector2:
	return Vector2(pose.x + palm_length * 0.5, pose.y - forearm_thickness * 0.55)


## The elbow between the shoulder joint and a wrist (two bones; it bends downwards).
func elbow(at_wrist: Vector2) -> Vector2:
	var to: Vector2 = at_wrist - shoulder_joint
	var d: float = clampf(to.length(), absf(upper_arm - forearm) + 0.001, upper_arm + forearm - 0.001)
	var dir: Vector2 = to.normalized()
	var along: float = (upper_arm * upper_arm - forearm * forearm + d * d) / (2.0 * d)
	var off: float = sqrt(maxf(upper_arm * upper_arm - along * along, 0.0))
	var side: Vector2 = Vector2(-dir.y, dir.x)
	if side.y > 0.0:
		side = -side
	return shoulder_joint + dir * along + side * off
