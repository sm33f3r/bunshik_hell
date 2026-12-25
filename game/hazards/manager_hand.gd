extends Node3D
## The manager's hand (task 3c-iii-b2a, jointed arm in b2a-fix, the cup in b2a-catch; ManagerThrowDef): a fat old man's arm, nothing more of him is seen. When the 떡 falls through the loft rat's
## hole, the open hand comes in from the left at once (CUP), palm up, to a point under his fall line and waits there (it follows his x at a limited speed); he falls under normal gravity, free, until his
## feet meet the palm (contact: input locks, grab(), the hand dips with the impact and the fingers close, ENTER). Then it lifts him, lifts him toward the top of the screen, holds him while he says his line (voice and subtitle, from the catch), winds up and throws him: a fixed, fast, high arc over a strip of non-solid kitchen clutter. Then the picture cuts (MapFlow.begin_cut) to the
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
const MessageFontScript := preload("res://systems/message_font.gd")

enum Phase { IDLE, CUP, ENTER, LIFT, HOLD, WINDUP, SWING, FLIGHT, CUT, LAND, DONE }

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
## The hand's grip point where the catch pose rests, and how far the hand is from it at contact (it slides there during the dip).
var _enter_offset: Vector2 = Vector2.ZERO
var _cup_x: float = 0.0
var _top: Vector2 = Vector2.ZERO
var _hand_pos: Vector2 = Vector2.ZERO
var _vy: float = 0.0
var _hold: Node3D = null
var _arm: ArmScript = null
## Seconds since the catch moment (the fingers closing); -1 = not yet.
var _line_t: float = -1.0
## The hold's length this time: `hold_s`, or longer until the line has finished.
var _hold_len: float = 0.0
var _line_voice_started: bool = false
var _line_audio: AudioStream = null
var _subtitle_layer: CanvasLayer = null
var _subtitle_label: Label = null
var _voice_started_here: bool = false
var _clutter: Node3D = null
var _saved_follow_speed: float = -1.0
var _bound: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("manager_hand")


func _exit_tree() -> void:
	_restore_camera()
	_end_line()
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
	var arena: Object = builder.call("platform", def.landing_platform_id)
	if arena == null:
		arena = builder.call("platform", def.arena_floor_id)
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
		Phase.CUP:
			_cup_step(delta)
		Phase.ENTER:
			_run(delta, def.enter_s, Phase.LIFT)
		Phase.LIFT:
			_run(delta, def.lift_s, Phase.HOLD)
		Phase.HOLD:
			_run(delta, _hold_len, Phase.WINDUP)
		Phase.WINDUP:
			_run(delta, def.windup_s, Phase.SWING)
		Phase.SWING:
			_run(delta, def.swing_s, Phase.FLIGHT)
		Phase.FLIGHT:
			_run(delta, def.flight_s, Phase.CUT)
		Phase.LAND:
			_step_land(delta)
	_retreat_step()
	_line_step(delta)


## The catching area: the 떡 in it, not already held, and the throw not played yet this session. Falling in it: the hand starts to come in (CUP). Already under the palm's
## height (he stands on that floor, or came in low): the hand catches him at once, sliding in from the left (no soft lock).
func _watch() -> void:
	if _played() or _game_state == null:
		return
	var body: Node3D = _player()
	if body == null or bool(body.get("controlled")) or body.get("held_by") != null or String(body.call("state_name")) == "dead":
		return
	var at: Vector3 = body.global_position
	if at.x < _zone_left or at.x > _zone_right:
		return
	if at.y > _catch_y:
		if bool(body.get("grounded")) or _fall_speed(body) >= 0.0:
			return # not falling: on the loft's far side, or jumping up
		_cup_x = at.x
		_arm.visible = true
		_pose_between("reach", "reach", 1.0)
		_set_hand(Vector2(_cup_x - def.enter_from_m, _catch_y))
		_enter_phase(Phase.CUP)
		return
	_contact(body, Vector2(at.x, at.y), Vector2(at.x - def.enter_from_m, at.y))


## Contact is due when his centre (feet on the palm) reaches the palm's height, counting this tick's fall so no frame goes through it; or when he stands under it. Height alone,
## above the palm, is never a catch.
func contact_due(centre_y: float, vertical_speed: float, delta: float, grounded: bool) -> bool:
	return centre_y + minf(vertical_speed * delta, 0.0) <= _catch_y or (grounded and centre_y <= _catch_y)


func _fall_speed(body: Node3D) -> float:
	return (body.get("velocity") as Vector3).y


## CUP: the hand slides in palm up to the point under him, follows his x at a limited speed, and waits; contact when his feet meet the palm. He is not touched.
func _cup_step(delta: float) -> void:
	phase_t += delta
	var body: Node3D = _player()
	if body == null or not is_instance_valid(body) or String(body.call("state_name")) == "dead" or body.get("held_by") != null or bool(body.get("controlled")):
		_cancel_cup()
		return
	var at: Vector3 = body.global_position
	_cup_x = move_toward(_cup_x, at.x, def.cup_track_speed_m_s * delta)
	var u: float = 1.0 if def.cup_in_s <= 0.0 else clampf(phase_t / def.cup_in_s, 0.0, 1.0)
	var s: float = u * u * (3.0 - 2.0 * u)
	_pose_between("reach", "cup", u)
	var hand_at: Vector2 = Vector2(_cup_x - def.enter_from_m * (1.0 - s), _catch_y)
	_set_hand(hand_at)
	# His feet meet the palm: his centre reaches the grip point (this tick's fall included, so no frame goes through it). Anywhere under the palm's height is a contact too.
	if contact_due(at.y, _fall_speed(body), delta, bool(body.get("grounded"))):
		var on_palm: Vector2 = Vector2(at.x, _catch_y if at.y > _catch_y - 1.0 else at.y) # a landing in the palm is put exactly on it
		_contact(body, on_palm, hand_at)


## He left the area or died while the hand waited: it withdraws, ready for the next fall.
func _cancel_cup() -> void:
	_arm.visible = false
	phase = Phase.IDLE
	phase_t = 0.0


## Contact: his feet meet the palm (the hand's grip point `caught_at`). Input locks, grab() takes him, the dip and the closing fingers begin.
func _contact(body: Node3D, caught_at: Vector2, hand_from: Vector2) -> void:
	if not bool(body.call("grab", self)):
		return
	body.set("facing", 1.0)
	_hold = body
	_caught_at = caught_at
	body.global_position = Vector3(caught_at.x, caught_at.y, 0.0) # his feet on the palm from this very frame
	body.set("velocity", Vector3.ZERO)
	body.call("reset_physics_interpolation")
	_enter_offset = hand_from - caught_at
	_top = _caught_at + Vector2(0.0, def.lift_m)
	_arm.visible = true
	_pose_between("cup", "cup", 1.0)
	_set_hand(hand_from)
	_enter_phase(Phase.ENTER)
	_line_t = -1.0
	_line_voice_started = false
	_line_audio = _load_line()
	caught.emit()


func _enter_phase(next: Phase) -> void:
	phase = next
	phase_t = 0.0
	match next:
		Phase.HOLD:
			_hold_len = _hold_length()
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
			var dip: float = 0.0
			if phase_t < def.dip_down_s:
				dip = -def.dip_m * smoothstep(0.0, 1.0, phase_t / maxf(def.dip_down_s, 0.001))
			else:
				dip = -def.dip_m * (1.0 - smoothstep(0.0, 1.0, (phase_t - def.dip_down_s) / maxf(def.dip_up_s, 0.001)))
			body_at = _caught_at + Vector2(0.0, dip)
			hand = body_at + _enter_offset * (1.0 - s) # a hand that was not quite under him slides there
		Phase.LIFT:
			hand = _caught_at + Vector2(0.0, def.lift_m * s)
			body_at = hand
		Phase.HOLD:
			hand = _top + Vector2(0.0, 0.25 * sin(u * TAU * 2.0))
			body_at = hand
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
	_end_line()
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
		Phase.HOLD:
			key = "hold"
			tip = def.hold_wrist_tip_deg * sin(u * TAU * 2.0) # the wrist tips him back and forth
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
	_subtitle_layer = null
	_subtitle_label = null
	var fist_w: float = _cm(def.fist_width_cm)
	_hand_z = _depth_m * 0.5 + def.hand_front_m + fist_w * 0.5
	_arm = ArmScript.new()
	_arm.name = "Hand"
	_arm.top_level = true
	_arm.visible = false
	add_child(_arm)
	_arm.build(def, _scale())
	_build_clutter()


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


# --- The manager's line -----------------------------------------------------------------------------------

## The voice file's stream (null = none: the file is missing, nothing plays and nothing fails).
func _load_line() -> AudioStream:
	if def.line_audio_path == "" or not ResourceLoader.exists(def.line_audio_path):
		return null
	return load(def.line_audio_path) as AudioStream


## How long the voice is (0 = no audio).
func line_audio_s() -> float:
	return _line_audio.get_length() if _line_audio != null else 0.0


## Seconds since the catch moment, -1 before it (tests).
func line_t() -> float:
	return _line_t


## The end of the line, in seconds since the catch moment: the audio's end; with no audio, the subtitle's minimum.
func _line_end_t() -> float:
	return def.line_delay_s + line_audio_s()


func _subtitle_end_t() -> float:
	return def.line_delay_s + maxf(line_audio_s(), def.subtitle_min_s)


## The hold's length when it begins: `hold_s`, or longer until the line has finished (the clock of the line runs from the catch moment). No audio: `hold_s`.
func _hold_length() -> float:
	if _line_audio == null or _line_t < 0.0:
		return def.hold_s
	return maxf(def.hold_s, _line_end_t() - _line_t)


func _line_step(delta: float) -> void:
	if _hold == null or phase == Phase.IDLE or phase == Phase.DONE:
		return
	if _line_t < 0.0:
		if phase == Phase.ENTER and phase_t >= def.catch_moment_s():
			_line_t = phase_t - def.catch_moment_s() # the fingers are closing
		return
	_line_t += delta
	if not _line_voice_started and _line_t >= def.line_delay_s:
		_line_voice_started = true
		_show_subtitle(true)
		var audio: Node = get_node_or_null("/root/AudioManager")
		if _line_audio != null and audio != null:
			audio.call("play_voice", _line_audio)
			_voice_started_here = true
	if _line_voice_started and _line_t >= _subtitle_end_t():
		_show_subtitle(false)


## The line is over (or the section was reset): the subtitle goes, and the voice is stopped if it is still ours.
func _end_line() -> void:
	_show_subtitle(false)
	if _voice_started_here:
		_voice_started_here = false
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.call("stop_voice")


func subtitle_visible() -> bool:
	return _subtitle_layer != null and _subtitle_layer.visible


func subtitle_text() -> String:
	return _subtitle_label.text if _subtitle_label != null else ""


## A minimal subtitle: a label at the bottom centre, in the project's Korean-capable font (MessageFont).
func _show_subtitle(on: bool) -> void:
	if not on:
		if _subtitle_layer != null:
			_subtitle_layer.visible = false
		return
	if _subtitle_layer == null:
		_subtitle_layer = CanvasLayer.new()
		_subtitle_layer.name = "Subtitle"
		_subtitle_layer.layer = 16
		_subtitle_label = Label.new()
		_subtitle_label.name = "Line"
		_subtitle_label.add_theme_font_override("font", MessageFontScript.font())
		_subtitle_label.add_theme_font_size_override("font_size", def.subtitle_font_size)
		_subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
		_subtitle_label.add_theme_constant_override("shadow_offset_x", 2)
		_subtitle_label.add_theme_constant_override("shadow_offset_y", 2)
		_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_subtitle_label.position = Vector2(0.0, 1080.0 - def.subtitle_bottom_px - float(def.subtitle_font_size) * 1.4)
		_subtitle_label.size = Vector2(1920.0, float(def.subtitle_font_size) * 1.4)
		_subtitle_layer.add_child(_subtitle_label)
		add_child(_subtitle_layer)
	_subtitle_label.text = def.line_text
	_subtitle_layer.visible = true
