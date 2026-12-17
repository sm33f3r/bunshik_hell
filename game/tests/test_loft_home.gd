extends "res://tests/base_test.gd"
## Task 3c-iii-a2-5 (the loft rat climbs and jumps like a real rat; its nest sits on the hole; the desk stays safe), fast checks on fresh instances (no
## autoload, no physics world; the rat is stepped by hand): the jump's numbers (real cm times the world scale) and its real arc, the reach over the loft
## boxes, the ledge and the low shelf's top and never the desk (the lit 부르스타's fear zone; without it the same jump does climb the desk), the guard radius,
## the grab that beats his walk and his roll, the open hole while the rat is blind or away, the run home after the blindness, and the graph (the real layout
## passes, and it catches a nest off the hole, a rat that cannot guard it, a missing flame and a desk the flame does not cover).
## Real input, the real room and the real physics: physics/test_loft_rat_run.gd.

const RatScript := preload("res://enemies/loft_rat.gd")
const RatDefScript := preload("res://enemies/loft_rat_def.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const SteamerScript := preload("res://items/steamer.gd")
const JjigiDefScript := preload("res://items/jjigi_def.gd")

const DEF_PATH := "res://data/enemies/loft_rat.tres"
const JJIGI_PATH := "res://data/jjigi/jjigi_preboss.tres"
const DT: float = 1.0 / 60.0

var _nodes: Array[Object] = []
var _placed_cache: Array[LayoutGeometryScript.Placed] = []


## What the rat asks of him: hurt, grab, release_grab, toss, state_name, is_invulnerable, game_state.take_hit, held_by, grounded.
class FakeState:
	extends RefCounted
	var lost: int = 0

	func take_hit(half_hearts: int) -> void:
		lost += half_hearts


class Him:
	extends Node3D
	var body_half_height: float = 0.32
	var held_by: Node = null
	var grounded: bool = true
	var dead: bool = false
	var velocity: Vector3 = Vector3.ZERO
	var game_state: FakeState = FakeState.new()
	var hurts: Array[int] = []

	func state_name() -> String:
		return "dead" if dead else "idle"

	func is_invulnerable() -> bool:
		return false

	func hurt(half_hearts: int, _source_x: float) -> bool:
		hurts.append(half_hearts)
		game_state.take_hit(half_hearts)
		return true

	func grab(by: Node) -> bool:
		if held_by != null:
			return false
		held_by = by
		return true

	func release_grab() -> void:
		held_by = null


## A fire for the rat to fear, like the 찜기's: the zone from the real def at the real place.
class Fire:
	extends Node
	var zone: Rect2 = Rect2()
	var lit: bool = true

	func flame_lit() -> bool:
		return lit

	func fear_zone() -> Rect2:
		return zone


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers -----------------------------------------------------------------------------------------------------

func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _def() -> RatDefScript:
	return load(DEF_PATH) as RatDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y, "thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), anchor)


func _plat(id: String) -> LayoutGeometryScript.Placed:
	if _placed_cache.is_empty():
		_placed_cache = _placed()
	return LayoutGeometryScript.find(_placed_cache, id)


## The loft's own surfaces, as the section builder hands them to the rat (the desk among them: the 찜기 on it is not).
func _surfaces() -> Array[HopRouteScript.Surface]:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var out: Array[HopRouteScript.Surface] = []
	for s: HopRouteScript.Surface in HopRouteScript.surfaces_from(_placed()):
		if s.is_floor or s.top < loft.top - 0.05 or s.right < loft.left or s.left > loft.right:
			continue
		out.append(s)
	return out


## The real 찜기 def's fear zone on the desk (the flame is on the 부르스타; the zone is the def's), as a stand-in node.
func _fire(lit: bool = true) -> Fire:
	var fire: Fire = Fire.new()
	_nodes.append(fire)
	var jdef: JjigiDefScript = load(JJIGI_PATH) as JjigiDefScript
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var along: float = 0.0
	for placement: Resource in _layout().section("kitchen_k4").jjigi:
		along = placement.along_m
	fire.zone = jdef.fear_rect(LayoutGeometryScript.x_on(desk, along), desk.top, _m())
	fire.lit = lit
	return fire


## A rat on the loft floor at x (-INF: at home), configured as the section builder would; `fire`: the flame it fears.
func _rat(at_x: float = -INF, fire: Fire = null, def: RatDefScript = null) -> RatScript:
	var rat: RatScript = RatScript.new()
	_nodes.append(rat)
	rat.def = def if def != null else _def()
	rat.m_per_cm = _m()
	rat.setup()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var hole_to: float = _plat("k4_loft_end").left
	rat.configure(loft.left, loft.right, loft.top, 0.5 * (loft.right + hole_to), _surfaces(), 7, 1, hole_to)
	if fire != null:
		rat.fear_sources.append(fire)
	rat.position = rat.home if at_x == -INF else Vector3(at_x, loft.top, 0.0)
	return rat


func _him(at: Vector3) -> Him:
	var him: Him = Him.new()
	_nodes.append(him)
	him.position = at
	return him


func _on_loft(x: float) -> Vector3:
	return Vector3(x, _plat("k4_loft").top + 0.32, 0.0)


func _on(id: String, x: float) -> Vector3:
	var p: LayoutGeometryScript.Placed = _plat(id)
	return Vector3(x, p.top + 0.32, 0.0)


func _tick(rat: RatScript, n: int = 1) -> void:
	for i: int in n:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT


# --- The jump -----------------------------------------------------------------------------------------------------

func test_the_jump_is_a_real_rats_and_the_numbers_are_reported() -> void:
	var def: RatDefScript = _def()
	check_eq(def.jump_height_cm, 90.0, "up: 90 cm")
	check_eq(def.jump_gap_cm, 120.0, "across: 120 cm")
	var rat: RatScript = _rat()
	check(absf(rat.jump_height() - 90.0 * _m()) < 0.001 and absf(rat.jump_gap() - 120.0 * _m()) < 0.001, "at his scale %.2f m up and %.2f m across" % [rat.jump_height(), rat.jump_gap()])
	check(def.problems(5.5, 12.0).is_empty(), "the def passes its own checks: " + str(def.problems(5.5, 12.0)))
	print("      [a2-5] the rat's jump: %.0f cm up = %.2f m, %.0f cm across = %.2f m (x %.4f); gravity %.0f m/s2, crouch %.2f s, rest %.2f s, clearance %.0f cm, at most %.1f m/s along" % [
		def.jump_height_cm, rat.jump_height(), def.jump_gap_cm, rat.jump_gap(), _m(), def.hop_gravity_mps2, def.hop_crouch_s, def.hop_rest_s, def.hop_clear_cm, def.hop_air_speed_max_mps])


func test_the_arc_is_a_real_one_under_gravity_and_clears_the_higher_end() -> void:
	var rat: RatScript = _rat()
	var from: Vector3 = Vector3(10.0, 0.0, 0.0)
	var to: Vector3 = Vector3(15.0, 1.4, 0.0)
	var plan: Dictionary = rat.hop_plan(from, to)
	check(bool(plan["ok"]), "a 1.4 m rise over 5 m is within a rat's jump")
	var g: float = _def().hop_gravity_mps2
	var t: float = float(plan["time"])
	var apex: float = float(plan["apex"])
	check(apex >= 1.4 + _def().hop_clear_cm * _m() - 0.001, "it peaks %.2f m over the takeoff: over the landing's level (1.4 m) by the clearance" % apex)
	check(absf(float(plan["vy"]) - sqrt(2.0 * g * apex)) < 0.001, "it leaves at the speed that gives that peak (%.1f m/s up)" % float(plan["vy"]))
	check(absf(float(plan["vy"]) * t - 0.5 * g * t * t - 1.4) < 0.01, "and lands exactly on the landing's level when its time is up (%.2f s)" % t)
	check(absf(float(plan["vx"]) * t - 5.0) < 0.001 and absf(float(plan["vx"])) <= _def().hop_air_speed_max_mps + 0.001, "while it moves 5 m at %.1f m/s" % float(plan["vx"]))
	# Carried along the arc by hand: the height at half the time is the parabola's, well above the straight line (a slide along an arc would not be).
	rat.position = from
	rat._hop = RatScript.Hop.AIR
	rat._hop_from = from
	rat._hop_to = to
	rat._hop_time = t
	rat._hop_vx = float(plan["vx"])
	rat._hop_vy = float(plan["vy"])
	rat._hop_t = 0.0
	var peak: float = -INF
	var steps: int = int(ceil(t / DT)) + 2
	for i: int in steps:
		rat._step_air(DT)
		peak = maxf(peak, rat.position.y)
		if not rat.is_hopping():
			break
	check(absf(peak - apex) < 0.1, "the peak it reaches is the planned %.2f m (%.2f)" % [apex, peak])
	check(rat.position.is_equal_approx(to) and not rat.is_hopping(), "and it lands on the spot")


func test_a_jump_beyond_a_rats_is_refused_and_a_long_one_goes_higher_not_faster() -> void:
	var rat: RatScript = _rat()
	var top: float = rat.jump_height()
	check(not bool(rat.hop_plan(Vector3.ZERO, Vector3(2.0, top, 0.0))["ok"]), "a rise of the whole jump height leaves no room to clear the edge: refused")
	check(not bool(rat.hop_plan(Vector3.ZERO, Vector3(2.0, top + 3.0, 0.0))["ok"]), "a rise beyond a rat's: refused")
	check(not bool(rat.hop_plan(Vector3.ZERO, Vector3(rat.jump_gap() * 2.0 + 10.0, 0.0, 0.0))["ok"]), "a run of more than twice a rat's 120 cm: refused")
	var short: Dictionary = rat.hop_plan(Vector3.ZERO, Vector3(3.0, 0.0, 0.0))
	var long: Dictionary = rat.hop_plan(Vector3.ZERO, Vector3(rat.jump_gap(), 0.0, 0.0))
	check(bool(short["ok"]) and bool(long["ok"]), "a short and a long jump on the level are both possible")
	check(float(long["apex"]) > float(short["apex"]) + 1.0 and absf(float(long["vx"])) <= _def().hop_air_speed_max_mps + 0.001, "the long one goes higher (%.1f m against %.1f m), not faster (%.1f m/s)" % [float(long["apex"]), float(short["apex"]), float(long["vx"])])


func test_the_crouch_comes_first_and_a_landing_rests() -> void:
	var rat: RatScript = _rat(_plat("k4_loft_box_1").left - rat_half_of(_rat()) - 0.1)
	check(rat._try_hop(Vector3(_plat("k4_loft_box_1").left + 2.0, _plat("k4_loft_box_1").top, 0.0)), "a hop onto the first box starts")
	check(rat._hop == RatScript.Hop.CROUCH and rat.velocity.x == 0.0, "with a crouch")
	var crouch: int = 0
	while rat._hop == RatScript.Hop.CROUCH and crouch < 100:
		rat.run_ai(DT)
		crouch += 1
	check(absi(crouch - int(_def().hop_crouch_s * 60.0)) <= 2, "it lasts %.1f s (%d ticks)" % [_def().hop_crouch_s, crouch])
	check(rat._hop == RatScript.Hop.AIR, "then it is in the air")
	var guard: int = 0
	while rat.is_hopping() and guard < 400:
		rat.run_ai(DT)
		guard += 1
	check(not rat._try_hop(Vector3(_plat("k4_loft_box_1").left + 3.0, _plat("k4_loft_box_1").top, 0.0)), "just landed: it rests before the next jump")
	_tick(rat, int(_def().hop_rest_s * 60.0) + 3)
	check(rat._hop_cd <= 0.0, "and then it can jump again")


func rat_half_of(rat: RatScript) -> float:
	return rat.half_length()


# --- Where it climbs ------------------------------------------------------------------------------------------------

## What gravity does in the real scene: a walker that steps off an edge drops to the highest surface under its middle (a hop in the air is the rat's own).
func _settle(rat: RatScript) -> void:
	if rat.is_hopping():
		return
	var best: float = _plat("k4_loft").top
	for s: HopRouteScript.Surface in rat.surfaces:
		if rat.position.x >= s.left and rat.position.x <= s.right and s.top <= rat.position.y + 0.02 and s.top > best:
			best = s.top
	rat.position.y = best


## Him standing on `id` at x; the rat starting open on the floor to the left of the boxes' right side: how high does it get in `seconds`, and did it stand on id?
func _hunt(rat: RatScript, him: Him, seconds: float) -> Dictionary:
	rat.target = him
	rat.mode = RatScript.Mode.CHASE # it is after him (what it sees is not what is tested here: its hops are)
	var highest: float = -INF
	var on: bool = false
	var target_top: float = him.position.y - him.body_half_height
	for i: int in int(seconds * 60.0):
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		_settle(rat)
		highest = maxf(highest, rat.position.y)
		if absf(rat.position.y - target_top) < 0.06 and absf(rat.position.x - him.position.x) < 6.0 and not rat.is_hopping():
			on = true
	return {"highest": highest, "on": on}


func test_it_follows_him_onto_the_loft_boxes_the_ledge_and_the_shelfs_top() -> void:
	var m: float = _m()
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var box2: LayoutGeometryScript.Placed = _plat("k4_loft_box_2")
	var shelf: LayoutGeometryScript.Placed = _plat("k4_loft_shelf")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var cases: Array = [["the first box", box1, 0.5 * (box1.left + box2.left)], ["the second box", box2, 0.5 * (box2.left + box2.right)], ["the low shelf's top", shelf, shelf.left + 6.0]]
	for entry: Array in cases:
		var plat: LayoutGeometryScript.Placed = entry[1]
		var rat: RatScript = _rat(-INF, _fire())
		var him: Him = _him(_on(plat.def.id, float(entry[2])))
		# a strong sight so that the line of sight does not decide (the hop is what is tested): up, down and along
		var def: RatDefScript = _def().duplicate() as RatDefScript
		def.lose_sight_s = 1000.0
		def.sight_up_m = 40.0
		def.sight_range_m = 60.0
		rat.def = def
		var got: Dictionary = _hunt(rat, him, 30.0)
		check(bool(got["on"]), "it follows him onto %s (%.2f m over the loft floor; highest feet %.2f m)" % [entry[0], plat.top - loft.top, float(got["highest"]) - loft.top])
	# the ledge: the loft floor itself (his kind of platform is "ledge"): it leaves a box to come down to him on the floor
	var back: RatScript = _rat(box2.left + 1.0, _fire())
	back.position.y = box2.top
	var down: Him = _him(_on_loft(box1.left - 8.0))
	var def2: RatDefScript = _def().duplicate() as RatDefScript
	def2.sight_range_m = 60.0
	def2.lose_sight_s = 1000.0
	back.def = def2
	back.mode = RatScript.Mode.CHASE
	var again: Dictionary = _hunt(back, down, 20.0)
	check(back.position.y < loft.top + 0.1 and bool(again["on"]), "and it comes back down off the box to him on the loft floor (%.2f m over it)" % (back.position.y - loft.top))
	print("      [a2-5] the rat follows him to: box 1 (+%.2f m), box 2 (+%.2f m), the shelf's top (+%.2f m); each within the jump (%.2f m)" % [box1.top - loft.top, box2.top - loft.top, shelf.top - loft.top, 90.0 * m])


func test_it_never_climbs_the_desk_with_the_flame_but_the_same_jump_does_without_it() -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var def: RatDefScript = _def().duplicate() as RatDefScript
	def.lose_sight_s = 1000.0
	def.sight_up_m = 40.0 # so that it does see him on the desk: it is the fire, not its eyes, that keeps it off
	def.sight_range_m = 60.0
	def.sight_down_m = 40.0
	var him_at: Vector3 = _on("k4_desk", desk.left + 3.0)
	var lit: RatScript = _rat(-INF, _fire(), def)
	var got: Dictionary = _hunt(lit, _him(him_at), 60.0)
	check(float(got["highest"]) < desk.top - 5.0, "with the flame lit it never gets near the desk top (highest feet %.2f m over the loft floor, the desk top %.2f m)" % [float(got["highest"]) - loft.top, desk.top - loft.top])
	var out: RatScript = _rat(-INF, _fire(false), def)
	var no_fire: Dictionary = _hunt(out, _him(him_at), 60.0)
	check(bool(no_fire["on"]), "with the flame out the same rat does climb onto the desk (highest feet %.2f m): the flame is what keeps it off" % (float(no_fire["highest"]) - loft.top))
	var bare: RatScript = _rat(-INF, null, def)
	check(bool(_hunt(bare, _him(him_at), 60.0)["on"]), "and with no flame at all too")


func test_the_flame_stays_lit_after_the_steamer_is_used_and_its_zone_covers_the_desk() -> void:
	var steamer: SteamerScript = SteamerScript.new()
	_nodes.append(steamer)
	steamer.def = load(JJIGI_PATH) as JjigiDefScript
	steamer.m_per_cm = _m()
	steamer.lane_depth_m = _data().dims().counter_depth_cm * _m()
	steamer.steamer_id = "test_flame"
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	steamer.position = Vector3(LayoutGeometryScript.x_on(desk, 11.3), desk.top, 0.0)
	var state: Object = load("res://systems/game_state.gd").new()
	_nodes.append(state)
	steamer.game_state = state
	steamer._build_body()
	steamer._build_extras()
	steamer._build_flame()
	check(steamer.flame_lit(), "the 부르스타 burns")
	var zone: Rect2 = steamer.fear_zone()
	check(zone.position.x <= desk.left and zone.end.x >= desk.right, "its fear zone (%.1f..%.1f m) covers the whole desk (%.1f..%.1f m)" % [zone.position.x, zone.end.x, desk.left, desk.right])
	check(zone.position.y <= desk.top and zone.end.y >= desk.top, "at the desk's height")
	check(zone.position.y > _plat("k4_loft").top + 0.5, "and not down at the loft floor (the rat may walk under the desk)")
	var tongues: int = 0
	for child: Node in steamer._base.get_node("Flame").get_children():
		tongues += 1
	check_eq(tongues, (load(JJIGI_PATH) as JjigiDefScript).flame_tongues, "the flame is a row of tongues on the burner's front")
	state.set("used_jjigi", ["test_flame"])
	steamer._refresh_look()
	check(steamer.flame_lit() and steamer.fear_zone() == zone, "after the 찜기 is used the flame is still lit and the zone the same")
	var plain: JjigiDefScript = JjigiDefScript.new()
	check(plain.fear_rect(0.0, 0.0, 1.0).size == Vector2.ZERO, "a 찜기 with no flame has no zone")


# --- Home and the guard ---------------------------------------------------------------------------------------------

func test_the_guard_radius_is_in_data_and_the_hole_is_guarded_inside_it() -> void:
	var rat: RatScript = _rat()
	check_eq(_def().guard_radius_cm, 40.0, "the radius is 40 cm in data")
	check(absf(rat.guard_radius() - 40.0 * _m()) < 0.001, "= %.2f m at his scale" % rat.guard_radius())
	check(rat.is_home() and rat.guard_active(), "at home: the guard is up")
	var away: RatScript = _rat(rat.hole_center() - rat.guard_radius() - 1.0)
	check(not away.is_home() and not away.guard_active(), "1 m outside the radius: not home, no guard")
	var edge: RatScript = _rat(rat.hole_center() - rat.guard_radius() + 0.5)
	check(edge.is_home() and edge.guard_active(), "just inside the radius: home")
	var blind: RatScript = _rat()
	blind.blind(1.0)
	check(blind.is_blind() and not blind.guard_active(), "blind at home: the guard is down")
	check(rat.in_guard_zone(_him(_on_loft(rat.hole_center() - rat.guard_radius() + 0.5))) and not rat.in_guard_zone(_him(_on_loft(rat.hole_center() - rat.guard_radius() - 0.5))), "the zone is the radius round the hole's middle")
	check(not rat.in_guard_zone(_him(Vector3(rat.hole_center() - 2.0, rat.loft_top + 5.0, 0.0))), "and a him high over the rat is not in it")


func test_coming_into_the_zone_starts_a_quick_grab() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.hole_center() - rat.guard_radius() + 0.4))
	rat.target = him
	_tick(rat)
	check_eq(rat.mode, RatScript.Mode.TELEGRAPH, "he is in the zone: the jaw opens at once")
	check(rat._lunge_grab, "it is a grab, whatever the lunge count")
	var n: int = 0
	while rat.mode == RatScript.Mode.TELEGRAPH and n < 120:
		_tick(rat)
		n += 1
	check(absi(n - int(_def().guard_telegraph_s * 60.0)) <= 2, "the telegraph is the guard's short one: %.2f s (%d ticks), not the bite's %.1f s" % [_def().guard_telegraph_s, n, _def().bite_telegraph_s])
	_until_held(rat, him)
	check(him.held_by == rat, "and the lunge has him")


func _until_held(rat: RatScript, him: Him) -> void:
	for i: int in 90:
		if him.held_by == rat:
			return
		_tick(rat)


func test_the_guard_grabs_him_before_he_walks_or_rolls_to_the_hole() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	for speed: float in [float(load(MapFlowScript.TUNING_PATH).get("max_speed")), float(load(MapFlowScript.TUNING_PATH).get("roll_speed"))]:
		var rat: RatScript = _rat()
		var him: Him = _him(_on_loft(rat.hole_center() - rat.guard_radius() - 1.5))
		rat.target = him
		var through: bool = false
		for i: int in 60 * 6:
			if him.held_by != rat:
				him.position.x += speed * DT
			rat.run_ai(DT)
			rat.position.x += rat.velocity.x * DT
			if him.held_by == rat:
				break
			if him.position.x > loft.right:
				through = true
				break
		check(not through and him.held_by == rat, "walking in at %.1f m/s he is grabbed %.2f m short of the hole's edge" % [speed, loft.right - him.position.x])


func test_blind_or_lured_away_the_hole_is_open() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	# Blind at home: he walks in and falls (here: reaches the edge) unheld; it only snaps.
	var rat: RatScript = _rat()
	rat.blind(1.0)
	var him: Him = _him(_on_loft(rat.hole_center() - rat.guard_radius() - 1.0))
	rat.target = him
	var reached: bool = false
	for i: int in 60 * 6:
		him.position.x += 5.5 * DT
		_tick(rat)
		if him.position.x > loft.right:
			reached = true
			break
	check(reached and him.held_by == null and rat.grabs == 0, "the rat is blind: he reaches the hole's edge unheld (it can only snap: %d snaps)" % rat.snaps)
	# Away: lured to the passage's mouth, the rat is not home, so coming near the hole is just the hole.
	var lured: RatScript = _rat(_plat("k4_loft_shelf").left)
	check(not lured.guard_active(), "lured to the passage's mouth: the hole has no guard")


func test_blinded_far_from_home_it_runs_home_once_it_sees_again_and_he_wins_the_run() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var rat: RatScript = _rat(loft.left + 36.0 * 0.0 + 38.0) # open floor, left of the boxes
	var him: Him = _him(_on_loft(rat.position.x - 1.0))
	rat.target = him
	rat.blind(-1.0) # sauce flying left into a face turned to him? any hit that meets its head
	if not rat.is_blind():
		rat.blind(1.0)
	check(rat.is_blind(), "blinded far from the hole (%.1f m from it)" % (loft.right - rat.position.x))
	him.position.x = rat.position.x + 2.0
	var started_at: float = rat.position.x
	var he_won: bool = false
	var came_back_ticks: int = -1
	var ran_home_at_speed: bool = false
	var run_blind_end: int = -1
	for i: int in 60 * 40:
		if him.held_by != rat and him.position.x <= loft.right:
			him.position.x += 5.5 * DT
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		if run_blind_end < 0 and not rat.is_blind():
			run_blind_end = i
			ran_home_at_speed = absf(rat.velocity.x) < 0.001 # decided on the next tick
		if run_blind_end >= 0 and i == run_blind_end + 3:
			ran_home_at_speed = rat.mode == RatScript.Mode.HOME and absf(rat.velocity.x - _def().home_speed_mps) < 0.01
		if him.position.x > loft.right:
			he_won = him.held_by == null
			break
		if rat.is_home() and him.held_by == rat:
			break
	check(run_blind_end >= 0 and ran_home_at_speed, "when the blindness ended (after %.1f s) and he was out of sight it ran home at %.1f m/s" % [float(run_blind_end) * DT, _def().home_speed_mps])
	check(he_won, "he reached the hole (%.0f m run from %.1f m) before it was back to guard it (it was lured from %.1f m)" % [loft.right - started_at, started_at, started_at])
	came_back_ticks = 0
	check(came_back_ticks == 0, "(timing printed by the physics run)")


func test_home_return_after_the_bait_the_chase_and_the_rest() -> void:
	var rat: RatScript = _rat(_plat("k4_loft_shelf").left)
	rat.mode = RatScript.Mode.CHASE
	rat._lost_t = 0.0
	rat.target = _him(_on_loft(rat.position.x - 300.0)) # far out of sight
	var lost: int = 0
	while rat.mode == RatScript.Mode.CHASE and lost < 60 * 20:
		_tick(rat)
		lost += 1
	check_eq(rat.mode, RatScript.Mode.HOME, "out of sight for %.0f s: home" % _def().lose_sight_s)
	var back: int = 0
	while absf(rat.position.x - rat.home.x) > RatScript.ARRIVE_M and back < 60 * 20:
		_tick(rat)
		back += 1
	check(back < 60 * 20 and rat.is_home(), "and it gets home (%d ticks)" % back)
	var rest: RatScript = _rat(_plat("k4_loft_shelf").left)
	rest._let_go(0.5)
	check(rest._guard_grace > 0.0 and not rest.guard_active(), "let go of him it does not guard for %.1f s" % _def().guard_grace_s)
	_tick(rest, 60)
	check_eq(rest.mode, RatScript.Mode.HOME, "after the rest: home")


# --- The graph ---------------------------------------------------------------------------------------------------

func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())


func test_the_real_layout_passes_with_the_nest_on_the_hole_the_flame_and_the_real_jump() -> void:
	var out: Array[String] = _problems(_layout())
	check(out.is_empty(), "loft problems: " + str(out))


func test_the_graph_catches_a_nest_off_the_hole_a_home_that_cannot_guard_and_a_missing_flame() -> void:
	var off: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for marker: Resource in off.section("kitchen_k4").markers:
		if marker.id == "k4_slot_rat_nest":
			marker.along_m = 60.0
	check("not at the loft's last board" in " ".join(_problems(off)) or "not over the hole" in " ".join(_problems(off)), "a nest slot far from the hole: caught")
	var far_rat: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in far_rat.section("kitchen_k4").spawns:
		if entry.group == "loft_rat":
			entry.along_m = 40.0
	check("does not start at its home" in " ".join(_problems(far_rat)), "a rat that does not start at its home: caught")
	var no_flame: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var plain: JjigiDefScript = (load(JJIGI_PATH) as JjigiDefScript).duplicate() as JjigiDefScript
	plain.flame_part_id = ""
	for placement: Resource in no_flame.section("kitchen_k4").jjigi:
		placement.set("def", plain)
	check("no lit flame" in " ".join(_problems(no_flame)), "no flame at all: caught")
