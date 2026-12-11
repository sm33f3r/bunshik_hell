extends "res://enemies/enemy_base.gd"
## A 군만두 (small, hops) or a 김말이튀김 (medium or large, slides and lunges) of the K3 stove line. All its numbers are in its
## EnemyDef (data/enemies/fried_*.tres); the tray (hazards/fry_tray.gd) builds it frozen and wakes it.
##   FROZEN   inert, ice-crusted: solid and slippery to stand on, it hurts nothing and the table reads its frozen row
##   SHAKING  the telegraph before it wakes: it shakes, the ice cracks (the tray starts it)
##   ALIVE    it comes for him: hops (군만두) or slides and lunges (김말이), contact costs def.contact_damage_half_hearts.
## Fried food ignores lit grates and hot steam (the burners never ask it), and it does not look for an edge: it may fall to
## the floor lane. Reactions come from the table like every enemy (fried: landing, stomp, roll, slam, sauce deteriorate it;
## a heavy object or boiling water kills it).

signal woke
signal shake_started

enum Phase { FROZEN, SHAKING, ALIVE }

const SetScript := preload("res://prologue/prologue_set.gd")
const GOLD: Color = Color(0.92, 0.66, 0.2)
const GOLD_DARK: Color = Color(0.7, 0.44, 0.12)
const ICE: Color = Color(0.72, 0.88, 1.0, 0.7)
## How hard the ice cracks over the telegraph (the shaking is this far, metres, either way).
const SHAKE_M: float = 0.07
## A ground piece that has been pushed against a wall this long hops over it.
const STUCK_S: float = 0.45
## Depth of the body (z) as a fraction of its height.
const DEPTH_FRACTION: float = 1.3
## Thickness of the ice slick he slides on (the touch box over its top), metres.
const SLICK_M: float = 0.4

var phase: Phase = Phase.FROZEN
var length_m: float = 1.0
var height_m: float = 0.6
## Game metres per real centimetre.
var m_per_cm: float = 0.1745
## Seconds of telegraph left, and how long it is in all.
var shake_left: float = 0.0
var shake_total: float = 1.0
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null
## Counters for tests.
var hops: int = 0
var lunges: int = 0

var _dir: float = -1.0
var _hop_rest: float = 0.0
var _blocked_s: float = 0.0
var _windup_left: float = 0.0
var _lunge_left: float = 0.0
var _rest_left: float = 0.0
var _clock: float = 0.0
var _ice: MeshInstance3D
var _slick: Area3D
var _base_x: float = 0.0


## Sizes the body from the def. Call before the piece enters the tree (the picture is its "Visual").
func configure(p_def: EnemyDefScript, p_m_per_cm: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	length_m = def.fry_length_cm * m_per_cm
	height_m = def.fry_height_cm * m_per_cm
	body_height = height_m
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length_m, height_m, height_m * DEPTH_FRACTION)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, height_m * 0.5, 0.0)
	add_child(shape_node)
	_build_picture()
	_build_slick()
	setup()
	_set_phase(Phase.FROZEN)


func half_width() -> float:
	return length_m * 0.5


func is_frozen() -> bool:
	return phase != Phase.ALIVE


## Frozen and shaking pieces read the frozen row of the table; an alive one its own.
func material_key() -> String:
	if phase != Phase.ALIVE and def != null and def.frozen_material != "":
		return def.frozen_material
	return def.material if def != null else ""


## Inert until it is alive: it hurts nothing and bumping its side is nothing.
func is_harmless() -> bool:
	return phase != Phase.ALIVE


func contact_damage() -> int:
	return 0 if phase != Phase.ALIVE else super.contact_damage()


## The tray starts the telegraph; after `seconds` it wakes.
func begin_shake(seconds: float) -> void:
	if phase != Phase.FROZEN or not alive:
		return
	shake_total = maxf(seconds, 0.01)
	shake_left = shake_total
	_base_x = position.x
	_set_phase(Phase.SHAKING)
	shake_started.emit()


## How far the ice has gone (0 frozen .. 1 clear), for the picture; the tray sets it from the thaw clock.
func set_thaw(fraction: float) -> void:
	if _ice != null and phase == Phase.FROZEN:
		_ice.transparency = clampf(0.1 + 0.6 * fraction, 0.0, 0.95)


## Alive at once, no thaw and no telegraph: a piece that comes out of the K4 fryer's oil hot.
func wake_now() -> void:
	if not alive or phase == Phase.ALIVE:
		return
	shake_left = 0.0
	_wake()


func _wake() -> void:
	_set_phase(Phase.ALIVE)
	_hop_rest = 0.3
	woke.emit()


func _set_phase(p_phase: Phase) -> void:
	phase = p_phase
	if _ice != null:
		_ice.visible = phase != Phase.ALIVE
	if _slick != null:
		_slick.monitoring = phase != Phase.ALIVE
		_slick.visible = phase != Phase.ALIVE
	# Solid while frozen (he stands on it); alive it is an enemy like any other.
	var layer: int = Layers.ENEMY | (Layers.WORLD if phase != Phase.ALIVE else 0)
	if alive:
		collision_layer = layer


func _on_ready() -> void:
	_set_phase(phase)


func _on_reset() -> void:
	hops = 0
	lunges = 0
	_set_phase(Phase.FROZEN)


func debug_defeat() -> void:
	if alive:
		hp = 0
		_die(false, 1.0)


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos() -> Vector3:
	return global_position if is_inside_tree() else position


# --- Behaviour ------------------------------------------------------------------------------------------

func _ai(delta: float) -> void:
	_clock += delta
	match phase:
		Phase.FROZEN:
			velocity.x = 0.0
		Phase.SHAKING:
			velocity.x = 0.0
			shake_left = maxf(shake_left - delta, 0.0)
			if _visual != null:
				var strength: float = 1.0 - shake_left / shake_total
				_visual.position.x = sin(_clock * 70.0) * SHAKE_M * (0.4 + strength)
				_visual.rotation.z = sin(_clock * 53.0) * 0.12 * (0.4 + strength)
			if shake_left <= 0.0:
				if _visual != null:
					_visual.position.x = 0.0
					_visual.rotation.z = 0.0
				_wake()
		Phase.ALIVE:
			_alive_ai(delta)


func _alive_ai(delta: float) -> void:
	var player: Node3D = _find_player()
	_hop_rest = maxf(_hop_rest - delta, 0.0)
	var on_floor: bool = is_on_floor()
	if player == null:
		velocity.x = 0.0
		return
	var offset: Vector3 = (player.global_position if player.is_inside_tree() else player.position) - _pos()
	var dist: float = absf(offset.x)
	if dist > def.fry_notice_m or absf(offset.y) > def.fry_notice_m:
		if on_floor:
			velocity.x = 0.0
		return
	if offset.x != 0.0 and (_lunge_left <= 0.0 and _windup_left <= 0.0):
		_dir = signf(offset.x)
	var wall: bool = is_on_wall() and signf(get_wall_normal().x) == -_dir
	_blocked_s = _blocked_s + delta if (wall and on_floor) else 0.0
	if def.fry_style == "hop":
		_hop_ai(on_floor, wall)
	else:
		_slide_ai(delta, on_floor, dist)
	if _visual != null and phase == Phase.ALIVE:
		_visual.rotation.z = lerpf(_visual.rotation.z, 0.0, 0.3)


func _hop_ai(on_floor: bool, wall: bool) -> void:
	if on_floor:
		velocity.x = 0.0
		if _hop_rest <= 0.0:
			velocity.y = def.climb_hop_mps if wall else def.hop_velocity_mps
			velocity.x = _dir * def.walk_speed_mps
			_hop_rest = def.hop_cooldown_s
			hops += 1
	elif not wall:
		velocity.x = _dir * def.walk_speed_mps # steers in the air


func _slide_ai(delta: float, on_floor: bool, dist: float) -> void:
	if _rest_left > 0.0:
		_rest_left = maxf(_rest_left - delta, 0.0)
		if on_floor:
			velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		return
	if _windup_left > 0.0:
		_windup_left = maxf(_windup_left - delta, 0.0)
		velocity.x = 0.0
		if _visual != null:
			_visual.rotation.z = -_dir * 0.35 * (1.0 - _windup_left / maxf(def.lunge_windup_s, 0.01))
		if _windup_left <= 0.0:
			_lunge_left = def.lunge_time_s
			lunges += 1
		return
	if _lunge_left > 0.0:
		_lunge_left = maxf(_lunge_left - delta, 0.0)
		velocity.x = _dir * def.lunge_speed_mps
		if _lunge_left <= 0.0:
			_rest_left = def.lunge_rest_s
		return
	if on_floor and def.lunge_range_m > 0.0 and dist <= def.lunge_range_m and dist > 0.0:
		_windup_left = def.lunge_windup_s
		velocity.x = 0.0
		return
	velocity.x = _dir * def.walk_speed_mps * speed_factor()
	if on_floor and _blocked_s >= STUCK_S:
		velocity.y = def.climb_hop_mps
		_blocked_s = 0.0
		hops += 1


# --- The picture ----------------------------------------------------------------------------------------

func _build_picture() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var l: float = length_m
	var h: float = height_m
	if def.fry_style == "hop":
		# 군만두: a half moon, golden, pleated along the top.
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		var body: MeshInstance3D = SetScript.add_mesh(_visual, "Body", sphere, GOLD, Vector3(0.0, h * 0.45, 0.0))
		body.scale = Vector3(l, h * 0.95, h * DEPTH_FRACTION * 0.9)
		SetScript.add_mesh(_visual, "Pleats", SetScript.box_mesh(Vector3(l * 0.7, h * 0.12, h * 0.25)), GOLD_DARK, Vector3(0.0, h * 0.88, 0.0))
	else:
		# 김말이: a crisp roll lying down, glass noodles poking out of the cut end.
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = h * 0.5
		capsule.height = l
		var body: MeshInstance3D = SetScript.add_mesh(_visual, "Body", capsule, GOLD_DARK.lightened(0.15), Vector3(0.0, h * 0.5, 0.0))
		body.rotation.z = PI * 0.5
		for i: int in 5:
			var y: float = h * (0.25 + 0.12 * float(i))
			SetScript.add_mesh(_visual, "Noodle%d" % i, SetScript.box_mesh(Vector3(h * 0.35, h * 0.05, h * 0.06)), Color(0.82, 0.84, 0.86, 0.9),
				Vector3(l * 0.5 + h * 0.1, y, (float(i) - 2.0) * h * 0.12))
		SetScript.add_mesh(_visual, "Crust", SetScript.box_mesh(Vector3(l * 0.7, h * 0.08, h * 0.5)), GOLD, Vector3(0.0, h * 0.95, 0.0))
	_ice = SetScript.add_mesh(_visual, "Ice", SetScript.box_mesh(Vector3(l * 1.08, h * 1.08, h * DEPTH_FRACTION * 1.05)), ICE, Vector3(0.0, h * 0.5, 0.0))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = ICE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	_ice.material_override = mat


## The ice slick over its top: standing on it, his ground is slippery (the same effect as a spilled 김밥).
func _build_slick() -> void:
	_slick = Area3D.new()
	_slick.name = "Slick"
	_slick.collision_layer = 0
	_slick.collision_mask = Layers.PLAYER
	_slick.monitoring = true
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length_m, SLICK_M, height_m * DEPTH_FRACTION)
	shape.shape = box
	shape.position = Vector3(0.0, height_m + SLICK_M * 0.5 - 0.05, 0.0)
	_slick.add_child(shape)
	add_child(_slick)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _slick != null and _slick.monitoring and alive:
		for body: Node3D in _slick.get_overlapping_bodies():
			if body.has_method("apply_slip"):
				body.call("apply_slip", 0.25)
