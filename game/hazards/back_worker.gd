extends Node3D
## A kitchen worker of K1 sitting behind a break table and facing the camera: head, torso and arms above the table,
## legs under it down to his two feet on the floor lane. He is only a PICTURE (no collision, no damage): the hazards
## are his tool (a worker's chopsticks or toothpick) and his feet (WorkerFeet), each a node of its own with the same
## `worker_id`, and his cup or bowl. This node draws what joins them: his arm to the tool wherever it is (at rest he
## holds it by the table's back edge), his shins to his feet wherever they are.
## One spawn entry per worker, on his table; the node's origin is on the table's top at his x. Numbers:
## data/workers/back_worker.tres (BackWorkerDef).

const BackWorkerDefScript := preload("res://hazards/back_worker_def.gd")
const GrayShapesScript := preload("res://hazards/gray_shapes.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const HandScript := preload("res://prologue/prologue_hand.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

const SKIN: Color = HandScript.SKIN
## How much of his arm's full length he uses before he leans after the hand.
const REACH_USE: float = 0.97
## How fast the hand moves to where it should be when the tool is out of sight (per second).
const HAND_SPEED: float = 12.0
## No part of an arm over the table goes lower than this above its top.
const ELBOW_ABOVE_TABLE_M: float = 0.6

@export var def: BackWorkerDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0
@export var worker_id: String = ""
@export var shirt_color: Color = Color(0.55, 0.3, 0.26)

var tool: Node3D = null
var feet: Node3D = null
var container: Node3D = null
## Where his working hand is now (world space), and which side it is on (+1 right).
var hand: Vector3
var tool_side: float = 1.0
## Per leg (0 left, 1 right): where the shin starts and ends (world space).
var knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

var _floor_y: float = 0.0
## The table's back edge and the middle of his body (z).
var _table_back_z: float = -8.0
var _body_z: float = -11.0
var _upper: Node3D
var _lean: Vector3 = Vector3.ZERO
var _arms: Array[Array] = [] # per arm: [upper segment, forearm segment, elbow ball, hand ball]
var _shins: Array[MeshInstance3D] = []
var _thighs: Array[MeshInstance3D] = []
var _held: Node3D
var _bound: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("back_workers")


func _scale_m() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * _scale_m()


## Nothing of him acts: switching him off does nothing (his tool and feet have their own switch).
func set_enabled(_on: bool) -> void:
	pass


## Called by the section builder once the whole section is out: finds his tool, feet and container, and the floor and
## the table's back edge.
func bind_section(builder: Node, section_id: String, _life: int) -> void:
	var table_id: String = ""
	if has_meta("entry"):
		table_id = String((get_meta("entry") as Resource).get("platform_id"))
	var table: Object = builder.call("platform", table_id)
	var depth: float = float(builder.get("depth_m"))
	_table_back_z = -depth * 0.5
	if table != null:
		var table_def: Resource = table.get("def")
		_table_back_z = depth * 0.5 - maxf(_cm(float(table_def.get("depth_cm"))), depth)
	_floor_y = float(builder.call("floor_top_at", global_position.x))
	for node: Node3D in builder.call("enemies_of", section_id):
		if node == self or String(node.get("worker_id") if "worker_id" in node else "") != worker_id:
			continue
		if node is WorkerFeetScript:
			feet = node
		elif node.has_method("grip_point") or node.has_method("wrist_point"):
			tool = node
	for node: Node in builder.call("section_sources", section_id):
		if node.is_in_group("hot_containers") and String(node.get_meta("worker_id", "")) == worker_id:
			container = node as Node3D
	# The tool hand is the one away from his bowl.
	tool_side = 1.0
	if container != null and container.global_position.x > global_position.x:
		tool_side = -1.0
	_build()
	_bound = true
	hand = _rest_hand(tool_side)
	pose(1.0)


func shoulder_height() -> float:
	return _floor_y + _cm(def.seat_height_cm + def.shoulder_above_seat_cm)


func head_top() -> float:
	return _floor_y + _cm(def.seat_height_cm + def.sitting_height_cm)


## The z of the middle of his body (behind the table).
func body_z() -> float:
	return _body_z


func table_back_z() -> float:
	return _table_back_z


func held_tool() -> String:
	if tool == null:
		return ""
	return "toothpick" if tool.has_method("wrist_point") else "chopsticks"


func _physics_process(delta: float) -> void:
	if _bound:
		pose(delta)


# --- Building him -----------------------------------------------------------------------------------------

func _build() -> void:
	if get_node_or_null("Upper") != null:
		return
	var x: float = global_position.x
	var seat: float = _floor_y + _cm(def.seat_height_cm)
	_body_z = _table_back_z - _cm(def.table_clear_cm) - _cm(def.chest_depth_cm) * 0.5
	var root: Node3D = Node3D.new()
	root.name = "World"
	root.top_level = true # everything under it is placed in world coordinates
	add_child(root)
	_build_chair(root, x, seat)
	_upper = Node3D.new()
	_upper.name = "Upper"
	add_child(_upper)
	_upper.top_level = true
	_upper.global_position = Vector3(x, seat, _body_z)
	var sh: float = _cm(def.shoulder_above_seat_cm)
	var half_s: float = _cm(def.shoulder_breadth_cm) * 0.5
	var half_w: float = _cm(def.waist_breadth_cm) * 0.5
	GrayShapesScript.add_prism(_upper, "Torso", PackedVector2Array([
		Vector2(-half_w, 0.0), Vector2(half_w, 0.0), Vector2(half_w * 1.05, sh * 0.45), Vector2(half_s, sh * 0.8),
		Vector2(half_s * 0.92, sh * 0.93), Vector2(half_s * 0.55, sh), Vector2(half_s * 0.24, sh + _cm(3.5)),
		Vector2(-half_s * 0.24, sh + _cm(3.5)), Vector2(-half_s * 0.55, sh), Vector2(-half_s * 0.92, sh * 0.93),
		Vector2(-half_s, sh * 0.8), Vector2(-half_w * 1.05, sh * 0.45)]), _cm(def.chest_depth_cm), shirt_color)
	# An apron: the staff of the shop.
	var front: float = _cm(def.chest_depth_cm) * 0.5 + 0.03
	PrologueSetScript.add_mesh(_upper, "Apron", PrologueSetScript.box_mesh(Vector3(half_w * 1.4, sh * 0.62, 0.06)),
		Color(0.9, 0.88, 0.82), Vector3(0.0, sh * 0.31, front))
	for s: float in [-1.0, 1.0]:
		var strap: MeshInstance3D = GrayShapesScript.add_segment(_upper, "Strap", 0.12, Color(0.9, 0.88, 0.82))
		GrayShapesScript.set_segment(strap, Vector3(s * half_w * 0.65, sh * 0.62, front), Vector3(s * half_s * 0.42, sh, front * 0.6))
	var head_h: float = _cm(def.head_height_cm)
	var head_w: float = _cm(def.head_breadth_cm)
	var head_y: float = _cm(def.sitting_height_cm) - head_h * 0.5
	var neck: MeshInstance3D = GrayShapesScript.add_segment(_upper, "Neck", _cm(6.0), SKIN.darkened(0.08))
	GrayShapesScript.set_segment(neck, Vector3(0.0, sh - 0.3, 0.0), Vector3(0.0, head_y - head_h * 0.3, 0.0))
	GrayShapesScript.add_ball(_upper, "Head", Vector3(head_w, head_h, head_w * 1.1), SKIN, Vector3(0.0, head_y, 0.2))
	GrayShapesScript.add_ball(_upper, "Hair", Vector3(head_w * 1.1, head_h * 0.62, head_w * 1.2), def.hair_color,
		Vector3(0.0, head_y + head_h * 0.27, -0.05))
	var face_z: float = 0.2 + head_w * 0.55
	for s: float in [-1.0, 1.0]:
		GrayShapesScript.add_ball(_upper, "Eye", Vector3(0.36, 0.22, 0.16), def.hair_color, Vector3(s * head_w * 0.2, head_y, face_z - 0.06))
	GrayShapesScript.add_ball(_upper, "Nose", Vector3(0.34, 0.5, 0.4), SKIN.darkened(0.08), Vector3(0.0, head_y - head_h * 0.13, face_z))
	GrayShapesScript.add_ball(_upper, "Mouth", Vector3(0.85, 0.2, 0.14), Color(0.55, 0.24, 0.22), Vector3(0.0, head_y - head_h * 0.28, face_z - 0.15))
	for i: int in 2:
		_arms.append([
			GrayShapesScript.add_segment(root, "UpperArm%d" % i, _cm(4.5), shirt_color.darkened(0.1)),
			GrayShapesScript.add_segment(root, "Forearm%d" % i, _cm(3.2), SKIN),
			GrayShapesScript.add_ball(root, "Elbow%d" % i, Vector3.ONE * _cm(7.5), shirt_color.darkened(0.1), Vector3.ZERO),
			GrayShapesScript.add_ball(root, "Hand%d" % i, Vector3(_cm(8.5), _cm(7.0), _cm(8.0)), SKIN, Vector3.ZERO),
		])
		_thighs.append(GrayShapesScript.add_segment(root, "Thigh%d" % i, _cm(7.0), def.trouser_color))
		_shins.append(GrayShapesScript.add_segment(root, "Shin%d" % i, _cm(4.8), def.trouser_color.darkened(0.1)))
	_build_held(root)


func _build_chair(root: Node3D, x: float, seat: float) -> void:
	var w: float = _cm(42.0)
	var d: float = _cm(26.0)
	var thick: float = _cm(4.0)
	var leg: float = _cm(3.5)
	var z: float = _body_z - _cm(3.0)
	PrologueSetScript.add_mesh(root, "Seat", PrologueSetScript.box_mesh(Vector3(w, thick, d)), def.chair_color,
		Vector3(x, seat - _cm(7.0), z))
	var under: float = seat - _cm(7.0) - thick * 0.5 - _floor_y
	for i: int in 4:
		PrologueSetScript.add_mesh(root, "ChairLeg%d" % i, PrologueSetScript.box_mesh(Vector3(leg, under, leg)),
			def.chair_color.darkened(0.2), Vector3(x + (w - leg) * (0.5 if i < 2 else -0.5), _floor_y + under * 0.5,
			z + (d - leg) * (0.5 if i % 2 == 0 else -0.5)))
	PrologueSetScript.add_mesh(root, "Backrest", PrologueSetScript.box_mesh(Vector3(w, _cm(38.0), leg)), def.chair_color,
		Vector3(x, seat + _cm(14.0), z - d * 0.5))


## The tool as he holds it while it is not out on the table: his own pair of chopsticks, or the pick.
func _build_held(root: Node3D) -> void:
	_held = Node3D.new()
	_held.name = "Held"
	root.add_child(_held)
	if tool == null:
		return
	var tdef: Resource = tool.get("def")
	if held_tool() == "toothpick":
		var length: float = _cm(float(tdef.get("pick_length_cm")))
		var pick: MeshInstance3D = GrayShapesScript.add_segment(_held, "Pick", _cm(float(tdef.get("pick_thickness_cm"))) * 0.5,
			Color(0.78, 0.6, 0.35))
		GrayShapesScript.set_segment(pick, Vector3(0.0, 0.25, -0.2), Vector3(0.0, -0.3, length - 0.2))
		return
	var stick: float = float(tool.call("stick_length_m"))
	for s: float in [-1.0, 1.0]:
		var mesh: MeshInstance3D = GrayShapesScript.add_segment(_held, "Stick", float(tdef.get("stick_thickness_m")) * 0.45,
			tdef.get("stick_color"))
		GrayShapesScript.set_segment(mesh, Vector3(s * 0.1, 0.35, -stick * 0.22), Vector3(s * 0.35, -0.35, stick * 0.7))


# --- Posing him -------------------------------------------------------------------------------------------

func _rest_hand(side: float) -> Vector3:
	return Vector3(global_position.x + side * _cm(14.0), global_position.y + 0.7, _table_back_z + 1.4)


## Where the working hand has to be: [the point, is it holding a tool that is out].
func _hand_goal() -> Array:
	if tool != null and is_instance_valid(tool):
		if held_tool() == "toothpick":
			if bool(tool.call("pick_visible")):
				return [tool.call("wrist_point"), true]
		else:
			if bool(tool.call("tool_shown")):
				return [tool.call("grip_point"), true]
			if int(tool.get("phase")) == 1: # the telegraph: the hand goes out over the shadow
				return [Vector3(float(tool.get("strike_x")), global_position.y + 4.6, -1.2), false]
	return [_rest_hand(tool_side), false]


## One tick of the picture.
func pose(delta: float) -> void:
	var goal: Array = _hand_goal()
	var out: bool = goal[1]
	hand = goal[0] if out else hand.lerp(goal[0], 1.0 - exp(-HAND_SPEED * delta))
	var pick: bool = held_tool() == "toothpick"
	# The wrist sits behind and above what the fist holds; the pick's own hand already has its wrist there.
	var wrist: Vector3 = hand if (pick and out) else hand + Vector3(tool_side * 0.35, 0.45, -0.8)
	var base: Vector3 = Vector3(global_position.x, _floor_y + _cm(def.seat_height_cm), _body_z)
	var reach: float = (_cm(def.upper_arm_cm) + _cm(def.forearm_cm)) * REACH_USE
	var shoulder: Vector3 = base + _shoulder_offset(tool_side)
	var far: float = shoulder.distance_to(wrist)
	var want: Vector3 = (wrist - shoulder) * (1.0 - reach / far) if far > reach else Vector3.ZERO
	_lean = want if out else _lean.lerp(want, 1.0 - exp(-HAND_SPEED * delta))
	_upper.global_position = base + _lean
	_upper.rotation = Vector3(0.0, 0.0, -_lean.x * 0.04)
	_pose_arm(0 if tool_side < 0.0 else 1, tool_side, wrist)
	var idle: Vector3 = _rest_hand(-tool_side) + Vector3(0.0, -0.1, 0.4)
	_pose_arm(0 if tool_side > 0.0 else 1, -tool_side, idle)
	var fist: MeshInstance3D = _arms[0 if tool_side < 0.0 else 1][3]
	fist.visible = not (pick and out)
	fist.position = wrist if (pick and out) else hand
	_held.visible = not out and tool != null
	_held.position = hand
	_pose_legs(base)


func _shoulder_offset(side: float) -> Vector3:
	return Vector3(side * _cm(def.shoulder_breadth_cm) * 0.43, _cm(def.shoulder_above_seat_cm) - _cm(5.0), 0.0)


func _pose_arm(index: int, side: float, wrist: Vector3) -> void:
	var shoulder: Vector3 = _upper.global_position + _shoulder_offset(side)
	var a: float = _cm(def.upper_arm_cm)
	var b: float = _cm(def.forearm_cm)
	var to: Vector3 = wrist - shoulder
	var d: float = clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir: Vector3 = to.normalized()
	var along: float = (a * a - b * b + d * d) / (2.0 * d)
	var off: float = sqrt(maxf(a * a - along * along, 0.0))
	var bend: Vector3 = Vector3(side * 0.4, -0.8, -0.45)
	bend = (bend - dir * bend.dot(dir)).normalized()
	var elbow: Vector3 = shoulder + dir * along + bend * off
	elbow.y = maxf(elbow.y, global_position.y + ELBOW_ABOVE_TABLE_M)
	var arm: Array = _arms[index]
	GrayShapesScript.set_segment(arm[0], shoulder, elbow)
	GrayShapesScript.set_segment(arm[1], elbow, wrist)
	(arm[2] as MeshInstance3D).position = elbow
	(arm[3] as MeshInstance3D).position = wrist


## The point on top of his foot where the shin comes down into it (world space).
func ankle_point(index: int) -> Vector3:
	if feet == null or not is_instance_valid(feet):
		var side: float = -1.0 if index == 0 else 1.0
		return Vector3(global_position.x + side * _cm(8.5), _floor_y + _cm(8.0), 0.0)
	var foot: WorkerFeetScript.Foot = (feet as WorkerFeetScript).feet[index]
	var w: float = float(feet.call("width_m"))
	var h: float = float(feet.call("height_m"))
	var look: Node3D = foot.look
	return look.global_transform * Vector3(-0.2 * w, 0.4 * h, 0.0)


func _pose_legs(base: Vector3) -> void:
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var ankle: Vector3 = ankle_point(i)
		var hip: Vector3 = base + Vector3(side * _cm(def.hip_breadth_cm) * 0.25, _cm(7.0), 0.0)
		var knee: Vector3 = Vector3(ankle.x, _floor_y + _cm(def.knee_height_cm - 7.0), _body_z + _cm(def.thigh_cm))
		knees[i] = knee
		ankles[i] = ankle
		GrayShapesScript.set_segment(_thighs[i], hip, knee)
		GrayShapesScript.set_segment(_shins[i], knee, ankle)
