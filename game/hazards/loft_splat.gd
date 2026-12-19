extends Node3D
## One splat of the creamy fluid the manager's desk shakes loose (task 3c-iii-a2-7): a drop that falls onto a surface of the loft and lies
## there, flat, translucent, and fades over its life. While it lies and is slippery (data) a Ddeok standing on it keeps `apply_slip` on, like the
## K2 시금치 patch. A picture and a slippery spot, no collider, no damage; the rat knows nothing of it. Built and aged by ManagerLoft (`step`),
## so it stands still with it (paused, or `set_enabled(false)`). Group "loft_splats". Data: ManagerLoftDef (splat_*).

const DefScript := preload("res://hazards/manager_loft_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## The surface's top and the middle and width of the splat (world metres).
var top_y: float = 0.0
var centre_x: float = 0.0
var width_m: float = 0.0
## Seconds since it started to fall, and since it landed.
var age: float = 0.0
var landed_age: float = 0.0
var landed: bool = false

var _drop: MeshInstance3D
var _flat: MeshInstance3D
var _flat_mat: StandardMaterial3D
var _height_m: float = 0.0
var _evict_end: float = -1.0
var _evict_from: float = 1.0
var _evict_fade: float = 0.0


func _ready() -> void:
	add_to_group("loft_splats")


## Sets the splat up: `p_local` is its landing spot in its parent's space (the surface's top at the splat's middle).
func setup(p_def: DefScript, p_local: Vector3, world_x: float, world_top: float, p_width_m: float, p_depth_m: float, m_per_cm: float) -> void:
	def = p_def
	add_to_group("loft_splats")
	position = p_local
	centre_x = world_x
	top_y = world_top
	width_m = p_width_m
	_height_m = def.splat_drop_height_cm * m_per_cm
	var thick: float = maxf(def.splat_thickness_cm * m_per_cm, 0.01)
	var color: Color = def.splat_color
	_flat = SetScript.add_mesh(self, "Splat", SetScript.box_mesh(Vector3(p_width_m, thick, p_depth_m)), color, Vector3(0.0, thick * 0.5 + 0.01, 0.0))
	_flat_mat = _flat.material_override as StandardMaterial3D
	if _flat_mat != null:
		_flat_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flat.visible = false
	var size: float = maxf(def.splat_width_cm_min * 0.3 * m_per_cm, 0.05)
	_drop = SetScript.add_mesh(self, "Drop", SetScript.box_mesh(Vector3.ONE * size), color, Vector3(0.0, _height_m, 0.0))
	var drop_mat: StandardMaterial3D = _drop.material_override as StandardMaterial3D
	if drop_mat != null:
		drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func set_enabled(on: bool) -> void:
	enabled = on


## 1 = fresh, 0 = gone: it fades evenly over the splat life from the moment it lands (sooner when it was the oldest of too many).
func fade() -> float:
	if not landed:
		return 1.0
	var f: float = clampf(1.0 - landed_age / maxf(def.splat_life_s, 0.001), 0.0, 1.0)
	if _evict_end >= 0.0:
		f = minf(f, _evict_from * clampf((_evict_end - landed_age) / maxf(_evict_fade, 0.001), 0.0, 1.0))
	return f


func alpha() -> float:
	return def.splat_color.a * fade() if landed else 0.0


func is_gone() -> bool:
	return landed and fade() <= 0.0


## The oldest of too many: it fades out over the data's evict time instead of its whole life.
func evict() -> void:
	if _evict_end >= 0.0 or not landed:
		return
	_evict_from = fade()
	_evict_fade = def.splat_evict_fade_s
	_evict_end = landed_age + _evict_fade


func is_evicting() -> bool:
	return _evict_end >= 0.0


## True while it makes the floor slippery under a Ddeok whose feet are at `x` (world metres, half a body width counted by the caller).
func slippery_at(x: float, feet_y: float, reach_m: float, window_m: float) -> bool:
	return def.splat_slippery and landed and not is_gone() and absf(x - centre_x) <= width_m * 0.5 + reach_m and absf(feet_y - top_y) <= window_m


func step(delta: float) -> void:
	if def == null or not enabled:
		return
	age += delta
	if not landed:
		var t: float = clampf(age / maxf(def.splat_fall_s, 0.001), 0.0, 1.0)
		_drop.position.y = _height_m * (1.0 - t * t)
		if t >= 1.0:
			landed = true
			_drop.visible = false
			_flat.visible = true
		return
	landed_age += delta
	if _flat_mat != null:
		var c: Color = _flat_mat.albedo_color
		c.a = alpha()
		_flat_mat.albedo_color = c
