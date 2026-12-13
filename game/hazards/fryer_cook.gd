extends Node3D
## The K4 fryer cook: a standing adult behind the vats, facing the camera, at human scale, all of him there. His torso, head and
## arms are a picture behind the lane; his legs come down to his two clogs on the floor behind the fryer's cabinet (a worker_feet
## pair whose def has `stomps` off: always there, they never lift; never in the lane). His hands rest on the fryer's back rim
## behind the lane and sway a little: nothing of him above the floor is a collider, nothing hurts.
##
## Hooks for the tools: the LEFT hand (0) does the basket's drain shake (task 3c-ii-e1: the fryer sets its target); the RIGHT hand (1)
## holds the skimmer and the tongs (task 3c-ii-e2: hazards/fryer_right_hand.gd sets its target). hand_anchor(i) is a node
## at each hand to hang a tool on, set_hand_target(i, at) moves a hand (the arm follows), clear_hand_target(i) puts it back
## at rest. The node stays at the world origin.

const CookDefScript := preload("res://hazards/fryer_cook_def.gd")
const FeetScript := preload("res://hazards/worker_feet.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const HandScript := preload("res://prologue/prologue_hand.gd")

const SKIN: Color = HandScript.SKIN

var def: CookDefScript
var m_per_cm: float = 0.1745
var floor_y: float = 0.0
## Where his hands rest (the fryer's back rim), and the z of his body's middle.
var rim_y: float = 0.0
var body_z: float = -9.5
var hand_z: float = -5.0
## The middle of his body (world x) and his clogs.
var torso_x: float = 0.0
var feet: FeetScript
## false: he holds still (set_enabled). His clogs never stomp either way.
var enabled: bool = true
## Seconds of idle sway (his own clock).
var clock: float = 0.0

var _upper: Node3D
var _arms: Array[Array] = []
var _legs: Array[Array] = []
var _hands: Array[Node3D] = []
var _rest: Array[Vector3] = []
var _targets: Array[Vector3] = []
var _has_target: Array[bool] = [false, false]


## `center_x`: the middle of his body; `back_z`: the fryer's back face; `feet` stand on the floor already.
func setup(p_def: CookDefScript, p_m_per_cm: float, p_floor_y: float, p_rim_y: float, center_x: float, back_z: float, p_feet: FeetScript) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	floor_y = p_floor_y
	rim_y = p_rim_y
	torso_x = center_x
	feet = p_feet
	body_z = back_z - _cm(def.behind_cm) - _cm(def.chest_depth_cm) * 0.5
	hand_z = back_z + _cm(4.0)
	name = "Cook"
	_build()
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_rest.append(Vector3(torso_x + side * _cm(def.hands_apart_cm) * 0.5, rim_y, hand_z))
		_targets.append(_rest[i])
	pose()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func set_enabled(on: bool) -> void:
	enabled = on


# --- Hooks for the tools (task 3c-ii-e) -------------------------------------------------------------------

## The node at hand `index` (0 left, 1 right): a tool hangs on it.
func hand_anchor(index: int) -> Node3D:
	return _hands[index]


## Where hand `index` rests now (world): its underside middle.
func hand_at(index: int) -> Vector3:
	return _hands[index].position


## Moves hand `index` there (world); the arm follows. clear_hand_target puts it back at rest.
func set_hand_target(index: int, at: Vector3) -> void:
	_targets[index] = at
	_has_target[index] = true
	pose()


func clear_hand_target(index: int) -> void:
	_has_target[index] = false
	pose()


## Where hand `index` rests (world): its underside middle, before the idle sway.
func rest_at(index: int) -> Vector3:
	return _rest[index]


## Is hand `index` moved by a target now (not resting)?
func has_hand_target(index: int) -> bool:
	return _has_target[index]


func shoulder(index: int) -> Vector3:
	var side: float = -1.0 if index == 0 else 1.0
	return Vector3(_upper.position.x + side * _cm(def.shoulder_breadth_cm) * 0.44, floor_y + _cm(def.shoulder_height_cm - 4.0), body_z)


func head_top() -> float:
	return floor_y + _cm(def.height_cm)


# --- The idle ------------------------------------------------------------------------------------------

## One tick: a slow sway of the body, the hands resting at the vats.
func step(delta: float) -> void:
	if not enabled or def == null:
		return
	clock += delta
	pose()


func pose() -> void:
	if def == null:
		return
	var sway: float = sin(clock * TAU / maxf(def.idle_period_s, 0.1)) * _cm(def.idle_sway_cm)
	_upper.position = Vector3(torso_x + sway, floor_y, body_z)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hand: Vector3 = _targets[i] if _has_target[i] else _rest[i] + Vector3(sway * 0.6, absf(sway) * 0.3, 0.0)
		_hands[i].position = hand
		var from: Vector3 = shoulder(i)
		var wrist: Vector3 = hand + Vector3(0.0, _cm(def.hand_height_cm) * 0.6, -_cm(2.0))
		var a: float = _cm(def.upper_arm_cm)
		var b: float = _cm(def.forearm_cm)
		var to: Vector3 = wrist - from
		var d: float = clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
		var dir: Vector3 = to.normalized()
		var along: float = (a * a - b * b + d * d) / (2.0 * d) * maxf(to.length() / d, 1.0)
		var off: float = sqrt(maxf(a * a - pow((a * a - b * b + d * d) / (2.0 * d), 2.0), 0.0))
		var bend: Vector3 = Vector3(side * 0.9, -0.1, -0.5)
		bend = (bend - dir * bend.dot(dir)).normalized()
		var elbow: Vector3 = from + dir * along + bend * off
		ShapesScript.set_segment(_arms[i][0], from, elbow)
		ShapesScript.set_segment(_arms[i][1], elbow, wrist)
		(_arms[i][2] as MeshInstance3D).position = elbow
		(_arms[i][3] as MeshInstance3D).position = wrist
		if feet != null and feet.feet.size() == 2:
			var foot: FeetScript.Foot = feet.feet[i]
			var ankle: Vector3 = Vector3(feet.foot_x(foot) - side * 0.2 * feet.width_m(), feet.foot_top(foot) - 0.15, feet.position.z)
			var hip: Vector3 = Vector3(_upper.position.x + side * _cm(9.0), floor_y + _cm(def.hip_height_cm), body_z)
			var knee: Vector3 = Vector3(lerpf(hip.x, ankle.x, 0.6), floor_y + _cm(def.knee_height_cm), lerpf(body_z, feet.position.z, 0.45))
			ShapesScript.set_segment(_legs[i][0], hip, knee)
			ShapesScript.set_segment(_legs[i][1], knee, ankle)


# --- Building him ------------------------------------------------------------------------------------------

func _build() -> void:
	_upper = Node3D.new()
	_upper.name = "Upper"
	add_child(_upper)
	var hip: float = _cm(def.hip_height_cm)
	var sh: float = _cm(def.shoulder_height_cm)
	var h: float = sh - hip
	var half_s: float = _cm(def.shoulder_breadth_cm) * 0.5
	var half_w: float = _cm(def.waist_breadth_cm) * 0.5
	var depth: float = _cm(def.chest_depth_cm)
	ShapesScript.add_prism(_upper, "Torso", PackedVector2Array([
		Vector2(-half_w, hip - _cm(6.0)), Vector2(half_w, hip - _cm(6.0)), Vector2(half_w, hip + h * 0.3), Vector2(half_s, hip + h * 0.82),
		Vector2(half_s * 0.9, hip + h * 0.95), Vector2(half_s * 0.45, hip + h + _cm(2.0)), Vector2(half_s * 0.22, hip + h + _cm(4.0)),
		Vector2(-half_s * 0.22, hip + h + _cm(4.0)), Vector2(-half_s * 0.45, hip + h + _cm(2.0)), Vector2(-half_s * 0.9, hip + h * 0.95),
		Vector2(-half_s, hip + h * 0.82), Vector2(-half_w, hip + h * 0.3)]), depth, def.shirt_color)
	var front: float = depth * 0.5 + 0.04
	SetScript.add_mesh(_upper, "Apron", SetScript.box_mesh(Vector3(half_w * 1.6, h * 0.74 + _cm(30.0), 0.06)),
		def.apron_color, Vector3(0.0, hip + h * 0.37 - _cm(15.0), front))
	var head_h: float = _cm(def.head_height_cm)
	var head_w: float = _cm(def.head_breadth_cm)
	var head_y: float = _cm(def.height_cm) - head_h * 0.5
	var neck: MeshInstance3D = ShapesScript.add_segment(_upper, "Neck", _cm(5.5), SKIN.darkened(0.08))
	ShapesScript.set_segment(neck, Vector3(0.0, sh, 0.0), Vector3(0.0, head_y - head_h * 0.3, 0.1))
	ShapesScript.add_ball(_upper, "Head", Vector3(head_w, head_h, head_w * 1.1), SKIN, Vector3(0.0, head_y, 0.2))
	ShapesScript.add_ball(_upper, "Hair", Vector3(head_w * 1.08, head_h * 0.5, head_w * 1.18), def.hair_color,
		Vector3(0.0, head_y + head_h * 0.3, -0.05))
	# A cook's cap over the hair.
	ShapesScript.add_ball(_upper, "Cap", Vector3(head_w * 1.16, head_h * 0.38, head_w * 1.26), Color(0.95, 0.95, 0.92),
		Vector3(0.0, head_y + head_h * 0.42, -0.02))
	var face_z: float = 0.2 + head_w * 0.55
	for s: float in [-1.0, 1.0]:
		ShapesScript.add_ball(_upper, "Eye", Vector3(0.36, 0.2, 0.16), def.hair_color, Vector3(s * head_w * 0.2, head_y, face_z - 0.06))
	ShapesScript.add_ball(_upper, "Nose", Vector3(0.34, 0.5, 0.4), SKIN.darkened(0.08), Vector3(0.0, head_y - head_h * 0.13, face_z))
	ShapesScript.add_ball(_upper, "Mouth", Vector3(0.8, 0.18, 0.14), Color(0.55, 0.24, 0.22), Vector3(0.0, head_y - head_h * 0.28, face_z - 0.15))
	for i: int in 2:
		_arms.append([
			ShapesScript.add_segment(self, "UpperArm%d" % i, _cm(4.6), def.shirt_color.darkened(0.08)),
			ShapesScript.add_segment(self, "Forearm%d" % i, _cm(3.2), SKIN.darkened(0.04)),
			ShapesScript.add_ball(self, "Elbow%d" % i, Vector3.ONE * _cm(8.0), def.shirt_color.darkened(0.08), Vector3.ZERO),
			ShapesScript.add_ball(self, "Wrist%d" % i, Vector3.ONE * _cm(5.5), def.glove_color, Vector3.ZERO),
		])
		_legs.append([
			ShapesScript.add_segment(self, "Thigh%d" % i, _cm(6.5), def.trouser_color),
			ShapesScript.add_segment(self, "Shin%d" % i, _cm(4.4), def.trouser_color.darkened(0.12)),
		])
		_hands.append(_build_hand(i))


## A gloved hand resting on the rim, fingers curled over its edge: a picture only (no collider). Its origin is the middle of
## its underside; a tool for task 3c-ii-e hangs on it.
func _build_hand(index: int) -> Node3D:
	var side: float = -1.0 if index == 0 else 1.0
	var hand: Node3D = Node3D.new()
	hand.name = "Hand%d" % index
	add_child(hand)
	var w: float = _cm(def.hand_width_cm)
	var h: float = _cm(def.hand_height_cm)
	ShapesScript.add_ball(hand, "Palm", Vector3(w, h, w * 1.1), def.glove_color, Vector3(0.0, h * 0.6, 0.0))
	var finger: float = w * 0.11
	for i: int in 4:
		var x: float = (float(i) - 1.5) * w * 0.235
		var seg: MeshInstance3D = ShapesScript.add_segment(hand, "Finger%d" % i, finger, def.glove_color.darkened(0.05 + 0.04 * float(i % 2)))
		ShapesScript.set_segment(seg, Vector3(x, h * 0.7, w * 0.3), Vector3(x, finger, w * 0.55))
	var thumb: MeshInstance3D = ShapesScript.add_segment(hand, "Thumb", finger * 1.2, def.glove_color.darkened(0.08))
	ShapesScript.set_segment(thumb, Vector3(-side * w * 0.4, h * 0.7, w * 0.1), Vector3(-side * w * 0.5, h * 0.2, w * 0.45))
	return hand
