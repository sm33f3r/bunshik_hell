extends "res://tests/base_test.gd"
## Task 3c-ii-a (K1, the start of the kitchen), fast checks on fresh instances: the layout (four break tables at the
## kitchen front's height, chair steps, the length against the dining room), the hot containers (data, heat, the
## landing), the chopsticks' throw data, the worker's feet clock, the later-ramen spawner (rolls from fixed seeds,
## weights, triggers, telegraph, the cap) and the seed option. Real input / real physics: physics/test_kitchen_k1_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const SpawnEntryScript := preload("res://maps/layout/spawn_entry.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const HotContainerDefScript := preload("res://hazards/hot_container_def.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const WorkerFootDefScript := preload("res://hazards/worker_foot_def.gd")
const RamenSpawnerScript := preload("res://enemies/ramen_spawner.gd")
const RamenSpawnDefScript := preload("res://enemies/ramen_spawn_def.gd")
const RamenDefScript := preload("res://enemies/ramen_def.gd")
const ChopsticksDefScript := preload("res://hazards/chopsticks_def.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DdeokScript := preload("res://player/ddeok.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")
const ChopsticksScene: PackedScene = preload("res://hazards/worker_chopsticks.tscn")
const RamenLaterScene: PackedScene = preload("res://enemies/ramen_later.tscn")

const DT: float = 1.0 / 60.0
const SPAWN_DEF_PATH: String = "res://data/spawns/ramen_spawn_k1.tres"

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _placed() -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(_layout(), _reach(), anchor)


func _spawn_def() -> RamenSpawnDefScript:
	return load(SPAWN_DEF_PATH) as RamenSpawnDefScript


func _def(path: String) -> Resource:
	return load(path)


## A hot container standing at x on a table whose top is y = 0.
func _box(path: String, x: float = 0.0, worker: String = "w1") -> HotContainerScript:
	var box: HotContainerScript = HotContainerScript.new()
	box.setup(_def(path) as HotContainerDefScript, 0.1745, worker)
	box.position = Vector3(x, 0.0, 0.0)
	_nodes.append(box)
	return box


func _player(gs: GameStateScript = null) -> DdeokScript:
	var state: GameStateScript = gs if gs != null else GameStateScript.new()
	if gs == null:
		_nodes.append(state)
	var player: DdeokScript = DdeokScript.new()
	player.game_state = state
	player.tuning = load("res://data/movement_tuning.tres") as MovementTuningScript
	player.grounded = true
	_nodes.append(player)
	return player


## A spawner with the real def, bound to the real containers (a cup, a bowl) and a worker's chopsticks, on a lane
## 0..100 m with the zones 20..30 and 50..60. `spawned` collects what its callable made.
func _spawner(seed_value: int, life: int, def: RamenSpawnDefScript = null) -> RamenSpawnerScript:
	var sp: RamenSpawnerScript = RamenSpawnerScript.new()
	_nodes.append(sp)
	sp.configure(def if def != null else _spawn_def(), seed_value, life)
	var sources: Array[Node] = []
	sources.append(_box("res://data/hazards/hot_cup.tres", 10.0))
	sources.append(_box("res://data/hazards/hot_bowl.tres", 40.0))
	var chop: Node3D = ChopsticksScene.instantiate() as Node3D
	chop.set("m_per_cm", 0.1745)
	chop.set("width_m", 6.0)
	_nodes.append(chop)
	chop.call("start")
	sources.append(chop)
	sp.bind(sources, [Vector2(20.0, 30.0), Vector2(50.0, 60.0)] as Array[Vector2], Vector2(0.0, 100.0))
	sp.spawn_callable = func(_source: Node, _info: Dictionary) -> Node3D:
		return null
	return sp


## Runs a spawner for `seconds` with him at x = 5 (on the lane, in no zone); returns it.
func _run(sp: RamenSpawnerScript, seconds: float, x: float = 5.0) -> void:
	var t: float = 0.0
	while t < seconds:
		sp.step(DT, x)
		t += DT


func _kinds(sp: RamenSpawnerScript, event: String) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in sp.history:
		if entry["event"] == event:
			out.append(String(entry["kind"]))
	return out


# --- The layout --------------------------------------------------------------------------------------

func test_k1_is_four_tables_at_the_kitchen_fronts_height_and_passes_every_layout_check() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var front: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kf_t1")
	var last_right: float = -INF
	for i: int in range(1, 5):
		var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t%d" % i)
		check(table != null, "table %d" % i)
		check(absf(table.top - front.top) < 0.01, "table %d: top %.3f, the kitchen front's %.3f" % [i, table.top, front.top])
		check(table.left > last_right, "in a row, left to right")
		last_right = table.right
		check_eq(table.def.kind, "table", "a table")
	check(LayoutGeometryScript.validate(placed, _reach(), layout).is_empty(), "layout: " + str(LayoutGeometryScript.validate(placed, _reach(), layout)))
	check(ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH)).is_empty(), "progress graph")
	check(ProgressGraphScript.unreachable(layout, placed, _reach(), {}).is_empty(), "every table of the way through can be got to")
	var section: Resource = layout.section("kitchen")
	check_eq(section.checkpoints.size(), 1, "no new checkpoint")
	check_eq(String(section.checkpoints[0].id), "kitchen_start", "kitchen_start stays")
	check(section.jjigi.is_empty(), "no 찜기")
	check_eq(String(section.end_wall_after), "", "the temporary end wall moved on to K2 (Task 3c-ii-b)")
	check_eq(String(layout.section("kitchen_k2").end_wall_after), "", "K2 has none any more (Task 3c-ii-c1)")
	check_eq(String(layout.section("kitchen_k3").end_wall_after), "", "K3 has none any more (Task 3c-ii-d)")
	check_eq(String(layout.section("kitchen_k4").end_wall_after), "k4_floor", "K4 holds the kitchen's back wall again, after its floor (Task 3c-iii-b2a)")
	check_eq(String(layout.section("kitchen_boss_arena").end_wall_after), "boss_cabinet_right", "the boss arena has its own, behind its last wall")
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var t4: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t4")
	check(lane.right - t4.right > 20.0, "the chair steps down after table 4 and the wall after them")
	for id: String in ["chair_k1_l_1", "chair_k1_l_9", "chair_k1_r_1", "chair_k1_r_9"]:
		check(LayoutGeometryScript.find(placed, id) != null, "chair step " + id)


func test_k1_is_at_least_a_quarter_of_the_dining_room_and_the_numbers_are_reported() -> void:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var dining: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "dining_floor")
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	check(lane.length() >= dining.length() * 0.25, "K1 %.1f m of the dining room's %.1f m" % [lane.length(), dining.length()])
	check(lane.length() < dining.length(), "and still the start of a longer kitchen")
	print("      [K1] dining room lane %.2f m, K1 lane %.2f m (%.0f%%)" % [dining.length(), lane.length(), 100.0 * lane.length() / dining.length()])
	var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t1")
	var step: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "chair_k1_l_1")
	print("      [K1] table top %.3f m, first chair step %.3f m, last %.3f m, lane top %.3f" % [table.top, step.top,
		LayoutGeometryScript.find(placed, "chair_k1_l_9").top, lane.top])


func test_the_floor_under_the_tables_is_a_lane_with_a_way_up_at_both_ends() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var tables: int = 0
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind == "table" and p.section_id == "kitchen":
			tables += 1
			check(p.left >= lane.left and p.right <= lane.right, "%s is over the lane" % p.def.id)
	check_eq(tables, 4, "four tables")
	check(not LayoutGeometryScript.is_door_room(lane, placed, layout), "tables over it: it is not a bare door room any more")
	var feet: Array[SpawnEntryScript] = []
	for entry: SpawnEntryScript in layout.section("kitchen").spawns:
		if entry.group == "feet":
			feet.append(entry)
	check(feet.size() > 0, "feet are placed on the lane")
	for entry: SpawnEntryScript in feet:
		check_eq(entry.platform_id, "kitchen_room_floor", "on the floor lane")
		var x: float = LayoutGeometryScript.item_x(placed, entry, layout)
		var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, entry.from_id)
		check(x - 2.6 > table.left and x + 2.6 < table.right, "a pair under its table (%.1f in %.1f..%.1f)" % [x, table.left, table.right])
		for step: LayoutGeometryScript.Placed in placed:
			if step.def.kind == "block":
				check(step.right < x - 2.5 or step.left > x + 2.5, "clear of the chair steps")


func test_without_the_door_the_tables_of_the_room_are_not_reachable() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for section: Resource in layout.sections:
		var keep: Array = []
		for fixture: Resource in section.fixtures:
			if fixture.kind != "wall_door":
				keep.append(fixture)
		section.fixtures.assign(keep)
	var placed: Array[LayoutGeometryScript.Placed] = LayoutGeometryScript.resolve(layout, _reach(), {"left": _data().next_table_min_x,
		"right": _data().next_table_max_x, "top": _data().next_table_top_y, "thickness": _data().dims().next_table_thickness_cm * _m()})
	check(ProgressGraphScript.unreachable(layout, placed, _reach(), {}).has("k1_t1"), "only the door leads there")


func test_the_heavy_objects_are_the_3c_i_c_ones_with_unchanged_values_and_the_workers_have_containers() -> void:
	var layout: MapLayoutScript = _layout()
	var kitchen: Resource = layout.section("kitchen")
	var front: Resource = layout.section("kitchen_front")
	var by_def: Dictionary = {}
	for fixture: Resource in front.fixtures:
		if fixture.kind == "heavy_object":
			by_def[fixture.def.resource_path] = fixture
	var heavy: int = 0
	var on_tables: int = 0
	var on_shelf: int = 0
	for fixture: Resource in kitchen.fixtures:
		if fixture.kind != "heavy_object":
			continue
		heavy += 1
		check(by_def.has(fixture.def.resource_path), "%s: the same def file as the kitchen front's (%s)" % [fixture.id, fixture.def.resource_path])
		var original: Resource = by_def[fixture.def.resource_path]
		check_eq(fixture.mount_cm > 0.0, original.mount_cm > 0.0, "%s: shelf or table like the original" % fixture.id)
		check_eq(fixture.width_cm, original.width_cm, "%s: its width" % fixture.id)
		check_eq(fixture.height_cm, original.height_cm, "%s: its height" % fixture.id)
		check_eq(fixture.mount_cm, original.mount_cm, "%s: its shelf height" % fixture.id)
		if fixture.mount_cm > 0.0:
			on_shelf += 1
		else:
			on_tables += 1
	check_eq(heavy, 6, "the six")
	check_eq(on_shelf, 3, "three on a shelf")
	check_eq(on_tables, 3, "three on the tables")
	var workers: Dictionary = {}
	for fixture: Resource in kitchen.fixtures:
		if fixture.kind == "hot_container":
			workers[fixture.worker_id] = int(workers.get(fixture.worker_id, 0)) + 1
	for entry: Resource in kitchen.spawns:
		if entry.group == "chop":
			var worker: String = String(entry.params.get("worker_id", ""))
			check(workers.has(worker), "the worker %s has a container to drop him into" % worker)
	check_eq(workers.size(), 8, "two workers a table, each with a container")


func test_every_table_has_a_cup_and_a_bowl_that_do_not_touch_each_other_or_the_heavy_objects() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var kitchen: Resource = layout.section("kitchen")
	for i: int in range(1, 5):
		var id: String = "k1_t%d" % i
		var spans: Array[Vector2] = []
		var kinds: Array[String] = []
		var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		for fixture: Resource in kitchen.fixtures:
			if fixture.platform_id != id:
				continue
			var x: float = LayoutGeometryScript.item_x(placed, fixture, layout)
			var half: float = fixture.width_cm * _m() * 0.5
			check(x - half >= table.left and x + half <= table.right, "%s: %s fits" % [id, fixture.id])
			for other: Vector2 in spans:
				check(x + half <= other.x or x - half >= other.y, "%s: %s touches nothing" % [id, fixture.id])
			spans.append(Vector2(x - half, x + half))
			if fixture.kind == "hot_container":
				kinds.append(String(fixture.def.kind))
		check(kinds.has("cup") and kinds.has("bowl"), "%s: a cup and a bowl (%s)" % [id, str(kinds)])


# --- The hot containers -------------------------------------------------------------------------------

func test_a_cup_is_tall_and_narrow_a_bowl_wide_and_low_and_both_can_always_be_jumped_out_of() -> void:
	var cup: HotContainerDefScript = _def("res://data/hazards/hot_cup.tres") as HotContainerDefScript
	var bowl: HotContainerDefScript = _def("res://data/hazards/hot_bowl.tres") as HotContainerDefScript
	check_eq(cup.kind, "cup", "cup")
	check_eq(bowl.kind, "bowl", "bowl")
	check(cup.height_cm > bowl.height_cm and cup.width_cm < bowl.width_cm, "a tall CUP and a wide BOWL")
	var reach: JumpReachScript = _reach()
	for def: HotContainerDefScript in [cup, bowl]:
		var inside_rise: float = (def.height_cm - def.base_cm) * _m()
		check(inside_rise <= reach.max_rise("jump"), "%s: %.2f m from its floor to its rim, a jump is %.2f m (at the margin)" % [def.kind, inside_rise, reach.max_rise("jump")])
		check((def.width_cm - 2.0 * def.wall_cm) * _m() > 0.64 + 0.1, "%s: wider inside than he is (%.2f m)" % [def.kind, (def.width_cm - 2.0 * def.wall_cm) * _m()])
		check_eq(def.damage_half_hearts, 1, "%s: half a heart" % def.kind)
		check_eq(def.damage_interval_s, 1.0, "%s: a second" % def.kind)
		check_eq(def.landing_half_hearts, 2, "%s: a heart on landing" % def.kind)


func test_the_heat_ticks_half_a_heart_a_second_only_while_on_or_in_it() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	var box: HotContainerScript = _box("res://data/hazards/hot_cup.tres")
	box.target_player = player
	var half: float = player.body_half_height
	player.position = Vector3(0.0, box.inside_y() + half, 0.0) # in it
	for i: int in 59:
		box.step_heat(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS, "not before a second")
	box.step_heat(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 1, "a half heart at one second")
	for i: int in 120:
		box.step_heat(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 3, "and one every second")
	player.position = Vector3(0.0, box.rim_y() + half + 0.1, 0.0) # standing on the rim
	check(box.player_in_heat(player), "on top of it is hot too")
	player.position = Vector3(0.0, box.rim_y() + half + 1.5, 0.0) # up in the air over it
	check(not box.player_in_heat(player), "high over it is not")
	player.position = Vector3(box.right_x() + 0.6, half, 0.0) # beside it
	check(not box.player_in_heat(player), "beside it is not")
	var before: int = gs.hearts
	for i: int in 300:
		box.step_heat(DT, player)
	check_eq(gs.hearts, before, "no ticks outside")
	# Out before the next tick: the clock starts over.
	player.position = Vector3(0.0, box.inside_y() + half, 0.0)
	for i: int in 50:
		box.step_heat(DT, player)
	player.position = Vector3(box.right_x() + 0.6, half, 0.0)
	box.step_heat(DT, player)
	player.position = Vector3(0.0, box.inside_y() + half, 0.0)
	for i: int in 50:
		box.step_heat(DT, player)
	check_eq(gs.hearts, before, "leaving resets the second")


func test_a_container_dropped_into_hurts_a_heart_on_landing_then_the_heat() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	var box: HotContainerScript = _box("res://data/hazards/hot_bowl.tres")
	box.target_player = player
	player.grounded = false
	player.position = box.drop_point(1.0, player.body_half_height)
	box.begin_catch(player)
	check(box.catching(), "waiting for him to land")
	box._step_catch(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS, "not while he is in the air")
	player.position = Vector3(0.0, box.inside_y() + player.body_half_height, 0.0)
	player.grounded = true
	box._step_catch(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 2, "a heart on landing")
	check(not box.catching(), "once")
	for i: int in 61:
		box.step_heat(DT, player)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 3, "then half a heart a second")
	# He lands somewhere else: nothing to land in.
	box.reset()
	box.begin_catch(player)
	player.position = Vector3(50.0, 0.32, 0.0)
	box._step_catch(DT, player)
	check(not box.catching(), "the catch is given up")
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 3, "and costs nothing")


func test_a_burn_is_a_plain_tick_no_stun_no_knockback_no_invulnerability_and_not_while_held() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	check(player.burn(1), "burns")
	check(player.burn(1), "and again at once: no invulnerability")
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 2, "two half-hearts")
	check_eq(player.flat_left, 0.0, "no stun")
	check_eq(player.velocity, Vector3.ZERO, "no knockback")
	player.held_by = Node3D.new()
	_nodes.append(player.held_by)
	check(not player.burn(1), "not while held")
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 2, "nothing")


# --- The chopsticks' throw (data; the carrying is in the physics suite) --------------------------------------------

func test_a_workers_chopsticks_throw_after_two_seconds_and_the_dining_rooms_never_do() -> void:
	var worker: ChopsticksDefScript = _def("res://data/hazards/worker_chopsticks.tres") as ChopsticksDefScript
	var dining: ChopsticksDefScript = _def("res://data/hazards/chopsticks.tres") as ChopsticksDefScript
	check_eq(worker.throw_after_s, 2.0, "a worker's: two seconds")
	check_eq(dining.throw_after_s, 0.0, "the dining room's customers: never")
	check_eq(worker.wiggle_required, dining.wiggle_required, "the same wiggle")
	check_eq(worker.telegraph_s, dining.telegraph_s, "the same telegraph")
	check_eq(dining.damage_half_hearts, 0, "the dining room's only grab: no stab damage (3c-ii-a-fix2)")
	check_eq(worker.damage_half_hearts, 0, "a worker's only grab: no stab damage (3c-ii-a-fix)")
	check(worker.throw_after_s < worker.hold_max_s, "the throw comes before the timeout")
	check(worker.takes_enemy_ids.has("ramen_later") and worker.takes_enemy_ids.has("mandu"), "they lift the later ramen too")


func test_a_pair_of_chopsticks_is_a_source_only_between_strikes() -> void:
	var chop: Node3D = ChopsticksScene.instantiate() as Node3D
	chop.set("m_per_cm", 0.1745)
	_nodes.append(chop)
	chop.call("start")
	check_eq(String(chop.call("source_kind")), "chopsticks", "its kind")
	check(bool(chop.call("can_source")), "between strikes")
	chop.call("begin_telegraph", 1.0)
	check(not bool(chop.call("can_source")), "not while a strand dangles")
	check(bool(chop.call("_busy")), "its clock waits meanwhile")
	chop.call("end_telegraph")
	check(bool(chop.call("can_source")), "free again")


# --- The worker's feet --------------------------------------------------------------------------------------

func _feet(seed_value: int = 7) -> WorkerFeetScript:
	var pair: WorkerFeetScript = WorkerFeetScript.new()
	pair.def = _def("res://data/hazards/worker_foot.tres") as WorkerFootDefScript
	pair.m_per_cm = 0.1745
	_nodes.append(pair)
	pair.build()
	for foot: WorkerFeetScript.Foot in pair.feet:
		foot.rng.seed = seed_value + foot.index
	return pair


func test_a_pair_is_two_solid_blocks_he_can_jump_onto_and_a_foot_waits_a_random_time_in_the_datas_range() -> void:
	var def: WorkerFootDefScript = _def("res://data/hazards/worker_foot.tres") as WorkerFootDefScript
	var pair: WorkerFeetScript = _feet()
	check_eq(pair.feet.size(), 2, "a pair")
	check(pair.height_m() <= _reach().max_rise("jump"), "low enough to jump onto (%.2f m)" % pair.height_m())
	check(pair.feet[0].body.get_child_count() > 0 and pair.feet[0].body.collision_layer != 0, "solid")
	check(pair.pair_right() - pair.pair_left() > pair.width_m() * 2.0, "two feet side by side")
	check(def.interval_min_s < def.interval_max_s and def.interval_min_s >= 1.0, "a range, not one number")
	var waits: Array[float] = []
	for i: int in 10:
		var foot: WorkerFeetScript.Foot = pair.feet[0]
		pair._to_rest(foot)
		waits.append(foot.timer)
		check(foot.timer >= def.interval_min_s and foot.timer <= def.interval_max_s, "wait %.2f within %.1f..%.1f" % [foot.timer, def.interval_min_s, def.interval_max_s])
	var distinct: Dictionary = {}
	for w: float in waits:
		distinct[snappedf(w, 0.01)] = true
	check(distinct.size() > 5, "they differ")
	var other: WorkerFeetScript = _feet(99)
	check(absf(pair.feet[0].rng.randf() - other.feet[0].rng.randf()) > 0.0, "and per foot")


func test_a_foot_lifts_for_its_telegraph_holds_then_stomps_and_stays_down() -> void:
	var def: WorkerFootDefScript = _def("res://data/hazards/worker_foot.tres") as WorkerFootDefScript
	var pair: WorkerFeetScript = _feet()
	var foot: WorkerFeetScript.Foot = pair.feet[0]
	pair.feet[1].timer = 9999.0
	foot.timer = 0.0
	var phases: Array[int] = []
	var rise_peak: float = 0.0
	var t: float = 0.0
	while t < 8.0 and foot.stomps == 0:
		pair.step(DT)
		t += DT
		if phases.is_empty() or phases[-1] != int(foot.phase):
			phases.append(int(foot.phase))
		rise_peak = maxf(rise_peak, foot.rise)
	check_eq(phases.slice(0, 4), [WorkerFeetScript.Phase.LIFT, WorkerFeetScript.Phase.HOLD, WorkerFeetScript.Phase.STOMP, WorkerFeetScript.Phase.DOWN] as Array[int], "lift, hold, stomp, down")
	check(absf(rise_peak - def.lift_m) < 0.01, "it rises %.2f m" % rise_peak)
	check(absf(t - (def.lift_s + def.hold_s + def.stomp_s)) < 0.1, "a telegraph of about %.1f s before the stomp (%.2f)" % [def.lift_s + def.hold_s, t])
	check_eq(foot.rise, 0.0, "down")
	check(def.lift_s >= 0.8, "a telegraph he can read")


func test_a_stomp_hurts_him_for_a_heart_and_flattens_him_and_the_foot_standing_on_does_not() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	var def: WorkerFootDefScript = _def("res://data/hazards/worker_foot.tres") as WorkerFootDefScript
	var pair: WorkerFeetScript = _feet()
	pair.target_player = player
	var foot: WorkerFeetScript.Foot = pair.feet[0]
	check_eq(def.damage_half_hearts, 2, "a heart")
	check(def.stun_s > 0.0, "and a flat stun")
	# On top of the resting foot: nothing under it.
	player.position = Vector3(pair.foot_x(foot), pair.foot_top(foot) + player.body_half_height, 0.0)
	check(pair.bodies_under(foot).is_empty(), "on top is not under")
	# Under the lifted foot.
	foot.rise = def.lift_m
	player.position = Vector3(pair.foot_x(foot), player.body_half_height, 0.0)
	check_eq(pair.bodies_under(foot).size(), 1, "under it")
	foot.rise = 0.0
	pair._impact(foot)
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 2, "a heart")
	check(player.flat_left > 0.0, "flat")
	check(absf(player.position.x - pair.foot_x(foot)) >= pair.width_m() * 0.5, "put beside the foot, not inside it")
	check_eq(player.velocity, Vector3.ZERO, "still")


# --- The later ramen: data ----------------------------------------------------------------------------------------

func test_the_spawn_def_and_the_later_ramen_def_are_data_with_the_values_of_the_task() -> void:
	var def: RamenSpawnDefScript = _spawn_def()
	check_eq(def.interval_min_s, 8.0, "interval from 8 s")
	check_eq(def.interval_max_s, 20.0, "to 20 s")
	check_eq(def.total_min, 3, "3")
	check_eq(def.total_max, 6, "to 6 per life")
	check_eq(def.max_alive, 2, "two alive at most")
	check_eq(def.telegraph_s, 1.0, "a second of telegraph")
	check(def.source_weights.has("cup") and def.source_weights.has("bowl") and def.source_weights.has("chopsticks"), "cups, bowls and chopsticks")
	check(def.trigger_weights.has("timer") and def.trigger_weights.has("zone") and def.trigger_weights.has("grab_end"), "timer, zone, grab end")
	check(def.ramen_scene != null, "the scene")
	var ramen: RamenDefScript = _def("res://data/enemies/ramen_later.tres") as RamenDefScript
	check(ramen.countdown_enabled, "the countdown is on")
	check_eq(ramen.countdown_max_points, 5, "from 5 of 10 points")
	check_eq(ramen.body_points, 10, "of 10")
	check_eq(ramen.countdown_s_per_point, 10.0, "10 s a point")
	var first: RamenDefScript = _def("res://data/enemies/ramen_first.tres") as RamenDefScript
	check(not first.countdown_enabled, "the first one's is not changed")
	check_eq(first.sets_flag_on_death, "ramen1_defeated", "and still sets its flag")
	check_eq(ramen.sets_flag_on_death, "", "the later ones set no flag")
	for entry: Resource in _layout().section("kitchen").spawns:
		check(not entry.required_for_progress, "nothing of the kitchen's random things is required for progress")


# --- The spawner -------------------------------------------------------------------------------------------------

func test_the_same_seed_and_life_roll_the_same_a_new_life_or_seed_rolls_anew() -> void:
	var a: RamenSpawnerScript = _spawner(1234, 1)
	var b: RamenSpawnerScript = _spawner(1234, 1)
	_run(a, 200.0)
	_run(b, 200.0)
	check_eq(a.history.size(), b.history.size(), "the same number of events")
	for i: int in a.history.size():
		check_eq(a.history[i], b.history[i], "event %d" % i)
	check(a.history.size() > 0, "something happened")
	var next_life: RamenSpawnerScript = _spawner(1234, 2)
	var other_seed: RamenSpawnerScript = _spawner(4321, 1)
	check(next_life.rolled_intervals[0] != a.rolled_intervals[0], "life 2 rolls its own first interval")
	check(other_seed.rolled_intervals[0] != a.rolled_intervals[0], "another run rolls its own")
	var intervals: Dictionary = {}
	for life: int in range(1, 21):
		intervals[snappedf(_spawner(1234, life).rolled_intervals[0], 0.0001)] = true
	check(intervals.size() >= 18, "twenty lives roll about twenty different first waits (%d)" % intervals.size())


func test_every_life_has_three_to_six_and_every_wait_is_eight_to_twenty_seconds() -> void:
	var def: RamenSpawnDefScript = _spawn_def()
	var totals: Dictionary = {}
	for life: int in range(1, 41):
		var sp: RamenSpawnerScript = _spawner(777, life)
		_run(sp, 600.0)
		totals[sp.total_planned] = true
		check(sp.total_planned >= def.total_min and sp.total_planned <= def.total_max, "life %d: total %d" % [life, sp.total_planned])
		check_eq(sp.spawn_events().size(), sp.total_planned, "life %d: exactly its total came, and no more" % life)
		for wait: float in sp.rolled_intervals:
			check(wait >= def.interval_min_s and wait <= def.interval_max_s, "life %d: wait %.2f" % [life, wait])
		check_eq(int(sp.phase), int(RamenSpawnerScript.Phase.DONE), "life %d: done" % life)
	check(totals.size() >= 4, "all of 3, 4, 5, 6 turn up (%s)" % str(totals.keys()))


func test_every_spawn_has_a_one_second_telegraph_and_the_first_comes_after_the_first_wait() -> void:
	var sp: RamenSpawnerScript = _spawner(31, 1)
	_run(sp, 400.0)
	var times: Array[float] = []
	var last_telegraph: float = -1.0
	for entry: Dictionary in sp.history:
		if entry["event"] == "telegraph":
			last_telegraph = float(entry["time"])
		else:
			check(absf(float(entry["time"]) - last_telegraph - 1.0) < 0.03, "telegraph %.2f -> spawn %.2f" % [last_telegraph, float(entry["time"])])
			times.append(float(entry["time"]))
	check(times.size() > 0, "spawned")
	check(float(sp.history[0]["time"]) >= sp.rolled_intervals[0] - 0.03, "not before the first interval")
	# The source shows its warning meanwhile.
	var box: HotContainerScript = sp.sources()[0] as HotContainerScript
	check(not box.rattling, "quiet again after")


func test_the_sources_and_triggers_are_picked_by_weight_and_a_weight_of_zero_never_comes_up() -> void:
	var kinds: Dictionary = {}
	var triggers: Dictionary = {}
	for life: int in range(1, 61):
		var sp: RamenSpawnerScript = _spawner(5, life)
		_run(sp, 600.0)
		for k: String in _kinds(sp, "spawn"):
			kinds[k] = int(kinds.get(k, 0)) + 1
		for entry: Dictionary in sp.history:
			if entry["event"] == "spawn":
				triggers[String(entry["trigger"])] = int(triggers.get(String(entry["trigger"]), 0)) + 1
	check(kinds.has("cup") and kinds.has("bowl") and kinds.has("chopsticks"), "every source turns up: " + str(kinds))
	check(int(kinds["cup"]) > int(kinds["chopsticks"]) * 0.8, "cups (weight 3) are not rarer than chopsticks (weight 2): " + str(kinds))
	check(triggers.has("timer") and triggers.has("zone") and triggers.has("grab_end"), "every trigger turns up: " + str(triggers))
	var no_cups: RamenSpawnDefScript = _spawn_def().duplicate() as RamenSpawnDefScript
	no_cups.source_weights = {"cup": 0.0, "bowl": 1.0, "chopsticks": 1.0}
	for life: int in range(1, 11):
		var sp: RamenSpawnerScript = _spawner(5, life, no_cups)
		_run(sp, 600.0)
		check(not _kinds(sp, "spawn").has("cup"), "life %d: a weight of 0 never comes up" % life)


func test_a_zone_trigger_waits_for_him_to_come_into_a_zone_and_a_grab_trigger_for_a_grab_each_with_a_fallback() -> void:
	var zone_def: RamenSpawnDefScript = _spawn_def().duplicate() as RamenSpawnDefScript
	zone_def.trigger_weights = {"zone": 1.0}
	var sp: RamenSpawnerScript = _spawner(8, 1, zone_def)
	_run(sp, 19.0, 5.0) # out of every zone, under the fallback
	check_eq(sp.spawn_events().size() + _kinds(sp, "telegraph").size(), 0, "nothing while he stays out of the zones")
	check_eq(int(sp.phase), int(RamenSpawnerScript.Phase.WAITING), "waiting for a zone")
	sp.step(DT, 25.0) # into the first zone
	check_eq(int(sp.phase), int(RamenSpawnerScript.Phase.TELEGRAPH), "he came in: the telegraph")
	check_eq(String(sp.history[0]["trigger"]), "zone", "by the zone")
	check(not bool(sp.history[0]["fell_back"]), "not by the fallback")
	var grab_def: RamenSpawnDefScript = _spawn_def().duplicate() as RamenSpawnDefScript
	grab_def.trigger_weights = {"grab_end": 1.0}
	var gp: RamenSpawnerScript = _spawner(8, 1, grab_def)
	_run(gp, 19.0)
	check_eq(_kinds(gp, "telegraph").size(), 0, "nothing without a grab")
	gp.notify_grab_ended()
	gp.step(DT, 5.0)
	check_eq(int(gp.phase), int(RamenSpawnerScript.Phase.TELEGRAPH), "a grab ended: the telegraph")
	var late: RamenSpawnerScript = _spawner(8, 1, zone_def)
	_run(late, 60.0)
	check(_kinds(late, "telegraph").size() > 0, "a trigger that never comes is a timer after all")
	check(bool(late.history[0]["fell_back"]), "and says so")
	check(float(late.history[0]["time"]) >= late.rolled_intervals[0] + zone_def.trigger_fallback_s - 0.1, "after the fallback time")


func test_nothing_counts_while_he_is_off_the_lane() -> void:
	var sp: RamenSpawnerScript = _spawner(2, 1)
	_run(sp, 300.0, 500.0) # far outside 0..100
	check_eq(sp.history.size(), 0, "nothing happened")
	check_eq(sp.elapsed, 0.0, "no time passed")


func test_at_most_two_are_alive_and_a_third_waits_for_a_free_place() -> void:
	var sp: RamenSpawnerScript = _spawner(11, 1)
	var made: Array[Node3D] = []
	sp.spawn_callable = func(_source: Node, _info: Dictionary) -> Node3D:
		var ramen: Node3D = RamenLaterScene.instantiate() as Node3D
		_nodes.append(ramen)
		made.append(ramen)
		return ramen
	var total_def: RamenSpawnDefScript = sp.def
	sp.total_planned = 6
	_run(sp, 300.0)
	check_eq(made.size(), 2, "two came and the rest wait: %d" % made.size())
	check_eq(sp.alive_count(), 2, "both alive")
	made[0].set("alive", false)
	_run(sp, 100.0)
	check_eq(made.size(), 3, "one died: one more came")
	check(sp.alive_count() <= total_def.max_alive, "never more than the cap")


func test_the_telegraph_shows_on_the_source_and_goes_when_it_is_over() -> void:
	var def: RamenSpawnDefScript = _spawn_def().duplicate() as RamenSpawnDefScript
	def.source_weights = {"cup": 1.0, "bowl": 0.0, "chopsticks": 0.0}
	var sp: RamenSpawnerScript = _spawner(3, 1, def)
	var box: HotContainerScript = sp.sources()[0] as HotContainerScript
	var seen_rattle: bool = false
	var t: float = 0.0
	while t < 60.0 and sp.spawn_events().is_empty():
		sp.step(DT, 5.0)
		t += DT
		seen_rattle = seen_rattle or box.rattling
	check(seen_rattle, "the lid rattled")
	check(not box.rattling, "and stopped when it came out")
	var chop_def: RamenSpawnDefScript = _spawn_def().duplicate() as RamenSpawnDefScript
	chop_def.source_weights = {"cup": 0.0, "bowl": 0.0, "chopsticks": 1.0}
	var cp: RamenSpawnerScript = _spawner(3, 1, chop_def)
	var chop: Node3D = cp.sources()[2] as Node3D
	var dangled: bool = false
	t = 0.0
	while t < 60.0 and cp.spawn_events().is_empty():
		cp.step(DT, 5.0)
		t += DT
		dangled = dangled or bool(chop.get("strand_out"))
	check(dangled, "a strand dangled off the chopsticks")
	check(not bool(chop.get("strand_out")), "and let go")


func test_a_container_is_a_source_with_a_point_to_come_out_of_on_the_table_beside_it() -> void:
	var box: HotContainerScript = _box("res://data/hazards/hot_cup.tres", 10.0)
	check_eq(String(box.source_kind()), "cup", "its kind")
	check(box.can_source(), "always")
	check(absf(box.emerge_point().x - 10.0) < 0.001 and absf(box.emerge_point().y - box.rim_y()) < 0.001, "out of the rim")
	var right: Vector3 = box.emerge_target(1.0, 1.0)
	var left: Vector3 = box.emerge_target(-1.0, 1.0)
	check(right.x > box.right_x() + 0.5 and left.x < box.left_x() - 0.5, "to the table beside it, clear of the rim")
	check_eq(right.y, box.table_y(), "on the table")
	check(box.hop_clearance_m() > box.rim_m(), "an arc over the rim")


# --- The seed option ---------------------------------------------------------------------------------------------

func test_the_seed_option_is_debug_only_and_must_be_a_number_above_zero() -> void:
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=42"]), true), 42, "42")
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=42"]), false), 0, "not in a release build")
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=abc"]), true), 0, "text is nothing")
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=0"]), true), 0, "zero is nothing")
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=-5"]), true), 0, "negative is nothing")
	check_eq(SpawnPickScript.seed_from_args(PackedStringArray([]), true), 0, "absent is nothing")
	check(SpawnPickScript.seed_from_args(PackedStringArray(["--seed=99999999999999"]), true) <= 2147483646, "huge is clamped")
	check(SpawnPickScript.mix(5, "a", 1) != SpawnPickScript.mix(5, "a", 2), "mixes the index in")
	check(SpawnPickScript.mix(5, "a", 1) != SpawnPickScript.mix(5, "b", 1), "and the key")
	check_eq(SpawnPickScript.mix(5, "a", 1), SpawnPickScript.mix(5, "a", 1), "the same every time")
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var own: int = gs.run_seed()
	check(own > 0 and gs.run_seed() == own, "a game's own seed is made once")
	var other: GameStateScript = GameStateScript.new()
	_nodes.append(other)
	check(other.run_seed() != own or own == 0, "and a new game makes a new one")
