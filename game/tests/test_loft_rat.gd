extends "res://tests/base_test.gd"
## Task 3c-iii-a2-2 (the manager's loft rat), fast checks on fresh instances (no autoload, no scene): the def's values and sizes, the picture
## (a very long jaw, a huge mouth, huge teeth), the home it guards and the props it climbs, its sight and line of sight, the chase speed, the
## bite's telegraph timing, the seeded grab pattern, the drag to the nest, the chew (half a heart a second), the wiggle out of the drag and
## out of the nest, the bounce of every attack of his and the blindness from sauce (4.0 s, renewed not stacked, sniffing, random snaps, touch and squirts), the reset of a life, that it never leaves the loft, and that a switched-off rat holds
## still. The rat is stepped by hand: run_ai(delta), then it is moved by its velocity (the physics does that in the real room).
## Real input, the real room and the real physics: physics/test_loft_rat_run.gd.

const RatScript := preload("res://enemies/loft_rat.gd")
const RatDefScript := preload("res://enemies/loft_rat_def.gd")
const NestScript := preload("res://hazards/rat_nest.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const SquirtScript := preload("res://hazards/sauce_squirt.gd")
const SauceFlickScript := preload("res://projectiles/sauce_flick.gd")

const DEF_PATH := "res://data/enemies/loft_rat.tres"
const DT: float = 1.0 / 60.0


## A stand-in for him: what the rat asks of the 떡 (hurt, grab, release_grab, state_name, is_invulnerable, game_state.take_hit).
class FakeState:
	extends RefCounted
	var hits: Array[int] = []

	func take_hit(half_hearts: int) -> void:
		hits.append(half_hearts)

	func lost() -> int:
		var total: int = 0
		for h: int in hits:
			total += h
		return total


class Him:
	extends Node3D
	var body_half_height: float = 0.32
	var held_by: Node = null
	var grounded: bool = true
	var dead: bool = false
	var invulnerable: bool = false
	var velocity: Vector3 = Vector3.ZERO
	var game_state: FakeState = FakeState.new()
	var hurts: Array[int] = []
	var releases: int = 0
	var tosses: Array[Vector2] = []

	func state_name() -> String:
		return "dead" if dead else "idle"

	func is_invulnerable() -> bool:
		return invulnerable

	func hurt(half_hearts: int, _source_x: float) -> bool:
		if dead or invulnerable or held_by != null:
			return false
		hurts.append(half_hearts)
		game_state.take_hit(half_hearts)
		return true

	func grab(by: Node) -> bool:
		if dead or held_by != null:
			return false
		held_by = by
		return true

	func release_grab() -> void:
		held_by = null
		releases += 1

	## Spat out: the stand-in just records it and moves him a rough flight (0.8 s) that way.
	func toss(launch: Vector2) -> bool:
		if dead or held_by != null:
			return false
		tosses.append(launch)
		position.x += launch.x * 0.8
		return true


var _nodes: Array[Object] = []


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


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var reach: JumpReachScript = JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(_layout(), reach, anchor)


func _plat(id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(_placed(), id)


func _tuning() -> Resource:
	return load(MapFlowScript.TUNING_PATH)


## The loft's own surfaces, as the section builder hands them to the rat (over the loft's floor, within its ends).
func _surfaces() -> Array[HopRouteScript.Surface]:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_loft")
	var out: Array[HopRouteScript.Surface] = []
	for s: HopRouteScript.Surface in HopRouteScript.surfaces_from(placed):
		if s.is_floor or s.top < loft.top - 0.05 or s.right < loft.left or s.left > loft.right:
			continue
		out.append(s)
	return out


func _nest_x() -> float:
	return 0.5 * (_plat("k4_loft").right + _plat("k4_loft_end").left) # the nest sits on the hole (a2-5)


## A fresh rat on the loft, configured for the run seed and life, standing in the open passage 10 m left of its home (not home: the hole's guard is not up);
## `at_home`: standing at its home instead. Its body is built if asked.
func _rat(run_seed: int = 7, life: int = 1, build: bool = false, at_home: bool = false) -> RatScript:
	var rat: RatScript = RatScript.new()
	_nodes.append(rat)
	rat.def = _def()
	rat.m_per_cm = _m()
	rat.setup()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	rat.configure(loft.left, loft.right, loft.top, _nest_x(), _surfaces(), run_seed, life, _plat("k4_loft_end").left)
	rat.position = rat.home if at_home else rat.home - Vector3(10.0, 0.0, 0.0)
	if build:
		rat._build_body()
	return rat


func _him(at: Vector3) -> Him:
	var him: Him = Him.new()
	_nodes.append(him)
	him.position = at
	return him


## Where he stands on the loft floor at x.
func _on_loft(x: float) -> Vector3:
	return Vector3(x, _plat("k4_loft").top + 0.32, 0.0)


## One physics tick by hand.
func _tick(rat: RatScript, n: int = 1) -> void:
	for i: int in n:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT


func _until(rat: RatScript, cond: Callable, max_ticks: int) -> int:
	for i: int in max_ticks:
		if cond.call():
			return i
		_tick(rat)
	return max_ticks if cond.call() else -1


# --- The def, the sizes, the picture ------------------------------------------------------------------------------

func test_the_def_loads_and_passes_its_own_checks() -> void:
	var def: RatDefScript = _def()
	check(def != null, "data/enemies/loft_rat.tres loads as a rat def")
	var tuning: Resource = _tuning()
	check(def.problems(float(tuning.get("max_speed")), float(tuning.get("roll_speed"))).is_empty(), "def problems: " + str(def.problems(float(tuning.get("max_speed")), float(tuning.get("roll_speed")))))


func test_the_real_sizes() -> void:
	var def: RatDefScript = _def()
	check_eq(def.body_length_cm, 22.0, "the body is about 22 cm")
	check_eq(def.tail_length_cm, 20.0, "the tail is about 20 cm")
	check(absf(def.jaw_length_cm() - 0.4 * def.body_length_cm) < 0.01, "the jaw is 40%% of the body (%.1f cm)" % def.jaw_length_cm())
	check(def.mouth_open_deg >= 45.0 and def.incisor_length_cm >= 2.0, "a wide mouth and long incisors")
	var rat: RatScript = _rat(7, 1, true)
	check(absf(rat.body_size().x - 22.0 * _m()) < 0.001, "the body is %.2f m at his scale (22 cm x %.4f)" % [rat.body_size().x, _m()])
	check(absf(rat.jaw_length() - 8.8 * _m()) < 0.001, "the jaw is %.2f m" % rat.jaw_length())
	check(absf(rat.body_height - 8.0 * _m()) < 0.001, "its stomp height is %.2f m" % rat.body_height)


func test_the_picture_has_a_long_jaw_a_wide_mouth_and_big_teeth() -> void:
	var rat: RatScript = _rat(7, 1, true)
	var flip: Node3D = rat.get_node("Visual/Flip") as Node3D
	check(flip != null, "the picture is built under Visual/Flip")
	var upper: Node3D = flip.get_node("Head/UpperJaw") as Node3D
	var lower: Node3D = flip.get_node("Head/LowerJaw") as Node3D
	check(upper != null and lower != null, "an upper and a lower jaw")
	var bone: MeshInstance3D = upper.get_node("Bone") as MeshInstance3D
	check(absf((bone.mesh as BoxMesh).size.x - rat.jaw_length()) < 0.001, "the jaw bone is the jaw's length")
	check(upper.get_node_or_null("Incisor0") != null and upper.get_node_or_null("Incisor1") != null and lower.get_node_or_null("Incisor0") != null, "long incisors in both jaws")
	var teeth: int = 0
	for jaw: Node3D in [upper, lower]:
		for child: Node in jaw.get_children():
			if String(child.name).begins_with("Tooth"):
				teeth += 1
	check_eq(teeth, 2 * _def().tooth_count, "a row of big teeth in each jaw")
	var closed: float = rat.mouth_deg
	rat.mouth_deg = _def().mouth_open_deg
	rat._pose_mouth()
	check(upper.rotation.z > lower.rotation.z and absf(upper.rotation.z - lower.rotation.z) > deg_to_rad(_def().mouth_open_deg) - 0.01, "the jaws part by the open angle (%.0f degrees from %.0f)" % [_def().mouth_open_deg, closed])
	check(flip.get_node_or_null("Tail4") != null, "a tail of segments")
	var tail_end: float = absf((flip.get_node("Tail4") as Node3D).position.x) - rat.body_size().x * 0.5 + 20.0 * _m() / 10.0
	check(absf(tail_end - 20.0 * _m()) < 0.05, "the tail is about 20 cm (%.2f m beyond the rump, %.2f m at his scale)" % [tail_end, 20.0 * _m()])


func test_the_picture_mirrors_with_its_facing() -> void:
	var rat: RatScript = _rat(7, 1, true)
	rat.facing = -1.0
	rat._apply_facing()
	check_eq((rat.get_node("Visual/Flip") as Node3D).scale.x, -1.0, "facing left mirrors the picture")


func test_the_nest_is_a_dark_pile_behind_the_lane_in_the_passage() -> void:
	var nest: NestScript = NestScript.new()
	_nodes.append(nest)
	nest.def = _def()
	nest.m_per_cm = _m()
	var lane_depth: float = _data().dims().counter_depth_cm * _m()
	nest.setup(lane_depth)
	var box: AABB = nest.box()
	check(box.size.x >= 0.9 * _def().nest_width_cm * _m(), "the pile is %.1f m wide" % box.size.x)
	check(box.end.z <= -lane_depth * 0.5 + 0.001, "it stands behind the lane (back of the lane %.2f, its front edge %.2f)" % [-lane_depth * 0.5, box.end.z])
	check(box.end.y > 0.0 and box.position.y >= -0.001, "it is a pile on the floor")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var wall: LayoutGeometryScript.Placed = _plat("k4_loft_end")
	check(_nest_x() > loft.right and _nest_x() < wall.left, "the nest (x %.1f) sits ON THE HOLE (%.1f..%.1f), behind the lane" % [_nest_x(), loft.right, wall.left])
	check(box.size.x <= 2.5 * (wall.left - loft.right) + 1.0, "and is no wider than the hole and the wall it leans on (%.1f m)" % box.size.x)
	nest.set_enabled(false)
	check(not nest.enabled, "the nest can be switched off")


# --- The layout --------------------------------------------------------------------------------------------------

func test_the_rat_and_the_nest_stand_at_the_named_slot() -> void:
	var section: Resource = _layout().section("kitchen_k4")
	var slot: Resource = null
	for marker: Resource in section.markers:
		if marker.id == _def().nest_marker_id:
			slot = marker
	check(slot != null and slot.platform_id == _def().loft_platform_id, "the slot k4_slot_rat_nest is on the loft")
	var found: Array[String] = []
	for entry: Resource in section.spawns:
		var path: String = entry.scene.resource_path if entry.scene != null else ""
		if path.ends_with("loft_rat.tscn") or path.ends_with("rat_nest.tscn"):
			found.append(path.get_file())
			var near: bool = is_equal_approx(entry.along_m, slot.along_m) or (path.ends_with("loft_rat.tscn") and absf(entry.along_m - slot.along_m) < 4.0)
			check(entry.platform_id == slot.platform_id and near, "'%s' stands at the slot (the rat: at its home just before it, the nest moves itself onto the hole)" % path.get_file())
	check(found.has("loft_rat.tscn") and found.has("rat_nest.tscn"), "both the rat and the nest are spawns of the K4 section: " + str(found))


func test_the_home_is_before_the_hole_inside_the_guard_radius_and_the_nest_is_on_the_hole() -> void:
	var rat: RatScript = _rat(7, 1, false, true)
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var wall: LayoutGeometryScript.Placed = _plat("k4_binder_7")
	check(absf(rat.hole_center() - _nest_x()) < 0.001, "the nest (x %.2f) is over the hole's middle (%.2f)" % [_nest_x(), rat.hole_center()])
	check(rat.nose_x() + 0.001 >= rat.home.x - rat.half_length() and rat.home.x + rat.half_length() <= loft.right - _def().edge_margin_m + 0.001, "its nose stops %.1f m short of the last board (%.2f)" % [_def().edge_margin_m, loft.right])
	check(absf(rat.leash_right - rat.home.x) < 0.001, "home is the end of its leash: it never goes nearer the hole")
	check(rat.is_home() and rat.guard_active(), "at home the guard is up")
	check(absf(rat.home.x - rat.hole_center()) <= rat.guard_radius(), "home is within the guard radius (%.2f m) of the hole (%.2f m from it)" % [rat.guard_radius(), absf(rat.home.x - rat.hole_center())])
	check(absf(rat.leash_left - (loft.left + rat.half_length())) < 0.01 and rat.leash_left < wall.left, "its leash reaches left over the boxes and up to the binder steps, to the loft's end less half its body (%.2f; the first binder step is at %.2f)" % [rat.leash_left, wall.left])
	check(rat.facing < 0.0 and rat.guard_facing() < 0.0, "it faces the loft, away from the hole")
	var jump: float = JumpReachScript.new(_tuning(), load(MapFlowScript.WHEEL_DEF_PATH), _m()).jump_height
	check((_plat("k4_loft_box_1").top - _plat("k4_loft").top) < jump and (_plat("k4_loft_box_2").top - _plat("k4_loft_box_1").top) < jump, "every box is within a jump of the one below (he can climb them too)")


# --- Home ----------------------------------------------------------------------------------------------------------

func test_it_sits_at_home_and_does_not_patrol() -> void:
	var rat: RatScript = _rat(7, 1, false, true)
	var start: float = rat.position.x
	for i: int in 60 * 40:
		_tick(rat)
		if rat.mode != RatScript.Mode.HOME or absf(rat.position.x - start) > 0.001:
			failures.append("it left home without anybody to hunt (tick %d, mode %d, x %.2f)" % [i, rat.mode, rat.position.x])
			return
	check(true, "40 s with nobody near: it never leaves home")


func test_away_from_home_it_runs_home_faster_than_his_walk() -> void:
	var rat: RatScript = _rat()
	_tick(rat, 5)
	check(absf(rat.velocity.x - _def().home_speed_mps) < 0.001, "it runs home at the home speed (%.1f m/s)" % rat.velocity.x)
	check(_def().home_speed_mps > float(_tuning().get("max_speed")), "faster than his walk")
	var arrived: int = _until(rat, func() -> bool: return absf(rat.position.x - rat.home.x) <= RatScript.ARRIVE_M, 60 * 10)
	check(arrived >= 0 and rat.mode == RatScript.Mode.HOME, "and it gets there (%d ticks)" % arrived)
	_tick(rat, 5)
	check(rat.facing < 0.0, "facing the loft again")


# --- Sight ----------------------------------------------------------------------------------------------------------

func test_it_sees_him_within_range_and_height_with_a_clear_line() -> void:
	var rat: RatScript = _rat()
	rat.facing = 1.0
	check(rat.sees(_him(_on_loft(rat.position.x + 10.0))), "he is 10 m away on the floor: seen")
	check(not rat.sees(_him(_on_loft(rat.position.x + _def().sight_range_m + 1.0))), "17 m away: out of its sight range")
	check(rat.sees(_him(_on_loft(rat.position.x - 10.0))), "it sees behind it too")
	check(not rat.sees(_him(_on_loft(rat.position.x + 5.0) + Vector3(0.0, _def().sight_up_m + 1.0, 0.0))), "far over its head: not seen")
	var dead: Him = _him(_on_loft(rat.position.x + 5.0))
	dead.dead = true
	check(not rat.sees(dead), "a dead him is not seen")


func test_a_solid_thing_between_blocks_its_sight() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.position.x + 10.0))
	check(rat.sees(him), "open: seen")
	rat.surfaces.append(HopRouteScript.Surface.new(rat.position.x + 4.0, rat.position.x + 5.0, rat.loft_top + 4.0, 4.0))
	check(not rat.sees(him), "a wall (4 m high) between: not seen")
	check(RatScript.segment_hits_box(Vector2(0, 0), Vector2(10, 0), 4.0, 5.0, -1.0, 1.0), "the segment test: through the box")
	check(not RatScript.segment_hits_box(Vector2(0, 2), Vector2(10, 2), 4.0, 5.0, -1.0, 1.0), "and over it")
	check(not RatScript.segment_hits_box(Vector2(0, 0), Vector2(3, 0), 4.0, 5.0, -1.0, 1.0), "and short of it")


func test_the_stack_hides_its_lower_steps_but_what_he_stands_on_never_hides_him() -> void:
	var rat: RatScript = _rat()
	rat.mode = RatScript.Mode.CHASE
	var pocket: float = _plat("k4_binder_7").right + 3.0
	rat.position.x = pocket
	var binder: LayoutGeometryScript.Placed = _plat("k4_binder_2")
	check(not rat.sees(_him(Vector3(binder.left + 0.5, binder.top + 0.32, 0.0))), "he is on a low binder step, the rat is in the pocket under the desk: the taller steps are between them")
	var top: LayoutGeometryScript.Placed = _plat("k4_binder_7")
	check(rat.sees(_him(Vector3(top.left + 0.5, top.top + 0.32, 0.0))), "he is on the top step: the step he stands on is not a wall between him and it")
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	check(rat.sees(_him(Vector3(desk.left + 5.0, desk.top + 0.32, 0.0))), "he is on the desk (within its window): the slab he stands on is not a wall; the fire is what keeps it off")
	# What he does not stand on still is a wall: a box between the rat and him on the floor behind it.
	var box1: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var behind: Him = _him(Vector3(box1.left - 2.0, _plat("k4_loft").top + 0.32, 0.0))
	rat.position.x = _plat("k4_loft_box_2").right + 4.0
	check(not rat.sees(behind), "he is on the floor behind the loft boxes: they are a wall (a box he does not stand on)")


func test_spotting_him_starts_the_chase() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.position.x - 12.0)) # left of it: the nest is 8 m from the loft's end (a2-3)
	rat.target = him
	_tick(rat)
	check_eq(rat.mode, RatScript.Mode.CHASE, "spotted: it chases")
	var start: float = rat.position.x
	_tick(rat, 30)
	check(rat.position.x < start - 3.0, "toward him (%.2f m in half a second)" % (start - rat.position.x))
	check(rat.facing < 0.0, "facing him")


func test_the_chase_is_faster_than_his_walk_and_slower_than_his_roll() -> void:
	var rat: RatScript = _rat()
	var tuning: Resource = _tuning()
	rat.target = _him(_on_loft(rat.position.x - 14.0))
	_tick(rat, 3)
	var speed: float = absf(rat.velocity.x)
	check(speed > float(tuning.get("max_speed")) and speed < float(tuning.get("roll_speed")), "chase speed %.1f m/s between his walk %.1f and his roll %.1f" % [speed, float(tuning.get("max_speed")), float(tuning.get("roll_speed"))])


func test_it_gives_up_after_losing_sight_for_a_while() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.position.x - 12.0))
	rat.target = him
	_tick(rat, 2)
	check_eq(rat.mode, RatScript.Mode.CHASE, "chasing")
	him.position.x = rat.position.x - 60.0
	var lost: int = 0
	while rat.mode == RatScript.Mode.CHASE and lost < 60 * 20: # (a hop in the air does not count the time)
		_tick(rat)
		lost += 1
	check_eq(rat.mode, RatScript.Mode.HOME, "out of sight for %.0f s: going home" % _def().lose_sight_s)


# --- The bite --------------------------------------------------------------------------------------------------------

func test_the_jaw_opens_for_half_a_second_then_the_lunge_bites_for_a_heart() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 0 # the first lunge is a bite
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	rat.target = him
	var started: int = _until(rat, func() -> bool: return rat.mode == RatScript.Mode.TELEGRAPH, 10)
	check(started >= 0, "he is in its reach: the telegraph starts at once")
	var closed: float = rat.mouth_deg
	var n: int = 0
	while rat.mode == RatScript.Mode.TELEGRAPH and n < 120:
		_tick(rat)
		n += 1
	check(absi(n - int(_def().bite_telegraph_s * 60.0)) <= 1, "the telegraph lasts %.2f s (%d ticks)" % [_def().bite_telegraph_s, n])
	check(rat.mouth_deg > closed + 30.0, "the jaw has opened wide (%.0f degrees)" % rat.mouth_deg)
	check(him.hurts.is_empty(), "no damage during the telegraph")
	check_eq(rat.mode, RatScript.Mode.LUNGE, "then the lunge")
	_tick(rat, int(_def().lunge_dash_s * 60.0) + 2)
	check_eq(him.hurts, [2] as Array[int], "the lunge bit him for one heart (2 half-hearts)")
	check_eq(rat.bites, 1, "one bite counted")
	check(him.held_by == null, "a bite does not hold him")
	_until(rat, func() -> bool: return rat.mode != RatScript.Mode.RECOVER, 200)
	check(rat.mode != RatScript.Mode.RECOVER, "it recovers")


func test_a_him_out_of_reach_of_the_lunge_is_not_bitten() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 0
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	rat.target = him
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.TELEGRAPH, 10)
	him.position.y += 3.5 # jumped over it
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.RECOVER, 120)
	check(him.hurts.is_empty() and rat.bites == 0, "he jumped: the bite found nothing")


func test_a_bite_that_finds_him_invulnerable_does_not_count() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 0
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	him.invulnerable = true
	rat.target = him
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.RECOVER, 160)
	check(him.hurts.is_empty() and rat.bites == 0, "in his grace period nothing lands")


# --- The grab pattern ---------------------------------------------------------------------------------------------------

func test_every_second_lunge_is_a_grab() -> void:
	for offset: int in [0, 1]:
		var rat: RatScript = _rat()
		rat.grab_offset = offset
		var pattern: Array[bool] = []
		for i: int in 8:
			pattern.append(rat.is_grab_lunge(i))
		var grabs: int = 0
		for i: int in 8:
			if pattern[i]:
				grabs += 1
				if i > 0 and pattern[i - 1]:
					failures.append("two grabs in a row with offset %d" % offset)
		check_eq(grabs, 4, "offset %d: four grabs in eight lunges" % offset)
		check_eq(pattern[1 - offset], true, "offset %d: the %s lunge of a pair is the grab" % [offset, "second" if offset == 0 else "first"])


func test_the_pattern_is_seeded_per_run_and_life() -> void:
	var a: RatScript = _rat(11, 1)
	var b: RatScript = _rat(11, 1)
	check_eq(a.grab_offset, b.grab_offset, "the same run and life: the same pattern")
	check_eq(a.start_dir, b.start_dir, "and the same first direction")
	var offsets: Dictionary = {}
	var dirs: Dictionary = {}
	for life: int in range(1, 25):
		var r: RatScript = _rat(11, life)
		offsets[r.grab_offset] = true
		dirs[r.start_dir] = true
	check(offsets.size() == 2, "across lives both patterns turn up: " + str(offsets.keys()))
	check(dirs.size() == 2, "and both first directions: " + str(dirs.keys()))
	check_eq(RatScript.seed_for(3, 4), RatScript.seed_for(3, 4), "the seed of a life is stable")
	check(RatScript.seed_for(3, 4) != RatScript.seed_for(3, 5), "and differs per life")


func test_a_grab_lunge_catches_him_and_turns_it_toward_the_nest() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 1 # the first lunge is a grab
	rat.position.x = rat.home.x - 14.0 # left of the nest
	var him: Him = _him(_on_loft(rat.position.x - 4.0))
	rat.target = him
	var hearts_lost: int = him.game_state.lost()
	check(_until(rat, func() -> bool: return rat.mode == RatScript.Mode.DRAG, 200) >= 0, "the grab lunge puts him in its jaws")
	check(him.held_by == rat and rat.held == him, "he is held by it")
	check(rat.facing > 0.0, "it has turned toward the nest (the nest is to its right)")
	check(him.hurts.is_empty() and him.game_state.lost() == hearts_lost, "the grab itself costs nothing")
	check(absf(him.position.x - rat.mouth_x()) < 0.01, "he is carried at its mouth")
	check_eq(rat.grabs, 1, "one grab counted")


# --- The drag, the nest, the chew ----------------------------------------------------------------------------------------

## A rat holding him, a long way from the nest, in the drag.
func _dragging(distance: float = 12.0) -> Array:
	var rat: RatScript = _rat()
	rat.grab_offset = 1
	rat.position.x = rat.home.x - distance # left of the nest: the nest (and the hole) are to its right since a2-3
	var him: Him = _him(_on_loft(rat.position.x - 4.0))
	rat.target = him
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.DRAG, 200)
	return [rat, him]


func test_it_drags_him_toward_the_nest() -> void:
	var pair: Array = _dragging()
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	check_eq(rat.mode, RatScript.Mode.DRAG, "dragging")
	var before: float = absf(him.position.x - rat.home.x)
	_tick(rat, 60)
	var after: float = absf(him.position.x - rat.home.x)
	check(before - after > _def().drag_speed_mps * 0.8, "he is %.1f m nearer the nest after a second (drag speed %.1f m/s)" % [before - after, _def().drag_speed_mps])
	check(absf(him.position.x - rat.mouth_x()) < 0.15 and him.held_by == rat, "still in its jaws")
	check(_until(rat, func() -> bool: return rat.mode == RatScript.Mode.CHEW, 60 * 30) >= 0, "it reaches the nest")
	check(absf(rat.position.x - rat.home.x) <= _def().nest_arrive_m + 0.1, "with the rat at its home (the nest on the hole)")
	check(rat.facing < 0.0 and him.position.x < rat.position.x, "it has turned its back on the hole: he is held on the loft side")
	check(him.held_by == rat, "and holds him there")


func test_in_the_nest_it_chews_half_a_heart_a_second() -> void:
	var pair: Array = _dragging(10.0)
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.CHEW, 60 * 20)
	check_eq(rat.mode, RatScript.Mode.CHEW, "in the nest")
	var base: int = him.game_state.lost()
	_tick(rat, 59)
	check_eq(him.game_state.lost() - base, 0, "nothing in the first second's first 59 ticks")
	_tick(rat, 2)
	check_eq(him.game_state.lost() - base, 1, "a half heart after a second")
	_tick(rat, 60)
	check_eq(him.game_state.lost() - base, 2, "another after the next")
	_tick(rat, 60)
	check_eq(him.game_state.lost() - base, 3, "and another: half a heart a second")
	check(him.game_state.hits.size() == 3 and him.game_state.hits[0] == 1, "each chew is one half-heart")
	check(absf(him.position.x - rat.mouth_x()) < 0.15 and absf(rat.position.x - rat.home.x) < _def().nest_arrive_m + 0.1, "he stays in its jaws at the nest")


func test_he_can_wiggle_free_of_the_drag_inside_the_window() -> void:
	var pair: Array = _dragging()
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	_tick(rat, 30)
	for i: int in _def().drag_wiggle_required - 1:
		rat.wiggle_press(-1 if i % 2 == 0 else 1)
	check(him.held_by == rat, "one press short: still held")
	rat.wiggle_press(-1 if (_def().drag_wiggle_required - 1) % 2 == 0 else 1)
	check(him.held_by == null and rat.held == null, "the last alternation frees him")
	check_eq(rat.escapes_drag, 1, "an escape from the drag is counted")
	check_eq(rat.mode, RatScript.Mode.REST, "the rat pauses")
	check(him.hurts.is_empty(), "he is not hurt by getting free")
	var at: float = rat.position.x
	_tick(rat, 5)
	check(absf(rat.position.x - at) < 0.01, "it stays where it is while it rests")
	_until(rat, func() -> bool: return rat.mode != RatScript.Mode.REST, 60 * 5)
	check(rat.mode != RatScript.Mode.REST, "then it goes on (home or chase)")


func test_the_same_direction_twice_does_not_count_for_the_wiggle() -> void:
	var pair: Array = _dragging()
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	for i: int in 20:
		rat.wiggle_press(1)
	check(him.held_by == rat, "pressing one way twenty times does nothing")


func test_the_drag_wiggle_window_closes() -> void:
	var pair: Array = _dragging(16.0)
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	_tick(rat, int(_def().drag_wiggle_s * 60.0) + 6)
	check_eq(rat.mode, RatScript.Mode.DRAG, "still being dragged after the window")
	for i: int in 12:
		rat.wiggle_press(-1 if i % 2 == 0 else 1)
	check(him.held_by == rat, "after the window the drag cannot be wiggled out of")


func test_he_can_wiggle_out_of_the_nest_with_a_harder_wiggle() -> void:
	var pair: Array = _dragging(8.0)
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.CHEW, 60 * 20)
	for i: int in _def().drag_wiggle_required + 1:
		rat.wiggle_press(-1 if i % 2 == 0 else 1)
	check(him.held_by == rat, "as many presses as the drag needed do not free him in the nest")
	var presses: int = _def().drag_wiggle_required + 1
	while him.held_by == rat and presses < 60:
		rat.wiggle_press(-1 if presses % 2 == 0 else 1)
		presses += 1
	check(him.held_by == null, "enough alternations free him")
	check_eq(presses, _def().nest_wiggle_required, "it takes %d" % _def().nest_wiggle_required)
	check_eq(rat.escapes_nest, 1, "an escape from the nest is counted")
	check(him.tosses.size() == 1 and him.tosses[0].x < 0.0 and him.tosses[0].y > 0.0, "he is spat out away from the hole (a little arc)")
	check_eq(rat.mode, RatScript.Mode.REST, "the rat rests")
	var chewed: int = rat.chews
	var rest_ticks: int = _until(rat, func() -> bool: return rat.mode != RatScript.Mode.REST, 60 * 10)
	check(absi(rest_ticks - int(_def().nest_release_pause_s * 60.0)) <= 2, "it rests %.1f s before it goes home (%d ticks)" % [_def().nest_release_pause_s, rest_ticks])
	check_eq(rat.chews, chewed, "no more chewing once he is out")


func test_it_lets_go_of_him_when_he_dies_and_never_touches_the_release() -> void:
	var pair: Array = _dragging(10.0)
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.CHEW, 60 * 20)
	him.dead = true
	_tick(rat)
	check(rat.held == null and rat.mode == RatScript.Mode.REST, "he is dead: it stops")
	check_eq(him.releases, 0, "a dead him is not released by it (his respawn does that)")


func test_a_rat_that_is_taken_out_of_the_tree_lets_him_go() -> void:
	var pair: Array = _dragging()
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	rat.release_held()
	check(him.held_by == null and him.releases == 1, "release_held frees him")


# --- Bounce, touch, blindness (a2-3) ----------------------------------------------------------------------------------------

## A room for the squirts the rat makes (it is not in a tree here).
func _room() -> Node3D:
	var room: Node3D = Node3D.new()
	_nodes.append(room)
	return room


func test_the_table_has_a_rat_row_that_bounces_everything_and_blinds_with_sauce() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	for attack: String in ["stomp", "roll", "slam", "landing"]:
		check_eq(table.lookup(attack, "rat")["reaction"], "bounce_off", "%s on a rat: bounce off (no stun)" % attack)
		check_eq(table.lookup(attack, "rat")["damage"], 0, "%s does no damage" % attack)
	check_eq(table.lookup("sauce", "rat")["reaction"], "blind", "sauce on a rat: blind")
	check_eq(table.lookup("sauce", "rat")["damage"], 0, "sauce does no damage")
	for attack: String in ["water", "foot", "stab"]:
		check(table.lookup(attack, "rat")["reaction"] == "absorb", "%s on a rat: nothing" % attack)
	for attack: String in ["trap", "heavy_object"]:
		check_eq(table.lookup(attack, "rat")["reaction"], "kill", "%s on a rat: it dies (a2-4: the snap trap and the crush)" % attack)
	check(not ReactionTableScript.REACTION_BLIND.is_empty() and not "stun" in table.entries["rat"].values().map(func(cell: Dictionary) -> String: return cell["reaction"]), "no stun is left in the row")


func test_his_stomp_roll_slam_and_landing_bounce_off_with_no_stun() -> void:
	for attack: String in ["stomp", "roll", "slam", "landing"]:
		var rat: RatScript = _rat()
		var at: float = rat.position.x
		var result: Dictionary = rat.receive_attack(attack, 1.0)
		check_eq(result["reaction"], "bounce_off", "%s: bounce_off" % attack)
		check(rat.alive and not result["killed"] and rat.blinds == 0 and rat.mode == RatScript.Mode.HOME, "%s does nothing to it (it is %d)" % [attack, rat.mode])
		_tick(rat, 30)
		check(absf(rat.position.x - at) > 0.5, "%s: it walks on at once (no stun)" % attack)


func test_touching_it_starts_a_grab() -> void:
	for start: int in [RatScript.Mode.HOME, RatScript.Mode.CHASE, RatScript.Mode.TELEGRAPH, RatScript.Mode.RECOVER]:
		var rat: RatScript = _rat()
		rat.mode = start
		var him: Him = _him(_on_loft(rat.position.x + 0.5))
		rat.on_touched(him)
		check(rat.mode == RatScript.Mode.DRAG and him.held_by == rat and rat.held == him, "touching it in mode %d is a grab" % start)
		check(him.hurts.is_empty() and him.game_state.lost() == 0, "a touch grab costs nothing")
		check_eq(rat.grabs, 1, "one grab counted (mode %d)" % start)
		check(rat.mouth_deg >= _def().mouth_open_deg - 0.01, "the jaws are open as in a bite's grab start")
		check(absf(him.position.x - rat.mouth_x()) < 0.01, "he is carried at its mouth")
	for refused: int in [RatScript.Mode.REST, RatScript.Mode.BLIND, RatScript.Mode.LUNGE, RatScript.Mode.DRAG, RatScript.Mode.CHEW]:
		var rat: RatScript = _rat()
		rat.mode = refused
		var him: Him = _him(_on_loft(rat.position.x + 0.5))
		rat.on_touched(him)
		check(him.held_by == null and rat.grabs == 0, "touching it in mode %d is not a grab" % refused)
	var busy: RatScript = _rat()
	var careful: Him = _him(_on_loft(busy.position.x))
	careful.invulnerable = true
	busy.on_touched(careful)
	check(careful.held_by == null, "in his grace period it cannot grab him")
	var off: RatScript = _rat()
	off.set_enabled(false)
	var him_off: Him = _him(_on_loft(off.position.x))
	off.on_touched(him_off)
	check(him_off.held_by == null, "switched off, a touch does nothing")


func test_a_bite_costs_a_heart_and_squirts_sauce_out_of_him() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 0 # the first lunge is a bite
	var room: Node3D = _room()
	rat.squirt_parent = room
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	rat.target = him
	var heard: Array[int] = []
	rat.squirted.connect(func() -> void: heard.append(1))
	_until(rat, func() -> bool: return rat.bites == 1, 200)
	check_eq(him.hurts, [2] as Array[int], "a bite costs a heart (2 half-hearts)")
	check_eq(rat.squirts, 1, "and one squirt")
	check_eq(heard.size(), 1, "announced once")
	check(rat.last_squirt != null and room.get_child_count() == 1 and rat.last_squirt.is_in_group("sauce_squirts"), "a squirt of sauce stands in the room")
	var squirt: SquirtScript = rat.last_squirt as SquirtScript
	var sdef: Resource = _def().squirt
	check(squirt.droplet_count >= sdef.droplets_min and squirt.droplet_count <= sdef.droplets_max, "%d droplets (%d..%d)" % [squirt.droplet_count, sdef.droplets_min, sdef.droplets_max])
	check(squirt.splats.size() >= sdef.splats_min and squirt.splats.size() <= sdef.splats_max, "%d floor splats" % squirt.splats.size())
	check(squirt.position.x > rat.position.x, "it comes out of him, at his place, not the rat's")


func test_a_grab_itself_and_a_bite_that_misses_squirt_nothing() -> void:
	var rat: RatScript = _rat()
	rat.grab_offset = 1
	var room: Node3D = _room()
	rat.squirt_parent = room
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	rat.target = him
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.DRAG, 200)
	check(rat.squirts == 0 and room.get_child_count() == 0, "the grab costs nothing and squirts nothing")
	var rat2: RatScript = _rat()
	rat2.grab_offset = 0
	rat2.squirt_parent = room
	var him2: Him = _him(_on_loft(rat2.position.x + 4.0))
	him2.invulnerable = true
	rat2.target = him2
	_until(rat2, func() -> bool: return rat2.mode == RatScript.Mode.RECOVER, 160)
	check(rat2.squirts == 0, "a bite that does not land squirts nothing")


func test_every_chew_tick_squirts_sauce() -> void:
	var pair: Array = _dragging(10.0)
	var rat: RatScript = pair[0]
	var room: Node3D = _room()
	rat.squirt_parent = room
	_until(rat, func() -> bool: return rat.mode == RatScript.Mode.CHEW, 60 * 20)
	_tick(rat, 61 * 3)
	check_eq(rat.chews, 3, "three chews in three seconds")
	check_eq(rat.squirts, 3, "and three squirts: one for every tick")
	check_eq(room.get_child_count(), 3, "three squirts stand in the room")


func test_the_squirt_is_visual_only_and_short_lived() -> void:
	var rat: RatScript = _rat()
	var room: Node3D = _room()
	rat.squirt_parent = room
	var him: Him = _him(_on_loft(rat.position.x + 1.0))
	rat._squirt(him)
	var squirt: SquirtScript = rat.last_squirt as SquirtScript
	var sdef: Resource = _def().squirt
	var bodies: int = 0
	var stack: Array[Node] = [squirt]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node is CollisionObject3D or node is CollisionShape3D:
			bodies += 1
	check_eq(bodies, 0, "no collider anywhere in it")
	check(sdef.problems().is_empty(), "the squirt data passes its own check: " + str(sdef.problems()))
	check_eq(squirt.splat_alpha(), 1.0, "fresh splats are solid")
	squirt.set_enabled(false)
	squirt.step(100.0)
	check(squirt.age == 0.0 and not squirt.is_queued_for_deletion(), "switched off, it stands still")
	squirt.set_enabled(true)
	squirt.step(sdef.splat_life_s * 0.5)
	check_eq(squirt.splat_alpha(), 1.0, "half way the splats are still solid")
	squirt.step(sdef.splat_life_s * 0.4)
	check(squirt.splat_alpha() < 1.0 and squirt.splat_alpha() > 0.0, "and then they fade (%.2f)" % squirt.splat_alpha())
	check(not squirt.is_queued_for_deletion(), "not gone yet")
	squirt.step(sdef.splat_life_s * 0.2)
	check(squirt.is_queued_for_deletion(), "gone after %.1f s" % sdef.splat_life_s)
	for i: int in sdef.max_alive + 5:
		rat._squirt(him)
	var live: int = 0
	for child: Node in room.get_children():
		if not child.is_queued_for_deletion():
			live += 1
	check(live <= sdef.max_alive, "never more than %d squirts at once (%d)" % [sdef.max_alive, live])


func test_sauce_in_its_face_blinds_it_for_four_seconds() -> void:
	var rat: RatScript = _rat()
	check_eq(_def().blind_s, 4.0, "the data says 4.0 s")
	var result: Dictionary = rat.receive_attack("sauce", -rat.facing) # flying against the way it faces: into its face
	check_eq(result["reaction"], "blind", "the reaction")
	check(rat.is_blind() and rat.alive and not result["killed"] and rat.blind_left == 4.0, "it is blind for 4.0 s and alive")
	_tick(rat, 236)
	check(rat.is_blind(), "still blind after 3.9 s")
	_tick(rat, 6)
	check(not rat.is_blind() and rat.mode == RatScript.Mode.HOME, "over after 4.0 s: it is on its way home")


func test_sauce_on_its_back_does_not_blind_it() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("sauce", rat.facing) # the flick travels the way it faces: it met the rump
	check(not rat.is_blind() and rat.blinds == 0, "a flick from behind runs off its fur")
	var def: RatDefScript = _def().duplicate() as RatDefScript
	def.blind_head_only = false
	var any: RatScript = _rat()
	any.def = def
	any.receive_attack("sauce", any.facing)
	check(any.is_blind(), "with blind_head_only off any hit blinds it (a data switch)")


func test_a_second_hit_renews_the_blindness_and_never_stacks() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("sauce", -rat.facing)
	_tick(rat, 120)
	check(absf(rat.blind_left - 2.0) < 0.05, "two seconds are left (%.2f)" % rat.blind_left)
	rat.receive_attack("sauce", -rat.facing)
	check_eq(rat.blind_left, 4.0, "a new hit starts the 4.0 s again, it does not add up to 6.0")
	rat.receive_attack("sauce", -rat.facing)
	rat.receive_attack("sauce", -rat.facing)
	check_eq(rat.blind_left, 4.0, "and again: never more than 4.0 s")
	check_eq(rat.blinds, 4, "four hits counted")
	_tick(rat, 235)
	check(rat.is_blind(), "blind until 4.0 s after the LAST hit")
	_tick(rat, 8)
	check(not rat.is_blind(), "then over")


func test_every_sauce_type_blinds_the_same_and_costs_the_same() -> void:
	var types: Resource = load("res://data/sauce_types.tres")
	check(types.types.size() >= 1, "there is at least one sauce type")
	var tuning: Resource = load("res://data/sauce_tuning.tres")
	for t: Resource in types.types:
		var rat: RatScript = _rat()
		var flick: Node = SauceFlickScript.new()
		flick.set("color", t.color)
		flick.call("launch", Vector2(-rat.facing, 0.0), tuning.flick_speed_mps, tuning.flick_range_m)
		flick.call("_on_hit", rat)
		_nodes.append(flick)
		check(rat.is_blind() and rat.blind_left == 4.0, "type '%s' blinds it for 4.0 s: the flick's attack is 'sauce' whatever the type" % t.id)
	check(tuning.flick_cost == 1, "a flick costs %d sauce, whatever the type (one cost in data/sauce_tuning.tres)" % tuning.flick_cost)


func test_blind_it_does_not_chase_sniffs_near_where_it_was_hit_and_never_lunges() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.position.x - 6.0))
	rat.target = him
	check(rat.sees(him), "before: it sees him")
	rat.receive_attack("sauce", -rat.facing)
	var origin: float = rat.position.x
	check(not rat.sees(him), "blind: it sees nothing")
	var low: float = INF
	var high: float = -INF
	var moved: bool = false
	for i: int in 236:
		_tick(rat)
		low = minf(low, rat.position.x)
		high = maxf(high, rat.position.x)
		check(rat.mode == RatScript.Mode.BLIND, "blind the whole time (tick %d, mode %d)" % [i, rat.mode])
		moved = moved or rat.velocity.x != 0.0
	check(rat.lunges == 0 and rat.grabs == 0, "no lunge, no grab: it never chased him")
	check(low >= origin - _def().blind_sniff_radius_m - 0.2 and high <= origin + _def().blind_sniff_radius_m + 0.2, "it sniffed within %.1f m of where it was hit (%.2f..%.2f of %.2f)" % [_def().blind_sniff_radius_m, low, high, origin])
	check(moved, "and it did move about (it sniffs)")


func test_blind_it_snaps_at_random_and_a_snap_bites_what_is_in_reach() -> void:
	var rat: RatScript = _rat()
	rat.squirt_parent = _room()
	var him: Him = _him(_on_loft(rat.position.x + 1.0)) # in the jaws when it faces right
	rat.target = him
	var log: Array = []
	rat.snapped.connect(func(bit_him: bool) -> void: log.append([bit_him, rat.facing]))
	for round: int in 40:
		rat.receive_attack("sauce", -rat.facing)
		for t: int in 230:
			_tick(rat)
			him.position.x = rat.position.x + 1.0 # he stays in front of its nose, on its right
		rat.position.x = rat.home.x
	check(log.size() >= 40, "it snapped %d times in 40 blind spells of 3.8 s" % log.size())
	var right: int = 0
	var left: int = 0
	for entry: Array in log:
		if entry[1] > 0.0:
			right += 1
		else:
			left += 1
	check(right > 5 and left > 5, "the snaps face both ways at random (%d right, %d left)" % [right, left])
	var good: bool = true
	for entry: Array in log:
		good = good and (entry[0] == (entry[1] > 0.0))
	check(good, "a snap bites exactly when he is in its jaws (he stands on its right)")
	check(him.hurts.size() > 5 and him.hurts.all(func(h: int) -> bool: return h == 2), "each bite is a heart (%d bites)" % him.hurts.size())
	check_eq(rat.squirts, rat.bites, "each bite squirted sauce")
	check(rat.grabs == 0 and him.held_by == null, "a snap never grabs")


func test_a_snap_opens_the_jaw_first() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("sauce", -rat.facing)
	rat._snap_t = 0.01
	_tick(rat, 2)
	check_eq(rat._snap, RatScript.Snap.OPENING, "a snap starts")
	var closed: float = rat.mouth_deg
	_tick(rat, int(_def().blind_snap_telegraph_s * 60.0) - 2)
	check(rat.mouth_deg > closed + 10.0, "the jaw opens (%.0f degrees)" % rat.mouth_deg)


func test_he_can_walk_through_a_blind_rat_untouched() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("sauce", -rat.facing)
	var him: Him = _him(_on_loft(rat.position.x - 3.0))
	rat.target = him
	var snaps_before: int = rat.snaps
	for i: int in 120:
		him.position.x += 5.5 / 60.0 # he walks right through the rat's body
		rat.on_touched(him) # the touch of every frame
		_tick(rat)
	check(him.held_by == null and rat.grabs == 0, "touching it blind is not a grab")
	check(rat.snaps >= snaps_before, "(it may snap, that is its danger)")


func test_blindness_shows_in_the_picture_and_ends_with_a_new_life() -> void:
	var rat: RatScript = _rat(7, 1, true)
	var eyes: Node3D = rat.get_node("Visual/Flip/Head/EyeSauce") as Node3D
	var head: Node3D = rat.get_node("Visual/Flip/Head") as Node3D
	check(not eyes.visible and head.rotation.z == 0.0, "not blind: clear eyes, a still head")
	rat.receive_attack("sauce", -rat.facing)
	_tick(rat, 7)
	check(eyes.visible, "blind: sauce over its eyes")
	var swing: float = 0.0
	for i: int in 60:
		_tick(rat)
		swing = maxf(swing, absf(head.rotation.z))
	check(swing > deg_to_rad(_def().blind_shake_deg) * 0.8, "the head shakes (%.0f degrees)" % rad_to_deg(swing))
	rat.reset()
	check(not rat.is_blind() and rat.blind_left == 0.0, "a new life: it sees again")
	_tick(rat)
	check(not eyes.visible and head.rotation.z == 0.0, "and its eyes are clear")


func test_a_hit_does_not_reach_it_while_it_holds_him() -> void:
	var pair: Array = _dragging()
	var rat: RatScript = pair[0]
	var him: Him = pair[1]
	rat.receive_attack("sauce", -rat.facing)
	check(rat.mode == RatScript.Mode.DRAG and him.held_by == rat and not rat.is_blind(), "sauce on it while it carries him does not blind it")


func test_only_the_trap_and_the_crush_kill_it() -> void:
	var rat: RatScript = _rat()
	for attack: String in ["stomp", "roll", "slam", "sauce", "landing", "water", "foot", "stab"]:
		rat.receive_attack(attack, 1.0)
	check(rat.alive and rat.hp == 1, "eight kinds of hit and it is alive")


# --- A new life, the loft's limits, pause -------------------------------------------------------------------------------------

func test_a_new_life_puts_it_back_in_the_nest() -> void:
	var rat: RatScript = _rat()
	rat.position.x += 20.0
	rat.mode = RatScript.Mode.CHASE
	var him: Him = _him(Vector3.ZERO)
	rat.held = him
	him.held_by = rat
	rat.reset()
	check(absf(rat.position.x - rat.home.x) < 0.001 and rat.mode == RatScript.Mode.HOME, "reset: at home")
	check(rat.held == null and him.held_by == null, "and it holds nobody")


func test_it_never_goes_past_the_loft_or_the_pocket_wall() -> void:
	var rat: RatScript = _rat()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	rat.position.x = rat.leash_right - 3.0
	var him: Him = _him(Vector3(loft.right - 0.5, loft.top + 0.32, 0.0)) # right at the loft's end
	rat.target = him
	var farthest: float = -INF
	for i: int in 60 * 20:
		_tick(rat)
		farthest = maxf(farthest, rat.position.x)
		if rat.mode == RatScript.Mode.CHASE and i > 60 * 15:
			break
	check(farthest <= rat.leash_right + 0.05, "chasing him to the very end of the loft it stops at %.2f (leash %.2f, loft ends %.2f)" % [farthest, rat.leash_right, loft.right])
	check(rat.position.y >= rat.loft_top - 0.01, "and it never drops below the loft")
	# And on the other side: him standing left of the pocket wall.
	var rat2: RatScript = _rat()
	rat2.target = _him(Vector3(rat2.leash_left + 3.0, rat2.loft_top + 0.32, 0.0))
	var least: float = INF
	for i: int in 60 * 10:
		_tick(rat2)
		least = minf(least, rat2.position.x)
	check(least >= rat2.leash_left - 0.1, "it does not follow him through the binders' wall (lowest x %.2f, leash %.2f)" % [least, rat2.leash_left])


func test_switched_off_it_holds_perfectly_still() -> void:
	var rat: RatScript = _rat()
	var him: Him = _him(_on_loft(rat.position.x + 4.0))
	rat.target = him
	rat.set_enabled(false)
	var at: Vector3 = rat.position
	var mode: int = rat.mode
	_tick(rat, 120)
	check(rat.position == at and rat.mode == mode and him.hurts.is_empty(), "off: no walking, no deciding, no bite")
	rat.set_enabled(true)
	_tick(rat, 3)
	check(rat.mode != mode, "on again: it carries on")


func test_the_rat_never_goes_near_the_steamer() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var desk: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_desk")
	var rat: RatScript = _rat()
	var highest: float = -INF
	rat.target = _him(_on_loft(rat.position.x + 10.0))
	for i: int in 60 * 30:
		_tick(rat)
		highest = maxf(highest, rat.position.y)
	check(highest < desk.top - 5.0, "it never gets near the desk top where the 찜기 is (highest feet %.2f, the desk top %.2f)" % [highest, desk.top])
	check(rat.position.x <= rat.leash_right, "(and never past its leash)")
