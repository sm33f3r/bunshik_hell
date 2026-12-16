extends "res://enemies/enemy_base.gd"
## The manager's loft rat (task 3c-iii-a2-2; data: enemies/loft_rat_def.gd, data/enemies/loft_rat.tres): a rat the size of a house cat's
## cousin at his scale: a ~22 cm body (3.8 m), a ~20 cm tail, a very long jaw (40% of the body), a huge mouth and huge teeth. It lives in
## the nest under the manager's desk and never leaves the loft.
##   PATROL     between two places of the loft (the wall of the desk's pocket, and the top of the loft boxes), climbing the loft's props
##              through the 라면's hop route (enemies/hop_route.gd), resting a moment at each end.
##   CHASE      he is within its sight (range, height and line of sight): it comes for him, faster than his walk, slower than his roll.
##   TELEGRAPH  the jaw opens wide (0.5 s); LUNGE a short dash with the mouth open: a BITE (1 heart) or, every 2nd lunge (the first of a
##              life by the seed), a GRAB: he is in its jaws and
##   DRAG       it carries him back to the nest; he may wiggle free (the 집게's wiggle) within a window, else
##   CHEW       in the nest it chews him, half a heart a second, until he wiggles out (a harder wiggle). Then it rests and patrols again.
##   TOUCH      touching it (from the side or below, not rolling) is a grab at once (the lunge's grab, without the telegraph); it never grabs while
##              it rests, hops, holds him or is blind.
##   BLIND      sauce in its face (a flick that meets its head: reaction table row "rat", reaction "blind") blinds it for blind_s; another hit
##              starts the time again, it never stacks. Blind it stops chasing, sniffs about the spot where it was hit, shakes its head and snaps at
##              random: a snap bites (1 heart) whoever is in its jaws, never grabs. He can walk through it unharmed (touch does nothing).
## A stomp, a roll, a slam and a landing bounce off it (no stun, no damage). It cannot be killed yet (a2-4). Every bite and every chew tick
## squirts sauce out of him like blood (hazards/sauce_squirt.gd, visual only). The 찜기 and its steam are none of its business: its route never
## includes them.
## A new life builds the section anew, so a fresh rat stands in the nest again (seeded by the run's seed and the life).

signal telegraphed(is_grab: bool)
signal lunged(is_grab: bool)
signal bit
signal grabbed_him
## He wiggled out: "drag" or "nest".
signal freed_him(where: String)
signal reached_nest
## Sauce blinded it (also when a new hit only renewed the blindness), and it snapped (a blind snap, bite or not).
signal blinded
signal snapped(bit_him: bool)
## Sauce squirted out of him (a bite or a chew tick).
signal squirted

const DefScript := preload("res://enemies/loft_rat_def.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const SauceSquirtScript := preload("res://hazards/sauce_squirt.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

enum Mode { PATROL, CHASE, TELEGRAPH, LUNGE, RECOVER, BLIND, REST, DRAG, CHEW }
enum Snap { NONE, OPENING, HOLD }
enum Hop { NONE, CROUCH, AIR }

## It hops when it is this near the takeoff spot (metres).
const TAKEOFF_SLACK_M: float = 0.25
## It has reached a waypoint within this (metres).
const ARRIVE_M: float = 0.2
const EPS: float = 0.05
const CHEW_FLEX_DEG: float = 26.0
const CHEW_PERIOD_S: float = 0.5

## Game metres per real centimetre; -1 = read the world scale data (the section builder sets it).
@export var m_per_cm: float = -1.0
## Set by the section builder: the layout's platforms as hop-route surfaces (cut down to the loft's by bind_section).
var surfaces: Array[HopRouteScript.Surface] = []
var start_dir: float = 1.0
## Switched off (set_enabled): it holds still.
var enabled: bool = true
var mode: Mode = Mode.PATROL
## +1 = facing right, -1 = left.
var facing: float = 1.0
## Who it hunts (null = the "player" group); tests set it.
var target: Node3D = null

## The loft, as the layout places it: its x range and top, the nest's x, the patrol's ends (x and the feet level of each) and the farthest left and right it goes.
var loft_left: float = -INF
var loft_right: float = INF
var loft_top: float = 0.0
var nest_x: float = 0.0
var patrol_left_x: float = 0.0
var patrol_right_x: float = 0.0
var patrol_left_feet: float = 0.0
var patrol_right_feet: float = 0.0
var leash_left: float = -INF
var leash_right: float = INF
## Where it starts a life (the nest).
var home: Vector3 = Vector3.ZERO

var life: int = 1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## 0..grab_every-1: which lunge of the cycle is the grab (the seed's).
var grab_offset: int = 0

## What it is holding (him) and the wiggle in force.
var held: Node3D = null
var wiggle: WiggleScript = null
## Counters (tests, the debug HUD).
var lunges: int = 0
var bites: int = 0
var grabs: int = 0
var chews: int = 0
var blinds: int = 0
var snaps: int = 0
var squirts: int = 0
var escapes_drag: int = 0
var escapes_nest: int = 0
var drag_time: float = 0.0
## The mouth's opening now (degrees between the jaws).
var mouth_deg: float = 0.0
## Seconds of blindness left (0 = it sees), and the spot it was hit on (it sniffs about it).
var blind_left: float = 0.0
var blind_origin_x: float = 0.0
## The last squirt it made (null when none, or out of the tree), and the room it puts them in (null = its own parent).
var last_squirt: Node3D = null
var squirt_parent: Node = null

var _t: float = 0.0
var _rest_t: float = 0.0
var _cooldown: float = 0.0
var _lost_t: float = 0.0
var _patrol_dir: float = 1.0
var _pause_t: float = 0.0
var _lunge_grab: bool = false
var _connected: bool = false
var _wander_t: float = 0.0
var _wander_x: float = 0.0
var _snap_t: float = 0.0
var _snap: Snap = Snap.NONE
var _snap_clock: float = 0.0
var _shake_t: float = 0.0
var _chew_t: float = 0.0
var _chew_clock: float = 0.0
var _target_surface: int = -1
var _cut: Array[HopRouteScript.Surface] = []
var _cut_height: float = -1.0
var _hop: Hop = Hop.NONE
var _hop_t: float = 0.0
var _hop_from: Vector3 = Vector3.ZERO
var _hop_to: Vector3 = Vector3.ZERO
var _hop_time: float = 0.0
var _hop_cd: float = 0.0
var _shape_node: CollisionShape3D
var _flip: Node3D
var _upper: Node3D
var _lower: Node3D
var _head: Node3D
var _eyes_sauce: Node3D


func rdef() -> DefScript:
	return def as DefScript


func _ready() -> void:
	_build_body()
	add_to_group("loft_rats")
	super()


func _exit_tree() -> void:
	release_held()


## Idempotent (tests call it without a scene).
func setup() -> void:
	super()
	mode = Mode.PATROL
	_hop = Hop.NONE
	_t = 0.0
	_rest_t = 0.0
	_cooldown = 0.0
	_lost_t = 0.0
	_pause_t = 0.0
	_wander_t = 0.0
	_snap_t = 0.0
	_snap = Snap.NONE
	_shake_t = 0.0
	_chew_t = 0.0
	_chew_clock = 0.0
	_target_surface = -1
	held = null
	wiggle = null
	lunges = 0
	bites = 0
	grabs = 0
	chews = 0
	blinds = 0
	snaps = 0
	squirts = 0
	blind_left = 0.0
	last_squirt = null
	escapes_drag = 0
	escapes_nest = 0
	drag_time = 0.0
	if rdef() != null:
		body_height = rdef().body_height_cm * _scale_m()
		mouth_deg = rdef().mouth_rest_deg
	_pose_mouth()


func _scale_m() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


## Body length and height in metres.
func body_size() -> Vector2:
	if rdef() == null:
		return Vector2(1.0, 1.0)
	return Vector2(rdef().body_length_cm, rdef().body_height_cm) * _scale_m()


func half_length() -> float:
	return body_size().x * 0.5


func jaw_length() -> float:
	return rdef().jaw_length_cm() * _scale_m() if rdef() != null else 0.0


func _pos() -> Vector3:
	return global_position if is_inside_tree() else position


func _set_pos(at: Vector3) -> void:
	if is_inside_tree():
		global_position = at
	else:
		position = at


func _ppos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _player() -> Node3D:
	if target != null and is_instance_valid(target):
		return target
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _half_height(body: Node3D) -> float:
	var value: Variant = body.get("body_half_height")
	return float(value) if value != null else 0.32


func _is_dead(body: Node3D) -> bool:
	return body.has_method("state_name") and body.call("state_name") == "dead"


## Nothing about it hurts by touching it (the bite and the chew do); the 떡's attacks on it still go through the table.
func is_harmless() -> bool:
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- Where it lives ----------------------------------------------------------------------------------------

## Called by the section builder once the whole section is out: the loft's ends and top, the nest, the hop surfaces of the loft's props.
func bind_section(builder: Node, _section_id: String, p_life: int) -> void:
	if rdef() == null:
		return
	var loft: Object = builder.call("platform", rdef().loft_platform_id)
	if loft == null:
		push_warning("loft rat: no platform '%s'" % rdef().loft_platform_id)
		return
	var nest_at: float = float(loft.get("left")) + 1.0
	if is_inside_tree():
		var nest: Node3D = get_tree().get_first_node_in_group("rat_nests") as Node3D
		if nest != null:
			nest_at = nest.global_position.x
	configure(float(loft.get("left")), float(loft.get("right")), float(loft.get("top")), nest_at,
		_loft_surfaces(builder, float(loft.get("left")), float(loft.get("right")), float(loft.get("top"))),
		int(builder.call("run_seed")), p_life)


## The surfaces of the builder that are the loft's own: over its floor, within its ends, and not the 찜기 (which the rat never touches).
func _loft_surfaces(builder: Node, left: float, right: float, top: float) -> Array[HopRouteScript.Surface]:
	var steamer: Array[Vector3] = []
	var nodes: Variant = builder.get("jjigi_nodes")
	if nodes is Dictionary:
		for node: Variant in (nodes as Dictionary).values():
			if is_instance_valid(node) and (node as Node).has_method("route_surfaces"):
				for s: HopRouteScript.Surface in (node as Node).call("route_surfaces"):
					steamer.append(Vector3(s.left, s.right, s.top))
	var out: Array[HopRouteScript.Surface] = []
	for s: HopRouteScript.Surface in builder.call("route_surfaces"):
		if s.is_floor or s.top < top - EPS or s.right < left or s.left > right:
			continue
		if steamer.has(Vector3(s.left, s.right, s.top)):
			continue
		out.append(s)
	return out


## Everything the rat needs to know of its place (x and y in metres): used by bind_section and by tests.
func configure(p_loft_left: float, p_loft_right: float, p_loft_top: float, p_nest_x: float, p_surfaces: Array[HopRouteScript.Surface],
		run_seed: int, p_life: int) -> void:
	loft_left = p_loft_left
	loft_right = p_loft_right
	loft_top = p_loft_top
	nest_x = p_nest_x
	surfaces = p_surfaces
	life = p_life
	_cut_height = -1.0
	var d: DefScript = rdef()
	var m: float = _scale_m()
	var half: float = half_length()
	patrol_left_x = loft_left + d.patrol_from_cm * m
	patrol_right_x = loft_left + d.patrol_to_cm * m
	patrol_left_feet = loft_top + EPS
	patrol_right_feet = loft_top + d.patrol_to_rise_cm * m + EPS
	leash_left = loft_left + d.leash_left_cm * m - 0.5
	leash_right = loft_right - d.right_end_margin_m - half
	rng.seed = seed_for(run_seed, p_life)
	grab_offset = rng.randi_range(0, maxi(d.grab_every, 1) - 1)
	_patrol_dir = 1.0 if rng.randi_range(0, 1) == 0 else -1.0
	home = Vector3(nest_x, loft_top, 0.0)
	start_dir = _patrol_dir
	facing = _patrol_dir
	_pose_mouth()


## The seed of a life: the run's seed and the life count (the same pair always gives the same rat).
static func seed_for(run_seed: int, p_life: int) -> int:
	return ("loft_rat:%d:%d" % [run_seed, p_life]).hash()


## Is the lunge with this number (0 = the first of the life) a grab? Every grab_every-th one, the first picked by the seed.
func is_grab_lunge(index: int) -> bool:
	var every: int = maxi(rdef().grab_every, 1)
	return (index + grab_offset) % every == every - 1


func reset() -> void:
	release_held()
	super()


func _on_reset() -> void:
	_set_pos(home)
	mode = Mode.PATROL
	_hop = Hop.NONE
	blind_left = 0.0
	_snap = Snap.NONE
	_pose_mouth()


# --- The mind ------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not enabled:
		velocity.x = 0.0
		return
	if _hop == Hop.AIR:
		run_ai(delta) # in the air it is placed along the arc (no gravity, no sliding)
		return
	super(delta)
	_carry_held()


func _ai(delta: float) -> void:
	velocity.x = 0.0
	_cooldown = maxf(_cooldown - delta, 0.0)
	_hop_cd = maxf(_hop_cd - delta, 0.0)
	if not enabled or rdef() == null:
		return
	if _hop == Hop.AIR:
		_step_air(delta)
		_carry_held()
		return
	if _hop == Hop.CROUCH:
		_step_crouch(delta)
		return
	var him: Node3D = _player()
	match mode:
		Mode.BLIND:
			_step_blind(delta, him)
		Mode.REST:
			_rest_t -= delta
			if _rest_t <= 0.0:
				mode = Mode.PATROL
		Mode.PATROL:
			_step_patrol(delta, him)
		Mode.CHASE:
			_step_chase(delta, him)
		Mode.TELEGRAPH:
			_step_telegraph(delta, him)
		Mode.LUNGE:
			_step_lunge(delta, him)
		Mode.RECOVER:
			_t -= delta
			_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
			if _t <= 0.0:
				mode = Mode.CHASE if him != null and sees(him) else Mode.PATROL
		Mode.DRAG:
			_step_drag(delta)
		Mode.CHEW:
			_step_chew(delta)
	_pose_mouth()


## The ground it walks: the loft's props, the floors cut where it cannot pass.
func _route() -> Array[HopRouteScript.Surface]:
	var size: Vector2 = body_size()
	if not is_equal_approx(size.y, _cut_height):
		_cut_height = size.y
		_cut = HopRouteScript.cut_floors(surfaces, size.y)
		_target_surface = -1
	return _cut


func _step_patrol(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if him != null and sees(him):
		mode = Mode.CHASE
		_lost_t = 0.0
		return
	if _pause_t > 0.0:
		_pause_t -= delta
		return
	var goal_x: float = patrol_right_x if _patrol_dir > 0.0 else patrol_left_x
	var feet: float = patrol_right_feet if _patrol_dir > 0.0 else patrol_left_feet
	if absf(goal_x - _pos().x) <= ARRIVE_M and absf(feet - EPS - _pos().y) <= 0.3:
		_patrol_dir = -_patrol_dir
		_pause_t = rdef().patrol_pause_s
		return
	var goal_surface: int = HopRouteScript.index_under(_route(), goal_x, feet, half_length())
	_go(goal_x, goal_surface, rdef().patrol_speed_mps, false)
	if is_inside_tree() and is_on_wall() and _hop == Hop.NONE and velocity.x != 0.0:
		_patrol_dir = -_patrol_dir # a wall it cannot hop: turn round
		_pause_t = rdef().patrol_pause_s * 0.5


func _step_chase(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if him == null or _is_dead(him) or held_by_other(him):
		mode = Mode.PATROL
		return
	if sees(him):
		_lost_t = 0.0
	else:
		_lost_t += delta
		if _lost_t >= rdef().lose_sight_s:
			mode = Mode.PATROL
			return
	if _cooldown <= 0.0 and sees(him) and in_bite_range(him):
		_start_telegraph(him)
		return
	var tp: Vector3 = _ppos(him)
	var grounded: Variant = him.get("grounded")
	if _target_surface < 0 or grounded == null or bool(grounded):
		_target_surface = HopRouteScript.index_under(_route(), tp.x, tp.y - _half_height(him), _half_height(him))
	_go(tp.x, _target_surface, rdef().chase_speed_mps, true)


## Somebody else (the tongs) has him: the rat leaves him be.
func held_by_other(him: Node3D) -> bool:
	var by: Variant = him.get("held_by")
	return by != null and by != self


## Walks (or hops) toward x, whose surface is `goal_surface` (-1 = no idea): by the route when it is on another surface, else straight.
## `face_goal`: turn toward the goal even when standing still.
func _go(goal_x: float, goal_surface: int, speed: float, face_goal: bool) -> void:
	var at: Vector3 = _pos()
	var size: Vector2 = body_size()
	var route: Array[HopRouteScript.Surface] = _route()
	var mine: int = HopRouteScript.index_under(route, at.x, at.y, size.x * 0.5)
	var step: HopRouteScript.Step = null
	if goal_surface >= 0 and mine >= 0 and goal_surface != mine:
		step = HopRouteScript.next_step(route, mine, at.x, goal_surface, size, rdef().hop_height_m, rdef().hop_gap_m)
	if step == null:
		var aim: float = clampf(goal_x, leash_left, leash_right)
		var dx: float = aim - at.x
		if absf(dx) > ARRIVE_M:
			velocity.x = signf(dx) * speed
		if face_goal and absf(goal_x - at.x) > 0.3:
			facing = signf(goal_x - at.x)
		elif velocity.x != 0.0:
			facing = signf(velocity.x)
	else:
		var away: float = step.takeoff_x - at.x
		if step.hop and absf(away) <= TAKEOFF_SLACK_M:
			_try_hop(Vector3(step.land_x, step.land_y, at.z))
			return
		velocity.x = signf(away) * speed
		facing = signf(away) if away != 0.0 else facing
	# never beyond the loft (it would fall into the arena): hold at the leash
	var next_x: float = at.x + velocity.x * 0.02
	if (velocity.x > 0.0 and next_x > leash_right) or (velocity.x < 0.0 and next_x < leash_left and mine >= 0 and route[mine].top <= loft_top + EPS):
		velocity.x = 0.0
	_apply_facing()


# --- Seeing him ------------------------------------------------------------------------------------------------

## The point its eyes look from.
func eye_point() -> Vector2:
	var at: Vector3 = _pos()
	return Vector2(at.x + facing * (half_length() - jaw_length()), at.y + rdef().mouth_height_cm * _scale_m())


## Is he within its sight: along the lane, in the height window, nothing solid between its eyes and him?
func sees(him: Node3D) -> bool:
	if him == null or rdef() == null or _is_dead(him) or mode == Mode.BLIND:
		return false # sauce in its eyes: it sees nothing
	var at: Vector3 = _pos()
	var tp: Vector3 = _ppos(him)
	if absf(tp.x - at.x) > rdef().sight_range_m:
		return false
	var feet: float = tp.y - _half_height(him)
	if feet < at.y - rdef().sight_down_m or feet > at.y + rdef().sight_up_m:
		return false
	return line_clear(eye_point(), Vector2(tp.x, tp.y))


## No surface of the loft (a binder, the desk's slab, a box) between the two points.
func line_clear(a: Vector2, b: Vector2) -> bool:
	for s: HopRouteScript.Surface in surfaces:
		if segment_hits_box(a, b, s.left + 0.02, s.right - 0.02, s.top - s.thickness + 0.02, s.top - 0.02):
			return false
	return true


## Does the segment a-b cross the box (x from left to right, y from bottom to top)?
static func segment_hits_box(a: Vector2, b: Vector2, left: float, right: float, bottom: float, top: float) -> bool:
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = b - a
	var lows: Array[float] = [left, bottom]
	var highs: Array[float] = [right, top]
	for axis: int in 2:
		var origin: float = a.x if axis == 0 else a.y
		var delta: float = d.x if axis == 0 else d.y
		if absf(delta) < 0.00001:
			if origin < lows[axis] or origin > highs[axis]:
				return false
			continue
		var near: float = (lows[axis] - origin) / delta
		var far: float = (highs[axis] - origin) / delta
		t0 = maxf(t0, minf(near, far))
		t1 = minf(t1, maxf(near, far))
		if t0 > t1:
			return false
	return true


## The nose's x.
func nose_x() -> float:
	return _pos().x + facing * half_length()


## He is close enough in front of its nose to bite, and not out of reach above or below.
func in_bite_range(him: Node3D) -> bool:
	var at: Vector3 = _pos()
	var tp: Vector3 = _ppos(him)
	var feet: float = tp.y - _half_height(him)
	if feet > at.y + rdef().bite_height_cm * _scale_m() or tp.y + _half_height(him) < at.y:
		return false
	return absf(tp.x - at.x) - half_length() <= rdef().bite_range_m


# --- The bite --------------------------------------------------------------------------------------------------

func _start_telegraph(him: Node3D) -> void:
	var tp: Vector3 = _ppos(him)
	if absf(tp.x - _pos().x) > 0.3:
		facing = signf(tp.x - _pos().x)
	_apply_facing()
	_lunge_grab = is_grab_lunge(lunges)
	mode = Mode.TELEGRAPH
	_t = rdef().bite_telegraph_s
	telegraphed.emit(_lunge_grab)


func _step_telegraph(delta: float, _him: Node3D) -> void:
	_t -= delta
	var k: float = 1.0 - clampf(_t / maxf(rdef().bite_telegraph_s, 0.01), 0.0, 1.0)
	mouth_deg = lerpf(rdef().mouth_rest_deg, rdef().mouth_open_deg, k)
	if _t > 0.0:
		return
	mode = Mode.LUNGE
	_t = rdef().lunge_dash_s
	_connected = false
	lunges += 1
	lunged.emit(_lunge_grab)


func _step_lunge(delta: float, him: Node3D) -> void:
	_t -= delta
	mouth_deg = rdef().mouth_open_deg
	velocity.x = facing * rdef().lunge_dash_mps
	var next_x: float = _pos().x + velocity.x * delta
	if next_x > leash_right or next_x < leash_left:
		velocity.x = 0.0 # a lunge never carries it off the loft
	if not _connected and him != null and in_jaws(him):
		_connected = _strike(him)
		if _connected and _lunge_grab and held != null:
			return
	if _t <= 0.0:
		mode = Mode.RECOVER
		_t = rdef().bite_recover_s
		_cooldown = rdef().bite_cooldown_s
		velocity.x = 0.0


## Is he between its jaws now: from the hinge to a little past the nose along its way, from its feet to the bite height?
func in_jaws(him: Node3D) -> bool:
	var at: Vector3 = _pos()
	var tp: Vector3 = _ppos(him)
	var half: float = _half_height(him)
	var from_x: float = at.x + facing * (half_length() - jaw_length())
	var to_x: float = nose_x() + facing * rdef().lunge_slack_m
	var low: float = minf(from_x, to_x) - 0.3
	var high: float = maxf(from_x, to_x) + 0.3
	if tp.x < low or tp.x > high:
		return false
	var feet: float = tp.y - half
	if feet >= at.y + body_height - 0.15:
		return false # he is on its back (a stomp or a landing): the jaws pass under him
	return feet < at.y + rdef().bite_height_cm * _scale_m() and tp.y + half > at.y


## The jaws close on him: a bite (1 heart) or, in a grab lunge, he is caught. True when it connected.
func _strike(him: Node3D) -> bool:
	if _lunge_grab:
		return _seize(him)
	return _bite(him)


## A bite: 1 heart (the def's half-hearts) and sauce squirts out of him. True when it landed (not when he was invulnerable).
func _bite(him: Node3D) -> bool:
	var landed: bool = him.has_method("hurt") and bool(him.call("hurt", rdef().bite_damage_half_hearts, _pos().x))
	if landed:
		bites += 1
		_squirt(him)
		bit.emit()
	return landed


## He is in its jaws: it has him and turns for the nest. False when he cannot be held (invulnerable, dead, held by someone else).
func _seize(him: Node3D) -> bool:
	var busy: bool = him.has_method("is_invulnerable") and bool(him.call("is_invulnerable"))
	if busy or not him.has_method("grab") or not bool(him.call("grab", self)):
		return false
	held = him
	wiggle = WiggleScript.new(rdef().drag_wiggle_required)
	grabs += 1
	drag_time = 0.0
	mode = Mode.DRAG
	velocity.x = 0.0
	mouth_deg = maxf(mouth_deg, rdef().mouth_open_deg) # the same jaws open as for a bite
	var toward: float = signf(nest_x - _pos().x)
	if toward != 0.0:
		facing = toward
	_apply_facing()
	_carry_held()
	grabbed_him.emit()
	return true


## Touching it is a grab: from the side or from below, not rolling (the player calls this). Not while it rests, hops, holds him, is blind or lunges.
func on_touched(him: Node3D) -> void:
	if rdef() == null or not rdef().touch_grabs or not alive or not enabled or held != null or _hop != Hop.NONE:
		return
	if mode == Mode.PATROL or mode == Mode.CHASE or mode == Mode.TELEGRAPH or mode == Mode.RECOVER:
		_seize(him)


## Sauce squirts out of him like blood: particles and floor splats (visual only), seeded by the rat's seed and the squirt's number.
func _squirt(him: Node3D) -> void:
	squirts += 1
	last_squirt = null
	var at: Vector3 = _ppos(him)
	var away: float = signf(at.x - _pos().x)
	if away == 0.0:
		away = facing
	var room: Node = squirt_parent if squirt_parent != null else get_parent()
	if room != null and rdef() != null and rdef().squirt != null:
		last_squirt = SauceSquirtScript.burst(room, at, _pos().y, away, rdef().squirt, hash([rng.seed, squirts]), _scale_m()) as Node3D
	squirted.emit()


# --- The drag and the nest ---------------------------------------------------------------------------------------

## Where its mouth holds him: the middle of the jaw.
func mouth_x() -> float:
	return _pos().x + facing * (half_length() - jaw_length() * 0.5)


func _carry_held() -> void:
	if held == null or not is_instance_valid(held):
		return
	var at: Vector3 = _pos()
	var half: float = _half_height(held)
	var spot: Vector3 = Vector3(mouth_x(), at.y + rdef().mouth_height_cm * _scale_m() + half * 0.5, at.z)
	if held.is_inside_tree():
		held.global_position = spot
	else:
		held.position = spot
	if held.get("velocity") != null:
		held.set("velocity", Vector3.ZERO)


func _step_drag(delta: float) -> void:
	if not _hold_ok():
		return
	drag_time += delta
	_poll_wiggle()
	if mode != Mode.DRAG:
		return
	_mouth_toward(rdef().mouth_rest_deg + 4.0, delta, 120.0)
	if absf(mouth_x() - nest_x) <= rdef().nest_arrive_m:
		_enter_nest()
		return
	var goal_surface: int = HopRouteScript.index_under(_route(), nest_x, loft_top + EPS, half_length())
	var at: Vector3 = _pos()
	var toward: float = signf(nest_x - at.x)
	# straight at the nest's mouth spot: the rat's body is behind its jaw
	var aim: float = nest_x - facing * (half_length() - jaw_length() * 0.5)
	_go(aim, goal_surface, rdef().drag_speed_mps, true)
	if toward != 0.0 and velocity.x == 0.0 and absf(aim - at.x) > ARRIVE_M and _hop == Hop.NONE and is_inside_tree() and is_on_wall():
		_enter_nest() # something solid in the way: it holds him where it stands
	_carry_held()


func _enter_nest() -> void:
	mode = Mode.CHEW
	velocity.x = 0.0
	_chew_t = 0.0
	_chew_clock = 0.0
	wiggle = WiggleScript.new(rdef().nest_wiggle_required)
	reached_nest.emit()


func _step_chew(delta: float) -> void:
	if not _hold_ok():
		return
	_chew_clock += delta
	mouth_deg = rdef().mouth_rest_deg + (CHEW_FLEX_DEG - rdef().mouth_rest_deg) * 0.5 * (1.0 + sin(TAU * _chew_clock / CHEW_PERIOD_S))
	_poll_wiggle()
	if mode != Mode.CHEW:
		return
	_chew_t += delta
	if _chew_t >= rdef().chew_interval_s - 0.0001:
		_chew_t -= rdef().chew_interval_s
		_chew()
	_carry_held()


## Half a heart (the data) of him is chewed.
func _chew() -> void:
	chews += 1
	var state: Variant = held.get("game_state")
	if state != null and state.has_method("take_hit"):
		state.call("take_hit", rdef().chew_damage_half_hearts)
	_squirt(held)
	_hold_ok()


## False (and he is let go of) when he is gone: dead, or freed from outside. A dead him is not touched (his respawn frees him).
func _hold_ok() -> bool:
	if held == null or not is_instance_valid(held):
		_let_go(rdef().freed_pause_s)
		return false
	if _is_dead(held):
		held = null
		wiggle = null
		_let_go(rdef().freed_pause_s)
		return false
	var by: Variant = held.get("held_by")
	if by != self:
		held = null
		wiggle = null
		_let_go(rdef().freed_pause_s)
		return false
	return true


func _poll_wiggle() -> void:
	if GameplayInputScript.just_pressed(&"move_left"):
		wiggle_press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		wiggle_press(1)


## One press (-1 left, +1 right). In the drag it counts only inside the window; in the nest always.
func wiggle_press(dir: int) -> void:
	if held == null or wiggle == null:
		return
	if mode == Mode.DRAG and drag_time > rdef().drag_wiggle_s:
		return
	if mode != Mode.DRAG and mode != Mode.CHEW:
		return
	if wiggle.press(dir):
		var where: String = "drag" if mode == Mode.DRAG else "nest"
		if where == "drag":
			escapes_drag += 1
		else:
			escapes_nest += 1
		release_held()
		_let_go(rdef().freed_pause_s if where == "drag" else rdef().nest_release_pause_s)
		freed_him.emit(where)


## Lets go of him (the room is going, or a new life): he is free where he is.
func release_held() -> void:
	if held != null and is_instance_valid(held) and held.has_method("release_grab") and not _is_dead(held):
		held.call("release_grab")
	held = null
	wiggle = null


func _let_go(pause: float) -> void:
	mode = Mode.REST
	_rest_t = pause
	_cooldown = maxf(_cooldown, rdef().bite_cooldown_s)
	velocity.x = 0.0


# --- Blind ---------------------------------------------------------------------------------------------------------

func _apply_reaction(reaction: String, damage: int, hit_dir: float, params: Dictionary = {}) -> void:
	if reaction == ReactionTableScript.REACTION_BLIND:
		blind(hit_dir)
		return
	super(reaction, damage, hit_dir, params)


## Sauce in its face (hit_dir: the way the sauce flew). Only a flick that meets its head counts (the def); not while it holds him (nothing he
## does reaches it then). A new hit renews the time, it never adds to it. Whatever it was doing stops; it sniffs about where it was hit.
func blind(hit_dir: float = 0.0) -> void:
	if not alive or rdef() == null or mode == Mode.DRAG or mode == Mode.CHEW:
		return
	if rdef().blind_head_only and hit_dir != 0.0 and signf(hit_dir) == facing:
		return # it met the rump: the sauce runs off
	var fresh: bool = mode != Mode.BLIND
	blind_left = rdef().blind_s
	blinds += 1
	if fresh:
		mode = Mode.BLIND
		blind_origin_x = _pos().x
		velocity.x = 0.0
		_snap = Snap.NONE
		_snap_t = _next_snap_time()
		_wander_t = 0.0
		_wander_x = _pos().x
		_shake_t = 0.0
		if _hop == Hop.CROUCH:
			_hop = Hop.NONE
		_refresh_visual()
	_pose_mouth()
	blinded.emit()


func is_blind() -> bool:
	return mode == Mode.BLIND


func _next_snap_time() -> float:
	return rng.randf_range(rdef().blind_snap_min_s, maxf(rdef().blind_snap_max_s, rdef().blind_snap_min_s))


## Blind: no chasing; it wanders about the spot it was hit and snaps at random.
func _step_blind(delta: float, him: Node3D) -> void:
	blind_left = maxf(blind_left - delta, 0.0)
	_shake_t += delta
	if blind_left <= 0.0:
		mode = Mode.PATROL
		_snap = Snap.NONE
		_cooldown = maxf(_cooldown, rdef().bite_cooldown_s)
		_refresh_visual()
		_pose_mouth()
		return
	match _snap:
		Snap.OPENING:
			_snap_clock -= delta
			mouth_deg = lerpf(rdef().mouth_rest_deg, rdef().mouth_open_deg, 1.0 - clampf(_snap_clock / maxf(rdef().blind_snap_telegraph_s, 0.01), 0.0, 1.0))
			if _snap_clock <= 0.0:
				var landed: bool = him != null and in_jaws(him) and _bite(him)
				snaps += 1
				snapped.emit(landed)
				_snap = Snap.HOLD
				_snap_clock = rdef().blind_snap_hold_s
				mouth_deg = rdef().mouth_open_deg
		Snap.HOLD:
			_snap_clock -= delta
			if _snap_clock <= 0.0:
				_snap = Snap.NONE
				_snap_t = _next_snap_time()
		_:
			_mouth_toward(rdef().mouth_rest_deg, delta, 160.0)
			_snap_t -= delta
			if _snap_t <= 0.0:
				_start_snap()
			else:
				_wander(delta)


## The jaws open at a random side of it.
func _start_snap() -> void:
	facing = 1.0 if rng.randi_range(0, 1) == 0 else -1.0
	_apply_facing()
	_snap = Snap.OPENING
	_snap_clock = rdef().blind_snap_telegraph_s
	velocity.x = 0.0


## Sniffing about where it was hit: a random spot within the radius, walked to slowly, then a pause.
func _wander(delta: float) -> void:
	_wander_t -= delta
	if _wander_t <= 0.0:
		var radius: float = rdef().blind_sniff_radius_m
		_wander_x = clampf(blind_origin_x + rng.randf_range(-radius, radius), leash_left, leash_right)
		_wander_t = rng.randf_range(rdef().blind_wander_min_s, maxf(rdef().blind_wander_max_s, rdef().blind_wander_min_s))
	var dx: float = _wander_x - _pos().x
	if absf(dx) <= ARRIVE_M:
		return
	velocity.x = signf(dx) * rdef().blind_sniff_speed_mps
	facing = signf(dx)
	var next_x: float = _pos().x + velocity.x * 0.02
	if next_x > leash_right or next_x < leash_left:
		velocity.x = 0.0
	_apply_facing()


# --- Hops over the loft's props ---------------------------------------------------------------------------------------

func _try_hop(to: Vector3) -> void:
	if _hop_cd > 0.0 or to.y - _pos().y > rdef().hop_height_m + EPS:
		return
	_hop = Hop.CROUCH
	_hop_t = rdef().hop_crouch_s
	_hop_to = to
	velocity.x = 0.0


func _step_crouch(delta: float) -> void:
	_hop_t -= delta
	if _hop_t > 0.0:
		return
	_hop = Hop.AIR
	_hop_t = 0.0
	_hop_from = _pos()
	_hop_time = maxf(_hop_from.distance_to(_hop_to) / maxf(rdef().hop_speed_mps, 0.1), 0.25)
	velocity = Vector3.ZERO


func _step_air(delta: float) -> void:
	_hop_t += delta
	var k: float = clampf(_hop_t / _hop_time, 0.0, 1.0)
	var at: Vector3 = _hop_from.lerp(_hop_to, k)
	at.y += (rdef().hop_arc_m + absf(_hop_to.y - _hop_from.y) * 0.5) * 4.0 * k * (1.0 - k)
	_set_pos(at)
	velocity = Vector3.ZERO
	if k >= 1.0:
		_hop = Hop.NONE
		_hop_cd = rdef().hop_rest_s


func is_hopping() -> bool:
	return _hop != Hop.NONE


# --- Looks ------------------------------------------------------------------------------------------------------------

func _apply_facing() -> void:
	if _flip != null:
		_flip.scale.x = 1.0 if facing >= 0.0 else -1.0


func _mouth_toward(deg: float, delta: float, speed_deg: float) -> void:
	mouth_deg = move_toward(mouth_deg, deg, speed_deg * delta)


func _pose_mouth() -> void:
	if _head != null:
		var shake: float = deg_to_rad(rdef().blind_shake_deg) * sin(TAU * rdef().blind_shake_hz * _shake_t) if mode == Mode.BLIND and rdef() != null else 0.0
		_head.rotation.z = shake
		if _eyes_sauce != null:
			_eyes_sauce.visible = mode == Mode.BLIND
	if _upper != null:
		_upper.rotation.z = deg_to_rad(mouth_deg * 0.5)
	if _lower != null:
		_lower.rotation.z = -deg_to_rad(mouth_deg * 0.5)
	_apply_facing()


## The collision box and the picture, built from the def (nose at +x; mirrored by facing).
func _build_body() -> void:
	if _shape_node != null or rdef() == null:
		return
	var d: DefScript = rdef()
	var c: float = _scale_m()
	var length: float = d.body_length_cm * c
	var height: float = d.body_height_cm * c
	var depth: float = d.depth_cm * c
	_shape_node = CollisionShape3D.new()
	_shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length, height, depth)
	_shape_node.shape = box
	_shape_node.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_shape_node)
	var visual: Node3D = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_flip = Node3D.new()
	_flip.name = "Flip"
	visual.add_child(_flip)
	var half: float = length * 0.5
	var jaw: float = d.jaw_length_cm() * c
	var head: float = length - jaw
	var leg: float = d.leg_height_cm * c
	var hinge_x: float = half - jaw
	var mouth_y: float = d.mouth_height_cm * c
	# Torso and head block, legs, ears, an eye.
	SetScript.add_mesh(_flip, "Torso", SetScript.box_mesh(Vector3(head, height - leg, depth * 0.9)), d.body_color, Vector3(-half + head * 0.5, leg + (height - leg) * 0.5, 0.0))
	for i: int in 4:
		var lx: float = [-half + 2.0 * c, -half + 5.5 * c, hinge_x - 3.5 * c, hinge_x - 0.8 * c][i]
		var lz: float = depth * (0.3 if i % 2 == 0 else -0.3)
		SetScript.add_mesh(_flip, "Leg%d" % i, SetScript.box_mesh(Vector3(1.5 * c, leg, depth * 0.25)), d.body_color.darkened(0.25), Vector3(lx, leg * 0.5, lz))
	# The head (ears, eyes, the back of the mouth and both jaws) turns on its own at the jaw's hinge: it shakes when sauce blinds the rat.
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(hinge_x, mouth_y, 0.0)
	_flip.add_child(_head)
	for i: int in 2:
		SetScript.add_mesh(_head, "Ear%d" % i, SetScript.box_mesh(Vector3(1.6 * c, 1.8 * c, depth * 0.12)), d.jaw_color, Vector3(-(1.0 + 2.2 * float(i)) * c, height + 0.5 * c - mouth_y, depth * 0.25 * (1.0 if i == 0 else -1.0)))
	SetScript.add_mesh(_head, "Eye", SetScript.box_mesh(Vector3(0.9 * c, 0.9 * c, depth * 0.1)), Color(0.05, 0.05, 0.05), Vector3(0.9 * c, 1.9 * c, depth * 0.47))
	SetScript.add_mesh(_head, "MouthBack", SetScript.box_mesh(Vector3(0.6 * c, d.jaw_thickness_cm * c * 1.6, depth * 0.7)), d.mouth_color, Vector3(0.3 * c, 0.0, 0.0))
	# Sauce over its eyes (a blob on each side of the head and a drip under it), seen only while it is blind.
	_eyes_sauce = Node3D.new()
	_eyes_sauce.name = "EyeSauce"
	_eyes_sauce.visible = false
	_head.add_child(_eyes_sauce)
	var blob: float = d.blind_eye_blob_cm * c
	for side: int in 2:
		var z: float = depth * 0.5 * (1.0 if side == 0 else -1.0)
		SetScript.add_mesh(_eyes_sauce, "Blob%d" % side, SetScript.box_mesh(Vector3(blob, blob, depth * 0.08)), d.blind_sauce_color, Vector3(0.9 * c, 1.9 * c, z))
		SetScript.add_mesh(_eyes_sauce, "Drip%d" % side, SetScript.box_mesh(Vector3(blob * 0.35, blob * 1.1, depth * 0.07)), d.blind_sauce_color.darkened(0.15), Vector3(0.9 * c, 1.9 * c - blob * 0.9, z))
	# The very long jaw: two halves hinged at the head, each with its teeth.
	_upper = _build_jaw("Upper", true, jaw, depth)
	_lower = _build_jaw("Lower", false, jaw, depth)
	# The tail, in segments rising a little.
	var seg: float = d.tail_length_cm * c / 5.0
	var thick: float = d.tail_thickness_cm * c
	for i: int in 5:
		SetScript.add_mesh(_flip, "Tail%d" % i, SetScript.box_mesh(Vector3(seg, thick, thick)), d.tail_color,
			Vector3(-half - seg * (float(i) + 0.5), 2.2 * c + 0.5 * c * float(i) * 0.5, 0.0))
	_apply_facing()
	_pose_mouth()


func _build_jaw(label: String, upper: bool, jaw: float, depth: float) -> Node3D:
	var d: DefScript = rdef()
	var c: float = _scale_m()
	var pivot: Node3D = Node3D.new()
	pivot.name = "%sJaw" % label
	pivot.position = Vector3.ZERO # on the head's hinge
	_head.add_child(pivot)
	var thick: float = d.jaw_thickness_cm * c
	var dir: float = 1.0 if upper else -1.0
	SetScript.add_mesh(pivot, "Bone", SetScript.box_mesh(Vector3(jaw, thick, depth * 0.8)), d.jaw_color if upper else d.jaw_color.darkened(0.12), Vector3(jaw * 0.5, dir * thick * 0.5, 0.0))
	if not upper:
		SetScript.add_mesh(pivot, "Tongue", SetScript.box_mesh(Vector3(jaw * 0.8, 0.35 * c, depth * 0.55)), d.mouth_color, Vector3(jaw * 0.45, 0.2 * c, 0.0))
	var incisor: float = d.incisor_length_cm * c
	var inc_w: float = d.incisor_width_cm * c
	for side: int in 2:
		SetScript.add_mesh(pivot, "Incisor%d" % side, SetScript.box_mesh(Vector3(inc_w, incisor, depth * 0.16)), d.tooth_color,
			Vector3(jaw - inc_w * 0.5, -dir * incisor * 0.5, depth * (0.2 if side == 0 else -0.2)))
	var tl: float = d.tooth_length_cm * c
	for i: int in d.tooth_count:
		var k: float = (float(i) + 0.5) / float(maxi(d.tooth_count, 1))
		SetScript.add_mesh(pivot, "Tooth%d" % i, SetScript.box_mesh(Vector3(d.tooth_width_cm * c, tl, depth * 0.55)), d.tooth_color,
			Vector3(jaw * (0.12 + 0.55 * k), -dir * tl * 0.5, 0.0))
	return pivot
