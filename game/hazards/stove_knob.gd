extends "res://enemies/enemy_base.gd"
## A knob on the front rim of the K3 range top. It is a prop that takes the attacks of the reaction table like the 간장
## bottle (material "stove_knob"): a STOMP or a SLAM on it toggles the burner it is linked to (reaction "toggle"); every
## other attack does nothing. It never wears out, so it can be toggled for ever, and it never hurts him. Solid and low (a
## jump high): he can stand on it. The burner is told by the signal `pressed`; the range wires it. Data: StoveKnobDef.

## The knob was hit by a stomp or a slam: the range toggles the burner of `burner_id`.
signal pressed(burner_id: String)

const KnobDefScript := preload("res://hazards/stove_knob_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

@export var m_per_cm: float = 0.1745
var knob: KnobDefScript
var burner_color: Color = Color(0.95, 0.75, 0.2)
## Shown on the knob's lamp: lit = the burner is on.
var burner_lit: bool = false
## Counters for the picture and for tests.
var presses: int = 0

var _lamp: MeshInstance3D
var _pointer: Node3D
var _on_color: Color = Color(1.0, 0.55, 0.1)
var _off_color: Color = Color(0.3, 0.3, 0.32)


func configure(p_knob: KnobDefScript, p_m_per_cm: float, color: Color, on_color: Color, off_color: Color, p_def: Resource, lit: bool) -> void:
	knob = p_knob
	m_per_cm = p_m_per_cm
	burner_color = color
	_on_color = on_color
	_off_color = off_color
	def = p_def as EnemyDefScript
	burner_lit = lit
	gravity = 0.0
	body_height = knob.height_cm * m_per_cm
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	var width: float = knob.width_cm * m_per_cm
	box.size = Vector3(width, body_height, width)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, body_height * 0.5, 0.0)
	add_child(shape_node)
	_build_picture(width)
	setup()
	show_lit(lit)


func is_harmless() -> bool:
	return true


func debug_defeat() -> void:
	pass # a prop: "defeat all enemies" leaves it alone


func half_width() -> float:
	return knob.width_cm * m_per_cm * 0.5 if knob != null else 0.5


func burner_id() -> String:
	return knob.burner_id if knob != null else ""


func _on_ready() -> void:
	collision_layer = Layers.ENEMY | Layers.WORLD # solid, and something his stomp and slam can hit


func _on_reset() -> void:
	collision_layer = Layers.ENEMY | Layers.WORLD


## A stomp or a slam: the burner it is linked to flips.
func _handle_toggle(_hit_dir: float) -> void:
	presses += 1
	pressed.emit(burner_id())
	_play_slurp() # the usual flash of a hit


func show_lit(lit: bool) -> void:
	burner_lit = lit
	if _lamp != null:
		var mat: StandardMaterial3D = ShapesScript.glow_material(_on_color if lit else _off_color, lit)
		_lamp.material_override = mat
	if _pointer != null:
		_pointer.rotation.z = 0.0 if lit else -PI * 0.5


## A chunky bakelite knob on a short steel stem: a colour band of its burner's tag, a pointer, and a lamp that lights with it.
func _build_picture(width: float) -> void:
	_visual = get_node_or_null("Visual") as Node3D
	if _visual == null:
		_visual = Node3D.new()
		_visual.name = "Visual"
		add_child(_visual)
	var h: float = body_height
	var r: float = width * 0.5
	SetScript.add_mesh(_visual, "Stem", SetScript.cylinder_mesh(r * 0.55, r * 0.55, h * 0.3), Color(0.5, 0.52, 0.56), Vector3(0.0, h * 0.15, 0.0))
	SetScript.add_mesh(_visual, "Skirt", SetScript.cylinder_mesh(r, r * 1.05, h * 0.18), burner_color, Vector3(0.0, h * 0.35, 0.0))
	SetScript.add_mesh(_visual, "Cap", SetScript.cylinder_mesh(r * 0.95, r * 1.0, h * 0.42), Color(0.14, 0.14, 0.16), Vector3(0.0, h * 0.65, 0.0))
	_pointer = Node3D.new()
	_pointer.name = "Pointer"
	_pointer.position = Vector3(0.0, h * 0.65, r * 1.02)
	_visual.add_child(_pointer)
	SetScript.add_mesh(_pointer, "Notch", SetScript.box_mesh(Vector3(r * 0.22, h * 0.34, 0.06)), Color(0.95, 0.95, 0.92), Vector3(0.0, h * 0.16, 0.0))
	var lamp_mesh: SphereMesh = SphereMesh.new()
	lamp_mesh.radius = r * 0.3
	lamp_mesh.height = r * 0.6
	_lamp = SetScript.add_mesh(_visual, "Lamp", lamp_mesh, _off_color, Vector3(0.0, h + r * 0.32, 0.0))
