extends "res://hazards/boss_attack_runner.gd"
## The 떡 spit's runner (task 3d-2b; BossSpitDef). Telegraph: the mass bulges on his side. Active: `count` rice cakes leave the bulge `interval_s` apart, each aimed at where he is as it leaves (the pool,
## BossSpat, flies them: they outlive this attack). It is done when the last one has landed. Recovery: the bulge goes down. A cut-short attack (he went inside the boss) drops what is still in the air.

const SpitDefScript := preload("res://hazards/boss_spit_def.gd")

## The side he is on (-1 / +1).
var side: float = 1.0
## How many have left, and the seconds the next leaves at.
var fired: int = 0

var _d: SpitDefScript
var _bulge: MeshInstance3D = null
var _bulge_size: Vector3 = Vector3.ONE
var _id: int = 0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as SpitDefScript
	_id = get_instance_id()


func bulge() -> MeshInstance3D:
	return _bulge


## Where the rice cakes leave: the bulge's middle, in the lane.
func origin() -> Vector3:
	var half: float = ctx.boss.inner_width() * 0.5
	return Vector3(ctx.boss.centre_x() + side * half * _d.bulge_out_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * _d.bulge_height_frac, 0.0)


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var dx: float = (body.global_position.x - ctx.boss.centre_x()) if body != null else 1.0
	side = -1.0 if dx < 0.0 else 1.0
	fired = 0
	_bulge = MeshInstance3D.new()
	_bulge.name = "Bulge"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	_bulge.mesh = sphere
	_bulge.material_override = StandardMaterial3D.new()
	(_bulge.material_override as StandardMaterial3D).albedo_color = ctx.boss_def.core_color
	var radius: float = ctx.boss.inner_width() * 0.5 * _d.bulge_frac
	_bulge_size = Vector3(radius, radius, ctx.depth * ctx.boss_def.depth_frac * 0.9)
	add_child(_bulge)
	_bulge.position = origin()
	_bulge.scale = _bulge_size * 0.05


func step_telegraph(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	var wobble: float = 1.0 + 0.06 * sin(t * TAU * 4.0) * u
	_bulge.scale = _bulge_size * maxf(u * u * (3.0 - 2.0 * u), 0.05) * wobble


func step_active(t: float, _delta: float) -> void:
	while fired < _d.count and t >= float(fired) * _d.interval_s:
		_fire()
	_bulge.scale = _bulge_size * (1.0 - 0.25 * minf(float(fired) / float(maxi(_d.count, 1)), 1.0))


## One leaves, aimed at where he is now.
func _fire() -> void:
	fired += 1
	var body: Node3D = ctx.player()
	var aim: float = aim_x(body.global_position.x, true) if body != null else origin().x
	if ctx.spat != null:
		ctx.spat.call("launch", ctx, _d, origin(), aim, _id)


func active_done() -> bool:
	return fired >= _d.count and (ctx.spat == null or int(ctx.spat.call("flying_count", _id)) == 0)


func step_recovery(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.recovery_s, 0.01), 0.0, 1.0)
	_bulge.scale = _bulge_size * maxf(0.75 * (1.0 - u), 0.02)


## Cut short or finished: what is still in the air from this attack is dropped; the bulge is this node's child and goes with it.
func cancel() -> void:
	if ctx != null and ctx.spat != null and is_instance_valid(ctx.spat):
		ctx.spat.call("drop_flying", _id)
