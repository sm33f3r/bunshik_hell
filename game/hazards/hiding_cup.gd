extends StaticBody3D
## The paper cup he hides under (task 3c-iii-a2-6, solid since a2-8; data: hazards/hiding_cup_def.gd). A real solid object: he and the rat collide with it, stand on
## its top and hop onto it like onto any other surface of the loft. W while he stands right beside it tips its rim up and he ducks under; W again he comes out beside
## it, on the side he went in from. Under it he is held (his `held_by`): the rat neither sees nor grabs him and nothing hurts him. A rat near enough to see him
## duck in flips it (flip_after), another that was chasing sniffs about it on its own side and goes home. Flipped, it lies on its side for the rest of the life
## (a death builds a new one) and is no longer solid (it is knocked flat) or a place to hide.
## Origin: the middle of the cup on the loft floor. Groups "hazards" and "hiding_cups".

signal ducked
signal left_cup
signal flipped_over

const DefScript := preload("res://hazards/hiding_cup_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const LayersScript := preload("res://systems/layers.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
var flipped: bool = false
## Who is under it (null = nobody).
var hidden: Node3D = null
## The side he went in from (+1 = right of the cup, -1 = left): he comes out there.
var side: float = 1.0
## How far the rim is tipped up (0 = down, 1 = tipped up).
var tip: float = 0.0
## Tests: him and the rats, on top of the groups "player" and "loft_rats".
var target: Node3D = null
var watch_rats: Array[Node3D] = []

var _cup: MeshInstance3D = null
var _shape: CollisionShape3D = null


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("hiding_cups")
	_build()


func _exit_tree() -> void:
	_let_out()


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _him() -> Node3D:
	if target != null and is_instance_valid(target):
		return target
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func set_enabled(on: bool) -> void:
	enabled = on


# --- Its shape, as the rat and the tests see it ---------------------------------------------------------------------

func rim_width() -> float:
	return def.rim_width_cm * _scale() if def != null else 0.0


func cup_height() -> float:
	return def.height_cm * _scale() if def != null else 0.0


## True while it stands upright and solid.
func is_solid() -> bool:
	return def != null and not flipped


## The place to stand it gives (world metres): {"left", "right", "top", "thickness"}, or empty when it is flipped (then it is no surface). The rat's route and sight read it.
func route_surface() -> Dictionary:
	if not is_solid():
		return {}
	var at: Vector3 = _pos(self)
	var half: float = rim_width() * 0.5
	return {"left": at.x - half, "right": at.x + half, "top": at.y + cup_height(), "thickness": cup_height()}


## True while he is under it (the rat asks this of whatever holds him).
func is_hiding() -> bool:
	return hidden != null and is_instance_valid(hidden) and hidden.get("held_by") == self


# --- Hiding ---------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	if hidden != null and not is_hiding():
		hidden = null # freed from outside (a respawn)
	_step_tip(delta)
	if GameplayInputScript.just_pressed(&"look_up"):
		press()


## W: out when he is under it, else under it when he stands beside it.
func press() -> void:
	if not enabled:
		return
	if is_hiding():
		_let_out()
		left_cup.emit()
	elif can_hide(_him()):
		_duck(_him())


## Beside it: on the floor, level with it, his side within the reach of the cup's side. (It is solid: he cannot stand in it, or on its top to hide.)
func can_hide(him: Node3D) -> bool:
	if him == null or flipped or hidden != null or him.get("held_by") != null or not bool(him.get("grounded")):
		return false
	if him.has_method("state_name") and str(him.call("state_name")) == "dead":
		return false
	if him.has_method("is_stuck") and bool(him.call("is_stuck")):
		return false
	var at: Vector3 = _pos(him)
	var half: Variant = him.get("body_half_height")
	var feet: float = at.y - (float(half) if half != null else 0.32)
	var gap: float = absf(at.x - _pos(self).x) - rim_width() * 0.5 - def.body_half_width_m
	return gap <= def.reach_m and absf(feet - _pos(self).y) <= def.feet_window_m


func _duck(him: Node3D) -> void:
	if not bool(him.call("grab", self)):
		return
	hidden = him
	side = -1.0 if _pos(him).x < _pos(self).x else 1.0
	var at: Vector3 = _pos(him)
	at.x = _pos(self).x
	_place(him, at)
	ducked.emit()
	for rat: Node3D in _rats():
		if not bool(rat.call("can_notice")):
			continue
		if absf(_pos(rat).x - _pos(self).x) - float(rat.call("half_length")) <= def.saw_range_m and absf(_pos(rat).y - _pos(self).y) <= 1.0:
			rat.call("flip_after", self, def.flip_telegraph_s)
		elif bool(rat.call("is_chasing")):
			rat.call("sniff_around", _pos(self).x, def.sniff_s, def.sniff_radius_m, def.sniff_speed_mps, rim_width() * 0.5 + def.sniff_near_m)


func _place(him: Node3D, at: Vector3) -> void:
	if him.is_inside_tree():
		him.global_position = at
	else:
		him.position = at


func _rats() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in watch_rats:
		if is_instance_valid(node):
			out.append(node)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("loft_rats"):
			if node is Node3D and not out.has(node):
				out.append(node as Node3D)
	return out


## He comes out beside it, on the side he went in from (he cannot come out in a solid cup).
func _let_out() -> void:
	if is_hiding():
		var at: Vector3 = _pos(hidden)
		at.x = _pos(self).x + side * (rim_width() * 0.5 + def.body_half_width_m + def.exit_gap_m)
		_place(hidden, at)
		hidden.call("release_grab")
	hidden = null


## The rat knocks it over: he is out, and it lies on its side (no longer solid).
func flip() -> void:
	_let_out()
	flipped = true
	tip = 0.0
	_set_solid(false)
	if _cup != null:
		var m: float = _scale()
		var width: float = def.rim_width_cm * m
		_cup.rotation.z = deg_to_rad(-96.0)
		_cup.position = Vector3(def.height_cm * m * 0.5 + width * 0.5, width * 0.45, -width * 0.2)
	flipped_over.emit()


# --- The picture and the collider ------------------------------------------------------------------------------------------

## The rim on his side tips up while he is under it and comes down when he leaves (a picture only).
func _step_tip(delta: float) -> void:
	var want: float = 1.0 if is_hiding() else 0.0
	if tip == want:
		return
	tip = move_toward(tip, want, delta / maxf(def.tip_s, 0.01))
	_pose_tip()


## The mesh turned about the lower rim edge opposite to him: his side lifts.
func _pose_tip() -> void:
	if _cup == null or flipped or def == null:
		return
	var m: float = _scale()
	var half: float = def.rim_width_cm * m * 0.5
	var angle: float = side * deg_to_rad(def.tip_deg) * tip
	var pivot: Vector2 = Vector2(-side * half, 0.0)
	var offset: Vector2 = Vector2(side * half, def.height_cm * m * 0.5).rotated(angle)
	_cup.rotation.z = angle
	_cup.position = Vector3(pivot.x + offset.x, pivot.y + offset.y, 0.0)


func _set_solid(on: bool) -> void:
	if _shape == null:
		return
	if is_inside_tree():
		_shape.set_deferred("disabled", not on)
	else:
		_shape.disabled = not on


func _build() -> void:
	if _cup != null or def == null:
		return
	var m: float = _scale()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = def.rim_width_cm * m * 0.5
	mesh.top_radius = def.top_width_cm * m * 0.5
	mesh.height = def.height_cm * m
	_cup = SetScript.add_mesh(self, "Cup", mesh, def.color, Vector3(0.0, def.height_cm * m * 0.5, 0.0))
	# The collider: the cup's own shape, a cut cone, from the floor up (the origin is the middle of the rim on the floor).
	collision_layer = LayersScript.WORLD
	collision_mask = 0
	var points: PackedVector3Array = PackedVector3Array()
	var sides: int = maxi(def.collider_sides, 3)
	for i: int in sides:
		var a: float = TAU * float(i) / float(sides)
		points.append(Vector3(cos(a) * mesh.bottom_radius, 0.0, sin(a) * mesh.bottom_radius))
		points.append(Vector3(cos(a) * mesh.top_radius, mesh.height, sin(a) * mesh.top_radius))
	var hull: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	hull.points = points
	_shape = CollisionShape3D.new()
	_shape.name = "CollisionShape3D"
	_shape.shape = hull
	add_child(_shape)
