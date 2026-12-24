extends Node3D
## The boss's gray-box stand-in (task 3c-iii-b2b-2; BossStandInDef): a huge, sagging, slug-like mass that fills the pan and rises 45 cm (real) over its rim. It is made of many
## pieces of real size (ramen strands, rice cakes, melted cheese drapes and two eyes, each half a boiled egg, cut face out, yolk showing) over a rounded core of plain lumps (the
## core is gray-box filler, not a real-size piece). It is a picture with one solid block: it blocks the pan, it does nothing (no damage, no attack, no area).
## KitchenArena drives it: `set_rise(u)` (0 = nothing seen, 1 = all of it) and `focus()` (a point on it the camera can hold). It stands in world coordinates, like the cooking.
## Rounded shapes only (spheres and capsules). A piece's `kind` and real size (cm) are meta values, for tests.

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const Layers := preload("res://systems/layers.gd")

var def: DefScript
var enabled: bool = true
## How much of it has risen, 0..1.
var rise: float = 0.0

var _arena: ArenaDefScript
var _m: float = 0.1745
var _depth: float = 0.0
var _body: Node3D = null
var _solid: StaticBody3D = null
var _shape: BoxShape3D = null
var _focus: Node3D = null
var _centre_x: float = 0.0
var _base_y: float = 0.0
var _height: float = 0.0
var _inner_width: float = 0.0
var _pieces: Array[MeshInstance3D] = []
var _surfaces: Array[Dictionary] = [] # {"c": Vector3, "r": Vector3} in the body's frame
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Built once the section is out. Returns false when the pan is not there.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript) -> bool:
	def = boss_def
	_arena = arena_def
	if def == null or _arena == null or not builder.has_method("platform"):
		return false
	var wall_l: Object = builder.call("platform", _arena.pan_wall_left_id)
	var wall_r: Object = builder.call("platform", _arena.pan_wall_right_id)
	var base: Object = builder.call("platform", _arena.pan_base_id)
	if wall_l == null or wall_r == null or base == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	var inner_left: float = float(wall_l.get("right"))
	var inner_right: float = float(wall_r.get("left"))
	_inner_width = inner_right - inner_left
	_centre_x = (inner_left + inner_right) * 0.5
	_base_y = float(base.get("top")) + _arena.sauce_depth_cm * _m
	var rim_y: float = maxf(float(wall_l.get("top")), float(wall_r.get("top")))
	_height = (rim_y - _base_y) + def.rise_above_rim_cm * _m
	_rng.seed = def.piece_seed
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body.position = Vector3(_centre_x, _base_y, 0.0)
	_build_core(float(wall_l.get("left")), float(wall_r.get("right")), rim_y - _base_y)
	_build_strands()
	_build_tteok()
	_build_cheese()
	_build_eyes()
	_focus = Node3D.new()
	_focus.name = "CameraFocus"
	add_child(_focus)
	_focus.position = Vector3(_centre_x, _base_y + _height * 0.5, 0.0)
	_build_solid()
	set_rise(0.0)
	return true


func set_enabled(on: bool) -> void:
	enabled = on


## The point the camera holds on.
func focus() -> Node3D:
	return _focus


## The mass's top over the sauce, the pan's inner width and the centre x (tests, the arena).
func full_height() -> float:
	return _height


func centre_x() -> float:
	return _centre_x


## The pan's inner width: the width of the solid block (the sides he rolls into are `centre_x() +- inner_width() / 2`).
func inner_width() -> float:
	return _inner_width


func sauce_y() -> float:
	return _base_y


func pieces() -> Array[MeshInstance3D]:
	return _pieces


## The parts of one kind ("strand", "tteok", "cheese", "egg_white", "yolk").
func pieces_of(kind: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for piece: MeshInstance3D in _pieces:
		if String(piece.get_meta("kind")) == kind:
			out.append(piece)
	return out


## The solid block that blocks the pan (null before it is built).
func solid() -> StaticBody3D:
	return _solid


## 0 = nothing of it seen, 1 = all of it at full size: it grows up out of the sauce (the block follows).
func set_rise(u: float) -> void:
	rise = clampf(u, 0.0, 1.0)
	if _body == null:
		return
	var s: float = rise * rise * (3.0 - 2.0 * rise)
	var sag: float = 0.02 * sin(rise * TAU * 3.0) * (1.0 - rise)
	_body.scale = Vector3(lerpf(def.rise_start_width, 1.0, s) + sag, lerpf(def.rise_start_height, 1.0, s), 1.0)
	_body.visible = rise > 0.0
	var h: float = maxf(_height * _body.scale.y, 0.02)
	_shape.size = Vector3(_inner_width, h, _depth)
	_solid.position = Vector3(_centre_x, _base_y + h * 0.5, 0.0)
	_solid.collision_layer = Layers.WORLD if rise > 0.0 else 0
	_focus.position = Vector3(_centre_x, _base_y + _height * 0.5, 0.0)


# --- Building ---------------------------------------------------------------------------------------------

func _cm(cm: float) -> float:
	return cm * _m


func _build_core(outer_left: float, outer_right: float, rim_over_sauce: float) -> void:
	var half: float = _inner_width * 0.5
	var rz: float = _depth * def.depth_frac
	_lump("Body", Vector3.ZERO, Vector3(half, _height * def.body_height_frac, rz))
	var head_c: Vector3 = Vector3(half * def.head_offset_frac, 0.0, 0.0)
	_lump("Head", head_c, Vector3(half * def.head_width_frac, _height, rz))
	# The sag: a lip over each rim, hanging down its outer side.
	var over: float = _cm(def.overhang_cm)
	var sag: float = _cm(def.sag_cm)
	var left_x: float = (outer_left + over * 0.3) - _centre_x
	var right_x: float = (outer_right - over * 0.3) - _centre_x
	var wide: float = (outer_right - outer_left - _inner_width) * 0.5
	_lump("LipLeft", Vector3(left_x, rim_over_sauce - sag * 0.4, 0.0), Vector3(wide * 0.5 + over, sag, rz * 0.92))
	_lump("LipRight", Vector3(right_x, rim_over_sauce - sag * 0.4, 0.0), Vector3(wide * 0.5 + over, sag, rz * 0.92))
	_surfaces.append({"c": head_c, "r": Vector3(half * def.head_width_frac, _height, rz)})
	_surfaces.append({"c": Vector3.ZERO, "r": Vector3(half, _height * def.body_height_frac, rz)})


func _lump(lump_name: String, at: Vector3, radii: Vector3) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = lump_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	mesh.mesh = sphere
	mesh.material_override = PrologueSetScript.material(def.core_color)
	mesh.set_meta("kind", "core")
	_body.add_child(mesh)
	mesh.position = at
	mesh.scale = radii


## A point on the surface of one of the lumps, its outward normal, in the body's frame.
func _surface_point() -> Dictionary:
	var surface: Dictionary = _surfaces[_rng.randi_range(0, _surfaces.size() - 1)]
	var c: Vector3 = surface["c"]
	var r: Vector3 = surface["r"]
	var lon: float = _rng.randf_range(-1.35, 1.35)
	var lat: float = _rng.randf_range(0.12, PI * 0.5 - 0.02)
	var p: Vector3 = Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
	var n: Vector3 = Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()
	return {"p": c + p, "n": n}


## A piece lying on the surface at `p`, its long axis (capsule's Y) along a random direction in the tangent plane (or `along` when given).
func _lay(piece_name: String, kind: String, mesh: Mesh, color: Color, p: Vector3, n: Vector3, real_cm: Vector2, along: Vector3 = Vector3.ZERO, lift: float = 0.0) -> MeshInstance3D:
	var t: Vector3 = along
	if t == Vector3.ZERO:
		t = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	t = (t - n * t.dot(n))
	if t.length() < 0.001:
		t = n.cross(Vector3.RIGHT)
	t = t.normalized()
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.material_override = PrologueSetScript.material(color)
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	_body.add_child(piece)
	piece.basis = Basis(t.cross(n).normalized(), t, n)
	piece.position = p + n * lift
	_pieces.append(piece)
	return piece


func _capsule(length_m: float, diameter_m: float) -> CapsuleMesh:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = diameter_m * 0.5
	mesh.height = maxf(length_m, diameter_m)
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


func _build_strands() -> void:
	var mesh: CapsuleMesh = _capsule(_cm(def.strand_length_cm), _cm(def.strand_diameter_cm))
	for i: int in def.strand_count:
		var at: Dictionary = _surface_point()
		_lay("Strand_%d" % i, "strand", mesh, def.strand_color.darkened(_rng.randf_range(0.0, 0.12)), at["p"], at["n"], Vector2(def.strand_length_cm, def.strand_diameter_cm), Vector3.ZERO, _cm(def.strand_diameter_cm))


func _build_tteok() -> void:
	var mesh: CapsuleMesh = _capsule(_cm(def.tteok_length_cm), _cm(def.tteok_diameter_cm))
	for i: int in def.tteok_count:
		var at: Dictionary = _surface_point()
		_lay("Tteok_%d" % i, "tteok", mesh, def.tteok_color.darkened(_rng.randf_range(0.0, 0.1)), at["p"], at["n"], Vector2(def.tteok_length_cm, def.tteok_diameter_cm), Vector3.ZERO, _cm(def.tteok_diameter_cm) * 0.5)


## Melted cheese: flat tongues hanging down the front of the mass, from near the top.
func _build_cheese() -> void:
	var mesh: CapsuleMesh = _capsule(_cm(def.cheese_length_cm), _cm(def.cheese_width_cm))
	for i: int in def.cheese_count:
		var surface: Dictionary = _surfaces[i % _surfaces.size()]
		var c: Vector3 = surface["c"]
		var r: Vector3 = surface["r"]
		var lon: float = _rng.randf_range(-0.9, 0.9)
		var lat: float = _rng.randf_range(0.75, 1.15)
		var p: Vector3 = Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
		var n: Vector3 = Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()
		var length: float = _cm(def.cheese_length_cm)
		var piece: MeshInstance3D = _lay("Cheese_%d" % i, "cheese", mesh, def.cheese_color, c + p, n, Vector2(def.cheese_width_cm, def.cheese_length_cm), Vector3.DOWN, _cm(def.cheese_width_cm) * 0.25)
		piece.position += piece.basis.y * (length * 0.5) # the tongue hangs from its start point
		piece.scale = Vector3(1.0, 1.0, def.cheese_thickness_frac)


## Two eyes on the head, each half a boiled egg with its cut face out and the yolk showing. They are rounded and flat-faced enough to read as the cut face.
func _build_eyes() -> void:
	var head: Dictionary = _surfaces[0]
	var c: Vector3 = head["c"]
	var r: Vector3 = head["r"]
	var gap: float = _cm(def.eye_gap_cm)
	var y: float = r.y * def.eye_height_frac
	for side: int in 2:
		var dx: float = (-0.5 if side == 0 else 0.5) * gap
		var inside: float = 1.0 - (dx * dx) / (r.x * r.x) - (y * y) / (r.y * r.y)
		var z: float = r.z * sqrt(maxf(inside, 0.05))
		var at: Vector3 = Vector3(c.x + dx, y, z)
		var white: MeshInstance3D = _egg_part("EggWhite_%d" % side, "egg_white", def.egg_white_color, at, Vector3(_cm(def.egg_face_cm.x) * 0.5, _cm(def.egg_face_cm.y) * 0.5, _cm(def.egg_depth_cm) * 0.5), def.egg_face_cm)
		white.set_meta("real_depth_cm", def.egg_depth_cm)
		_egg_part("Yolk_%d" % side, "yolk", def.yolk_color, at + Vector3(0.0, 0.0, _cm(def.egg_depth_cm) * 0.35), Vector3(_cm(def.yolk_cm.x) * 0.5, _cm(def.yolk_cm.y) * 0.5, _cm(def.egg_depth_cm) * 0.5), def.yolk_cm)


func _egg_part(part_name: String, kind: String, color: Color, at: Vector3, radii: Vector3, real_cm: Vector2) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = part_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	piece.mesh = sphere
	piece.material_override = PrologueSetScript.material(color)
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	_body.add_child(piece)
	piece.position = at
	piece.scale = radii
	_pieces.append(piece)
	return piece


## The solid block over the pan's inside, as high as the mass is now (set_rise follows it). Nothing but a wall: no area, no damage.
func _build_solid() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = Layers.WORLD
	_solid.collision_mask = 0
	_shape = BoxShape3D.new()
	_shape.size = Vector3(_inner_width, 0.02, _depth)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	shape_node.shape = _shape
	_solid.add_child(shape_node)
	add_child(_solid)
