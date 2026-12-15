extends Resource
## One picture box of the manager's loft (ManagerLoftDef.pieces), as data: a piece of the office, of the folding screen and the sofa, of
## the two people hidden behind it, of the clothes and shoes on the floor. Nothing here is a collider: every piece stands behind the
## character lane. All sizes are REAL centimetres (the loft multiplies them by the world scale) 🔍; every number is 🟡 (gray box).

@export var id: String = ""
## What it is, for the staging checks: "wall", "furniture", "clutter", "screen", "sofa", "head", "torso", "arm", "thigh", "shin", "foot",
## "shoe", "clothes".
@export var tag: String = ""
## Who it belongs to ("manager", "employee" or "").
@export var owner: String = ""
## Length (x), height (y) and depth (z).
@export var size_cm: Vector3 = Vector3(10.0, 10.0, 10.0)
## Its centre: x from the loft floor's left edge, y over the loft floor's top, z BEHIND the back edge of the character lane.
@export var pos_cm: Vector3 = Vector3.ZERO
@export var color: Color = Color(0.5, 0.5, 0.5, 1)
## Turned about the vertical axis, and tilted about the camera's axis (+ = counter-clockwise as seen from the camera).
@export var yaw_deg: float = 0.0
@export var roll_deg: float = 0.0
## It moves with the rocking (the sofa, the two people, their legs, the clothes on them).
@export var rocks: bool = false
## While rocking it also swings by up to this many degrees about `pivot_cm` (a leg about its hip); 0 = it does not.
@export var swing_deg: float = 0.0
@export var pivot_cm: Vector3 = Vector3.ZERO


## Half of the box's size along each world axis once turned (real cm).
func half_extents_cm() -> Vector3:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(roll_deg))
	var h: Vector3 = size_cm * 0.5
	return Vector3(
		absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z,
		absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z,
		absf(b.x.z) * h.x + absf(b.y.z) * h.y + absf(b.z.z) * h.z)


## Its extent along x (left, right), y (bottom, top) and z (front, back; z behind the lane's back edge), real cm.
func x_range() -> Vector2:
	var e: Vector3 = half_extents_cm()
	return Vector2(pos_cm.x - e.x, pos_cm.x + e.x)


func y_range() -> Vector2:
	var e: Vector3 = half_extents_cm()
	return Vector2(pos_cm.y - e.y, pos_cm.y + e.y)


func z_range() -> Vector2:
	var e: Vector3 = half_extents_cm()
	return Vector2(pos_cm.z - e.z, pos_cm.z + e.z)
