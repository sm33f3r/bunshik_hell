extends Node3D
## The one cook of the kimbab line: a standing adult behind the counter, facing the camera, at human scale. His torso,
## head and arms are a picture behind the lane; his legs come down to his two clogs on the floor lane (a
## kimbab_cook_feet, which says where he stands); his two HANDS are solid over the counter and never hurt by
## themselves. The line (hazards/kimbab_line.gd) says where the hands go; everything else follows them. The node stays
## at the world origin.

const LineDefScript := preload("res://hazards/kimbab_line_def.gd")
const FeetScript := preload("res://hazards/kimbab_cook_feet.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const HandScript := preload("res://prologue/prologue_hand.gd")
const Layers := preload("res://systems/layers.gd")

const SKIN: Color = HandScript.SKIN
const HAND_DEPTH_M: float = 2.2
## Where the wrists are drawn (z).
const WRIST_Z: float = -1.3
const BLADE_COLOR: Color = Color(0.82, 0.85, 0.9)
const HANDLE_COLOR: Color = Color(0.2, 0.13, 0.08)

var def: LineDefScript
var m_per_cm: float = 0.1745
var floor_y: float = 0.0
var counter_y: float = 0.0
## The counter's back edge, and the middle of his body (z).
var counter_back_z: float = -7.0
var body_z: float = -9.5
var feet: FeetScript
## Left, right: the solid hands. Their origin is the middle of the underside.
var hands: Array[AnimatableBody3D] = []
## Where the middle of his body is (world x).
var torso_x: float = 0.0
var knife: Node3D

var _upper: Node3D
var _arms: Array[Array] = []
var _legs: Array[Array] = []
var _excepted: Dictionary = {}


func setup(p_def: LineDefScript, p_m_per_cm: float, p_floor_y: float, p_counter_y: float, p_back_z: float, p_feet: FeetScript) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	floor_y = p_floor_y
	counter_y = p_counter_y
	counter_back_z = p_back_z
	feet = p_feet
	body_z = counter_back_z - _cm(def.counter_clear_cm) - _cm(def.chest_depth_cm) * 0.5
	torso_x = feet.center_x()
	_build()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func hand_size() -> Vector3:
	return Vector3(_cm(def.hand_width_cm), _cm(def.hand_height_cm), HAND_DEPTH_M)


## Puts a hand's underside middle there.
func place_hand(index: int, at: Vector3) -> void:
	hands[index].position = at


func hand_at(index: int) -> Vector3:
	return hands[index].position


func shoulder(index: int) -> Vector3:
	var side: float = -1.0 if index == 0 else 1.0
	return Vector3(torso_x + side * _cm(def.shoulder_breadth_cm) * 0.44, floor_y + _cm(def.shoulder_height_cm - 4.0), body_z)


func head_top() -> float:
	return floor_y + _cm(def.shoulder_height_cm + def.head_height_cm + 9.0)


## Draws him where his clogs and hands are.
func pose() -> void:
	torso_x = feet.center_x()
	_upper.position = Vector3(torso_x, floor_y, body_z)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var from: Vector3 = shoulder(i)
		var wrist: Vector3 = hands[i].position + Vector3(0.0, _cm(def.hand_height_cm) * 0.6, WRIST_Z)
		# Two bones to the wrist; a reach longer than the arm straightens it (the drawn arm stretches).
		var a: float = _cm(def.upper_arm_cm)
		var b: float = _cm(def.forearm_cm)
		var to: Vector3 = wrist - from
		var d: float = clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
		var dir: Vector3 = to.normalized()
		var along: float = (a * a - b * b + d * d) / (2.0 * d) * maxf(to.length() / d, 1.0)
		var off: float = sqrt(maxf(a * a - pow((a * a - b * b + d * d) / (2.0 * d), 2.0), 0.0))
		var bend: Vector3 = Vector3(side * 0.9, -0.2, -0.4)
		bend = (bend - dir * bend.dot(dir)).normalized()
		var elbow: Vector3 = from + dir * along + bend * off
		ShapesScript.set_segment(_arms[i][0], from, elbow)
		ShapesScript.set_segment(_arms[i][1], elbow, wrist)
		(_arms[i][2] as MeshInstance3D).position = elbow
		(_arms[i][3] as MeshInstance3D).position = wrist
		var foot: FeetScript.Foot = feet.feet[i]
		var ankle: Vector3 = Vector3(feet.foot_x(foot) - side * 0.27 * feet.width_m(), feet.foot_top(foot) - 0.15, 0.0)
		var hip: Vector3 = Vector3(torso_x + side * _cm(9.0), floor_y + _cm(def.hip_height_cm), body_z)
		var knee: Vector3 = Vector3(lerpf(hip.x, ankle.x, 0.6), floor_y + _cm(def.knee_height_cm) + foot.rise * 0.5, lerpf(body_z, 0.0, 0.45))
		ShapesScript.set_segment(_legs[i][0], hip, knee)
		ShapesScript.set_segment(_legs[i][1], knee, ankle)


## Enemies pass through his hands.
func except_enemies() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: PhysicsBody3D = node as PhysicsBody3D
		if enemy == null or _excepted.has(enemy.get_instance_id()):
			continue
		_excepted[enemy.get_instance_id()] = true
		for hand: AnimatableBody3D in hands:
			enemy.add_collision_exception_with(hand)
			hand.add_collision_exception_with(enemy)


# --- Building him ---------------------------------------------------------------------------------------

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
	SetScript.add_mesh(_upper, "Apron", SetScript.box_mesh(Vector3(half_w * 1.55, h * 0.74 + _cm(24.0), 0.06)),
		def.apron_color, Vector3(0.0, hip + h * 0.37 - _cm(12.0), front))
	for s: float in [-1.0, 1.0]:
		var strap: MeshInstance3D = ShapesScript.add_segment(_upper, "Strap", 0.14, def.apron_color)
		ShapesScript.set_segment(strap, Vector3(s * half_w * 0.7, hip + h * 0.72, front), Vector3(s * half_s * 0.3, sh + _cm(2.0), front * 0.7))
	var head_h: float = _cm(def.head_height_cm)
	var head_w: float = _cm(def.head_breadth_cm)
	var head_y: float = sh + _cm(7.0) + head_h * 0.5
	var neck: MeshInstance3D = ShapesScript.add_segment(_upper, "Neck", _cm(5.5), SKIN.darkened(0.08))
	ShapesScript.set_segment(neck, Vector3(0.0, sh, 0.0), Vector3(0.0, head_y - head_h * 0.3, 0.1))
	ShapesScript.add_ball(_upper, "Head", Vector3(head_w, head_h, head_w * 1.1), SKIN, Vector3(0.0, head_y, 0.2))
	ShapesScript.add_ball(_upper, "Hair", Vector3(head_w * 1.08, head_h * 0.5, head_w * 1.18), def.hair_color,
		Vector3(0.0, head_y + head_h * 0.3, -0.05))
	# A cook's white headscarf over the hair.
	ShapesScript.add_ball(_upper, "Scarf", Vector3(head_w * 1.16, head_h * 0.34, head_w * 1.26), Color(0.95, 0.95, 0.92),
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
			ShapesScript.add_ball(self, "Wrist%d" % i, Vector3.ONE * _cm(5.5), SKIN.darkened(0.04), Vector3.ZERO),
		])
		_legs.append([
			ShapesScript.add_segment(self, "Thigh%d" % i, _cm(6.5), def.trouser_color),
			ShapesScript.add_segment(self, "Shin%d" % i, _cm(4.4), def.trouser_color.darkened(0.12)),
		])
		hands.append(_build_hand(i))
	knife = _build_knife(hands[1])


## A hand in a clear kitchen glove, seen from the front: the back of the hand with the fingers curled down over the front,
## the thumb to the inside; the wrist goes back to the forearm.
func _build_hand(index: int) -> AnimatableBody3D:
	var side: float = -1.0 if index == 0 else 1.0
	var size: Vector3 = hand_size()
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.name = "Hand%d" % index
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.sync_to_physics = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	var glove: Color = SKIN.lerp(Color(0.85, 0.92, 1.0), 0.18)
	ShapesScript.add_ball(body, "Palm", Vector3(size.x * 0.98, size.y * 0.75, size.z), glove, Vector3(0.0, size.y * 0.6, 0.0))
	var finger: float = size.x * 0.11
	for i: int in 4:
		var x: float = (float(i) - 1.5) * size.x * 0.235
		var seg: MeshInstance3D = ShapesScript.add_segment(body, "Finger%d" % i, finger, glove.darkened(0.05 + 0.04 * float(i % 2)))
		ShapesScript.set_segment(seg, Vector3(x, size.y * 0.72, size.z * 0.44), Vector3(x, finger * 0.9, size.z * 0.5))
	var thumb: MeshInstance3D = ShapesScript.add_segment(body, "Thumb", finger * 1.2, glove.darkened(0.08))
	ShapesScript.set_segment(thumb, Vector3(-side * size.x * 0.4, size.y * 0.7, size.z * 0.2),
		Vector3(-side * size.x * 0.5, size.y * 0.22, size.z * 0.5))
	add_child(body)
	return body


## A kitchen knife in the right hand: the handle in the fist, the broad blade hanging under it, turned so that the camera
## sees its flat.
func _build_knife(hand: AnimatableBody3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Knife"
	hand.add_child(root)
	root.rotation.y = deg_to_rad(-38.0)
	var length: float = _cm(def.knife_blade_cm)
	var height: float = _cm(4.6)
	var blade: PackedVector2Array = PackedVector2Array([
		Vector2(-length * 0.5, -height), Vector2(length * 0.22, -height), Vector2(length * 0.5, -height * 0.35),
		Vector2(length * 0.48, 0.0), Vector2(-length * 0.5, 0.0)])
	ShapesScript.add_prism(root, "Blade", blade, 0.07, BLADE_COLOR)
	SetScript.add_mesh(root, "Edge", SetScript.box_mesh(Vector3(length * 0.72, 0.07, 0.09)),
		Color(1.0, 1.0, 1.0), Vector3(-length * 0.14, -height + 0.035, 0.0))
	SetScript.add_mesh(root, "Handle", SetScript.box_mesh(Vector3(_cm(11.0), _cm(2.2), 0.35)),
		HANDLE_COLOR, Vector3(-length * 0.5 - _cm(1.0), _cm(1.2), 0.0))
	return root


## The knife is only in his hand at the board.
func show_knife(on: bool) -> void:
	if knife != null:
		knife.visible = on
