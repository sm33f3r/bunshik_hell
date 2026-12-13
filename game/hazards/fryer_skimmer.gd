extends Node3D
## The K4 fryer skimmer (task 3c-ii-e2): a flat wire-mesh head on a long handle, held in the cook's right hand
## (hazards/fryer_right_hand.gd drives it). The head `body` is an AnimatableBody3D moved by script each physics tick, so whatever
## stands on it rides with it (the same way the baskets and the K3 utensils carry him); its top sits a hair over the oil's
## surface, so standing on it is not being in the oil. The handle is a picture that runs from the head to the cook's hand.
## The node stays at the world origin; every place here is a world coordinate. It has no clock of its own.

const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const Layers := preload("res://systems/layers.gd")

var def: HandDefScript
var m_per_cm: float = 0.1745
## The head's top middle (world) and the end of the handle the hand holds (world).
var head_top: Vector3 = Vector3.ZERO
var grip: Vector3 = Vector3.ZERO
var body: AnimatableBody3D
## The lane's half depth: a head whose middle is further back than this (plus its half depth) is out of the lane.
var lane_half_depth: float = 3.5

var _look: Node3D
var _handle: MeshInstance3D
var _grip_mesh: MeshInstance3D


func setup(p_def: HandDefScript, p_m_per_cm: float, p_lane_depth: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	lane_half_depth = p_lane_depth * 0.5
	name = "Skimmer"
	add_to_group("fryer_skimmers")
	_build()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func head_width_m() -> float:
	return _cm(def.head_width_cm)


func head_thickness_m() -> float:
	return _cm(def.head_thickness_cm)


func left_x() -> float:
	return head_top.x - head_width_m() * 0.5


func right_x() -> float:
	return head_top.x + head_width_m() * 0.5


## Is any of the head in the character lane now?
func in_lane() -> bool:
	return head_top.z + head_width_m() * 0.5 > -lane_half_depth


## Is a body with its middle at x and its feet at `feet_y` standing on the head (over it, a little above or in it)? Whatever is
## on it when the flick comes is thrown.
func holds(x: float, feet_y: float) -> bool:
	return in_lane() and x >= left_x() and x <= right_x() and feet_y >= head_top.y - 0.25 and feet_y <= head_top.y + 0.35


## Puts the head's top middle at `at`, the handle's end at `to`, the picture tilted `tilt` radians (the flick).
func place(at: Vector3, to: Vector3, tilt: float = 0.0) -> void:
	head_top = at
	grip = to
	body.position = at
	_look.rotation.z = tilt
	var edge: Vector3 = at + Vector3(0.0, -head_thickness_m() * 0.5, 0.0)
	ShapesScript.set_segment(_handle, edge, to)
	ShapesScript.set_segment(_grip_mesh, edge.lerp(to, 0.72), to)


# --- The picture and the solid -----------------------------------------------------------------------------

func _build() -> void:
	body = AnimatableBody3D.new()
	body.name = "Head"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.sync_to_physics = false # moved by script each physics tick (the engine reads its speed from the move)
	add_child(body)
	_look = Node3D.new()
	_look.name = "Look"
	body.add_child(_look)
	var w: float = head_width_m()
	var t: float = maxf(head_thickness_m(), 0.1)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(w, t, w)
	shape.shape = box
	shape.position = Vector3(0.0, -t * 0.5, 0.0)
	body.add_child(shape)
	# The head: a wire mesh with a frame, a flat dish.
	SetScript.add_mesh(_look, "Wire", SetScript.box_mesh(Vector3(w, t * 0.5, w)), def.wire_color, Vector3(0.0, -t * 0.7, 0.0))
	for i: int in 4:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		if i < 2:
			SetScript.add_mesh(_look, "Frame%d" % i, SetScript.box_mesh(Vector3(w, t * 0.9, 0.1)), def.frame_color, Vector3(0.0, -t * 0.5, side * (w * 0.5 - 0.05)))
		else:
			SetScript.add_mesh(_look, "Frame%d" % i, SetScript.box_mesh(Vector3(0.1, t * 0.9, w)), def.frame_color, Vector3(side * (w * 0.5 - 0.05), -t * 0.5, 0.0))
	for i: int in 4:
		var a: float = (float(i) - 1.5) * w * 0.22
		SetScript.add_mesh(_look, "Mesh%d" % i, SetScript.box_mesh(Vector3(0.05, t * 0.4, w * 0.96)), def.frame_color, Vector3(a, -t * 0.45, 0.0))
	_handle = ShapesScript.add_segment(self, "Handle", _cm(def.handle_thickness_cm) * 0.5, def.handle_color)
	_grip_mesh = ShapesScript.add_segment(self, "HandleGrip", _cm(def.handle_thickness_cm) * 0.75, def.grip_color)
