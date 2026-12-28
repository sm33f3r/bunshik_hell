extends Node3D
## The manager's face for the cheese order (task 3d-4; data: CheeseOrderDef "The manager's face"): a gray-box fat old man's head, rounded shapes only: a head about 24 cm high 🔍 (real; times the world
## scale), two eyes with pupils, a nose, two heavy jowls and a mouth. The mouth opens and shuts while he speaks (`set_talking`), and the head turns off to the side with the pupils while the customer speaks
## (`set_looking_away`). It is a picture: no collider. The order's scene steps it (`step`) on physics frames, so a paused game holds it. The node's origin is the middle of the head, which faces +z.

const DefScript := preload("res://hazards/cheese_order_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var _m: float = 0.1745
var _head: Node3D = null
var _skull: MeshInstance3D = null
var _mouth: MeshInstance3D = null
var _pupils: Array[MeshInstance3D] = []
var _pupil_home: Array[Vector3] = []
var _look: float = 0.0
var _looking_away: bool = false
var _open: float = 0.0
var _talking: bool = false
var _talk_t: float = 0.0
var _pupil_reach: float = 0.0
var _mouth_radii: Vector3 = Vector3.ONE


func _cm(cm: float) -> float:
	return cm * _m


## Builds the head from the data (the children are made anew).
func build(order: DefScript, scale_m_per_cm: float) -> void:
	def = order
	_m = scale_m_per_cm
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_pupils.clear()
	_pupil_home.clear()
	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	var rx: float = _cm(def.head_width_cm) * 0.5
	var ry: float = _cm(def.head_height_cm) * 0.5
	var rz: float = _cm(def.head_depth_cm) * 0.5
	_skull = _ellipsoid("Skull", "head", def.skin_color, Vector3.ZERO, Vector3(rx, ry, rz), Vector2(def.head_width_cm, def.head_height_cm))
	var h: float = ry * 2.0
	# The eyes: a white, and a pupil in front of it.
	var eye_y: float = h * def.eye_height_frac
	for side: int in 2:
		var x: float = (-0.5 if side == 0 else 0.5) * _cm(def.eye_gap_cm)
		var z: float = _surface_z(x, eye_y, rx, ry, rz)
		var white_r: Vector3 = Vector3(_cm(def.eye_cm.x) * 0.5, _cm(def.eye_cm.y) * 0.5, _cm(def.eye_cm.x) * 0.25)
		_ellipsoid("EyeWhite_%d" % side, "eye_white", def.eye_white_color, Vector3(x, eye_y, z), white_r, def.eye_cm)
		var pupil_r: float = _cm(def.pupil_cm) * 0.5
		var pupil: MeshInstance3D = _ellipsoid("Pupil_%d" % side, "pupil", def.pupil_color, Vector3(x, eye_y, z + white_r.z * 0.8), Vector3(pupil_r, pupil_r, pupil_r * 0.6), Vector2(def.pupil_cm, def.pupil_cm))
		_pupils.append(pupil)
		_pupil_home.append(pupil.position)
	_pupil_reach = maxf(_cm(def.eye_cm.x) * 0.5 - _cm(def.pupil_cm) * 0.5, 0.0) * def.look_pupil_frac
	# A nose and two heavy jowls.
	var nose_y: float = h * (def.eye_height_frac - 0.18)
	_ellipsoid("Nose", "nose", def.skin_color.darkened(0.06), Vector3(0.0, nose_y, _surface_z(0.0, nose_y, rx, ry, rz) + _cm(def.nose_cm.z) * 0.15), Vector3(_cm(def.nose_cm.x), _cm(def.nose_cm.y), _cm(def.nose_cm.z)) * 0.5, Vector2(def.nose_cm.x, def.nose_cm.y))
	var jowl_y: float = -h * def.jowl_drop_frac
	for side: int in 2:
		var x: float = (-1.0 if side == 0 else 1.0) * _cm(def.jowl_spread_cm)
		var z: float = _surface_z(x, jowl_y, rx, ry, rz) - _cm(def.jowl_cm.z) * 0.3
		_ellipsoid("Jowl_%d" % side, "jowl", def.skin_color.darkened(0.03), Vector3(x, jowl_y, z), Vector3(_cm(def.jowl_cm.x), _cm(def.jowl_cm.y), _cm(def.jowl_cm.z)) * 0.5, Vector2(def.jowl_cm.x, def.jowl_cm.y))
	# The mouth: a dark ellipsoid that opens by growing taller.
	var mouth_y: float = -h * def.mouth_height_frac
	_mouth_radii = Vector3(_cm(def.mouth_cm.x) * 0.5, _cm(def.mouth_cm.y) * 0.5, _cm(def.mouth_cm.y) * 0.25)
	_mouth = _ellipsoid("Mouth", "mouth", def.mouth_color, Vector3(0.0, mouth_y, _surface_z(0.0, mouth_y, rx, ry, rz) + _mouth_radii.z * 0.2), _mouth_radii, def.mouth_cm)
	_apply()


func _surface_z(x: float, y: float, rx: float, ry: float, rz: float) -> float:
	return rz * sqrt(maxf(1.0 - (x * x) / (rx * rx) - (y * y) / (ry * ry), 0.05))


func _ellipsoid(part_name: String, kind: String, color: Color, at: Vector3, radii: Vector3, real_cm: Vector2) -> MeshInstance3D:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var piece: MeshInstance3D = SetScript.add_mesh(_head, part_name, sphere, color, at)
	piece.scale = radii
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	return piece


# --- Driving it ------------------------------------------------------------------------------------------

## The customer speaks: he looks off to the side (or back).
func set_looking_away(on: bool) -> void:
	_looking_away = on


## He speaks: the mouth works while this is on.
func set_talking(on: bool) -> void:
	_talking = on


func is_looking_away() -> bool:
	return _looking_away


func is_talking() -> bool:
	return _talking


## 0 = facing front, 1 = all the way off to the side.
func look_amount() -> float:
	return _look


## 0 = shut, 1 = wide open.
func mouth_open() -> float:
	return _open


## The head's height in game metres (what the data's 24 cm come to).
func head_height_m() -> float:
	return _skull.scale.y * 2.0 if _skull != null else 0.0


## Advances the turn and the mouth by `delta` (the scene calls it each physics frame).
func step(delta: float) -> void:
	if _head == null:
		return
	_look = move_toward(_look, 1.0 if _looking_away else 0.0, delta / maxf(def.look_ease_s, 0.01))
	if _talking:
		_talk_t += delta
		_open = absf(sin(_talk_t * def.mouth_hz * PI))
	else:
		_talk_t = 0.0
		_open = move_toward(_open, 0.0, delta * 8.0)
	_apply()


func _apply() -> void:
	_head.rotation.y = deg_to_rad(def.look_deg) * def.look_side * _look
	for i: int in _pupils.size():
		_pupils[i].position = _pupil_home[i] + Vector3(_pupil_reach * def.look_side * _look, 0.0, 0.0)
	_mouth.scale = Vector3(_mouth_radii.x, _mouth_radii.y * (0.15 + def.mouth_open_frac * _open), _mouth_radii.z)
