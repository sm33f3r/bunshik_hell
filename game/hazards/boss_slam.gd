extends "res://hazards/boss_attack_runner.gd"
## The egg stare slam's runner (task 3d-2b; BossSlamDef). Telegraph: both egg eyes glow and a shadow on the surface under him follows him; `lock_before_impact_s` before the impact the spot is locked and the
## shadow stops. Active: the upper mass stretches out of the pan in an arch and slams the spot in `active_s`; where it lands it hurts what is in `hit_width_m` (once), knocking him away from the pan.
## Recovery: it lies there harmless for `lie_s`, then pulls back into the pan; the eyes stop glowing when it lands. Nothing of the boss's own collider changes: the stretch is a picture and a zone.
## Cut short (he rolled into the boss), the stretch, the shadow and the glow all go.

const SlamDefScript := preload("res://hazards/boss_slam_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The side he is on (-1 / +1), the spot (x, and the top of the surface there), and whether it is locked or has landed.
var side: float = 1.0
var locked_x: float = 0.0
var locked_top: float = 0.0
var locked: bool = false
var landed: bool = false

var _d: SlamDefScript
var _shadow: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null
var _parts: Array[MeshInstance3D] = []
var _origin: Vector3 = Vector3.ZERO
var _reach: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as SlamDefScript


func shadow() -> MeshInstance3D:
	return _shadow


## The stretch's pieces (tests), and how far out it is now (0 = in the pan, 1 = on the spot).
func parts() -> Array[MeshInstance3D]:
	return _parts


func reach() -> float:
	return _reach


func zone() -> Rect2:
	return Rect2(locked_x - _d.hit_width_m * 0.5, locked_top, _d.hit_width_m, _d.hit_height_m)


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var dx: float = (body.global_position.x - ctx.boss.centre_x()) if body != null else 1.0
	side = -1.0 if dx < 0.0 else 1.0
	locked = false
	landed = false
	_reach = 0.0
	ctx.boss.set_eyes_glow(true, _d.glow_color, _d.glow_energy)
	_shadow = MeshInstance3D.new()
	_shadow.name = "SlamShadow"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 24
	_shadow.mesh = disc
	_shadow_mat = PrologueSetScript.material(_d.shadow_color)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.material_override = _shadow_mat
	_shadow.scale = Vector3(_d.hit_width_m * 0.5, _d.shadow_height_m, ctx.depth * 0.4)
	add_child(_shadow)
	_follow_him()
	for i: int in _d.segments:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = "Arm_%d" % i
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 14
		sphere.rings = 7
		part.mesh = sphere
		part.material_override = PrologueSetScript.material(_d.arm_color)
		part.visible = false
		add_child(part)
		_parts.append(part)
	_set_origin()


func _set_origin() -> void:
	var half: float = ctx.boss.inner_width() * 0.5
	_origin = Vector3(ctx.boss.centre_x() + side * half * _d.origin_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * 0.8, 0.0)


## The shadow goes under him: the surface he stands on (or would land on). A blind boss puts it on a spot at least `blind_min_distance_m` from him instead, and the slam lands there.
func _follow_him() -> void:
	var body: Node3D = ctx.player()
	if body == null:
		return
	var feet: float = body.global_position.y - ctx.half_height(body)
	var top: float = feet if bool(body.get("grounded")) else ctx.surface_at(body.global_position.x, feet)
	locked_x = aim_x(body.global_position.x)
	if locked_x != body.global_position.x:
		top = ctx.floor_at(locked_x)
	locked_top = top
	_shadow.position = Vector3(locked_x, locked_top + _d.shadow_height_m * 0.5, 0.0)


func step_telegraph(t: float, _delta: float) -> void:
	var lock_at: float = _d.telegraph_s + _d.active_s - _d.lock_before_impact_s
	if t >= lock_at:
		locked = true
	else:
		_follow_him()
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	_shadow_mat.albedo_color.a = _d.shadow_color.a * (0.5 + 0.5 * u)


## The spot is locked by now (a very short telegraph); the stretch starts.
func begin_active() -> void:
	locked = true
	var now: float = -1.0 if locked_x < ctx.boss.centre_x() else 1.0
	if now != side:
		side = now
		_set_origin()
	_pose(0.0)


func step_active(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.active_s, 0.01), 0.0, 1.0)
	_pose(u * u)
	if u >= 1.0 and not landed:
		landed = true
		_shadow.visible = false # the stretch covers the spot now
		_try_hit() # the hit is the landing: whoever is in the zone then
		ctx.boss.set_eyes_glow(false)


func _try_hit() -> void:
	var body: Node3D = ctx.player()
	if body == null:
		return
	if absf(body.global_position.x - locked_x) > _d.hit_width_m * 0.5:
		return
	var feet: float = body.global_position.y - ctx.half_height(body)
	var head: float = body.global_position.y + ctx.half_height(body)
	if feet >= locked_top + _d.hit_height_m or head <= locked_top:
		return
	ctx.hurt(_d.damage, ctx.boss.centre_x()) # away from the pan: the hurt's own knockback


func begin_recovery() -> void:
	_pose(1.0)


func step_recovery(t: float, _delta: float) -> void:
	var slide: float = maxf(_d.recovery_s - _d.lie_s, 0.01)
	if t <= _d.lie_s:
		return
	var u: float = clampf((t - _d.lie_s) / slide, 0.0, 1.0)
	_pose(1.0 - u * u * (3.0 - 2.0 * u))
	if u >= 1.0:
		for part: MeshInstance3D in _parts:
			part.visible = false


## The stretch out to `e` (0..1) of its way along the arch from the mass to the spot: round parts that thin toward the tip.
func _pose(e: float) -> void:
	_reach = e
	var tip: Vector3 = Vector3(locked_x, locked_top + _d.arm_tip_width_m * 0.4, 0.0)
	var peak: Vector3 = Vector3((_origin.x + tip.x) * 0.5, maxf(_origin.y, tip.y) + _d.arch_rise_m, 0.0)
	var n: int = _parts.size()
	for i: int in n:
		var s: float = (float(i) / float(maxi(n - 1, 1))) * e
		var a: Vector3 = _origin.lerp(peak, s)
		var b: Vector3 = peak.lerp(tip, s)
		var p: Vector3 = a.lerp(b, s)
		var width: float = lerpf(_d.arm_base_width_m, _d.arm_tip_width_m, float(i) / float(maxi(n - 1, 1))) * 0.5
		_parts[i].visible = e > 0.01
		_parts[i].position = p
		_parts[i].scale = Vector3(width, width, ctx.depth * 0.3)


## Cut short or finished: the eyes stop glowing (the shadow and the stretch are this node's children and go with it).
func cancel() -> void:
	if ctx != null and is_instance_valid(ctx.boss):
		ctx.boss.set_eyes_glow(false)
