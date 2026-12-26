extends Node3D
## A bundle of noodles that can be posed along a curve (task 3d-2a; the lash's picture): `strand_count` strands, each a chain of cylinder segments along a cubic Bezier curve through four points,
## fanned out over `spread` at the tip, shifted in depth and wiggling, so every strand is bendy and curved, never a straight rod. Nothing here collides or hurts.

const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var strand_count: int = 9
var segments: int = 14
var wiggle_m: float = 0.35
var depth_m: float = 0.0
var diameter_m: float = 0.14

var _segments: Array[Array] = [] # per strand: Array[MeshInstance3D]
var _points: Array[PackedVector3Array] = []
var _phase: Array[float] = []
var _z: Array[float] = []


func build(count: int, seg_count: int, diameter: float, wiggle: float, depth_spread: float, color: Color) -> void:
	strand_count = maxi(count, 1)
	segments = maxi(seg_count, 2)
	diameter_m = diameter
	wiggle_m = wiggle
	depth_m = depth_spread
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = diameter * 0.5
	mesh.bottom_radius = diameter * 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 1
	for i: int in strand_count:
		var list: Array[MeshInstance3D] = []
		var tone: float = fmod(float(i) * 0.37, 1.0)
		var material: StandardMaterial3D = PrologueSetScript.material(color.darkened(0.12 * tone))
		for k: int in segments:
			var piece: MeshInstance3D = MeshInstance3D.new()
			piece.name = "Strand_%d_%d" % [i, k]
			piece.mesh = mesh
			piece.material_override = material
			add_child(piece)
			list.append(piece)
		_segments.append(list)
		_points.append(PackedVector3Array())
		_phase.append(float(i) * 1.7)
		_z.append((fmod(float(i) * 0.61, 1.0) - 0.5) * depth_spread)


## Poses every strand along the curve p0..p3, fanned `spread` wide by its end (a fraction `fan` of the full fan: 0 = one rope).
func pose(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, spread: float, fan: float = 1.0) -> void:
	for i: int in strand_count:
		var across: float = (float(i) / float(maxi(strand_count - 1, 1)) - 0.5) * spread * fan
		var pts: PackedVector3Array = PackedVector3Array()
		for k: int in segments + 1:
			var u: float = float(k) / float(segments)
			var at: Vector3 = _bezier(p0, p1, p2, p3, u)
			var tangent: Vector3 = _tangent(p0, p1, p2, p3, u)
			var normal: Vector2 = Vector2(-tangent.y, tangent.x).normalized()
			var bend: float = sin(u * TAU * 1.5 + _phase[i]) * wiggle_m * sin(u * PI)
			var off: float = across * u + bend
			pts.append(Vector3(at.x + normal.x * off, at.y + normal.y * off, _z[i] * u))
		_points[i] = pts
		var list: Array = _segments[i]
		for k: int in segments:
			_place(list[k] as MeshInstance3D, pts[k], pts[k + 1])


## One strand's points, base to tip (local coordinates).
func strand_points(i: int) -> PackedVector3Array:
	return _points[i]


func strand_total() -> int:
	return strand_count


## How far the strand's middle points lie from the straight line between its two ends (m): a rod is 0.
func bend_of(i: int) -> float:
	var pts: PackedVector3Array = _points[i]
	if pts.size() < 3:
		return 0.0
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[pts.size() - 1]
	var line: Vector3 = b - a
	var worst: float = 0.0
	for k: int in range(1, pts.size() - 1):
		var d: float = pts[k].distance_to(Geometry3D.get_closest_point_to_segment(pts[k], a, b)) if line.length() > 0.0001 else pts[k].distance_to(a)
		worst = maxf(worst, d)
	return worst


func _place(piece: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var dir: Vector3 = to - from
	var length: float = dir.length()
	if length < 0.0001:
		piece.scale = Vector3.ZERO
		return
	var y: Vector3 = dir / length
	var x: Vector3 = y.cross(Vector3(0.0, 0.0, 1.0))
	if x.length() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	var z: Vector3 = x.cross(y).normalized()
	piece.transform = Transform3D(Basis(x, y * length * 1.06, z), (from + to) * 0.5)


static func _bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var v: float = 1.0 - u
	return p0 * (v * v * v) + p1 * (3.0 * v * v * u) + p2 * (3.0 * v * u * u) + p3 * (u * u * u)


static func _tangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var v: float = 1.0 - u
	var t: Vector3 = (p1 - p0) * (3.0 * v * v) + (p2 - p1) * (6.0 * v * u) + (p3 - p2) * (3.0 * u * u)
	return t if t.length() > 0.0001 else Vector3.DOWN
