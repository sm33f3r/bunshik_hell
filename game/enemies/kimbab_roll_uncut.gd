extends "res://enemies/enemy_base.gd"
## An uncut 김밥 roll come alive on the prep counter (Roster §5: an uncut roll charges in a straight line). It rolls one
## way, hopping what is on the counter, until it drops off the counter and falls apart. Side contact: 1 heart and
## knockback. The cook's knife (the reaction table's "stab" x "uncut_roll" = break_line) cuts it into a 김밥 slice train.
## Numbers: data/enemies/kimbab_roll.tres and the kimbab line's data. Gray box.

signal cut_open(at: Vector3, direction: float)

const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const GrayShapesScript := preload("res://hazards/gray_shapes.gd")

const NORI_COLOR: Color = Color(0.09, 0.15, 0.1)
const RICE_COLOR: Color = Color(0.96, 0.95, 0.9)
## A hop over what stands on the counter (m/s).
const HOP_MPS: float = 11.0
## Fallen this far below the counter it falls apart.
const BREAK_BELOW_M: float = 2.0

@export var start_dir: float = -1.0
@export var length_m: float = 3.49
@export var diameter_m: float = 0.96
## The counter's top (world y) it started on.
@export var counter_y: float = 0.0
## The counter it may not leave: past these (world x) it tips off the end and falls (it must not roll on over a gap
## shorter than itself).
@export var min_x: float = -INF
@export var max_x: float = INF

var direction: float = -1.0
var was_cut: bool = false
var _spin: Node3D


func _on_ready() -> void:
	direction = start_dir
	body_height = diameter_m
	var shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(length_m, diameter_m, diameter_m)
		shape.shape = box
		shape.position = Vector3(0.0, diameter_m * 0.5, 0.0)
	var visual: Node3D = get_node_or_null("Visual") as Node3D
	if visual != null:
		_spin = build_roll(visual, length_m, diameter_m)
		_spin.position = Vector3(0.0, diameter_m * 0.5, 0.0)
		var face: Node3D = build_face(visual, length_m, diameter_m, direction)
		face.position = Vector3(0.0, diameter_m * 0.5, 0.0)
		_assign_overlay(visual)


## A whole roll lying along x, centred on the returned node: nori, sesame seeds, the rice and fillings at both ends.
static func build_roll(parent: Node3D, length: float, diameter: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Roll"
	parent.add_child(root)
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = diameter * 0.5
	tube.bottom_radius = diameter * 0.5
	tube.height = length
	var body: MeshInstance3D = PrologueSetScript.add_mesh(root, "Nori", tube, NORI_COLOR, Vector3.ZERO)
	body.rotation.z = PI * 0.5
	for end: float in [-1.0, 1.0]:
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = diameter * 0.46
		disc.bottom_radius = diameter * 0.46
		disc.height = 0.1
		var rice: MeshInstance3D = PrologueSetScript.add_mesh(root, "End%d" % int(end + 1.0), disc, RICE_COLOR,
			Vector3(end * (length * 0.5 + 0.02), 0.0, 0.0))
		rice.rotation.z = PI * 0.5
		for i: int in 3:
			var colors: Array[Color] = [Color(0.95, 0.8, 0.15), Color(0.3, 0.6, 0.2), Color(0.9, 0.45, 0.4)]
			GrayShapesScript.add_ball(root, "Fill%d%d" % [int(end + 1.0), i], Vector3.ONE * diameter * 0.22, colors[i],
				Vector3(end * (length * 0.5 + 0.08), sin(float(i) * 2.1) * diameter * 0.18, cos(float(i) * 2.1) * diameter * 0.18))
	for i: int in 14:
		var angle: float = float(i) * 2.4
		GrayShapesScript.add_ball(root, "Seed%d" % i, Vector3(0.13, 0.07, 0.07), Color(0.85, 0.78, 0.55),
			Vector3((float(i) / 13.0 - 0.5) * length * 0.9, sin(angle) * diameter * 0.5, cos(angle) * diameter * 0.5))
	return root


## Two angry eyes on the leading end (toward `dir`) of a roll centred on the returned node: it is awake.
static func build_face(parent: Node3D, length: float, diameter: float, dir: float) -> Node3D:
	var face: Node3D = Node3D.new()
	face.name = "Face"
	parent.add_child(face)
	for s: float in [0.0, 1.0]:
		var x: float = dir * (length * 0.5 - 0.4 - 0.46 * s)
		GrayShapesScript.add_ball(face, "Eye%d" % int(s), Vector3(0.32, 0.32, 0.14), Color(1.0, 0.95, 0.85),
			Vector3(x, diameter * 0.12, diameter * 0.52))
		GrayShapesScript.add_ball(face, "Pupil%d" % int(s), Vector3(0.15, 0.15, 0.1), Color(0.55, 0.04, 0.02),
			Vector3(x + dir * 0.05, diameter * 0.1, diameter * 0.6))
		var brow: MeshInstance3D = PrologueSetScript.add_mesh(face, "Brow%d" % int(s), PrologueSetScript.box_mesh(Vector3(0.38, 0.09, 0.1)),
			Color(0.95, 0.25, 0.12), Vector3(x, diameter * 0.34, diameter * 0.56))
		brow.rotation.z = (0.42 if s < 0.5 else -0.42) * dir
	return face


func _ai(delta: float) -> void:
	var speed: float = (def.walk_speed_mps if def != null else 0.0) * speed_factor()
	velocity.x = direction * speed
	if is_on_wall() and is_on_floor():
		velocity.y = HOP_MPS
	if is_inside_tree() and (global_position.x < min_x or global_position.x > max_x):
		collision_mask = 0 # over the end: nothing holds it up any more
	if _spin != null:
		_spin.rotation.x += delta * 14.0
	if is_inside_tree() and global_position.y < counter_y - BREAK_BELOW_M:
		_gone()


## The knife: it comes apart into a slice train.
func _handle_break_line(_hit_dir: float) -> void:
	if was_cut:
		return
	was_cut = true
	var at: Vector3 = global_position if is_inside_tree() else position
	_gone()
	cut_open.emit(at, direction)


func _gone() -> void:
	alive = false
	hp = 0
	velocity = Vector3.ZERO
	collision_layer = 0
	_finish_death()
