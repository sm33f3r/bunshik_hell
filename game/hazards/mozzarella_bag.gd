extends Node3D
## The bag of shredded mozzarella on the shelf above the 라볶이 pan (slot k3_slot_mozzarella_bag): scenery that foreshadows the
## boss, no gameplay. Every 8-12 s (data) a HEAD forms out of the cheese, holds about 2 s and sinks back into the blob; a different
## head each time (never the same twice in a row) out of at least eight gray-box shapes (hazards/mozzarella_heads.gd). Behind the
## lane, out of his reach. `step` is the whole clock, so a test can drive it without a scene.

signal head_formed(variant_id: String)
signal head_sunk(variant_id: String)

enum Phase { WAIT, FORM, HOLD, SINK }

const DefScript := preload("res://hazards/mozzarella_def.gd")
const HeadsScript := preload("res://hazards/mozzarella_heads.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

var def: DefScript
var m_per_cm: float = 0.1745
var phase: Phase = Phase.WAIT
## Seconds until the next head starts to form, counted from the start of the last one.
var next_in_s: float = 0.0
var current_variant: String = ""
## Every head that has formed, in order (for the tests).
var history: Array[String] = []
var head: Node3D = null

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _phase_time: float = 0.0
var _bag_top: float = 0.0
var _head_size: float = 1.0


## `back_z` is the middle of the bag behind the lane; `seed_value` makes this life's order of heads and waits.
func setup(p_def: DefScript, p_m_per_cm: float, seed_value: int, back_z: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	_rng.seed = seed_value
	add_to_group("hazards")
	add_to_group("mozzarella_bags")
	var shelf_y: float = def.shelf_height_cm * m_per_cm
	var bag_w: float = def.bag_width_cm * m_per_cm
	var bag_h: float = def.bag_height_cm * m_per_cm
	var x: float = def.x_cm * m_per_cm
	position = Vector3(x, 0.0, back_z)
	SetScript.add_mesh(self, "Shelf", SetScript.box_mesh(Vector3(bag_w * 1.6, 0.25, 1.4)), Color(0.55, 0.57, 0.62), Vector3(0.0, shelf_y - 0.125, 0.0))
	var bag: MeshInstance3D = SetScript.add_mesh(self, "Bag", SetScript.box_mesh(Vector3(bag_w, bag_h, 0.9)), def.bag_color, Vector3(0.0, shelf_y + bag_h * 0.5, 0.0))
	(bag.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# The cheese: a heap of shreds in the bag's lower half.
	ShapesScript.add_ball(self, "Blob", Vector3(bag_w * 0.8, bag_h * 0.55, 0.7), def.cheese_color, Vector3(0.0, shelf_y + bag_h * 0.3, 0.0))
	_bag_top = shelf_y + bag_h
	_head_size = def.head_width_cm * m_per_cm
	next_in_s = _rng.randf_range(def.form_interval_min_s, def.form_interval_max_s)


func is_head_shown() -> bool:
	return head != null


## Tests and tools: no head forms, holds or sinks while off (a shown head stays as it is).
func set_enabled(on: bool) -> void:
	set_physics_process(on)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_phase_time += delta
	next_in_s -= delta
	match phase:
		Phase.WAIT:
			if next_in_s <= 0.0:
				_begin_form()
		Phase.FORM:
			_pose(clampf(_phase_time / maxf(def.form_s, 0.01), 0.0, 1.0))
			if _phase_time >= def.form_s:
				_enter(Phase.HOLD)
		Phase.HOLD:
			_pose(1.0)
			if _phase_time >= def.hold_s:
				_enter(Phase.SINK)
		Phase.SINK:
			_pose(1.0 - clampf(_phase_time / maxf(def.sink_s, 0.01), 0.0, 1.0))
			if _phase_time >= def.sink_s:
				_end_head()


func _enter(next_phase: Phase) -> void:
	phase = next_phase
	_phase_time = 0.0


func _begin_form() -> void:
	var pick_from: Array[String] = []
	for id: String in def.variants:
		if id != current_variant:
			pick_from.append(id)
	if pick_from.is_empty():
		pick_from.append(current_variant if current_variant != "" else "scream")
	current_variant = pick_from[_rng.randi_range(0, pick_from.size() - 1)]
	history.append(current_variant)
	next_in_s = _rng.randf_range(def.form_interval_min_s, def.form_interval_max_s)
	if head != null:
		head.queue_free()
	head = HeadsScript.build(current_variant, def.cheese_color)
	add_child(head)
	_pose(0.0)
	_enter(Phase.FORM)
	head_formed.emit(current_variant)


## `t` 0 = in the cheese, 1 = fully out: it grows and rises out of the bag's mouth.
func _pose(t: float) -> void:
	if head == null:
		return
	var s: float = maxf(t, 0.02) * _head_size
	head.scale = Vector3(s, s, s)
	head.position = Vector3(0.0, _bag_top - _head_size * 0.4 + t * _head_size * 0.75, 0.2)


func _end_head() -> void:
	if head != null:
		head.queue_free()
		head = null
	_enter(Phase.WAIT)
	head_sunk.emit(current_variant)


## A new life: no head, the clock starts over.
func reset(seed_value: int = -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	if head != null:
		head.queue_free()
		head = null
	history.clear()
	current_variant = ""
	_enter(Phase.WAIT)
	next_in_s = _rng.randf_range(def.form_interval_min_s, def.form_interval_max_s)
