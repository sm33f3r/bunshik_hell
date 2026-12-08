extends Node3D
## The 라볶이 pan simmering on a back burner of the K3 hood (slot k3_slot_rabokki_pan): scenery behind the lane, out of his reach.
## A wide shallow pan of red sauce on a ring of blue flame, bubbling, with a little steam. No gameplay. `step` is the clock.

const DefScript := preload("res://hazards/rabokki_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

var def: DefScript
var m_per_cm: float = 0.1745
var time_s: float = 0.0
var bubbles: Array[MeshInstance3D] = []
var _steam: Array[MeshInstance3D] = []
var _radius: float = 1.0
var _surface_y: float = 0.0


func setup(p_def: DefScript, p_m_per_cm: float, back_z: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	add_to_group("hazards")
	add_to_group("rabokki_pans")
	_radius = def.pan_diameter_cm * m_per_cm * 0.5
	position = Vector3(def.x_cm * m_per_cm, 0.0, back_z)
	var burner_h: float = def.burner_height_cm * m_per_cm
	var pan_h: float = def.pan_height_cm * m_per_cm
	SetScript.add_mesh(self, "Burner", SetScript.cylinder_mesh(_radius * 0.8, _radius * 0.9, burner_h), Color(0.15, 0.15, 0.17), Vector3(0.0, burner_h * 0.5, 0.0))
	var flame: MeshInstance3D = SetScript.add_mesh(self, "Flame", SetScript.cylinder_mesh(_radius * 0.75, _radius * 0.75, 0.12), Color(0.3, 0.6, 1.0), Vector3(0.0, burner_h + 0.06, 0.0))
	(flame.material_override as StandardMaterial3D).emission_enabled = true
	(flame.material_override as StandardMaterial3D).emission = Color(0.3, 0.6, 1.0)
	var pan: MeshInstance3D = SetScript.add_mesh(self, "Pan", SetScript.cylinder_mesh(_radius, _radius * 0.88, pan_h), def.pan_color, Vector3(0.0, burner_h + 0.15 + pan_h * 0.5, 0.0))
	(pan.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface_y = burner_h + 0.15 + pan_h * 0.8
	SetScript.add_mesh(self, "Sauce", SetScript.cylinder_mesh(_radius * 0.92, _radius * 0.92, 0.1), def.sauce_color, Vector3(0.0, _surface_y, 0.0))
	for handle_side: float in [-1.0, 1.0]:
		SetScript.add_mesh(self, "Handle%d" % int(handle_side), SetScript.box_mesh(Vector3(_radius * 0.5, 0.18, 0.3)), def.pan_color.darkened(0.3), Vector3(handle_side * _radius * 1.2, burner_h + 0.15 + pan_h, 0.0))
	for i: int in def.bubbles:
		var bubble: MeshInstance3D = ShapesScript.add_ball(self, "Bubble%d" % i, Vector3.ONE * 0.3, def.sauce_color.lightened(0.35), Vector3.ZERO)
		bubbles.append(bubble)
	for i: int in 3:
		var puff: MeshInstance3D = ShapesScript.add_ball(self, "Steam%d" % i, Vector3.ONE * 0.8, Color(1.0, 1.0, 1.0, 0.3), Vector3.ZERO)
		(puff.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_steam.append(puff)
	step(0.0)


## Tests and tools: the bubbling and steam stop while off.
func set_enabled(on: bool) -> void:
	set_physics_process(on)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	time_s += delta
	for i: int in bubbles.size():
		# Each bubble swells, pops and starts again at its own place on the surface.
		var phase: float = fposmod(time_s / def.bubble_period_s + float(i) * 0.37, 1.0)
		var angle: float = float(i) * 2.399
		var r: float = _radius * 0.7 * sqrt(fposmod(float(i) * 0.618, 1.0))
		bubbles[i].position = Vector3(cos(angle) * r, _surface_y + 0.08, sin(angle) * r)
		var s: float = sin(phase * PI) * 0.45
		bubbles[i].scale = Vector3.ONE * maxf(s, 0.01)
	for i: int in _steam.size():
		var t: float = fposmod(time_s / 3.0 + float(i) / 3.0, 1.0)
		_steam[i].position = Vector3(sin(float(i) * 2.0 + time_s) * 0.4, _surface_y + 0.4 + t * 2.2, 0.0)
		_steam[i].scale = Vector3.ONE * (0.4 + t * 0.9)
