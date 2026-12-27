extends "res://items/usable_object.gd"
## A heavy object of the kitchen (뚝배기, pot, steel bowl, ladle, spoon, chopsticks). It is a usable object like
## the pots and the 정수기: the highlight (dim without the 나트륨), `special` near it, the cost, single use. What
## is its own: it drops STRAIGHT DOWN to the floor lane under it and only hits at impact, through the reaction
## table ("heavy_object"). Something it pins carries it until the pin ends. Once it lies on the floor (after a
## drop that pinned nothing, or after the pin) it is a SOLID prop he can stand on, until the life starts over.
## A body it overlaps at that moment passes through it until the two are apart, so nobody is stuck in it or
## thrown out of it. Origin: the middle of its base. Numbers: its def.

## It reached the floor. `pinned` = what it holds now, or null.
signal landed(pinned: Node3D)

const EnemyBaseScript := preload("res://enemies/enemy_base.gd")
const Layers := preload("res://systems/layers.gd")

## He can use it from this far below to this far above where he would stand for it.
const REACH_BELOW_M: float = 1.0
const REACH_ABOVE_M: float = 3.0
## A mounted one has come forward off its shelf into the lane after this long.
const FORWARD_S: float = 0.25
## How fast it settles over the middle of what it pins (it may only have caught an end of it).
const SETTLE_MPS: float = 12.0
## A body this close to the solid prop still counts as overlapping it.
const CLEAR_MARGIN_M: float = 0.02

## Its size in game metres (width, height, depth).
var size_m: Vector3 = Vector3.ONE
## The floor he stands on to use it, and the floor it drops to.
var stand_y: float = 0.0
var floor_y: float = 0.0
## What it is pinning (null = nothing).
var holding: EnemyBaseScript = null

## Task 3d-2b: the arena's lid is a solid prop at rest too (standable from the moment it lies on the counter, no special needed first): set by the arena through `rest_solid`. A push (special) then
## changes nothing he can see: it lies where it lies, pins what is under it and stays solid.
var solid_at_rest: bool = false

## Task 3d-3b: the arena's lid in the fight. `use_gate` (-> bool) says whether it may be used right now at all (false: it is not highlighted and nothing happens); `use_hook` (facing) -> bool takes
## the use over once the 나트륨 is paid (true: the steam stun runs instead of the push; false: the old push). Both are set by KitchenArena; without them it is the plain heavy object.
var use_gate: Callable = Callable()
var use_hook: Callable = Callable()

var _solid_shape: CollisionShape3D
## Bodies that pass through the solid prop because they were inside it when it became solid.
var _passing: Array[PhysicsBody3D] = []
var _shelf_depth: float = 0.0
var _fall_time: float = 0.0
var _fall_speed: float = 0.0


## Called by the section builder once it stands where it belongs. shelf_depth 0 = not on a shelf.
func setup_drop(p_def: EnvSpecialDefScript, m_per_cm: float, p_stand_y: float, p_floor_y: float, shelf_depth: float) -> void:
	def = p_def
	stand_y = p_stand_y
	floor_y = p_floor_y
	_shelf_depth = shelf_depth
	var round_shape: bool = def.shape in ["ttukbaegi", "pot", "bowl", "tin", "lid"]
	size_m = Vector3(def.width_cm, def.height_cm, def.width_cm * (1.0 if round_shape else 0.25)) * m_per_cm
	_home = transform
	_build_visual()
	_build_solid()
	_rest_look()
	set_highlight(Highlight.NONE)


func use_center() -> Vector3:
	var base: Vector3 = global_position if is_inside_tree() else position
	return base + Vector3(0.0, size_m.y * 0.5, 0.0)


func can_use() -> bool:
	return super() and (not use_gate.is_valid() or bool(use_gate.call()))


## Along the lane only (a shelf is far above his head).
func distance_to(point: Vector3) -> float:
	return absf(point.x - use_center().x)


func in_range_of(point: Vector3) -> bool:
	return can_use() and distance_to(point) <= def.use_range_m \
		and point.y >= stand_y - REACH_BELOW_M and point.y <= stand_y + REACH_ABOVE_M


## It is a prop in the world now (bodies still inside it excepted, see is_passing).
func is_solid() -> bool:
	return _solid_shape != null and not _solid_shape.disabled


## `body` was inside it when it became solid and has not left it yet.
func is_passing(body: PhysicsBody3D) -> bool:
	return _passing.has(body)


## Where it lies at the start of a life (its place in the layout).
func home_position() -> Vector3:
	return _home.origin


## The arena's lid lies solid wherever it rests (on the counter, after the emerge or from the start) or not.
func rest_solid(on: bool) -> void:
	solid_at_rest = on
	if on and phase == Phase.READY:
		if is_inside_tree():
			_make_solid()
		elif not tree_entered.is_connected(_on_rest_entered):
			tree_entered.connect(_on_rest_entered, CONNECT_ONE_SHOT) # (not built into the world yet: solid as it enters)
	elif not on and phase == Phase.READY:
		_clear_solid()


func _on_rest_entered() -> void:
	if solid_at_rest and phase == Phase.READY:
		_make_solid()


## The arena's lid as the pan's cover (task 3c-iii-b2b-3): it rests at `at`, solid and standable, and is no usable object until it is reset (the emerge slides it off).
func set_cover(at: Vector3) -> void:
	global_position = at
	if _visual != null:
		_visual.rotation = Vector3.ZERO
	phase = Phase.SPENT
	_make_solid()


## ... and while the mass pushes it off: drawn at `at`, tipped by `tilt` (radians about the lane's depth axis), not solid.
func slide_to(at: Vector3, tilt: float) -> void:
	_clear_solid()
	global_position = at
	if _visual != null:
		_visual.rotation = Vector3(0.0, 0.0, tilt)


func reset() -> void:
	_clear_solid()
	holding = null
	_fall_time = 0.0
	_fall_speed = 0.0
	super()
	_rest_look()
	if solid_at_rest:
		_make_solid()


func _start_fall() -> void:
	if use_hook.is_valid() and bool(use_hook.call(_facing)):
		phase = Phase.SPENT # (the hook moves it: it is no usable object until it is reset)
		return
	phase = Phase.MOVING
	_fall_time = 0.0
	_fall_speed = 0.0
	if _visual != null:
		_visual.scale = Vector3.ONE


func step_fall(delta: float) -> void:
	if phase != Phase.MOVING:
		return
	_fall_time += delta
	_fall_speed = minf(_fall_speed + def.fall_gravity * delta, MAX_FALL_SPEED)
	var pos: Vector3 = global_position
	pos.y = maxf(pos.y - _fall_speed * delta, floor_y)
	pos.z = lerpf(_home.origin.z, 0.0, clampf(_fall_time / FORWARD_S, 0.0, 1.0))
	if pos.y <= floor_y + 0.0001: # (a Vector3 holds float32: a floor at 30.02 rounds a hair above the double)
		pos.z = 0.0
		phase = Phase.SPENT
	global_position = pos
	if phase == Phase.SPENT:
		_impact()


## Everything standing under it takes the hit, once. The first one it pins carries it.
func _impact() -> void:
	var world: World3D = get_world_3d() if is_inside_tree() else null
	for enemy: EnemyBaseScript in EnvQueryScript.enemies_in_box(world, use_center(), size_m):
		var was: bool = enemy.is_pinned()
		hit_ids.append(enemy.get_instance_id())
		last_hits.append(enemy)
		enemy.receive_attack(ReactionTableScript.ATTACK_HEAVY_OBJECT, _facing,
			{"pin_s": def.pin_s(), "pin_points": def.pin_points, "pin_width_m": size_m.x})
		if holding == null and not was and enemy.is_pinned():
			holding = enemy
	_carry(0.0)
	if holding == null:
		_make_solid()
	landed.emit(holding)


func _physics_process(delta: float) -> void:
	super(delta)
	_release_passing()
	_carry(delta)


## On top of what it pins (as squashed as it is drawn); on the floor once that is over, where it settled.
func _carry(delta: float) -> void:
	if holding == null:
		return
	if is_instance_valid(holding) and holding.is_pinned():
		global_position.x = move_toward(global_position.x, holding.global_position.x, SETTLE_MPS * delta)
		global_position.y = holding.global_position.y + holding.body_height * EnemyBaseScript.PIN_SQUASH
		return
	holding = null
	global_position.y = floor_y
	_make_solid()


# --- Spent: a solid prop ------------------------------------------------------------------------------

## A box as wide and high as the object, off until it lies on the floor.
func _build_solid() -> void:
	if _solid_shape != null:
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	_solid_shape = CollisionShape3D.new()
	_solid_shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size_m
	_solid_shape.shape = box
	_solid_shape.position = Vector3(0.0, size_m.y * 0.5, 0.0)
	_solid_shape.disabled = true
	body.add_child(_solid_shape)
	add_child(body)


func _make_solid() -> void:
	if _solid_shape == null or is_solid() or not is_inside_tree():
		return
	var solid: StaticBody3D = _solid_shape.get_parent() as StaticBody3D
	solid.force_update_transform()
	for body: PhysicsBody3D in _bodies_inside():
		body.add_collision_exception_with(solid)
		_passing.append(body)
	_solid_shape.disabled = false
	_lift_loot()


## The 떡 and the enemies that are in the prop's box now.
func _bodies_inside() -> Array[PhysicsBody3D]:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size_m + Vector3.ONE * CLEAR_MARGIN_M * 2.0
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, use_center())
	query.collision_mask = Layers.PLAYER | Layers.ENEMY
	var out: Array[PhysicsBody3D] = []
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 32):
		var body: PhysicsBody3D = hit["collider"] as PhysicsBody3D
		if body != null and not out.has(body):
			out.append(body)
	return out


## Whoever has left the prop collides with it again.
func _release_passing() -> void:
	if _passing.is_empty():
		return
	var inside: Array[PhysicsBody3D] = _bodies_inside()
	for i: int in range(_passing.size() - 1, -1, -1):
		if not is_instance_valid(_passing[i]):
			_passing.remove_at(i)
		elif not inside.has(_passing[i]):
			_passing[i].remove_collision_exception_with(_solid_shape.get_parent())
			_passing.remove_at(i)


## A drop lying where the prop is now (the 라면's, when the tear kills it) goes on top of it: inside, he
## could never touch it.
func _lift_loot() -> void:
	var top: float = global_position.y + size_m.y
	for node: Node in get_tree().get_nodes_in_group("dropped_loot"):
		var loot: Node3D = node as Node3D
		if loot != null and absf(loot.global_position.x - global_position.x) < size_m.x * 0.5 \
				and loot.global_position.y > floor_y - CLEAR_MARGIN_M and loot.global_position.y < top + EnemyBaseScript.DROP_HEIGHT:
			loot.global_position.y = top + EnemyBaseScript.DROP_HEIGHT


func _clear_solid() -> void:
	for body: PhysicsBody3D in _passing:
		if is_instance_valid(body):
			body.remove_collision_exception_with(_solid_shape.get_parent())
	_passing.clear()
	if _solid_shape != null:
		_solid_shape.disabled = true


## On a shelf it is drawn as shallow as the shelf (it never reaches into the lane).
func _rest_look() -> void:
	if _visual != null:
		_visual.scale = Vector3(1.0, 1.0, minf(_shelf_depth / size_m.z, 1.0) if _shelf_depth > 0.0 else 1.0)


# --- Gray-box look ------------------------------------------------------------------------------------

## One material for every part, so the highlight lights the whole thing.
func _build_visual() -> void:
	if def == null or _visual != null:
		return
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = def.tint
	_mat.roughness = 0.5
	var w: float = size_m.x
	var h: float = size_m.y
	match def.shape:
		"ttukbaegi":
			_cylinder("Body", w * 0.46, w * 0.34, h * 0.8, Vector3(0.0, h * 0.4, 0.0))
			_cylinder("Rim", w * 0.5, w * 0.5, h * 0.2, Vector3(0.0, h * 0.9, 0.0))
		"pot":
			_cylinder("Body", w * 0.4, w * 0.4, h * 0.85, Vector3(0.0, h * 0.425, 0.0))
			_cylinder("Lid", w * 0.42, w * 0.42, h * 0.15, Vector3(0.0, h * 0.925, 0.0))
			_box("Handles", Vector3(w, h * 0.1, w * 0.15), Vector3(0.0, h * 0.65, 0.0))
		"bowl":
			_cylinder("Body", w * 0.5, w * 0.25, h, Vector3(0.0, h * 0.5, 0.0))
		"tin": # the arena's 고추장 tin: a plain can with a rim
			_cylinder("Body", w * 0.48, w * 0.48, h * 0.9, Vector3(0.0, h * 0.45, 0.0))
			_cylinder("Rim", w * 0.5, w * 0.5, h * 0.1, Vector3(0.0, h * 0.95, 0.0))
		"lid": # the arena's cast-iron lid: a flat disc with a knob
			_cylinder("Disc", w * 0.5, w * 0.5, h * 0.55, Vector3(0.0, h * 0.275, 0.0))
			_cylinder("Knob", w * 0.07, w * 0.07, h * 0.45, Vector3(0.0, h * 0.775, 0.0))
		"ladle":
			_cylinder("Cup", w * 0.16, w * 0.1, h, Vector3(-w * 0.34, h * 0.5, 0.0))
			_box("Handle", Vector3(w * 0.7, h * 0.3, w * 0.07), Vector3(w * 0.15, h * 0.6, 0.0))
		"stapler":
			_box("Base", Vector3(w, h * 0.4, size_m.z), Vector3(0.0, h * 0.2, 0.0))
			_box("Arm", Vector3(w * 0.92, h * 0.5, size_m.z * 0.85), Vector3(-w * 0.02, h * 0.65, 0.0))
			_box("Head", Vector3(w * 0.14, h * 0.3, size_m.z * 0.7), Vector3(-w * 0.43, h * 0.45, 0.0))
		"spoon":
			_cylinder("Cup", w * 0.14, w * 0.1, h, Vector3(-w * 0.36, h * 0.5, 0.0))
			_box("Handle", Vector3(w * 0.74, h * 0.45, w * 0.07), Vector3(w * 0.13, h * 0.35, 0.0))
		_: # chopsticks
			_box("StickA", Vector3(w, h * 0.6, h * 0.6), Vector3(0.0, h * 0.3, -h * 0.6))
			_box("StickB", Vector3(w, h * 0.6, h * 0.6), Vector3(0.0, h * 0.7, h * 0.6))
	if def.display_name == "":
		return # a thing with no name has no label (the loft's stapler: no text)
	_label = Label3D.new()
	_label.text = "%s\n[special: %d 나트륨]" % [def.display_name, def.natrium_cost]
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 56
	_label.pixel_size = 0.006
	_label.outline_size = 10
	_label.position = Vector3(0.0, h + 0.55, 0.0)
	add_child(_label)


func _box(part: String, size: Vector3, at: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_part(part, box, at)


func _cylinder(part: String, top: float, bottom: float, height: float, at: Vector3) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 16
	_part(part, cylinder, at)


func _part(part: String, mesh: Mesh, at: Vector3) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = part
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _mat
	_visual.add_child(instance)
