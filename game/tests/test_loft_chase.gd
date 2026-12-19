extends "res://tests/base_test.gd"
## Task 3c-iii-a2-8 (the loft rat really chases him), fast checks on fresh instances (no autoload, no physics world; the rat is stepped by hand): what he stands
## on never hides him from it, it does not wind up bites at the face of a box he stands on but hops up (and down) after him, it keeps him in sight across the
## whole loft once it hunts him and notices him only from afar, its sight and its choice of where to go reach every ledge of the loft but the desk, it hops onto
## the standing paper cup, its jump shows a crouch and an arc, and it goes home when it has really lost him.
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



## What gravity does in the real scene: a walker that steps off an edge drops to the highest surface under its middle (a hop in the air is the rat's own).
func _settle(rat: RatScript) -> void:
	if rat.is_hopping():
		return
	var best: float = _plat("k4_loft").top
	var all: Array[HopRouteScript.Surface] = rat.surfaces.duplicate()
	all.append_array(rat.cup_surfaces())
	for s: HopRouteScript.Surface in all:
		if rat.position.x >= s.left and rat.position.x <= s.right and s.top <= rat.position.y + 0.02 and s.top > best:
			best = s.top
	rat.position.y = best


## The rat hunting `him` (CHASE) for `seconds`: the highest it got, the modes it went through, and whether it stands on his ledge at the end.
func _hunt(rat: RatScript, him: Him, seconds: float) -> Dictionary:
	rat.target = him
	rat.mode = RatScript.Mode.CHASE
	var highest: float = -INF
	var modes: Dictionary = {}
	var hopped: bool = false
	var reached: bool = false
	var feet: float = him.position.y - him.body_half_height
	for i: int in int(seconds * 60.0):
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		_settle(rat)
		highest = maxf(highest, rat.position.y)
		modes[rat.mode] = true
		hopped = hopped or rat.is_hopping()
		reached = reached or (absf(rat.position.y - feet) < 0.06 and absf(rat.position.x - him.position.x) < 6.0 and not rat.is_hopping())
	return {"highest": highest, "modes": modes, "hopped": hopped, "on": reached}


func rat_half_of(rat: RatScript) -> float:
	return rat.half_length()


func _cup_at(x: float) -> Node3D:
	var cup: Node3D = (load("res://hazards/hiding_cup.tscn") as PackedScene).instantiate() as Node3D
	_nodes.append(cup)
	cup.set("m_per_cm", _m())
	cup.position = Vector3(x, _plat("k4_loft").top, 0.0)
	return cup



# --- What he stands on never hides him -----------------------------------------------------------------------------

func test_the_ledge_he_stands_on_is_never_a_wall_between_him_and_its_eyes() -> void:
	var rat: RatScript = _rat(_plat("k4_loft_box_1").left - 6.0)
	rat.mode = RatScript.Mode.CHASE
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var box2: LayoutGeometryScript.Placed = _plat("k4_loft_box_2")
	check(rat.sees(_him(_on("k4_loft_box_1", box1.left + 3.0))), "he stands in the middle of the first box, the rat on the floor 6 m before it: it sees him")
	check(rat.sees(_him(_on("k4_loft_box_2", 0.5 * (box2.left + box2.right)))), "on the second box: seen")
	var shelf: LayoutGeometryScript.Placed = _plat("k4_loft_shelf")
	var rat2: RatScript = _rat(shelf.left - 2.5)
	rat2.mode = RatScript.Mode.CHASE
	check(rat2.sees(_him(_on("k4_loft_shelf", shelf.left + 4.0))), "on the low shelf's top, the slab under him: seen from the floor before it")
	# What he does not stand on still is a wall (a box between it and him on the floor).
	var behind: Him = _him(_on_loft(box1.left - 3.0))
	var rat3: RatScript = _rat(box2.right + 4.0)
	rat3.mode = RatScript.Mode.CHASE
	check(not rat3.sees(behind), "he is on the floor behind the boxes, the rat on the other side: the boxes are a wall")
	# the loft's own slab is no way to see under the floorboards (the crawl passage)
	var below: Him = _him(Vector3(_plat("k4_loft").left + 3.0, _plat("k4_loft").top - 6.0, 0.0))
	var rat4: RatScript = _rat(_plat("k4_loft").left + 8.0)
	rat4.mode = RatScript.Mode.CHASE
	check(not rat4.sees(below), "under the floorboards (the crawl passage) he is not seen through the floor")


func test_the_window_reaches_up_to_the_desk_and_down_from_the_boxes() -> void:
	var def: RatDefScript = _def()
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	check(def.sight_up_m >= desk.top - loft.top and def.sight_down_m >= _plat("k4_loft_shelf").top - loft.top, "it sees as high as the desk (%.1f m) and as far down as the shelf's top is high (%.1f m)" % [def.sight_up_m, def.sight_down_m])
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var rat: RatScript = _rat(box1.left + 1.0)
	rat.position.y = box1.top
	rat.mode = RatScript.Mode.CHASE
	check(rat.sees(_him(_on_loft(box1.left - 7.0))), "up on a box it sees him on the floor (%.1f m under it)" % (box1.top - _plat("k4_loft").top))


func test_it_notices_him_only_from_afar_and_keeps_him_across_the_whole_loft_once_it_hunts() -> void:
	var def: RatDefScript = _def()
	var rat: RatScript = _rat(_plat("k4_loft_box_1").left)
	rat.surfaces = [] as Array[HopRouteScript.Surface] # (no walls: only the ranges are tested here)
	var far: Him = _him(_on_loft(rat.position.x + def.sight_range_m + 1.0))
	check(not rat.sees(far), "at home it does not notice him %.0f m away (its notice range is %.0f m)" % [def.sight_range_m + 1.0, def.sight_range_m])
	rat.mode = RatScript.Mode.CHASE
	var very_far: Him = _him(_on_loft(rat.position.x + def.chase_range_m - 1.0))
	check(rat.sees(far) and rat.sees(very_far), "hunting him it keeps him in sight %.0f m away (its hunting range is %.0f m)" % [def.chase_range_m - 1.0, def.chase_range_m])
	check(def.chase_range_m >= _plat("k4_loft").right - _plat("k4_loft").left, "its hunting range covers the whole loft (%.1f m of it)" % (_plat("k4_loft").right - _plat("k4_loft").left))
	var beyond: Him = _him(_on_loft(rat.position.x + def.chase_range_m + 1.0))
	check(not rat.sees(beyond), "and no further")


# --- Where it goes: every ledge but the desk -------------------------------------------------------------------------------

func test_its_choice_of_where_to_go_reaches_every_ledge_of_the_loft_but_the_desk() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var cup: Node3D = _cup_at(_plat("k4_loft_box_2").right + 2.5)
	var cases: Array = [
		["the first box", _plat("k4_loft_box_1"), 0.5 * (_plat("k4_loft_box_1").left + _plat("k4_loft_box_2").left)],
		["the second box", _plat("k4_loft_box_2"), 0.5 * (_plat("k4_loft_box_2").left + _plat("k4_loft_box_2").right)],
		["the low shelf's top", _plat("k4_loft_shelf"), _plat("k4_loft_shelf").left + 5.0],
	]
	for entry: Array in cases:
		var ledge: LayoutGeometryScript.Placed = entry[1]
		var rat: RatScript = _rat(_plat("k4_loft_box_1").left - 8.0, _fire())
		rat.known_cups.append(cup)
		var him: Him = _him(_on(ledge.def.id, float(entry[2])))
		rat.target = him
		var route: Array[HopRouteScript.Surface] = rat._route()
		var goal: int = HopRouteScript.index_under(route, him.position.x, him.position.y - him.body_half_height, him.body_half_height)
		check(goal >= 0 and absf(route[goal].top - ledge.top) < 0.05, "%s: it picks that ledge as where to go (surface top %.2f, the ledge %.2f)" % [entry[0], route[goal].top - loft.top if goal >= 0 else NAN, ledge.top - loft.top])
		var mine: int = HopRouteScript.index_under(route, rat.position.x, rat.position.y, rat.half_length())
		check(mine >= 0 and mine != goal and HopRouteScript.next_step(route, mine, rat.position.x, goal, rat.body_size(), rat.jump_height(), maxf(rat.jump_gap() - rat.body_size().x, 0.0)) != null, "%s: and there is a way up from where it stands" % entry[0])
	# the cup
	var rat_c: RatScript = _rat(cup.position.x + 5.0, _fire())
	rat_c.known_cups.append(cup)
	var on_cup: Him = _him(Vector3(cup.position.x, cup.position.y + float(cup.call("cup_height")) + 0.32, 0.0))
	rat_c.target = on_cup
	rat_c.mode = RatScript.Mode.CHASE
	check(rat_c.sees(on_cup), "he stands on the cup: seen")
	var route_c: Array[HopRouteScript.Surface] = rat_c._route()
	var goal_c: int = HopRouteScript.index_under(route_c, on_cup.position.x, on_cup.position.y - on_cup.body_half_height, on_cup.body_half_height)
	check(goal_c >= 0 and absf(route_c[goal_c].top - (cup.position.y + float(cup.call("cup_height")))) < 0.05, "the cup is a place to go to")
	# the desk: it sees him there and does not go
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var rat_d: RatScript = _rat(desk.right + 3.0, _fire())
	var on_desk: Him = _him(_on("k4_desk", desk.left + 5.0))
	rat_d.target = on_desk
	rat_d.mode = RatScript.Mode.CHASE
	check(rat_d.sees(on_desk), "he is on the desk: it sees him")
	var route_d: Array[HopRouteScript.Surface] = rat_d._route()
	for s: HopRouteScript.Surface in route_d:
		check(absf(s.top - desk.top) > 0.05, "the desk is no place it can go (the flame)")


func test_it_hops_up_after_him_onto_each_box_the_cup_and_the_shelf_and_down_again() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var cup: Node3D = _cup_at(_plat("k4_loft_box_2").right + 2.5)
	var cases: Array = [
		["the first box", "k4_loft_box_1", 0.5 * (_plat("k4_loft_box_1").left + _plat("k4_loft_box_2").left), _plat("k4_loft_box_1").left - 9.0],
		["the second box", "k4_loft_box_2", 0.5 * (_plat("k4_loft_box_2").left + _plat("k4_loft_box_2").right), _plat("k4_loft_box_1").left - 9.0],
		["the low shelf's top", "k4_loft_shelf", _plat("k4_loft_shelf").left + 6.0, cup.position.x + 3.0],
	]
	for entry: Array in cases:
		var rat: RatScript = _rat(float(entry[3]), _fire())
		rat.known_cups.append(cup)
		var him: Him = _him(_on(String(entry[1]), float(entry[2])))
		var got: Dictionary = _hunt(rat, him, 20.0)
		check(bool(got["on"]) and bool(got["hopped"]), "%s: it hopped up onto it (highest %.2f m over the floor)" % [entry[0], float(got["highest"]) - loft.top])
		check(not (got["modes"] as Dictionary).has(RatScript.Mode.TELEGRAPH) or absf(rat.position.x - him.position.x) < 8.0, "%s: and it did not wind up bites at the ledge's face on the way" % entry[0])
	# the cup
	var rat_c: RatScript = _rat(cup.position.x + 6.0, _fire())
	rat_c.known_cups.append(cup)
	var on_cup: Him = _him(Vector3(cup.position.x, cup.position.y + float(cup.call("cup_height")) + 0.32, 0.0))
	var got_c: Dictionary = _hunt(rat_c, on_cup, 12.0)
	check(bool(got_c["hopped"]) and bool(got_c["on"]), "the cup: it stood on it (the cup is %.2f m high)" % float(cup.call("cup_height")))
	# down again: he goes back to the floor right of the cup, it follows
	rat_c.position = Vector3(cup.position.x, cup.position.y + float(cup.call("cup_height")), 0.0)
	rat_c._hop = RatScript.Hop.NONE
	var down_to: Him = _him(_on_loft(cup.position.x + 9.0))
	var got_d: Dictionary = _hunt(rat_c, down_to, 12.0)
	check(bool(got_d["on"]), "he is on the floor again: it hopped down after him")


func test_it_does_not_wind_up_bites_at_the_face_of_the_box_he_stands_on() -> void:
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var rat: RatScript = _rat(box1.left - rat_half_of(_rat()) - 0.3, _fire())
	var him: Him = _him(_on("k4_loft_box_1", box1.left + 4.5))
	rat.target = him
	rat.mode = RatScript.Mode.CHASE
	check(rat.sees(him) and rat.in_bite_range(him) and not rat.jaws_reach(him), "he is within its bite range but a box is between its jaws and him: no reach")
	var telegraphed: bool = false
	for i: int in 90:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		_settle(rat)
		telegraphed = telegraphed or rat.mode == RatScript.Mode.TELEGRAPH
		if rat.position.y > box1.top - 0.1:
			break
	check(not telegraphed and rat.position.y > box1.top - 0.1, "it went for the takeoff and hopped up, not a single telegraph (it is %.2f m up)" % (rat.position.y - _plat("k4_loft").top))
	# on the box with him it bites at once
	for i: int in 240:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		_settle(rat)
		if rat.mode == RatScript.Mode.TELEGRAPH:
			break
	check(rat.mode == RatScript.Mode.TELEGRAPH or rat.mode == RatScript.Mode.LUNGE or him.held_by == rat or not him.hurts.is_empty(), "level with him it winds up its bite (mode %d)" % rat.mode)


# --- It gives up when it has really lost him --------------------------------------------------------------------------------

func test_it_goes_home_after_losing_him_for_the_time_in_the_data_and_not_before() -> void:
	var def: RatDefScript = _def()
	var rat: RatScript = _rat(_plat("k4_loft_box_1").left - 10.0)
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var gone: Him = _him(Vector3(loft.left + 3.0, loft.top - 6.0, 0.0)) # under the floorboards: never in sight
	rat.target = gone
	rat.mode = RatScript.Mode.CHASE
	_tick(rat, int((def.lose_sight_s - 1.0) * 60.0))
	check_eq(rat.mode, RatScript.Mode.CHASE, "%.0f s after losing him it still hunts" % (def.lose_sight_s - 1.0))
	_tick(rat, int(2.0 * 60.0))
	check_eq(rat.mode, RatScript.Mode.HOME, "after %.0f s without him it goes home" % def.lose_sight_s)


# --- The jump is seen ----------------------------------------------------------------------------------------------------------

func test_a_jump_shows_a_crouch_then_a_visible_arc_that_tilts_the_nose() -> void:
	var def: RatDefScript = _def()
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var rat: RatScript = _rat(box1.left - rat_half_of(_rat()) - 0.1)
	check(rat.hop_squash_now() == 1.0 and rat.hop_pitch_now() == 0.0, "standing it is not squashed or tilted")
	check(rat._try_hop(Vector3(box1.left + 2.0, box1.top, 0.0)), "a hop starts")
	var lowest: float = 1.0
	var guard: int = 0
	while rat._hop == RatScript.Hop.CROUCH and guard < 100:
		rat.run_ai(DT)
		lowest = minf(lowest, rat.hop_squash_now())
		guard += 1
	check(lowest < 0.75 and lowest >= def.hop_squash - 0.001, "the crouch squashes it (to %.2f of its height; the data's end is %.2f)" % [lowest, def.hop_squash])
	var up: float = -INF
	var down: float = INF
	var top: float = -INF
	guard = 0
	while rat.is_hopping() and guard < 400:
		rat.run_ai(DT)
		up = maxf(up, rat.hop_pitch_now())
		down = minf(down, rat.hop_pitch_now())
		top = maxf(top, rat.position.y)
		guard += 1
	check(up > 0.1 and down < -0.05 and up <= deg_to_rad(def.hop_pitch_deg) + 0.001, "the nose goes up on the way up (%.0f deg) and down on the way down (%.0f deg)" % [rad_to_deg(up), rad_to_deg(down)])
	check(top > box1.top + def.hop_clear_cm * _m() - 0.05, "and the arc clears the box's edge (peak %.2f m over the floor, the box %.2f m)" % [top - _plat("k4_loft").top, box1.top - _plat("k4_loft").top])
	check(rat.hop_squash_now() == 1.0 and rat.hop_pitch_now() == 0.0, "landed it is upright again")


func test_the_data_for_the_chase_passes_its_own_checks() -> void:
	var def: RatDefScript = _def()
	check(def.problems(5.5, 12.0).is_empty(), "the def passes: " + str(def.problems(5.5, 12.0)))
	var broken: RatDefScript = def.duplicate() as RatDefScript
	broken.chase_range_m = 5.0
	check(not broken.problems(5.5, 12.0).is_empty(), "a hunting range shorter than the notice range is caught")
	var m: float = _m()
	print("      [a2-8] real cm and metres: sight notice %.0f m (%.1f cm), hunt %.0f m (%.1f cm), window %.0f m up and %.0f m down, lose him after %.0f s; leash from the loft's left end %.0f cm (%.2f m), hop squash %.2f, tilt %.0f deg" % [
		def.sight_range_m, def.sight_range_m / m, def.chase_range_m, def.chase_range_m / m, def.sight_up_m, def.sight_down_m, def.lose_sight_s, def.leash_left_cm, def.leash_left_cm * m, def.hop_squash, def.hop_pitch_deg])


# --- The graph checks the cup ------------------------------------------------------------------------------------------------------

func test_the_graph_passes_the_real_cup_and_catches_one_that_is_over_the_desk_off_the_floor_or_a_way_over_the_rat() -> void:
	var out: Array[String] = ProgressGraphScript.loft_problems(_layout(), _placed(), _reach())
	check(out.is_empty(), "the real layout passes with the solid cup: " + str(out))
	var cases: Array = [
		["a cup in the desk's way", 18.0, "must stand between", "k4_loft"],
		["a cup right at the shelf", 54.5, "must stand between", "k4_loft"],
		["a cup on a box", 3.0, "must stand on the loft floor", "k4_loft_box_1"],
	]
	for entry: Array in cases:
		var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
		for section: Resource in layout.sections:
			for spawn: Resource in section.spawns:
				if spawn.group == "loft_cup":
					spawn.along_m = float(entry[1])
					spawn.platform_id = String(entry[3])
		var problems: Array[String] = ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())
		check(" ".join(problems).contains(String(entry[2])), "%s: caught (%s)" % [entry[0], str(problems.slice(0, 2))])
