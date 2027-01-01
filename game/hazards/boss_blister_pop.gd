extends "res://hazards/boss_attack_runner.gd"
## The blister pop's runner (task 3d-5b; BossBlisterDef). Telegraph: `blister_count` blisters swell on the melted mass while as many shadows mark the spots (`spots`): one at his place when the telegraph starts
## (or the nearest place that is allowed), the others `spacing_m` apart to both sides, all on surfaces of the fight level and never on the pan. Active: the blisters pop `pop_interval_s` apart in a seeded random
## order, each throwing a glob onto its spot (`flight_s` in the air); where it lands it splashes `splash_half_m` to each side and hurts what stands in it (once per attack). The splats are harmless and fade
## `splat_life_s` after they land. Recovery lets the last one fade. Cut short: the globs, shadows and splats are this node's children and go with it.

const BlisterDefScript := preload("res://hazards/boss_blister_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The spots (x), the surface top under each, and the order the blisters pop in (indices of `spots`).
var spots: Array[float] = []
var tops: Array[float] = []
var order: Array[int] = []
var popped: int = 0
var landed: int = 0

var _d: BlisterDefScript
var _blisters: Array[MeshInstance3D] = []
var _blister_at: Array[Vector3] = []
var _shadows: Array[MeshInstance3D] = []
var _globs: Array[Dictionary] = []
var _splats: Array[Dictionary] = []
var _t: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as BlisterDefScript


func splat_count() -> int:
	return _splats.size()


func glob_count() -> int:
	return _globs.size()


func shadow_nodes() -> Array[MeshInstance3D]:
	return _shadows


func blister_nodes() -> Array[MeshInstance3D]:
	return _blisters


## Where the globs may land (x ranges): the counter and the range's top up to the pan and the shelf's steps, `land_margin_m` clear of their ends, minus the cup and the lid's edges (a glob on the lid is
## fine, one half on its edge is not).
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
	return subtract(ranges, cuts)


## `ranges` with every span of `cuts` taken out.
static func subtract(ranges: Array[Vector2], cuts: Array[Vector2]) -> Array[Vector2]:
	var open: Array[Vector2] = ranges.duplicate()
	for cut: Vector2 in cuts:
		var next: Array[Vector2] = []
		for r: Vector2 in open:
			if cut.y <= r.x or cut.x >= r.y:
				next.append(r)
				continue
			if cut.x > r.x:
				next.append(Vector2(r.x, cut.x))
			if cut.y < r.y:
				next.append(Vector2(cut.y, r.y))
		open = next
	return open


static func _inside_any(x: float, ranges: Array[Vector2]) -> bool:
	for r: Vector2 in ranges:
		if x >= r.x and x <= r.y:
			return true
	return false


## The spots: `x0` (moved to the nearest allowed place when it is not on one), then the places `spacing` apart to both sides of it that are allowed, nearest first (left before right), until there are `count`.
## Fewer when the level has no more room. Every two are at least `spacing` apart.
static func pick_spots(x0: float, count: int, spacing: float, ranges: Array[Vector2]) -> Array[float]:
	var out: Array[float] = []
	if ranges.is_empty() or count <= 0:
		return out
	var start: float = ContextScript.landing_x(x0, ranges)
	out.append(start)
	var lo: float = INF
	var hi: float = -INF
	for r: Vector2 in ranges:
		lo = minf(lo, r.x)
		hi = maxf(hi, r.y)
	var reach: int = ceili((hi - lo) / maxf(spacing, 0.1)) + 1
	for k: int in range(1, reach + 1):
		for dir: float in [-1.0, 1.0]:
			var x: float = start + dir * float(k) * spacing
			if out.size() < count and _inside_any(x, ranges):
				out.append(x)
	out.sort()
	return out


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var x0: float = aim_x(body.global_position.x) if body != null else ctx.boss.centre_x()
	spots = pick_spots(x0, _d.blister_count, _d.spacing_m, allowed_ranges())
	tops.clear()
	for x: float in spots:
		tops.append(ctx.walk_top(x))
	order.clear()
	for i: int in spots.size():
		order.append(i)
	for i: int in range(order.size() - 1, 0, -1): # the seeded shuffle
		var j: int = ctx.aim_rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	popped = 0
	landed = 0
	_t = 0.0
	_build()


func step_telegraph(t: float, delta: float) -> void:
	_t += delta
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	var swell: float = u * u * (3.0 - 2.0 * u)
	for i: int in _blisters.size():
		var wobble: float = 1.0 + 0.08 * sin(_t * TAU * 3.0 + float(i)) * u
		_blisters[i].scale = Vector3.ONE * _d.blister_radius_m * maxf(swell, 0.05) * wobble
	for shadow: MeshInstance3D in _shadows:
		((shadow.material_override) as StandardMaterial3D).albedo_color.a = _d.shadow_color.a * (0.4 + 0.6 * u)


func step_active(t: float, delta: float) -> void:
	_t += delta
	while popped < order.size() and t >= float(popped) * _d.pop_interval_s:
		_pop(order[popped])
		popped += 1
	_step_globs(delta)
	_step_splats(delta)


func active_done() -> bool:
	return popped >= order.size() and _globs.is_empty()


func step_recovery(_t_s: float, delta: float) -> void:
	_t += delta
	_step_splats(delta)


## One pops: the blister goes and a glob leaves it for its spot.
func _pop(index: int) -> void:
	_blisters[index].visible = false
	var glob: MeshInstance3D = MeshInstance3D.new()
	glob.name = "Glob_%d" % index
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	glob.mesh = sphere
	glob.material_override = PrologueSetScript.material(_d.glob_color)
	glob.scale = Vector3.ONE * _d.glob_radius_m
	glob.set_meta("kind", "cheese_glob")
	add_child(glob)
	glob.global_position = _blister_at[index]
	_globs.append({"node": glob, "from": _blister_at[index], "to": Vector3(spots[index], tops[index] + _d.glob_radius_m, 0.0), "t": 0.0, "i": index})


func _step_globs(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for glob: Dictionary in _globs:
		var t: float = float(glob["t"]) + delta
		glob["t"] = t
		var u: float = clampf(t / maxf(_d.flight_s, 0.01), 0.0, 1.0)
		var node: MeshInstance3D = glob["node"]
		var from: Vector3 = glob["from"]
		var to: Vector3 = glob["to"]
		node.global_position = from.lerp(to, u) + Vector3(0.0, 4.0 * _d.arc_height_m * u * (1.0 - u), 0.0)
		if u >= 1.0:
			_land(glob)
		else:
			keep.append(glob)
	_globs = keep


## It lands: the splash hurts what stands in it, and what is left is a harmless splat that fades.
func _land(glob: Dictionary) -> void:
	var index: int = int(glob["i"])
	(glob["node"] as MeshInstance3D).queue_free()
	landed += 1
	var x: float = spots[index]
	var top: float = tops[index]
	var body: Node3D = ctx.player()
	if body != null:
		var half_w: float = ctx.boss_def.body_half_width_m
		var feet: float = body.global_position.y - ctx.half_height(body)
		var head: float = body.global_position.y + ctx.half_height(body)
		if absf(body.global_position.x - x) <= _d.splash_half_m + half_w and feet < top + _d.splash_height_m and head > top:
			ctx.hurt(_d.damage, x)
	_shadows[index].visible = false
	var splat: MeshInstance3D = MeshInstance3D.new()
	splat.name = "Splat_%d" % index
	splat.mesh = _disc()
	var mat: StandardMaterial3D = PrologueSetScript.material(_d.splat_color)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splat.material_override = mat
	splat.set_meta("kind", "cheese_splat")
	add_child(splat)
	splat.global_position = Vector3(x, top + _d.shadow_height_m * 0.5, 0.0)
	splat.scale = Vector3(_d.splash_half_m, _d.shadow_height_m, ctx.depth * 0.4)
	_splats.append({"node": splat, "mat": mat, "t": 0.0})


func _step_splats(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for splat: Dictionary in _splats:
		var t: float = float(splat["t"]) + delta
		splat["t"] = t
		var node: MeshInstance3D = splat["node"]
		if t >= _d.splat_life_s:
			node.queue_free()
			continue
		var mat: StandardMaterial3D = splat["mat"]
		mat.albedo_color.a = _d.splat_color.a * (1.0 - t / maxf(_d.splat_life_s, 0.01))
		keep.append(splat)
	_splats = keep


func _disc() -> CylinderMesh:
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 24
	return disc


func _build() -> void:
	var half: float = ctx.boss.inner_width() * 0.5
	var n: int = spots.size()
	var blister_mesh: SphereMesh = SphereMesh.new()
	blister_mesh.radius = 1.0
	blister_mesh.height = 2.0
	blister_mesh.radial_segments = 16
	blister_mesh.rings = 8
	var blister_mat: StandardMaterial3D = PrologueSetScript.material(_d.blister_color)
	blister_mat.roughness = 0.15
	for i: int in n:
		var frac: float = (float(i) / float(maxi(n - 1, 1)) - 0.5) * 2.0 if n > 1 else 0.0
		var at: Vector3 = Vector3(ctx.boss.centre_x() + frac * half * _d.blister_span_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * (_d.blister_height_frac + 0.1 * float(i % 2)), ctx.depth * ctx.boss_def.depth_frac * 0.45)
		_blister_at.append(at)
		var blister: MeshInstance3D = MeshInstance3D.new()
		blister.name = "Blister_%d" % i
		blister.mesh = blister_mesh
		blister.material_override = blister_mat
		blister.set_meta("kind", "cheese_blister")
		add_child(blister)
		blister.global_position = at
		blister.scale = Vector3.ONE * _d.blister_radius_m * 0.05
		_blisters.append(blister)
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.name = "BlisterShadow_%d" % i
		shadow.mesh = _disc()
		var shadow_mat: StandardMaterial3D = PrologueSetScript.material(_d.shadow_color)
		shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shadow.material_override = shadow_mat
		shadow.set_meta("kind", "cheese_blister_shadow")
		add_child(shadow)
		shadow.global_position = Vector3(spots[i], tops[i] + _d.shadow_height_m * 0.5, 0.0)
		shadow.scale = Vector3(_d.splash_half_m, _d.shadow_height_m, ctx.depth * 0.4)
		_shadows.append(shadow)
