extends Node3D
## A glue board on a loft ledge (task 3c-iii-a2-6; data: hazards/glue_trap_def.gd). Not solid: whoever stands on it sticks. ONE CATCH PER LIFE
## (a death builds the section anew, so a fresh board).
##   HIM       stuck (the stick status: a long wiggle frees him, or its timeout); he is held where he landed, a roll included. While he is stuck the rat
##             within the alert range knows and comes.
##   THE RAT   held for a few seconds, then it tears free and leaves fur on the board.
## Origin: the middle of the board on the ledge's top. Groups "glue_traps" and "hazards".

signal caught(victim: Node3D)

const DefScript := preload("res://hazards/glue_trap_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
## False once it has caught somebody.
var armed: bool = true
var victim: Node3D = null
## Tests: bodies to watch on top of the groups "loft_rats" and "player".
var watch: Array[Node3D] = []

var _stick_x: float = 0.0
var _rat_left: float = 0.0
var _fur: bool = false
var _built: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("glue_traps")
	_build()


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func half_length() -> float:
	return def.length_cm * _scale() * 0.5


func set_enabled(on: bool) -> void:
	enabled = on


## True while this board is what holds him.
func pins(body: Node3D) -> bool:
	return body.has_method("is_stuck_by") and bool(body.call("is_stuck_by", self))


func has_fur() -> bool:
	return _fur


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not enabled or def == null:
		return
	if armed:
		for body: Node3D in _bodies():
			if _catch(body):
				break
		return
	if victim == null or not is_instance_valid(victim):
		return
	if victim.has_method("hold_glued"):
		if _rat_left > 0.0:
			_rat_left -= delta
			if _rat_left <= 0.0:
				_leave_fur()
	elif pins(victim):
		var at: Vector3 = _pos(victim)
		at.x = _stick_x
		if victim.is_inside_tree():
			victim.global_position = at
		else:
			victim.position = at
		var velocity: Variant = victim.get("velocity")
		if velocity != null:
			victim.set("velocity", Vector3(0.0, (velocity as Vector3).y, 0.0))
		for node: Node3D in _bodies():
			if node.has_method("alert") and absf(_pos(node).x - at.x) <= def.alert_range_m:
				node.call("alert")


func _bodies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in watch:
		if is_instance_valid(node):
			out.append(node)
	if is_inside_tree():
		for group: String in ["loft_rats", "player"]:
			for node: Node in get_tree().get_nodes_in_group(group):
				if node is Node3D and not out.has(node):
					out.append(node as Node3D)
	return out


func _catch(body: Node3D) -> bool:
	var at: Vector3 = _pos(body)
	var mine: Vector3 = _pos(self)
	if absf(at.x - mine.x) > half_length():
		return false
	if body.has_method("hold_glued"): # the rat: its middle on the board, on its feet
		if not bool(body.get("alive")) or bool(body.call("is_hopping")) or absf(at.y - mine.y) > def.feet_window_m:
			return false
		body.call("hold_glued", def.rat_hold_s)
		_rat_left = def.rat_hold_s
	elif body.has_method("apply_stick"):
		var half: Variant = body.get("body_half_height")
		var feet: float = at.y - (float(half) if half != null else 0.32)
		if absf(feet - mine.y) > def.feet_window_m or not bool(body.get("grounded")) or not bool(body.call("apply_stick", def.stick, self)):
			return false
		_stick_x = at.x
	else:
		return false
	armed = false
	victim = body
	caught.emit(body)
	return true


func _leave_fur() -> void:
	_fur = true
	var m: float = _scale()
	for i: int in 7:
		var k: float = float(i) / 6.0 - 0.5
		var tuft: MeshInstance3D = SetScript.add_mesh(self, "Fur%d" % i, SetScript.box_mesh(Vector3(1.1 * m, 0.3 * m, 0.7 * m)), def.fur_color,
			Vector3(k * def.length_cm * m * 0.6, (def.thickness_cm + 0.15) * m, sin(float(i) * 2.3) * def.depth_cm * m * 0.3))
		tuft.rotation.y = float(i) * 0.9


func _build() -> void:
	if _built or def == null:
		return
	_built = true
	var m: float = _scale()
	var h: float = def.thickness_cm * m
	SetScript.add_mesh(self, "Board", SetScript.box_mesh(Vector3(def.length_cm * m, h * 0.6, def.depth_cm * m)), def.board_color, Vector3(0.0, h * 0.3, 0.0))
	SetScript.add_mesh(self, "Glue", SetScript.box_mesh(Vector3(def.length_cm * m * 0.82, h * 0.4, def.depth_cm * m * 0.82)), def.glue_color, Vector3(0.0, h * 0.8, 0.0))
