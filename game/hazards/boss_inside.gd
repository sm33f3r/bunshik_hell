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
## Task 3d-2c: a roll into the clenched mouth bounced him off (the side of the rim he rolled from).
signal bounced(side: float)

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const ActionGlyphsScript := preload("res://systems/action_glyphs.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const PrologueUiScript := preload("res://prologue/prologue_ui.gd")

## Task 3d-2c: his first successful mid-air roll of the session (the process, not a life or a save) retires the jump-and-roll hint.
static var attacked_this_session: bool = false

var def: DefScript
var enabled: bool = true
## He is inside, and the side he came in from (-1 = the left rim, +1 = the right rim).
var inside: bool = false
var side: float = -1.0
## The fight has him: absorbed, melting. No input does anything, and when he dies he stays hidden until the next life (BossFight sets both).
var locked: bool = false
var hide_on_death: bool = false
## Task 3d-5b: he came in pulled by the cheese grab, not by a roll (the fight takes no tooth for it). Set while `enter_by_grab` runs the entry's signal.
var entry_by_grab: bool = false
## Hopping inside (task 3d-1): in the air. The mid-air roll (3d-1b): rolling, the seconds it has run, and the squash of its impact (seconds still to run).
var airborne: bool = false
var air_rolling: bool = false
var air_roll_t: float = 0.0
var squash_left: float = 0.0

## The fight (BossFight sets it when it is built): the clench is its.
var fight: Object = null
## A roll pressed on the ground waits for a jump (def.roll_window_s): the seconds it still waits (< 0 = none) and the side it will take him out on.
var _exit_wait: float = -1.0
var _exit_side: float = -1.0
var _hint: Label3D = null
## Task 3d-5a (the cheese shell): sealed in (MELTED or HARD cheese), the roll does not take him out: the left-right wiggle does (the same count of alternations as the squirm: systems/wiggle.gd) and the existing
## wiggle meter (prologue/prologue_ui.gd) shows it. None while he is not sealed.
var _wiggle: WiggleScript = null
var _wiggle_ui: Node = null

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
	if fight != null and (String(fight.call("shell_roll_into")) == "bounce" or bool(fight.call("is_clenched"))):
		# The mouth is clenched (he has just come out), or the cheese shell is HARD (it cracks) or re-melting: the roll bounces off it, back up onto the rim. No entry, no tooth, no harm.
		if bool(body.call("toss", Vector2(from_side * def.clench_bounce_m_s.x, def.clench_bounce_m_s.y))):
			bounced.emit(from_side)
		return
	_enter(body, from_side)


## Task 3d-5b: the cheese grab has pulled him to the pan: in, from the side he was on. The caller has let go of him (`release_grab`) first. No roll: no tooth, no crack; the absorb meter and the
## sealed-in rules are the usual ones. False when he cannot be taken in (not risen, already in, held by something else, dead).
func enter_by_grab(body: Node3D, from_side: float) -> bool:
	if not enabled or inside or not is_instance_valid(_boss) or _boss.rise < 0.999:
		return false
	entry_by_grab = true
	_enter(body, from_side)
	entry_by_grab = false
	return inside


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
	_exit_wait = -1.0
	body.visible = false
	_place(body, inside_spot(body))
	_map = get_tree().get_first_node_in_group("prologue_map")
	if _map != null:
		_map.set("camera_focus", _boss.focus())
	_make_hint()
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
	_refresh_hint(body)
	if Engine.get_physics_frames() <= _enter_frame:
		return
	var sealed: bool = fight != null and bool(fight.call("shell_sealed"))
	if _step_wiggle(body, sealed):
		return
	var rolled: bool = GameplayInputScript.just_pressed(&"roll")
	if not airborne and GameplayInputScript.just_pressed(&"jump"):
		airborne = true
		_vy = _tuning_value(body, "jump_velocity", 11.5)
		if _exit_wait >= 0.0:
			_exit_wait = -1.0 # a roll just before the jump: it was the mid-air roll after all
			rolled = true
	if _exit_wait >= 0.0:
		_exit_wait -= delta
		if _exit_wait < 0.0:
			if not sealed:
				_leave(body, _exit_side)
			return
	if not rolled:
		return
	if airborne:
		if not air_rolling and _has_roll(body):
			air_rolling = true # the roll input in the air is the mid-air roll
			air_roll_t = 0.0
		return
	if _exit_wait >= 0.0 or sealed:
		return # (sealed in cheese: the roll on the ground is no way out)
	var out: float = side
	var push: float = Input.get_axis(&"move_left", &"move_right")
	if absf(push) > def.exit_deadzone:
		out = signf(push)
	_exit_side = out
	_exit_wait = maxf(def.roll_window_s, 0.0) # a jump inside this window makes it the mid-air roll; else it is the exit
	if _exit_wait <= 0.0:
		_leave(body, out)


## Task 3d-5a: sealed in, the wiggle is the way out: out on the side the stick points to (else the side of his last press). True when he has left.
func _step_wiggle(body: Node3D, sealed: bool) -> bool:
	if not sealed:
		_free_wiggle()
		return false
	if _wiggle == null:
		_wiggle = WiggleScript.new(maxi(int(fight.call("wiggle_required")), 2))
		_make_wiggle_ui()
	if GameplayInputScript.just_pressed(&"move_left"):
		_wiggle.press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		_wiggle.press(1)
	if _wiggle_ui != null:
		_wiggle_ui.call("set_wiggle", true, _wiggle.progress(), 1.0)
	if not _wiggle.done():
		return false
	var out: float = signf(float(_wiggle.last_dir)) if _wiggle.last_dir != 0 else side
	var push: float = Input.get_axis(&"move_left", &"move_right")
	if absf(push) > def.exit_deadzone:
		out = signf(push)
	_leave(body, out)
	return true


## How far the wiggle is (0..1; 0 when he is not sealed in), and whether its meter shows.
func wiggle_progress() -> float:
	return _wiggle.progress() if _wiggle != null else 0.0


func wiggle_shown() -> bool:
	return _wiggle_ui != null and bool(_wiggle_ui.call("wiggle_visible"))


func _make_wiggle_ui() -> void:
	if _wiggle_ui != null:
		return
	_wiggle_ui = PrologueUiScript.new()
	_wiggle_ui.name = "WiggleMeter"
	add_child(_wiggle_ui)


func _free_wiggle() -> void:
	_wiggle = null
	if _wiggle_ui != null:
		remove_child(_wiggle_ui)
		_wiggle_ui.queue_free()
		_wiggle_ui = null


## The exit: out on the range's top beside the pan, on the side `out`.
func _leave(body: Node3D, out: float) -> void:
	_exit_wait = -1.0
	_place(body, _exit_point(body, out))
	body.call("release_grab")
	body.set("grounded", true) # he stands on the range's top
	body.set("facing", out)
	_finish(false)
	if def.exit_rolls:
		body.call("request_roll")
	left.emit(out)


## Task 3d-4 (the cheese order): the boss spits him out on the side he came in, onto the range's top beside the pan, not rolling and not held. No clench follows (the order is on). False when he is not inside.
func eject() -> bool:
	if not inside or not is_instance_valid(_body):
		return false
	var body: Node3D = _body
	locked = false
	hide_on_death = false
	_place(body, _exit_point(body, side))
	body.call("release_grab")
	body.set("grounded", true)
	body.set("facing", side)
	_finish(false)
	return true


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


# --- The hint (task 3d-2c) -------------------------------------------------------------------------------

## Until his first successful mid-air roll of the session: the jump's key or button over him, and while he is in the air the roll's (what the device in use calls them, from the input map: no words).
func _make_hint() -> void:
	if attacked_this_session or _hint != null:
		return
	_hint = Label3D.new()
	_hint.name = "JumpRollHint"
	_hint.top_level = true
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.no_depth_test = true
	_hint.fixed_size = false
	_hint.font_size = def.hint_font_size
	_hint.pixel_size = def.hint_pixel_size
	_hint.modulate = def.hint_color
	_hint.outline_size = 12
	add_child(_hint)


func _refresh_hint(body: Node3D) -> void:
	if _hint == null:
		return
	if attacked_this_session:
		_free_hint()
		return
	var pad: bool = false
	var map: Node = _map if is_instance_valid(_map) else get_tree().get_first_node_in_group("prologue_map")
	if map != null:
		var flow: Variant = map.get("flow")
		if flow != null:
			pad = bool(flow.get("using_pad"))
	_hint.text = "[%s]" % ActionGlyphsScript.glyph("roll" if airborne else "jump", pad)
	_hint.global_position = body.global_position + Vector3(0.0, def.hint_height_m, 0.0)
	_hint.visible = true


## The hint now: "" when none shows.
func hint_text() -> String:
	return _hint.text if _hint != null and _hint.visible else ""


func _free_hint() -> void:
	if _hint != null:
		remove_child(_hint)
		_hint.queue_free()
		_hint = null


## His mid-air roll hit the mouth (BossFight): the hint has done its job for the whole session.
func note_attack_landed() -> void:
	attacked_this_session = true
	_free_hint()


## A new session (tests).
static func reset_session() -> void:
	attacked_this_session = false


## He is no longer inside (out, dead, or this node is going away): shown again, the camera his.
func _finish(release_him: bool) -> void:
	if not inside:
		return
	inside = false
	airborne = false
	air_rolling = false
	squash_left = 0.0
	_exit_wait = -1.0
	_free_hint()
	_free_wiggle()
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
