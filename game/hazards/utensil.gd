extends Node3D
## One utensil on the K3 rail (data: hazards/utensil_def.gd). The node sits at its hook; the part he can stand on is `body` (an
## AnimatableBody3D, so the engine carries him with it and he keeps its speed when he jumps off):
##   ladle (국자)    hangs and SWINGS (a pendulum) when he lands on it; its bowl can be stood in (the rim walls)
##   flipper (뒤집개) the same, with a flat blade; the loose one lets go 1.5 s after he starts standing on it
##   strainer (뜰채) a still basket: inside its mesh he sinks slowly and has to jump out (no damage)
##   tongs (집게)    a lower jaw to stand on; on a timer the upper jaw telegraphs and snaps shut: it grabs him (like the chopsticks:
##                   wiggle left and right, no damage, it lets go after a while)
## A loose utensil falls when it lets go and lies where it lands (the hood, a grate, the puddle, the floor) as a harmless solid prop.
## None of this is needed to get anywhere. A new life builds the range again, so everything hangs back on its hook.
## `step(delta)` is the whole clock, so a test can drive it without a scene.

signal landed_on
signal dropped
signal fell_to_rest
signal grabbed
signal released(reason: String)

const UtensilDefScript := preload("res://hazards/utensil_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const Layers := preload("res://systems/layers.gd")

enum Tongs { OPEN, TELEGRAPH, CLOSED }
enum Fall { HANGING, FALLING, RESTING }

const DEPTH_M: float = 2.4
const WARN_COLOR: Color = Color(0.95, 0.35, 0.25)

var def: UtensilDefScript
var m_per_cm: float = 0.1745
var target_player: Node3D = null
var body: AnimatableBody3D

var angle: float = 0.0
var omega: float = 0.0
var fall_state: Fall = Fall.HANGING
## Seconds he has been standing on it (a loose one's clock) and whether he is now.
var stood_s: float = 0.0
var standing: bool = false
## Tongs.
var tongs_state: Tongs = Tongs.OPEN
var tongs_clock: float = 0.0
var held: bool = false
var hold_time: float = 0.0
var wiggle: WiggleScript = null
var rearm_left: float = 0.0
## Strainer: he is inside the net now.
var in_net: bool = false

var _held_player: Node3D = null
var _vy: float = 0.0
var _handle: Node3D
var _upper_jaw: Node3D
var _meshes: Array[MeshInstance3D] = []
var _base_colors: Array[Color] = []
var _rest_pos: Vector3
var _hood_ground_y: float = -INF


func setup(p_def: UtensilDefScript, p_m_per_cm: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	add_to_group("utensils")
	add_to_group("hazards")
	_build()
	_rest_pos = position


func _cm(cm: float) -> float:
	return cm * m_per_cm


func drop_m() -> float:
	return _cm(def.drop_cm)


func surface_half_width() -> float:
	return _cm(def.width_cm) * 0.5


## The surface he stands on, in world space, at the middle of the part.
func surface_point() -> Vector3:
	return body.global_transform * Vector3(0.0, -drop_m(), 0.0) if body.is_inside_tree() else body.transform * Vector3(0.0, -drop_m(), 0.0)


func hook_point() -> Vector3:
	return global_position if is_inside_tree() else position


func _build() -> void:
	body = AnimatableBody3D.new()
	body.name = "Body"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.sync_to_physics = false # moved by script each physics tick (the engine reads its speed from the move)
	add_child(body)
	var drop: float = drop_m()
	var width: float = _cm(def.width_cm)
	var thick: float = maxf(_cm(def.thickness_cm), 0.2)
	# The handle: a thin bar from the hook down to the surface (decor; a fallen utensil lays it down beside the part).
	_handle = Node3D.new()
	_handle.name = "Handle"
	_handle.position = Vector3(0.0, -drop, 0.0)
	body.add_child(_handle)
	_track(SetScript.add_mesh(_handle, "Bar", SetScript.box_mesh(Vector3(0.22, drop, 0.22)), def.color.darkened(0.15), Vector3(0.0, drop * 0.5, 0.0)))
	_track(SetScript.add_mesh(body, "Hook", SetScript.box_mesh(Vector3(0.5, 0.3, 0.3)), def.color.darkened(0.4), Vector3.ZERO))
	match def.kind:
		"ladle":
			_add_box("Floor", Vector3(width, thick, DEPTH_M), Vector3(0.0, -drop - thick * 0.5, 0.0), def.color)
			var rim_h: float = maxf(_cm(def.rim_height_cm), 0.3)
			var rim_t: float = maxf(_cm(def.rim_thickness_cm), 0.2)
			for side: float in [-1.0, 1.0]:
				_add_box("Rim%s" % ("L" if side < 0.0 else "R"), Vector3(rim_t, rim_h, DEPTH_M), Vector3(side * (width * 0.5 + rim_t * 0.5), -drop + rim_h * 0.5 - thick, 0.0), def.color.lightened(0.1))
		"flipper":
			_add_box("Blade", Vector3(width, thick, DEPTH_M), Vector3(0.0, -drop - thick * 0.5, 0.0), def.color)
		"strainer":
			var depth: float = _cm(def.net_depth_cm)
			_add_box("Floor", Vector3(width, thick, DEPTH_M), Vector3(0.0, -drop - depth - thick * 0.5, 0.0), def.color.darkened(0.1))
			for side: float in [-1.0, 1.0]:
				_add_box("Rim%s" % ("L" if side < 0.0 else "R"), Vector3(0.2, depth + thick, DEPTH_M), Vector3(side * (width * 0.5 + 0.1), -drop - depth * 0.5 - thick * 0.5, 0.0), def.color.lightened(0.1))
			# The net itself: a see-through mesh across the basket.
			var net: MeshInstance3D = SetScript.add_mesh(body, "Net", SetScript.box_mesh(Vector3(width, depth, 0.1)), Color(0.8, 0.85, 0.9, 0.35), Vector3(0.0, -drop - depth * 0.5, 0.0))
			(net.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"tongs":
			_add_box("LowerJaw", Vector3(width, thick, DEPTH_M), Vector3(0.0, -drop - thick * 0.5, 0.0), def.color)
			_upper_jaw = Node3D.new()
			_upper_jaw.name = "UpperJaw"
			_upper_jaw.position = Vector3(0.0, -drop * 0.12, 0.0)
			body.add_child(_upper_jaw)
			var arm_len: float = drop * 0.88
			var arm: MeshInstance3D = SetScript.add_mesh(_upper_jaw, "Arm", SetScript.box_mesh(Vector3(0.2, arm_len, 0.25)), def.color.lightened(0.05), Vector3(0.0, -arm_len * 0.5, 0.0))
			_track(arm)
	if def.swing:
		body.rotation.z = angle


func _add_box(box_name: String, size: Vector3, at: Vector3, color: Color) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Col" + box_name
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	_track(SetScript.add_mesh(body, box_name, SetScript.box_mesh(Vector3(size.x, size.y, minf(size.z, 1.6))), color, at))


func _track(mesh: MeshInstance3D) -> MeshInstance3D:
	_meshes.append(mesh)
	_base_colors.append((mesh.material_override as StandardMaterial3D).albedo_color)
	return mesh


func set_player(player: Node3D) -> void:
	target_player = player


## Tests and tools: no swinging, no tong cycle, no fall clock while off; on again it carries on from where it stood.
func set_enabled(on: bool) -> void:
	set_physics_process(on)


func _player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var player: Node3D = _player()
	standing = _is_standing(player)
	match fall_state:
		Fall.FALLING:
			_step_fall(delta)
			return
		Fall.RESTING:
			return
	if def.swing:
		_step_swing(delta, player)
	if def.loose:
		_step_loose(delta)
	match def.kind:
		"strainer":
			_step_net(player)
		"tongs":
			_step_tongs(delta, player)
	_was_standing = standing


# --- Standing ---------------------------------------------------------------------------------------

## Is he on the surface now (feet at it, on the ground, within its width)?
func _is_standing(player: Node3D) -> bool:
	if player == null or not bool(player.get("grounded")):
		return false
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	var to_local: Transform3D = (body.global_transform if body.is_inside_tree() else body.transform).affine_inverse()
	var at: Vector3 = to_local * player.global_position
	var feet: float = at.y - half
	return absf(at.x) <= surface_half_width() + 0.2 and feet >= -drop_m() - 0.25 and feet <= -drop_m() + 0.35


# --- Swing ------------------------------------------------------------------------------------------

func _step_swing(delta: float, player: Node3D) -> void:
	var length: float = maxf(drop_m(), 0.5)
	if standing and not _was_standing:
		_land_kick(player, length)
	if standing:
		var input_x: float = Input.get_axis(&"move_left", &"move_right")
		omega += input_x * def.push_accel_mps2 / length * delta
	omega += (-(def.swing_gravity / length) * sin(angle) - def.damping * omega) * delta
	angle += omega * delta
	var limit: float = deg_to_rad(def.max_angle_deg)
	if absf(angle) > limit:
		angle = clampf(angle, -limit, limit)
		omega = 0.0
	if not standing and absf(angle) < 0.003 and absf(omega) < 0.01:
		angle = 0.0
		omega = 0.0
	body.rotation.z = angle


var _was_standing: bool = false


## He lands on it: his sideways speed starts it swinging (at least `min_kick`, the way he faces).
func _land_kick(player: Node3D, length: float) -> void:
	var vx: float = float(player.get("velocity").x) if player.get("velocity") != null else 0.0
	var kick: float = vx * def.land_kick_gain / length
	if absf(kick) < def.min_kick:
		var facing: float = float(player.get("facing")) if player.get("facing") != null else 1.0
		kick = def.min_kick * (signf(vx) if absf(vx) > 0.1 else signf(facing))
	omega += kick
	landed_on.emit()


# --- The loose hook ---------------------------------------------------------------------------------

func _step_loose(delta: float) -> void:
	if standing:
		stood_s += delta
		if def.loose_warn_s > 0.0 and stood_s >= def.loose_after_s - def.loose_warn_s:
			_shake(true)
		if stood_s >= def.loose_after_s:
			let_go()
	else:
		stood_s = 0.0
		_shake(false)


func _shake(on: bool) -> void:
	for i: int in _meshes.size():
		var mat: StandardMaterial3D = _meshes[i].material_override as StandardMaterial3D
		mat.albedo_color = _base_colors[i].lerp(WARN_COLOR, 0.5) if on else _base_colors[i]
	if def.swing:
		return
	body.rotation.z = sin(float(Time.get_ticks_msec()) * 0.06) * 0.03 if on else 0.0


## The hook lets go: it falls straight down and lies where it lands.
func let_go() -> void:
	if fall_state != Fall.HANGING:
		return
	_shake(false)
	fall_state = Fall.FALLING
	_vy = 0.0
	angle = 0.0
	omega = 0.0
	body.rotation.z = 0.0
	if held:
		release("lost")
	# The handle lies down beside the part.
	_handle.rotation.z = -PI * 0.5
	dropped.emit()


func is_fallen() -> bool:
	return fall_state != Fall.HANGING


## How far the lowest solid of the part is below the surface it is stood on (metres).
func _foot_below_surface() -> float:
	var thick: float = maxf(_cm(def.thickness_cm), 0.2)
	return thick + (_cm(def.net_depth_cm) if def.kind == "strainer" else 0.0)


func _step_fall(delta: float) -> void:
	_vy -= def.fall_gravity * delta
	var from_y: float = body.global_position.y if body.is_inside_tree() else body.position.y
	var x: float = body.global_position.x if body.is_inside_tree() else body.position.x
	var foot: float = from_y - drop_m() - _foot_below_surface()
	var ground: float = _ground_below(x, foot + 0.05)
	var next_foot: float = foot + _vy * delta
	if next_foot <= ground:
		var rest_y: float = ground + drop_m() + _foot_below_surface()
		_set_body_y(rest_y)
		fall_state = Fall.RESTING
		_vy = 0.0
		fell_to_rest.emit()
		return
	_set_body_y(from_y + _vy * delta)


func _set_body_y(y: float) -> void:
	if body.is_inside_tree():
		body.global_position.y = y
	else:
		body.position.y = y


## The top of what is under `x` below `from_y` (world, solids and one-way ledges); -INF = nothing (it falls for ever: capped by `fall_floor`).
func _ground_below(x: float, from_y: float) -> float:
	if _hood_ground_y > -INF:
		return _hood_ground_y
	if not is_inside_tree():
		return -1000.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, from_y, 0.0), Vector3(x, from_y - 400.0, 0.0), Layers.WORLD | Layers.ONE_WAY)
	query.exclude = [body.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return -1000.0
	return float((hit["position"] as Vector3).y)


## For tests without a world: where the ground is.
func set_test_ground(y: float) -> void:
	_hood_ground_y = y


# --- The strainer ------------------------------------------------------------------------------------

## Inside the basket he cannot fall faster than `sink_speed_mps`: he sinks slowly, then has to jump out. No damage.
func _step_net(player: Node3D) -> void:
	in_net = false
	if player == null or def.kind != "strainer":
		return
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	var at: Vector3 = body.global_transform.affine_inverse() * player.global_position if body.is_inside_tree() else player.global_position - body.position
	var feet: float = at.y - half
	var top: float = -drop_m()
	var bottom: float = top - _cm(def.net_depth_cm)
	if absf(at.x) < surface_half_width() and feet < top and feet > bottom - 0.3:
		in_net = true
		var v: Vector3 = player.get("velocity")
		if v.y < -def.sink_speed_mps:
			v.y = -def.sink_speed_mps
			player.set("velocity", v)


# --- The tongs ---------------------------------------------------------------------------------------

func _step_tongs(delta: float, player: Node3D) -> void:
	if held:
		_step_hold(delta)
		return
	var origin_x: float = body.global_position.x if body.is_inside_tree() else body.position.x
	if player == null or absf(player.global_position.x - origin_x) > def.activate_range_m:
		return # nobody near: the jaws wait
	rearm_left = maxf(rearm_left - delta, 0.0)
	tongs_clock += delta
	match tongs_state:
		Tongs.OPEN:
			_pose_jaw(1.0)
			if tongs_clock >= def.open_s and rearm_left <= 0.0:
				tongs_state = Tongs.TELEGRAPH
				tongs_clock = 0.0
		Tongs.TELEGRAPH:
			_pose_jaw(1.0 - clampf(tongs_clock / maxf(def.telegraph_s, 0.01), 0.0, 1.0))
			_tint_jaw(true)
			if tongs_clock >= def.telegraph_s:
				tongs_state = Tongs.CLOSED
				tongs_clock = 0.0
				_snap(player)
		Tongs.CLOSED:
			_pose_jaw(0.0)
			if tongs_clock >= def.closed_s:
				tongs_state = Tongs.OPEN
				tongs_clock = 0.0
				_tint_jaw(false)


func _pose_jaw(openness: float) -> void:
	if _upper_jaw != null:
		_upper_jaw.rotation.z = openness * deg_to_rad(28.0)


func _tint_jaw(warn: bool) -> void:
	for i: int in _meshes.size():
		(_meshes[i].material_override as StandardMaterial3D).albedo_color = _base_colors[i].lerp(WARN_COLOR, 0.6) if warn else _base_colors[i]


func jaw_zone_contains(player: Node3D) -> bool:
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	var origin: Vector3 = body.global_position if body.is_inside_tree() else body.position
	var feet: float = player.global_position.y - half - (origin.y - drop_m())
	return absf(player.global_position.x - origin.x) <= surface_half_width() and feet >= -0.3 and feet <= _cm(def.grab_height_cm)


## The jaws shut: if he is between them (and not in his i-frames, dead or held already) it holds him: no damage.
func _snap(player: Node3D) -> void:
	if player == null or not jaw_zone_contains(player):
		return
	if bool(player.call("is_invulnerable")) or not bool(player.call("grab", self)):
		return
	held = true
	hold_time = 0.0
	wiggle = WiggleScript.new(def.wiggle_required)
	_held_player = player
	grabbed.emit()


func _step_hold(delta: float) -> void:
	if _held_player == null or not is_instance_valid(_held_player) or _held_player.get("held_by") != self:
		release("lost")
		return
	hold_time += delta
	var origin: Vector3 = body.global_position if body.is_inside_tree() else body.position
	var half: float = float(_held_player.get("body_half_height")) if _held_player.get("body_half_height") != null else 0.32
	_held_player.global_position = Vector3(origin.x, origin.y - drop_m() + half + 0.25, 0.0)
	if GameplayInputScript.just_pressed(&"move_left"):
		wiggle_press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		wiggle_press(1)
	if held and hold_time >= def.hold_max_s:
		release("timeout")


func wiggle_press(dir: int) -> void:
	if held and wiggle.press(dir):
		release("wiggle")


## Lets go of him: he drops, the jaws open and rest a while.
func release(reason: String) -> void:
	if not held:
		return
	held = false
	if _held_player != null and is_instance_valid(_held_player):
		_held_player.call("release_grab")
	_held_player = null
	tongs_state = Tongs.OPEN
	tongs_clock = 0.0
	rearm_left = def.rearm_s
	_tint_jaw(false)
	_pose_jaw(1.0)
	released.emit(reason)


# --- A new life --------------------------------------------------------------------------------------

func reset() -> void:
	if held:
		release("lost")
	fall_state = Fall.HANGING
	angle = 0.0
	omega = 0.0
	stood_s = 0.0
	_was_standing = false
	tongs_state = Tongs.OPEN
	tongs_clock = 0.0
	rearm_left = 0.0
	_vy = 0.0
	position = _rest_pos
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	_handle.rotation = Vector3.ZERO
	_shake(false)
	_tint_jaw(false)
	_pose_jaw(1.0)
