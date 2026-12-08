extends RefCounted
## The heads that form out of the K3 mozzarella bag (hazards/mozzarella_bag.gd): gray-box shapes from primitives only (balls,
## boxes, cylinders), no text. Each head is built facing the camera (+z), about 1 unit wide with its middle at the origin; the
## caller scales it. The ids are the ones in data (MozzarellaDef.variants).

const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

const IDS: PackedStringArray = ["scream", "toothy_grin", "eyeless", "two_faced", "cow", "melting", "ddeok_dude", "boss_maw", "many_eyes", "long_jaw"]

const DARK: Color = Color(0.08, 0.06, 0.05)
const MOUTH: Color = Color(0.25, 0.04, 0.05)
const TOOTH: Color = Color(0.98, 0.98, 0.94)
const SAUCE: Color = Color(0.85, 0.2, 0.08)


static func build(variant_id: String, cheese: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Head_%s" % variant_id
	match variant_id:
		"scream": _scream(root, cheese)
		"toothy_grin": _toothy_grin(root, cheese)
		"eyeless": _eyeless(root, cheese)
		"two_faced": _two_faced(root, cheese)
		"cow": _cow(root, cheese)
		"melting": _melting(root, cheese)
		"ddeok_dude": _ddeok_dude(root, cheese)
		"boss_maw": _boss_maw(root, cheese)
		"many_eyes": _many_eyes(root, cheese)
		"long_jaw": _long_jaw(root, cheese)
		_: _scream(root, cheese)
	return root


static func _ball(parent: Node3D, n: String, size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	return ShapesScript.add_ball(parent, n, size, color, at)


static func _box(parent: Node3D, n: String, size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	return SetScript.add_mesh(parent, n, SetScript.box_mesh(size), color, at)


static func _eyes(parent: Node3D, y: float, gap: float, size: float, color: Color = DARK) -> void:
	for side: float in [-1.0, 1.0]:
		_ball(parent, "Eye%s" % ("L" if side < 0.0 else "R"), Vector3(size, size * 1.1, size * 0.6), color, Vector3(side * gap, y, 0.4))


static func _teeth(parent: Node3D, y: float, width: float, count: int, size: float, down: bool) -> void:
	for i: int in count:
		var x: float = -width * 0.5 + width * (float(i) + 0.5) / float(count)
		_box(parent, "Tooth%s%d" % ["D" if down else "U", i], Vector3(size, size * 1.4, size * 0.5), TOOTH, Vector3(x, y + (-size * 0.7 if down else size * 0.7), 0.46))


static func _scream(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(0.95, 1.15, 0.9), cheese, Vector3.ZERO)
	_eyes(root, 0.2, 0.2, 0.17)
	_box(root, "BrowL", Vector3(0.28, 0.05, 0.05), DARK, Vector3(-0.2, 0.36, 0.44)).rotation.z = -0.5
	_box(root, "BrowR", Vector3(0.28, 0.05, 0.05), DARK, Vector3(0.2, 0.36, 0.44)).rotation.z = 0.5
	_ball(root, "Mouth", Vector3(0.38, 0.48, 0.15), MOUTH, Vector3(0.0, -0.22, 0.4))


static func _toothy_grin(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(1.0, 0.95, 0.85), cheese, Vector3.ZERO)
	_eyes(root, 0.18, 0.22, 0.14)
	_box(root, "Mouth", Vector3(0.78, 0.2, 0.1), MOUTH, Vector3(0.0, -0.22, 0.42))
	_teeth(root, -0.14, 0.74, 11, 0.06, false)
	_teeth(root, -0.3, 0.74, 11, 0.06, true)


static func _eyeless(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(0.95, 1.05, 0.9), cheese, Vector3.ZERO)
	_ball(root, "Smooth", Vector3(0.7, 0.35, 0.1), cheese.darkened(0.06), Vector3(0.0, 0.2, 0.43))
	_ball(root, "Nose", Vector3(0.12, 0.18, 0.12), cheese.darkened(0.12), Vector3(0.0, -0.02, 0.45))
	_box(root, "Mouth", Vector3(0.42, 0.04, 0.05), MOUTH, Vector3(0.0, -0.28, 0.44))


static func _two_faced(root: Node3D, cheese: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var half: Node3D = Node3D.new()
		half.name = "Face%s" % ("L" if side < 0.0 else "R")
		half.position = Vector3(side * 0.24, 0.0, -0.05 * side)
		root.add_child(half)
		_ball(half, "Skull", Vector3(0.62, 0.95, 0.7), cheese.darkened(0.04 if side < 0.0 else 0.0), Vector3.ZERO)
		_eyes(half, 0.15, 0.11, 0.1)
		_box(half, "Mouth", Vector3(0.3, 0.05, 0.05), MOUTH, Vector3(0.0, -0.25, 0.34)).rotation.z = 0.25 * side


static func _cow(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(0.8, 1.0, 0.85), cheese, Vector3(0.0, 0.08, 0.0))
	_ball(root, "Muzzle", Vector3(0.6, 0.38, 0.4), Color(0.95, 0.7, 0.68), Vector3(0.0, -0.3, 0.38))
	for side: float in [-1.0, 1.0]:
		_ball(root, "Nostril%d" % int(side), Vector3(0.07, 0.09, 0.05), DARK, Vector3(side * 0.12, -0.3, 0.58))
		_ball(root, "Ear%d" % int(side), Vector3(0.3, 0.14, 0.08), cheese.darkened(0.08), Vector3(side * 0.5, 0.2, 0.0)).rotation.z = side * 0.4
		var horn: MeshInstance3D = SetScript.add_mesh(root, "Horn%d" % int(side), SetScript.cylinder_mesh(0.02, 0.07, 0.34), Color(0.9, 0.88, 0.8), Vector3(side * 0.34, 0.62, 0.0))
		horn.rotation.z = -side * 0.55
	_eyes(root, 0.2, 0.2, 0.11)


static func _melting(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(1.0, 0.9, 0.85), cheese, Vector3(0.0, 0.1, 0.0))
	_ball(root, "EyeL", Vector3(0.16, 0.2, 0.08), DARK, Vector3(-0.2, 0.22, 0.4))
	_ball(root, "EyeR", Vector3(0.16, 0.2, 0.08), DARK, Vector3(0.2, 0.05, 0.4))
	_box(root, "Mouth", Vector3(0.4, 0.07, 0.05), MOUTH, Vector3(0.05, -0.18, 0.42)).rotation.z = -0.25
	for i: int in 5:
		var drip: float = 0.25 + 0.18 * float((i * 3) % 4)
		_box(root, "Drip%d" % i, Vector3(0.11, drip, 0.12), cheese, Vector3(-0.36 + 0.18 * float(i), -0.32 - drip * 0.5, 0.2))
		_ball(root, "Drop%d" % i, Vector3(0.15, 0.17, 0.15), cheese, Vector3(-0.36 + 0.18 * float(i), -0.34 - drip, 0.2))


static func _ddeok_dude(root: Node3D, cheese: Color) -> void:
	var white: Color = Color(0.97, 0.96, 0.93)
	var body: MeshInstance3D = SetScript.add_mesh(root, "Cake", SetScript.cylinder_mesh(0.42, 0.46, 0.78), white, Vector3.ZERO)
	body.rotation.x = PI * 0.5
	_ball(root, "Shine", Vector3(0.3, 0.12, 0.05), Color(1, 1, 1), Vector3(-0.12, 0.28, 0.4))
	_eyes(root, 0.06, 0.16, 0.09)
	_box(root, "Smile", Vector3(0.2, 0.04, 0.05), DARK, Vector3(0.0, -0.14, 0.4))


static func _boss_maw(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(1.1, 1.0, 0.95), cheese.lerp(SAUCE, 0.18), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var horn: MeshInstance3D = SetScript.add_mesh(root, "Horn%d" % int(side), SetScript.cylinder_mesh(0.01, 0.11, 0.5), Color(0.35, 0.2, 0.15), Vector3(side * 0.42, 0.52, 0.0))
		horn.rotation.z = -side * 0.6
		var eye: MeshInstance3D = _ball(root, "Eye%d" % int(side), Vector3(0.18, 0.12, 0.08), Color(1.0, 0.25, 0.1), Vector3(side * 0.24, 0.2, 0.44))
		(eye.material_override as StandardMaterial3D).emission_enabled = true
		(eye.material_override as StandardMaterial3D).emission = Color(1.0, 0.25, 0.1)
		_box(root, "Brow%d" % int(side), Vector3(0.3, 0.07, 0.06), DARK, Vector3(side * 0.24, 0.34, 0.45)).rotation.z = side * 0.4
	_ball(root, "Maw", Vector3(0.8, 0.5, 0.12), MOUTH, Vector3(0.0, -0.22, 0.42))
	_teeth(root, -0.05, 0.74, 9, 0.08, false)
	_teeth(root, -0.4, 0.74, 9, 0.08, true)
	for i: int in 4:
		_box(root, "Sauce%d" % i, Vector3(0.07, 0.2 + 0.08 * float(i % 2), 0.06), SAUCE, Vector3(-0.3 + 0.2 * float(i), -0.58, 0.4))


static func _many_eyes(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(1.0, 0.95, 0.85), cheese, Vector3.ZERO)
	var spots: Array[Vector3] = [Vector3(-0.28, 0.22, 0.09), Vector3(0.0, 0.3, 0.14), Vector3(0.27, 0.2, 0.1), Vector3(-0.12, 0.02, 0.12), Vector3(0.14, -0.04, 0.08)]
	for i: int in spots.size():
		var s: float = spots[i].z + 0.06
		_ball(root, "Eye%d" % i, Vector3(s * 1.6, s * 1.6, 0.08), TOOTH, Vector3(spots[i].x, spots[i].y, 0.42))
		_ball(root, "Pupil%d" % i, Vector3(s * 0.8, s * 0.8, 0.06), DARK, Vector3(spots[i].x, spots[i].y, 0.46))
	_box(root, "Mouth", Vector3(0.36, 0.05, 0.05), MOUTH, Vector3(0.0, -0.3, 0.42))


static func _long_jaw(root: Node3D, cheese: Color) -> void:
	_ball(root, "Skull", Vector3(0.75, 1.3, 0.75), cheese, Vector3(0.0, 0.1, 0.0))
	_eyes(root, 0.4, 0.15, 0.07)
	_box(root, "Jaw", Vector3(0.5, 0.55, 0.3), cheese.darkened(0.05), Vector3(0.0, -0.58, 0.18))
	_box(root, "Throat", Vector3(0.36, 0.4, 0.1), MOUTH, Vector3(0.0, -0.45, 0.34))
