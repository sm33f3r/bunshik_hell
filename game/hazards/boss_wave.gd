extends "res://hazards/boss_attack_runner.gd"
## The boil-over wave's runner (task 3d-2a; BossWaveDef). Telegraph: the sauce bubbles faster and the mass swells above the rim. Active: red sauce spills over both pan walls and a wave runs left
## along the counter and one right along the range top to the arena's walls, where each fades out and is freed. A wave is a dome `width_m` wide and `height_m` high on the surface; it hurts him
## (once, for both) when he is inside it, so a jump clears it and standing on the lid, the shelf steps or the shelf is safe. It moves and touches nothing else (no physics body).

const WaveDefScript := preload("res://hazards/boss_wave_def.gd")

var _d: WaveDefScript
## The waves still running: {"node": MeshInstance3D, "x": float, "dir": float, "end": float, "t": float, "fade": float}.
var _waves: Array[Dictionary] = []
var _spilled: bool = false
var _swell_t: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as WaveDefScript


## The waves running now (nodes).
func waves() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for wave: Dictionary in _waves:
		out.append(wave["node"])
	return out


func spilled() -> bool:
	return _spilled


func step_telegraph(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	if ctx.cooking != null:
		ctx.cooking.call("set_agitation", u, _d.bubble_speedup, _d.heave_cm * ctx.m, _d.heave_hz)
	ctx.boss.set_swell(_d.swell_frac * u * (0.9 + 0.1 * sin(t * TAU * 3.0)))


func begin_active() -> void:
	_spilled = true
	_waves.clear()
	var lane_left: float = float(ctx.cabinet_l.get("right"))
	var lane_right: float = float(ctx.cabinet_r.get("left"))
	_add_wave(float(ctx.wall_l.get("left")), -1.0, lane_left)
	_add_wave(float(ctx.wall_r.get("right")), 1.0, lane_right)


func _add_wave(from_x: float, dir: float, wall_x: float) -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Wave_L" if dir < 0.0 else "Wave_R"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	node.mesh = sphere
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = _d.wave_color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = material
	node.set_meta("kind", "boil_wave")
	add_child(node)
	var x: float = from_x + dir * _d.width_m * 0.5
	node.position = Vector3(x, ctx.floor_at(x), 0.0)
	_waves.append({"node": node, "x": x, "dir": dir, "end": wall_x, "t": 0.0, "fade": -1.0})
	_shape(_waves[_waves.size() - 1])


## Where the wave's front is when it has reached its wall: the wave fades there.
func _shape(wave: Dictionary) -> void:
	var node: MeshInstance3D = wave["node"]
	var grow: float = clampf(float(wave["t"]) / maxf(_d.spill_s, 0.01), 0.0, 1.0)
	var fade: float = float(wave["fade"])
	var alpha: float = _d.wave_color.a * (1.0 if fade < 0.0 else 1.0 - clampf(fade / maxf(_d.fade_s, 0.01), 0.0, 1.0))
	node.scale = Vector3(_d.width_m * 0.5, _d.height_m * maxf(grow, 0.05), ctx.depth * 0.4)
	(node.material_override as StandardMaterial3D).albedo_color.a = alpha
	node.position = Vector3(float(wave["x"]), ctx.floor_at(float(wave["x"])), 0.0)


func step_active(t: float, delta: float) -> void:
	ctx.boss.set_swell(_d.swell_frac * (1.0 - clampf(t / maxf(_d.swell_release_s, 0.01), 0.0, 1.0)))
	if ctx.cooking != null:
		ctx.cooking.call("set_agitation", 1.0 - clampf(t / maxf(_d.swell_release_s, 0.01), 0.0, 1.0), _d.bubble_speedup, _d.heave_cm * ctx.m, _d.heave_hz)
	var running: Array[Dictionary] = []
	for wave: Dictionary in _waves:
		wave["t"] = float(wave["t"]) + delta
		if float(wave["fade"]) < 0.0:
			wave["x"] = float(wave["x"]) + float(wave["dir"]) * _d.speed_m_s * delta
			var front: float = float(wave["x"]) + float(wave["dir"]) * _d.width_m * 0.5
			if (float(wave["end"]) - front) * float(wave["dir"]) <= 0.0:
				wave["fade"] = 0.0 # its front is at the wall: it fades out where it is
				if ctx.puddles != null and is_instance_valid(ctx.puddles):
					ctx.puddles.call("leave", ctx, float(wave["dir"]), ctx.boss_def.puddle_count) # (task 3d-3a) it leaves small sauce puddles on its side
			_hit(wave)
		else:
			wave["fade"] = float(wave["fade"]) + delta
		if float(wave["fade"]) >= _d.fade_s:
			(wave["node"] as MeshInstance3D).free()
			continue
		_shape(wave)
		running.append(wave)
	_waves = running


## A fading wave is spent: it no longer hurts. A running one hurts what is inside its dome.
func _hit(wave: Dictionary) -> void:
	var body: Node3D = ctx.player()
	if body == null:
		return
	var a: float = _d.width_m * 0.5 + ctx.half_width(body)
	var dx: float = body.global_position.x - float(wave["x"])
	if absf(dx) >= a:
		return
	var grow: float = clampf(float(wave["t"]) / maxf(_d.spill_s, 0.01), 0.0, 1.0)
	var top: float = ctx.floor_at(float(wave["x"])) + _d.height_m * grow * sqrt(1.0 - (dx * dx) / (a * a))
	var feet: float = body.global_position.y - ctx.half_height(body)
	if feet < top and body.global_position.y + ctx.half_height(body) > ctx.floor_at(float(wave["x"])):
		ctx.hurt(_d.damage, float(wave["x"]))


func active_done() -> bool:
	return _waves.is_empty()


func begin_recovery() -> void:
	ctx.boss.set_swell(0.0)
	if ctx.cooking != null:
		ctx.cooking.call("set_agitation", 0.0)


## Cut short (or finished): the sauce is calm and the mass is its size again; the waves are this node's children and go with it.
func cancel() -> void:
	if is_instance_valid(ctx.boss):
		ctx.boss.set_swell(0.0)
	if ctx.cooking != null and is_instance_valid(ctx.cooking):
		ctx.cooking.call("set_agitation", 0.0)
	_waves.clear()
