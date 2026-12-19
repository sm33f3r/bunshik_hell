extends "res://tests/base_test.gd"
## Task 3c-iii-a2-6 (the loft's glue boards, the paper cup, the crawl passage, the rat's look behind and the guard grab that a roll cannot beat), fast
## checks on fresh instances (no autoload, no physics world; rat and hazards are stepped by hand).
## Real input, the real room and the real physics: physics/test_loft_hide_run.gd.

const RatScript := preload("res://enemies/loft_rat.gd")
const RatDefScript := preload("res://enemies/loft_rat_def.gd")
const GlueScript := preload("res://hazards/glue_trap.gd")
const CupScript := preload("res://hazards/hiding_cup.gd")
const CrawlScript := preload("res://hazards/crawl_passage.gd")
const LayersScript := preload("res://systems/layers.gd")
const StuckScript := preload("res://systems/stuck_status.gd")
const StickDefScript := preload("res://hazards/stick_def.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")

const DT: float = 1.0 / 60.0

var _nodes: Array[Object] = []
var _placed_cache: Array[LayoutGeometryScript.Placed] = []


class FakeState:
	extends RefCounted
	var lost: int = 0

	func take_hit(half_hearts: int) -> void:
		lost += half_hearts


class Him:
	extends Node3D
	var body_half_height: float = 0.48
	var held_by: Node = null
	var grounded: bool = true
	var invulnerable: bool = false
	var velocity: Vector3 = Vector3.ZERO
	var stuck: RefCounted = null
	var game_state: FakeState = FakeState.new()

	func state_name() -> String:
		return "idle"

	func is_invulnerable() -> bool:
		return invulnerable

	func hurt(half_hearts: int, _source_x: float) -> bool:
		if invulnerable or held_by != null:
			return false
		game_state.take_hit(half_hearts)
		return true

	func grab(by: Node) -> bool:
		if held_by != null:
			return false
		held_by = by
		stuck = null
		return true

	func release_grab() -> void:
		held_by = null

	func apply_stick(def: Resource, source: Object = null) -> bool:
		if stuck != null or held_by != null:
			return false
		stuck = StuckScript.new(def as StickDefScript, source)
		return true

	func is_stuck() -> bool:
		return stuck != null

	func is_stuck_by(source: Object) -> bool:
		return stuck != null and stuck.get("source") == source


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
	return load("res://data/enemies/loft_rat.tres") as RatDefScript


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


func _surfaces() -> Array[HopRouteScript.Surface]:
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var out: Array[HopRouteScript.Surface] = []
	for s: HopRouteScript.Surface in HopRouteScript.surfaces_from(_placed()):
		if s.is_floor or s.top < loft.top - 0.05 or s.right < loft.left or s.left > loft.right:
			continue
		out.append(s)
	return out


func _rat(at_x: float = -INF) -> RatScript:
	var rat: RatScript = RatScript.new()
	_nodes.append(rat)
	rat.def = _def()
	rat.m_per_cm = _m()
	rat.setup()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var hole_to: float = _plat("k4_loft_end").left
	rat.configure(loft.left, loft.right, loft.top, 0.5 * (loft.right + hole_to), _surfaces(), 7, 1, hole_to)
	rat.position = rat.home if at_x == -INF else Vector3(at_x, loft.top, 0.0)
	return rat


## Him with his feet at y.
func _him(x: float, feet: float) -> Him:
	var him: Him = Him.new()
	_nodes.append(him)
	him.position = Vector3(x, feet + him.body_half_height, 0.0)
	return him


func _cm(real_cm: float) -> float:
	return _plat("k4_loft").left + real_cm * _m()


func _tick(rat: RatScript, n: int = 1) -> void:
	for i: int in n:
		rat.run_ai(DT)
		rat.position.x += rat.velocity.x * DT


func _glue(x: float, y: float) -> GlueScript:
	var glue: GlueScript = (load("res://hazards/glue_trap.tscn") as PackedScene).instantiate() as GlueScript
	_nodes.append(glue)
	glue.m_per_cm = _m()
	glue.position = Vector3(x, y, 0.0)
	return glue


func _cup() -> CupScript:
	var cup: CupScript = (load("res://hazards/hiding_cup.tscn") as PackedScene).instantiate() as CupScript
	_nodes.append(cup)
	cup.m_per_cm = _m()
	cup.position = Vector3(_cm(293.0), _plat("k4_loft").top, 0.0)
	return cup


## Him standing on the loft floor right beside the cup: `dir` -1 left of it, +1 right of it; `gap` m between his body and its rim.
func _beside(cup: CupScript, dir: float, gap: float = 0.1) -> Him:
	return _him(cup.position.x + dir * (cup.rim_width() * 0.5 + cup.def.body_half_width_m + gap), _plat("k4_loft").top)


func _crawl() -> CrawlScript:
	var crawl: CrawlScript = (load("res://hazards/crawl_passage.tscn") as PackedScene).instantiate() as CrawlScript
	_nodes.append(crawl)
	crawl.m_per_cm = _m()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	crawl.setup(loft.left, loft.right, loft.top, _plat("k4_cab_4").top, _plat("k4_loft_end").left, 7.0)
	return crawl


# --- Glue ---------------------------------------------------------------------------------------------------------

func test_the_data_is_sound_and_the_boards_and_the_cup_stand_off_the_way_on() -> void:
	var glue: GlueScript = _glue(0.0, 0.0)
	var cup: CupScript = _cup()
	check(glue.def.problems().is_empty() and cup.def.problems().is_empty(), "data: %s %s" % [glue.def.problems(), cup.def.problems()])
	check(glue.def.stick.wiggle_required > 10, "a harder wiggle than the rat's nest")
	check(cup.def.height_cm * _m() > 0.96 and cup.def.rim_width_cm * _m() > 0.64, "the cup covers him")
	var found: Array[String] = []
	for entry: Resource in _layout().section("kitchen_k4").spawns:
		if entry.group.begins_with("loft_glue") or entry.group == "loft_cup":
			found.append(entry.group)
			check(not entry.required_for_progress and not _plat(entry.platform_id).chain, "'%s' is not on the way on" % entry.group)
	check_eq(found.size(), 3, "two boards and a cup: " + str(found))


func test_a_board_sticks_him_once_and_a_rat_in_range_comes() -> void:
	var box: LayoutGeometryScript.Placed = _plat("k4_loft_box_1")
	var glue: GlueScript = _glue(_cm(256.0), box.top)
	var him: Him = _him(_cm(256.0), box.top)
	var rat: RatScript = _rat()
	rat.target = him
	glue.watch = [him, rat] as Array[Node3D]
	check(not rat.sees(him), "from its home it cannot see him")
	glue.step(DT)
	check(him.is_stuck() and glue.pins(him) and not glue.armed, "he is stuck and the board is used")
	him.position.x += 1.0
	glue.step(DT)
	check(absf(him.position.x - _cm(256.0)) < 0.001, "held where he landed")
	check_eq(rat.mode, RatScript.Mode.CHASE, "the rat knows and comes")
	_tick(rat, 10)
	check(rat.velocity.x < 0.0 or rat.is_hopping(), "toward him")
	him.stuck = null
	glue.step(DT)
	check(not him.is_stuck(), "once per life: the same board does not catch him again")
	var far_glue: GlueScript = _glue(_cm(256.0), box.top)
	var far: RatScript = _rat()
	far.position.x = _cm(256.0) + far_glue.def.alert_range_m + 1.0
	var him2: Him = _him(_cm(256.0), box.top)
	far_glue.watch = [him2, far] as Array[Node3D]
	far_glue.step(DT)
	far_glue.step(DT)
	check(him2.is_stuck() and far.mode == RatScript.Mode.HOME, "beyond the alert range it does not know")


func test_a_board_holds_the_rat_for_five_seconds_then_it_tears_free_leaving_fur() -> void:
	var shelf: LayoutGeometryScript.Placed = _plat("k4_loft_shelf")
	var glue: GlueScript = _glue(_cm(330.0), shelf.top)
	var rat: RatScript = _rat(_cm(330.0))
	rat.position.y = shelf.top
	rat.target = _him(_cm(300.0), _plat("k4_loft").top)
	glue.watch = [rat] as Array[Node3D]
	glue.step(DT)
	check(rat.is_glued() and absf(rat.glued_left - 5.0) < 0.001 and not glue.armed, "held for 5 s")
	for i: int in 60 * 5 - 6:
		_tick(rat)
		glue.step(DT)
	check(rat.is_glued() and absf(rat.position.x - _cm(330.0)) < 0.001 and not glue.has_fur(), "still held, it has not moved")
	rat.on_touched(rat.target)
	check(rat.held == null, "and it grabs nobody")
	for i: int in 12:
		_tick(rat)
		glue.step(DT)
	check(not rat.is_glued() and glue.has_fur(), "free, and its fur stays on the board")
	glue.step(DT)
	check(not rat.is_glued() and rat.glued_times == 1, "the board does not catch it again")


# --- The cup ------------------------------------------------------------------------------------------------------

func test_under_the_cup_he_is_unseen_and_a_chasing_rat_sniffs_and_goes_home() -> void:
	var cup: CupScript = _cup()
	var him: Him = _beside(cup, -1.0)
	var entry_x: float = him.position.x
	var rat: RatScript = _rat(cup.position.x + 8.0) # (on the open floor under the shelf's end: the loft boxes are on the other side)
	rat.target = him
	rat.mode = RatScript.Mode.CHASE
	cup.target = him
	cup.watch_rats = [rat] as Array[Node3D]
	check(rat.sees(him), "it sees him")
	cup.press()
	check(cup.is_hiding() and him.held_by == cup and absf(him.position.x - cup.position.x) < 0.001, "W beside it: under the cup")
	check(not rat.sees(him) and not him.hurt(2, 0.0) and not him.grab(rat), "not seen, not hurt, not grabbed")
	check_eq(rat.mode, RatScript.Mode.SNIFF, "it sniffs about the cup")
	var near: float = INF
	var ticks: int = 0
	while rat.mode == RatScript.Mode.SNIFF and ticks < 600:
		_tick(rat)
		ticks += 1
		near = minf(near, absf(rat.position.x - cup.position.x))
	check(absf(float(ticks) * DT - cup.def.sniff_s) < 0.1 and near < 8.0, "for %.1f s, round the cup (nearest %.1f m)" % [float(ticks) * DT, near])
	check_eq(rat.mode, RatScript.Mode.HOME, "then it gives up and goes home")
	cup.press()
	check(not cup.is_hiding() and him.held_by == null, "W again: out")
	check(him.position.x < cup.position.x - cup.rim_width() * 0.5 and absf(him.position.x - entry_x) < 0.3, "beside the cup, on the side he went in (x %.2f, in at %.2f, the cup at %.2f)" % [him.position.x, entry_x, cup.position.x])


func test_a_rat_within_two_metres_saw_him_and_flips_the_cup_after_a_telegraph() -> void:
	var cup: CupScript = _cup()
	var him: Him = _beside(cup, -1.0)
	var rat: RatScript = _rat()
	rat.position.x = cup.position.x + rat.half_length() + 1.8
	rat.target = him
	cup.target = him
	cup.watch_rats = [rat] as Array[Node3D]
	cup.press()
	check_eq(rat.mode, RatScript.Mode.FLIP, "it saw him duck in")
	_tick(rat, 27)
	check(cup.is_hiding() and not cup.flipped and rat.mouth_deg > _def().mouth_rest_deg + 20.0, "the telegraph: jaws opening, the cup still down")
	_tick(rat, 5)
	check(cup.flipped and him.held_by == null, "after 0.5 s the cup is flipped and he is exposed")
	cup.press()
	check(not cup.is_hiding(), "a flipped cup hides nobody")
	var far: CupScript = _cup()
	var other: RatScript = _rat()
	other.position.x = far.position.x + other.half_length() + 2.3
	var him2: Him = _beside(far, -1.0)
	far.target = him2
	far.watch_rats = [other] as Array[Node3D]
	far.press()
	check(far.is_hiding() and other.mode == RatScript.Mode.HOME, "2.3 m off it did not see")


# --- The cup is solid ------------------------------------------------------------------------------------------------------

func test_the_cup_is_a_solid_body_he_and_the_rat_collide_with_and_can_stand_on() -> void:
	var cup: CupScript = _cup()
	cup._build() # (what _ready does when it enters a tree)
	check(cup is StaticBody3D and cup.collision_layer == LayersScript.WORLD and cup.collision_mask == 0, "a static body on the world layer")
	var shape: CollisionShape3D = null
	for child: Node in cup.get_children():
		if child is CollisionShape3D:
			shape = child as CollisionShape3D
	check(shape != null and shape.shape is ConvexPolygonShape3D and not shape.disabled, "with a convex collider that is on")
	var aabb: AABB = AABB()
	var hull: PackedVector3Array = (shape.shape as ConvexPolygonShape3D).points
	for point: Vector3 in hull:
		aabb = aabb.expand(point)
	check(absf(aabb.size.y - cup.cup_height()) < 0.01 and absf(aabb.size.x - cup.rim_width()) < 0.05, "the collider is the cup's size (%.2f m high, %.2f m across; the cup %.2f x %.2f)" % [aabb.size.y, aabb.size.x, cup.cup_height(), cup.rim_width()])
	var surface: Dictionary = cup.route_surface()
	check(absf(float(surface["top"]) - (cup.position.y + cup.cup_height())) < 0.001, "its top is a surface to stand on (%.2f m over the floor)" % cup.cup_height())
	check(float(surface["right"]) - float(surface["left"]) > 1.0, "wider than his feet")
	check(cup.cup_height() <= _reach().max_rise("jump"), "he can jump onto it (%.2f m, the jump reaches %.2f m)" % [cup.cup_height(), _reach().max_rise("jump")])
	var rat: RatScript = _rat()
	check(cup.cup_height() < rat.jump_height(), "and so can the rat (its jump is %.2f m)" % rat.jump_height())
	print("      [a2-8] the cup is %.0f cm high (%.2f m), %.0f cm across the rim (%.2f m)" % [cup.def.height_cm, cup.cup_height(), cup.def.rim_width_cm, cup.rim_width()])


func test_w_works_only_right_beside_the_cup_on_the_floor() -> void:
	var cup: CupScript = _cup()
	var floor_top: float = _plat("k4_loft").top
	check(cup.can_hide(_beside(cup, -1.0)) and cup.can_hide(_beside(cup, 1.0)), "beside it on either side: W ducks him in")
	check(not cup.can_hide(_beside(cup, -1.0, cup.def.reach_m + 0.3)), "a step away: W does nothing")
	check(not cup.can_hide(_him(cup.position.x, floor_top + cup.cup_height())), "standing on the cup: W does nothing")
	var airborne: Him = _beside(cup, 1.0)
	airborne.grounded = false
	check(not cup.can_hide(airborne), "in the air: nothing")
	var held: Him = _beside(cup, 1.0)
	held.held_by = cup
	check(not cup.can_hide(held), "held: nothing")


func test_w_again_comes_out_beside_it_on_the_side_he_went_in_from_and_the_flip_makes_it_non_solid() -> void:
	for dir: float in [-1.0, 1.0]:
		var cup: CupScript = _cup()
		var him: Him = _beside(cup, dir)
		cup.target = him
		cup.press()
		check(cup.is_hiding() and cup.side == dir, "in from the %s" % ("left" if dir < 0.0 else "right"))
		cup.press()
		check(not cup.is_hiding() and him.held_by == null, "W again: out")
		check(signf(him.position.x - cup.position.x) == dir and absf(him.position.x - cup.position.x) > cup.rim_width() * 0.5 + cup.def.body_half_width_m, "on the side he went in from, clear of the rim (%.2f m from its middle)" % absf(him.position.x - cup.position.x))
	var flipped: CupScript = _cup()
	var rat: RatScript = _rat()
	rat.position.x = flipped.position.x + rat.half_length() + 1.0
	var inside: Him = _beside(flipped, -1.0)
	flipped.target = inside
	flipped.watch_rats = [rat] as Array[Node3D]
	flipped.press()
	_tick(rat, 40)
	check(flipped.flipped and not flipped.is_solid() and flipped.route_surface().is_empty(), "the rat flipped it: it is no longer a solid or a place to stand on")


func test_the_hidden_rules_stand_while_he_is_under_it() -> void:
	var cup: CupScript = _cup()
	var him: Him = _beside(cup, 1.0)
	var rat: RatScript = _rat(cup.position.x + 8.0)
	rat.target = him
	rat.mode = RatScript.Mode.CHASE
	cup.target = him
	cup.watch_rats = [rat] as Array[Node3D]
	cup.press()
	check(not rat.sees(him), "unseen")
	check(not him.grab(rat) and not him.hurt(2, 0.0), "cannot be grabbed or hurt")
	check(is_equal_approx(cup.def.saw_range_m, 2.0), "and the flip range is the data's 2 m (%.2f)" % cup.def.saw_range_m)


# --- The crawl passage and the look behind ------------------------------------------------------------------------

func test_the_passage_leads_from_the_cabinet_to_a_lip_behind_the_nest() -> void:
	var crawl: CrawlScript = _crawl()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var wall: LayoutGeometryScript.Placed = _plat("k4_loft_end")
	var him: Him = _him(loft.left - 0.5, _plat("k4_cab_4").top)
	crawl.target = him
	check(crawl.ceiling_y - crawl.floor_y > 0.96 and crawl.ceiling_y - crawl.floor_y < _def().body_height_cm * _m(), "high enough for him, too low for the rat")
	check_eq(crawl.where(him), "mouth", "at the gap")
	crawl.press()
	check_eq(crawl.where(him), "left", "inside")
	crawl.press()
	check_eq(crawl.where(him), "mouth", "and back out")
	crawl.press()
	him.position.x = crawl.void_right - 0.4
	check_eq(crawl.where(him), "right", "at the far end")
	crawl.press()
	var nest_x: float = 0.5 * (loft.right + wall.left)
	check_eq(crawl.where(him), "lip", "out")
	check(him.position.x > nest_x and him.position.x < wall.left and absf(him.position.y - him.body_half_height - loft.top) < 0.05,
		"behind the nest at the hole's far edge (x %.2f, nest %.2f, wall %.2f)" % [him.position.x, nest_x, wall.left])
	check(crawl.lip_left - loft.right > 0.64, "the lip leaves room to drop")
	crawl.press()
	check_eq(crawl.where(him), "right", "W on the lip: back in")


func test_at_home_it_checks_behind_every_three_to_six_seconds_after_a_head_turn() -> void:
	var rat: RatScript = _rat()
	rat.target = _him(rat.position.x - 100.0, _plat("k4_loft").top)
	var ahead: float = 0.0
	var turn: float = 0.0
	var back: float = 0.0
	var seen: int = 0
	for i: int in 60 * 40:
		_tick(rat)
		if rat.looking_back:
			back += DT
		elif rat.head_turn > 0.0:
			turn += DT
		else:
			if back > 0.0:
				seen += 1
				check(ahead >= 2.95 and ahead <= 6.05, "ahead for %.2f s" % ahead)
				check(absf(turn - 0.3) < 0.04, "the turn shows for %.2f s" % turn)
				check(absf(back - 1.5) < 0.04, "behind for %.2f s" % back)
				ahead = 0.0
				turn = 0.0
				back = 0.0
			ahead += DT
	check(seen >= 4 and rat.mode == RatScript.Mode.HOME, "%d checks in 40 s" % seen)


func test_on_the_lip_he_is_unseen_until_it_looks_back_and_then_it_grabs() -> void:
	var rat: RatScript = _rat()
	var crawl: CrawlScript = _crawl()
	var him: Him = _him((crawl.lip_left + crawl.lip_right) * 0.5, crawl.lip_top)
	rat.target = him
	check(rat.in_guard_zone(him) and not rat.sees(him), "in the guarded zone, behind it")
	var ticks: int = 0
	while him.held_by == null and ticks < 60 * 10:
		_tick(rat)
		ticks += 1
		if not rat.looking_back and rat.mode == RatScript.Mode.HOME and him.held_by == null:
			check(not rat.sees(him), "unseen while it looks ahead")
	check(him.held_by == rat and float(ticks) * DT >= 3.0, "it turned, saw him and had him (%.1f s)" % (float(ticks) * DT))


# --- The roll loophole --------------------------------------------------------------------------------------------

func test_the_guard_grab_ignores_a_roll_and_the_invulnerable_frames() -> void:
	var rat: RatScript = _rat()
	var loft: LayoutGeometryScript.Placed = _plat("k4_loft")
	var him: Him = _him(rat.hole_center() - rat.guard_radius() + 0.05, loft.top)
	him.invulnerable = true
	rat.target = him
	var ticks: int = 0
	while him.held_by == null and him.position.x < loft.right and ticks < 120:
		him.position.x += 12.0 * DT # a roll's speed, straight at the hole
		_tick(rat)
		ticks += 1
	check(him.held_by == rat and him.position.x < loft.right, "caught before the hole (%d ticks)" % ticks)
	# After the wiggle: the grace holds the guard off, he is thrown away from the hole.
	while rat.mode != RatScript.Mode.CHEW and ticks < 600:
		_tick(rat)
		ticks += 1
	for i: int in _def().nest_wiggle_required:
		rat.wiggle_press(-1 if i % 2 == 0 else 1)
	check(him.held_by == null and not rat.guard_active(), "wiggled out: no guard")
	for i: int in int(_def().guard_grace_s / DT) - 2:
		_tick(rat)
		check(him.held_by == null, "no second grab inside the grace")


func test_a_non_guard_bite_still_honours_invulnerability() -> void:
	var rat: RatScript = _rat(_cm(230.0))
	var him: Him = _him(rat.position.x - 3.0, _plat("k4_loft").top)
	him.invulnerable = true
	rat.target = him
	_tick(rat, 90)
	check(him.held_by == null and him.game_state.lost == 0, "away from home the i-frames count")


# --- The graph ----------------------------------------------------------------------------------------------------

func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.loft_problems(layout, _placed(layout), _reach())


## Only the crawl passage as a way past the rat.
func _crawl_only() -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var section: Resource = layout.section("kitchen_k4")
	var kept: Array = []
	for entry: Resource in section.spawns:
		if not ["loft_dish", "loft_trap", "loft_crumb"].has(entry.group):
			kept.append(entry)
	section.spawns.clear()
	for entry: Resource in kept:
		section.spawns.append(entry)
	section.fixtures.clear()
	return layout


func test_the_graph_passes_with_the_crawl_passage_alone_and_catches_a_bad_one() -> void:
	var layout: MapLayoutScript = _crawl_only()
	check(_problems(layout).is_empty(), "crawl only: " + str(_problems(layout)))
	for change: Array in [["height_cm", 9.0, "could get in"], ["height_cm", 5.0, "does not fit"], ["lip_width_cm", 12.0, "could not drop"], ["lip_width_cm", 2.0, "narrower than he is"]]:
		var bad: MapLayoutScript = _crawl_only()
		for entry: Resource in bad.section("kitchen_k4").spawns:
			if entry.group == "loft_crawl":
				var node: Node = entry.scene.instantiate()
				var def: Resource = (node.get("def") as Resource).duplicate()
				node.set("def", def)
				def.set(change[0], change[1])
				var packed: PackedScene = PackedScene.new()
				packed.pack(node)
				node.free()
				entry.scene = packed
				entry.scene.take_over_path("res://tests/_tmp/%s_%d/crawl_passage.tscn" % [change[0], int(change[1])])
		check(change[2] in " ".join(_problems(bad)), "%s = %s: %s" % [change[0], change[1], " ".join(_problems(bad)).substr(0, 200)])
