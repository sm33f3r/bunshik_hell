extends "res://enemies/enemy_base.gd"
## The manager's loft rat (task 3c-iii-a2-2; data: enemies/loft_rat_def.gd, data/enemies/loft_rat.tres): a rat the size of a house cat's
## cousin at his scale: a ~22 cm body (3.8 m), a ~20 cm tail, a very long jaw (40% of the body), a huge mouth and huge teeth. It lives in
## the nest over the hole at the end of the manager's passage and never leaves the loft.
##   HOME       (a2-5) it sits at its home, just before the hole, and leaves it only to chase him, to go for a baited trap, or to sniff while blind;
##              when that is over (he is out of sight, the bait is gone, the blindness has run out, it was let go of) it runs home. While it is home
##              (its middle within the guard radius of the hole's middle) and not blind, the HOLE IS GUARDED: when he comes into the guarded zone it
##              grabs at once (a short telegraph, then a grab lunge). It never climbs what the fire keeps it off (fear zones, below).
##   JUMP       (a2-5) it climbs and jumps like a real rat (def: about 90 cm up, 120 cm across, times the world scale) through the 라면's hop route
##              (enemies/hop_route.gd), on a real arc (crouch, gravity, landing), onto the loft boxes, the shelf's top and back down, wherever it hunts.
##   CHASE      he is within its sight (range, height and line of sight): it comes for him, faster than his walk, slower than his roll. (a2-8) Once it hunts him
##              it keeps him in sight across the whole loft (chase_range_m), and the ledge he stands on (a box, the cup, a binder, the shelf) never hides him
##              from it: it hops up after him, and down again, over everything it can reach (the desk's flame excepted), and goes home only when it has
##              really lost him (lose_sight_s).
##   TELEGRAPH  the jaw opens wide (0.5 s); LUNGE a short dash with the mouth open: a BITE (1 heart) or, every 2nd lunge (the first of a
##              life by the seed), a GRAB: he is in its jaws and
##   DRAG       it carries him back to the nest; he may wiggle free (the 집게's wiggle) within a window, else
##   CHEW       in the nest it chews him, half a heart a second, until he wiggles out (a harder wiggle). Then it rests and goes home. Out of the jaws (drag or nest) he is spat away from the hole.
##   TOUCH      touching it (from the side or below, not rolling) is a grab at once (the lunge's grab, without the telegraph); it never grabs while
##              it rests, hops, holds him or is blind.
##   BLIND      sauce in its face (a flick that meets its head: reaction table row "rat", reaction "blind") blinds it for blind_s; another hit
##              starts the time again, it never stacks. Blind it stops chasing and guarding, sniffs about the spot where it was hit, shakes its head and snaps at
##              random: a snap bites (1 heart) whoever is in its jaws, never grabs. He can walk through it unharmed (touch does nothing).
##   BAIT       (a2-4) a baited snap trap within its smell range (def): it goes for it, its jaws come over the plate and the trap snaps shut on them.
##   DEATH      (a2-4) the snap trap (any rat whose jaws are over the plate, baited or not) and the heavy object (the table row "heavy_object") kill it;
##              nothing else does. It dies in a spray of blood, its teeth flying out; the body stays as a low standable prop (the jaw crushed by the trap,
##              flat under the object) and the blood splats stay until his next death (hazards/rat_gore.gd).
## A stomp, a roll, a slam and a landing bounce off it (no stun, no damage). Every bite and every chew tick
## squirts sauce out of him like blood (hazards/sauce_squirt.gd, visual only). The 찜기 and its steam are none of its business: its route never
## includes them.
##   GLUE       (a2-6) a glue board it lands on holds it for a few seconds (hold_glued); while he is stuck on one, nearby, it knows and comes (alert).
##   CUP        (a2-6) hidden under the paper cup he is neither seen nor grabbed: a chasing rat sniffs about the cup, gives up and goes home (SNIFF);
##              a rat near enough to see him duck in flips the cup after a telegraph (FLIP).
##   LOOK       (a2-6) at home it faces the loft and every few seconds turns its head to check behind (a visible turn first). Whoever is past the
##              hole's near edge while it looks ahead is behind it and unseen (he comes out of the crawl passage there).
##   GUARD GRAB (a2-6) the hole guard's grab is not blocked by a roll or by the frames of invulnerability: if he is still in the guarded zone
##              when its lunge ends, it has him.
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
## It smelled a baited trap and set off for it.
signal went_for_bait

const DefScript := preload("res://enemies/loft_rat_def.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const SauceSquirtScript := preload("res://hazards/sauce_squirt.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const RatGoreScript := preload("res://hazards/rat_gore.gd")
const GoreDefScript := preload("res://hazards/rat_gore_def.gd")

enum Mode { HOME, CHASE, TELEGRAPH, LUNGE, RECOVER, BLIND, REST, DRAG, CHEW, BAIT, SNIFF, FLIP }
enum Snap { NONE, OPENING, HOLD }
enum Hop { NONE, CROUCH, AIR }

## It hops when it is this near the takeoff spot (metres).
const TAKEOFF_SLACK_M: float = 0.25
## It has reached a waypoint within this (metres).
const ARRIVE_M: float = 0.2
const EPS: float = 0.05
## A ledge whose top is this close (metres) to his feet, under him, is what he stands on.
const STAND_TOLERANCE_M: float = 0.2
const CHEW_FLEX_DEG: float = 26.0
const CHEW_PERIOD_S: float = 0.5

## Game metres per real centimetre; -1 = read the world scale data (the section builder sets it).
@export var m_per_cm: float = -1.0
## Set by the section builder: the layout's platforms as hop-route surfaces (cut down to the loft's by bind_section).
var surfaces: Array[HopRouteScript.Surface] = []
var start_dir: float = 1.0
## Switched off (set_enabled): it holds still.
var enabled: bool = true
var mode: Mode = Mode.HOME
## +1 = facing right, -1 = left.
var facing: float = 1.0
## Who it hunts (null = the "player" group); tests set it.
var target: Node3D = null

## The loft, as the layout places it: its x range and top, the nest's x (over the hole), the hole's two edges and the farthest left and right it goes.
var loft_left: float = -INF
var loft_right: float = INF
var loft_top: float = 0.0
var nest_x: float = 0.0
## The hole to the arena: from the loft floor's last board to the end wall's face.
var hole_left: float = 0.0
var hole_right: float = 0.0
var leash_left: float = -INF
var leash_right: float = INF
## Where it starts a life and where it goes back to: its home, just before the hole (the leash's right end).
var home: Vector3 = Vector3.ZERO
## What it fears: nodes with flame_lit() and fear_zone() (the 부르스타's 찜기 on the desk). Tests may add stand-ins.
var fear_sources: Array[Node] = []
## The paper cups (solid places to hop onto and walls for its sight) on top of the group "hiding_cups". Tests may add stand-ins.
var known_cups: Array[Node3D] = []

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
## The trap it is going for (BAIT), how many times it has gone for one, and how it died ("" = alive; "trap" or "crush").
var bait_trap: Node3D = null
var baits: int = 0
var death_cause: String = ""
## What its death left: the low body (a StaticBody3D he can stand on) and the gore (blood, flying teeth, splats). Both are its children.
var corpse: StaticBody3D = null
var gore: Node3D = null
## Tests: snap traps to smell on top of the group "snap_traps".
var smell_traps: Array[Node3D] = []
## Seconds it is still held by a glue board (0 = free), and how often one caught it.
var glued_left: float = 0.0
var glued_times: int = 0
## Its head is turned back (at home), and how far the turn has come (0 = ahead, 1 = behind).
var looking_back: bool = false
var head_turn: float = 0.0

var _look_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _look_wait: float = 0.0
var _look_left: float = 0.0
var _alert_t: float = 0.0
var _lunge_guard: bool = false
var _cup: Node3D = null
var _sniff_x: float = 0.0
var _sniff_left: float = 0.0
var _sniff_radius: float = 0.0
var _sniff_speed: float = 0.0
var _sniff_side: float = 1.0
var _head_y: float = 0.0

var _t: float = 0.0
var _rest_t: float = 0.0
var _cooldown: float = 0.0
var _lost_t: float = 0.0
var _guard_grace: float = 0.0
var _tele_total: float = 0.0
var _fear_key: String = ""
var _sniff_near: float = -1.0
var _sniff_far: bool = true
## The route's next step by (where it stands, where it goes, half a metre of x): the search is the dear part, and it is the same for as long as the route is.
var _step_cache: Dictionary = {}
var _allowed: Array[HopRouteScript.Surface] = []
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
var _bait_t: float = 0.0
var _bait_cd: float = 0.0
var _last_attack: String = ""
var _hit_dir: float = 1.0
var _target_surface: int = -1
var _cut: Array[HopRouteScript.Surface] = []
var _cut_height: float = -1.0
var _hop: Hop = Hop.NONE
var _hop_t: float = 0.0
var _hop_from: Vector3 = Vector3.ZERO
var _hop_to: Vector3 = Vector3.ZERO
var _hop_time: float = 0.0
var _hop_vx: float = 0.0
var _hop_vy: float = 0.0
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
	mode = Mode.HOME
	_hop = Hop.NONE
	_t = 0.0
	_rest_t = 0.0
	_cooldown = 0.0
	_lost_t = 0.0
	_guard_grace = 0.0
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
	bait_trap = null
	baits = 0
	_bait_t = 0.0
	_bait_cd = 0.0
	death_cause = ""
	_last_attack = ""
	escapes_drag = 0
	escapes_nest = 0
	drag_time = 0.0
	glued_left = 0.0
	glued_times = 0
	_alert_t = 0.0
	_lunge_guard = false
	_cup = null
	_sniff_left = 0.0
	_end_look()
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
	if gore != null and is_instance_valid(gore):
		gore.call("set_enabled", on)


# --- Where it lives ----------------------------------------------------------------------------------------

## Called by the section builder once the whole section is out: the loft's ends and top, the hole, the nest, the hop surfaces of the loft's props, the fire it fears.
func bind_section(builder: Node, _section_id: String, p_life: int) -> void:
	if rdef() == null:
		return
	var loft: Object = builder.call("platform", rdef().loft_platform_id)
	if loft == null:
		push_warning("loft rat: no platform '%s'" % rdef().loft_platform_id)
		return
	var hole_to: float = NAN
	var wall: Object = builder.call("platform", rdef().end_wall_platform_id)
	if wall != null:
		hole_to = float(wall.get("left"))
	var nest_at: float = float(loft.get("right")) + (0.5 * (hole_to - float(loft.get("right"))) if not is_nan(hole_to) else 0.0)
	if is_inside_tree():
		var nest: Node3D = get_tree().get_first_node_in_group("rat_nests") as Node3D
		if nest != null:
			nest_at = nest.global_position.x
	configure(float(loft.get("left")), float(loft.get("right")), float(loft.get("top")), nest_at,
		_loft_surfaces(builder, float(loft.get("left")), float(loft.get("right")), float(loft.get("top"))),
		int(builder.call("run_seed")), p_life, hole_to)
	fear_sources.clear()
	var nodes: Variant = builder.get("jjigi_nodes")
	if nodes is Dictionary:
		for node: Variant in (nodes as Dictionary).values():
			if is_instance_valid(node) and (node as Node).has_method("fear_zone") and (node as Node).has_method("flame_lit"):
				fear_sources.append(node as Node)
	_set_pos(home)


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


## Everything the rat needs to know of its place (x and y in metres): used by bind_section and by tests. `p_hole_right` is the end wall's face (NAN = the
## hole is 14 cm wide).
func configure(p_loft_left: float, p_loft_right: float, p_loft_top: float, p_nest_x: float, p_surfaces: Array[HopRouteScript.Surface],
		run_seed: int, p_life: int, p_hole_right: float = NAN) -> void:
	loft_left = p_loft_left
	loft_right = p_loft_right
	loft_top = p_loft_top
	nest_x = p_nest_x
	surfaces = p_surfaces
	life = p_life
	_cut_height = -1.0
	_fear_key = ""
	var d: DefScript = rdef()
	var m: float = _scale_m()
	var half: float = half_length()
	hole_left = loft_right
	hole_right = p_hole_right if not is_nan(p_hole_right) else loft_right + 14.0 * m
	leash_left = loft_left + d.leash_left_cm * m
	leash_right = loft_right - d.edge_margin_m - half
	rng.seed = seed_for(run_seed, p_life)
	grab_offset = rng.randi_range(0, maxi(d.grab_every, 1) - 1)
	start_dir = 1.0 if rng.randi_range(0, 1) == 0 else -1.0
	home = Vector3(leash_right, loft_top, 0.0)
	facing = guard_facing()
	_look_rng.seed = hash(["look", run_seed, p_life])
	_look_wait = 0.0
	_end_look()
	_pose_mouth()


## The seed of a life: the run's seed and the life count (the same pair always gives the same rat).
static func seed_for(run_seed: int, p_life: int) -> int:
	return ("loft_rat:%d:%d" % [run_seed, p_life]).hash()


## Is the lunge with this number (0 = the first of the life) a grab? Every grab_every-th one, the first picked by the seed.
func is_grab_lunge(index: int) -> bool:
	var every: int = maxi(rdef().grab_every, 1)
	return (index + grab_offset) % every == every - 1


# --- Home, the hole and the guard (a2-5) -----------------------------------------------------------------------------

## The middle of the hole (x), under its nest.
func hole_center() -> float:
	return (hole_left + hole_right) * 0.5


## The way it faces at home: toward the loft (away from the hole), where he comes from.
func guard_facing() -> float:
	return -1.0 if home.x <= hole_center() else 1.0


## The guard radius in metres.
func guard_radius() -> float:
	return rdef().guard_radius_cm * _scale_m() if rdef() != null else 0.0


## Is it home: its middle within the guard radius of the hole's middle, on the loft floor?
func is_home() -> bool:
	return absf(_pos().x - hole_center()) <= guard_radius() and absf(_pos().y - loft_top) <= 0.3


## Is the hole guarded now: the rat is alive, home, not blind, not holding him, not in the grace after it let go of him?
func guard_active() -> bool:
	return alive and enabled and rdef() != null and mode != Mode.BLIND and held == null and glued_left <= 0.0 and _guard_grace <= 0.0 and is_home()


## Is he in the guarded zone: within the guard radius of the hole's middle, level with the rat (not above its bite, not under its feet)?
func in_guard_zone(him: Node3D) -> bool:
	var tp: Vector3 = _ppos(him)
	if absf(tp.x - hole_center()) > guard_radius():
		return false
	var feet: float = tp.y - _half_height(him)
	return feet <= _pos().y + rdef().bite_height_cm * _scale_m() and tp.y + _half_height(him) >= _pos().y


## Is he behind it where it cannot see: past the hole's near edge while it sits (or rests) at home looking ahead, into the loft (a2-6)?
func hidden_behind(him: Node3D) -> bool:
	return (mode == Mode.HOME or mode == Mode.REST) and not looking_back and facing == guard_facing() and is_home() and _ppos(him).x > hole_left


## Is he under something that hides him (the paper cup)?
func is_hidden_away(him: Node3D) -> bool:
	var by: Variant = him.get("held_by")
	return by != null and is_instance_valid(by) and (by as Node).has_method("is_hiding")


## The hole is guarded: when he is in the zone and the guard is up, it grabs at once (a short telegraph, then a grab lunge). True when it started.
func _guard_check(him: Node3D, ignore_cooldown: bool = false) -> bool:
	if him == null or _is_dead(him) or held_by_other(him) or (_cooldown > 0.0 and not ignore_cooldown) or not guard_active() or not in_guard_zone(him) or hidden_behind(him):
		return false
	_start_telegraph(him, true)
	return true


## What it fears: the lit flames' zones (x from..to, y from..to, in metres), from the nodes it knows.
func fear_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: Node in fear_sources:
		if is_instance_valid(node) and bool(node.call("flame_lit")):
			var rect: Rect2 = node.call("fear_zone")
			if rect.size.x > 0.0:
				out.append(rect)
	return out


## Does the fire keep it off this place to stand (a surface's span and top; the loft floor is never one)?
func fears(left: float, right: float, top: float) -> bool:
	if top <= loft_top + EPS:
		return false
	for rect: Rect2 in fear_rects():
		if right > rect.position.x and left < rect.end.x and top >= rect.position.y - EPS and top <= rect.end.y + EPS:
			return true
	return false


## The jump it has, in metres: up, and across (the body's own length is part of the way across, so the route's gap is what is left of it).
func jump_height() -> float:
	return rdef().jump_height_cm * _scale_m()


func jump_gap() -> float:
	return rdef().jump_gap_cm * _scale_m()


func reset() -> void:
	release_held()
	super()


func _on_reset() -> void:
	_clear_remains()
	glued_left = 0.0
	_alert_t = 0.0
	_cup = null
	_end_look()
	_set_pos(home)
	mode = Mode.HOME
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
	_bait_cd = maxf(_bait_cd - delta, 0.0)
	_guard_grace = maxf(_guard_grace - delta, 0.0)
	_alert_t = maxf(_alert_t - delta, 0.0)
	if not enabled or rdef() == null:
		return
	if _hop == Hop.AIR:
		_step_air(delta)
		_carry_held()
		return
	if _hop == Hop.CROUCH:
		_step_crouch(delta)
		return
	if glued_left > 0.0:
		_step_glued(delta)
		return
	var him: Node3D = _player()
	match mode:
		Mode.BLIND:
			_step_blind(delta, him)
		Mode.REST:
			_rest_t -= delta
			if _guard_check(him):
				pass
			elif _rest_t <= 0.0:
				mode = Mode.HOME
		Mode.HOME:
			_step_home(delta, him)
		Mode.BAIT:
			_step_bait(delta, him)
		Mode.CHASE:
			_step_chase(delta, him)
		Mode.TELEGRAPH:
			_step_telegraph(delta, him)
		Mode.LUNGE:
			_step_lunge(delta, him)
		Mode.SNIFF:
			_step_sniff(delta, him)
		Mode.FLIP:
			_step_flip(delta)
		Mode.RECOVER:
			_t -= delta
			_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
			if _guard_check(him, true):
				pass
			elif _t <= 0.0:
				mode = Mode.CHASE if him != null and sees(him) else Mode.HOME
		Mode.DRAG:
			_step_drag(delta)
		Mode.CHEW:
			_step_chew(delta)
	if mode != Mode.HOME:
		_end_look()
	_pose_mouth()


## The ground it walks: the loft's props the fire does not keep it off, the floors cut where it cannot pass.
func _route() -> Array[HopRouteScript.Surface]:
	var size: Vector2 = body_size()
	var cups: Array[HopRouteScript.Surface] = cup_surfaces()
	var key: String = str(fear_rects()) + str(_cup_key(cups))
	if not is_equal_approx(size.y, _cut_height) or key != _fear_key:
		_cut_height = size.y
		_fear_key = key
		_allowed = []
		var all: Array[HopRouteScript.Surface] = surfaces.duplicate()
		all.append_array(cups)
		for s: HopRouteScript.Surface in all:
			if fears(s.left, s.right, s.top):
				continue
			# the loft floor is the floor it walks (cut round the boxes it must hop over), whatever the layout calls it
			_allowed.append(HopRouteScript.Surface.new(s.left, s.right, s.top, s.thickness, true) if s.top <= loft_top + EPS else s)
		_cut = HopRouteScript.cut_floors(_allowed, size.y)
		_step_cache.clear()
		_target_surface = -1
	return _cut


## The standing paper cups as surfaces (a solid thing it hops onto and a wall for its sight); a flipped cup is none.
func cup_surfaces() -> Array[HopRouteScript.Surface]:
	var out: Array[HopRouteScript.Surface] = []
	var nodes: Array[Node3D] = known_cups.duplicate()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("hiding_cups"):
			if node is Node3D and not nodes.has(node):
				nodes.append(node as Node3D)
	for node: Node3D in nodes:
		if not is_instance_valid(node) or not node.has_method("route_surface"):
			continue
		var info: Dictionary = node.call("route_surface")
		if not info.is_empty():
			out.append(HopRouteScript.Surface.new(float(info["left"]), float(info["right"]), float(info["top"]), float(info["thickness"]), false))
	return out


func _cup_key(cups: Array[HopRouteScript.Surface]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for c: HopRouteScript.Surface in cups:
		parts.append("%.3f:%.3f:%.3f" % [c.left, c.right, c.top])
	return ",".join(parts)


## At home it sits and guards the hole; away from it (it was lured, it hunted, it sniffed) it runs home.
func _step_home(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if _guard_check(him):
		return
	if him != null and sees(him):
		mode = Mode.CHASE
		_lost_t = 0.0
		return
	var smelled: Node3D = smelled_trap()
	if smelled != null:
		_start_bait(smelled)
		return
	var at: Vector3 = _pos()
	if absf(home.x - at.x) <= ARRIVE_M and absf(home.y - at.y) <= 0.3:
		facing = guard_facing()
		_apply_facing()
		_step_look(delta)
		return
	_end_look()
	var goal_surface: int = HopRouteScript.index_under(_route(), home.x, loft_top + EPS, half_length())
	_go(home.x, goal_surface, rdef().home_speed_mps, false)


func _step_chase(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if him == null or _is_dead(him) or held_by_other(him):
		mode = Mode.HOME
		return
	if sees(him) or _alert_t > 0.0:
		_lost_t = 0.0
	else:
		_lost_t += delta
		if _lost_t >= rdef().lose_sight_s:
			mode = Mode.HOME
			return
	if _guard_check(him):
		return
	if _cooldown <= 0.0 and sees(him) and in_bite_range(him) and jaws_reach(him):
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
		var key: Vector3i = Vector3i(mine, goal_surface, int(floor(at.x * 2.0)))
		if _step_cache.has(key):
			step = _step_cache[key]
		else:
			step = HopRouteScript.next_step(route, mine, at.x, goal_surface, size, jump_height(), maxf(jump_gap() - size.x, 0.0))
			_step_cache[key] = step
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


# --- Bait (the snap trap) -------------------------------------------------------------------------------------------

## The nearest baited, armed snap trap on its floor within its smell range, or null. It never smells while it holds him, is blind or waits out a retry.
func smelled_trap() -> Node3D:
	if rdef() == null or _bait_cd > 0.0 or held != null or mode == Mode.BLIND or not alive:
		return null
	var all: Array[Node3D] = smell_traps.duplicate()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("snap_traps"):
			if node is Node3D and not all.has(node):
				all.append(node as Node3D)
	var at: Vector3 = _pos()
	var best: Node3D = null
	var best_d: float = INF
	for trap: Node3D in all:
		if not is_instance_valid(trap) or not bool(trap.call("is_baited")):
			continue
		var d: float = absf(float(trap.call("center_x")) - at.x)
		if d <= rdef().smell_range_m and absf(float(trap.call("floor_y")) - at.y) <= 0.5 and d < best_d:
			best = trap
			best_d = d
	return best


func _start_bait(trap: Node3D) -> void:
	mode = Mode.BAIT
	bait_trap = trap
	_bait_t = rdef().bait_give_up_s
	baits += 1
	went_for_bait.emit()


## It goes for the trap: its jaws over the pad. It chases him instead when it sees him; it gives up when the bait is gone or too long has passed.
func _step_bait(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if him != null and sees(him) and absf(_ppos(him).y - _pos().y) <= rdef().bait_notice_height_m:
		mode = Mode.CHASE
		_lost_t = 0.0
		return
	_bait_t -= delta
	if bait_trap == null or not is_instance_valid(bait_trap) or not bool(bait_trap.call("is_baited")) or _bait_t <= 0.0:
		if _bait_t <= 0.0:
			_bait_cd = rdef().bait_retry_s
		bait_trap = null
		mode = Mode.HOME
		return
	var pad: float = float(bait_trap.call("center_x"))
	var toward: float = signf(pad - _pos().x)
	var face: float = facing if toward == 0.0 else toward
	# the body is behind its jaw: put the middle of the mouth over the pad
	var aim: float = pad - face * (half_length() - jaw_length() * 0.5)
	var surface: int = HopRouteScript.index_under(_route(), pad, float(bait_trap.call("floor_y")) + EPS, half_length())
	_go(aim, surface, rdef().bait_speed_mps, true)


# --- Seeing him ------------------------------------------------------------------------------------------------

## The point its eyes look from.
func eye_point() -> Vector2:
	var at: Vector3 = _pos()
	return Vector2(at.x + facing * (half_length() - jaw_length()), at.y + rdef().mouth_height_cm * _scale_m())


## Is he within its sight: along the lane, in the height window, nothing solid between its eyes and him?
func sees(him: Node3D) -> bool:
	if him == null or rdef() == null or _is_dead(him) or mode == Mode.BLIND:
		return false # sauce in its eyes: it sees nothing
	if is_hidden_away(him) or hidden_behind(him):
		return false
	var at: Vector3 = _pos()
	var tp: Vector3 = _ppos(him)
	# Noticing him takes the short sight range; once it hunts him it keeps him in sight across the whole loft.
	if absf(tp.x - at.x) > (rdef().chase_range_m if is_chasing() else rdef().sight_range_m):
		return false
	var feet: float = tp.y - _half_height(him)
	if feet < at.y - rdef().sight_down_m or feet > at.y + rdef().sight_up_m:
		return false
	return line_clear(eye_point(), Vector2(tp.x, tp.y), feet)


## No surface of the loft (a binder, the desk's slab, a box, a standing cup) between the two points. `feet`: the height of the feet of whoever is at b (NAN =
## nobody): the ledge they stand on is not a wall between them and the eye (a rat looking up at him on a box would otherwise look through the box's side).
func line_clear(a: Vector2, b: Vector2, feet: float = NAN) -> bool:
	var all: Array[HopRouteScript.Surface] = surfaces.duplicate()
	all.append_array(cup_surfaces())
	for s: HopRouteScript.Surface in all:
		if not is_nan(feet) and absf(s.top - feet) <= STAND_TOLERANCE_M and b.x >= s.left - 0.1 and b.x <= s.right + 0.1:
			continue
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


## Nothing solid between its jaws and him: not the box he stands on, not the cup (a wall: it must hop up first, it never winds up bites at the face of a ledge).
func jaws_reach(him: Node3D) -> bool:
	var tp: Vector3 = _ppos(him)
	if tp.y - _half_height(him) > _pos().y + rdef().mouth_height_cm * _scale_m() + 0.2:
		return false # standing on something taller than its head: it must hop up first
	return line_clear(eye_point(), Vector2(tp.x, tp.y))


## He is close enough in front of its nose to bite, and not out of reach above or below.
func in_bite_range(him: Node3D) -> bool:
	var at: Vector3 = _pos()
	var tp: Vector3 = _ppos(him)
	var feet: float = tp.y - _half_height(him)
	if feet > at.y + rdef().bite_height_cm * _scale_m() or tp.y + _half_height(him) < at.y:
		return false
	return absf(tp.x - at.x) - half_length() <= rdef().bite_range_m


# --- The bite --------------------------------------------------------------------------------------------------

## `guard`: the hole guard's grab: always a grab, and a much shorter telegraph (the def's guard_telegraph_s). A rat that is home with the guard up always attacks that way.
func _start_telegraph(him: Node3D, guard: bool = false) -> void:
	# at home with the guard up every attack is the guard's: quick, and a grab
	guard = guard or guard_active()
	_lunge_guard = guard
	_end_look()
	var tp: Vector3 = _ppos(him)
	if absf(tp.x - _pos().x) > 0.3:
		facing = signf(tp.x - _pos().x)
	_apply_facing()
	_lunge_grab = guard or is_grab_lunge(lunges)
	mode = Mode.TELEGRAPH
	_t = rdef().guard_telegraph_s if guard else rdef().bite_telegraph_s
	_tele_total = _t
	telegraphed.emit(_lunge_grab)


func _step_telegraph(delta: float, _him: Node3D) -> void:
	_t -= delta
	var k: float = 1.0 - clampf(_t / maxf(_tele_total, 0.01), 0.0, 1.0)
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
	# The guard's grab: neither a roll nor the frames of invulnerability save him while he is still in the zone when the lunge ends.
	var guarded: bool = _lunge_guard and him != null and not _is_dead(him) and not held_by_other(him) and in_guard_zone(him)
	if not _connected and him != null and (in_jaws(him) or (guarded and _t <= 0.0)):
		_connected = _seize(him, true) if guarded else _strike(him)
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
func _seize(him: Node3D, guard: bool = false) -> bool:
	var busy: bool = not guard and him.has_method("is_invulnerable") and bool(him.call("is_invulnerable"))
	if busy or not him.has_method("grab") or not bool(him.call("grab", self)):
		return false
	held = him
	wiggle = WiggleScript.new(rdef().drag_wiggle_required)
	grabs += 1
	drag_time = 0.0
	mode = Mode.DRAG
	velocity.x = 0.0
	mouth_deg = maxf(mouth_deg, rdef().mouth_open_deg) # the same jaws open as for a bite
	var toward: float = signf(home.x - _pos().x)
	if toward != 0.0:
		facing = toward
	_apply_facing()
	_carry_held()
	grabbed_him.emit()
	return true


## Touching it is a grab: from the side or from below, not rolling (the player calls this). Not while it rests, hops, holds him, is blind or lunges.
func on_touched(him: Node3D) -> void:
	if rdef() == null or not rdef().touch_grabs or not alive or not enabled or held != null or _hop != Hop.NONE or glued_left > 0.0:
		return
	if mode == Mode.HOME or mode == Mode.CHASE or mode == Mode.TELEGRAPH or mode == Mode.RECOVER or mode == Mode.SNIFF or mode == Mode.FLIP:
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
	var at: Vector3 = _pos()
	if absf(at.x - home.x) <= rdef().nest_arrive_m and absf(at.y - home.y) <= 0.3:
		_enter_nest()
		return
	var goal_surface: int = HopRouteScript.index_under(_route(), home.x, loft_top + EPS, half_length())
	var toward: float = signf(home.x - at.x)
	# home is where the nest is for it: the hole's edge
	_go(home.x, goal_surface, rdef().drag_speed_mps, true)
	if toward != 0.0 and velocity.x == 0.0 and absf(home.x - at.x) > ARRIVE_M and _hop == Hop.NONE and is_inside_tree() and is_on_wall():
		_enter_nest() # something solid in the way: it holds him where it stands
	_carry_held()


func _enter_nest() -> void:
	mode = Mode.CHEW
	velocity.x = 0.0
	# It turns its back on the hole: he is held (and, freed, spat out) on the side he came from.
	facing = guard_facing()
	_apply_facing()
	_carry_held()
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
		var freed: Node3D = held
		release_held()
		_spit(freed)
		_let_go(rdef().freed_pause_s if where == "drag" else rdef().nest_release_pause_s)
		freed_him.emit(where)


## Lets go of him (the room is going, or a new life): he is free where he is.
func release_held() -> void:
	if held != null and is_instance_valid(held) and held.has_method("release_grab") and not _is_dead(held):
		held.call("release_grab")
	held = null
	wiggle = null


## Out of the jaws he is spat away from the hole (a little arc, no damage): the hole is never one step from the jaws that just let go of him.
func _spit(him: Node3D) -> void:
	if him == null or not is_instance_valid(him) or _is_dead(him) or not him.has_method("toss"):
		return
	him.call("toss", Vector2(guard_facing() * rdef().spit_speed_mps, rdef().spit_rise_mps))


func _let_go(pause: float) -> void:
	_guard_grace = rdef().guard_grace_s
	mode = Mode.REST
	_rest_t = pause
	_cooldown = maxf(_cooldown, rdef().bite_cooldown_s)
	velocity.x = 0.0


# --- Glue, the cup, the look behind (a2-6) ------------------------------------------------------------------------------

## A glue board holds it: it cannot move, attack or guard until the time is over. A jump in the making is off.
func hold_glued(seconds: float) -> void:
	if not alive or glued_left > 0.0:
		return
	glued_left = seconds
	glued_times += 1
	_hop = Hop.NONE
	velocity = Vector3.ZERO
	_end_look()
	if mode == Mode.TELEGRAPH or mode == Mode.LUNGE or mode == Mode.RECOVER or mode == Mode.FLIP:
		mode = Mode.CHASE


func is_glued() -> bool:
	return glued_left > 0.0


## Stuck fast: the time runs (and a blindness with it); what it holds may still wiggle out.
func _step_glued(delta: float) -> void:
	velocity.x = 0.0
	glued_left = maxf(glued_left - delta, 0.0)
	if mode == Mode.BLIND:
		blind_left = maxf(blind_left - delta, 0.0)
		if blind_left <= 0.0:
			mode = Mode.HOME
			_refresh_visual()
	elif held != null and _hold_ok():
		_poll_wiggle()
		_carry_held()
	_pose_mouth()


## He is stuck somewhere near and it knows: it comes for him, sight or no sight. Called every tick while that lasts.
func alert() -> void:
	if not can_notice():
		return
	_alert_t = 0.25
	if mode == Mode.HOME or mode == Mode.REST or mode == Mode.BAIT or mode == Mode.SNIFF:
		mode = Mode.CHASE
		_lost_t = 0.0


## Can something catch its attention now?
func can_notice() -> bool:
	return alive and enabled and rdef() != null and mode != Mode.BLIND and held == null and glued_left <= 0.0


func is_chasing() -> bool:
	return mode == Mode.CHASE or mode == Mode.TELEGRAPH or mode == Mode.LUNGE or mode == Mode.RECOVER


## He ducked into the cup out of its view: it sniffs about it for `seconds`, then goes home.
## `near` (metres, -1 = none): the cup is solid, so it sniffs on its own side, its nose coming this near and going back to `radius`, again and again; without it, it goes round.
func sniff_around(x: float, seconds: float, radius: float, speed: float, near: float = -1.0) -> void:
	mode = Mode.SNIFF
	_sniff_x = x
	_sniff_left = seconds
	_sniff_radius = radius
	_sniff_speed = speed
	_sniff_near = near
	_sniff_far = true
	_sniff_side = (-1.0 if _pos().x < x else 1.0) if near >= 0.0 else (1.0 if _pos().x < x else -1.0)
	velocity.x = 0.0


## It saw him duck in: the jaws open (the telegraph), it closes in and flips the cup (cup.flip()).
func flip_after(cup: Node3D, seconds: float) -> void:
	_cup = cup
	mode = Mode.FLIP
	_t = seconds
	_tele_total = seconds
	_hop = Hop.NONE
	var toward: float = signf(_ppos(cup).x - _pos().x)
	if toward != 0.0:
		facing = toward
	_apply_facing()
	telegraphed.emit(false)


func _step_sniff(delta: float, him: Node3D) -> void:
	_mouth_toward(rdef().mouth_rest_deg, delta, 120.0)
	if him != null and sees(him):
		mode = Mode.CHASE
		_lost_t = 0.0
		return
	_sniff_left -= delta
	if _sniff_left <= 0.0:
		mode = Mode.HOME
		return
	var reach: float = _sniff_radius if _sniff_near < 0.0 or _sniff_far else _sniff_near
	var aim: float = clampf(_sniff_x + _sniff_side * (reach + half_length()), leash_left, leash_right)
	var dx: float = aim - _pos().x
	if absf(dx) <= ARRIVE_M:
		if _sniff_near < 0.0:
			_sniff_side = -_sniff_side
		else:
			_sniff_far = not _sniff_far
		return
	velocity.x = signf(dx) * _sniff_speed
	facing = signf(dx)
	_apply_facing()


func _step_flip(delta: float) -> void:
	if _cup == null or not is_instance_valid(_cup) or not bool(_cup.call("is_hiding")):
		mode = Mode.CHASE
		_lost_t = 0.0
		_cup = null
		return
	mouth_deg = lerpf(rdef().mouth_rest_deg, rdef().mouth_open_deg, 1.0 - clampf(_t / maxf(_tele_total, 0.01), 0.0, 1.0))
	# Its nose comes to the cup within the telegraph.
	var speed: float = maxf(absf(_ppos(_cup).x - _pos().x) - half_length(), 0.0) / maxf(_t, delta)
	var next_x: float = _pos().x + facing * speed * delta
	if next_x <= leash_right and next_x >= leash_left:
		velocity.x = facing * speed
	_t -= delta
	if _t > 0.0:
		return
	_cup.call("flip")
	_cup = null
	mode = Mode.HOME
	_cooldown = maxf(_cooldown, rdef().bite_cooldown_s)


func _next_look_wait() -> float:
	return _look_rng.randf_range(rdef().look_behind_min_s, maxf(rdef().look_behind_max_s, rdef().look_behind_min_s)) if rdef() != null else 0.0


## Its head is ahead again and the next check is a new wait away.
func _end_look() -> void:
	if looking_back or head_turn > 0.0 or _look_wait <= 0.0:
		_look_wait = _next_look_wait()
	looking_back = false
	head_turn = 0.0
	_look_left = 0.0


## At home: wait, turn the head (the telegraph), look back, turn ahead again.
func _step_look(delta: float) -> void:
	if looking_back:
		_look_left -= delta
		if _look_left <= 0.0:
			_end_look()
		return
	if head_turn <= 0.0:
		_look_wait -= delta
		if _look_wait > 0.0:
			return
	head_turn = minf(head_turn + delta / maxf(rdef().look_turn_s, 0.01), 1.0)
	if head_turn >= 1.0:
		looking_back = true
		_look_left = rdef().look_behind_s


# --- Death (a2-4) -------------------------------------------------------------------------------------------------------

## The table decides (rat x trap and rat x heavy object kill it); the attack is remembered for the picture of the body.
func receive_attack(attack: String, hit_dir: float = 1.0, params: Dictionary = {}) -> Dictionary:
	if alive:
		_last_attack = attack
		_hit_dir = hit_dir
	return super(attack, hit_dir, params)


func _die(tip_over: bool, hit_dir: float) -> void:
	release_held() # a rat that dies with him in its jaws lets him go where he is
	_hop = Hop.NONE
	mode = Mode.REST
	bait_trap = null
	super(tip_over, hit_dir)
	_make_remains()


## It stays where it is (the body is a prop now): no vanishing.
func _play_death(_tip_over: bool, _hit_dir: float) -> bool:
	return true


## "trap": the jaw crushed. Otherwise (the heavy object) the body flattened.
func _make_remains() -> void:
	if rdef() == null or corpse != null:
		return
	death_cause = "trap" if _last_attack == ReactionTableScript.ATTACK_TRAP else "crush"
	var d: DefScript = rdef()
	var c: float = _scale_m()
	var trapped: bool = death_cause == "trap"
	var g: Resource = d.gore
	var length: float = (d.corpse_trap_length_cm if trapped else d.corpse_crush_length_cm) * c
	var height: float = (d.corpse_trap_height_cm if trapped else d.corpse_crush_height_cm) * c
	corpse = StaticBody3D.new()
	corpse.name = "Corpse"
	corpse.collision_layer = Layers.WORLD
	corpse.collision_mask = 0
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length, height, d.depth_cm * c)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, height * 0.5, 0.0)
	corpse.add_child(shape_node)
	add_child(corpse)
	# The picture: its teeth are out (they fly), the jaw crushed or the body flat, the mouth shut.
	mouth_deg = 0.0
	_snap = Snap.NONE
	if _head != null:
		_head.rotation.z = 0.0
	if _eyes_sauce != null:
		_eyes_sauce.visible = false
	for jaw: Node3D in [_upper, _lower]:
		if jaw == null:
			continue
		for part: Node in jaw.get_children():
			if String(part.name).begins_with("Incisor") or String(part.name).begins_with("Tooth"):
				(part as Node3D).visible = false
	_pose_mouth()
	if g != null and _flip != null:
		if trapped:
			_flip.scale.y = float(g.get("trap_lie_scale_y"))
			for jaw: Node3D in [_upper, _lower]:
				if jaw != null:
					jaw.scale.x = float(g.get("crushed_jaw_scale"))
			if _head != null:
				_head.rotation.z = -deg_to_rad(float(g.get("crushed_head_droop_deg")))
		else:
			var flat: Vector3 = g.get("flatten_scale")
			_flip.scale = Vector3(signf(_flip.scale.x) * flat.x, flat.y, flat.z)
	if g != null:
		var mouth: Vector3 = Vector3(facing * (half_length() - jaw_length() * 0.5), d.mouth_height_cm * c, 0.0)
		var tooth: Vector3 = Vector3(d.incisor_width_cm * c, d.incisor_length_cm * c, d.depth_cm * c * 0.16)
		var dir: float = facing if trapped else (signf(_hit_dir) if _hit_dir != 0.0 else facing)
		gore = RatGoreScript.burst(self, g as GoreDefScript, mouth, mouth.y, dir, death_cause, hash([rng.seed, "death"]), c, tooth, d.tooth_color)
		if gore != null:
			gore.call("set_enabled", enabled)


## Takes the body and the gore away and puts the picture back (a reset, a test).
func _clear_remains() -> void:
	for node: Node in [corpse, gore]:
		if node != null and is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	corpse = null
	gore = null
	if _flip != null:
		_flip.scale = Vector3(1.0 if facing >= 0.0 else -1.0, 1.0, 1.0)
	for jaw: Node3D in [_upper, _lower]:
		if jaw == null:
			continue
		jaw.scale = Vector3.ONE
		for part: Node in jaw.get_children():
			(part as Node3D).visible = true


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
		mode = Mode.HOME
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


# --- Jumps (a2-5: a real rat's, everywhere in the loft) ---------------------------------------------------------------

## The air time of an arc that peaks `apex` over the takeoff and lands `rise` above it, under gravity g.
static func air_time(apex: float, rise: float, g: float) -> float:
	return sqrt(2.0 * apex / g) + sqrt(maxf(2.0 * (apex - rise), 0.0) / g)


## The arc of a jump from one feet position to another: {"ok", "apex" (over the takeoff), "time", "vy" (up at the takeoff), "vx"}. It peaks the data's
## clearance over the higher end; a long jump goes higher (never faster than hop_air_speed_max_mps); nothing above the jump height is "ok".
func hop_plan(from: Vector3, to: Vector3) -> Dictionary:
	var d: DefScript = rdef()
	var g: float = d.hop_gravity_mps2
	var rise: float = to.y - from.y
	var dx: float = to.x - from.x
	var most: float = jump_height()
	var apex: float = maxf(rise, 0.0) + d.hop_clear_cm * _scale_m()
	if apex > most + EPS * 0.1:
		return {"ok": false}
	var time: float = air_time(apex, rise, g)
	if absf(dx) / time > d.hop_air_speed_max_mps:
		var need: float = absf(dx) / d.hop_air_speed_max_mps
		if air_time(most, rise, g) < need:
			return {"ok": false}
		var low: float = apex
		var high: float = most
		for i: int in 32:
			var mid: float = 0.5 * (low + high)
			if air_time(mid, rise, g) < need:
				low = mid
			else:
				high = mid
		apex = high
		time = air_time(apex, rise, g)
	return {"ok": true, "apex": apex, "time": time, "vy": sqrt(2.0 * g * apex), "vx": dx / time}


## Can it land with its middle at x and its feet at y: on a place of the route within its leash, which the fire does not keep it off?
func can_land(x: float, y: float) -> bool:
	if x < leash_left - 0.001 or x > leash_right + 0.001:
		return false
	for s: HopRouteScript.Surface in _route():
		if absf(s.top - y) <= EPS and x >= s.left - 0.001 and x <= s.right + 0.001:
			return true
	return false


## Starts a jump (the crouch first) to `to`. False when it cannot: resting from the last one, a place it cannot land on, or a rise or a run beyond a rat's.
func _try_hop(to: Vector3) -> bool:
	if _hop_cd > 0.0 or _hop != Hop.NONE:
		return false
	var plan: Dictionary = hop_plan(_pos(), to)
	if not bool(plan["ok"]) or not can_land(to.x, to.y):
		return false
	_hop = Hop.CROUCH
	_hop_t = rdef().hop_crouch_s
	_hop_to = to
	velocity.x = 0.0
	return true


func _step_crouch(delta: float) -> void:
	_hop_t -= delta
	_pose_hop()
	if _hop_t > 0.0:
		return
	var plan: Dictionary = hop_plan(_pos(), _hop_to)
	if not bool(plan["ok"]):
		_hop = Hop.NONE # blindness, a push or the like moved it out of reach: no jump
		return
	_hop = Hop.AIR
	_hop_t = 0.0
	_hop_from = _pos()
	_hop_time = float(plan["time"])
	_hop_vx = float(plan["vx"])
	_hop_vy = float(plan["vy"])
	velocity = Vector3.ZERO


## In the air it is carried along the arc itself: x at its speed, y under gravity (the physics has no say until it lands).
func _step_air(delta: float) -> void:
	_hop_t = minf(_hop_t + delta, _hop_time)
	var g: float = rdef().hop_gravity_mps2
	var at: Vector3 = Vector3(_hop_from.x + _hop_vx * _hop_t, _hop_from.y + _hop_vy * _hop_t - 0.5 * g * _hop_t * _hop_t, _hop_from.z)
	if _hop_t >= _hop_time:
		at = _hop_to
	_set_pos(at)
	velocity = Vector3.ZERO
	if _hop_t >= _hop_time:
		_hop = Hop.NONE
		_hop_cd = rdef().hop_rest_s
	_pose_hop()


func is_hopping() -> bool:
	return _hop != Hop.NONE


## How squashed it is in the crouch (1 = not at all, the def's hop_squash at the end of the crouch) and how far its nose is tilted in the air (radians, up is
## positive): the picture of a jump, a crouch to telegraph it and a visible arc (a picture only).
func hop_squash_now() -> float:
	if _hop != Hop.CROUCH or rdef() == null:
		return 1.0
	return lerpf(1.0, rdef().hop_squash, clampf(1.0 - _hop_t / maxf(rdef().hop_crouch_s, 0.01), 0.0, 1.0))


func hop_pitch_now() -> float:
	if _hop != Hop.AIR or rdef() == null:
		return 0.0
	var vy: float = _hop_vy - rdef().hop_gravity_mps2 * _hop_t
	var speed: float = sqrt(vy * vy + _hop_vx * _hop_vx)
	return deg_to_rad(rdef().hop_pitch_deg) * (vy / speed if speed > 0.0001 else 0.0)


func _pose_hop() -> void:
	if _flip == null or corpse != null or not alive:
		return
	_flip.scale.y = hop_squash_now()
	_flip.rotation.z = hop_pitch_now() * (1.0 if facing >= 0.0 else -1.0)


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
		_head.rotation.y = PI * head_turn
		_head.position.y = _head_y + (rdef().look_lift_cm * _scale_m() * head_turn if rdef() != null else 0.0)
		if _eyes_sauce != null:
			_eyes_sauce.visible = mode == Mode.BLIND
	if _upper != null:
		_upper.rotation.z = deg_to_rad(mouth_deg * 0.5)
	if _lower != null:
		_lower.rotation.z = -deg_to_rad(mouth_deg * 0.5)
	_apply_facing()
	_pose_hop()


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
	_head_y = mouth_y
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
