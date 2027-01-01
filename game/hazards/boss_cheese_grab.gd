extends "res://hazards/boss_attack_runner.gd"
## The cheese grab's runner (task 3d-5b; BossCheeseGrabDef). Telegraph: strands of cheese stretch out of the mass on his side and sway toward him; the aim locks when it ends. Active: the strands' tip
## shoots at the locked point (a straight line, `shoot_m_s`); a body the tip touches is caught (never while he rolls, is in his i-frames, is held or dead: it passes under a roll, over a jump) and
## dragged toward the pan, lifted just clear of the lid and the cup, until he has wiggled free (he drops where he is) or reaches the pan (pulled inside, BossInside.enter_by_grab). A miss, or a free
## him, snaps the strands back. Recovery: a short rest. Cut short (the shell stops being MELTED in the telegraph, he is inside, dead, the boss is beaten): he is let go and nothing is left.

const GrabDefScript := preload("res://hazards/boss_cheese_grab_def.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const PrologueUiScript := preload("res://prologue/prologue_ui.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

enum Stage { AIM, SHOOT, DRAG, RETRACT, DONE }

var stage: Stage = Stage.AIM
## The side of the pan he is on (-1 / +1), the point the aim locked (INF until then), the tip now, and the state of the catch.
var side: float = 1.0
var locked_point: Vector3 = Vector3.INF
var tip: Vector3 = Vector3.ZERO
var hooked: bool = false
var freed: bool = false
var pulled_in: bool = false

var _d: GrabDefScript
var _pieces: Array[Array] = []
var _tip_node: MeshInstance3D = null
var _body: Node3D = null
var _wiggle: WiggleScript = null
var _ui: Node = null
var _t: float = 0.0
var _sway_extent: float = 0.0


func setup(def: AttackDefScript, context: ContextScript) -> void:
	super(def, context)
	_d = def as GrabDefScript


func stage_name() -> String:
	return String(Stage.keys()[stage]).to_lower()


## The progress of his wiggle (0..1); 0 when he is not caught.
func wiggle_progress() -> float:
	return _wiggle.progress() if _wiggle != null else 0.0


func tip_node() -> MeshInstance3D:
	return _tip_node


func strand_pieces() -> int:
	var n: int = 0
	for strand: Array in _pieces:
		n += strand.size()
	return n


## Where the strands leave the mass (the middle of them).
func origin() -> Vector3:
	var half: float = ctx.boss.inner_width() * 0.5
	return Vector3(ctx.boss.centre_x() + side * half * _d.origin_frac, ctx.boss.sauce_y() + ctx.boss.full_height() * _d.origin_height_frac, 0.0)


## Where he is (his middle), or the spot a blind boss aims at (on the fight level, at least `blind_min_distance_m` from him, within the reach).
func _aim_point() -> Vector3:
	var body: Node3D = ctx.player()
	if body == null:
		return origin()
	var x: float = aim_x(body.global_position.x)
	if x == body.global_position.x:
		return body.global_position
	return Vector3(x, ctx.floor_at(x) + ctx.half_height(body), body.global_position.z)


func begin_telegraph() -> void:
	var body: Node3D = ctx.player()
	var dx: float = (body.global_position.x - ctx.boss.centre_x()) if body != null else 1.0
	side = -1.0 if dx < 0.0 else 1.0
	stage = Stage.AIM
	_t = 0.0
	_build_strands()
	tip = origin()
	_pose(0.0)


func step_telegraph(t: float, delta: float) -> void:
	_t += delta
	var u: float = clampf(t / maxf(_d.telegraph_s, 0.01), 0.0, 1.0)
	var out: float = _d.telegraph_out_m * u * u * (3.0 - 2.0 * u)
	var from: Vector3 = origin()
	var toward: Vector3 = (_aim_point() - from)
	var len: float = toward.length()
	var reach: Vector3 = from + (toward / len * minf(out, len) if len > 0.001 else Vector3.ZERO)
	tip = reach
	_sway_extent = _d.sway_m * u
	_pose(_sway_extent)


## The aim locks now: the point where he is.
func begin_active() -> void:
	locked_point = _aim_point()
	tip = origin()
	stage = Stage.SHOOT
	_sway_extent = 0.0


func step_active(_t_s: float, delta: float) -> void:
	_t += delta
	match stage:
		Stage.SHOOT:
			_step_shoot(delta)
		Stage.DRAG:
			_step_drag(delta)
		Stage.RETRACT:
			_step_retract(delta)
	_pose(_sway_extent)


func active_done() -> bool:
	return stage == Stage.DONE


func step_recovery(_t_s: float, _delta: float) -> void:
	_pose(0.0)


# --- Shooting --------------------------------------------------------------------------------------------------------

func _step_shoot(delta: float) -> void:
	var travel: float = _d.shoot_m_s * delta
	var left: float = tip.distance_to(locked_point)
	var steps: int = maxi(ceili(minf(travel, left) / 0.2), 1) # (a swept check: no frame jumps over him)
	var step_len: float = minf(travel, left) / float(steps)
	var dir: Vector3 = (locked_point - tip).normalized() if left > 0.0001 else Vector3.ZERO
	for i: int in steps:
		tip += dir * step_len
		if _try_catch():
			return
	if tip.distance_to(locked_point) <= 0.001:
		stage = Stage.RETRACT # a miss: they snap back


func _try_catch() -> bool:
	var body: Node3D = ctx.player()
	if body == null or not _can_be_caught(body):
		return false
	var half_w: float = ctx.boss_def.body_half_width_m
	var half_h: float = ctx.half_height(body)
	var dx: float = maxf(absf(tip.x - body.global_position.x) - half_w, 0.0)
	var dy: float = maxf(absf(tip.y - body.global_position.y) - half_h, 0.0)
	if dx * dx + dy * dy > _d.tip_radius_m * _d.tip_radius_m:
		return false
	if not bool(body.call("grab", self)):
		return false
	_body = body
	hooked = true
	stage = Stage.DRAG
	_wiggle = WiggleScript.new(maxi(_d.wiggle_required, 1))
	_ui = PrologueUiScript.new()
	_ui.name = "WiggleMeter"
	add_child(_ui)
	return true


## A rolling body is passed under; one in his i-frames, held, stuck or dead is not caught.
func _can_be_caught(body: Node3D) -> bool:
	if String(body.call("state_name")) == "roll" or String(body.call("state_name")) == "dead":
		return false
	return not bool(body.call("is_invulnerable")) and body.get("held_by") == null and not bool(body.call("is_stuck"))


# --- Dragging --------------------------------------------------------------------------------------------------------

func _step_drag(delta: float) -> void:
	if not is_instance_valid(_body) or _body.get("held_by") != self:
		_let_go()
		return
	if GameplayInputScript.just_pressed(&"move_left"):
		_wiggle.press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		_wiggle.press(1)
	if _ui != null:
		_ui.call("set_wiggle", true, _wiggle.progress(), 1.0)
	if _wiggle.done():
		_break_free()
		return
	var at: Vector3 = _body.global_position
	var toward: float = signf(ctx.boss.centre_x() - at.x)
	at.x += toward * _d.drag_m_s * delta
	var half_h: float = ctx.half_height(_body)
	at.y = move_toward(at.y, _float_height(at.x, toward) + half_h, _d.lift_m_s * delta)
	_body.global_position = at
	tip = at
	if ctx.reach_distance(at.x) <= 0.0:
		_pull_in()


## The feet's height while dragged: `lift_clear_m` over the highest of the surface under him and the lid and the cup that lie ahead of him (toward the pan) or under him.
func _float_height(x: float, toward: float) -> float:
	var half_w: float = ctx.boss_def.body_half_width_m
	var top: float = ctx.floor_at(x)
	var lid_s: Vector3 = ctx.lid_span()
	if lid_s.x != INF and _ahead(lid_s.x, lid_s.y, x, toward, half_w):
		top = maxf(top, lid_s.z)
	if ctx.cup_span_fn.is_valid():
		var cup: Vector2 = ctx.cup_span_fn.call()
		if cup.x != INF and _ahead(cup.x, cup.y, x, toward, half_w):
			var def_cup: Object = ctx.arena.get("water_cup") as Object
			var cup_h: float = float(def_cup.get("cup_height_cm")) * ctx.m if def_cup != null else 0.0
			top = maxf(top, float(ctx.counter.get("top")) + cup_h)
	return top + _d.lift_clear_m


static func _ahead(left: float, right: float, x: float, toward: float, half_w: float) -> bool:
	return right > x - half_w if toward > 0.0 else left < x + half_w


func _break_free() -> void:
	freed = true
	_let_go()
	stage = Stage.RETRACT


## He is let go where he is: he drops (Ddeok.release_grab gives the 0.5 s of invulnerability).
func _let_go() -> void:
	if hooked and is_instance_valid(_body) and _body.get("held_by") == self:
		_release(_body)
	hooked = false
	if _ui != null:
		_ui.call("set_wiggle", false, 0.0, 1.0)


## He reaches the pan: out of the strands and into the boss (no roll: no tooth), the usual trap.
func _pull_in() -> void:
	var body: Node3D = _body
	hooked = false
	if is_instance_valid(body):
		body.call("release_grab")
		if ctx.inside != null and is_instance_valid(ctx.inside) and bool(ctx.inside.call("enter_by_grab", body, side)):
			pulled_in = true
		else:
			freed = true # (the boss cannot take him in: he is simply dropped)
	stage = Stage.DONE


func _step_retract(delta: float) -> void:
	tip = tip.move_toward(origin(), _d.retract_m_s * delta)
	if tip.distance_to(origin()) <= 0.001:
		stage = Stage.DONE


# --- Letting go --------------------------------------------------------------------------------------------------------

func _release(body: Node3D) -> void:
	if String(body.call("state_name")) == "dead":
		body.set("held_by", null) # the dead are not set falling: the new life builds the arena anew
		body.set("controlled", false)
	else:
		body.call("release_grab")


## Cut short or finished: he is let go if the strands still have him, and nothing of it is left (the strands and the meter are this node's children).
func cancel() -> void:
	if hooked and is_instance_valid(_body) and _body.get("held_by") == self:
		_release(_body)
	hooked = false


# --- The picture (gray box) --------------------------------------------------------------------------------------------

func _build_strands() -> void:
	if not _pieces.is_empty():
		return
	var strand_mat: StandardMaterial3D = PrologueSetScript.material(_d.strand_color)
	strand_mat.roughness = 0.2
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	cylinder.rings = 1
	for k: int in _d.strand_count:
		var strand: Array[MeshInstance3D] = []
		for i: int in _d.segments:
			var piece: MeshInstance3D = MeshInstance3D.new()
			piece.name = "Strand_%d_%d" % [k, i]
			piece.mesh = cylinder
			piece.material_override = strand_mat
			piece.set_meta("kind", "cheese_strand")
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.visible = false
			add_child(piece)
			strand.append(piece)
		_pieces.append(strand)
	_tip_node = MeshInstance3D.new()
	_tip_node.name = "StrandTip"
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	_tip_node.mesh = ball
	_tip_node.material_override = PrologueSetScript.material(_d.tip_color)
	_tip_node.set_meta("kind", "cheese_strand_tip")
	_tip_node.visible = false
	add_child(_tip_node)


## The strands from the mass to `tip`: each a curve that sways about the straight line.
func _pose(sway: float) -> void:
	if _pieces.is_empty():
		return
	var from: Vector3 = origin()
	var span: Vector3 = tip - from
	var length: float = span.length()
	var shown: bool = length > 0.05
	var axis: Vector3 = span / length if shown else Vector3.RIGHT
	var normal: Vector3 = Vector3(-axis.y, axis.x, 0.0)
	var thick: float = _d.strand_thick_cm * ctx.m
	var count: int = _pieces.size()
	for k: int in count:
		var lane: float = float(k) - float(count - 1) * 0.5
		var start: Vector3 = from + Vector3(0.0, lane * _d.spread_m, lane * 0.05)
		var prev: Vector3 = start
		var strand: Array = _pieces[k]
		for i: int in strand.size():
			var u: float = float(i + 1) / float(strand.size())
			var bend: float = sin(_t * _d.sway_hz * TAU + float(k) * 1.3 + u * 4.0) * sway * sin(u * PI)
			var at: Vector3 = start.lerp(tip + Vector3(0.0, lane * _d.spread_m * 0.2, 0.0), u) + normal * bend
			var piece: MeshInstance3D = strand[i]
			piece.visible = shown
			var seg: Vector3 = at - prev
			var seg_len: float = maxf(seg.length(), 0.001)
			var up: Vector3 = seg / seg_len
			var side_axis: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
			piece.global_transform = Transform3D(Basis(side_axis * thick, up * seg_len, side_axis.cross(up).normalized() * thick), (prev + at) * 0.5)
			prev = at
	_tip_node.visible = shown
	_tip_node.global_position = tip
	_tip_node.scale = Vector3.ONE * _d.tip_radius_m * 1.2
