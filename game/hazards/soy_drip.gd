extends Node3D
## The slow drip of dark 간장 from the hidden shelf onto the spice shelf (task 3d-3b; data: SoyDripDef, data/arena/soy_drip.tres): a clue that something stands up there, seen from the counter. A picture
## only: nothing here collides, hurts or sticks to him. A stain stays where the drops land. Built with the arena, anew with every life (a death rebuilds the arena); `set_enabled(false)` holds it still.

const DefScript := preload("res://hazards/soy_drip_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## How many drops have left, and how many have landed.
var drops_made: int = 0
var drops_landed: int = 0

var _x: float = 0.0
var _from_y: float = 0.0
var _to_y: float = 0.0
var _m: float = 0.1745
var _clock: float = 0.0
var _drop: MeshInstance3D = null
var _fall_t: float = 0.0
var _splash: MeshInstance3D = null
var _splash_t: float = 0.0
var _stain: MeshInstance3D = null


## `underside_x` / `underside_y`: where on the hidden shelf's underside the drop leaves (x of the shelf's left end and its length are `shelf_left`, `shelf_length`); `land_y`: the spice shelf's top.
func build(drip_def: DefScript, shelf_left: float, shelf_length: float, underside_y: float, land_y: float, m_per_cm: float) -> bool:
	def = drip_def
	if def == null or underside_y <= land_y:
		return false
	_m = m_per_cm
	_x = shelf_left + shelf_length * def.x_fraction
	_from_y = underside_y
	_to_y = land_y
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("soy_drip")
	_clock = def.period_s * 0.5 # the first drop comes soon after he sees the shelf
	return true


func set_enabled(on: bool) -> void:
	enabled = on


## The x it falls at, and whether a drop is in the air or a splash shows (the tests).
func fall_x() -> float:
	return _x


func has_drop() -> bool:
	return _drop != null and is_instance_valid(_drop)


func has_stain() -> bool:
	return _stain != null and is_instance_valid(_stain)


func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	_clock += delta
	if _drop == null and _clock >= def.period_s:
		_clock = 0.0
		_release()
	if _drop != null:
		_fall_t += delta
		var y: float = _from_y - 0.5 * def.gravity * _fall_t * _fall_t
		if y <= _to_y:
			_land()
		else:
			_drop.global_position = Vector3(_x, y, 0.0)
	if _splash != null:
		_splash_t += delta
		var u: float = clampf(_splash_t / maxf(def.splash_s, 0.01), 0.0, 1.0)
		_splash.scale = Vector3(lerpf(1.0, def.splash_scale, u), 1.0, lerpf(1.0, def.splash_scale, u))
		var mat: StandardMaterial3D = _splash.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(def.color.r, def.color.g, def.color.b, 1.0 - u)
		if u >= 1.0:
			_splash.queue_free()
			_splash = null


func _release() -> void:
	drops_made += 1
	_fall_t = 0.0
	var radius: float = def.drop_cm * _m * 0.5
	_drop = MeshInstance3D.new()
	_drop.name = "SoyDrop"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.4
	sphere.radial_segments = 10
	sphere.rings = 5
	_drop.mesh = sphere
	_drop.material_override = PrologueSetScript.material(def.color)
	add_child(_drop)
	_drop.global_position = Vector3(_x, _from_y, 0.0)


func _land() -> void:
	drops_landed += 1
	if is_instance_valid(_drop):
		_drop.queue_free()
	_drop = null
	var radius: float = def.drop_cm * _m * 0.5
	if _stain == null:
		_stain = _flat("SoyStain", def.stain_cm * _m * 0.5)
		_stain.global_position = Vector3(_x, _to_y + 0.01, 0.0)
	if _splash != null:
		_splash.queue_free()
	_splash = _flat("SoySplash", radius * 1.5)
	_splash.material_override = PrologueSetScript.material(def.color)
	(_splash.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash.global_position = Vector3(_x, _to_y + 0.02, 0.0)
	_splash_t = 0.0


func _flat(piece_name: String, radius: float) -> MeshInstance3D:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = piece_name
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 14
	mesh.mesh = disc
	mesh.material_override = PrologueSetScript.material(def.color)
	add_child(mesh)
	return mesh
