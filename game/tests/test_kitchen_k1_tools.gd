extends "res://tests/base_test.gd"
## Task 3c-ii-a-fix, fast checks on fresh instances: the workers' chopsticks only grab (wooden, thicker), the toothpick
## (the only stabbing hazard of the kitchen: def values, clock, shadow telegraph, the reaction table's "stab"), which
## worker holds what (layout data), and the collision sizes of the cup, the bowl and the foot, which the new pictures
## must not change. Real input: physics/test_kitchen_k1_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const ChopsticksDefScript := preload("res://hazards/chopsticks_def.gd")
const ToothpickDefScript := preload("res://hazards/toothpick_def.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const HotContainerDefScript := preload("res://hazards/hot_container_def.gd")
const WorkerFeetScript := preload("res://hazards/worker_feet.gd")
const WorkerFootDefScript := preload("res://hazards/worker_foot_def.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const DdeokScript := preload("res://player/ddeok.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")
const ToothpickScene: PackedScene = preload("res://hazards/worker_toothpick.tscn")
const ChopsticksScene: PackedScene = preload("res://hazards/worker_chopsticks.tscn")

const DT: float = 1.0 / 60.0
## The 3c-ii-a world scale the collision values were made with (metres per real centimetre).
const M: float = 0.1745

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _player(gs: GameStateScript) -> DdeokScript:
	var player: DdeokScript = DdeokScript.new()
	player.game_state = gs
	player.tuning = load("res://data/movement_tuning.tres") as MovementTuningScript
	player.grounded = true
	_nodes.append(player)
	return player


func _zone(scene: PackedScene, seed_value: int) -> Node3D:
	var zone: Node3D = scene.instantiate() as Node3D
	zone.set("m_per_cm", M)
	zone.set("width_m", 8.0)
	zone.get("rng").seed = seed_value
	zone.call("start")
	_nodes.append(zone)
	return zone


# --- The workers' chopsticks: grab only, wooden -------------------------------------------------------------------

func test_a_workers_chopsticks_have_no_damage_are_wooden_and_thicker_than_the_steel_ones() -> void:
	var worker: ChopsticksDefScript = load("res://data/hazards/worker_chopsticks.tres") as ChopsticksDefScript
	var dining: ChopsticksDefScript = load("res://data/hazards/chopsticks.tres") as ChopsticksDefScript
	check_eq(worker.damage_half_hearts, 0, "no stab damage")
	check_eq(dining.damage_half_hearts, 0, "the dining room's only grab too")
	check_eq(dining.stick_thickness_m, 0.12, "the dining room's sticks look as before")
	check_eq(dining.stick_color, Color(0.72, 0.74, 0.78), "steel")
	check(worker.stick_thickness_m > dining.stick_thickness_m, "a little thicker")
	var c: Color = worker.stick_color
	check(c.r > c.g and c.g > c.b and c.r > 0.75, "light wood: warm and bright")
	check_eq(worker.throw_after_s, 2.0, "the throw rule is the same")
	check_eq(worker.wiggle_required, 4, "and the wiggle")


func test_the_workers_pinch_grabs_him_without_hurting() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	var zone: Node3D = _zone(ChopsticksScene, 3)
	player.position = Vector3(1.0, 0.32, 0.0)
	zone.set("target_player", player)
	var guard: int = 0
	while int(zone.get("phase")) != 2 and guard < 3000:
		zone.call("step", DT)
		guard += 1
	check(zone.get("held"), "it holds him")
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS, "and it cost nothing")


# --- The toothpick ------------------------------------------------------------------------------------------------

func test_the_toothpick_def_has_the_given_values() -> void:
	var def: ToothpickDefScript = load("res://data/hazards/worker_toothpick.tres") as ToothpickDefScript
	check_eq(def.damage_half_hearts, 2, "a heart")
	check_eq(def.telegraph_s, 0.8, "0.8 s telegraph")
	check_eq(def.cooldown_min_s, 2.0, "rests 2 ...")
	check_eq(def.cooldown_max_s, 5.0, "... to 5 s")
	check_eq(def.strike_height_m, 3.0, "reaches down the zone's column to the table top")
	var steel: ChopsticksDefScript = load("res://data/hazards/worker_chopsticks.tres") as ChopsticksDefScript
	check(def.pick_thickness_cm * M < steel.stick_thickness_m * 0.6, "much thinner than the chopsticks")
	check_eq(def.pick_length_cm, 7.0, "the prologue's pick")


func test_the_toothpick_clock_telegraphs_with_its_shadow_before_every_stab_and_stays_in_its_ranges() -> void:
	var def: ToothpickDefScript = load("res://data/hazards/worker_toothpick.tres") as ToothpickDefScript
	for seed_value: int in [1, 7, 42]:
		var gs: GameStateScript = GameStateScript.new()
		_nodes.append(gs)
		var zone: Node3D = _zone(ToothpickScene, seed_value)
		zone.set("target_player", _player(gs))
		var telegraphs: int = 0
		var shadow_each_time: bool = true
		var t: float = 0.0
		var rest_from: float = 0.0
		var rests: Array[float] = []
		var tele_from: float = -1.0
		var tele_lens: Array[float] = []
		var last_phase: int = int(zone.get("phase"))
		while t < 120.0:
			zone.call("step", DT)
			t += DT
			var phase: int = int(zone.get("phase"))
			if phase != last_phase:
				if phase == 1:
					telegraphs += 1
					shadow_each_time = shadow_each_time and bool(zone.call("shadow_shown"))
					tele_from = t
					rests.append(t - rest_from)
				elif phase == 2:
					tele_lens.append(t - tele_from)
				elif phase == 0:
					rest_from = t
				last_phase = phase
		check(telegraphs >= 12, "seed %d: %d stabs in two minutes" % [seed_value, telegraphs])
		check_eq(int(zone.get("strikes")) >= telegraphs - 1, true, "seed %d: a stab for every telegraph" % seed_value)
		check(shadow_each_time, "seed %d: the shadow is up at every telegraph" % seed_value)
		for len_s: float in tele_lens:
			check(absf(len_s - def.telegraph_s) < 0.03, "seed %d: telegraph %.2f s" % [seed_value, len_s])
		for rest: float in rests.slice(1):
			check(rest >= def.cooldown_min_s - 0.03 and rest <= def.cooldown_max_s + 0.03, "seed %d: rest %.2f s" % [seed_value, rest])
		var distinct: Dictionary = {}
		for rest: float in rests:
			distinct[snappedf(rest, 0.1)] = true
		check(distinct.size() > 3, "seed %d: the rests are random" % seed_value)


func test_a_toothpick_stab_hurts_him_a_heart_only_when_it_lands_on_him() -> void:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	var player: DdeokScript = _player(gs)
	var zone: Node3D = _zone(ToothpickScene, 5)
	zone.set("target_player", player)
	player.position = Vector3(1.0, 0.32, 0.0)
	var guard: int = 0
	while int(zone.get("strikes")) < 1 and guard < 3000:
		zone.call("step", DT)
		guard += 1
	check_eq(gs.hearts, GameStateScript.MAX_HEARTS - 2, "a heart")
	var gs2: GameStateScript = GameStateScript.new()
	_nodes.append(gs2)
	var far: DdeokScript = _player(gs2)
	var zone2: Node3D = _zone(ToothpickScene, 5)
	zone2.set("target_player", far)
	far.position = Vector3(60.0, 0.32, 0.0)
	guard = 0
	while int(zone2.get("strikes")) < 1 and guard < 3000:
		zone2.call("step", DT)
		guard += 1
	check_eq(gs2.hearts, GameStateScript.MAX_HEARTS, "elsewhere: nothing")


func test_the_reaction_table_has_a_stab_that_kills_the_food_and_leaves_the_bottle_and_the_ramen_alone() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	for material: String in ["soft", "crunchy", "segmented", "fried", "tall_rigid", "tube"]:
		check_eq(table.lookup(ReactionTableScript.ATTACK_STAB, material)["reaction"], "kill", "%s: killed" % material)
	for material: String in ["noodle", "bottle_upright", "bottle_fallen"]:
		check_eq(table.lookup(ReactionTableScript.ATTACK_STAB, material)["reaction"], "absorb", "%s: absorbs it" % material)


# --- Which worker holds what ---------------------------------------------------------------------------------------

func test_toothpick_workers_sit_at_tables_2_and_4_and_every_worker_has_exactly_one_tool() -> void:
	var kitchen: Resource = _layout().section("kitchen")
	var tools: Dictionary = {}
	var toothpick_tables: Array[String] = []
	var chopstick_tables: Array[String] = []
	for entry: Resource in kitchen.spawns:
		var worker: String = String(entry.params.get("worker_id", ""))
		if worker == "" or entry.group == "feet" or entry.group == "worker":
			continue # his feet and his body, not a tool
		tools[worker] = int(tools.get(worker, 0)) + 1
		var path: String = entry.scene.resource_path
		if path.ends_with("worker_toothpick.tscn"):
			toothpick_tables.append(String(entry.platform_id))
		elif path.ends_with("worker_chopsticks.tscn"):
			chopstick_tables.append(String(entry.platform_id))
		else:
			check(false, "%s: an unknown tool %s" % [worker, path])
	toothpick_tables.sort()
	check_eq(toothpick_tables, ["k1_t2", "k1_t4"] as Array[String], "one toothpick worker at tables 2 and 4")
	chopstick_tables.sort()
	check_eq(chopstick_tables, ["k1_t1", "k1_t1", "k1_t2", "k1_t3", "k1_t3", "k1_t4"] as Array[String], "six chopsticks workers")
	check_eq(tools.size(), 8, "eight workers")
	for worker: String in tools:
		check_eq(tools[worker], 1, "%s holds exactly one tool" % worker)


# --- The pictures changed, the collision did not -------------------------------------------------------------------

func _boxes(root: Node) -> Dictionary:
	var out: Dictionary = {}
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		out[String(shape.name)] = [(shape.shape as BoxShape3D).size, shape.position]
	return out


func _same(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < 0.001


func test_the_cup_and_the_bowl_collide_exactly_as_in_3c_ii_a() -> void:
	for spec: Dictionary in [
			{"path": "res://data/hazards/hot_cup.tres", "w": 8.5, "h": 11.0},
			{"path": "res://data/hazards/hot_bowl.tres", "w": 15.0, "h": 7.5}]:
		var box: HotContainerScript = HotContainerScript.new()
		box.setup(load(String(spec["path"])) as HotContainerDefScript, M, "w1")
		_nodes.append(box)
		var w: float = float(spec["w"]) * M
		var h: float = float(spec["h"]) * M
		var wall: float = 1.5 * M
		var base: float = 1.5 * M
		var shapes: Dictionary = _boxes(box)
		check_eq(shapes.size(), 3, "%s: three boxes" % spec["path"])
		check(_same(shapes["Base"][0], Vector3(w, base, 2.0)) and _same(shapes["Base"][1], Vector3(0.0, base * 0.5, 0.0)), "%s: the base" % spec["path"])
		check(_same(shapes["WallLeft"][0], Vector3(wall, h, 2.0)) and _same(shapes["WallLeft"][1], Vector3(-(w - wall) * 0.5, h * 0.5, 0.0)), "%s: the left wall" % spec["path"])
		check(_same(shapes["WallRight"][0], Vector3(wall, h, 2.0)) and _same(shapes["WallRight"][1], Vector3((w - wall) * 0.5, h * 0.5, 0.0)), "%s: the right wall" % spec["path"])


func test_a_foot_collides_as_a_12_by_8_cm_box_2_4_m_deep_and_its_numbers_did_not_change() -> void:
	var def: WorkerFootDefScript = load("res://data/hazards/worker_foot.tres") as WorkerFootDefScript
	check_eq(def.width_cm, 12.0, "width")
	check_eq(def.height_cm, 8.0, "height")
	check_eq(def.lift_m, 1.2, "lift")
	check_eq(def.lift_s, 1.0, "lift time")
	check_eq(def.hold_s, 0.2, "the short pause at the top")
	check_eq(def.stomp_s, 0.1, "stomp")
	check_eq(def.damage_half_hearts, 2, "a heart")
	var pair: WorkerFeetScript = WorkerFeetScript.new()
	pair.def = def
	pair.m_per_cm = M
	_nodes.append(pair)
	pair.build()
	check_eq(pair.feet.size(), 2, "two feet")
	for foot: WorkerFeetScript.Foot in pair.feet:
		var shapes: Dictionary = _boxes(foot.body)
		check_eq(shapes.size(), 1, "one collision box a foot")
		var one: Array = shapes["CollisionShape3D"]
		check(_same(one[0], Vector3(12.0 * M, 8.0 * M, 2.4)), "the box is the same size")
		check(_same(one[1], Vector3(0.0, 4.0 * M, 0.0)), "and in the same place")
		check(foot.look != null, "the slipper is a picture of its own")
	# A lifted foot turns its picture, not its box.
	var foot: WorkerFeetScript.Foot = pair.feet[0]
	foot.phase = WorkerFeetScript.Phase.HOLD
	foot.rise = def.lift_m
	pair.step(0.0)
	check(absf(foot.look.rotation.x) > 0.3, "the sole turns to the camera")
	check(foot.body.rotation.is_zero_approx(), "the collision body does not turn")
