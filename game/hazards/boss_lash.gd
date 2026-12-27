extends "res://hazards/boss_attack_runner.gd"
## The noodle lash's runner (task 3d-2a; BossLashDef). Telegraph: a thick bundle of noodles rises from the mass on his side and coils back, with a puff of steam. As it ends his x is locked.
## Active: the bundle whips down onto that spot in `active_s` and hurts what is in `hit_width_m` as it lands (once). Recovery: it lies there harmless for `lie_s`, then slides back into the mass.
## The picture is the BossNoodleBundle (curved strands); the hit is a zone at the locked spot, not the picture.

const LashDefScript := preload("res://hazards/boss_lash_def.gd")
const BundleScript := preload("res://hazards/boss_noodle_bundle.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The side the bundle rises on (-1 / +1), where he was locked (x, and the surface's top there).
var side: float = 1.0
var locked_x: float = 0.0
var locked_top: float = 0.0
var locked: bool = false
## The bundle has landed on the spot.
var landed: bool = false

var _bundle: BundleScript = null
var _puff: MeshInstance3D = null
var _origin: Vector3 = Vector3.ZERO
var _p: Array[Vector3] = [] # the pose shown now
var _spread: float = 0.0
var _fan: float = 0.0


var _d: LashDefScript


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as LashDefScript


func bundle() -> BundleScript:
	return _bundle


func puff() -> MeshInstance3D:
	return _puff


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var dx: float = (body.global_position.x - ctx.boss.centre_x()) if body != null else 1.0
	side = -1.0 if dx < 0.0 else 1.0
	locked = false
	landed = false
	_bundle = BundleScript.new()
	_bundle.name = "Bundle"
	add_child(_bundle)
	_bundle.build(_d.strand_count, _d.segments, _d.strand_diameter_cm * ctx.m, _d.wiggle_m,
		ctx.depth * _d.depth_spread_frac, ctx.boss_def.strand_color)
	_puff = MeshInstance3D.new()
	_puff.name = "Puff"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	_puff.mesh = sphere
	var material: StandardMaterial3D = PrologueSetScript.material(_d.puff_color)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff.material_override = material
	add_child(_puff)
	_set_origin()
	_pose_coil(0.0)


func _set_origin() -> void:
	var half: float = ctx.boss.inner_width() * 0.5
	_origin = Vector3(ctx.boss.centre_x() + side * half * _d.origin_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * 0.85, 0.0)


## The pose at the top of the coil: rises, then curls back toward the mass's middle.
func _coil_pose() -> Array[Vector3]:
	var rise: float = _d.coil_rise_m
	var back: float = _d.coil_back_m
	var o: Vector3 = _origin
	return [o, o + Vector3(0.0, rise * 0.9, 0.0), o + Vector3(-side * back * 0.8, rise * 1.3, 0.0), o + Vector3(-side * back * 1.1, rise * 0.6, 0.0)]


## The pose with the tip on the locked spot.
func _whip_pose() -> Array[Vector3]:
	var rise: float = _d.coil_rise_m
	var o: Vector3 = _origin
	var tip: Vector3 = Vector3(locked_x, locked_top, 0.0)
	return [o, o + Vector3((tip.x - o.x) * 0.2, rise * 1.1, 0.0), tip + Vector3((o.x - tip.x) * 0.08, rise * 0.45, 0.0), tip]


## Shows the bundle blended u (0..1) from rest (a short rope in the mass) toward the coil.
func _pose_coil(u: float) -> void:
	var rest: Array[Vector3] = [_origin, _origin + Vector3(0.0, 0.2, 0.0), _origin + Vector3(0.0, 0.4, 0.0), _origin + Vector3(0.0, 0.6, 0.0)]
	_show(_blend(rest, _coil_pose(), u), _d.hit_width_m, 0.35 * u)


func _show(points: Array[Vector3], spread: float, fan: float) -> void:
	_p = points
	_spread = spread
	_fan = fan
	_bundle.pose(points[0], points[1], points[2], points[3], spread, fan)


static func _blend(a: Array[Vector3], b: Array[Vector3], u: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in 4:
		out.append(a[i].lerp(b[i], u))
	return out


func step_telegraph(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	_pose_coil(u * u * (3.0 - 2.0 * u))
	var coil: Array[Vector3] = _coil_pose()
	_puff.position = coil[2] + Vector3(0.0, 0.8, 0.0)
	_puff.scale = Vector3.ONE * _d.puff_radius_m * (0.4 + 0.6 * u)
	(_puff.material_override as StandardMaterial3D).albedo_color.a = _d.puff_color.a * (1.0 - 0.5 * u)


## His x is locked here, as the telegraph ends (a blind boss locks a spot at least `blind_min_distance_m` from him instead).
func begin_active() -> void:
	var body: Node3D = ctx.player()
	if body != null:
		locked_x = aim_x(body.global_position.x)
		var feet: float = body.global_position.y - ctx.half_height(body)
		locked_top = feet if bool(body.get("grounded")) else ctx.surface_at(locked_x, feet)
		if locked_x != body.global_position.x:
			locked_top = ctx.floor_at(locked_x)
	else:
		locked_x = _origin.x
		locked_top = float(ctx.counter.get("top"))
	locked = true
	var now: float = -1.0 if locked_x < ctx.boss.centre_x() else 1.0
	if now != side:
		side = now # he crossed to the other side of the pan during the warning: the bundle comes from that side
		_set_origin()
	_puff.visible = false


func step_active(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.active_s, 0.01), 0.0, 1.0)
	var e: float = u * u
	_show(_blend(_coil_pose(), _whip_pose(), e), _d.hit_width_m, 0.35 + 0.65 * e)
	if u >= 1.0 and not landed:
		landed = true
		_try_hit() # the hit is the landing: whoever is in the zone then (not a roll that has crossed it already)


func _try_hit() -> void:
	var body: Node3D = ctx.player()
	if body == null:
		return
	if absf(body.global_position.x - locked_x) > _d.hit_width_m * 0.5: # his middle is in the 1.5 m of noodles where they land
		return
	var feet: float = body.global_position.y - ctx.half_height(body)
	var head: float = body.global_position.y + ctx.half_height(body)
	if feet >= locked_top + _d.hit_height_m or head <= locked_top:
		return
	ctx.hurt(_d.damage, locked_x)


## Where the zone is: the spot's x range and the heights it reaches (tests).
func zone() -> Rect2:
	var w: float = _d.hit_width_m
	return Rect2(locked_x - w * 0.5, locked_top, w, _d.hit_height_m)


func begin_recovery() -> void:
	_show(_whip_pose(), _d.hit_width_m, 1.0)


func step_recovery(t: float, _delta: float) -> void:
	var lie: float = _d.lie_s
	if t <= lie:
		return
	var slide: float = maxf(_d.recovery_s - lie, 0.01)
	var u: float = clampf((t - lie) / slide, 0.0, 1.0)
	var rest: Array[Vector3] = [_origin, _origin + Vector3(0.0, 0.2, 0.0), _origin + Vector3(0.0, 0.4, 0.0), _origin + Vector3(0.0, 0.6, 0.0)]
	# It slides back along the ground first (the tip drags toward the mass), then sinks into it.
	var whip: Array[Vector3] = _whip_pose()
	var dragged: Array[Vector3] = [whip[0], whip[1].lerp(_origin + Vector3(0.0, 1.0, 0.0), 0.5), whip[2].lerp(Vector3(_origin.x + side * 1.0, locked_top, 0.0), 0.7), Vector3(lerpf(locked_x, _origin.x, 0.8), locked_top, 0.0)]
	var pose: Array[Vector3] = _blend(whip, dragged, minf(u * 2.0, 1.0)) if u < 0.5 else _blend(dragged, rest, (u - 0.5) * 2.0)
	_show(pose, _d.hit_width_m, 1.0 - u)
	_bundle.visible = u < 1.0


## Where the tip of the bundle is now (tests).
func tip() -> Vector3:
	return _p[3] if _p.size() == 4 else Vector3.INF


func bundle_visible() -> bool:
	return _bundle != null and _bundle.visible
