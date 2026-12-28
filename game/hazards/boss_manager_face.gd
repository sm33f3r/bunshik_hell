extends Node3D
## The manager for the cheese order (tasks 3d-4 and 3d-4b; data: CheeseOrderDef "The manager's face" and "The manager's body"): a gray-box fat old man made of rounded, fleshy shapes only. The head is a real head 24 cm
## high 🔍 drawn `head_scale` (3) times its real size, the one deliberate exception to true scale: two eyes with pupils, lids that blink, bags under them, a nose, two heavy jowls, a double chin, a mouth and a
## sweaty shine (small glossy patches). Under it stand a thick neck, round shoulders, a belly, two arms and an apron on two straps, all at true human size (times `body_scale`, 1), down to the floor, so he stands
## in the kitchen behind the stove instead of floating. The mouth opens and shuts while he speaks (`set_talking`), the head turns off to the side with the pupils while the customer speaks (`set_looking_away`),
## and he blinks every few seconds. It is a picture: no collider. The order's scene steps it (`step`) on physics frames, so a paused game holds it. The node's origin is the middle of the head, which faces +z.

const DefScript := preload("res://hazards/cheese_order_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ToppingScript := preload("res://hazards/cheese_topping.gd")

var def: DefScript
var _m: float = 0.1745
var _head: Node3D = null
var _body: Node3D = null
var _skull: MeshInstance3D = null
var _mouth: MeshInstance3D = null
var _pupils: Array[MeshInstance3D] = []
var _pupil_home: Array[Vector3] = []
var _lids: Array[MeshInstance3D] = []
var _lid_home: Array[Vector3] = []
var _lid_radii: Array[Vector3] = []
var _look: float = 0.0
var _looking_away: bool = false
var _open: float = 0.0
var _talking: bool = false
var _talk_t: float = 0.0
var _pupil_reach: float = 0.0
var _mouth_radii: Vector3 = Vector3.ONE
var _blink_t: float = 0.0
var _blink: float = 0.0
var _blinks: int = 0
var _skin: StandardMaterial3D = null
var _shine: StandardMaterial3D = null


func _cm(cm: float) -> float:
	return cm * _m


## `cm` real centimetres of the head or its features: times the world scale and the head scale.
func _hcm(cm: float) -> float:
	return cm * _m * def.head_scale


## Builds the head and the body from the data (the children are made anew).
func build(order: DefScript, scale_m_per_cm: float) -> void:
	def = order
	_m = scale_m_per_cm
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_pupils.clear()
	_pupil_home.clear()
	_lids.clear()
	_lid_home.clear()
	_lid_radii.clear()
	_skin = SetScript.material(def.skin_color)
	_skin.roughness = def.skin_roughness
	_shine = SetScript.material(def.sweat_color)
	_shine.roughness = 0.04
	_shine.metallic_specular = 1.0
	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	var rx: float = _hcm(def.head_width_cm) * 0.5
	var ry: float = _hcm(def.head_height_cm) * 0.5
	var rz: float = _hcm(def.head_depth_cm) * 0.5
	_skull = _ellipsoid("Skull", "head", _skin, Vector3.ZERO, Vector3(rx, ry, rz), Vector2(def.head_width_cm, def.head_height_cm))
	var h: float = ry * 2.0
	# The eyes: a white, a pupil in front of it, a lid that blinks and a bag under it.
	var eye_y: float = h * def.eye_height_frac
	for side: int in 2:
		var x: float = (-0.5 if side == 0 else 0.5) * _hcm(def.eye_gap_cm)
		var z: float = _surface_z(x, eye_y, rx, ry, rz)
		var white_r: Vector3 = Vector3(_hcm(def.eye_cm.x) * 0.5, _hcm(def.eye_cm.y) * 0.5, _hcm(def.eye_cm.x) * 0.25)
		_ellipsoid("EyeWhite_%d" % side, "eye_white", SetScript.material(def.eye_white_color), Vector3(x, eye_y, z), white_r, def.eye_cm)
		var pupil_r: float = _hcm(def.pupil_cm) * 0.5
		var pupil: MeshInstance3D = _ellipsoid("Pupil_%d" % side, "pupil", SetScript.material(def.pupil_color), Vector3(x, eye_y, z + white_r.z * 0.8), Vector3(pupil_r, pupil_r, pupil_r * 0.6), Vector2(def.pupil_cm, def.pupil_cm))
		_pupils.append(pupil)
		_pupil_home.append(pupil.position)
		# The lid is a skin-coloured shape that grows down over the eye from the top (a blink); it is in front of the pupil.
		var lid_r: Vector3 = Vector3(white_r.x * 1.12, white_r.y * 1.1, white_r.z * 1.15)
		var lid_at: Vector3 = Vector3(x, eye_y, z + white_r.z * 1.0)
		var lid: MeshInstance3D = _ellipsoid("Lid_%d" % side, "lid", SetScript.material(def.lid_color), lid_at, lid_r, def.eye_cm)
		lid.visible = false
		_lids.append(lid)
		_lid_home.append(lid_at)
		_lid_radii.append(lid_r)
		var bag_y: float = eye_y - white_r.y - _hcm(def.eyebag_drop_cm.x)
		var bag_r: Vector3 = Vector3(_hcm(def.eyebag_cm.x) * 0.5, _hcm(def.eyebag_cm.y) * 0.5, _hcm(def.eyebag_cm.y) * 0.4)
		_ellipsoid("EyeBag_%d" % side, "eye_bag", SetScript.material(def.eyebag_color), Vector3(x, bag_y, _surface_z(x, bag_y, rx, ry, rz) - bag_r.z * 0.2), bag_r, def.eyebag_cm)
	_pupil_reach = maxf(_hcm(def.eye_cm.x) * 0.5 - _hcm(def.pupil_cm) * 0.5, 0.0) * def.look_pupil_frac
	# A nose and two heavy jowls.
	var nose_y: float = h * (def.eye_height_frac - 0.18)
	_ellipsoid("Nose", "nose", SetScript.material(def.skin_color.darkened(0.06)), Vector3(0.0, nose_y, _surface_z(0.0, nose_y, rx, ry, rz) + _hcm(def.nose_cm.z) * 0.15), Vector3(_hcm(def.nose_cm.x), _hcm(def.nose_cm.y), _hcm(def.nose_cm.z)) * 0.5, Vector2(def.nose_cm.x, def.nose_cm.y))
	var jowl_y: float = -h * def.jowl_drop_frac
	for side: int in 2:
		var x: float = (-1.0 if side == 0 else 1.0) * _hcm(def.jowl_spread_cm)
		var z: float = _surface_z(x, jowl_y, rx, ry, rz) - _hcm(def.jowl_cm.z) * 0.3
		_ellipsoid("Jowl_%d" % side, "jowl", SetScript.material(def.skin_color.darkened(0.03)), Vector3(x, jowl_y, z), Vector3(_hcm(def.jowl_cm.x), _hcm(def.jowl_cm.y), _hcm(def.jowl_cm.z)) * 0.5, Vector2(def.jowl_cm.x, def.jowl_cm.y))
	# The double chin, a soft fold under the jaw.
	var chin_y: float = -ry * (0.74 + def.chin_drop_frac * 0.3)
	_ellipsoid("DoubleChin", "chin", SetScript.material(def.skin_color.darkened(0.05)), Vector3(0.0, chin_y, _surface_z(0.0, -ry * 0.6, rx, ry, rz) * 0.55), Vector3(_hcm(def.chin_cm.x), _hcm(def.chin_cm.y), _hcm(def.chin_cm.z)) * 0.5, Vector2(def.chin_cm.x, def.chin_cm.y))
	# The mouth: a dark ellipsoid that opens by growing taller.
	var mouth_y: float = -h * def.mouth_height_frac
	_mouth_radii = Vector3(_hcm(def.mouth_cm.x) * 0.5, _hcm(def.mouth_cm.y) * 0.5, _hcm(def.mouth_cm.y) * 0.25)
	_mouth = _ellipsoid("Mouth", "mouth", SetScript.material(def.mouth_color), Vector3(0.0, mouth_y, _surface_z(0.0, mouth_y, rx, ry, rz) + _mouth_radii.z * 0.2), _mouth_radii, def.mouth_cm)
	# The sweaty shine: small glossy patches over the brow, the cheeks and the nose, laid out the same every time.
	for i: int in def.sweat_count:
		var x: float = rx * 0.62 * sin(float(i) * 2.3 + 0.4)
		var y: float = ry * (0.62 - 1.0 * fposmod(float(i) * 0.37, 1.0))
		var radii: Vector3 = Vector3(_hcm(def.sweat_cm.x) * 0.5, _hcm(def.sweat_cm.y) * 0.5, _hcm(def.sweat_cm.y) * 0.12)
		_ellipsoid("Sweat_%d" % i, "sweat", _shine, Vector3(x, y, _surface_z(x, y, rx, ry, rz) + radii.z * 0.3), radii, def.sweat_cm)
	_build_body(rx, ry, rz)
	_apply()


func _surface_z(x: float, y: float, rx: float, ry: float, rz: float) -> float:
	return rz * sqrt(maxf(1.0 - (x * x) / (rx * rx) - (y * y) / (ry * ry), 0.05))


func _ellipsoid(part_name: String, kind: String, material: Material, at: Vector3, radii: Vector3, real_cm: Vector2, parent: Node3D = null) -> MeshInstance3D:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 10
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = part_name
	piece.mesh = sphere
	piece.material_override = material
	piece.position = at
	(parent if parent != null else _head).add_child(piece)
	piece.scale = radii
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	return piece


## The neck, shoulders, torso (down to the floor), belly, arms and apron, at true size.
func _build_body(rx: float, ry: float, rz: float) -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var s: float = def.body_scale
	var shirt: StandardMaterial3D = SetScript.material(def.shirt_color)
	var flesh: StandardMaterial3D = SetScript.material(def.skin_color.darkened(0.04))
	flesh.roughness = def.skin_roughness
	var z0: float = -rz * 0.06
	# The neck: from inside the head down to the shoulders.
	var neck_top: float = -ry * 0.55
	var neck_bottom: float = -ry - _cm(def.neck_cm.y) * s
	var neck_r: Vector3 = Vector3(_cm(def.neck_cm.x) * s * 0.5, (neck_top - neck_bottom) * 0.5, _cm(def.neck_cm.z) * s * 0.5)
	_ellipsoid("Neck", "neck", flesh, Vector3(0.0, (neck_top + neck_bottom) * 0.5, z0), neck_r, Vector2(def.neck_cm.x, def.neck_cm.y), _body)
	var sh: Vector3 = Vector3(_cm(def.shoulders_cm.x), _cm(def.shoulders_cm.y), _cm(def.shoulders_cm.z)) * s
	var sh_y: float = neck_bottom - sh.y * 0.1
	_ellipsoid("Shoulders", "shoulders", shirt, Vector3(0.0, sh_y, z0), sh * 0.5, Vector2(def.shoulders_cm.x, def.shoulders_cm.y), _body)
	var torso_h: float = _cm(def.torso_cm.y) * s
	var torso_r: Vector3 = Vector3(_cm(def.torso_cm.x) * s * 0.5, torso_h * 0.5, _cm(def.torso_cm.z) * s * 0.5)
	_ellipsoid("Torso", "torso", shirt, Vector3(0.0, sh_y - torso_h * 0.5 + sh.y * 0.2, z0), torso_r, Vector2(def.torso_cm.x, def.torso_cm.y), _body)
	var belly_r: Vector3 = Vector3(_cm(def.belly_cm.x), _cm(def.belly_cm.y), _cm(def.belly_cm.z)) * s * 0.5
	var belly_y: float = sh_y - torso_h * 0.28
	var belly_z: float = z0 + torso_r.z * 0.45
	_ellipsoid("Belly", "belly", shirt, Vector3(0.0, belly_y, belly_z), belly_r, Vector2(def.belly_cm.x, def.belly_cm.y), _body)
	var arm_r: Vector3 = Vector3(_cm(def.arm_cm.x) * s * 0.5, _cm(def.arm_cm.y) * s * 0.5, _cm(def.arm_cm.x) * s * 0.5)
	for side: int in 2:
		var sign_x: float = -1.0 if side == 0 else 1.0
		_ellipsoid("Arm_%d" % side, "arm", shirt, Vector3(sign_x * (sh.x * 0.5 - arm_r.x * 0.35), sh_y - arm_r.y + sh.y * 0.2, z0), arm_r, def.arm_cm, _body)
	# The apron: a flat rounded slab on the belly, hung from two straps round the neck. No lettering of any kind.
	var apron: Vector3 = Vector3(_cm(def.apron_cm.x), _cm(def.apron_cm.y), _cm(def.apron_cm.z)) * s
	var apron_top: float = sh_y - sh.y * 0.35
	var apron_z: float = belly_z + belly_r.z * 0.92 + apron.z * 0.5
	_ellipsoid("Apron", "apron", SetScript.material(def.apron_color), Vector3(0.0, apron_top - apron.y * 0.5, apron_z), apron * 0.5, Vector2(def.apron_cm.x, def.apron_cm.y), _body)
	var strap_material: StandardMaterial3D = SetScript.material(def.strap_color)
	for side: int in 2:
		var sign_x: float = -1.0 if side == 0 else 1.0
		var from: Vector3 = Vector3(sign_x * apron.x * 0.32, apron_top - apron.y * 0.04, apron_z)
		var to: Vector3 = Vector3(sign_x * neck_r.x * 0.9, neck_bottom + sh.y * 0.1, z0 + neck_r.z * 0.85)
		var strap: MeshInstance3D = ToppingScript.link(_body, "Strap_%d" % side, from, to, _cm(def.strap_cm) * s * 0.5, strap_material)
		strap.set_meta("kind", "strap")
		strap.set_meta("real_cm", Vector2(def.strap_cm, from.distance_to(to) / _m))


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


## 0 = eyes open, 1 = the lids are shut; and how many blinks there have been.
func blink_amount() -> float:
	return _blink


func blink_count() -> int:
	return _blinks


## The head's height in game metres (what the data's 24 cm times the head scale come to).
func head_height_m() -> float:
	return _skull.scale.y * 2.0 if _skull != null else 0.0


## The head's centre and radii (game metres): for placing him.
func head_radii() -> Vector3:
	return _skull.scale if _skull != null else Vector3.ZERO


## Every mesh of the head and the body (tests): kind -> how many.
func parts_of(kind: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for holder: Node in [_head, _body]:
		if holder == null:
			continue
		for child: Node in holder.get_children():
			var mesh: MeshInstance3D = child as MeshInstance3D
			if mesh != null and String(mesh.get_meta("kind", "")) == kind:
				out.append(mesh)
	return out


## The lowest y of the body below the head's middle (game metres, negative): how far down he stands.
func lowest_y() -> float:
	var low: float = 0.0
	if _body == null:
		return low
	for child: Node in _body.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh != null:
			low = minf(low, (mesh.transform * mesh.get_aabb()).position.y)
	return low


## Advances the turn, the mouth and the blink by `delta` (the scene calls it each physics frame).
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
	var before: float = _blink_t
	_blink_t = fposmod(_blink_t + delta, maxf(def.blink_every_s, def.blink_s + 0.01))
	var into: float = _blink_t - (maxf(def.blink_every_s, def.blink_s + 0.01) - def.blink_s)
	_blink = sin(clampf(into / maxf(def.blink_s, 0.01), 0.0, 1.0) * PI) if into > 0.0 else 0.0
	if before > _blink_t:
		_blinks += 1
	_apply()


func _apply() -> void:
	_head.rotation.y = deg_to_rad(def.look_deg) * def.look_side * _look
	for i: int in _pupils.size():
		_pupils[i].position = _pupil_home[i] + Vector3(_pupil_reach * def.look_side * _look, 0.0, 0.0)
		# The lid comes down over the eye: it grows from the top edge.
		var lid: MeshInstance3D = _lids[i]
		lid.visible = _blink > 0.02
		var radii: Vector3 = _lid_radii[i]
		var cover: float = clampf(_blink, 0.0, 1.0)
		lid.scale = Vector3(radii.x, maxf(radii.y * cover, 0.001), radii.z)
		lid.position = _lid_home[i] + Vector3(0.0, radii.y * (1.0 - cover), 0.0)
	_mouth.scale = Vector3(_mouth_radii.x, _mouth_radii.y * (0.15 + def.mouth_open_frac * _open), _mouth_radii.z)
