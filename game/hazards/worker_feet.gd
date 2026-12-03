extends Node3D
## A pair of a kitchen worker's feet on the floor lane under a break table (K1). Both feet are THERE from the
## moment the section is built: solid blocks of the floor lane. He can land on one, stand on it (he rides it up and
## down) and jump off. Each foot has a clock of its own:
##   REST (a random wait in the def's range) -> LIFT (the telegraph: the foot rises, about a second) -> HOLD ->
##   STOMP (it comes down fast) -> DOWN (it stays) -> REST.
## A stomp on whatever stands under it: 1 heart and a flat stun for him (Ddeok.smoosh); an enemy under it takes the
## reaction table's "foot" row (a 만두 dies, a 단무지 is knocked over). Whoever is under it is then put beside
## the foot (the foot is solid, it cannot stay inside it). Standing on top of it is safe. One pair per spawn entry in
## the layout data, so a pair is added or removed there. Numbers: data/hazards/worker_foot.tres (WorkerFootDef).
## The node's origin is on the floor in the middle of the pair. `step(delta)` is the whole clock.

signal lifted(index: int)
signal stomped(index: int, crushed: int)

enum Phase { REST, LIFT, HOLD, STOMP, DOWN }

const WorkerFootDefScript := preload("res://hazards/worker_foot_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const Layers := preload("res://systems/layers.gd")

## How deep (z) a foot is.
const FOOT_DEPTH_M: float = 2.4
## Under a foot: this far above its top still counts as standing on it (metres).
const ON_TOP_M: float = 0.3
## How far below the floor still counts as under it.
const BELOW_M: float = 0.4
## A body put beside a foot stands this far from its edge.
const EJECT_MARGIN_M: float = 0.05
## The default half width of a body that has no shape to ask.
const DEFAULT_HALF_WIDTH_M: float = 0.35


class Foot extends RefCounted:
	var index: int = 0
	var body: AnimatableBody3D
	var offset_x: float = 0.0
	var phase: Phase = Phase.REST
	var timer: float = 0.0
	## How high above the floor it is lifted now (metres).
	var rise: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var stomps: int = 0
	## Bodies that pass through it because they were under it as it came down.
	var passing: Array[PhysicsBody3D] = []
	var crushed: int = 0


@export var def: WorkerFootDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0
## false: the feet stay at rest (tests).
@export var enabled: bool = true

var feet: Array[Foot] = []
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

var _built: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("worker_feet")
	build()
	for foot: Foot in feet:
		foot.rng.randomize()
		foot.timer = foot.rng.randf_range(0.0, maxf(def.interval_max_s, 0.01)) # each foot starts at its own time


## Builds the two solid feet. Idempotent.
func build() -> void:
	if _built or def == null:
		return
	_built = true
	var w: float = width_m()
	var offset: float = (w + def.pair_gap_cm * _scale()) * 0.5
	for i: int in 2:
		var foot: Foot = Foot.new()
		foot.index = i
		foot.offset_x = -offset if i == 0 else offset
		foot.body = _build_body(foot)
		feet.append(foot)
		add_child(foot.body)


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func width_m() -> float:
	return def.width_cm * _scale()


func height_m() -> float:
	return def.height_cm * _scale()


func _origin() -> Vector3:
	return global_position if is_inside_tree() else position


## World x of a foot's middle, and the x range / top it covers now.
func foot_x(foot: Foot) -> float:
	return _origin().x + foot.offset_x


func foot_top(foot: Foot) -> float:
	return _origin().y + foot.rise + height_m()


## The overall x range of the pair.
func pair_left() -> float:
	return _origin().x + feet[0].offset_x - width_m() * 0.5


func pair_right() -> float:
	return _origin().x + feet[1].offset_x + width_m() * 0.5


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		for foot: Foot in feet:
			_to_rest(foot)


func _build_body(foot: Foot) -> AnimatableBody3D:
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.name = "Foot%d" % foot.index
	body.sync_to_physics = true
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var w: float = width_m()
	var h: float = height_m()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(w, h, FOOT_DEPTH_M)
	shape.shape = box
	shape.position = Vector3(0.0, h * 0.5, 0.0)
	body.add_child(shape)
	PrologueSetScript.add_mesh(body, "Shoe", PrologueSetScript.box_mesh(Vector3(w, h, FOOT_DEPTH_M)), def.shoe_color, Vector3(0.0, h * 0.5, 0.0))
	PrologueSetScript.add_mesh(body, "Sole", PrologueSetScript.box_mesh(Vector3(w, h * 0.15, FOOT_DEPTH_M * 1.02)), def.sole_color,
		Vector3(0.0, h * 0.075, 0.0))
	PrologueSetScript.add_mesh(body, "Toe", PrologueSetScript.box_mesh(Vector3(w * 0.3, h * 0.5, FOOT_DEPTH_M * 1.02)),
		def.shoe_color.lightened(0.3), Vector3(w * 0.35, h * 0.45, 0.0))
	body.position = Vector3(foot.offset_x, 0.0, 0.0)
	return body


# --- The clock ----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	step(delta)


## One tick of both feet.
func step(delta: float) -> void:
	if def == null:
		return
	build()
	for foot: Foot in feet:
		if enabled:
			_step_foot(foot, delta)
		_release_passing(foot)
		foot.body.position = Vector3(foot.offset_x, foot.rise, 0.0)


func _step_foot(foot: Foot, delta: float) -> void:
	foot.timer -= delta
	match foot.phase:
		Phase.REST:
			if foot.timer <= 0.0:
				foot.phase = Phase.LIFT
				foot.timer = def.lift_s
				lifted.emit(foot.index)
		Phase.LIFT:
			var t: float = 1.0 - clampf(foot.timer / maxf(def.lift_s, 0.01), 0.0, 1.0)
			foot.rise = def.lift_m * (t * t * (3.0 - 2.0 * t))
			if foot.timer <= 0.0:
				foot.rise = def.lift_m
				foot.phase = Phase.HOLD
				foot.timer = def.hold_s
		Phase.HOLD:
			if foot.timer <= 0.0:
				foot.phase = Phase.STOMP
				foot.timer = def.stomp_s
				_open_way(foot)
		Phase.STOMP:
			var t: float = 1.0 - clampf(foot.timer / maxf(def.stomp_s, 0.01), 0.0, 1.0)
			foot.rise = def.lift_m * (1.0 - t * t)
			if foot.timer <= 0.0:
				foot.rise = 0.0
				foot.phase = Phase.DOWN
				foot.timer = def.down_s
				_impact(foot)
		Phase.DOWN:
			if foot.timer <= 0.0:
				_to_rest(foot)


func _to_rest(foot: Foot) -> void:
	foot.phase = Phase.REST
	foot.rise = 0.0
	foot.timer = foot.rng.randf_range(def.interval_min_s, maxf(def.interval_max_s, def.interval_min_s))


# --- What is under a foot ---------------------------------------------------------------------------

func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


## Half the width of a body (its collision shape's), or a default.
func half_width_of(body: Node3D) -> float:
	for child: Node in body.get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null or shape_node.shape == null:
			continue
		if shape_node.shape is BoxShape3D:
			return (shape_node.shape as BoxShape3D).size.x * 0.5
		if shape_node.shape is CapsuleShape3D:
			return (shape_node.shape as CapsuleShape3D).radius
		if shape_node.shape is CylinderShape3D:
			return (shape_node.shape as CylinderShape3D).radius
	return DEFAULT_HALF_WIDTH_M


## Is a body whose feet are at `feet_y` and whose middle is at `x` under this foot (not standing on it)?
func is_under(foot: Foot, x: float, feet_y: float, half_width: float) -> bool:
	if absf(x - foot_x(foot)) > width_m() * 0.5 + half_width:
		return false
	return feet_y < foot_top(foot) - ON_TOP_M and feet_y >= _origin().y - BELOW_M


func _player_feet_y(player: Node3D) -> float:
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	return _pos(player).y - half


## The bodies (him and living enemies) under a foot now.
func bodies_under(foot: Foot) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var player: Node3D = _find_player()
	if player != null and is_under(foot, _pos(player).x, _player_feet_y(player), half_width_of(player)):
		out.append(player)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			var enemy: Node3D = node as Node3D
			if enemy == null or not bool(enemy.get("alive")):
				continue
			if is_under(foot, _pos(enemy).x, _pos(enemy).y, half_width_of(enemy)):
				out.append(enemy)
	return out


## The foot is about to come down: whoever is under it passes through it until they are out of it.
func _open_way(foot: Foot) -> void:
	for body: Node3D in bodies_under(foot):
		_let_through(foot, body)


func _let_through(foot: Foot, body: Node3D) -> void:
	var physics_body: PhysicsBody3D = body as PhysicsBody3D
	if physics_body == null or foot.passing.has(physics_body):
		return
	foot.body.add_collision_exception_with(physics_body)
	physics_body.add_collision_exception_with(foot.body)
	foot.passing.append(physics_body)


func _impact(foot: Foot) -> void:
	foot.stomps += 1
	foot.crushed = 0
	var player: Node3D = _find_player()
	var hit: Array[Node3D] = bodies_under(foot)
	for body: Node3D in hit:
		_let_through(foot, body)
	for body: Node3D in hit:
		if body == player:
			player.call("smoosh", def.damage_half_hearts, def.stun_s)
			_eject(foot, body)
		else:
			var dir: float = signf(_pos(body).x - foot_x(foot))
			body.call("receive_attack", ReactionTableScript.ATTACK_FOOT, dir if dir != 0.0 else 1.0, {"by_ddeok": false})
			foot.crushed += 1
			if body.get("alive") != false and body.get("flat") == true:
				_eject(foot, body) # a knocked-over wheel is still a body: it is put beside the foot
	stomped.emit(foot.index, foot.crushed)


# --- Beside it, not inside it ---------------------------------------------------------------------------

## Puts a body that was under the foot next to it: the nearer side, else the other, else on top.
func _eject(foot: Foot, body: Node3D) -> void:
	var half: float = half_width_of(body)
	var at: Vector3 = _pos(body)
	var middle: float = foot_x(foot)
	var reach: float = width_m() * 0.5 + half + EJECT_MARGIN_M
	var sides: Array[float] = [middle - reach, middle + reach]
	if absf(at.x - sides[1]) < absf(at.x - sides[0]):
		sides.reverse()
	var target: Vector3 = at
	var placed: bool = false
	for x: float in sides:
		if not _blocked_by_other_foot(foot, x, half):
			target.x = x
			placed = true
			break
	if not placed:
		var half_height: float = float(body.get("body_half_height")) if body.get("body_half_height") != null else 0.0
		target.y = foot_top(foot) + half_height + 0.02 # between the two feet: on top of this one
	if body.is_inside_tree():
		body.global_position = target
		body.call("reset_physics_interpolation")
	else:
		body.position = target
	body.set("velocity", Vector3.ZERO)
	var physics_body: PhysicsBody3D = body as PhysicsBody3D
	if physics_body != null and foot.passing.has(physics_body) and placed:
		foot.body.remove_collision_exception_with(physics_body)
		physics_body.remove_collision_exception_with(foot.body)
		foot.passing.erase(physics_body)


func _blocked_by_other_foot(foot: Foot, x: float, half: float) -> bool:
	for other: Foot in feet:
		if other == foot:
			continue
		if absf(x - foot_x(other)) < width_m() * 0.5 + half:
			return true
	return false


## Whoever has left a foot's box collides with it again.
func _release_passing(foot: Foot) -> void:
	if foot.passing.is_empty() or foot.phase == Phase.STOMP:
		return # on its way down it must pass through whoever is under it, even before it reaches them
	var inside: Array[PhysicsBody3D] = _bodies_inside(foot)
	for i: int in range(foot.passing.size() - 1, -1, -1):
		var body: PhysicsBody3D = foot.passing[i]
		if not is_instance_valid(body):
			foot.passing.remove_at(i)
		elif not inside.has(body):
			foot.body.remove_collision_exception_with(body)
			body.remove_collision_exception_with(foot.body)
			foot.passing.remove_at(i)


func _bodies_inside(foot: Foot) -> Array[PhysicsBody3D]:
	var out: Array[PhysicsBody3D] = []
	if not is_inside_tree():
		return out
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width_m() + 0.04, height_m() + 0.04, FOOT_DEPTH_M)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, Vector3(foot_x(foot), _origin().y + foot.rise + height_m() * 0.5, _origin().z))
	query.collision_mask = Layers.PLAYER | Layers.ENEMY
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body: PhysicsBody3D = hit["collider"] as PhysicsBody3D
		if body != null and not out.has(body):
			out.append(body)
	return out
