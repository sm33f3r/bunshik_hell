extends "res://enemies/noodle_dummy.gd"
## The 라면 (gray box: a clump of noodles). It waits at its spot until it is first on screen, then creeps
## after the 떡 along its floor lane (the noodle dummy's creep), and lashes at him when he is in reach:
## a warning (steam puff, strands coiling back), then the strands strike along the floor. Touching it
## hurts through the normal contact path. Attacks go through the reaction table's "noodle" row; water
## swells it a STAGE at a time (slower and bigger; a stage wears off), and the last pour makes it slump
## into a soggy heap, dead. A heavy object dropped on it pins it (it stays put and only reaches him close by);
## when the pin ends the pinned part tears off and it gets away with fewer body points, smaller, or dies if
## none are left. It only counts down when its def says so. Numbers: RamenDef.
## Chasing, it HOPS (never climbs): onto whatever is in its way when the top is low enough, and along the route
## up or across the platforms (HopRoute) when he is higher or on another one; a short crouch comes first. When
## he is lower it walks off the edge. A pinned one does not hop.

signal lash_warned
signal lash_struck
## A hit it soaked up.
signal absorbed
## The swell stage changed (0 = back to normal).
signal swell_changed(swell_stage: int)
## One swell stage wore off.
signal swell_worn(swell_stage: int)
## The pin ended and it got away with this many body points.
signal torn(points_left: int)
## It crouches to hop; it leaves the ground; it comes down.
signal hop_crouched
signal hopped(from: Vector3, to: Vector3)
signal hop_landed

const RamenDefScript := preload("res://enemies/ramen_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")

enum Lash { READY, TELEGRAPH, STRIKE }
enum Hop { NONE, CROUCH, AIR }

const NOODLE_COLOR: Color = Color(0.95, 0.78, 0.3)
const NOODLE_DARK: Color = Color(0.85, 0.62, 0.2)
const STEAM_COLOR: Color = Color(1.0, 1.0, 1.0, 0.75)
const SOGGY_TINT: Color = Color(0.45, 0.5, 0.55, 0.6)
const ABSORB_COLOR: Color = Color(1.0, 0.95, 0.4, 0.9)
const ABSORB_S: float = 0.5
## Depth of its collision box (it lives in the character lane).
const DEPTH_M: float = 0.8
## He may be this far past the lane's ends and still count as being on it.
const LANE_SLACK_M: float = 1.0
## How far ahead it feels for something in its way.
const PROBE_M: float = 0.12
## It starts a route's hop this close to the takeoff spot.
const TAKEOFF_SLACK_M: float = 0.15
## How far a hop arcs over the straight line between its ends, at least.
const HOP_ARC_M: float = 0.5
const HOP_MIN_S: float = 0.2
## The crouch: how it is drawn (wider, lower).
const CROUCH_SHAPE: Vector3 = Vector3(1.2, 0.6, 1.0)

## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0
@export var start_dir: float = -1.0

## The floor lanes of the map as x ranges (set by the section builder). Empty = no limit.
var lanes: Array[Vector2] = []
## The platforms it can route over (set by the section builder). Empty = it only hops what is in its way.
var surfaces: Array[HopRouteScript.Surface] = []
var hop: Hop = Hop.NONE
## Time left of the crouch, or time gone of the hop.
var hop_timer: float = 0.0
var hop_cooldown: float = 0.0
var hop_from: Vector3 = Vector3.ZERO
var hop_to: Vector3 = Vector3.ZERO
## It has been seen: from now on it comes after him.
var awake: bool = false
## Carried through a door: not there until it arrives.
var in_transit: bool = false
var swell_stage: int = 0
var wear_left: float = 0.0
var lash: Lash = Lash.READY
var lash_timer: float = 0.0
var lash_cooldown: float = 0.0
## +1 right, -1 left: the way the current lash goes.
var lash_dir: float = -1.0
## This lash has hurt him already.
var lash_connected: bool = false
var absorb_count: int = 0
## Body points left this life (see RamenDef.body_points).
var current_points: int = 0
## What the object pinning it now will tear off.
var pin_points_held: int = 0
## How wide that object is (the torn part shows out from under it).
var _pin_width_m: float = 0.0
## Seconds it has left to live; -1 = not counting.
var countdown_left: float = -1.0

var _hop_time: float = 0.0
## How high the hop in the air arcs (HOP_ARC_M, or more over a hot container).
var _hop_arc: float = HOP_ARC_M
## `surfaces` with the floors cut for a body this high.
var _cut: Array[HopRouteScript.Surface] = []
var _cut_height: float = -1.0
## The surface he was last standing on (kept while he is in the air).
var _target_surface: int = -1
var _writhe: Node3D
var _writhe_t: float = 0.0
var _shape_node: CollisionShape3D
var _puff: Node3D
var _coils: Node3D
var _strands: Node3D


func rdef() -> RamenDefScript:
	return def as RamenDefScript


func _ready() -> void:
	_build_body()
	super()


func setup() -> void:
	swell_stage = 0
	wear_left = 0.0
	awake = false
	in_transit = false
	absorb_count = 0
	lash_cooldown = 0.0
	_cancel_lash()
	cancel_hop()
	hop_cooldown = 0.0
	_target_surface = -1
	current_points = rdef().body_points if rdef() != null else 0
	pin_points_held = 0
	countdown_left = rdef().countdown_s(current_points) if rdef() != null else -1.0
	_show_writhe(false)
	super()
	_apply_size()


func _scale_m() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


## How much of its full size is left (1.0 = whole).
func size_factor() -> float:
	return rdef().size_factor(current_points) if rdef() != null else 1.0


## How far the strands reach now: shorter while pinned, and shorter the less of it is left.
func lash_range() -> float:
	var full: float = rdef().pinned_lash_range_m if pin_left > 0.0 else rdef().lash_range_m
	return full * size_factor()


## The body now (width, height), swell and torn-off points included.
func body_size() -> Vector2:
	var d: RamenDefScript = rdef()
	if d == null:
		return Vector2(1.0, 1.0)
	return Vector2(d.width_cm, d.height_cm) * _scale_m() * d.scale_at(swell_stage) * size_factor()


# --- Noticing him and walking -------------------------------------------------------------------------

## Is any of it in the camera's view, with him near enough?
func on_screen() -> bool:
	if not is_inside_tree() or in_transit:
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	var player: Node3D = _player()
	if camera == null or player == null or rdef() == null:
		return false
	if absf(player.global_position.x - global_position.x) > rdef().notice_max_distance_m:
		return false
	var half: float = body_size().x * 0.5
	for x: float in [-half, 0.0, half]:
		if camera.is_position_in_frustum(global_position + Vector3(x, body_height * 0.5, 0.0)):
			return true
	return false


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


## The lane it stands on, as an x range; the whole world when the map gave none.
func current_lane() -> Vector2:
	var x: float = global_position.x if is_inside_tree() else position.x
	for lane: Vector2 in lanes:
		if x >= lane.x - LANE_SLACK_M and x <= lane.y + LANE_SLACK_M:
			return lane
	return Vector2(-INF, INF)


func same_lane_as(x: float) -> bool:
	var lane: Vector2 = current_lane()
	return x >= lane.x - LANE_SLACK_M and x <= lane.y + LANE_SLACK_M


func speed_factor() -> float:
	return rdef().speed_at(swell_stage) if rdef() != null else 1.0


func _ai(delta: float) -> void:
	var drift: float = velocity.x
	velocity.x = 0.0
	if not awake:
		awake = on_screen()
		if not awake:
			return
	var target: Node3D = _player()
	if target == null:
		return
	lash_cooldown = maxf(lash_cooldown - delta, 0.0)
	hop_cooldown = maxf(hop_cooldown - delta, 0.0)
	if hop == Hop.CROUCH:
		_step_crouch(delta)
		return
	if lash != Lash.READY:
		_step_lash(delta, target)
		return
	if not same_lane_as(target.global_position.x) or _is_dead(target):
		return
	if lash_cooldown <= 0.0 and in_lash_reach(target):
		_start_lash(target)
		return
	if is_inside_tree() and not is_on_floor():
		velocity.x = drift # falling off an edge: it carries on the way it was going
		return
	_chase(target)


## Pinned, it does not move; it still lashes at him when he comes close.
func run_ai(delta: float) -> void:
	tick_status(delta)
	if not alive:
		return
	if pin_left <= 0.0:
		_ai(delta)
		return
	velocity.x = 0.0
	var target: Node3D = _player()
	if target == null:
		return
	lash_cooldown = maxf(lash_cooldown - delta, 0.0)
	if lash != Lash.READY:
		_step_lash(delta, target)
	elif lash_cooldown <= 0.0 and same_lane_as(target.global_position.x) and not _is_dead(target) \
			and in_lash_reach(target):
		_start_lash(target)


func _is_dead(target: Node3D) -> bool:
	return target.has_method("state_name") and target.call("state_name") == "dead"


# --- The lash -----------------------------------------------------------------------------------------

## He is within range, either side, and low enough for the strands.
func in_lash_reach(target: Node3D) -> bool:
	var half: float = _half_height(target)
	var feet: float = target.global_position.y - half
	var mine: float = global_position.y
	return absf(target.global_position.x - global_position.x) <= lash_range() \
		and feet < mine + rdef().lash_height_m and target.global_position.y + half > mine - 0.2


## Is he where the strands go this time (the side it coiled toward)?
func _lash_hits(target: Node3D) -> bool:
	var dx: float = (target.global_position.x - global_position.x) * lash_dir
	return in_lash_reach(target) and dx > -body_size().x * 0.5


func _half_height(body: Node3D) -> float:
	var value: Variant = body.get("body_half_height")
	return float(value) if value != null else 0.32


func _start_lash(target: Node3D) -> void:
	lash = Lash.TELEGRAPH
	lash_timer = rdef().lash_telegraph_s
	lash_dir = signf(target.global_position.x - global_position.x)
	if lash_dir == 0.0:
		lash_dir = start_dir
	lash_connected = false
	_show_telegraph(true)
	lash_warned.emit()


func _step_lash(delta: float, target: Node3D) -> void:
	lash_timer -= delta
	if lash == Lash.TELEGRAPH:
		if _puff != null:
			var t: float = 1.0 - clampf(lash_timer / maxf(rdef().lash_telegraph_s, 0.01), 0.0, 1.0)
			_puff.scale = Vector3.ONE * (0.5 + t)
		if lash_timer > 0.0:
			return
		lash = Lash.STRIKE
		lash_timer = rdef().lash_strike_s
		_show_telegraph(false)
		_show_strands(true)
		lash_struck.emit()
	if not lash_connected and _lash_hits(target):
		lash_connected = bool(target.call("hurt", rdef().lash_damage_half_hearts, global_position.x))
	if lash_timer <= 0.0:
		_cancel_lash()
		lash_cooldown = rdef().lash_cooldown_s


func _cancel_lash() -> void:
	lash = Lash.READY
	lash_timer = 0.0
	_show_telegraph(false)
	_show_strands(false)


func _show_telegraph(on: bool) -> void:
	if _puff != null:
		_puff.visible = on
		_puff.position = Vector3(0.0, body_height + 0.35, 0.0)
	if _coils != null:
		_coils.visible = on
		_coils.scale.x = -lash_dir # coiled back, away from where they will strike


func _show_strands(on: bool) -> void:
	if _strands != null:
		_strands.visible = on
		_strands.scale.x = lash_dir * lash_range() / maxf(rdef().lash_range_m, 0.01)


# --- The chase and the hop ----------------------------------------------------------------------------

## Toward him: straight when he is on the same platform, else by the route to his.
func _chase(target: Node3D) -> void:
	var step: HopRouteScript.Step = _route_step(target)
	if step == null:
		velocity.x = creep_velocity_x(target.global_position)
	else:
		var away: float = step.takeoff_x - global_position.x
		if step.hop and absf(away) <= TAKEOFF_SLACK_M:
			if hop_cooldown <= 0.0:
				_try_hop(Vector3(step.land_x, step.land_y, _lock_z))
			return
		velocity.x = signf(away) * def.creep_speed_mps * speed_factor()
	if velocity.x != 0.0:
		if _stove_hot_ahead(signf(velocity.x)):
			velocity.x = 0.0 # it keeps off a lit grate, a flame and a boiling pot's steam (K3): it waits where it is
			return
		_hop_what_blocks(signf(velocity.x), target)



## A lit burner or a boiling pot's steam just ahead of it on a stove range (group "stove_ranges"), or the K4 fryer's oil (group
## "hot_places", task 3c-ii-d): it will not walk or hop into them.
func _stove_hot_ahead(dir: float) -> bool:
	if not is_inside_tree():
		return false
	var half: float = body_size().x * 0.5
	for group: String in ["stove_ranges", "hot_places"]:
		for range_node: Node in get_tree().get_nodes_in_group(group):
			if range_node.has_method("hot_at") and bool(range_node.call("hot_at", global_position.x + dir * (PROBE_M + half), global_position.y, half * 0.5)):
				return true
	return false


func _route_step(target: Node3D) -> HopRouteScript.Step:
	if surfaces.is_empty() or rdef() == null or not is_inside_tree():
		return null
	var size: Vector2 = body_size()
	if not is_equal_approx(size.y, _cut_height):
		_cut_height = size.y
		_cut = HopRouteScript.cut_floors(surfaces, size.y)
		_target_surface = -1
	var grounded: Variant = target.get("grounded")
	if _target_surface < 0 or grounded == null or bool(grounded):
		_target_surface = HopRouteScript.index_under(_cut, target.global_position.x,
			target.global_position.y - _half_height(target), _half_height(target))
	var mine: int = HopRouteScript.index_under(_cut, global_position.x, global_position.y, size.x * 0.5)
	return HopRouteScript.next_step(_cut, mine, global_position.x, _target_surface, size,
		rdef().chase_hop_height_m, rdef().chase_hop_gap_m)


## Something solid right ahead whose top it can reach: hop up onto it. Not when he is under it (the bottom
## chair step): from on top it could not reach him, so it stays beside it, where its strands do.
func _hop_what_blocks(dir: float, target: Node3D) -> void:
	if not is_inside_tree() or rdef() == null:
		return
	if _hop_over_container(dir, target):
		return
	var size: Vector2 = body_size()
	var feet: float = global_position.y
	var blockers: Array[AABB] = _solids_in(Vector3(global_position.x + dir * PROBE_M, feet, _lock_z), size)
	if blockers.is_empty():
		return
	var box: AABB = blockers[0]
	for other: AABB in blockers:
		if other.end.y > box.end.y:
			box = other
	if box.end.y - feet > rdef().chase_hop_height_m:
		return # too tall: it stays stopped by it
	velocity.x = 0.0
	var he: Vector3 = target.global_position
	if hop_cooldown > 0.0 or (he.y + _half_height(target) <= box.position.y + HopRouteScript.EPS 			and he.x >= box.position.x and he.x <= box.end.x):
		return
	var into: float = minf(size.x, box.size.x) * 0.5
	var land_x: float = box.position.x + into if dir > 0.0 else box.end.x - into
	_try_hop(Vector3(land_x, box.end.y, _lock_z))


## A hot container right ahead on the surface it stands on: it hops OVER it (high enough to clear the rim) and lands
## on the table beyond, never on it. True when a container is what is in its way (then nothing else is looked at). With
## him on or in the container, or no room to land beyond it, it stays beside it, where its strands reach.
func _hop_over_container(dir: float, target: Node3D) -> bool:
	var size: Vector2 = body_size()
	for node: Node in get_tree().get_nodes_in_group("hot_containers"):
		var box: Node3D = node as Node3D
		if box == null or absf(float(box.call("table_y")) - global_position.y) > 0.3:
			continue
		var left: float = float(box.call("left_x"))
		var right: float = float(box.call("right_x"))
		var front: float = global_position.x + dir * size.x * 0.5
		var ahead: float = (left - front) if dir > 0.0 else (front - right)
		if ahead > PROBE_M + 0.02 or ahead < -0.1:
			continue
		velocity.x = 0.0
		if target.global_position.x >= left and target.global_position.x <= right:
			return true # he is on or in it
		if hop_cooldown <= 0.0:
			var land_x: float = right + size.x * 0.5 + 0.1 if dir > 0.0 else left - size.x * 0.5 - 0.1
			_try_hop(Vector3(land_x, global_position.y, _lock_z), float(box.call("hop_clearance_m")))
		return true
	return false


## The solid boxes a body of this size standing at `at` would be in (a prop it passes through not counted).
func _solids_in(at: Vector3, size: Vector2) -> Array[AABB]:
	var out: Array[AABB] = []
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(size.x - 0.04, size.y - 0.08, DEPTH_M)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, size.y * 0.5 + 0.02, 0.0))
	query.collision_mask = Layers.WORLD
	query.exclude = [get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body: Node3D = hit["collider"] as Node3D
		if body == null:
			continue
		var prop: Node = body.get_parent() # a used heavy object it was inside when it turned solid: not in its way yet
		if prop != null and prop.has_method("is_passing") and bool(prop.call("is_passing", self)):
			continue
		for child: Node in body.get_children():
			var part: CollisionShape3D = child as CollisionShape3D
			if part != null and not part.disabled and part.shape is BoxShape3D:
				var extent: Vector3 = (part.shape as BoxShape3D).size
				out.append(AABB(part.global_position - extent * 0.5, extent))
	return out


## Crouches for a hop to `to` (its feet there), if that is no higher than it can go and there is room.
func _try_hop(to: Vector3, arc: float = HOP_ARC_M) -> void:
	if rdef() == null or to.y - global_position.y > rdef().chase_hop_height_m + HopRouteScript.EPS:
		return
	if not _solids_in(to, body_size()).is_empty():
		return
	hop = Hop.CROUCH
	hop_timer = rdef().chase_hop_crouch_s
	hop_to = to
	_hop_arc = arc
	velocity.x = 0.0
	_show_crouch(true)
	hop_crouched.emit()


func _step_crouch(delta: float) -> void:
	hop_timer -= delta
	if hop_timer > 0.0:
		_show_crouch(true)
		return
	_show_crouch(false)
	hop = Hop.AIR
	hop_timer = 0.0
	hop_from = global_position
	_hop_time = maxf(hop_from.distance_to(hop_to) / maxf(rdef().chase_hop_speed_mps, 0.1), HOP_MIN_S)
	velocity = Vector3.ZERO
	hopped.emit(hop_from, hop_to)


## Along the arc. It is placed, not pushed: the room for the landing was checked before the crouch.
func _step_air(delta: float) -> void:
	hop_timer += delta
	var t: float = clampf(hop_timer / _hop_time, 0.0, 1.0)
	var at: Vector3 = hop_from.lerp(hop_to, t)
	at.y += (_hop_arc + absf(hop_to.y - hop_from.y) * 0.5) * 4.0 * t * (1.0 - t)
	global_position = at
	velocity = Vector3.ZERO
	if t >= 1.0:
		hop = Hop.NONE
		hop_cooldown = rdef().chase_hop_cooldown_s
		hop_landed.emit()


## It comes out of a hot container (or drops off chopsticks): awake at once, and it hops (high, over the rim) to `to`
## whatever is in the way (the spawner picked a free spot beside the container). The same hop as a chase hop.
func emerge_to(to: Vector3, arc: float) -> void:
	awake = true
	hop = Hop.CROUCH
	hop_timer = rdef().chase_hop_crouch_s
	hop_to = to
	_hop_arc = arc
	velocity.x = 0.0
	_show_crouch(true)
	hop_crouched.emit()


func cancel_hop() -> void:
	if hop == Hop.CROUCH:
		_show_crouch(false)
	hop = Hop.NONE
	hop_timer = 0.0


func _show_crouch(on: bool) -> void:
	if _visual != null and alive and rdef() != null:
		_visual.scale = _rest_scale() * (CROUCH_SHAPE if on else Vector3.ONE)


func _physics_process(delta: float) -> void:
	if not alive or hop != Hop.AIR:
		super(delta)
		return
	tick_status(delta)
	lash_cooldown = maxf(lash_cooldown - delta, 0.0)
	if alive and hop == Hop.AIR:
		_step_air(delta)


## Dying in the air, it comes down first: the heap and its drop lie on something.
func _die(tip_over: bool, hit_dir: float) -> void:
	var in_air: bool = hop == Hop.AIR
	cancel_hop()
	if in_air and is_inside_tree():
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 0.1, 0.0), global_position + Vector3(0.0, -60.0, 0.0), Layers.WORLD, [get_rid()])
		var under: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not under.is_empty():
			global_position.y = (under["position"] as Vector3).y
	super(tip_over, hit_dir)


# --- Water: the swell, stage by stage -----------------------------------------------------------------

func _start_swell() -> void:
	if not alive or rdef() == null:
		return
	swell_stage += 1
	if swell_stage >= rdef().swell_stages:
		swell_changed.emit(swell_stage)
		hp = 0
		_die(false, 1.0)
		return
	wear_left = rdef().swell_wear_off_s
	_apply_size()
	swell_changed.emit(swell_stage)


func tick_status(delta: float) -> void:
	var was_pinned: bool = pin_left > 0.0
	var counting: bool = countdown_left >= 0.0
	super(delta)
	if not alive:
		return
	if was_pinned and pin_left <= 0.0:
		_tear()
	elif pin_left > 0.0:
		_step_writhe(delta)
	if alive and counting and countdown_left >= 0.0: # not on the tick it started
		countdown_left = maxf(countdown_left - delta, 0.0)
		if countdown_left <= 0.0:
			_perish()
	if alive:
		_step_wear(delta)


func _step_wear(delta: float) -> void:
	if swell_stage <= 0:
		return
	wear_left -= delta
	if wear_left > 0.0:
		return
	swell_stage -= 1
	wear_left = rdef().swell_wear_off_s if swell_stage > 0 else 0.0
	_apply_size()
	swell_changed.emit(swell_stage)
	swell_worn.emit(swell_stage)


# --- Pinned by a heavy object, then torn ---------------------------------------------------------------

## A pin brings the object's points along. Already pinned: a second object does nothing to it.
func _apply_reaction(reaction: String, damage: int, hit_dir: float, params: Dictionary = {}) -> void:
	if reaction != ReactionTableScript.REACTION_PIN:
		super(reaction, damage, hit_dir, params)
		return
	if pin_left > 0.0 or float(params.get("pin_s", 0.0)) <= 0.0:
		return
	pin_points_held = int(params.get("pin_points", 0))
	_pin_width_m = float(params.get("pin_width_m", 0.0))
	awake = true
	_cancel_lash()
	cancel_hop() # held where it is: it only falls
	super(reaction, damage, hit_dir, params)
	_show_writhe(true)


## The pin is over: the pinned part stays on the floor, the rest gets away (or there is no rest).
func _tear() -> void:
	var points: int = pin_points_held
	pin_points_held = 0
	_show_writhe(false)
	_cancel_lash()
	if points <= 0:
		return
	if points >= current_points:
		current_points = 0
		_perish()
		return
	_leave_torn_piece(float(points) / float(maxi(rdef().body_points, 1)))
	current_points -= points
	var life: float = rdef().countdown_s(current_points)
	if life >= 0.0: # a later tear never gives it more time than it had
		countdown_left = life if countdown_left < 0.0 else minf(countdown_left, life)
	_apply_size()
	torn.emit(current_points)


## The same death as the water's: the heap, the drop, the flag, the first-defeat skill.
func _perish() -> void:
	countdown_left = -1.0
	hp = 0
	_die(false, 1.0)


## A limp heap of noodles, as big as what was torn off. No collider: nothing can touch it. Gone when
## the section starts over.
func _leave_torn_piece(fraction: float) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var full: Vector2 = Vector2(rdef().width_cm, rdef().height_cm) * _scale_m()
	var width: float = maxf(full.x * clampf(0.4 + fraction, 0.5, 1.2), _pin_width_m * 1.5)
	var thick: float = maxf(full.y * 0.08, 0.08)
	var piece: Node3D = Node3D.new()
	piece.name = "TornPiece"
	piece.add_to_group("section_decor")
	piece.add_to_group("torn_pieces")
	get_parent().add_child(piece)
	piece.global_position = Vector3(global_position.x, global_position.y, 0.0)
	for i: int in 5:
		var strand: MeshInstance3D = PrologueSetScript.add_mesh(piece, "Limp%d" % i,
			PrologueSetScript.box_mesh(Vector3(width * (0.55 + 0.1 * float(i % 3)), thick, thick)),
			NOODLE_COLOR.darkened(0.25 if i % 2 == 0 else 0.4),
			Vector3(width * 0.14 * float(i - 2), thick * (0.5 + 0.4 * float(i % 2)), 0.18 * float((i % 3) - 1)))
		strand.rotation.y = 0.3 * float((i % 3) - 1)


func _show_writhe(on: bool) -> void:
	_writhe_t = 0.0
	if _writhe != null:
		_writhe.visible = on
		_writhe.scale = Vector3.ONE * size_factor()


## The free strands thrash while it is held.
func _step_writhe(delta: float) -> void:
	_writhe_t += delta
	if _writhe == null:
		return
	for i: int in _writhe.get_child_count():
		var arm: Node3D = _writhe.get_child(i) as Node3D
		var side: float = -1.0 if i % 2 == 0 else 1.0
		arm.rotation.z = side * (0.35 + 0.45 * sin(_writhe_t * (9.0 + float(i)) + float(i) * 1.7))


# --- Through a door -----------------------------------------------------------------------------------

## It goes out of the world until arrive() or cancel_transit().
func begin_transit() -> void:
	in_transit = true
	_cancel_lash()
	cancel_hop()
	velocity = Vector3.ZERO
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func arrive(at: Vector3) -> void:
	global_position = at
	_lock_z = position.z
	reset_physics_interpolation()
	awake = true
	_target_surface = -1
	cancel_transit()


func cancel_transit() -> void:
	in_transit = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


# --- Death: it slumps into a soggy heap ---------------------------------------------------------------

func _play_death(_tip_over: bool, _hit_dir: float) -> bool:
	_cancel_lash()
	set_physics_process(false)
	if _visual == null or _overlay == null:
		return true
	_stop_tweens()
	_overlay.albedo_color = SOGGY_TINT
	_show_writhe(false)
	var swollen: float = rdef().scale_at(rdef().swell_stages) * size_factor()
	_visual.scale = Vector3.ONE * swollen
	_tween = create_tween()
	_tween.tween_property(_visual, "scale", Vector3(swollen * 1.25, swollen * 0.25, swollen), rdef().collapse_s) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return true # the heap stays until the section is built again


func _stop_tweens() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _tween != null and _tween.is_valid():
		_tween.kill()


# --- The look -----------------------------------------------------------------------------------------

func _rest_tint() -> Color:
	if swell_stage > 0:
		return Color(SWELL_TINT, SWELL_TINT.a * (0.6 + 0.4 * float(swell_stage)))
	return super()


func _apply_size() -> void:
	var size: Vector2 = body_size()
	body_height = size.y
	if _shape_node != null:
		(_shape_node.shape as BoxShape3D).size = Vector3(size.x, size.y, DEPTH_M)
		_shape_node.position = Vector3(0.0, size.y * 0.5, 0.0)
	_refresh_visual()


func _refresh_visual() -> void:
	super()
	if _visual != null and alive and rdef() != null:
		_visual.scale = _rest_scale()


func _rest_scale() -> Vector3:
	var out: Vector3 = Vector3.ONE * rdef().scale_at(swell_stage) * size_factor()
	if pin_left > 0.0:
		out.y *= PIN_SQUASH
	return out


## A hit soaked up: the flash, plus a ring bursting out, a wobble and a tag, so it cannot be missed.
func _play_slurp() -> void:
	absorb_count += 1
	absorbed.emit()
	super()
	if not is_inside_tree() or _visual == null:
		return
	var size: Vector2 = body_size()
	var burst: Node3D = Node3D.new()
	burst.name = "AbsorbBurst"
	add_child(burst)
	burst.position = Vector3(0.0, size.y * 0.5, DEPTH_M * 0.6)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = size.x * 0.5
	torus.outer_radius = size.x * 0.62
	ring.mesh = torus
	ring.rotation.x = PI * 0.5
	ring.material_override = PrologueSetScript.material(ABSORB_COLOR)
	burst.add_child(ring)
	var tag: Label3D = Label3D.new()
	tag.text = "absorbed"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 72
	tag.pixel_size = 0.007
	tag.outline_size = 14
	tag.modulate = ABSORB_COLOR
	tag.position = Vector3(0.0, size.y * 0.5 + 0.5, 0.0)
	burst.add_child(tag)
	var grow: Tween = burst.create_tween().set_parallel(true)
	grow.tween_property(ring, "scale", Vector3.ONE * 1.8, ABSORB_S)
	grow.tween_property(tag, "position:y", tag.position.y + 0.5, ABSORB_S)
	grow.chain().tween_callback(burst.queue_free)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var base: Vector3 = _rest_scale()
	_visual.scale = Vector3(1.25, 0.75, 1.0) * base
	_tween = create_tween()
	_tween.tween_property(_visual, "scale", base, ABSORB_S) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The collision box, the clump of noodles ("Visual") and the lash's pictures.
func _build_body() -> void:
	if _shape_node != null or rdef() == null:
		return
	_shape_node = CollisionShape3D.new()
	_shape_node.name = "CollisionShape3D"
	_shape_node.shape = BoxShape3D.new()
	add_child(_shape_node)
	var size: Vector2 = Vector2(rdef().width_cm, rdef().height_cm) * _scale_m()
	var visual: Node3D = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	# Loops of noodle piled on each other: x, y (fractions of the body), z.
	var loops: Array[Vector3] = [
		Vector3(-0.22, 0.14, 0.0), Vector3(0.2, 0.15, 0.05), Vector3(0.0, 0.2, -0.05), Vector3(-0.12, 0.38, 0.08),
		Vector3(0.15, 0.42, -0.02), Vector3(0.0, 0.58, 0.04), Vector3(-0.08, 0.74, 0.0), Vector3(0.1, 0.8, -0.04),
	]
	for i: int in loops.size():
		var torus: TorusMesh = TorusMesh.new()
		torus.outer_radius = size.x * (0.3 - 0.012 * float(i))
		torus.inner_radius = torus.outer_radius - size.x * 0.07
		var loop: MeshInstance3D = PrologueSetScript.add_mesh(visual, "Loop%d" % i, torus,
			NOODLE_COLOR if i % 2 == 0 else NOODLE_DARK, Vector3(loops[i].x * size.x, loops[i].y * size.y, loops[i].z * size.x))
		loop.rotation = Vector3(PI * 0.5 - 0.5 + 0.35 * float(i % 3), 0.0, 0.45 * float((i % 5) - 2))
	# Strands that thrash while it is pinned: two a side, each hinged at the clump.
	_writhe = Node3D.new()
	_writhe.name = "Writhe"
	add_child(_writhe)
	for i: int in 4:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var arm: Node3D = Node3D.new()
		arm.name = "Arm%d" % i
		_writhe.add_child(arm)
		arm.position = Vector3(side * size.x * 0.3, size.y * (0.15 + 0.12 * float(i)), 0.25)
		PrologueSetScript.add_mesh(arm, "Strand", PrologueSetScript.box_mesh(Vector3(size.x * 0.7, 0.1, 0.1)),
			NOODLE_COLOR, Vector3(side * size.x * 0.35, 0.0, 0.0))
	_writhe.visible = false
	_puff = Node3D.new()
	_puff.name = "Puff"
	add_child(_puff)
	for i: int in 3:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.28 - 0.05 * float(i)
		ball.height = ball.radius * 2.0
		PrologueSetScript.add_mesh(_puff, "Steam%d" % i, ball, STEAM_COLOR, Vector3(0.35 * float(i - 1), 0.12 * float(i % 2), 0.0))
	_puff.visible = false
	# Strands pulled back over the far side (drawn for +x; mirrored for -x).
	_coils = Node3D.new()
	_coils.name = "Coils"
	add_child(_coils)
	var thick: float = 0.12
	for i: int in 3:
		var coil: MeshInstance3D = PrologueSetScript.add_mesh(_coils, "Coil%d" % i,
			PrologueSetScript.box_mesh(Vector3(size.x * 0.8, thick, thick)), NOODLE_COLOR,
			Vector3(size.x * 0.65, size.y * (0.45 + 0.28 * float(i)), 0.2))
		coil.rotation.z = 0.5 + 0.2 * float(i)
	_coils.visible = false
	_strands = Node3D.new()
	_strands.name = "Strands"
	add_child(_strands)
	var reach: float = rdef().lash_range_m
	for i: int in 3:
		PrologueSetScript.add_mesh(_strands, "Strand%d" % i, PrologueSetScript.box_mesh(Vector3(reach, thick, thick)),
			NOODLE_COLOR, Vector3(reach * 0.5, rdef().lash_height_m * (0.25 + 0.25 * float(i)), 0.1 * float(i)))
	_strands.visible = false
