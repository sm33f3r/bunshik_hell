extends Node3D
## One fry basket hanging in a vat of the K4 fryer (data: hazards/fryer_basket_def.gd, which also holds its cycle). Its solid part
## `body` is an AnimatableBody3D moved by script each physics tick, so whatever stands in it rides with it (the same way the K3
## utensils carry him). A wire floor and low sides to stand in, a handle pointing back to the cook. The fryer (hazards/fryer.gd)
## runs its `step`, hangs the cook's left hand on the handle during the lift and the drain shake, and does the toss.
## The node stays at the world origin; every place here is a world coordinate. `step(delta)` is the whole clock.

signal phase_changed(phase: int)
## A shake's kick moment: its number in the run and the toss (sideways velocity with its sign, upward velocity).
signal kicked(shake_no: int, toss: Vector2)

const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const Layers := preload("res://systems/layers.gd")

var def: BasketDefScript
var index: int = 0
var m_per_cm: float = 0.1745
var run_seed: int = 1
var life: int = 1
## The vat's x range, and the heights the basket moves between (its floor's top, world y).
var vat_left: float = 0.0
var vat_right: float = 0.0
var center_x: float = 0.0
var up_y: float = 0.0
var down_y: float = 0.0
## The fryer's clock for this basket.
var clock: float = 0.0
var enabled: bool = true
var body: AnimatableBody3D
## Shakes that kicked so far (counters for tests).
var kicks: int = 0

var _look: Node3D
var _phase: int = -1
var _last_kick: int = -1
var _grip_local: Vector3 = Vector3.ZERO
var _rattle_x: float = 0.0


## `rim_y`, `float_y`: the vat's rim top and the surface he floats at (world y).
func setup(p_index: int, p_def: BasketDefScript, p_left: float, p_right: float, rim_y: float, float_y: float, p_m_per_cm: float,
		p_seed: int, p_life: int) -> void:
	def = p_def
	index = p_index
	m_per_cm = p_m_per_cm
	run_seed = p_seed
	life = p_life
	vat_left = p_left
	vat_right = p_right
	center_x = (p_left + p_right) * 0.5
	up_y = rim_y - def.up_drop_cm * m_per_cm
	down_y = float_y - (def.side_height_cm + def.down_margin_cm) * m_per_cm
	name = "Basket%d" % index
	add_to_group("fryer_baskets")
	_build()
	pose()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func set_enabled(on: bool) -> void:
	enabled = on


func width_m() -> float:
	return _cm(def.width_cm)


func depth_m() -> float:
	return _cm(def.depth_cm)


func local_time() -> float:
	return def.local_time(clock, index)


func phase() -> int:
	return def.phase_at(local_time())


## The floor's top now (world y).
func floor_top() -> float:
	var local: float = local_time()
	return lerpf(down_y, up_y, def.height_fraction(local)) + def.shake_bump_m(local, m_per_cm)


func standable() -> bool:
	return def.standable(phase())


## Under the oil or on its way (sinking, down, being lifted): heat.
func is_under() -> bool:
	return def.is_under(phase())


func left_x() -> float:
	return center_x - width_m() * 0.5


func right_x() -> float:
	return center_x + width_m() * 0.5


## Is a body with its middle at x and its feet at `feet_y` in the basket (over its floor, between its sides)? A body standing
## in it has fallen behind a shake's hop a little by the time the toss comes, so the window reaches a hop's height below the floor.
func holds(x: float, feet_y: float) -> bool:
	var top: float = floor_top()
	return x >= left_x() and x <= right_x() and feet_y >= top - _cm(def.shake_amp_cm) - 0.2 and feet_y <= top + _cm(def.side_height_cm) + 0.3


## The place the cook's hand takes hold of the handle (world).
func grip_point() -> Vector3:
	return body.position + _grip_local


## One tick: the clock, the pose, the phase signal and the toss of a shake.
func step(delta: float) -> void:
	if not enabled or def == null:
		return
	clock += delta
	pose()
	var now: int = phase()
	if now != _phase:
		_phase = now
		phase_changed.emit(now)
	var local: float = local_time()
	var shake: int = def.shake_index(local)
	if shake >= 0 and def.shake_fraction(local) >= def.kick_at:
		var shake_no: int = def.cycle_number(clock, index) * def.shake_count + shake
		if shake_no > _last_kick:
			_last_kick = shake_no
			kicks += 1
			kicked.emit(shake_no, def.toss_for(run_seed, life, index, shake_no))


func pose() -> void:
	if body == null:
		return
	var local: float = local_time()
	body.position = Vector3(center_x, floor_top(), 0.0)
	if def.phase_at(local) == BasketDefScript.Phase.RATTLE:
		_rattle_x = sin(clock * def.rattle_rad_s) * _cm(def.rattle_amp_cm)
	else:
		_rattle_x = 0.0
	_look.position.x = _rattle_x


# --- The picture and the solid --------------------------------------------------------------------------------

func _build() -> void:
	body = AnimatableBody3D.new()
	body.name = "Body"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.sync_to_physics = false # moved by script each physics tick (the engine reads its speed from the move)
	add_child(body)
	_look = Node3D.new()
	_look.name = "Look"
	body.add_child(_look)
	var w: float = width_m()
	var d: float = depth_m()
	var floor_t: float = maxf(_cm(def.floor_cm), 0.12)
	var wall_t: float = maxf(_cm(def.wall_cm), 0.12)
	var side_h: float = _cm(def.side_height_cm)
	# The solid: the wire floor (its top is the body's origin) and the two low sides.
	_add_solid("Floor", Vector3(w, floor_t, d), Vector3(0.0, -floor_t * 0.5, 0.0))
	for side: float in [-1.0, 1.0]:
		_add_solid("Side%s" % ("L" if side < 0.0 else "R"), Vector3(wall_t, side_h, d), Vector3(side * (w - wall_t) * 0.5, side_h * 0.5, 0.0))
	# The picture: a wire mesh floor, sides of steel wire, the handle pointing back (-z) to the cook.
	SetScript.add_mesh(_look, "Wire", SetScript.box_mesh(Vector3(w, floor_t * 0.6, d)), def.wire_color, Vector3(0.0, -floor_t * 0.4, 0.0))
	for i: int in 5:
		var z: float = (float(i) - 2.0) * d * 0.2
		SetScript.add_mesh(_look, "Cross%d" % i, SetScript.box_mesh(Vector3(w, floor_t * 0.5, 0.06)), def.frame_color, Vector3(0.0, -floor_t * 0.1, z))
	for side: float in [-1.0, 1.0]:
		SetScript.add_mesh(_look, "Panel%s" % ("L" if side < 0.0 else "R"), SetScript.box_mesh(Vector3(wall_t, side_h, d)), def.wire_color,
			Vector3(side * (w - wall_t) * 0.5, side_h * 0.5, 0.0))
		SetScript.add_mesh(_look, "Rail%s" % ("L" if side < 0.0 else "R"), SetScript.box_mesh(Vector3(wall_t * 1.4, 0.07, d)), def.frame_color,
			Vector3(side * (w - wall_t) * 0.5, side_h, 0.0))
	for side: float in [-1.0, 1.0]:
		SetScript.add_mesh(_look, "End%s" % ("Front" if side > 0.0 else "Back"), SetScript.box_mesh(Vector3(w, side_h, 0.06)), def.wire_color,
			Vector3(0.0, side_h * 0.5, side * (d * 0.5 - 0.03)))
	var from: Vector3 = Vector3(0.0, side_h * 0.8, -d * 0.5)
	var to: Vector3 = from + Vector3(0.0, _cm(def.handle_rise_cm), -_cm(def.handle_length_cm))
	var bar: MeshInstance3D = ShapesScript.add_segment(_look, "Handle", _cm(def.handle_thickness_cm) * 0.5, def.handle_color)
	ShapesScript.set_segment(bar, from, to)
	var grip: MeshInstance3D = ShapesScript.add_segment(_look, "HandleGrip", _cm(def.handle_thickness_cm) * 0.75, def.grip_color)
	ShapesScript.set_segment(grip, from.lerp(to, 0.62), to)
	_grip_local = to


func _add_solid(shape_name: String, size: Vector3, at: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Col" + shape_name
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
