extends "res://hazards/boss_attack_runner.gd"
## The cheese curtain's runner (task 3d-5c; BossCheeseCurtainDef). Telegraph: cheese drips hang down from above along the lines (one on each side of him, drawn when the telegraph starts and not moved) with a
## shadow on the ground under each. Active: a sheet pours down along each line (BossCheeseSheets owns them: they outlive this attack, the scheduler frees this node when the attack is over). A line is
## `line_offset_m` from him, never closer than `line_min_m`, and on none of the pan, the cup, the lid's edges, the shelf steps; a side with no room gets no line. Cut short in the telegraph (water): the drips
## and shadows are this node's children and go with it, and nothing has poured.

const CurtainDefScript := preload("res://hazards/boss_cheese_curtain_def.gd")
const BlisterRunnerScript := preload("res://hazards/boss_blister_pop.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The x of each line (left one first), and the surface top under each.
var lines: Array[float] = []
var tops: Array[float] = []
var poured: bool = false

var _d: CurtainDefScript
var _drips: Array[MeshInstance3D] = []
var _drops: Array[MeshInstance3D] = []
var _shadows: Array[MeshInstance3D] = []


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as CurtainDefScript


func drip_nodes() -> Array[MeshInstance3D]:
	return _drips


func shadow_nodes() -> Array[MeshInstance3D]:
	return _shadows


## Where a line may be (x ranges): the counter's and the range's top up to the pan and the shelf's steps, `land_margin_m` clear of their ends, minus the cup and the lid's two edges (a line on the lid itself is fine).
func allowed_ranges() -> Array[Vector2]:
	var margin: float = _d.land_margin_m
	var ranges: Array[Vector2] = ctx.landing_ranges(margin)
	var cuts: Array[Vector2] = []
	if ctx.cup_span_fn.is_valid():
		var cup: Vector2 = ctx.cup_span_fn.call()
		if cup.x != INF:
			cuts.append(Vector2(cup.x - margin, cup.y + margin))
	var lid_s: Vector3 = ctx.lid_span()
	if lid_s.x != INF:
		cuts.append(Vector2(lid_s.x - margin, lid_s.x + margin))
		cuts.append(Vector2(lid_s.y - margin, lid_s.y + margin))
	return BlisterRunnerScript.subtract(ranges, cuts)


## The lines for a body at `x0`: on each side the allowed place between `min_gap` and `max_gap` from him that is nearest to `offset` from him; none on a side that has no such place. Left one first.
static func pick_lines(x0: float, offset: float, min_gap: float, max_gap: float, ranges: Array[Vector2]) -> Array[float]:
	var out: Array[float] = []
	for dir: float in [-1.0, 1.0]:
		var target: float = x0 + dir * offset
		var best: float = INF
		var best_d: float = INF
		for r: Vector2 in ranges:
			var lo: float = r.x
			var hi: float = r.y
			if dir > 0.0:
				lo = maxf(lo, x0 + min_gap)
				hi = minf(hi, x0 + max_gap)
			else:
				lo = maxf(lo, x0 - max_gap)
				hi = minf(hi, x0 - min_gap)
			if hi < lo:
				continue
			var x: float = clampf(target, lo, hi)
			if absf(x - target) < best_d:
				best_d = absf(x - target)
				best = x
		if best != INF:
			out.append(best)
	return out


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var x0: float = body.global_position.x if body != null else ctx.boss.centre_x()
	lines = pick_lines(x0, _d.line_offset_m, _d.line_min_m, _d.line_max_m, allowed_ranges())
	tops.clear()
	for x: float in lines:
		tops.append(ctx.walk_top(x))
	poured = false
	_build()


func step_telegraph(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	var grow: float = u * u * (3.0 - 2.0 * u)
	for i: int in lines.size():
		var top: float = tops[i] + _d.sheet_height_m
		var length: float = _d.drip_len_m * maxf(grow, 0.05)
		_drips[i].scale = Vector3(_d.drip_thick_m, length, _d.drip_thick_m)
		_drips[i].global_position = Vector3(lines[i], top - length * 0.5, 0.0)
		var wobble: float = 1.0 + 0.15 * sin(t * TAU * 3.0 + float(i))
		_drops[i].scale = Vector3.ONE * _d.drip_thick_m * 1.6 * wobble
		_drops[i].global_position = Vector3(lines[i], top - length, 0.0)
		((_shadows[i].material_override) as StandardMaterial3D).albedo_color.a = _d.shadow_color.a * (0.4 + 0.6 * u)


## The sheets pour down the lines.
func begin_active() -> void:
	poured = true
	for node: MeshInstance3D in _drips + _drops + _shadows:
		node.visible = false
	if ctx.sheets == null or not is_instance_valid(ctx.sheets):
		return
	for i: int in lines.size():
		ctx.sheets.call("add_sheet", _d, lines[i], tops[i], ctx.depth * 0.5)


func _build() -> void:
	var drip_mesh: BoxMesh = PrologueSetScript.box_mesh(Vector3.ONE)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 24
	for i: int in lines.size():
		var drip: MeshInstance3D = MeshInstance3D.new()
		drip.name = "CurtainDrip_%d" % i
		drip.mesh = drip_mesh
		drip.material_override = PrologueSetScript.material(_d.drip_color)
		drip.set_meta("kind", "curtain_drip")
		add_child(drip)
		_drips.append(drip)
		var drop: MeshInstance3D = MeshInstance3D.new()
		drop.name = "CurtainDrop_%d" % i
		drop.mesh = ball
		drop.material_override = PrologueSetScript.material(_d.drip_color)
		drop.set_meta("kind", "curtain_drop")
		add_child(drop)
		_drops.append(drop)
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.name = "CurtainShadow_%d" % i
		shadow.mesh = disc
		var mat: StandardMaterial3D = PrologueSetScript.material(_d.shadow_color)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shadow.material_override = mat
		shadow.set_meta("kind", "curtain_shadow")
		add_child(shadow)
		shadow.global_position = Vector3(lines[i], tops[i] + _d.shadow_height_m * 0.5, 0.0)
		shadow.scale = Vector3(_d.sheet_thick_m, _d.shadow_height_m, ctx.depth * 0.25)
		_shadows.append(shadow)
		drip.scale = Vector3(_d.drip_thick_m, 0.05, _d.drip_thick_m)
		drip.global_position = Vector3(lines[i], tops[i] + _d.sheet_height_m, 0.0)
		drop.global_position = drip.global_position
