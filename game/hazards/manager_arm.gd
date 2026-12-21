extends Node3D
## The manager's jointed arm (task 3c-iii-b2a-fix), a gray-box chain of pivot nodes: shoulder (off the picture) -> upper arm -> elbow -> forearm -> wrist -> palm, four fingers
## of three bones each and a thumb of two. Rounded parts (capsules and an ellipsoid palm), a fat old man's. Sizes are the data's real centimetres 🔍 times the world scale.
## Every angle comes from poses in the data (ManagerPoseDef); `apply` blends two of them. Angles are degrees seen from the front, counter-clockwise positive, 0 = pointing right.
## The node's own position is the shoulder pivot: ManagerHand moves it so that `grip_offset()` (where the 떡 is held, from the shoulder) lands on the throw's path.
## No colliders: a picture only.

const DefScript := preload("res://hazards/manager_throw_def.gd")
const PoseScript := preload("res://hazards/manager_pose_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

const FINGER_COUNT: int = 4

var def: DefScript = null
var m_per_cm: float = 0.1745

var shoulder: Node3D = null
var elbow: Node3D = null
var wrist: Node3D = null
var palm: MeshInstance3D = null
## Each finger's three joints (base knuckle, middle, tip), index finger first.
var fingers: Array[Array] = []
## The thumb's two joints (base, tip).
var thumb: Array[Node3D] = []

## The current angles (what the last `apply` set).
var shoulder_deg: float = 0.0
var elbow_deg: float = 0.0
var wrist_deg: float = 0.0
var finger_deg: Vector3 = Vector3.ZERO
var thumb_deg: Vector2 = Vector2.ZERO

var _upper: float = 0.0
var _fore: float = 0.0
var _grip: Vector2 = Vector2.ZERO


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Builds the chain from the data (the children are made anew).
func build(new_def: DefScript, scale_m_per_cm: float) -> void:
	def = new_def
	m_per_cm = scale_m_per_cm
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	fingers.clear()
	thumb.clear()
	_upper = _cm(def.upper_arm_cm)
	_fore = _cm(def.forearm_length_cm)
	_grip = Vector2(_cm(def.grip_cm.x), _cm(def.grip_cm.y))
	var skin: Color = def.skin_color
	var finger_skin: Color = skin.darkened(def.finger_darken)
	shoulder = _pivot(self, "Shoulder", Vector3.ZERO)
	_bone(shoulder, "UpperArm", def.upper_arm_cm, def.upper_arm_width_cm, skin)
	var sleeve_cm: float = def.upper_arm_cm * def.sleeve_fraction
	var sleeve: MeshInstance3D = _bone(shoulder, "Sleeve", sleeve_cm, def.upper_arm_width_cm * def.sleeve_width_scale, def.sleeve_color, false)
	sleeve.position.x = _cm(sleeve_cm) * 0.5
	elbow = _pivot(shoulder, "Elbow", Vector3(_upper, 0.0, 0.0))
	_bone(elbow, "Forearm", def.forearm_length_cm, def.forearm_width_cm, skin.darkened(0.03))
	wrist = _pivot(elbow, "Wrist", Vector3(_fore, 0.0, 0.0))
	var palm_len: float = _cm(def.palm_length_cm)
	var palm_w: float = _cm(def.fist_width_cm)
	var palm_t: float = _cm(def.palm_thickness_cm)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	palm = SetScript.add_mesh(wrist, "Palm", ball, skin, Vector3(palm_len * 0.5, 0.0, 0.0))
	palm.scale = Vector3(palm_len * 0.5, palm_t * 0.5, palm_w * 0.5) # an ellipsoid: length, thickness, width
	var gap: float = (palm_w - _cm(def.finger_width_cm)) / float(FINGER_COUNT - 1)
	for i: int in FINGER_COUNT:
		var z: float = (float(i) - float(FINGER_COUNT - 1) * 0.5) * gap
		var total: float = def.finger_length_cm[i]
		var joint: Node3D = _pivot(wrist, "Finger%d_Base" % i, Vector3(palm_len, 0.0, z))
		var joints: Array[Node3D] = [joint]
		var fractions: Array[float] = [def.phalanx_fractions.x, def.phalanx_fractions.y, def.phalanx_fractions.z]
		for k: int in 3:
			var bone_cm: float = total * fractions[k]
			_bone(joint, "Finger%d_Bone%d" % [i, k], bone_cm, def.finger_width_cm, finger_skin)
			if k < 2:
				joint = _pivot(joint, "Finger%d_%s" % [i, "Middle" if k == 0 else "Tip"], Vector3(_cm(bone_cm), 0.0, 0.0))
				joints.append(joint)
		fingers.append(joints)
	var thumb_base: Node3D = _pivot(wrist, "Thumb_Base", Vector3(palm_len * 0.28, 0.0, palm_w * 0.5))
	thumb_base.rotation_degrees.z = def.thumb_base_deg
	_bone(thumb_base, "Thumb_Bone0", def.thumb_length_cm.x, def.thumb_width_cm, finger_skin)
	var thumb_tip: Node3D = _pivot(thumb_base, "Thumb_Tip", Vector3(_cm(def.thumb_length_cm.x), 0.0, 0.0))
	_bone(thumb_tip, "Thumb_Bone1", def.thumb_length_cm.y, def.thumb_width_cm, finger_skin)
	thumb = [thumb_base, thumb_tip]
	var first: PoseScript = def.pose("reach")
	if first != null:
		apply(first, first, 1.0)


func _pivot(parent: Node3D, pivot_name: String, at: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = pivot_name
	node.position = at
	parent.add_child(node)
	return node


## A rounded bone: a capsule `length_cm` long (cap to cap) and `width_cm` across, along +x from its pivot, and a ball of its thickness on the far joint to fill the bend.
## (Never thicker than long.)
func _bone(pivot: Node3D, bone_name: String, length_cm: float, width_cm: float, color: Color, with_ball: bool = true) -> MeshInstance3D:
	var length: float = _cm(length_cm)
	var radius: float = minf(_cm(width_cm) * 0.5, length * 0.5)
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = length
	var mesh: MeshInstance3D = SetScript.add_mesh(pivot, bone_name, capsule, color, Vector3(length * 0.5, 0.0, 0.0))
	mesh.rotation_degrees.z = -90.0 # a capsule stands along y: lay it along x
	if with_ball:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = radius
		ball.height = radius * 2.0
		SetScript.add_mesh(pivot, bone_name + "_Joint", ball, color, Vector3(length, 0.0, 0.0))
	return mesh


# --- Poses ------------------------------------------------------------------------------------------------

static func smooth(u: float) -> float:
	var t: float = clampf(u, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The arm blended from pose `from` into pose `to`, `u` (0..1) of the way; the fingers start when the pose's `finger_start` of the way is done. `wrist_extra_deg` is added to
## the wrist (the sniff's tip).
func apply(from: PoseScript, to: PoseScript, u: float, wrist_extra_deg: float = 0.0) -> void:
	if from == null or to == null or shoulder == null:
		return
	var s: float = smooth(u)
	var start: float = clampf(to.finger_start, 0.0, 0.95)
	var f: float = smooth((u - start) / (1.0 - start))
	shoulder_deg = lerpf(from.shoulder_deg, to.shoulder_deg, s)
	elbow_deg = lerpf(from.elbow_deg, to.elbow_deg, s)
	wrist_deg = lerpf(from.wrist_deg, to.wrist_deg, s) + wrist_extra_deg
	finger_deg = from.finger_deg.lerp(to.finger_deg, f)
	thumb_deg = from.thumb_deg.lerp(to.thumb_deg, f)
	_pose_nodes()


func _pose_nodes() -> void:
	shoulder.rotation_degrees.z = shoulder_deg
	elbow.rotation_degrees.z = elbow_deg
	wrist.rotation_degrees.z = wrist_deg
	for i: int in fingers.size():
		var curl_scale: float = def.finger_curl_scale[i] if i < def.finger_curl_scale.size() else 1.0
		var joints: Array = fingers[i]
		(joints[0] as Node3D).rotation_degrees.z = finger_deg.x * curl_scale
		(joints[1] as Node3D).rotation_degrees.z = finger_deg.y * curl_scale
		(joints[2] as Node3D).rotation_degrees.z = finger_deg.z * curl_scale
	if thumb.size() == 2:
		thumb[0].rotation_degrees.z = def.thumb_base_deg + thumb_deg.x
		thumb[1].rotation_degrees.z = thumb_deg.y


## Where the 떡 is held, from the shoulder pivot, with the angles as they are now (metres, front view).
func grip_offset() -> Vector2:
	var a: float = deg_to_rad(shoulder_deg)
	var b: float = a + deg_to_rad(elbow_deg)
	var c: float = b + deg_to_rad(wrist_deg)
	return Vector2.from_angle(a) * _upper + Vector2.from_angle(b) * _fore + _grip.rotated(c)


## How far the middle finger's base knuckle is curled now (degrees): about 0 = open, the pose's closed value = a fist.
func curl_deg() -> float:
	if fingers.size() < 2:
		return 0.0
	return (fingers[1][0] as Node3D).rotation_degrees.z
