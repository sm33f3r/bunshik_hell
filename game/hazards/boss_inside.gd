extends Node
## Rolling through the boss (task 3c-iii-b2b-3; data: BossStandInDef, "Rolling through it"). While the stand-in stands risen in the pan, a ROLL (the roll input) into it from one of the
## pan's rims takes Ddeok Dude inside: he is hidden, held (his `held_by` is this node, so nothing hurts him: hurt, burn and smoosh are refused), the camera holds on the pan, and the only
## input that does anything is the roll input again. That takes him out on the side the stick or the move keys point to (a push stronger than the dead zone), else the side he came in
## from: on the range's top beside the pan, clear of the mass, rolling on. Walking into the mass (or a roll that is not from a rim) only blocks, as before. This is the only way past the
## boss to the spare burner, the shelf and the tin. Nothing is built here but the rule: the mass is BossStandIn's, the arena (KitchenArena) makes this node with the stand-in and frees it with it.
## Death inside: he is put out on the side he came in (the dead cannot be held), his body is shown, his death runs its course and the new life builds the arena anew (never inside).

## Task 3d-1b: inside he can also hop (jump), and the roll input in the air is a MID-AIR ROLL (only inside the boss, nowhere else): a fast curled tumble toward the teeth, which he hits from
## behind when it ends (`air_rolled`). There is no slam and no stomp inside. Its numbers are BossStandInDef's "The mid-air roll".
signal entered(side: float)
signal left(side: float)
signal air_rolled

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")

var def: DefScript
var enabled: bool = true
## He is inside, and the side he came in from (-1 = the left rim, +1 = the right rim).
var inside: bool = false
var side: float = -1.0
## The fight has him: absorbed, melting. No input does anything, and when he dies he stays hidden until the next life (BossFight sets both).
var locked: bool = false
var hide_on_death: bool = false
## Hopping inside (task 3d-1): in the air. The mid-air roll (3d-1b): rolling, the seconds it has run, and the squash of its impact (seconds still to run).
var airborne: bool = false
var air_rolling: bool = false
var air_roll_t: float = 0.0
var squash_left: float = 0.0

var _arena: ArenaDefScript
var _boss: BossScript
var _wall_l: Object = null
var _wall_r: Object = null
var _stove: Object = null
var _body: Node3D = null
var _map: Node = null
var _enter_frame: int = -1
var _vy: float = 0.0


## Built with the stand-in. Returns false when the pan or the range is not there.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript, boss: BossScript) -> bool:
	def = boss_def
	_arena = arena_def
	_boss = boss
	if def == null or _arena == null or _boss == null or not builder.has_method("platform"):
		return false
	_wall_l = builder.call("platform", _arena.pan_wall_left_id)
	_wall_r = builder.call("platform", _arena.pan_wall_right_id)
	_stove = builder.call("platform", _arena.stove_platform_id)
	return _wall_l != null and _wall_r != null and _stove != null


func set_enabled(on: bool) -> void:
	enabled = on


func _exit_tree() -> void:
	_finish(true)


func _physics_process(_delta: float) -> void:
	if not enabled or def == null or not is_inside_tree():
		return
	var body: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if body == null:
		return
	if inside:
		_step_inside(body)
	else:
		_watch(body)


## A roll into the mass's side from the rim on that side.
func _watch(body: Node3D) -> void:
	if not is_instance_valid(_boss) or _boss.rise < 0.999 or String(body.call("state_name")) != "roll" or not bool(body.get("grounded")):
		return
	if body.get("held_by") != null or bool(body.get("controlled")) or bool(body.call("is_stuck")):
		return
	var face: float = float(body.get("facing"))
	var half: float = _boss.inner_width() * 0.5
	var x: float = body.global_position.x
	var from_side: float = 0.0
	var gap: float = 0.0
	var rim: Object = null
	if face > 0.0 and x < _boss.centre_x() - half:
		from_side = -1.0
		gap = (_boss.centre_x() - half) - (x + def.body_half_width_m)
		rim = _wall_l
	elif face < 0.0 and x > _boss.centre_x() + half:
		from_side = 1.0
		gap = (x - def.body_half_width_m) - (_boss.centre_x() + half)
		rim = _wall_r
	if rim == null or gap > def.enter_reach_m:
		return
	var feet: float = body.global_position.y - float(body.get("body_half_height"))
	if absf(feet - float(rim.get("top"))) > def.enter_rim_window_m:
		return
	_enter(body, from_side)


func _enter(body: Node3D, from_side: float) -> void:
	if not bool(body.call("grab", self)):
		return
	_body = body
	inside = true
	side = from_side
	locked = false
	airborne = false
	air_rolling = false
	squash_left = 0.0
	_enter_frame = Engine.get_physics_frames()
	body.visible = false
	_place(body, inside_spot(body))
	_map = get_tree().get_first_node_in_group("prologue_map")
	if _map != null:
		_map.set("camera_focus", _boss.focus())
	entered.emit(side)


func _step_inside(body: Node3D) -> void:
	if body.get("held_by") != self or String(body.call("state_name")) == "dead":
		if body.get("held_by") == self:
			body.set("held_by", null) # the dead cannot be held: he is put out beside the pan and his death runs its course
			body.set("controlled", false)
			_place(body, _exit_point(body, side))
		_finish(false)
		return
	var delta: float = get_physics_process_delta_time()
	squash_left = maxf(squash_left - delta, 0.0)
	if locked:
		return
	var floor_at: Vector3 = inside_spot(body)
	if airborne:
		_hop(body, floor_at, delta)
	if Engine.get_physics_frames() <= _enter_frame:
		return
	if not airborne and GameplayInputScript.just_pressed(&"jump"):
		airborne = true
		_vy = _tuning_value(body, "jump_velocity", 11.5)
	if not GameplayInputScript.just_pressed(&"roll"):
		return
	if airborne:
		if not air_rolling and _has_roll(body):
			air_rolling = true # the roll input in the air is the mid-air roll
			air_roll_t = 0.0
		return
	var out: float = side
	var push: float = Input.get_axis(&"move_left", &"move_right")
	if absf(push) > def.exit_deadzone:
		out = signf(push)
	_place(body, _exit_point(body, out))
	body.call("release_grab")
	body.set("grounded", true) # he stands on the range's top
	body.set("facing", out)
	_finish(false)
	if def.exit_rolls:
		body.call("request_roll")
	left.emit(out)


## His hop inside the blob: the jump's speed and the world's gravity. A mid-air roll drives him toward the teeth (the front, +z) over `air_roll_duration_s`, and its end is the impact (`air_rolled`);
## landing first ends it the same way. The impact squashes him for `air_roll_squash_s`, and he is back at the pan's middle depth.
func _hop(body: Node3D, floor_at: Vector3, delta: float) -> void:
	var g: float = _tuning_value(body, "gravity", 30.0)
	_vy -= g * delta
	var at: Vector3 = body.global_position
	at.y += _vy * delta
	var impact: bool = false
	if air_rolling:
		air_roll_t += delta
		impact = air_roll_t >= def.air_roll_duration_s
	if at.y <= floor_at.y:
		at.y = floor_at.y
		airborne = false
		_vy = 0.0
		impact = impact or air_rolling
	if impact:
		air_rolling = false
		squash_left = def.air_roll_squash_s
		air_rolled.emit()
	_place(body, at)


## 0..1: how far the mid-air roll has driven him toward the teeth (0 when he is not rolling).
func air_roll_progress() -> float:
	return clampf(air_roll_t / maxf(def.air_roll_duration_s, 0.01), 0.0, 1.0) if air_rolling else 0.0


func _has_roll(body: Node3D) -> bool:
	var state: Object = body.get("game_state") as Object
	return state != null and bool(state.call("has_skill", "roll"))


func _tuning_value(body: Node3D, key: String, fallback: float) -> float:
	var tuning: Object = body.get("tuning") as Object
	return float(tuning.get(key)) if tuning != null else fallback


## Where he rests inside: the pan's middle, on the sauce.
func inside_spot(body: Node3D) -> Vector3:
	return Vector3(_boss.centre_x(), _boss.sauce_y() + float(body.get("body_half_height")) + 0.05, body.global_position.z)


## On the range's top beside the pan, `exit_gap_m` clear of its outer wall.
func _exit_point(body: Node3D, out: float) -> Vector3:
	var x: float = float(_wall_l.get("left")) - def.exit_gap_m - def.body_half_width_m if out < 0.0 \
		else float(_wall_r.get("right")) + def.exit_gap_m + def.body_half_width_m
	return Vector3(x, float(_stove.get("top")) + float(body.get("body_half_height")) + 0.02, body.global_position.z)


func _place(body: Node3D, at: Vector3) -> void:
	body.global_position = at
	if body.is_inside_tree():
		body.reset_physics_interpolation()


## He is no longer inside (out, dead, or this node is going away): shown again, the camera his.
func _finish(release_him: bool) -> void:
	if not inside:
		return
	inside = false
	airborne = false
	air_rolling = false
	squash_left = 0.0
	if is_instance_valid(_body):
		if hide_on_death:
			_body.set_meta("boss_absorbed", true) # he stays out of sight until his next life (KitchenArena shows him again)
		else:
			_body.visible = true
		if release_him and _body.get("held_by") == self:
			_body.call("release_grab")
	if is_instance_valid(_map) and is_instance_valid(_boss) and _map.get("camera_focus") == _boss.focus():
		_map.set("camera_focus", null)
	_body = null
	_map = null
