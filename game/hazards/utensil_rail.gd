extends Node3D
## The steel rail along the hood of the K3 range with the utensils on its hooks (data: hazards/utensil_rail_def.gd). A node of the
## range: its origin is the range's left end, at the height of the hood top. The upper route over the hood, never needed.

const RailDefScript := preload("res://hazards/utensil_rail_def.gd")
const UtensilScript := preload("res://hazards/utensil.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: RailDefScript
var m_per_cm: float = 0.1745
var utensils: Array[UtensilScript] = []
var target_player: Node3D = null


func setup(p_def: RailDefScript, p_m_per_cm: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	add_to_group("utensil_rails")
	add_to_group("hazards")
	var rail_y: float = def.height_cm * m_per_cm
	var length: float = (def.right_cm - def.left_cm) * m_per_cm
	SetScript.add_mesh(self, "Bar", SetScript.box_mesh(Vector3(length, def.bar_thickness_cm * m_per_cm, 0.4)), def.color,
		Vector3((def.left_cm + def.right_cm) * 0.5 * m_per_cm, rail_y, 0.0))
	for brace_cm: float in [def.left_cm, def.right_cm]:
		SetScript.add_mesh(self, "Post%d" % roundi(brace_cm), SetScript.box_mesh(Vector3(0.3, rail_y + 0.4, 0.3)), def.color.darkened(0.2),
			Vector3(brace_cm * m_per_cm, rail_y * 0.5, -1.4))
	for utensil_def: Resource in def.utensils:
		var utensil: UtensilScript = UtensilScript.new()
		utensil.name = "Utensil_%s" % String(utensil_def.get("id"))
		utensil.position = Vector3(float(utensil_def.get("hook_x_cm")) * m_per_cm, rail_y, 0.0)
		add_child(utensil)
		utensil.setup(utensil_def, m_per_cm)
		utensils.append(utensil)


func utensil(utensil_id: String) -> UtensilScript:
	for u: UtensilScript in utensils:
		if u.def.id == utensil_id:
			return u
	return null


func set_player(player: Node3D) -> void:
	target_player = player
	for u: UtensilScript in utensils:
		u.set_player(player)


## Tests and tools: every utensil stops swinging and cycling (or goes on again). The bodies stay where they are.
func set_enabled(on: bool) -> void:
	for u: UtensilScript in utensils:
		u.set_enabled(on)


func reset() -> void:
	for u: UtensilScript in utensils:
		u.reset()
