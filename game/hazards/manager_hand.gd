extends Node3D
## The manager's hand (task 3c-iii-b2a, jointed arm in b2a-fix; ManagerThrowDef): a fat old man's arm, nothing more of him is seen. When the 떡 falls through the loft rat's
## hole and is at the catch height, the open hand comes in from the left, closes on him, lifts him toward the top of the screen, holds him for a sniff (a placeholder
## puff, no text), winds up and throws him: a fixed, fast, high arc over a strip of non-solid kitchen clutter. Then the picture cuts (MapFlow.begin_cut) to the
## boss arena, where he comes down at a fixed point and his input returns.
## He is held (Ddeok.grab) from the catch to the landing: no input, no damage, nothing hurts him. It plays once per session (GameState.manager_throw_played, never
## saved): it is set at the landing, so a section reset in the middle only lets go of him and the catching area catches him again (no soft lock). Anywhere
## in the catching area under the catch height is a catch, so he cannot be left standing on that floor.
## The arm (manager_arm.gd) is a chain of joints whose angles blend between poses in the data, a pair for each phase; the 떡's path is the throw's own, and the shoulder
## (off the picture) follows so that the grip point stays on it. Gray box. The node stands on the catching floor at the hole; it is a spawn of its section (built anew each life) and answers set_enabled(on): off, it holds still.

const DefScript := preload("res://hazards/manager_throw_def.gd")
const ClutterDefScript := preload("res://hazards/manager_throw_clutter_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const ArmScript := preload("res://hazards/manager_arm.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

enum Phase { IDLE, ENTER, LIFT, SNIFF, WINDUP, SWING, FLIGHT, CUT, LAND, DONE }

signal caught
signal thrown
signal landed

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
var phase: Phase = Phase.IDLE
## Seconds into the phase.
var phase_t: float = 0.0
## Tests: him, instead of the node of the group "player".
var target: Node3D = null

var _game_state: Object = null
var _flow: Node = null
var _camera: Node = null
var _zone_left: float = 0.0
var _zone_right: float = 0.0
var _catch_y: float = 0.0
var _origin_x: float = 0.0
var _floor_top: float = 0.0
var _depth_m: float = 0.0
var _hand_z: float = 0.0
var _arena_left: float = 0.0
var _arena_top: float = 0.0
var _caught_at: Vector2 = Vector2.ZERO
var _top: Vector2 = Vector2.ZERO
var _hand_pos: Vector2 = Vector2.ZERO
var _vy: float = 0.0
var _hold: Node3D = null
var _arm: ArmScript = null
var _puffs: Array[MeshInstance3D] = []
var _clutter: Node3D = null
var _saved_follow_speed: float = -1.0
var _bound: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("manager_hand")


func _exit_tree() -> void:
	_restore_camera()
	var body: Node3D = _player()
	if body != null and body.get("held_by") == self:
		body.call("release_grab") # a reset in the middle of it: let go of him, the catching area catches him again


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * _scale()


## Called by the section builder once the section is out: the catching zone, the hand and the clutter are made.
func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	if def == null:
		return
	var lane: Object = builder.call("platform", def.floor_platform_id)
	var loft: Object = builder.call("platform", def.loft_platform_id)
	var arena: Object = builder.call("platform", def.arena_floor_id)
	if lane == null or loft == null:
		push_warning("manager hand: no platform '%s' or '%s'" % [def.floor_platform_id, def.loft_platform_id])
		return
	if m_per_cm <= 0.0:
		m_per_cm = float(builder.get("m_per_cm"))
	_game_state = builder.get("game_state")
	_flow = builder.get_parent()
	_camera = _flow.get("camera") if _flow != null else null
	_floor_top = float(lane.get("top"))
	_zone_left = float(loft.get("right"))
	_zone_right = float(lane.get("right"))
	_catch_y = _floor_top + def.catch_height_m
	_origin_x = float(loft.get("right"))
	_depth_m = float(builder.get("depth_m"))
	if arena != null:
		_arena_left = float(arena.get("left"))
		_arena_top = float(arena.get("top"))
	_build()
	_bound = true


## The 떡's body (null = none).
func _player() -> Node3D:
	if target != null:
		return target
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


## Where the catching zone is: x from the loft's right end to the catching floor's right end, under the catch height.
func zone() -> Rect2:
	return Rect2(_zone_left, _floor_top, _zone_right - _zone_left, def.catch_height_m)


func catch_y() -> float:
	return _catch_y


func playing() -> bool:
	return phase != Phase.IDLE and phase != Phase.DONE


func set_enabled(on: bool) -> void:
	enabled = on


func _played() -> bool:
	return _game_state != null and bool(_game_state.get("manager_throw_played"))


# --- The sequence -----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null or not _bound:
		return
	match phase:
		Phase.IDLE:
			_watch()
		Phase.ENTER:
			_run(delta, def.enter_s, Phase.LIFT)
		Phase.LIFT:
			_run(delta, def.lift_s, Phase.SNIFF)
		Phase.SNIFF:
			_run(delta, def.sniff_s, Phase.WINDUP)
		Phase.WINDUP:
			_run(delta, def.windup_s, Phase.SWING)
		Phase.SWING:
			_run(delta, def.swing_s, Phase.FLIGHT)
		Phase.FLIGHT:
			_run(delta, def.flight_s, Phase.CUT)
		Phase.LAND:
			_step_land(delta)
	_retreat_step()


## The catching area: the 떡 under the catch height, in it, not already held, and the throw not played yet this session.
func _watch() -> void:
	if _played() or _game_state == null:
		return
	var body: Node3D = _player()
	if body == null or bool(body.get("controlled")) or body.get("held_by") != null or String(body.call("state_name")) == "dead":
		return
	var at: Vector3 = body.global_position
	if at.x < _zone_left or at.x > _zone_right or at.y > _catch_y:
		return
	if not bool(body.call("grab", self)):
		return
	body.set("facing", 1.0)
	_hold = body
	_caught_at = Vector2(at.x, at.y)
	_top = _caught_at + Vector2(0.0, def.lift_m)
	_arm.visible = true
	_pose_between("reach", "reach", 1.0)
	_set_hand(_caught_at + Vector2(-def.enter_from_m, 0.0))
	_enter_phase(Phase.ENTER)
	caught.emit()


func _enter_phase(next: Phase) -> void:
	phase = next
	phase_t = 0.0
	match next:
		Phase.FLIGHT:
			_use_flight_camera()
			thrown.emit()
		Phase.CUT:
			_restore_camera()
			if _flow != null and _flow.has_method("begin_cut"):
				_flow.call("begin_cut", Callable(self, "_on_black"))
			else:
				_on_black()


## One tick of a timed phase: the poses, then the next phase when its time is up.
func _run(delta: float, seconds: float, next: Phase) -> void:
	phase_t += delta
	var u: float = 1.0 if seconds <= 0.0 else clampf(phase_t / seconds, 0.0, 1.0)
	var s: float = u * u * (3.0 - 2.0 * u)
	var hand: Vector2 = _hand_pos
	var body_at: Vector2 = _caught_at
	match phase:
		Phase.ENTER:
			hand = _caught_at + Vector2(-def.enter_from_m * (1.0 - s), 0.0)
		Phase.LIFT:
			hand = _caught_at + Vector2(0.0, def.lift_m * s)
			body_at = hand
		Phase.SNIFF:
			hand = _top + Vector2(0.0, 0.25 * sin(u * TAU * 2.0))
			body_at = hand
			_puff_step(u)
		Phase.WINDUP:
			hand = _top + Vector2(-def.windup_back_m * s, def.windup_up_m * s)
			body_at = hand
		Phase.SWING:
			var from: Vector2 = _top + Vector2(-def.windup_back_m, def.windup_up_m)
			hand = from.lerp(_top, u * u)
			body_at = hand
		Phase.FLIGHT:
			body_at = _top + def.arc(u)
			hand = _top
	if phase != Phase.FLIGHT:
		_run_pose(u)
		_set_hand(hand)
	if _hold != null and is_instance_valid(_hold):
		var z: float = (_depth_m * 0.5 + def.flight_front_m) if phase == Phase.FLIGHT else 0.0
		_hold.global_position = Vector3(body_at.x, body_at.y, z)
		_hold.set("velocity", Vector3.ZERO)
		if phase_t <= delta * 1.5:
			_hold.call("reset_physics_interpolation") # the first tick of a phase: no blending from the old pose
	if phase_t >= seconds:
		_enter_phase(next)


## After the release the hand pulls back out of the picture.
func _retreat_step() -> void:
	if phase != Phase.FLIGHT and phase != Phase.CUT and phase != Phase.LAND:
		return
	var seconds: float = maxf(def.retreat_s, 0.01)
	var travelled: float = phase_t if phase == Phase.FLIGHT else def.flight_s
	var u: float = clampf(travelled / seconds, 0.0, 1.0)
	if phase == Phase.FLIGHT:
		_flight_pose()
		_set_hand(_top + Vector2(-def.enter_from_m * u * u, 0.0))
	if u >= 1.0 and _arm != null:
		_arm.visible = false


## Behind the black screen: he is in the boss arena over the landing point (the hand stays behind).
func _on_black() -> void:
	if _hold == null or not is_instance_valid(_hold):
		return
	var at: Vector3 = Vector3(_arena_left + def.landing_along_m, _arena_top + float(_hold.get("body_half_height")) + def.landing_drop_m, 0.0)
	if _flow != null and _flow.has_method("cut_move_player"):
		_flow.call("cut_move_player", at)
	else:
		_hold.global_position = at
		_hold.call("reset_physics_interpolation")
	_arm.visible = false
	_vy = 0.0
	phase = Phase.LAND
	phase_t = 0.0


## The last stretch of the fall, scripted (so he comes down at the fixed point), then his input returns.
func _step_land(delta: float) -> void:
	phase_t += delta
	var body: Node3D = _hold
	if body == null or not is_instance_valid(body):
		phase = Phase.DONE
		return
	var tuning: Object = body.get("tuning")
	var gravity: float = 30.0
	if tuning != null and float(tuning.get("gravity")) > 0.0:
		gravity = float(tuning.get("gravity")) * float(tuning.get("fall_gravity_scale"))
	_vy -= gravity * delta
	var y: float = body.global_position.y + _vy * delta
	var rest: float = _arena_top + float(body.get("body_half_height")) + 0.02
	if y <= rest:
		y = rest
		body.global_position = Vector3(body.global_position.x, y, 0.0)
		_finish()
		return
	body.global_position = Vector3(body.global_position.x, y, 0.0)


func _finish() -> void:
	phase = Phase.DONE
	if _game_state != null:
		_game_state.set("manager_throw_played", true)
	var body: Node3D = _hold
	_hold = null
	if body != null and is_instance_valid(body):
		body.call("release_grab") # his input returns
	landed.emit()


func _use_flight_camera() -> void:
	if _camera != null and is_instance_valid(_camera):
		_saved_follow_speed = float(_camera.get("follow_speed"))
		_camera.set("follow_speed", def.camera_follow_speed)


func _restore_camera() -> void:
	if _saved_follow_speed >= 0.0 and _camera != null and is_instance_valid(_camera):
		_camera.set("follow_speed", _saved_follow_speed)
	_saved_follow_speed = -1.0


# --- The picture ------------------------------------------------------------------------------------------

## Puts the grip point (where the 떡 is held) at `at`: the shoulder, off the picture, is wherever the arm's present angles need it to be.
func _set_hand(at: Vector2) -> void:
	_hand_pos = at
	if _arm != null:
		var grip: Vector2 = _arm.grip_offset()
		_arm.global_position = Vector3(at.x - grip.x, at.y - grip.y, _hand_z)


## The arm of this phase, `u` (0..1) of the way through it (the poses' ids are ManagerThrowDef.PHASE_POSES).
func _run_pose(u: float) -> void:
	var tip: float = 0.0
	var key: String = ""
	match phase:
		Phase.ENTER:
			key = "enter"
		Phase.LIFT:
			key = "lift"
		Phase.SNIFF:
			key = "sniff"
			tip = def.sniff_wrist_tip_deg * sin(u * TAU * 2.0) # the wrist tips him back and forth
		Phase.WINDUP:
			key = "windup"
		Phase.SWING:
			key = "swing"
		_:
			return
	var ids: Array = DefScript.PHASE_POSES[key]
	_pose_between(String(ids[0]), String(ids[1]), u, tip)


## After the release: the arm goes on past it (follow), then withdraws (retreat), in the time of `retreat_s`.
func _flight_pose() -> void:
	var follow: float = clampf(def.follow_s, 0.01, maxf(def.retreat_s - 0.01, 0.01))
	if phase_t < follow:
		var ids: Array = DefScript.PHASE_POSES["follow"]
		_pose_between(String(ids[0]), String(ids[1]), phase_t / follow)
	else:
		var ids: Array = DefScript.PHASE_POSES["retreat"]
		_pose_between(String(ids[0]), String(ids[1]), (phase_t - follow) / maxf(def.retreat_s - follow, 0.01))


func _pose_between(from_id: String, to_id: String, u: float, wrist_extra_deg: float = 0.0) -> void:
	if _arm != null:
		_arm.apply(def.pose(from_id), def.pose(to_id), u, wrist_extra_deg)


## The jointed arm (tests: its joint angles and curl).
func arm() -> Node3D:
	return _arm


func _build() -> void:
	for child: Node in get_children():
		child.queue_free()
	_puffs.clear()
	var fist_w: float = _cm(def.fist_width_cm)
	_hand_z = _depth_m * 0.5 + def.hand_front_m + fist_w * 0.5
	_arm = ArmScript.new()
	_arm.name = "Hand"
	_arm.top_level = true
	_arm.visible = false
	add_child(_arm)
	_arm.build(def, _scale())
	var puff_size: float = _cm(def.puff_cm)
	for i: int in def.sniff_puffs:
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Puff%d" % i
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = puff_size * 0.5
		sphere.height = puff_size
		puff.mesh = sphere
		puff.material_override = _puff_material()
		puff.top_level = true
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)
	_build_clutter()


func _puff_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## The placeholder sniff: each puff drifts in toward the fist and fades, one after another.
func _puff_step(u: float) -> void:
	var count: int = _puffs.size()
	for i: int in count:
		var span: float = 1.0 / float(maxi(count, 1))
		var local: float = (u - float(i) * span) / span
		var puff: MeshInstance3D = _puffs[i]
		if local <= 0.0 or local >= 1.0:
			puff.visible = false
			continue
		puff.visible = true
		var away: float = (1.0 - local) * 2.2
		puff.global_position = Vector3(_hand_pos.x + def_fist_half() + away, _hand_pos.y + 0.3 + away * 0.4, _hand_z + 0.3)
		puff.scale = Vector3.ONE * (1.0 + (1.0 - local) * 0.8)


func def_fist_half() -> float:
	return _cm(def.fist_width_cm) * 0.5


## The strip of non-solid kitchen clutter along the flight: gray-box pots, crates and shelf boards behind the character lane.
func _build_clutter() -> void:
	_clutter = Node3D.new()
	_clutter.name = "Clutter"
	add_child(_clutter)
	for item: ClutterDefScript in def.clutter:
		var w: float = _cm(item.width_cm)
		var h: float = _cm(item.height_cm)
		var z: float = LaneRulesScript.decor_z("behind", _depth_m, def.clutter_gap_m, w)
		var x: float = _origin_x + item.x_m
		var y: float = _floor_top + _cm(item.y_cm) + h * 0.5
		var at: Vector3 = Vector3(x - global_position.x, y - global_position.y, z)
		match item.kind:
			"pot":
				SetScript.add_mesh(_clutter, "Pot", SetScript.cylinder_mesh(w * 0.5, w * 0.5, h), Color(0.42, 0.44, 0.48), at)
			"shelf":
				SetScript.add_mesh(_clutter, "Shelf", SetScript.box_mesh(Vector3(w, h, w * 0.5)), Color(0.45, 0.36, 0.26), at)
			_:
				SetScript.add_mesh(_clutter, "Crate", SetScript.box_mesh(Vector3(w, h, w)), Color(0.55, 0.43, 0.28), at)
