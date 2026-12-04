extends "res://hazards/strike_zone.gd"
## Chopsticks: other customers' metal ones (Roster §5 hazard) and the kitchen workers' wooden ones. A shadow, then
## a pinch from above. They only GRAB, they never stab or hurt (the toothpick is the stab, see toothpick.gd).
## If it catches him it GRABS and lifts him; he wiggles left/right to get free (easy: a few presses,
## the same alternation rule as the prologue's pick, see systems/wiggle.gd), and while he is held
## nothing else can hurt him. It also picks up enemies in the strike (a 만두 is lifted off-screen and
## is gone). Cannot be destroyed. Numbers: data/hazards/chopsticks.tres.

signal grabbed
signal released(reason: String)

const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const ChopsticksDefScript := preload("res://hazards/chopsticks_def.gd")

## The def as chopsticks data.
var cdef: ChopsticksDefScript:
	get: return def as ChopsticksDefScript

var held: bool = false
var hold_time: float = 0.0
var wiggle: WiggleScript = null
## Whose pair it is: the hot container of the same worker (group "hot_containers") is where it throws him.
var worker_id: String = ""
## It is carrying him to the container (no wiggle counts any more), and how many times it has thrown him.
var throwing: bool = false
var throws: int = 0
## A strand dangles from the tip (a later 라면 is about to drop): the clock waits.
var strand_out: bool = false

var _held_player: Node3D = null
var _tool: Node3D
var _strand: Node3D
var _lift_target_y: float = 0.0
var _throw_time: float = 0.0
var _throw_from: Vector3 = Vector3.ZERO
var _throw_to: Vector3 = Vector3.ZERO


func _busy() -> bool:
	return held or strand_out


func _physics_process(delta: float) -> void:
	super(delta)
	if held:
		step_hold(delta)


## The hold: lift him, count his wiggles, let go after hold_max_s. Public so tests can drive it.
func step_hold(delta: float) -> void:
	if not held:
		return
	if _held_player == null or not is_instance_valid(_held_player) or _held_player.get("held_by") != self:
		release("lost")
		return
	hold_time += delta
	if throwing:
		_step_throw(delta)
		return
	var y: float = _held_player.global_position.y
	_held_player.global_position.y = move_toward(y, _lift_target_y, cdef.lift_speed_mps * delta)
	_follow_held()
	if GameplayInputScript.just_pressed(&"move_left"):
		wiggle_press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		wiggle_press(1)
	if held and cdef.throw_after_s > 0.0 and hold_time >= cdef.throw_after_s and _begin_throw():
		return
	if held and hold_time >= cdef.hold_max_s:
		release("timeout")


func wiggle_press(dir: int) -> void:
	if held and not throwing and wiggle.press(dir):
		release("wiggle")


## The hot container of this worker nearest to where he is held (null = it has none: then it only lets go when its time is up).
func container() -> Node3D:
	if not is_inside_tree() or worker_id == "":
		return null
	var best: Node3D = null
	var best_d: float = INF
	var from_x: float = _held_player.global_position.x if _held_player != null and is_instance_valid(_held_player) else _origin().x
	for node: Node in get_tree().get_nodes_in_group("hot_containers"):
		var box: Node3D = node as Node3D
		if box == null or String(box.get_meta("worker_id", "")) != worker_id:
			continue
		var d: float = absf(box.global_position.x - from_x)
		if d < best_d:
			best_d = d
			best = box
	return best


## Starts carrying him over the container. False when there is none.
func _begin_throw() -> bool:
	var target: Node3D = container()
	if target == null or _held_player == null:
		return false
	var half: float = float(_held_player.get("body_half_height")) if _held_player.get("body_half_height") != null else 0.32
	throwing = true
	_throw_time = 0.0
	_throw_from = _held_player.global_position
	_throw_to = target.call("drop_point", cdef.throw_clearance_m, half)
	_throw_to.y = maxf(_throw_to.y, _throw_from.y) # never down: it carries him over the rim, not into it
	return true


func _step_throw(delta: float) -> void:
	_throw_time += delta
	var t: float = clampf(_throw_time / maxf(cdef.throw_carry_s, 0.01), 0.0, 1.0)
	_held_player.global_position = _throw_from.lerp(_throw_to, t)
	_follow_held()
	if t < 1.0:
		return
	var target: Node3D = container()
	if target != null:
		target.call("begin_catch", _held_player)
	throws += 1
	release("thrown")


func _on_strike() -> void:
	_show_tool()
	var player: Node3D = _find_player()
	if player != null and under_strike(_xy(player), 0.5) and _catch_player(player):
		held = true
		hold_time = 0.0
		wiggle = WiggleScript.new(cdef.wiggle_required)
		_held_player = player
		_lift_target_y = player.global_position.y + cdef.lift_m
		grabbed.emit()
	for enemy: Node3D in enemies_under_strike():
		if cdef.takes_enemy_ids.has(String((enemy.get("def") as Resource).get("id"))):
			enemy.call("take_away", cdef.enemy_lift_m, cdef.enemy_lift_s)


## The pinch on him: it only grabs, and not while he is in his i-frames, dead or already held.
func _catch_player(player: Node3D) -> bool:
	if bool(player.call("is_invulnerable")):
		return false
	return bool(player.call("grab", self))


## Lets go of him (he falls) and the chopsticks go back up.
func release(reason: String) -> void:
	if not held:
		return
	held = false
	throwing = false
	if _held_player != null and is_instance_valid(_held_player):
		_held_player.call("release_grab")
	_held_player = null
	_hide_tool()
	released.emit(reason)


func _on_recover() -> void:
	if not held:
		_hide_tool()


func _hide_picture() -> void:
	super()
	if not held:
		_hide_tool()


func _build_picture() -> void:
	super()
	_tool = Node3D.new()
	_tool.name = "Tool"
	add_child(_tool)
	var length: float = stick_length_m()
	for i: int in 2:
		var stick: MeshInstance3D = PrologueSetScript.add_mesh(_tool, "Stick%d" % i,
			PrologueSetScript.box_mesh(Vector3(cdef.stick_thickness_m, length, cdef.stick_thickness_m)), cdef.stick_color,
			Vector3((float(i) - 0.5) * strike_width_m() * 0.5, length * 0.5, 0.0))
		if cdef.stick_length_cm > 0.0: # a person's: the tips apart, closing up into the fingers
			var lean: float = atan2(strike_width_m() * 0.18, length)
			stick.rotation.z = lean if i == 0 else -lean
	_tool.visible = false
	# A strand of noodle hanging off the tips: only shown as the telegraph of a later 라면 (see begin_telegraph).
	_strand = Node3D.new()
	_strand.name = "Strand"
	add_child(_strand)
	PrologueSetScript.add_mesh(_strand, "Noodle", PrologueSetScript.box_mesh(Vector3(0.14, cdef.strand_length_m, 0.14)),
		Color(0.95, 0.78, 0.3), Vector3(0.0, -cdef.strand_length_m * 0.5, 0.0))
	_strand.visible = false


func stick_length_m() -> float:
	return cdef.stick_length_cm * _scale() if cdef.stick_length_cm > 0.0 else def.strike_height_m + 6.0


## Is the tool (the pinch, the hold or the dangling strand) in the picture?
func tool_shown() -> bool:
	return _tool != null and _tool.visible


## Where a hand holds the sticks now (world space): three quarters up them.
func grip_point() -> Vector3:
	var tips: Vector3 = _tool.global_position if _tool.is_inside_tree() else _tool.position
	return tips + Vector3(0.0, stick_length_m() * 0.75, 0.0)


## A person's sticks stay on whoever they hold.
func _follow_held() -> void:
	if cdef.stick_length_cm > 0.0 and _tool != null and _held_player != null and _tool.is_inside_tree():
		_tool.global_position = _held_player.global_position - Vector3(0.0, 0.1, 0.0)


func _show_tool() -> void:
	if _tool != null:
		_tool.visible = true
		_tool.global_position = Vector3(strike_x, _origin().y, _origin().z)


func _hide_tool() -> void:
	if _tool != null:
		_tool.visible = false


# --- A source of later 라면 (see enemies/ramen_spawner.gd) --------------------------------------------------

func source_kind() -> String:
	return "chopsticks"


func source_id() -> String:
	return String(name)


## Only while it is waiting between strikes, not holding him and not already dangling a strand.
func can_source() -> bool:
	return phase == Phase.COOLDOWN and not held and not strand_out


## A strand slips down off the tips and dangles for a while: the clock waits meanwhile.
func begin_telegraph(_seconds: float) -> void:
	strand_out = true
	var tip: Vector3 = Vector3(_origin().x, _origin().y + def.strike_height_m + cdef.strand_length_m, _origin().z)
	if _tool != null:
		_tool.visible = true
		_tool.global_position = tip
	if _strand != null:
		_strand.visible = true
		_strand.global_position = tip


func end_telegraph() -> void:
	strand_out = false
	if _strand != null:
		_strand.visible = false
	if not held:
		_hide_tool()


## Where the strand lets go: over the middle of its zone, just under the tip.
func emerge_point() -> Vector3:
	return Vector3(_origin().x, _origin().y + def.strike_height_m + 0.2, _origin().z)


## A new life: nothing held, nothing dangling.
func reset() -> void:
	if held:
		release("lost")
	throwing = false
	end_telegraph()
	start()
