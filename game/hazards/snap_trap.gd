extends Node3D
## The loft's wooden snap trap (task 3c-iii-a2-4; data: hazards/snap_trap_def.gd, data/loft/snap_trap.tres): about 10 x 5 cm, a plate with a bait pad and a
## spring bar, on the open loft floor between the desk and the loft boxes. It is not solid (he walks over it); it is a hazard of the lane.
##   BAIT      a mozzarella crumb that comes to rest on the plate (loft_crumb.gd) is its bait: `baited`. The rat smells a baited trap (LoftRat BAIT).
##   THE RAT   whichever rat has its jaws over the plate (the middle of its mouth between the plate's ends, on the trap's floor, not hopping) sets it off:
##             the bar snaps shut on its jaw (attack "trap" in the reaction table, which kills it). Baited or not: a rat chasing him across it is caught too.
##   HIM       he sets it off if his footprint is over the plate and his feet are lower than its top (a jump clears it): 2 hearts and he is pinned
##             (the stick status: 1.5 s, or a wiggle frees him).
## One snap per life: a snapped trap lies shut and sets nothing off. A death builds the section anew: a new trap, a new crumb.
## Origin: the middle of the plate on the loft floor's top. Group "snap_traps" and "hazards".

signal snapped(victim: Node3D)

const DefScript := preload("res://hazards/snap_trap_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
## One snap per life: false once it has gone off.
var armed: bool = true
## A crumb lies on the pad.
var baited: bool = false
var crumb: Node3D = null
## 0 = open, 1 = shut.
var bar: float = 0.0
## Who it caught (null = nobody yet) and how many times it went off.
var victim: Node3D = null
var snaps: int = 0
## Tests: bodies to watch on top of the groups "loft_rats" and "player".
var watch: Array[Node3D] = []

var _built: bool = false
var _bar_node: Node3D
var _pad: MeshInstance3D


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("snap_traps")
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


## The plate's ends along the lane, its middle, its floor (the loft floor's top) and its top, metres.
func half_length() -> float:
	return _cm(def.trap_length_cm) * 0.5


func left_x() -> float:
	return _pos().x - half_length()


func right_x() -> float:
	return _pos().x + half_length()


func center_x() -> float:
	return _pos().x


func floor_y() -> float:
	return _pos().y


func top_y() -> float:
	return _pos().y + _cm(def.trap_height_cm)


func is_baited() -> bool:
	return armed and baited


## The pad's spot (where a crumb rests): the plate's middle, on top of it.
func pad_point() -> Vector3:
	return Vector3(_pos().x, top_y() + _cm(def.crumb_height_cm) * 0.5, _pos().z)


## Is a crumb (its middle x, its base y) on the plate, so that the trap takes it as its bait?
func catches(x: float, base_y: float) -> bool:
	return armed and not baited and x >= left_x() and x <= right_x() and absf(base_y - floor_y()) <= _cm(def.trap_height_cm) + 0.2


## The crumb is the bait now. False when there is no room for it (a snapped or already baited trap).
func bait_with(piece: Node3D) -> bool:
	if not armed or baited or piece == null:
		return false
	baited = true
	crumb = piece
	return true


func set_enabled(on: bool) -> void:
	enabled = on


func _physics_process(delta: float) -> void:
	step(delta)


## One tick: the bar swings shut when it has gone off; while it is armed it looks for whoever stands on the plate.
func step(delta: float) -> void:
	if not enabled or def == null:
		return
	if not armed:
		bar = minf(bar + delta / maxf(def.snap_s, 0.001), 1.0)
		_pose()
		return
	for body: Node3D in _bodies():
		if _sets_off(body):
			_go_off(body)
			break


func _bodies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("loft_rats"):
			if node is Node3D:
				out.append(node as Node3D)
		for node: Node in get_tree().get_nodes_in_group("player"):
			if node is Node3D:
				out.append(node as Node3D)
	for body: Node3D in watch:
		if is_instance_valid(body) and not out.has(body):
			out.append(body)
	return out


## Does this body (a rat or him) set it off now?
func _sets_off(body: Node3D) -> bool:
	if body.has_method("mouth_x"): # the loft rat: the middle of its jaw over the plate, on this floor, on its feet (never while it hops)
		if not bool(body.get("alive")) or bool(body.call("is_hopping")):
			return false
		var at: Vector3 = body.global_position if body.is_inside_tree() else body.position
		var x: float = float(body.call("mouth_x"))
		return x >= left_x() and x <= right_x() and absf(at.y - floor_y()) <= def.rat_height_slack_m
	if body.has_method("state_name"): # him
		var busy: bool = body.get("held_by") != null or (body.has_method("is_stuck") and bool(body.call("is_stuck")))
		if str(body.call("state_name")) == "dead" or busy:
			return false
		var at: Vector3 = body.global_position if body.is_inside_tree() else body.position
		var half_h: Variant = body.get("body_half_height")
		var feet: float = at.y - (float(half_h) if half_h != null else 0.32)
		if at.y + (at.y - feet) < floor_y():
			return false # wholly under the floorboards (the crawl space)
		return absf(at.x - center_x()) <= half_length() + def.body_half_width_m and feet < top_y() + _cm(def.trigger_margin_cm)
	return false


func _go_off(body: Node3D) -> void:
	if body.has_method("mouth_x"):
		_snap_on(body)
		body.call("receive_attack", ReactionTableScript.ATTACK_TRAP, signf(_pos().x - float(body.call("mouth_x"))) , {"by_ddeok": false, "cause": "trap"})
		return
	# On him: 2 hearts (no knockback, he stays where he is) and the pin. If the blow does not land (he is held or dead) it does not go off.
	if not bool(body.call("burn", def.damage_half_hearts)):
		return
	_snap_on(body)
	if body.has_method("apply_stick"):
		body.call("apply_stick", def.pin, self)


func _snap_on(body: Node3D) -> void:
	armed = false
	victim = body
	snaps += 1
	bar = 0.0
	if crumb != null and is_instance_valid(crumb):
		crumb.visible = false # the bar throws it off
	snapped.emit(body)


## True while this trap is what pins him.
func pins(body: Node3D) -> bool:
	return body.has_method("is_stuck_by") and bool(body.call("is_stuck_by", self))


# --- The picture ------------------------------------------------------------------------------------------------------

func _build() -> void:
	if _built or def == null:
		return
	_built = true
	var length: float = _cm(def.trap_length_cm)
	var depth: float = _cm(def.trap_depth_cm)
	var height: float = _cm(def.trap_height_cm)
	var thick: float = _cm(def.bar_thickness_cm)
	SetScript.add_mesh(self, "Plate", SetScript.box_mesh(Vector3(length, height * 0.5, depth)), def.wood_color, Vector3(0.0, height * 0.25, 0.0))
	_pad = SetScript.add_mesh(self, "Pad", SetScript.box_mesh(Vector3(_cm(def.pad_width_cm), height * 0.3, depth * 0.6)), def.pad_color, Vector3(0.0, height * 0.5 + height * 0.15, 0.0))
	SetScript.add_mesh(self, "Spring", SetScript.box_mesh(Vector3(thick * 1.6, height * 0.9, thick * 1.6)), def.bar_color, Vector3(-length * 0.5 + thick, height * 0.45, depth * 0.38))
	# The bar hinges at the plate's left end and lies open (raised) until it goes off, then swings down onto the pad.
	_bar_node = Node3D.new()
	_bar_node.name = "BarHinge"
	_bar_node.position = Vector3(-length * 0.5 + thick, height * 0.5, 0.0)
	add_child(_bar_node)
	SetScript.add_mesh(_bar_node, "Bar", SetScript.box_mesh(Vector3(length - thick * 2.0, thick, depth * 0.8)), def.bar_color, Vector3((length - thick * 2.0) * 0.5, 0.0, 0.0))
	_pose()


func _pose() -> void:
	if _bar_node != null:
		_bar_node.rotation.z = deg_to_rad(80.0) * (1.0 - bar)
