extends "res://items/usable_object.gd"
## A heavy object of the kitchen (뚝배기, pot, steel bowl, ladle, spoon, chopsticks). It is a usable object like
## the pots and the 정수기: the highlight (dim without the 나트륨), `special` near it, the cost, single use. What
## is its own: it drops STRAIGHT DOWN to the floor lane under it and only hits at impact, through the reaction
## table ("heavy_object"). Something it pins carries it until the pin ends; then it lies on the floor, a
## harmless prop with no collider, until the life starts over. Origin: the middle of its base. Numbers: its def.

## It reached the floor. `pinned` = what it holds now, or null.
signal landed(pinned: Node3D)

const EnemyBaseScript := preload("res://enemies/enemy_base.gd")

## He can use it from this far below to this far above where he would stand for it.
const REACH_BELOW_M: float = 1.0
const REACH_ABOVE_M: float = 3.0
## A mounted one has come forward off its shelf into the lane after this long.
const FORWARD_S: float = 0.25
## How fast it settles over the middle of what it pins (it may only have caught an end of it).
const SETTLE_MPS: float = 12.0

## Its size in game metres (width, height, depth).
var size_m: Vector3 = Vector3.ONE
## The floor he stands on to use it, and the floor it drops to.
var stand_y: float = 0.0
var floor_y: float = 0.0
## What it is pinning (null = nothing).
var holding: EnemyBaseScript = null

var _shelf_depth: float = 0.0
var _fall_time: float = 0.0
var _fall_speed: float = 0.0


## Called by the section builder once it stands where it belongs. shelf_depth 0 = not on a shelf.
func setup_drop(p_def: EnvSpecialDefScript, m_per_cm: float, p_stand_y: float, p_floor_y: float, shelf_depth: float) -> void:
	def = p_def
	stand_y = p_stand_y
	floor_y = p_floor_y
	_shelf_depth = shelf_depth
	var round_shape: bool = def.shape in ["ttukbaegi", "pot", "bowl"]
	size_m = Vector3(def.width_cm, def.height_cm, def.width_cm * (1.0 if round_shape else 0.25)) * m_per_cm
	_home = transform
	_build_visual()
	_rest_look()
	set_highlight(Highlight.NONE)


func use_center() -> Vector3:
	var base: Vector3 = global_position if is_inside_tree() else position
	return base + Vector3(0.0, size_m.y * 0.5, 0.0)


## Along the lane only (a shelf is far above his head).
func distance_to(point: Vector3) -> float:
	return absf(point.x - use_center().x)


func in_range_of(point: Vector3) -> bool:
	return can_use() and distance_to(point) <= def.use_range_m \
		and point.y >= stand_y - REACH_BELOW_M and point.y <= stand_y + REACH_ABOVE_M


func reset() -> void:
	holding = null
	_fall_time = 0.0
	_fall_speed = 0.0
	super()
	_rest_look()


func _start_fall() -> void:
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
	if pos.y <= floor_y:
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
	landed.emit(holding)


func _physics_process(delta: float) -> void:
	super(delta)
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
		"ladle":
			_cylinder("Cup", w * 0.16, w * 0.1, h, Vector3(-w * 0.34, h * 0.5, 0.0))
			_box("Handle", Vector3(w * 0.7, h * 0.3, w * 0.07), Vector3(w * 0.15, h * 0.6, 0.0))
		"spoon":
			_cylinder("Cup", w * 0.14, w * 0.1, h, Vector3(-w * 0.36, h * 0.5, 0.0))
			_box("Handle", Vector3(w * 0.74, h * 0.45, w * 0.07), Vector3(w * 0.13, h * 0.35, 0.0))
		_: # chopsticks
			_box("StickA", Vector3(w, h * 0.6, h * 0.6), Vector3(0.0, h * 0.3, -h * 0.6))
			_box("StickB", Vector3(w, h * 0.6, h * 0.6), Vector3(0.0, h * 0.7, h * 0.6))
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
