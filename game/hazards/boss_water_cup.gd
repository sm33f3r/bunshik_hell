extends Node3D
## The steel water cup on the boss arena's counter (task 3d-3a; data: BossWaterCupDef, data/arena/water_cup.tres). Built anew with every life (a death: a full cup again) and gone for good when the boss is beaten.
## - STANDING: a solid box (7.5 x 8 cm real) on the counter between the lid and the pan: he hops onto it and over it. A ROLL into it from the left (the roll input, facing right, beside its left face) tips it.
##   Any other move, and a roll from the right, do nothing.
## - TIPPING -> LYING: it falls toward the pan about its bottom right corner in `tip_s`; the water pours in an arc over the pan wall for `pour_s` and the boss's noodles hang limp (BossFight.soak). The empty cup
##   lies on its side, harmless and not solid.
## - REFILL: `refill_s` after it was tipped the manager's hand (the throw's jointed arm, no collider: it never hurts him) comes down from above, stands the cup up and fills it, and goes up again. While he
##   stands on or beside the spot (`stand_clear_m`) it waits above. Then the cup is solid and full again.
## Gray box. `set_enabled(false)` holds it still; `clear()` (a defeat) takes it all away.

signal tipped
signal refilled

enum Phase { STANDING, TIPPING, LYING, WAITING, DOWN, HOLD, UP, GONE }

const DefScript := preload("res://hazards/boss_water_cup_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const ArmScript := preload("res://hazards/manager_arm.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const LayersScript := preload("res://systems/layers.gd")
const PoseScript := preload("res://hazards/manager_pose_def.gd")

var def: DefScript
var enabled: bool = true
var phase: Phase = Phase.STANDING
## Seconds until the hand comes (only after it was tipped), and the seconds the phase has run.
var refill_left: float = 0.0
var phase_t: float = 0.0
## How many times it was tipped in this life.
var tips: int = 0

var _game_state: Object = null
var _fight_fn: Callable = Callable()
var _m: float = 0.1745
var _depth: float = 0.0
var _x: float = 0.0
var _top: float = 0.0
var _width: float = 0.0
var _height: float = 0.0
var _pan_x: float = 0.0
var _pan_y: float = 0.0
var _wall_left: float = 0.0
var _pivot: Node3D = null
var _water: MeshInstance3D = null
var _solid: StaticBody3D = null
var _arm: ArmScript = null
var _drops: Array[Dictionary] = []
var _poured: bool = false
var _player: Node3D = null


## Built with the arena's life. `fight_fn` gives the fight (null before the boss has risen). Returns false when the arena's parts are not there.
func build(builder: Node, arena_def: ArenaDefScript, cup_def: DefScript, game_state: Object, fight_fn: Callable) -> bool:
	def = cup_def
	_game_state = game_state
	_fight_fn = fight_fn
	if def == null or not builder.has_method("platform"):
		return false
	var wall_l: Object = builder.call("platform", arena_def.pan_wall_left_id)
	var wall_r: Object = builder.call("platform", arena_def.pan_wall_right_id)
	var stove: Object = builder.call("platform", arena_def.stove_platform_id)
	var counter: Object = builder.call("platform", arena_def.counter_platform_id)
	if wall_l == null or wall_r == null or stove == null or counter == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_water_cup")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	_width = def.cup_width_cm * _m
	_height = def.cup_height_cm * _m
	_wall_left = float(wall_l.get("left"))
	_x = _wall_left - def.gap_to_pan_m - _width * 0.5
	_top = float(stove.get("top")) if _x >= float(stove.get("left")) else float(counter.get("top"))
	_pan_x = (float(wall_l.get("right")) + float(wall_r.get("left"))) * 0.5
	_pan_y = float(wall_l.get("top")) + 0.3
	_build_picture()
	_build_solid()
	_pose(0.0)
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (the context, the layout check, the tests) ---------------------------------------------------------

## The x of its left and right edge where it stands (it is a place nothing aims at, whatever it is doing), or INF when it is gone.
func span() -> Vector2:
	if phase == Phase.GONE:
		return Vector2(INF, INF)
	return Vector2(_x - _width * 0.5, _x + _width * 0.5)


func centre_x() -> float:
	return _x


func top() -> float:
	return _top


func cup_size() -> Vector2:
	return Vector2(_width, _height)


func is_standing() -> bool:
	return phase == Phase.STANDING


func is_solid() -> bool:
	return _solid != null and _solid.collision_layer != 0


func is_full() -> bool:
	return _water != null and _water.visible


## The hand is in the picture (coming, holding or going).
func hand_visible() -> bool:
	return _arm != null and _arm.visible


func phase_name() -> String:
	return String(Phase.keys()[phase]).to_lower()


func solid_body() -> StaticBody3D:
	return _solid


# --- Building ----------------------------------------------------------------------------------------------------

func _build_picture() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_pivot.position = Vector3(_x + _width * 0.5, _top, 0.0)
	var cup: MeshInstance3D = MeshInstance3D.new()
	cup.name = "Cup"
	var body: CylinderMesh = CylinderMesh.new()
	body.top_radius = _width * 0.5
	body.bottom_radius = _width * 0.42
	body.height = _height
	body.radial_segments = 20
	cup.mesh = body
	cup.material_override = PrologueSetScript.material(def.cup_color)
	cup.set_meta("kind", "water_cup")
	cup.set_meta("real_cm", Vector2(def.cup_width_cm, def.cup_height_cm))
	_pivot.add_child(cup)
	cup.position = Vector3(-_width * 0.5, _height * 0.5, 0.0)
	_water = MeshInstance3D.new()
	_water.name = "Water"
	var fill: CylinderMesh = CylinderMesh.new()
	fill.top_radius = _width * 0.46
	fill.bottom_radius = _width * 0.4
	fill.height = _height * 0.7
	fill.radial_segments = 20
	_water.mesh = fill
	var material: StandardMaterial3D = PrologueSetScript.material(def.water_color)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water.material_override = material
	_pivot.add_child(_water)
	_water.position = Vector3(-_width * 0.5, _height * 0.4, 0.0)


func _build_solid() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = LayersScript.WORLD
	_solid.collision_mask = 0
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(_width, _height, _depth)
	var node: CollisionShape3D = CollisionShape3D.new()
	node.name = "CollisionShape3D"
	node.shape = shape
	_solid.add_child(node)
	add_child(_solid)
	_solid.position = Vector3(_x, _top + _height * 0.5, 0.0)


## The cup tipped `u` (0 = standing, 1 = lying on its side toward the pan).
func _pose(u: float) -> void:
	var e: float = u * u * (3.0 - 2.0 * u)
	_pivot.rotation = Vector3(0.0, 0.0, -PI * 0.5 * e)


# --- Each frame ------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null or phase == Phase.GONE:
		return
	if _game_state != null and bool(_game_state.get("boss_defeated")):
		clear()
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	_step_drops(delta)
	phase_t += delta
	match phase:
		Phase.STANDING:
			if _rolled_into():
				_tip()
		Phase.TIPPING:
			refill_left = maxf(refill_left - delta, 0.0)
			var u: float = clampf(phase_t / maxf(def.tip_s, 0.01), 0.0, 1.0)
			_pose(u)
			if not _poured and phase_t >= def.tip_s * 0.6:
				_pour()
			if u >= 1.0:
				_enter(Phase.LYING)
		Phase.LYING, Phase.WAITING:
			refill_left = maxf(refill_left - delta, 0.0)
			if refill_left <= 0.0:
				if _someone_there():
					phase = Phase.WAITING # the hand hovers above until he is clear of the spot
					_ensure_arm()
					_show_arm(1.0, 0.0)
				else:
					_start_hand()
		Phase.DOWN:
			var u: float = clampf(phase_t / maxf(def.hand_down_s, 0.01), 0.0, 1.0)
			_show_arm(1.0 - u, u)
			if u >= 1.0:
				_enter(Phase.HOLD)
		Phase.HOLD:
			var u: float = clampf(phase_t / maxf(def.hand_hold_s, 0.01), 0.0, 1.0)
			_pose(1.0 - clampf(u * 2.0, 0.0, 1.0)) # it stands up in the first half of the hold
			_show_arm(0.0, 1.0)
			if u >= 0.5 and not _water.visible:
				_water.visible = true
				_solid.collision_layer = LayersScript.WORLD
			if u >= 1.0:
				_enter(Phase.UP)
		Phase.UP:
			var u: float = clampf(phase_t / maxf(def.hand_up_s, 0.01), 0.0, 1.0)
			_show_arm(u, 1.0 - u)
			if u >= 1.0:
				_free_arm()
				_poured = false
				_enter(Phase.STANDING)
				refilled.emit()


func _enter(next: Phase) -> void:
	phase = next
	phase_t = 0.0


# --- Tipping ---------------------------------------------------------------------------------------------------

## A roll toward the pan, from the left, with his side against its left face.
func _rolled_into() -> bool:
	if not is_instance_valid(_player) or String(_player.call("state_name")) != "roll" or float(_player.get("facing")) <= 0.0 or _player.get("held_by") != null:
		return false
	var half: float = float(_player.get("body_half_height"))
	var gap: float = (_x - _width * 0.5) - (_player.global_position.x + half) # the space between his right side and the cup's left face
	if gap > def.roll_reach_m or gap < -0.1:
		return false
	return _player.global_position.y - half < _top + _height - 0.2 # beside it, not rolling across its top


func _tip() -> void:
	tips += 1
	_enter(Phase.TIPPING)
	refill_left = def.refill_s
	_solid.collision_layer = 0 # knocked flat: no longer solid
	_poured = false
	tipped.emit()


## The water leaves the cup: it pours in an arc over the pan wall onto the boss, and the noodles hang limp.
func _pour() -> void:
	_poured = true
	_water.visible = false
	var mouth: Vector3 = Vector3(_x + _width * 0.5 + _height, _top + _width * 0.5, 0.0)
	for i: int in 8:
		_drops.append({"node": null, "from": mouth, "to": Vector3(_pan_x, _pan_y, 0.0), "t": -float(i) * def.pour_s / 8.0})
	var fight: FightScript = _fight_fn.call() as FightScript if _fight_fn.is_valid() else null
	if fight != null and is_instance_valid(fight):
		fight.soak(def.limp_s)


func _step_drops(delta: float) -> void:
	var still: Array[Dictionary] = []
	for drop: Dictionary in _drops:
		var t: float = float(drop["t"]) + delta
		drop["t"] = t
		var node: MeshInstance3D = drop["node"]
		if t < 0.0:
			still.append(drop)
			continue
		if node == null:
			node = MeshInstance3D.new()
			node.name = "WaterDrop"
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = _width * 0.12
			sphere.height = _width * 0.24
			node.mesh = sphere
			node.material_override = PrologueSetScript.material(def.water_color)
			add_child(node)
			drop["node"] = node
		var u: float = clampf(t / 0.5, 0.0, 1.0)
		var from: Vector3 = drop["from"]
		var to: Vector3 = drop["to"]
		node.global_position = from.lerp(to, u) + Vector3(0.0, def.pour_arc_m * 4.0 * u * (1.0 - u), 0.0)
		if u >= 1.0:
			node.queue_free()
			continue
		still.append(drop)
	_drops = still


# --- The hand ------------------------------------------------------------------------------------------------------

## He is on or beside the spot the cup stands up on.
func _someone_there() -> bool:
	if not is_instance_valid(_player):
		return false
	var half: float = float(_player.get("body_half_height"))
	var reach: float = _width * 0.5 + half + def.stand_clear_m
	return absf(_player.global_position.x - _x) < reach and _player.global_position.y - half < _top + _height + 1.0


func _start_hand() -> void:
	_enter(Phase.DOWN)
	_ensure_arm()
	_show_arm(1.0, 0.0)


func _ensure_arm() -> void:
	if def.arm == null or _arm != null:
		return
	_arm = ArmScript.new()
	_arm.name = "Hand"
	add_child(_arm)
	_arm.build(def.arm, _m)
	_arm.visible = true

## The arm with its grip `height` (0..1 of `hand_height_m`) over the cup's mouth, the fingers closed `grip` (0..1) of the way.
func _show_arm(height: float, grip: float) -> void:
	if _arm == null:
		return
	var from: PoseScript = def.arm.pose("reach")
	var to: PoseScript = def.arm.pose("catch")
	_arm.apply(from, to, grip)
	var target: Vector2 = Vector2(_x, _top + _height + 0.3 + def.hand_height_m * height)
	var offset: Vector2 = _arm.grip_offset()
	_arm.position = Vector3(target.x - offset.x, target.y - offset.y, _depth * 0.45)


func _free_arm() -> void:
	if _arm != null:
		_arm.queue_free()
		_arm = null


# --- Gone ------------------------------------------------------------------------------------------------------------

## Everything of it away (a defeat): no cup, no water, no hand, nothing solid.
func clear() -> void:
	phase = Phase.GONE
	_free_arm()
	for drop: Dictionary in _drops:
		if drop["node"] != null and is_instance_valid(drop["node"]):
			(drop["node"] as MeshInstance3D).queue_free()
	_drops.clear()
	if _solid != null:
		_solid.collision_layer = 0
		_solid.queue_free()
		_solid = null
	if _pivot != null:
		_pivot.queue_free()
		_pivot = null
		_water = null
