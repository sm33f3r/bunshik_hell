extends "res://hazards/boss_attack_runner.gd"
## The cheese blanket's runner (task 3d-5c; BossCheeseBlanketDef). Telegraph: a shadow with cheese strings dripping into it follows him for `follow_s` (a blind boss aims it at a spot: `aim_x`), then stays put for
## the rest. Active: a molten sheet drops on it in `active_s`; when it lands, what is under it takes `damage` (the scheduler's one hurt) and is stuck under it (the existing `stick` status through
## BossCheeseSheets, so the wiggle hint shows and no new attack starts while he is stuck). Recovery: the sheet melts away, harmless; he stays stuck until the wiggle has freed him.
## THE WAY OUT: the shadow is never put where he cannot get clear in the time it stays put. `plan` narrows it (down to `min_width_m`) and, if that is not enough, shifts it, until `escape_time` (a model of his walk over
## the fight level: `terrain`) says he is clear in `escape_budget_s`. Where this happens (the slot between the lid and the cup, the strip by the pan ...) is in the report of task 3d-5c.

const BlanketDefScript := preload("res://hazards/boss_cheese_blanket_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

## The shadow's middle and width now (m), whether it has stopped following him, whether the sheet has landed, whether it hurt him.
var center: float = 0.0
var width: float = 0.0
var locked: bool = false
var landed: bool = false
var hit: bool = false

var _d: BlanketDefScript
var _shadow: MeshInstance3D = null
var _strings: Array[MeshInstance3D] = []
var _sheet: MeshInstance3D = null
var _floor_y: float = 0.0
var _t: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as BlanketDefScript


func shadow_node() -> MeshInstance3D:
	return _shadow


func sheet_node() -> MeshInstance3D:
	return _sheet


func string_nodes() -> Array[MeshInstance3D]:
	return _strings


# --- His way out (static: the fast tests use it) ---------------------------------------------------------------

## What he can stand on as (left, right, top) spans: the surfaces of the fight level, the two walls, the solid lid and the standing cup.
static func terrain(c: ContextScript) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for surface: Object in c.surfaces:
		out.append(Vector3(float(surface.get("left")), float(surface.get("right")), float(surface.get("top"))))
	for wall: Object in [c.cabinet_l, c.cabinet_r]:
		if wall != null:
			out.append(Vector3(float(wall.get("left")), float(wall.get("right")), float(wall.get("top"))))
	var lid_s: Vector3 = c.lid_span()
	if lid_s.x != INF:
		out.append(Vector3(lid_s.x, lid_s.y, lid_s.z))
	if c.cup_span_fn.is_valid():
		var cup: Vector2 = c.cup_span_fn.call()
		if cup.x != INF:
			var cup_def: Object = c.arena.get("water_cup") as Object if c.arena != null else null
			var cup_h: float = float(cup_def.get("cup_height_cm")) * c.m if cup_def != null else 0.0
			out.append(Vector3(cup.x, cup.y, float(c.counter.get("top")) + cup_h))
	return out


## The pan's inside (the boss's mass fills it): the span he cannot walk through.
static func blocked(c: ContextScript) -> Array[Vector2]:
	return [Vector2(float(c.wall_l.get("right")), float(c.wall_r.get("left")))] as Array[Vector2]


static func top_at(segments: Array[Vector3], x: float) -> float:
	var best: float = -INF
	for s: Vector3 in segments:
		if x >= s.x and x <= s.y and s.z > best:
			best = s.z
	return best


## The seconds he needs to walk from `x0` to `target_x` over `segments` (0.1 m at a time, his body `half_w` wide: the leading edge climbs first): the walk, `start_s` before he moves, a hop (`hop_s`) for every
## rise over `step_free_m`; INF when a rise is more than `hop_max_m`, or the way is the pan's inside or ends.
static func walk_time(segments: Array[Vector3], shut: Array[Vector2], x0: float, target_x: float, half_w: float, d: BlanketDefScript) -> float:
	var dir: float = signf(target_x - x0)
	if dir == 0.0:
		return 0.0
	var x: float = x0
	var h: float = top_at(segments, x0)
	if h == -INF:
		return INF
	var time: float = d.start_s
	var step: float = 0.1
	while dir * (target_x - x) > 0.0:
		var nx: float = x + dir * minf(step, absf(target_x - x))
		var lead: float = nx + dir * half_w
		for s: Vector2 in shut:
			if lead > s.x and lead < s.y:
				return INF
		var under: float = top_at(segments, nx)
		var ahead: float = top_at(segments, lead)
		if under == -INF or ahead == -INF:
			return INF
		var nh: float = maxf(under, ahead)
		var rise: float = nh - h
		if rise > d.hop_max_m:
			return INF
		if rise > d.step_free_m:
			time += d.hop_s
		time += absf(nx - x) / maxf(d.walk_m_s, 0.1)
		x = nx
		h = nh
	return time


## The seconds he needs, standing at `x0`, to be clear of a shadow at `c` of half width `half`: 0 when he is, else the quicker way out (left or right); INF when there is none.
static func escape_time(segments: Array[Vector3], shut: Array[Vector2], x0: float, c: float, half: float, half_w: float, d: BlanketDefScript) -> float:
	var left: float = c - half - half_w
	var right: float = c + half + half_w
	if x0 <= left or x0 >= right:
		return 0.0
	return minf(walk_time(segments, shut, x0, left - 0.02, half_w, d), walk_time(segments, shut, x0, right + 0.02, half_w, d))


## The shadow for a body at `x0` that the boss means to put at `wanted`: (middle, width). The widest and unshifted that leaves him `escape_budget_s` to get clear; narrowed first, then shifted.
static func plan(segments: Array[Vector3], shut: Array[Vector2], x0: float, wanted: float, half_w: float, d: BlanketDefScript) -> Vector2:
	var widths: Array[float] = []
	var w: float = d.width_m
	while w > d.min_width_m + 0.001:
		widths.append(w)
		w -= maxf(d.width_step_m, 0.05)
	widths.append(d.min_width_m)
	var shifts: Array[float] = [0.0]
	var k: float = d.shift_step_m
	while k <= d.max_shift_m + 0.001:
		shifts.append(k)
		shifts.append(-k)
		k += maxf(d.shift_step_m, 0.05)
	var budget: float = d.escape_budget_s()
	for shift: float in shifts:
		for width_now: float in widths:
			if escape_time(segments, shut, x0, wanted + shift, width_now * 0.5, half_w, d) <= budget:
				return Vector2(wanted + shift, width_now)
	return Vector2(x0 + d.width_m * 0.5 + half_w + 0.1, d.min_width_m) # (no way out from here at all: the shadow goes beside him)


# --- The attack --------------------------------------------------------------------------------------------------

func _aim_now() -> float:
	var body: Node3D = ctx.player()
	return aim_x(body.global_position.x) if body != null else ctx.boss.centre_x()


func _replan() -> void:
	var body: Node3D = ctx.player()
	var x0: float = body.global_position.x if body != null else ctx.boss.centre_x()
	var p: Vector2 = plan(terrain(ctx), blocked(ctx), x0, _aim_now(), ctx.boss_def.body_half_width_m, _d)
	center = p.x
	width = p.y
	_floor_y = ctx.walk_top(center)


func begin_telegraph() -> void:
	locked = false
	landed = false
	hit = false
	_t = 0.0
	_replan()
	_build()
	_place()


func step_telegraph(t: float, delta: float) -> void:
	_t += delta
	if t < _d.follow_s:
		_replan()
	else:
		locked = true
	_place()
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	((_shadow.material_override) as StandardMaterial3D).albedo_color.a = _d.shadow_color.a * (0.4 + 0.6 * u)


func begin_active() -> void:
	locked = true
	for node: MeshInstance3D in _strings:
		node.visible = false
	_sheet.visible = true
	_sheet.scale = Vector3(width, _d.sheet_thick_m, ctx.depth * _d.shadow_depth_frac)
	_floor_y = ctx.walk_top(center)


func step_active(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.active_s, 0.01), 0.0, 1.0)
	var drop: float = _d.drop_height_m * (1.0 - u * u)
	_sheet.global_position = Vector3(center, _floor_y + _d.sheet_thick_m * 0.5 + drop, 0.0)
	if u >= 1.0 and not landed:
		_land()


func step_recovery(t: float, _delta: float) -> void:
	var u: float = clampf(t / maxf(_d.recovery_s, 0.01), 0.0, 1.0)
	_shadow.visible = false
	_sheet.scale = Vector3(width, maxf(_d.sheet_thick_m * (1.0 - u), 0.01), ctx.depth * _d.shadow_depth_frac)
	_sheet.global_position = Vector3(center, _floor_y + _sheet.scale.y * 0.5, 0.0)
	((_sheet.material_override) as StandardMaterial3D).albedo_color.a = _d.sheet_color.a * (1.0 - u)


## The sheet lands: what is under it takes the hit and is stuck.
func _land() -> void:
	landed = true
	_shadow.visible = false
	var body: Node3D = ctx.player()
	if body == null:
		return
	var half_w: float = ctx.boss_def.body_half_width_m
	if absf(body.global_position.x - center) >= width * 0.5 + half_w:
		return
	if not ctx.hurt(_d.damage, center):
		return # (he rolled through it, or is in his i-frames: it passes)
	hit = true
	if ctx.sheets != null and is_instance_valid(ctx.sheets):
		ctx.sheets.call("stick_body", body, _d.wiggle_required, _d.enemy_hits_required, _d.timeout_s)


# --- The picture (gray box) ----------------------------------------------------------------------------------------

func _place() -> void:
	_shadow.global_position = Vector3(center, _floor_y + _d.shadow_height_m * 0.5, 0.0)
	_shadow.scale = Vector3(width * 0.5, _d.shadow_height_m, ctx.depth * _d.shadow_depth_frac * 0.5)
	var top: float = _floor_y + _d.drop_height_m
	var n: int = _strings.size()
	var u: float = clampf(_t / maxf(_d.telegraph_s, 0.01), 0.05, 1.0)
	for i: int in n:
		var frac: float = (float(i) / float(maxi(n - 1, 1)) - 0.5) * 0.8 if n > 1 else 0.0
		var length: float = (top - _floor_y) * u
		var sway: float = 0.12 * sin(_t * TAU * 2.0 + float(i) * 1.7)
		_strings[i].scale = Vector3(_d.string_thick_m, length, _d.string_thick_m)
		_strings[i].global_position = Vector3(center + frac * width + sway, top - length * 0.5, 0.0)


func _build() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "BlanketShadow"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 24
	_shadow.mesh = disc
	var shadow_mat: StandardMaterial3D = PrologueSetScript.material(_d.shadow_color)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.material_override = shadow_mat
	_shadow.set_meta("kind", "cheese_blanket_shadow")
	add_child(_shadow)
	var string_mesh: BoxMesh = PrologueSetScript.box_mesh(Vector3.ONE)
	for i: int in _d.string_count:
		var string: MeshInstance3D = MeshInstance3D.new()
		string.name = "BlanketString_%d" % i
		string.mesh = string_mesh
		string.material_override = PrologueSetScript.material(_d.string_color)
		string.set_meta("kind", "cheese_blanket_string")
		add_child(string)
		_strings.append(string)
	_sheet = MeshInstance3D.new()
	_sheet.name = "BlanketSheet"
	_sheet.mesh = string_mesh
	var sheet_mat: StandardMaterial3D = PrologueSetScript.material(_d.sheet_color)
	sheet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet_mat.roughness = 0.2
	_sheet.material_override = sheet_mat
	_sheet.scale = Vector3(width, _d.sheet_thick_m, ctx.depth * _d.shadow_depth_frac)
	_sheet.set_meta("kind", "cheese_blanket_sheet")
	_sheet.visible = false
	add_child(_sheet)
