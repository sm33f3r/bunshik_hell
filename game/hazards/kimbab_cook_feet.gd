extends "res://hazards/worker_feet.gd"
## The cook's feet in kitchen clogs on the floor lane, under the kimbab counter: the K1 workers' feet (solid, standable,
## the lift telegraph, a stomp = 1 heart and a flat stun) that also WALK. walk_to(x) moves the pair there stride by
## stride, one clog at a time, each stride a full lift (the same telegraph) and a stomp; on the spot a random lift sets
## the clog down a little to one side (a shift). Every random number comes from the seed given by seed_with().

## Where the middle of the pair is walking to (world x), while `walk_on`. (Never NAN: a value that is not equal to
## itself looks like a change in a paused world.)
var goal_x: float = 0.0
var walk_on: bool = false
var stride_m: float = 9.0
var shift_m: float = 0.5
## The pair's middle may not go outside this (world x).
var limit_left: float = -INF
var limit_right: float = INF

## Foot index -> Vector2(from offset, to offset) of the step it is making.
var _moves: Dictionary = {}
## Where the pair stands (world x): shifts are made around it.
var _home_x: float = 0.0
var _made: int = 0


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("cook_feet")
	build()
	_home_x = center_x()


## Seeds both clogs' clocks and rolls their first waits.
func seed_with(seed_value: int, life: int) -> void:
	build()
	for foot: Foot in feet:
		foot.rng.seed = SpawnPickScript.mix(seed_value, "cook_clog", life * 2 + foot.index)
		foot.timer = foot.rng.randf_range(def.interval_min_s, maxf(def.interval_max_s, def.interval_min_s))
		_home_x = center_x()


func center_x() -> float:
	return _origin().x + (feet[0].offset_x + feet[1].offset_x) * 0.5


func half_pair_m() -> float:
	return width_m() + def.pair_gap_cm * _scale() * 0.5


func walking() -> bool:
	return walk_on


func walk_to(x: float) -> void:
	goal_x = clampf(x, limit_left, limit_right)
	walk_on = true
	_home_x = goal_x


## A new place at once (a new life).
func place(x: float) -> void:
	build()
	walk_on = false
	_moves.clear()
	_home_x = x
	for foot: Foot in feet:
		_to_rest(foot)
		foot.offset_x = x - _origin().x + _base_offset(foot.index)
		foot.body.position = Vector3(foot.offset_x, 0.0, 0.0)


func _base_offset(index: int) -> float:
	var offset: float = (width_m() + def.pair_gap_cm * _scale()) * 0.5
	return -offset if index == 0 else offset


func step(delta: float) -> void:
	if def == null:
		return
	build()
	if enabled and walking():
		_drive_walk()
	super(delta)


## Starts the next stride once neither clog is in the air.
func _drive_walk() -> void:
	for foot: Foot in feet:
		if foot.phase == Phase.LIFT or foot.phase == Phase.HOLD or foot.phase == Phase.STOMP:
			return
	var middle: float = goal_x - _origin().x
	var want: Array[float] = [middle + _base_offset(0), middle + _base_offset(1)]
	if absf(want[0] - feet[0].offset_x) < 0.01 and absf(want[1] - feet[1].offset_x) < 0.01:
		walk_on = false
		return
	var dir: float = signf((want[0] + want[1]) - (feet[0].offset_x + feet[1].offset_x))
	if dir == 0.0:
		dir = 1.0
	var lead: int = 1 if dir > 0.0 else 0
	var apart: float = _base_offset(1) - _base_offset(0)
	var index: int = lead
	var to: float
	if feet[1].offset_x - feet[0].offset_x > apart + 0.01 and absf(want[1 - lead] - feet[1 - lead].offset_x) >= 0.01:
		index = 1 - lead # the trailing clog catches up
		to = feet[lead].offset_x - dir * apart
	elif absf(want[lead] - feet[lead].offset_x) >= 0.01:
		to = move_toward(feet[lead].offset_x, want[lead], stride_m)
	else:
		index = 1 - lead
		to = want[index]
	var mover: Foot = feet[index]
	_moves[index] = Vector2(mover.offset_x, to)
	mover.phase = Phase.LIFT
	mover.timer = def.lift_s
	lifted.emit(index)


func _step_foot(foot: Foot, delta: float) -> void:
	if walking() and foot.phase == Phase.REST:
		return # no shift of its own while it walks
	var before: Phase = foot.phase
	super(foot, delta)
	if before == Phase.REST and foot.phase == Phase.LIFT:
		var to: float = _home_x - _origin().x + _base_offset(foot.index) + foot.rng.randf_range(-shift_m, shift_m)
		# Never onto the other clog, never past the limits.
		var other: float = feet[1 - foot.index].offset_x
		to = minf(to, other - width_m() - 0.1) if foot.index == 0 else maxf(to, other + width_m() + 0.1)
		to = clampf(to, limit_left - _origin().x + _base_offset(foot.index), limit_right - _origin().x + _base_offset(foot.index))
		_moves[foot.index] = Vector2(foot.offset_x, to)
	if not _moves.has(foot.index):
		return
	var move: Vector2 = _moves[foot.index]
	var total: float = maxf(def.lift_s + def.hold_s, 0.01)
	if foot.phase == Phase.LIFT or foot.phase == Phase.HOLD:
		var done: float = (def.lift_s - foot.timer) if foot.phase == Phase.LIFT else (total - foot.timer)
		var u: float = clampf(done / total, 0.0, 1.0)
		foot.offset_x = lerpf(move.x, move.y, smoothstep(0.35, 1.0, u)) # up first, then across
		for body: Node3D in bodies_under(foot):
			_let_through(foot, body)
	else:
		foot.offset_x = move.y
		_moves.erase(foot.index)


# --- The picture: a kitchen clog, turned a little outward so its length shows ------------------------

func _build_slipper(body: Node3D, w: float, h: float) -> Node3D:
	var side: float = -1.0 if _made % 2 == 0 else 1.0
	_made += 1
	var look: Node3D = Node3D.new()
	look.name = "Look"
	look.position = Vector3(0.0, h * 0.5, 0.0)
	body.add_child(look)
	var inner: Node3D = Node3D.new()
	inner.name = "Clog"
	inner.position = Vector3(0.0, -h * 0.5, 0.0)
	look.add_child(inner)
	var upper: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in [Vector2(-0.47, 0.22), Vector2(-0.47, 0.74), Vector2(-0.4, 0.82), Vector2(-0.14, 0.8), Vector2(-0.06, 0.98),
			Vector2(0.16, 1.0), Vector2(0.34, 0.86), Vector2(0.47, 0.62), Vector2(0.5, 0.42), Vector2(0.48, 0.22)]:
		upper.append(Vector2(side * p.x * w, p.y * h))
	var sole: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in [Vector2(-0.5, 0.0), Vector2(0.45, 0.0), Vector2(0.5, 0.1), Vector2(0.5, 0.24), Vector2(-0.5, 0.24)]:
		sole.append(Vector2(side * p.x * w, p.y * h))
	GrayShapesScript.add_prism(inner, "Sole", sole, LOOK_DEPTH_M * 1.1, def.sole_color)
	GrayShapesScript.add_prism(inner, "Upper", upper, LOOK_DEPTH_M, def.shoe_color)
	# The opening with the foot in it, the heel strap, and the vent holes on the toe.
	GrayShapesScript.add_ball(inner, "Ankle", Vector3(w * 0.34, h * 0.34, LOOK_DEPTH_M * 0.8), SKIN,
		Vector3(-side * 0.27 * w, 0.86 * h, 0.0))
	PrologueSetScript.add_mesh(inner, "Strap", PrologueSetScript.box_mesh(Vector3(w * 0.05, h * 0.34, LOOK_DEPTH_M * 1.04)),
		def.shoe_color.lightened(0.25), Vector3(-side * 0.44 * w, 0.84 * h, 0.0))
	for i: int in 3:
		GrayShapesScript.add_ball(inner, "Vent%d" % i, Vector3(0.14, 0.14, 0.06), def.shoe_color.darkened(0.45),
			Vector3(side * (0.1 + 0.11 * float(i)) * w, (0.72 - 0.09 * float(i)) * h, LOOK_DEPTH_M * 0.5 + 0.02))
	PrologueSetScript.add_mesh(inner, "Tread", PrologueSetScript.box_mesh(Vector3(w * 0.92, 0.03, LOOK_DEPTH_M * 0.9)),
		def.sole_color.darkened(0.3), Vector3(0.0, -0.02, 0.0))
	return look


const SpawnPickScript := preload("res://systems/spawn_pick.gd")
