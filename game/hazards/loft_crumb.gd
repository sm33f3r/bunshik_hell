extends Node3D
## A crumb of mozzarella on the manager's desk (task 3c-iii-a2-4; data: hazards/snap_trap_def.gd): bait for the snap trap. He pushes it by walking into it:
## it moves with him, keeps part of his speed when he stops pushing and slides to a stop. Past the desk's edge it falls to the loft floor and slides on; where
## it stops against a wall (the loft boxes) it stays. When it comes to the trap's plate the trap takes it as its bait and it stays on the pad.
## Not solid, not hurting: a hazard of the lane (group "hazards", "loft_crumbs"). A death builds a new one at its start.
## Origin: the middle of its base. Its physics are its own (a ray down for the ground, a ray along for a wall), so tests may inject `ground_fn` and `wall_fn`.

const DefScript := preload("res://hazards/snap_trap_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const EnvQueryScript := preload("res://items/env_query.gd")
const Layers := preload("res://systems/layers.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
## Sideways and vertical speed (m/s).
var velocity: Vector2 = Vector2.ZERO
var supported: bool = true
## The trap it lies on as bait (null = loose).
var on_trap: Node3D = null
## How many times he has pushed it (a contact tick that moved it), for tests.
var pushes: int = 0
## Tests: replace the physics queries. ground_fn(x, from_y, to_y) -> the surface's y or NAN; wall_fn(from_x, to_x, y) -> the x of a wall met or NAN.
var ground_fn: Callable = Callable()
var wall_fn: Callable = Callable()
## Tests: pushers and traps on top of the groups "player" and "snap_traps".
var pushers: Array[Node3D] = []
var traps: Array[Node3D] = []

var _start: Vector3 = Vector3.ZERO
var _built: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("loft_crumbs")
	_start = position
	_build()


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * _scale()


func _pos() -> Vector3:
	return global_position if is_inside_tree() else position


func _set_pos(at: Vector3) -> void:
	if is_inside_tree():
		global_position = at
	else:
		position = at


func half_width() -> float:
	return _cm(def.crumb_width_cm) * 0.5


func height() -> float:
	return _cm(def.crumb_height_cm)


func set_enabled(on: bool) -> void:
	enabled = on


## Back where it started (a new life builds a new one: this is for tests and the debug keys).
func reset() -> void:
	_set_pos(_start)
	velocity = Vector2.ZERO
	supported = true
	on_trap = null
	visible = true


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not enabled or def == null or on_trap != null:
		return
	var pushed: bool = _push()
	var at: Vector3 = _pos()
	# Sideways: friction while it rests on something (not on the tick he pushes it), then the move, stopped by a wall.
	if supported and not pushed:
		velocity.x = move_toward(velocity.x, 0.0, def.friction_mps2 * delta)
	if velocity.x != 0.0:
		var next_x: float = at.x + velocity.x * delta
		var wall: float = _wall(at.x, next_x, at.y + height() * 0.5)
		if not is_nan(wall):
			next_x = wall - signf(velocity.x) * half_width()
			velocity.x = 0.0
		at.x = next_x
	# Vertical: the ground under it, or a fall.
	if supported:
		var ground: float = _ground(at.x, at.y + 0.12, at.y - 0.12)
		if is_nan(ground):
			supported = false
			velocity.y = 0.0
		else:
			at.y = ground
	if not supported:
		velocity.y = maxf(velocity.y - def.gravity_mps2 * delta, -def.fall_cap_mps)
		var next_y: float = at.y + velocity.y * delta
		var landing: float = _ground(at.x, at.y + 0.05, next_y)
		if is_nan(landing):
			at.y = next_y
		else:
			at.y = landing
			supported = true
			velocity.y = 0.0
			velocity.x *= def.land_keep
	_set_pos(at)
	if at.y < _start.y - def.lost_below_m:
		reset()
		return
	_meet_traps()


## A body walking into it moves it along: it is carried ahead of him at his speed and keeps part of it.
func _push() -> bool:
	var at: Vector3 = _pos()
	var pushed: bool = false
	for body: Node3D in _pushers():
		if not is_instance_valid(body) or (body.has_method("state_name") and str(body.call("state_name")) == "dead"):
			continue
		var bat: Vector3 = body.global_position if body.is_inside_tree() else body.position
		var half_h: Variant = body.get("body_half_height")
		var feet: float = bat.y - (float(half_h) if half_h != null else 0.32)
		if absf(feet - at.y) > def.push_feet_window_m:
			continue
		var vel: Variant = body.get("velocity")
		var vx: float = (vel as Vector3).x if vel is Vector3 else 0.0
		var side: float = signf(at.x - bat.x)
		var reach: float = def.body_half_width_m + half_width() + def.push_contact_m
		if side == 0.0 or absf(at.x - bat.x) > reach or signf(vx) != side:
			continue
		var gained: float = minf(absf(vx) * def.push_gain, def.push_max_mps)
		# A push never slows a crumb that already runs that way (he stops, it carries on).
		velocity.x = side * maxf(gained, velocity.x * side)
		at.x = bat.x + side * (def.body_half_width_m + half_width() + 0.01)
		_set_pos(at)
		pushes += 1
		pushed = true
	return pushed


func _pushers() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("player"):
			if node is Node3D:
				out.append(node as Node3D)
	for body: Node3D in pushers:
		if is_instance_valid(body) and not out.has(body):
			out.append(body)
	return out


## The trap whose plate it has come onto takes it as bait: it stops there, on the pad.
func _meet_traps() -> void:
	if not supported:
		return
	var at: Vector3 = _pos()
	var all: Array[Node3D] = traps.duplicate()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("snap_traps"):
			if node is Node3D and not all.has(node):
				all.append(node as Node3D)
	for trap: Node3D in all:
		if is_instance_valid(trap) and bool(trap.call("catches", at.x, at.y)) and bool(trap.call("bait_with", self)):
			on_trap = trap
			velocity = Vector2.ZERO
			_set_pos(trap.call("pad_point") as Vector3 - Vector3(0.0, height() * 0.5, 0.0))
			return


func _ground(x: float, from_y: float, to_y: float) -> float:
	if ground_fn.is_valid():
		return float(ground_fn.call(x, from_y, to_y))
	var world: World3D = get_world_3d() if is_inside_tree() else null
	return EnvQueryScript.surface_below(world, x, _pos().z, from_y, to_y)


## The x of the first wall between two x on the way (a solid thing as high as the crumb's middle), or NAN.
func _wall(from_x: float, to_x: float, y: float) -> float:
	if wall_fn.is_valid():
		return float(wall_fn.call(from_x, to_x, y))
	var world: World3D = get_world_3d() if is_inside_tree() else null
	if world == null:
		return NAN
	var ahead: float = to_x + signf(to_x - from_x) * half_width()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(from_x, y, _pos().z), Vector3(ahead, y, _pos().z), Layers.WORLD)
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).x


func _build() -> void:
	if _built or def == null:
		return
	_built = true
	var w: float = _cm(def.crumb_width_cm)
	var h: float = _cm(def.crumb_height_cm)
	var d: float = _cm(def.crumb_depth_cm)
	SetScript.add_mesh(self, "Crumb", SetScript.box_mesh(Vector3(w, h, d)), def.crumb_color, Vector3(0.0, h * 0.5, 0.0))
	SetScript.add_mesh(self, "Bite", SetScript.box_mesh(Vector3(w * 0.45, h * 0.6, d * 0.7)), def.crumb_color.darkened(0.12), Vector3(w * 0.3, h * 0.75, 0.0))
