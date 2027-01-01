extends "res://hazards/boss_attack_runner.gd"
## The rice cake sling's runner (task 3d-5c; BossTteokSlingDef). Telegraph: two thick cheese strands stretch out of the mass on his side into a slingshot, a rice cake pulled back in it; the sling points at him and follows him
## until its aim locks `lock_before_s` before the first shot (a blind boss points it at a spot: `aim_x`). Active: `count` shots `interval_s` apart, each with its own lock (the aim follows him again after a shot
## and locks `lock_before_s` before the next), each rice cake flying flat and fast at the locked point (the pool, BossSpat: `launch_flat`, it then lands as every spat rice cake does and outlives this attack). Recovery:
## the strands let go. Cut short: the rice cake still in the air are dropped (this node's strands are its children and go with it).

const SlingDefScript := preload("res://hazards/boss_tteok_sling_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The side of the mass he is on (-1 / +1), the shots that have left, the locks made, the point the aim is locked at (INF before the first lock) and whether the aim is locked now.
var side: float = 1.0
var fired: int = 0
var locks: int = 0
var lock_point: Vector3 = Vector3.INF
var locked: bool = false

var _d: SlingDefScript
var _id: int = 0
var _pieces: Array[MeshInstance3D] = [] # two arms, two bands
var _loaded: MeshInstance3D = null
var _aim: Vector3 = Vector3.ZERO
var _pull: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as SlingDefScript
	_id = get_instance_id()


func loaded_node() -> MeshInstance3D:
	return _loaded


func strand_nodes() -> Array[MeshInstance3D]:
	return _pieces


## Where the sling is anchored on the mass (on his side).
func origin() -> Vector3:
	var half: float = ctx.boss.inner_width() * 0.5
	return Vector3(ctx.boss.centre_x() + side * half * _d.anchor_out_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * _d.anchor_height_frac, 0.0)


## Where he is (his middle), or the spot a blind boss aims at (on the fight level, at least `blind_min_distance_m` from him).
func _aim_point(fresh: bool = false) -> Vector3:
	var body: Node3D = ctx.player()
	if body == null:
		return origin()
	var x: float = aim_x(body.global_position.x, fresh)
	if x == body.global_position.x:
		return body.global_position
	return Vector3(x, ctx.floor_at(x) + ctx.half_height(body), body.global_position.z)


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var dx: float = (body.global_position.x - ctx.boss.centre_x()) if body != null else 1.0
	side = -1.0 if dx < 0.0 else 1.0
	fired = 0
	locks = 0
	lock_point = Vector3.INF
	locked = false
	_pull = 0.0
	_build()
	_aim = _aim_point()
	_pose()


func step_telegraph(t: float, _delta: float) -> void:
	var lock_at: float = maxf(_d.telegraph_s - _d.lock_before_s, 0.0)
	if t >= lock_at:
		if not locked:
			_lock(false)
	else:
		_aim = _aim_point()
	_pull = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	_pull = _pull * _pull * (3.0 - 2.0 * _pull)
	_pose()


func begin_active() -> void:
	if not locked:
		_lock(false)


func step_active(t: float, _delta: float) -> void:
	if not locked:
		_aim = _aim_point() # (after a shot the aim follows him again until the next lock)
	while fired < _d.count:
		var due: float = float(fired) * _d.interval_s
		if not locked and t >= due - _d.lock_before_s:
			_lock(true)
		if t < due:
			break
		_fire()
	if fired > 0 and fired < _d.count:
		_pull = clampf((t - float(fired - 1) * _d.interval_s) / maxf(_d.interval_s, 0.01), 0.0, 1.0)
	_pose()


func active_done() -> bool:
	return fired >= _d.count and (ctx.spat == null or not is_instance_valid(ctx.spat) or int(ctx.spat.call("flying_count", _id)) == 0)


func step_recovery(_t: float, _delta: float) -> void:
	_pull = 0.0
	_pose()


## The aim locks now: the point where he is (a blind boss: a new spot).
func _lock(fresh: bool) -> void:
	_aim = _aim_point(fresh)
	lock_point = _aim
	locks += 1
	locked = true


func _fire() -> void:
	if lock_point == Vector3.INF:
		_lock(true)
	var from: Vector3 = _pouch()
	if ctx.spat != null and is_instance_valid(ctx.spat):
		ctx.spat.call("launch_flat", ctx, _d, from, lock_point, _id)
	fired += 1
	locked = false # (the aim follows him again until the next lock)
	_pull = 0.0


## Cut short or finished: the rice cake still in the air from this attack are dropped (what lies on the counter stays).
func cancel() -> void:
	if ctx != null and ctx.spat != null and is_instance_valid(ctx.spat):
		ctx.spat.call("drop_flying", _id)


# --- The picture (gray box) ----------------------------------------------------------------------------------------

func _dir() -> Vector3:
	var to: Vector3 = (lock_point if locked and lock_point != Vector3.INF else _aim) - origin()
	return to.normalized() if to.length() > 0.01 else Vector3(side, 0.0, 0.0)


func _tips() -> Array[Vector3]:
	var dir: Vector3 = _dir()
	var perp: Vector3 = Vector3(-dir.y, dir.x, 0.0)
	var mid: Vector3 = origin() + dir * _d.fork_out_m
	return [mid + perp * _d.fork_spread_m * 0.5, mid - perp * _d.fork_spread_m * 0.5]


## The rice cake in the sling: the fork's middle, pulled back toward the mass as the strands stretch.
func _pouch() -> Vector3:
	var dir: Vector3 = _dir()
	return origin() + dir * (_d.fork_out_m - _d.pull_back_m * _pull)


func _pose() -> void:
	if _pieces.is_empty():
		return
	var from: Vector3 = origin()
	var tips: Array[Vector3] = _tips()
	var pouch: Vector3 = _pouch()
	var thick: float = _d.strand_thick_cm * ctx.m
	_bar(_pieces[0], from, tips[0], thick)
	_bar(_pieces[1], from, tips[1], thick)
	_bar(_pieces[2], tips[0], pouch, thick)
	_bar(_pieces[3], tips[1], pouch, thick)
	var dir: Vector3 = _dir()
	_loaded.visible = fired < _d.count
	_loaded.global_position = pouch
	_loaded.rotation = Vector3(0.0, 0.0, atan2(dir.y, dir.x) - PI * 0.5)


func _bar(piece: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var span: Vector3 = b - a
	var length: float = maxf(span.length(), 0.001)
	var up: Vector3 = span / length
	var across: Vector3 = Vector3(up.y, -up.x, 0.0)
	across = across.normalized() if across.length() > 0.001 else Vector3.RIGHT
	piece.visible = true
	piece.global_transform = Transform3D(Basis(across * thick, up * length, Vector3.BACK * thick), (a + b) * 0.5)


func _build() -> void:
	if not _pieces.is_empty():
		return
	var mat: StandardMaterial3D = PrologueSetScript.material(_d.strand_color)
	mat.roughness = 0.2
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	cylinder.rings = 1
	for i: int in 4:
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.name = "SlingStrand_%d" % i
		piece.mesh = cylinder
		piece.material_override = mat
		piece.set_meta("kind", "cheese_sling_strand")
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.visible = false
		add_child(piece)
		_pieces.append(piece)
	_loaded = MeshInstance3D.new()
	_loaded.name = "SlingTteok"
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = _d.tteok_diameter_cm * ctx.m * 0.5
	capsule.height = _d.tteok_length_cm * ctx.m
	capsule.radial_segments = 10
	capsule.rings = 4
	_loaded.mesh = capsule
	_loaded.material_override = PrologueSetScript.material(_d.hot_color)
	_loaded.set_meta("kind", "cheese_sling_tteok")
	_loaded.set_meta("real_cm", Vector2(_d.tteok_length_cm, _d.tteok_diameter_cm))
	add_child(_loaded)
