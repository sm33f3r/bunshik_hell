extends Node3D
## The paper cup he hides under (task 3c-iii-a2-6; data: hazards/hiding_cup_def.gd). Not solid. W ducks under it, W again leaves. Under it he is held
## (his `held_by`): the rat neither sees nor grabs him and nothing hurts him. A rat near enough to see him duck in flips it (flip_after), another that
## was chasing sniffs about it and goes home. Flipped, it lies on its side for the rest of the life (a death builds a new one).
## Origin: the middle of the cup on the loft floor. Groups "hiding_cups" and "hazards".

signal ducked
signal left_cup
signal flipped_over

const DefScript := preload("res://hazards/hiding_cup_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
var flipped: bool = false
## Who is under it (null = nobody).
var hidden: Node3D = null
## Tests: him and the rats, on top of the groups "player" and "loft_rats".
var target: Node3D = null
var watch_rats: Array[Node3D] = []

var _cup: MeshInstance3D = null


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


## True while he is under it (the rat asks this of whatever holds him).
func is_hiding() -> bool:
	return hidden != null and is_instance_valid(hidden) and hidden.get("held_by") == self


func _physics_process(_delta: float) -> void:
	if not enabled or def == null:
		return
	if hidden != null and not is_hiding():
		hidden = null # freed from outside (a respawn)
	if GameplayInputScript.just_pressed(&"look_up"):
		press()


## W: out when he is under it, else under it when he stands at it.
func press() -> void:
	if not enabled:
		return
	if is_hiding():
		_let_out()
		left_cup.emit()
	elif can_hide(_him()):
		_duck(_him())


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
	return absf(at.x - _pos(self).x) <= def.rim_width_cm * _scale() * 0.5 + def.reach_m and absf(feet - _pos(self).y) <= def.feet_window_m


func _duck(him: Node3D) -> void:
	if not bool(him.call("grab", self)):
		return
	hidden = him
	var at: Vector3 = _pos(him)
	at.x = _pos(self).x
	if him.is_inside_tree():
		him.global_position = at
	else:
		him.position = at
	ducked.emit()
	for rat: Node3D in _rats():
		if not bool(rat.call("can_notice")):
			continue
		if absf(_pos(rat).x - _pos(self).x) - float(rat.call("half_length")) <= def.saw_range_m and absf(_pos(rat).y - _pos(self).y) <= 1.0:
			rat.call("flip_after", self, def.flip_telegraph_s)
		elif bool(rat.call("is_chasing")):
			rat.call("sniff_around", _pos(self).x, def.sniff_s, def.sniff_radius_m, def.sniff_speed_mps)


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


func _let_out() -> void:
	if is_hiding():
		hidden.call("release_grab")
	hidden = null


## The rat knocks it over: he is out, and it lies on its side.
func flip() -> void:
	_let_out()
	flipped = true
	if _cup != null:
		var m: float = _scale()
		var width: float = def.rim_width_cm * m
		_cup.rotation.z = deg_to_rad(-96.0)
		_cup.position = Vector3(def.height_cm * m * 0.5 + width * 0.5, width * 0.45, -width * 0.2)
	flipped_over.emit()


func _build() -> void:
	if _cup != null or def == null:
		return
	var m: float = _scale()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = def.rim_width_cm * m * 0.5
	mesh.top_radius = def.top_width_cm * m * 0.5
	mesh.height = def.height_cm * m
	_cup = SetScript.add_mesh(self, "Cup", mesh, def.color, Vector3(0.0, def.height_cm * m * 0.5, 0.0))
