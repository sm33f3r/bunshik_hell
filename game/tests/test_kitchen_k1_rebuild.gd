extends "res://tests/base_test.gd"
## Task 3c-ii-a2 (K1 rebuilt), fast checks on fresh instances: the long deep break tables and the far back wall, the
## gap worker as the way the soft-lock check needs, one body / tool / container / pair of feet for every back worker,
## the closed containers with their lid and outline, and the spawner keeping to his side of the gap worker.
## Real input and real physics: physics/test_kitchen_k1_rebuild_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const SideWorkerPlacementScript := preload("res://maps/layout/side_worker_placement.gd")
const SideWorkerFrameScript := preload("res://maps/layout/side_worker_frame.gd")
const SideWorkerDefScript := preload("res://maps/layout/side_worker_def.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const HotContainerDefScript := preload("res://hazards/hot_container_def.gd")
const RamenSpawnerScript := preload("res://enemies/ramen_spawner.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DdeokScript := preload("res://player/ddeok.gd")

const M: float = 0.1745

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func _placed(layout: MapLayoutScript) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	return LayoutGeometryScript.resolve(layout, _reach(), {"left": d.next_table_min_x, "right": d.next_table_max_x,
		"top": d.next_table_top_y, "thickness": d.dims().next_table_thickness_cm * d.m_per_cm()})


func _gap_of(layout: MapLayoutScript) -> SideWorkerPlacementScript:
	return LayoutGeometryScript.side_workers(layout)[0]


# --- Tables and room ----------------------------------------------------------------------------------

func test_four_long_deep_tables_at_the_same_height_and_no_table_touches_the_back_wall() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var section: Resource = layout.section("kitchen")
	var wall: Resource = section.back_walls[0]
	var m: float = _data().m_per_cm()
	var lane_half: float = _data().dims().counter_depth_cm * m * 0.5
	var wall_z: float = -lane_half - wall.gap_cm * m
	for i: int in range(1, 5):
		var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t%d" % i)
		check(absf(table.length() - 24.0) < 0.5, "table %d is about 24 m long (%.2f)" % [i, table.length()])
		check(absf(table.top - 14.156) < 0.01, "table %d: top %.3f" % [i, table.top])
		var back_z: float = lane_half - table.def.depth_cm * m
		check(back_z < -lane_half - 2.0, "table %d runs on behind the lane (back edge z %.2f)" % [i, back_z])
		check(back_z - wall_z > 8.0, "table %d is far from the back wall (%.2f m)" % [i, back_z - wall_z])


func test_the_layout_passes_and_the_gap_is_too_wide_to_jump_and_the_floor_is_closed_under_him() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var reach: JumpReachScript = _reach()
	check(LayoutGeometryScript.validate(placed, reach, layout).is_empty(), str(LayoutGeometryScript.validate(placed, reach, layout)))
	var problems: Array[String] = ProgressGraphScript.problems(layout, placed, reach, load(MapFlowScript.WHEEL_DEF_PATH))
	check(problems.is_empty(), str(problems))
	var t2: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t2")
	var t3: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k1_t3")
	check(t3.left - t2.right > reach.jump_distance, "gap %.2f m, longest jump %.2f m" % [t3.left - t2.right, reach.jump_distance])
	var worker: SideWorkerPlacementScript = _gap_of(layout)
	check_eq(worker.left_platform_id + " " + worker.right_platform_id, "k1_t2 k1_t3", "between tables 2 and 3")
	var frame: SideWorkerFrameScript = LayoutGeometryScript.worker_frame(placed, worker, reach.m_per_cm)
	check(frame.seat_top - frame.floor_y > reach.jump_height + 1.0, "his chair is far too tall to jump")
	check(absf(frame.rest.y - t2.top) < 0.01, "the palm rests at table-top height")
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	check_eq(LayoutGeometryScript.lane_stretches(lane, placed, layout, reach.m_per_cm).size(), 2, "the floor is cut in two")


func test_the_soft_lock_check_needs_the_gap_worker() -> void:
	var reach: JumpReachScript = _reach()
	var whole: Array[String] = ProgressGraphScript.unreachable(_layout(), _placed(_layout()), reach, {}, "k1_t2", ["kitchen"] as Array[String])
	check(not whole.has("k1_t3") and not whole.has("k1_t4"), "with his hand, tables 3 and 4 are reached from table 2: " + str(whole))
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var worker: SideWorkerPlacementScript = _gap_of(layout)
	var def: SideWorkerDefScript = worker.def.duplicate() as SideWorkerDefScript
	def.window_s = 0.0 # he is still sitting there, but his hand takes nobody across
	worker.def = def
	var cut: Array[String] = ProgressGraphScript.unreachable(layout, _placed(layout), reach, {}, "k1_t2", ["kitchen"] as Array[String])
	check(cut.has("k1_t3") and cut.has("k1_t4"), "without his hand they cannot: " + str(cut))


func test_a_hand_that_never_gives_a_window_is_a_soft_lock() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var worker: SideWorkerPlacementScript = _gap_of(layout)
	var def: SideWorkerDefScript = worker.def.duplicate() as SideWorkerDefScript
	def.window_s = 0.0
	worker.def = def
	var problems: Array[String] = ProgressGraphScript.side_worker_problems(layout, _placed(layout), _reach())
	check(not problems.is_empty(), "reported")


func test_the_gap_workers_numbers_and_the_empty_second_slot() -> void:
	var layout: MapLayoutScript = _layout()
	var section: Resource = layout.section("kitchen")
	check_eq(section.side_workers.size(), 2, "one worker and a slot")
	check(not section.side_workers[1].active(), "the slot is empty")
	var def: SideWorkerDefScript = _gap_of(layout).def
	check_eq(def.raise_s, 1.2, "raise")
	check_eq(def.window_s, 2.0, "window")
	check_eq(def.telegraph_s, 0.8, "mouth telegraph")
	check_eq(def.cooldown_s, 1.0, "cooldown")
	check_eq(def.damage_half_hearts, 4, "two hearts")
	check_eq(def.eaten_kills, false, "eaten does not kill")


# --- The back workers ---------------------------------------------------------------------------------

func test_every_back_worker_has_a_body_one_tool_one_container_and_feet_and_each_table_has_two_or_three() -> void:
	var section: Resource = _layout().section("kitchen")
	var count: Dictionary = {}
	var per_table: Dictionary = {}
	for entry: Resource in section.spawns:
		var worker: String = String(entry.params.get("worker_id", ""))
		if worker == "":
			continue
		var kind: String = "tool"
		if entry.group == "feet":
			kind = "feet"
		elif entry.group == "worker":
			kind = "body"
			per_table[entry.platform_id] = int(per_table.get(entry.platform_id, 0)) + 1
		count[worker + " " + kind] = int(count.get(worker + " " + kind, 0)) + 1
	for fixture: Resource in section.fixtures:
		if fixture.kind == "hot_container":
			count[fixture.worker_id + " box"] = int(count.get(fixture.worker_id + " box", 0)) + 1
	for i: int in range(1, 9):
		for kind: String in ["body", "tool", "feet", "box"]:
			check_eq(count.get("w%d %s" % [i, kind], 0), 1, "w%d: one %s" % [i, kind])
	check_eq(per_table.size(), 4, "at every table")
	for table: String in per_table:
		check(per_table[table] >= 2 and per_table[table] <= 3, "%s: %d workers" % [table, per_table[table]])


# --- The containers -----------------------------------------------------------------------------------

func _box(path: String) -> HotContainerScript:
	var box: HotContainerScript = HotContainerScript.new()
	box.setup(load(path) as HotContainerDefScript, M, "w1")
	_nodes.append(box)
	return box


func test_a_container_is_closed_all_round_and_wears_its_peeled_paper_lid() -> void:
	for path: String in ["res://data/hazards/hot_cup.tres", "res://data/hazards/hot_bowl.tres"]:
		var box: HotContainerScript = _box(path)
		var shell: MeshInstance3D = box.get_node("Shell") as MeshInstance3D
		var mesh: CylinderMesh = shell.mesh as CylinderMesh
		check(mesh != null and not mesh.cap_top, "%s: a round wall, open at the top" % path)
		var bounds: AABB = shell.get_aabb()
		check(bounds.size.z > bounds.size.x * 0.95, "%s: as deep as wide: no cut-open front" % path)
		var lid: Node3D = box.get_node("Lid") as Node3D
		check(lid.visible and lid.get_node_or_null("Paper") != null, "%s: the paper lid is there" % path)
		check(lid.rotation.z > 1.0, "%s: peeled back" % path)
		check(absf(lid.position.x + box.outer_width_m() * 0.5) < 0.15, "%s: attached at the rim's edge" % path)


func test_his_outline_shows_only_while_he_is_inside() -> void:
	var box: HotContainerScript = _box("res://data/hazards/hot_cup.tres")
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = DdeokScript.new()
	player.game_state = gs
	_nodes.append(player)
	player.position = Vector3(0.0, box.inside_floor_m() + player.body_half_height, 0.0)
	check(box.hides_player(player), "inside")
	player.position = Vector3(box.outer_width_m(), player.body_half_height, 0.0)
	check(not box.hides_player(player), "beside it")
	player.position = Vector3(0.0, box.rim_m() + player.body_half_height, 0.0)
	check(not box.hides_player(player), "on top of the rim: he is seen anyway")


# --- The spawner --------------------------------------------------------------------------------------

func test_the_spawner_picks_only_sources_on_his_side_of_the_gap_worker() -> void:
	var spawner: RamenSpawnerScript = RamenSpawnerScript.new()
	_nodes.append(spawner)
	spawner.configure(load("res://data/spawns/ramen_spawn_k1.tres"), 4242, 1)
	var near: HotContainerScript = _box("res://data/hazards/hot_cup.tres")
	near.position = Vector3(10.0, 0.0, 0.0)
	var far: HotContainerScript = _box("res://data/hazards/hot_cup.tres")
	far.position = Vector3(80.0, 0.0, 0.0)
	var used: Array[Node] = []
	spawner.spawn_callable = func(source: Node, _info: Dictionary) -> Node3D:
		used.append(source)
		return null
	spawner.bind([near, far] as Array[Node], [] as Array[Vector2], Vector2(0.0, 100.0), [50.0] as Array[float])
	var t: float = 0.0
	while t < 200.0:
		spawner.step(1.0 / 60.0, 20.0)
		t += 1.0 / 60.0
	check(used.size() >= 3, "it spawned (%d)" % used.size())
	check(not used.has(far), "never beyond him")
