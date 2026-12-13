extends Node3D
## The K4 fryer tongs (task 3c-ii-e2): two steel arms hinged at the handle end in the cook's right hand, the tips opening over a spot.
## A picture only (nothing here is a collider); hazards/fryer_right_hand.gd aims, closes and holds them. A ground shadow shows
## the spot while they are open over it. The node stays at the world origin; every place here is a world coordinate.

const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

var def: HandDefScript
var m_per_cm: float = 0.1745
## The tips' middle and the hinge (the end the hand holds), world.
var tip: Vector3 = Vector3.ZERO
var hinge: Vector3 = Vector3.ZERO
## 0 = the jaws are shut, 1 = open as wide as they grab.
var openness: float = 0.0
var shadow_shown: bool = false

var _arms: Array[MeshInstance3D] = []
var _grip: MeshInstance3D
var _shadow: MeshInstance3D


func setup(p_def: HandDefScript, p_m_per_cm: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	name = "Tongs"
	add_to_group("fryer_tongs")
	_build()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func length_m() -> float:
	return _cm(def.tongs_length_cm)


## Puts the tongs with their tips' middle at `tip_at`, the hinge at `hinge_at`, the jaws `open` wide (0..1); `warn` tints them.
func place(tip_at: Vector3, hinge_at: Vector3, open: float, warn: bool = false) -> void:
	tip = tip_at
	hinge = hinge_at
	openness = clampf(open, 0.0, 1.0)
	var half: float = _cm(def.grab_half_width_cm) * openness + 0.03
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		ShapesScript.set_segment(_arms[i], hinge_at, tip_at + Vector3(side * half, 0.0, 0.0))
		(_arms[i].material_override as StandardMaterial3D).albedo_color = def.warn_color if warn else def.tongs_color
	ShapesScript.set_segment(_grip, hinge_at, hinge_at.lerp(tip_at, 0.25))


## The ground shadow over the spot at `at` (the surface's point), or none.
func show_shadow(at: Vector3) -> void:
	shadow_shown = true
	_shadow.visible = true
	_shadow.position = Vector3(at.x, at.y + 0.05, at.z)


func hide_shadow() -> void:
	shadow_shown = false
	if _shadow != null:
		_shadow.visible = false


func _build() -> void:
	for i: int in 2:
		_arms.append(ShapesScript.add_segment(self, "Arm%d" % i, _cm(def.tongs_thickness_cm) * 0.5, def.tongs_color))
	_grip = ShapesScript.add_segment(self, "Grip", _cm(def.tongs_thickness_cm) * 0.75, def.grip_color)
	_shadow = SetScript.add_mesh(self, "Shadow", SetScript.box_mesh(Vector3(_cm(def.grab_half_width_cm) * 2.0, 0.04, 1.4)), def.shadow_color, Vector3.ZERO)
	var mat: StandardMaterial3D = _shadow.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow.visible = false
