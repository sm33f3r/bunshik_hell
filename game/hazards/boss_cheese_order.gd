extends Node3D
## The cheese order at 50% (task 3d-4; data: CheeseOrderDef, data/arena/cheese_order.tres, cutscene id "cheese_order"). Built with the stand-in, anew with every life. BossFight calls `request()` on the hit that
## leaves it `teeth_trigger` teeth (once per life); from then on nothing lands and the fight is held (KitchenArena.order_freeze: the running attack is cancelled, the waves and the flying rice cakes cleared, the lid
## sent home, he is spat out if he was inside, every fight timer stops). He is held (his `held_by` is this node: no input, nothing hurts him) and put on his feet if he was in the air.
## Parts 1 and 2 play once per session (GameState.cheese_order_played): the camera tilts up to the manager's face, a customer (never seen) and the manager say four lines (voice on the Dialogue bus, a subtitle
## in the style of the manager's first line), and the skip input (ui_accept, as the other cutscenes) jumps to part 3. Part 3 plays on every life: the camera returns, the manager's hand shakes out a bag of
## shredded cheese, which melts over the mass as thick drapes that stay, 4 teeth grow back held in cheese, and the fight goes on in phase 2 (the boss fight's `phase`).
## Time runs in physics ticks, so a paused game holds the scene and its audio (the voice player pauses with the tree). A death frees this node with the arena. Gray box; `set_enabled(false)` holds it still.

signal started(cutscene_id: String)
signal part_changed(part_name: String)
signal line_started(index: int)
signal finished(skipped: bool)

enum Part { IDLE, PREP, TILT, LINES, RETURN, DUMP, TAIL, DONE }

const DefScript := preload("res://hazards/cheese_order_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const FaceScript := preload("res://hazards/boss_manager_face.gd")
const ArmScript := preload("res://hazards/manager_arm.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const MessageFontScript := preload("res://systems/message_font.gd")

var def: DefScript
var enabled: bool = true
var part: Part = Part.IDLE
## The seconds the part has run, and the seconds since the request (the skip guard counts from it).
var t: float = 0.0
var scene_t: float = 0.0
## Parts 1 and 2 play in this run (the first in the session), and the skip input was used.
var full: bool = false
var skipped: bool = false
## The line in progress or last played (-1 = none yet), the seconds it has run and how long it lasts.
var line_index: int = -1
var line_t: float = 0.0
var line_len: float = 0.0
## The camera's tilt now (degrees up).
var pitch_deg: float = 0.0
## Tests: each line's start as {"index", "frame", "text", "len"}.
var line_log: Array[Dictionary] = []

var _arena: Node = null
var _boss: BossScript = null
var _fight: FightScript = null
var _game_state: Object = null
var _m: float = 0.1745
var _depth: float = 0.0
var _rim_y: float = 0.0
var _prepared: bool = false
var _vy: float = 0.0
var _face: FaceScript = null
var _arm: ArmScript = null
var _bag: MeshInstance3D = null
var _face_pitch: float = 0.0
var _return_from: float = 0.0
var _line_active: bool = false
var _gap_left: float = 0.0
var _voice_ours: bool = false
var _subtitle_layer: CanvasLayer = null
var _subtitle_label: Label = null
var _shreds: Array[Dictionary] = []
var _shred_acc: float = 0.0
var _shred_mesh: CapsuleMesh = null
var _shred_mat: StandardMaterial3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _grown: Array[int] = []
var _map: Node = null


## Built with the fight (`arena` is the KitchenArena: it holds the fight's pieces and the camera). Returns false when the parts are not there.
func build(order_def: DefScript, arena_def: ArenaDefScript, builder: Node, boss: BossScript, fight: FightScript, game_state: Object, arena: Node) -> bool:
	def = order_def
	_arena = arena
	_boss = boss
	_fight = fight
	_game_state = game_state
	if def == null or _boss == null or _fight == null or _arena == null or game_state == null or not builder.has_method("platform"):
		return false
	var wall_l: Object = builder.call("platform", arena_def.pan_wall_left_id)
	var wall_r: Object = builder.call("platform", arena_def.pan_wall_right_id)
	if wall_l == null or wall_r == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("cheese_order")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	_rim_y = maxf(float(wall_l.get("top")), float(wall_r.get("top")))
	_rng.seed = def.drape_seed
	return true


func set_enabled(on: bool) -> void:
	enabled = on


func part_name() -> String:
	return String(Part.keys()[part]).to_lower()


## The scene is on (from the request to the end of part 3).
func is_running() -> bool:
	return part != Part.IDLE and part != Part.TAIL and part != Part.DONE


func face() -> FaceScript:
	return _face


func arm() -> ArmScript:
	return _arm


func shred_count() -> int:
	return _shreds.size()


func subtitle_visible() -> bool:
	return _subtitle_layer != null and _subtitle_layer.visible


func subtitle_text() -> String:
	return _subtitle_label.text if _subtitle_label != null else ""


## The teeth that grew back in part 3 (indices of the mouth's teeth).
func grown_teeth() -> Array[int]:
	return _grown


## The tilt the camera reaches at the face (degrees up; 0 before the scene has built the face).
func face_pitch_deg() -> float:
	return _face_pitch


func cutscene_id() -> String:
	return def.cutscene.id if def != null and def.cutscene != null else "cheese_order"


# --- The request -------------------------------------------------------------------------------------------

## BossFight's hit left the trigger's teeth. The work starts on the next physics frame (this may be called from inside the player's own step).
func request() -> void:
	if part != Part.IDLE:
		return
	full = not bool(_game_state.get("cheese_order_played"))
	_game_state.set("cheese_order_played", true) # at the start: a death in the middle of it never plays parts 1 and 2 again
	skipped = false
	scene_t = 0.0
	_prepared = false
	_enter(Part.PREP)
	started.emit(cutscene_id())


func _enter(next: Part) -> void:
	part = next
	t = 0.0
	part_changed.emit(part_name())


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


# --- Each frame --------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null or part == Part.IDLE or part == Part.DONE:
		return
	if part != Part.TAIL:
		var body: Node3D = _player()
		if body == null or String(body.call("state_name")) == "dead":
			_abort(body)
			return
		scene_t += delta
		_check_skip()
	t += delta
	if _face != null and part >= Part.TILT and part <= Part.RETURN:
		_face.step(delta)
	match part:
		Part.PREP:
			_step_prep(delta)
		Part.TILT:
			_step_tilt()
		Part.LINES:
			_step_lines(delta)
		Part.RETURN:
			_step_return()
		Part.DUMP:
			_step_dump(delta)
		Part.TAIL:
			_step_tail()
	_step_shreds(delta)


## The skip input (the same as the other cutscenes': ui_accept, ignored for the cutscene's skip guard) jumps to part 3.
func _check_skip() -> void:
	if skipped or not full or part < Part.PREP or part > Part.LINES:
		return
	var guard: float = def.cutscene.skip_guard_s if def.cutscene != null else 0.25
	if scene_t < guard or not Input.is_action_just_pressed("ui_accept"):
		return
	skipped = true
	if part != Part.PREP:
		_end_line()
		_go_return()


# --- Part 1: the freeze ------------------------------------------------------------------------------------

func _step_prep(delta: float) -> void:
	var body: Node3D = _player()
	if not _prepared:
		_prepared = true
		_arena.call("order_freeze", true)
		if not bool(body.call("grab", self)):
			_abort(body)
			return
		_arena.call("order_camera", true, def.camera_follow_speed)
		_vy = 0.0
	if not bool(body.get("grounded")):
		var g: float = def.drop_gravity_m_s2
		var tuning: Object = body.get("tuning") as Object
		if tuning != null:
			g = float(tuning.get("gravity"))
		_vy -= g * delta
		var hit: KinematicCollision3D = body.call("move_and_collide", Vector3(0.0, _vy * delta, 0.0))
		if hit != null and hit.get_normal().y > 0.5:
			body.set("grounded", true)
		elif t >= def.drop_max_s:
			body.set("grounded", true) # (a fall that goes on: he is called down anyway)
		if not bool(body.get("grounded")):
			return
	if full and not skipped:
		_start_tilt()
	else:
		_go_return()


# --- Part 1: the camera tilts up to the face ----------------------------------------------------------------

func _start_tilt() -> void:
	_build_face()
	_face_pitch = _compute_pitch()
	_enter(Part.TILT)


func _build_face() -> void:
	if _face != null:
		return
	_face = FaceScript.new()
	_face.name = "ManagerFace"
	add_child(_face)
	_face.build(def, _m)
	var rz: float = def.head_depth_cm * _m * 0.5
	_face.global_position = Vector3(_boss.centre_x(), _rim_y + def.face_above_rim_cm * _m, -(_depth * 0.5 + def.face_back_m + rz))


## The tilt that puts the face in the middle of the picture, from where the camera will stand (on the mass, its follow offset).
func _compute_pitch() -> float:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var off: Vector3 = Vector3(0.0, 2.5, 14.0)
	if cam != null and cam.get("offset") is Vector3:
		off = cam.get("offset")
	var cam_y: float = _boss.focus().global_position.y + off.y
	var dy: float = _face.global_position.y - cam_y
	var dz: float = off.z - _face.global_position.z
	return rad_to_deg(atan2(dy, maxf(dz, 0.1)))


static func smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _step_tilt() -> void:
	_set_pitch(_face_pitch * smooth(t / maxf(def.tilt_s, 0.01)))
	if t >= def.tilt_s:
		_set_pitch(_face_pitch)
		_enter(Part.LINES)
		_gap_left = 0.0
		line_index = -1
		_start_line(0)


func _set_pitch(deg: float) -> void:
	pitch_deg = deg
	if not is_instance_valid(_map) and is_inside_tree():
		_map = get_tree().get_first_node_in_group("prologue_map")
	if is_instance_valid(_map):
		_map.set("camera_pitch_deg", deg)


# --- Part 2: the lines --------------------------------------------------------------------------------------

func _step_lines(delta: float) -> void:
	if _line_active:
		line_t += delta
		if line_t < line_len:
			return
		_end_line()
		if line_index + 1 >= def.lines.size():
			_go_return()
		else:
			_gap_left = def.line_gap_s
		return
	_gap_left -= delta
	if _gap_left <= 0.000001:
		_start_line(line_index + 1)


func _start_line(index: int) -> void:
	if index >= def.lines.size():
		_go_return()
		return
	line_index = index
	var line: Resource = def.lines[index]
	var stream: AudioStream = _load_audio(String(line.get("audio_path")))
	line_len = def.line_length_s(stream.get_length() if stream != null else 0.0)
	line_t = 0.0
	_line_active = true
	_show_subtitle(String(line.get("text")))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if stream != null and audio != null:
		audio.call("play_voice", stream)
		_voice_ours = true
	var manager: bool = String(line.get("speaker")) == "manager"
	if _face != null:
		_face.set_looking_away(not manager)
		_face.set_talking(manager)
	line_log.append({"index": index, "frame": Engine.get_physics_frames(), "text": String(line.get("text")), "len": line_len})
	line_started.emit(index)


func _end_line() -> void:
	_line_active = false
	_show_subtitle("")
	if _face != null:
		_face.set_talking(false)
		_face.set_looking_away(false)
	_stop_voice()


func _stop_voice() -> void:
	if not _voice_ours:
		return
	_voice_ours = false
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("stop_voice")


## The voice file's stream (null = none: the file is missing, nothing plays and nothing fails).
func _load_audio(path: String) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


## A minimal subtitle, as the manager's first line shows it: a label at the bottom centre in the project's Korean-capable font (MessageFont). "" hides it.
func _show_subtitle(text: String) -> void:
	if text == "":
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
	_subtitle_label.text = text
	_subtitle_layer.visible = true


# --- Part 3: the camera returns, the cheese dump ---------------------------------------------------------------

func _go_return() -> void:
	_return_from = pitch_deg
	_build_hand()
	_enter(Part.RETURN)


func _step_return() -> void:
	var u: float = smooth(t / maxf(def.return_s, 0.01))
	_set_pitch(_return_from * (1.0 - u))
	_place_hand(def.hand_in_m * (1.0 - u), 0.0)
	if t >= def.return_s:
		_set_pitch(0.0)
		if _face != null:
			_face.visible = false
		_shred_acc = 0.0
		_enter(Part.DUMP)


func _build_hand() -> void:
	if _arm != null:
		return
	_arm = ArmScript.new()
	_arm.name = "Hand"
	_arm.top_level = true
	add_child(_arm)
	_arm.build(def.arm, _m)
	_bag = MeshInstance3D.new()
	_bag.name = "Bag"
	_bag.top_level = true
	_bag.mesh = SetScript.box_mesh(Vector3(def.bag_cm.x, def.bag_cm.y, def.bag_cm.z) * _m)
	_bag.material_override = SetScript.material(def.bag_color)
	_bag.set_meta("real_cm", Vector2(def.bag_cm.x, def.bag_cm.y))
	add_child(_bag)
	_shred_mesh = CapsuleMesh.new()
	_shred_mesh.radius = def.shred_diameter_cm * _m * 0.5
	_shred_mesh.height = maxf(def.shred_length_cm * _m, def.shred_diameter_cm * _m)
	_shred_mesh.radial_segments = 6
	_shred_mesh.rings = 2
	_shred_mat = SetScript.material(def.shred_color)
	_place_hand(def.hand_in_m, 0.0)


## The grip is `extra_up` over its place above the mass; `shake` (0..1) blends the two poses.
func _place_hand(extra_up: float, shake: float) -> void:
	if _arm == null or not is_instance_valid(_boss):
		return
	_arm.apply(def.pose_hold, def.pose_shake, shake)
	var grip: Vector3 = Vector3(_boss.centre_x(), _boss.top_y() + def.hand_height_m + extra_up, -(_depth * 0.5 + def.hand_z_m))
	var offset: Vector2 = _arm.grip_offset()
	_arm.global_position = grip - Vector3(offset.x, offset.y, 0.0)
	var bag_h: float = def.bag_cm.y * _m
	_bag.global_position = grip + Vector3(0.0, -bag_h * 0.5, 0.0)
	_bag.rotation = Vector3(0.0, 0.0, deg_to_rad(10.0) * (shake - 0.5) * 2.0)


## Where the shreds leave the bag (its lower end).
func pour_point() -> Vector3:
	return _bag.global_position + Vector3(0.0, -def.bag_cm.y * _m * 0.5, 0.0) if _bag != null else Vector3.ZERO


func _step_dump(delta: float) -> void:
	var shake: float = 0.5 + 0.5 * sin(t * def.shake_hz * TAU)
	_place_hand(0.0, shake)
	_shred_acc += def.shred_per_s * delta
	while _shred_acc >= 1.0:
		_shred_acc -= 1.0
		_spawn_shred()
	_boss.set_cheese_cover(def, smooth((t - def.melt_delay_s) / maxf(def.melt_s, 0.01)) if t > def.melt_delay_s else 0.0)
	if t >= def.grow_delay_s:
		if _grown.is_empty():
			_grown = _boss.begin_regrow(def.teeth_regrow, def)
		_boss.set_regrow((t - def.grow_delay_s) / maxf(def.grow_s, 0.01))
	if t >= def.shake_s:
		_finish()


func _spawn_shred() -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Shred"
	node.mesh = _shred_mesh
	node.material_override = _shred_mat
	node.set_meta("kind", "shred")
	node.set_meta("real_cm", Vector2(def.shred_length_cm, def.shred_diameter_cm))
	add_child(node)
	var spread: float = def.bag_cm.x * _m * 0.5
	node.global_position = pour_point() + Vector3(_rng.randf_range(-spread, spread), 0.0, _rng.randf_range(-0.2, 0.2))
	node.rotation.z = _rng.randf_range(0.0, PI)
	_shreds.append({"node": node, "vx": _rng.randf_range(-0.8, 0.8)})


func _step_shreds(delta: float) -> void:
	if _shreds.is_empty():
		return
	var still: Array[Dictionary] = []
	for shred: Dictionary in _shreds:
		var node: MeshInstance3D = shred["node"]
		if not is_instance_valid(node):
			continue
		node.global_position += Vector3(float(shred["vx"]) * delta, -def.shred_speed_m_s * delta, 0.0)
		if node.global_position.y <= _boss.top_y() - 0.2:
			node.queue_free() # (it has landed in the cheese)
			continue
		still.append(shred)
	_shreds = still


## The shake is over: the cheese stays, the teeth are back, it is phase 2, the fight goes on and he has his input.
func _finish() -> void:
	_boss.set_cheese_cover(def, 1.0)
	if _grown.is_empty():
		_grown = _boss.begin_regrow(def.teeth_regrow, def)
	_boss.finish_regrow()
	_fight.complete_order(_grown.size())
	_arena.call("order_freeze", false)
	_arena.call("order_camera", false, 0.0)
	_set_pitch(0.0)
	var body: Node3D = _player()
	if body != null and body.get("held_by") == self:
		body.call("release_grab")
	_enter(Part.TAIL)
	finished.emit(skipped)


## The hand goes up again; then nothing of it is left.
func _step_tail() -> void:
	var u: float = smooth(t / maxf(def.hand_out_s, 0.01))
	_place_hand(def.hand_in_m * u, 0.0)
	if t >= def.hand_out_s:
		if _arm != null:
			_arm.queue_free()
			_arm = null
		if _bag != null:
			_bag.queue_free()
			_bag = null
		_enter(Part.DONE)


## He died (or cannot be held): nothing more is played; the fight's pieces run again and the camera is his. (The arena is rebuilt for his next life.)
func _abort(body: Node3D) -> void:
	_end_line()
	_set_pitch(0.0)
	_arena.call("order_freeze", false)
	_arena.call("order_camera", false, 0.0)
	_fight.order_running = false
	if body != null and body.get("held_by") == self:
		body.set("held_by", null)
		body.set("controlled", false) # (he is dead: his death runs its course)
	if _arm != null:
		_arm.queue_free()
		_arm = null
	_enter(Part.DONE)


func _exit_tree() -> void:
	_stop_voice()
	if is_instance_valid(_map):
		_map.set("camera_pitch_deg", 0.0)
	var body: Node3D = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if body != null and body.get("held_by") == self:
		if String(body.call("state_name")) == "dead":
			body.set("held_by", null)
			body.set("controlled", false)
		else:
			body.call("release_grab")
