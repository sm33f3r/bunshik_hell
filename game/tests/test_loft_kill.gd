extends "res://tests/base_test.gd"
## Task 3c-iii-a2-4 (killing the loft rat), fast checks on fresh instances (no autoload, no physics world): the snap trap (size, bait, one snap, on him: 2 hearts, the 1.5 s pin
## and the wiggle; on the rat: the jaws over the plate), the mozzarella crumb (his push, the fall off the desk, the stop at a wall, the bait pad), the rat smelling a baited trap
## (range) and going for it, a chasing rat crossing an unbaited trap, the crush (the reaction row, the drop zone against the rat's body), the gore (spray, flying teeth that go,
## splats that stay) and the body (a low standable prop that blocks neither the passage nor the hole), the reset of a life, switched-off pieces, and the graph passing with each
## way past the rat alone (and failing with none, or with a way built wrong). Real input, the real room and the real physics: physics/test_loft_kill_run.gd.

const RatScript := preload("res://enemies/loft_rat.gd")
const RatDefScript := preload("res://enemies/loft_rat_def.gd")
const TrapScript := preload("res://hazards/snap_trap.gd")
const TrapDefScript := preload("res://hazards/snap_trap_def.gd")
const CrumbScript := preload("res://hazards/loft_crumb.gd")
const GoreScript := preload("res://hazards/rat_gore.gd")
const GoreDefScript := preload("res://hazards/rat_gore_def.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const LoftDefScript := preload("res://hazards/manager_loft_def.gd")
const Layers := preload("res://systems/layers.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")

const RAT_PATH := "res://data/enemies/loft_rat.tres"
const TRAP_PATH := "res://data/loft/snap_trap.tres"
const DT: float = 1.0 / 60.0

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


func _tdef() -> TrapDefScript:
	return load(TRAP_PATH) as TrapDefScript


func _rdef() -> RatDefScript:
	return load(RAT_PATH) as RatDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), anchor)


func _plat(id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(_placed(), id)


## x of a real-cm place along the loft floor.
func _at_cm(cm: float) -> float:
	return _plat("k4_loft").left + cm * _m()


func _surfaces() -> Array[HopRouteScript.Surface]:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var loft: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_loft")
	var out: Array[HopRouteScript.Surface] = []
	for s: HopRouteScript.Surface in HopRouteScript.surfaces_from(placed):
		if s.is_floor or s.top < loft.top - 0.05 or s.right < loft.left or s.left > loft.right:
			continue
		out.append(s)
	return out


func _spawn_entry(group: String) -> Resource:
	for entry: Resource in _layout().section("kitchen_k4").spawns:
		if entry.group == group:
			return entry
	return null


## A fresh rat on the loft floor at `at_x` (metres), configured as the section builder would, its body built.
func _rat(at_x: float = INF, life: int = 1) -> RatScript:
	var rat: RatScript = RatScript.new()
	_nodes.append(rat)
	rat.def = _rdef()
	rat.m_per_cm = _m()
	rat.setup()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	rat.configure(loft.left, loft.right, loft.top, 0.5 * (loft.right + _plat("k4_loft_end").left), _surfaces(), 7, life, _plat("k4_loft_end").left)
	rat._build_body()
	rat.position = rat.home if at_x == INF else Vector3(at_x, loft.top, 0.0)
	return rat


## The trap where the layout puts it (its spawn: 0.02 over the loft floor), built.
func _trap() -> TrapScript:
	var trap: TrapScript = TrapScript.new()
	_nodes.append(trap)
	trap.def = _tdef()
	trap.m_per_cm = _m()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	trap.position = Vector3(LayoutGeometryScript.item_x(_placed(), _spawn_entry("loft_trap"), _layout()), loft.top + 0.02, 0.0)
	trap._build()
	return trap


func _crumb(at: Vector3) -> CrumbScript:
	var crumb: CrumbScript = CrumbScript.new()
	_nodes.append(crumb)
	crumb.def = _tdef()
	crumb.m_per_cm = _m()
	crumb.position = at
	crumb._build()
	return crumb


## A stand-in for the floors under a crumb: the desk's top up to its right end, the loft floor beyond it, and the loft box's wall.
func _floors(crumb: CrumbScript) -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var box: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	crumb.ground_fn = func(x: float, from_y: float, to_y: float) -> float:
		for top: float in ([desk.top] if x >= desk.left and x <= desk.right else []) + ([loft.top] if x >= loft.left and x <= loft.right else []):
			if top <= from_y + 0.0001 and top >= to_y - 0.0001:
				return top
		return NAN
	crumb.wall_fn = func(from_x: float, to_x: float, _y: float) -> float:
		var edge: float = box.left
		return edge if from_x < edge and to_x >= edge else NAN


## A body walking at `vx` that pushes: a real Ddeok scene instance (not in a tree), standing where `at` says (his middle).
func _him(at: Vector3, vx: float = 0.0) -> CharacterBody3D:
	var him: CharacterBody3D = (load("res://player/ddeok.tscn") as PackedScene).instantiate() as CharacterBody3D
	_nodes.append(him)
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	him.set("game_state", state)
	him.position = at
	him.velocity = Vector3(vx, 0.0, 0.0)
	return him


func _hearts(him: CharacterBody3D) -> int:
	return (him.get("game_state") as GameStateScript).hearts


## What gravity does in the real scene: a walker that steps off an edge drops to the highest surface under its middle.
func _settle(rat: RatScript) -> void:
	if rat.is_hopping():
		return
	var best: float = _plat("k4_loft").top
	for s: HopRouteScript.Surface in rat.surfaces:
		if rat.position.x >= s.left and rat.position.x <= s.right and s.top <= rat.position.y + 0.02 and s.top > best:
			best = s.top
	rat.position.y = best


func _tick(rat: RatScript, trap: TrapScript = null, n: int = 1) -> void:
	for i: int in n:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT
		_settle(rat)
		if trap != null:
			trap.step(DT)


# --- The numbers --------------------------------------------------------------------------------------------------

func test_the_defs_load_and_pass_their_own_checks() -> void:
	check(_tdef() != null and _tdef().problems().is_empty(), "the trap's def: " + str(_tdef().problems()))
	var gore: GoreDefScript = _rdef().gore as GoreDefScript
	check(gore != null and gore.problems().is_empty(), "the gore's def: " + str(gore.problems() if gore != null else "none"))
	var tuning: Resource = load(MapFlowScript.TUNING_PATH)
	var rat_problems: Array[String] = _rdef().problems(float(tuning.get("max_speed")), float(tuning.get("roll_speed")))
	check(rat_problems.is_empty(), "the rat's def: " + str(rat_problems))


func test_the_trap_is_ten_by_five_centimetres_at_his_scale() -> void:
	var trap: TrapScript = _trap()
	var plate: MeshInstance3D = trap.get_node("Plate") as MeshInstance3D
	var size: Vector3 = (plate.mesh as BoxMesh).size
	check(absf(size.x - 10.0 * _m()) < 0.001 and absf(size.z - 5.0 * _m()) < 0.001, "the plate is 10 x 5 cm = %.2f x %.2f m (got %.2f x %.2f)" % [10.0 * _m(), 5.0 * _m(), size.x, size.z])
	check(absf(trap.right_x() - trap.left_x() - 10.0 * _m()) < 0.001, "its plate spans 10 cm along the lane")
	print("      [a2-4] snap trap %.0f x %.0f x %.1f cm = %.2f x %.2f x %.2f m (x%.4f); crumb %.1f x %.1f x %.1f cm" % [
		_tdef().trap_length_cm, _tdef().trap_depth_cm, _tdef().trap_height_cm, 10.0 * _m(), 5.0 * _m(), _tdef().trap_height_cm * _m(), _m(),
		_tdef().crumb_width_cm, _tdef().crumb_height_cm, _tdef().crumb_depth_cm])


func test_the_trap_lies_on_the_open_floor_far_from_the_rats_home() -> void:
	var trap: TrapScript = _trap()
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var box: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	check(trap.left_x() > desk.right and trap.right_x() < box.left, "between the desk's end (%.2f) and the first loft box (%.2f): the plate is %.2f..%.2f" % [desk.right, box.left, trap.left_x(), trap.right_x()])
	var rat: RatScript = _rat()
	check(trap.right_x() < rat.home.x - rat.half_length(), "and far from the rat's home (it sits at %.2f m)" % rat.home.x)
	var sets_off: bool = false
	trap.watch = [rat]
	for i: int in 60 * 40:
		_tick(rat, trap)
		if not trap.armed:
			sets_off = true
			break
	check(not sets_off and rat.alive, "a rat sitting at home for 40 s never sets it off")


# --- The crumb ------------------------------------------------------------------------------------------------------

func test_the_crumb_is_pushed_by_walking_into_it_and_keeps_half_his_speed() -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var crumb: CrumbScript = _crumb(Vector3(desk.left + 5.0, desk.top, 0.0))
	_floors(crumb)
	var him: CharacterBody3D = _him(Vector3(crumb.position.x - 0.5, desk.top + 0.32, 0.0), 5.5)
	crumb.pushers = [him]
	crumb.step(DT)
	check(crumb.pushes == 1, "he pushed it")
	check(absf(crumb.velocity.x - 0.5 * 5.5) < 0.001, "it moves at %.2f m/s: half his walk (the data's push gain)" % crumb.velocity.x)
	check(crumb.position.x > him.position.x + _tdef().body_half_width_m, "and stays ahead of his body (x %.2f, he %.2f)" % [crumb.position.x, him.position.x])
	him.velocity = Vector3.ZERO
	var from: float = crumb.position.x
	for i: int in 60:
		crumb.step(DT)
	var slid: float = crumb.position.x - from
	var expect: float = pow(0.5 * 5.5, 2.0) / (2.0 * _tdef().friction_mps2)
	check(absf(slid - expect) < 0.12 and crumb.velocity.x == 0.0, "he lets go: it slides %.2f m (v^2 / 2 friction = %.2f) and stops" % [slid, expect])


func test_the_crumb_is_not_pushed_from_far_below_from_behind_or_by_a_dead_him() -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var base: Vector3 = Vector3(desk.left + 5.0, desk.top, 0.0)
	var crumb: CrumbScript = _crumb(base)
	_floors(crumb)
	var below: CharacterBody3D = _him(Vector3(base.x - 0.5, desk.top - 2.0, 0.0), 5.5)
	crumb.pushers = [below]
	crumb.step(DT)
	check(crumb.pushes == 0 and crumb.velocity.x == 0.0, "from far below (a different floor) it does not move")
	below.position = Vector3(base.x + 0.5, desk.top + 0.32, 0.0) # he is to its right, walking right: away from it
	below.velocity = Vector3(5.5, 0.0, 0.0)
	crumb.step(DT)
	check(crumb.pushes == 0, "walking away from it does nothing")
	below.velocity = Vector3(-5.5, 0.0, 0.0)
	crumb.step(DT)
	check(crumb.pushes == 1 and crumb.velocity.x < 0.0, "from its other side he pushes it the other way (%.2f m/s)" % crumb.velocity.x)
	crumb.reset()
	var far: CharacterBody3D = _him(Vector3(base.x - 3.0, desk.top + 0.32, 0.0), 5.5)
	crumb.pushers = [far]
	crumb.pushes = 0
	crumb.step(DT)
	check(crumb.pushes == 0, "from 3 m away it does not move")


func test_a_crumb_pushed_off_the_desk_falls_to_the_loft_floor_and_lands_on_the_trap() -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var trap: TrapScript = _trap()
	var crumb: CrumbScript = _crumb(Vector3(desk.right - 1.4, desk.top, 0.0))
	_floors(crumb)
	crumb.traps = [trap]
	var him: CharacterBody3D = _him(Vector3(crumb.position.x - 0.5, desk.top + 0.32, 0.0), 5.5)
	crumb.pushers = [him]
	var edge_t: float = -1.0
	var t: float = 0.0
	for i: int in 60 * 4:
		if crumb.supported or crumb.on_trap != null:
			him.position.x += him.velocity.x * DT
		else:
			him.velocity = Vector3.ZERO
		crumb.step(DT)
		t += DT
		if edge_t < 0.0 and not crumb.supported:
			edge_t = t
		if crumb.on_trap != null:
			break
	check(crumb.on_trap == trap and trap.baited and trap.crumb == crumb, "it came to rest on the trap and is its bait (x %.2f, plate %.2f..%.2f)" % [crumb.position.x, trap.left_x(), trap.right_x()])
	check(absf(crumb.position.y - (trap.top_y())) < 0.01, "on the pad, on top of the plate")
	check(edge_t > 0.0, "it fell off the desk first (%.2f s in)" % edge_t)
	var expect: float = _tdef().landing_past_edge_m(5.5, desk.top - loft.top)
	print("      [a2-4] a crumb pushed off the desk at his walk lands %.2f m (%.0f cm) past its edge (the plate is %.2f..%.2f m past it)" % [
		expect, expect / _m(), trap.left_x() - desk.right, trap.right_x() - desk.right])


func test_a_crumb_that_overshoots_stops_at_the_loft_box_and_one_that_is_short_stays_loose() -> void:
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var box: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var trap: TrapScript = _trap()
	var crumb: CrumbScript = _crumb(Vector3(trap.right_x() + 0.3, loft.top, 0.0))
	_floors(crumb)
	crumb.traps = [trap]
	crumb.velocity.x = 12.0 # (a hard shove: the push itself never goes past 6 m/s)
	for i: int in 120:
		crumb.step(DT)
	check(crumb.on_trap == null and not trap.baited, "past the plate it is not caught")
	check(absf(crumb.position.x - (box.left - crumb.half_width())) < 0.01 and crumb.velocity.x == 0.0, "and it stops against the box (x %.2f, the wall at %.2f)" % [crumb.position.x, box.left])
	var short: CrumbScript = _crumb(Vector3(trap.left_x() - 1.5, loft.top, 0.0))
	_floors(short)
	short.traps = [trap]
	short.velocity.x = 2.0
	for i: int in 120:
		short.step(DT)
	check(short.on_trap == null and short.position.x < trap.left_x() and short.velocity.x == 0.0, "a short push stops before the plate (x %.2f, the plate from %.2f)" % [short.position.x, trap.left_x()])
	check(not short.is_inside_tree() and short.supported, "it lies on the floor, loose")


func test_a_crumb_that_falls_out_of_the_world_comes_back_to_its_start() -> void:
	var crumb: CrumbScript = _crumb(Vector3(10.0, 5.0, 0.0))
	crumb._start = crumb.position
	crumb.ground_fn = func(_x: float, _a: float, _b: float) -> float: return NAN
	var lowest: float = INF
	var back: bool = false
	for i: int in 60 * 8:
		crumb.step(DT)
		lowest = minf(lowest, crumb.position.y)
		if lowest < 5.0 - 30.0 and crumb.position.y > 5.0 - 1.0:
			back = true
			break
	check(back, "with nothing under it for ever it fell to y %.1f and was put back at its start (y 5.0)" % lowest)


# --- The trap on the rat ------------------------------------------------------------------------------------------

func test_a_baited_trap_is_smelled_within_the_range_and_not_beyond_it() -> void:
	var trap: TrapScript = _trap()
	var rat: RatScript = _rat(_at_cm(296.0))
	rat.smell_traps = [trap]
	check(rat.smelled_trap() == null, "an unbaited trap is not smelled")
	trap.bait_with(_crumb(Vector3.ZERO))
	var near: float = absf(trap.center_x() - rat.position.x)
	check(rat.smelled_trap() == trap, "baited, %.1f m away: smelled (the range is %.1f m)" % [near, _rdef().smell_range_m])
	rat.position.x = trap.center_x() + _rdef().smell_range_m + 0.5
	check(rat.smelled_trap() == null, "just past the range (%.1f m): not smelled" % (_rdef().smell_range_m + 0.5))
	rat.position.x = trap.center_x() + _rdef().smell_range_m - 0.5
	check(rat.smelled_trap() == trap, "just inside it: smelled")
	rat.position.x = rat.home.x
	check(rat.smelled_trap() == trap, "from its home, %.1f m down the passage: smelled too (it leaves home for bait)" % absf(rat.home.x - trap.center_x()))
	rat.position.x = _at_cm(296.0)
	rat.mode = RatScript.Mode.BLIND
	check(rat.smelled_trap() == null, "blind: it smells nothing")
	rat.mode = RatScript.Mode.HOME
	trap.armed = false
	check(rat.smelled_trap() == null, "a snapped trap is not smelled")


func test_the_rat_smells_the_bait_goes_for_it_over_the_loft_boxes_and_dies_in_the_trap() -> void:
	var trap: TrapScript = _trap()
	var rat: RatScript = _rat(_at_cm(296.0))
	rat.position.x = _at_cm(296.0)
	rat.smell_traps = [trap]
	trap.watch = [rat]
	rat.mode = RatScript.Mode.HOME
	trap.bait_with(_crumb(Vector3.ZERO))
	_tick(rat, trap)
	check(rat.mode == RatScript.Mode.BAIT and rat.baits == 1 and rat.bait_trap == trap, "it smells it at once and goes for it (mode %d)" % rat.mode)
	var frames_used: int = 0
	for i: int in 60 * 30:
		_tick(rat, trap)
		frames_used = i
		if not rat.alive:
			break
	check(not rat.alive and rat.death_cause == "trap", "the trap snapped on its jaws: it died of the trap after %.1f s (cause '%s')" % [float(frames_used) * DT, rat.death_cause])
	check(not trap.armed and trap.victim == rat and trap.snaps == 1, "one snap, on the rat")
	check(rat.mouth_x() >= trap.left_x() - 0.01 and rat.mouth_x() <= trap.right_x() + 0.01, "its mouth (x %.2f) is over the plate (%.2f..%.2f)" % [rat.mouth_x(), trap.left_x(), trap.right_x()])
	print("      [a2-4] the baited trap killed the rat %.1f s after it smelled it (from %.1f m away)" % [float(frames_used) * DT, absf(_at_cm(296.0) - trap.center_x())])


func test_he_wins_the_rats_attention_over_the_bait() -> void:
	var trap: TrapScript = _trap()
	var rat: RatScript = _rat(_at_cm(296.0))
	rat.position.x = _at_cm(296.0)
	rat.smell_traps = [trap]
	trap.bait_with(_crumb(Vector3.ZERO))
	rat.mode = RatScript.Mode.BAIT
	rat.bait_trap = trap
	var him: CharacterBody3D = _him(Vector3(rat.position.x + rat.half_length() + 3.0, _plat("k4_loft").top + 0.32, 0.0))
	rat.target = him
	_tick(rat)
	check(rat.mode == RatScript.Mode.CHASE, "it sees him: it chases him, not the bait (mode %d)" % rat.mode)


func test_a_rat_chasing_him_across_an_unbaited_trap_is_caught() -> void:
	var trap: TrapScript = _trap()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var rat: RatScript = _rat(trap.right_x() + 8.0)
	trap.watch = [rat]
	var him: CharacterBody3D = _him(Vector3(trap.left_x() - 3.0, loft.top + 0.32, 0.0))
	rat.target = him
	rat.mode = RatScript.Mode.CHASE
	rat.facing = -1.0
	check(not trap.baited, "no bait")
	for i: int in 60 * 6:
		_tick(rat, trap)
		if not rat.alive:
			break
	check(not rat.alive and trap.victim == rat and rat.death_cause == "trap", "it ran across the plate after him and the bar caught its jaws (died: %s, x %.2f, plate %.2f..%.2f)" % [not rat.alive, rat.position.x, trap.left_x(), trap.right_x()])


func test_a_rat_in_the_air_over_the_plate_does_not_set_it_off() -> void:
	var trap: TrapScript = _trap()
	var rat: RatScript = _rat()
	rat.facing = 1.0 # facing right: the middle of its mouth is ahead of its middle
	rat.position.x = trap.center_x() - (rat.half_length() - rat.jaw_length() * 0.5)
	trap.watch = [rat]
	rat._hop = RatScript.Hop.AIR
	trap.step(DT)
	check(trap.armed and rat.alive, "mid-hop over it: nothing happens")
	rat._hop = RatScript.Hop.NONE
	rat.position.y += 1.0
	trap.step(DT)
	check(trap.armed, "a metre above the floor (on a box): nothing happens")
	rat.position.y -= 1.0
	trap.step(DT)
	check(not trap.armed and not rat.alive, "on its feet on the floor, the mouth over the plate: the trap goes off")


func test_the_rat_dies_of_the_table_and_not_of_the_trap_scripts_own_rule() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	check_eq(table.lookup("trap", "rat")["reaction"], "kill", "rat x trap: kill")
	check_eq(table.lookup("heavy_object", "rat")["reaction"], "kill", "rat x heavy object: kill")
	for material: String in table.entries:
		if material != "rat":
			check(table.lookup("trap", material)["reaction"] == "absorb", "the trap does nothing to '%s' in the table" % material)
	var rat: RatScript = _rat()
	var result: Dictionary = rat.receive_attack("trap", 1.0, {"by_ddeok": false})
	check(result["killed"] and not rat.alive and not rat.credit_ddeok, "a trap kill is not credited to the 떡")


# --- The trap on him ------------------------------------------------------------------------------------------------

func test_stepping_on_the_trap_costs_two_hearts_pins_him_and_a_wiggle_frees_him() -> void:
	var trap: TrapScript = _trap()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: CharacterBody3D = _him(Vector3(trap.center_x(), loft.top + 0.32, 0.0))
	trap.watch = [him]
	var before: int = _hearts(him)
	trap.step(DT)
	check(not trap.armed and trap.victim == him and trap.snaps == 1, "it went off on him")
	check_eq(_hearts(him), before - 4, "2 hearts (4 half-hearts)")
	check(him.get("stuck") != null and trap.pins(him), "he is pinned by it")
	var pin: Variant = him.get("stuck")
	for i: int in 3:
		pin.press(-1 if i % 2 == 0 else 1)
	check(not pin.released, "three alternations are not enough")
	pin.press(1)
	check(pin.released and pin.reason == "wiggle", "the fourth frees him: a wiggle")
	trap.step(DT)
	check_eq(_hearts(him), before - 4, "and it never goes off again (one snap per life)")


func test_the_pin_lasts_one_and_a_half_seconds_without_a_wiggle_and_hits_do_not_free_him() -> void:
	var trap: TrapScript = _trap()
	var him: CharacterBody3D = _him(Vector3(trap.center_x(), _plat("k4_loft").top + 0.32, 0.0))
	trap.watch = [him]
	trap.step(DT)
	var pin: Variant = him.get("stuck")
	for i: int in 5:
		pin.enemy_hit()
	check(not pin.released, "five hits on him do not free him (the pin is for the clock and the wiggle)")
	var ticks: int = 0
	while not pin.released and ticks < 600:
		pin.tick(DT)
		ticks += 1
	check(pin.released and pin.reason == "timeout" and absf(float(ticks) * DT - 1.5) < 0.05, "it lets go after %.2f s (1.5 s)" % (float(ticks) * DT))


func test_a_jump_clears_the_trap_and_a_dead_or_held_him_does_not_set_it_off() -> void:
	var trap: TrapScript = _trap()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: CharacterBody3D = _him(Vector3(trap.center_x(), loft.top + 0.32 + 0.5, 0.0)) # his feet half a metre up
	trap.watch = [him]
	trap.step(DT)
	check(trap.armed, "his feet 0.5 m over the floor: the plate is 0.38 m high, he is clear")
	him.position.y = loft.top + 0.32 + trap.top_y() - trap.floor_y() - 0.02
	trap.step(DT)
	check(not trap.armed, "his feet just under the plate's top: it goes off")
	var trap2: TrapScript = _trap()
	var held: CharacterBody3D = _him(Vector3(trap2.center_x(), loft.top + 0.32, 0.0))
	held.set("held_by", Node.new())
	_nodes.append(held.get("held_by"))
	trap2.watch = [held]
	trap2.step(DT)
	check(trap2.armed, "held by something else: it does not go off")
	var side: CharacterBody3D = _him(Vector3(trap2.right_x() + _tdef().body_half_width_m + 0.1, loft.top + 0.32, 0.0))
	held.set("held_by", null)
	trap2.watch = [side]
	trap2.step(DT)
	check(trap2.armed, "beside the plate (past his footprint): nothing")
	side.position.x = trap2.right_x() + _tdef().body_half_width_m - 0.05
	trap2.step(DT)
	check(not trap2.armed, "his footprint over its end: it goes off")


func test_a_switched_off_trap_and_crumb_stand_still() -> void:
	var trap: TrapScript = _trap()
	var him: CharacterBody3D = _him(Vector3(trap.center_x(), _plat("k4_loft").top + 0.32, 0.0))
	trap.watch = [him]
	trap.set_enabled(false)
	trap.step(DT)
	check(trap.armed, "off: it sets nothing off")
	trap.set_enabled(true)
	var crumb: CrumbScript = _crumb(Vector3(0.0, 0.0, 0.0))
	crumb.velocity.x = 3.0
	_floors(crumb)
	crumb.ground_fn = func(_x: float, _a: float, _b: float) -> float: return 0.0
	crumb.set_enabled(false)
	crumb.step(DT)
	check(crumb.position.x == 0.0, "an off crumb does not slide")
	crumb.set_enabled(true)
	crumb.step(DT)
	check(crumb.position.x > 0.0, "and slides again when it is on")


# --- The crush ------------------------------------------------------------------------------------------------------

func test_the_stapler_is_a_real_stapler_with_no_text_and_no_cost() -> void:
	var def: EnvSpecialDefScript = load("res://data/env_specials/heavy_stapler.tres") as EnvSpecialDefScript
	check(def != null and def.is_heavy_object(), "a heavy object")
	check(def.width_cm == 14.0 and def.height_cm == 5.0, "14 x 5 cm like a desk stapler")
	check(def.display_name == "" and def.natrium_cost == 0, "no name (no text) and no 나트륨 to push it")
	var item: Resource = null
	for fixture: Resource in _layout().section("kitchen_k4").fixtures:
		if fixture.kind == "heavy_object":
			item = fixture
	check(item != null and item.def == def and item.width_cm == def.width_cm and item.height_cm == def.height_cm and item.drop_platform_id == "k4_loft", "it is placed on the loft, its size matches its def, it drops to the loft floor")


func test_the_drop_zone_covers_the_rat_that_stands_in_the_passages_mouth_and_nothing_else() -> void:
	var item: Resource = null
	for fixture: Resource in _layout().section("kitchen_k4").fixtures:
		if fixture.kind == "heavy_object":
			item = fixture
	var x: float = LayoutGeometryScript.item_x(_placed(), item, _layout())
	var half: float = item.width_cm * _m() * 0.5
	var shelf: LayoutGeometryScript.Placed = _plat("k4_loft_shelf")
	check(x + half <= shelf.left, "the drop (%.2f..%.2f m) is left of the slab (%.2f m): it does not fall through it" % [x - half, x + half, shelf.left])
	var rat: RatScript = _rat(x)
	var rat_box: Rect2 = Rect2(rat.position.x - rat.half_length(), rat.position.y, rat.body_size().x, rat.body_size().y)
	var drop: Rect2 = Rect2(x - half, rat.position.y, half * 2.0, item.height_cm * _m())
	check(rat_box.intersects(drop), "a rat at the zone's middle is under it")
	rat.position.x = x + half + rat.half_length() + 0.3
	rat_box = Rect2(rat.position.x - rat.half_length(), rat.position.y, rat.body_size().x, rat.body_size().y)
	check(not rat_box.intersects(drop), "a rat standing past it (%.1f m) is not" % (rat.position.x - x))
	check(x + half > rat.leash_left - rat.half_length(), "the rat can be lured to the zone (its leash reaches %.2f m, the zone to %.2f m)" % [rat.leash_left, x + half])
	print("      [a2-4] the stapler: %.0f x %.0f cm, at %.0f cm along the loft (%.2f m), %.1f m over the floor; the shelf starts at %.0f cm" % [
		item.width_cm, item.height_cm, (x - _plat("k4_loft").left) / _m(), x, item.mount_cm * _m(), (shelf.left - _plat("k4_loft").left) / _m()])


func test_a_hit_by_the_heavy_object_kills_and_no_hit_does_not() -> void:
	var rat: RatScript = _rat()
	check(rat.alive, "no hit: alive")
	var result: Dictionary = rat.receive_attack("heavy_object", 1.0, {"pin_s": 1.0, "pin_points": 0, "pin_width_m": 2.4})
	check(result["killed"] and not rat.alive and rat.death_cause == "crush" and not rat.is_pinned(), "a hit by the heavy object: it dies (the crush), pinned by nothing")


# --- Death: the gore and the body ---------------------------------------------------------------------------------

func test_a_death_by_the_trap_sprays_blood_throws_teeth_and_leaves_splats_and_a_crushed_jaw() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("trap", -1.0, {"by_ddeok": false})
	check(not rat.alive and rat.death_cause == "trap", "dead of the trap")
	var gore: GoreScript = rat.gore as GoreScript
	check(gore != null and gore.get_parent() == rat, "gore is built, a child of the rat (it goes with it)")
	var d: GoreDefScript = _rdef().gore as GoreDefScript
	check(gore.droplet_count >= d.spray_droplets_min and gore.droplet_count <= d.spray_droplets_max, "a spray of %d blood droplets" % gore.droplet_count)
	check_eq(gore.teeth.size(), d.teeth_count, "teeth fly out as separate pieces")
	check(gore.splats.size() >= d.splats_min and gore.splats.size() <= d.splats_max, "%d blood splats on the floor" % gore.splats.size())
	var blood: StandardMaterial3D = (gore.get_node("Spray") as CPUParticles3D).material_override as StandardMaterial3D
	check(blood.albedo_color.r > 0.4 and blood.albedo_color.g < 0.15 and blood.albedo_color.b < 0.15, "the blood is red")
	var jaw_scale: float = (rat.get_node("Visual/Flip/Head/UpperJaw") as Node3D).scale.x
	check(absf(jaw_scale - d.crushed_jaw_scale) < 0.001 and (rat.get_node("Visual/Flip") as Node3D).scale.y < 0.5, "the jaw is crushed (x%.2f) and it lies low (y%.2f)" % [jaw_scale, (rat.get_node("Visual/Flip") as Node3D).scale.y])
	check(not (rat.get_node("Visual/Flip/Head/UpperJaw/Incisor0") as Node3D).visible and not (rat.get_node("Visual/Flip/Head/LowerJaw/Tooth0") as Node3D).visible, "its teeth are gone from its mouth")


func test_a_death_by_the_object_flattens_the_body() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("heavy_object", 1.0, {})
	var flip: Node3D = rat.get_node("Visual/Flip") as Node3D
	var d: GoreDefScript = _rdef().gore as GoreDefScript
	check(absf(flip.scale.y - d.flatten_scale.y) < 0.001 and absf(absf(flip.scale.x) - d.flatten_scale.x) < 0.001, "flat (y x%.2f, wider x%.2f)" % [flip.scale.y, absf(flip.scale.x)])
	check((rat.get_node("Visual/Flip/Head/UpperJaw") as Node3D).scale.x == 1.0, "the jaw is whole: it is the body that is crushed")
	check(rat.gore != null and (rat.gore as GoreScript).cause == "crush", "its gore knows the crush")


func test_the_teeth_are_short_lived_and_the_splats_stay_until_his_next_death() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("trap", 1.0, {})
	var gore: GoreScript = rat.gore as GoreScript
	var d: GoreDefScript = _rdef().gore as GoreDefScript
	var splats: int = gore.splats.size()
	for i: int in int(d.teeth_life_s * 0.5 / DT):
		gore.step(DT)
	check_eq(gore.teeth.size(), d.teeth_count, "half way through their life the teeth are still flying")
	var low: float = INF
	for piece: Dictionary in gore.teeth:
		low = minf(low, (piece["node"] as Node3D).position.y)
	check(low > -rat.body_height * 2.0, "and none has fallen through the floor")
	for i: int in int(d.teeth_life_s * 0.6 / DT):
		gore.step(DT)
	check_eq(gore.teeth.size(), 0, "past %.1f s every tooth is gone" % d.teeth_life_s)
	check_eq(gore.teeth_total, d.teeth_count, "(and it remembers how many flew)")
	for i: int in 60 * 120:
		gore.step(DT)
	check_eq(gore.splats.size(), splats, "after two minutes every splat is still there")
	var visible_splats: int = 0
	for splat: MeshInstance3D in gore.splats:
		if splat.is_inside_tree() or splat.get_parent() == gore:
			visible_splats += 1
	check_eq(visible_splats, splats, "(and on the floor)")


func test_switched_off_gore_hangs_where_it_is() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("trap", 1.0, {})
	var gore: GoreScript = rat.gore as GoreScript
	rat.set_enabled(false)
	var first: Vector3 = (gore.teeth[0]["node"] as Node3D).position
	for i: int in 120:
		gore.step(DT)
	check(gore.age == 0.0 and (gore.teeth[0]["node"] as Node3D).position == first, "off: nothing ages, nothing flies")
	rat.set_enabled(true)
	gore.step(DT)
	check(gore.age > 0.0, "on: it carries on")


func test_the_body_is_a_low_standable_prop_in_the_world_layer() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("trap", 1.0, {})
	var corpse: StaticBody3D = rat.corpse
	check(corpse != null and corpse.get_parent() == rat and corpse.collision_layer == Layers.WORLD, "a static body on the world layer: he stands on it")
	var shape: BoxShape3D = (corpse.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	check(absf(shape.size.y - _rdef().corpse_trap_height_cm * _m()) < 0.001, "%.1f cm = %.2f m high" % [_rdef().corpse_trap_height_cm, shape.size.y])
	check(absf((corpse.get_node("CollisionShape3D") as CollisionShape3D).position.y - shape.size.y * 0.5) < 0.001, "standing on the floor")
	var crushed: RatScript = _rat()
	crushed.receive_attack("heavy_object", 1.0, {})
	var flat: BoxShape3D = (crushed.corpse.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	check(flat.size.y < shape.size.y and absf(flat.size.y - _rdef().corpse_crush_height_cm * _m()) < 0.001, "flat under the object: %.2f m high (lower than the trap's %.2f m)" % [flat.size.y, shape.size.y])


func test_the_body_blocks_neither_the_passage_nor_the_hole() -> void:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var shelf: LayoutGeometryScript.Placed = _plat("k4_loft_shelf")
	var clearance: float = shelf.top - shelf.thickness - loft.top
	var feet_most: float = clearance - ProgressGraphScript.STANDING_HEIGHT_M
	for cm: float in [_rdef().corpse_trap_height_cm, _rdef().corpse_crush_height_cm]:
		check(cm * _m() < feet_most - 0.2, "a body %.2f m high is a prop he can hop even under the shelf (his feet reach %.2f m there)" % [cm * _m(), feet_most])
		check(cm * _m() < _reach().jump_height * 0.3, "(and far under a jump)")
	# Where it can lie furthest: at the rat's right leash, either cause.
	var far: RatScript = _rat()
	far.position.x = far.leash_right
	far.receive_attack("heavy_object", 1.0, {})
	var shape: BoxShape3D = (far.corpse.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var end: float = far.position.x + shape.size.x * 0.5
	check(end < loft.right - 0.2, "lying at its farthest right it ends %.2f m before the hole (the last board ends at %.2f m)" % [loft.right - end, loft.right])
	check(shelf.right >= loft.right - 0.01 and absf(far.position.y - loft.top) < 0.001, "and the shelf still runs to the last board (%.3f, the board ends at %.3f)" % [shelf.right, loft.right])


# --- A new life ---------------------------------------------------------------------------------------------------

func test_a_reset_brings_the_rat_back_whole_without_body_or_gore() -> void:
	var rat: RatScript = _rat()
	rat.receive_attack("trap", 1.0, {})
	check(rat.corpse != null and rat.gore != null, "the remains stand")
	var corpse: Object = rat.corpse
	var gore: Object = rat.gore
	rat.reset()
	check(rat.alive and rat.corpse == null and rat.gore == null and rat.death_cause == "", "alive again, no body, no gore")
	check(not is_instance_valid(corpse) and not is_instance_valid(gore), "(both freed)")
	check((rat.get_node("Visual/Flip") as Node3D).scale == Vector3(1.0, 1.0, 1.0) or (rat.get_node("Visual/Flip") as Node3D).scale == Vector3(-1.0, 1.0, 1.0), "the picture is whole again")
	check((rat.get_node("Visual/Flip/Head/UpperJaw/Incisor0") as Node3D).visible and (rat.get_node("Visual/Flip/Head/UpperJaw") as Node3D).scale.x == 1.0, "teeth back, jaw whole")
	check(rat.mode == RatScript.Mode.HOME and rat.baits == 0 and rat.bait_trap == null, "at home, no bait in mind")


func test_the_trap_the_crumb_and_the_rat_are_spawns_so_a_death_builds_them_new() -> void:
	for group: String in ["loft_trap", "loft_crumb", "loft_rat"]:
		var entry: Resource = _spawn_entry(group)
		check(entry != null and entry.scene != null, "'%s' is a spawn of the section (built anew each life)" % group)
		check(entry != null and not entry.required_for_progress, "'%s' is not required for progress (nothing waits for it to come back)" % group)
	var fresh: TrapScript = _trap()
	check(fresh.armed and not fresh.baited and fresh.crumb == null and fresh.victim == null and fresh.snaps == 0, "a new trap is armed, unbaited, unused")
	var crumb: CrumbScript = (load("res://hazards/loft_crumb.tscn") as PackedScene).instantiate() as CrumbScript
	_nodes.append(crumb)
	check(crumb.on_trap == null and crumb.velocity == Vector2.ZERO and crumb.pushes == 0, "and a new crumb is loose and still")
	var staple: Resource = null
	for fixture: Resource in _layout().section("kitchen_k4").fixtures:
		staple = fixture
	check(staple != null and not staple.required_for_progress, "the stapler is a fixture (reset_fixtures puts it back each life) and nothing needs it")


func test_the_gameplay_pieces_are_built_in_the_room_as_hazards_and_pass_the_lane_rules() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane_depth: float = _data().dims().counter_depth_cm * _m()
	await tree.process_frame
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, placed, _m(), lane_depth)
	builder.spawn_section("kitchen_k4")
	var trap: TrapScript = tree.get_first_node_in_group("snap_traps") as TrapScript
	var crumb: CrumbScript = tree.get_first_node_in_group("loft_crumbs") as CrumbScript
	check(trap != null and crumb != null and trap.is_in_group("hazards") and crumb.is_in_group("hazards"), "built with the section, in the group 'hazards'")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	check(absf(trap.position.y - (loft.top + 0.02)) < 0.001 and trap.position.x > desk.right and absf(trap.center_x() - _at_cm(218.0)) < 0.05, "the trap on the loft floor at 218 cm (x %.2f)" % trap.center_x())
	check(absf(crumb.position.y - (desk.top + 0.02)) < 0.001 and crumb.position.x > desk.left and crumb.position.x < desk.right, "the crumb on the desk (x %.2f, the desk %.2f..%.2f)" % [crumb.position.x, desk.left, desk.right])
	var staple: Node3D = builder.fixture_nodes["heavy_k4_stapler"] as Node3D
	check(staple != null and absf(staple.get("floor_y") - loft.top) < 0.001 and absf(staple.global_position.y - (loft.top + 16.0 * _m())) < 0.01, "the stapler stands 16 cm over the loft floor and drops to the loft floor")
	check(staple.global_position.z < -lane_depth * 0.5, "behind the lane (z %.2f)" % staple.global_position.z)
	check(builder.get_node_or_null("Shelf_k4_loft") != null, "on a plank behind the lane (decor)")
	check(staple.get_node_or_null("Label3D") == null and staple.get("_label") == null, "no text on it")
	var offenders: Array[String] = LaneRulesScript.offenders(builder, lane_depth)
	check(offenders.is_empty(), "lane rules: " + str(offenders))
	check(trap.has_method("set_enabled") and crumb.has_method("set_enabled") and staple.has_method("reset"), "all switchable and resettable")


# --- The graph ----------------------------------------------------------------------------------------------------

func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())


## A copy of the layout with only these ways past the rat built: any of "blind" (the dish), "trap" (trap and crumb), "crush" (the stapler).
func _only(ways: Array[String]) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_k4")
	var kept: Array = []
	for entry: Resource in section.spawns:
		var drop: bool = (entry.group == "loft_dish" and not ways.has("blind")) or ((entry.group == "loft_trap" or entry.group == "loft_crumb") and not ways.has("trap"))
		drop = drop or (entry.group == "loft_crawl" and not ways.has("crawl"))
		if not drop:
			kept.append(entry)
	section.spawns.clear()
	for entry: Resource in kept:
		section.spawns.append(entry)
	if not ways.has("crush"):
		section.fixtures.clear()
	return layout


func test_the_real_layout_has_all_three_ways_and_the_graph_passes() -> void:
	var def: LoftDefScript = load("res://data/loft/manager_loft.tres") as LoftDefScript
	var ways: Array[String] = ProgressGraphScript.ways_past(_layout(), def)
	check(ways.has("blind") and ways.has("trap") and ways.has("crush"), "blind, trap and crush are all built: " + str(ways))
	check(_problems(_layout()).is_empty(), "loft problems: " + str(_problems(_layout())))


func test_the_graph_passes_with_any_one_way_alone() -> void:
	for way: String in ["blind", "trap", "crush"]:
		var one: Array[String] = [way]
		var layout: MapLayoutScript = _only(one)
		var def: LoftDefScript = load("res://data/loft/manager_loft.tres") as LoftDefScript
		check_eq(ProgressGraphScript.ways_past(layout, def), one, "only '%s' is built" % way)
		check(_problems(layout).is_empty(), "with only '%s' the loft passes: %s" % [way, str(_problems(layout))])
	for pair: Array in [["blind", "trap"], ["blind", "crush"], ["trap", "crush"]]:
		var two: Array[String] = []
		two.assign(pair)
		var layout: MapLayoutScript = _only(two)
		check(_problems(layout).is_empty(), "with '%s' and '%s' it passes: %s" % [pair[0], pair[1], str(_problems(layout))])


func test_the_graph_fails_with_no_way_past_the_rat() -> void:
	var layout: MapLayoutScript = _only([] as Array[String])
	var text: String = " ".join(_problems(layout))
	check("no way past the rat works" in text, "no dish, no trap, no stapler: caught (%s)" % text.substr(0, 160))


func test_the_graph_catches_a_trap_that_would_go_off_on_its_own_or_cannot_be_smelled() -> void:
	var inside: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in inside.section("kitchen_k4").spawns:
		if entry.group == "loft_trap":
			entry.along_m = 52.0 # 298 cm: in the patrol
	check("goes off on its own" in " ".join(_problems(inside)) or "not on the open floor" in " ".join(_problems(inside)), "a trap in the patrol: caught")
	var wrong_crumb: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in wrong_crumb.section("kitchen_k4").spawns:
		if entry.group == "loft_crumb":
			entry.platform_id = "k4_loft"
	check("must lie on the desk" in " ".join(_problems(wrong_crumb)), "a crumb that is not on the desk: caught")
	var no_crumb: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var kept: Array = []
	for entry: Resource in no_crumb.section("kitchen_k4").spawns:
		if entry.group != "loft_crumb":
			kept.append(entry)
	no_crumb.section("kitchen_k4").spawns.clear()
	for entry: Resource in kept:
		no_crumb.section("kitchen_k4").spawns.append(entry)
	check("needs both a trap and a crumb" in " ".join(_problems(no_crumb)), "a trap without a crumb: caught")
	var short: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in short.section("kitchen_k4").spawns:
		if entry.group == "loft_trap":
			entry.along_m = 43.0 # 246 cm: on the loft box
	check("not on the open floor" in " ".join(_problems(short)), "a trap past the first box: caught")
	var off_range: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for entry: Resource in off_range.section("kitchen_k4").spawns:
		if entry.group == "loft_trap":
			entry.along_m = 37.5
	for entry: Resource in off_range.section("kitchen_k4").spawns:
		if entry.group == "loft_crumb":
			entry.along_m = 22.0 # right at the desk's end (22.7 m): less than a metre clear
	check("not on the desk" in " ".join(_problems(off_range)), "a crumb at the very end of the desk: caught")


func test_the_graph_catches_a_stapler_over_the_slab_or_off_the_rats_ground() -> void:
	var over: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for fixture: Resource in over.section("kitchen_k4").fixtures:
		fixture.along_m = 60.0 # 344 cm: over the slab
	check("fall through" in " ".join(_problems(over)), "a stapler over the slab: caught")
	# (a2-8: the rat's leash now reaches the loft's left end, so nothing the layout can place over the loft floor is left of where it runs.)
	var rat_def: Resource = load("res://data/enemies/loft_rat.tres")
	check(float(rat_def.get("leash_left_cm")) * _m() <= 0.5 * float(rat_def.get("body_length_cm")) * _m() + 0.001, "the rat runs to the loft's left end")
	var bad_size: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for fixture: Resource in bad_size.section("kitchen_k4").fixtures:
		fixture.width_cm = 20.0
	check("differs from the def" in " ".join(_problems(bad_size)), "a size that is not the def's: caught")


func test_the_hole_stays_reachable_only_past_the_rat_with_the_new_pieces_in() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var reach: JumpReachScript = _reach()
	var out: Array[String] = ProgressGraphScript.loft_problems(_layout(), placed, reach)
	check(out.is_empty(), "the passage checks (shelf, wall, hole, nest, rat) still pass: " + str(out))
	var desk: LayoutGeometryScript.Placed = _plat("k4_desk")
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	for from: LayoutGeometryScript.Placed in [loft, desk]:
		var got: Array[LayoutGeometryScript.Placed] = ProgressGraphScript.hop_reach(from, placed, reach)
		check(not got.has(_plat("k4_loft_shelf")) and not got.has(_plat("k4_loft_end")), "from '%s' no hop reaches the shelf or the end wall" % from.def.id)
