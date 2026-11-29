extends "res://tests/base_test.gd"
## Task 3c-i-b, fast checks (no physics): the first 라면's def and reaction rows, its swell stages and
## wear-off on a fresh instance, its drop and unlock, the flag and seen cutscenes in the save, the layout
## data (placement, door switches, checkpoint gate, the 정수기) and the progress graph + lane rules.
## The real-input versions are in tests/physics/test_ramen_fight_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const MapSectionScript := preload("res://maps/layout/map_section.gd")
const SpawnEntryScript := preload("res://maps/layout/spawn_entry.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const RamenScript := preload("res://enemies/ramen.gd")
const RamenDefScript := preload("res://enemies/ramen_def.gd")
const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")

const RAMEN_SCENE: String = "res://enemies/ramen.tscn"
const DEF_PATH: String = "res://data/enemies/ramen_first.tres"
const TABLE_PATH: String = "res://data/reaction_table.tres"
const FLAG: String = "ramen1_defeated"
const TEMP_DIR := "user://test_tmp_ramen"

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _def() -> RamenDefScript:
	return load(DEF_PATH) as RamenDefScript


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _data().m_per_cm())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed() -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(_layout(), _reach(), _anchor())


func _lane_depth() -> float:
	return _data().dims().counter_depth_cm * _data().m_per_cm()


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	_nodes.append(gs)
	return gs


## A 라면 outside the scene tree, with its own GameState.
func _ramen(gs: GameStateScript) -> RamenScript:
	var ramen: RamenScript = (load(RAMEN_SCENE) as PackedScene).instantiate() as RamenScript
	_nodes.append(ramen)
	ramen.game_state = gs
	ramen.m_per_cm = _data().m_per_cm()
	ramen.setup()
	return ramen


func _entry() -> SpawnEntryScript:
	for entry: SpawnEntryScript in _layout().section("kitchen_front").spawns:
		if entry.group == "ramen":
			return entry
	return null


# --- Def and reactions ------------------------------------------------------------------------------

func test_the_def_holds_the_numbers() -> void:
	var d: RamenDefScript = _def()
	check_eq(d.id, "ramen_first", "id")
	check_eq(d.material, "noodle", "the noodle row")
	check_eq(d.contact_damage_half_hearts, 2, "contact: 1 heart")
	check_eq(d.lash_damage_half_hearts, 2, "lash: 1 heart")
	check_eq(d.lash_range_m, 4.0, "4 m")
	check_eq(d.lash_telegraph_s, 0.6, "0.6 s warning")
	check(d.lash_cooldown_s > 0.0, "a cooldown")
	var walk: float = (load("res://data/movement_tuning.tres") as Resource).get("max_speed")
	check(absf(d.creep_speed_mps / walk - 0.4) < 0.01, "about 40%% of his walk speed (%.2f of %.2f)" % [d.creep_speed_mps, walk])
	check_eq(String(d.unlocks_skill_on_first_defeat), "sauce_flick", "the flick")
	check_eq(d.sets_flag_on_death, FLAG, "the flag")
	check(d.first_defeat_toast.contains("{sauce_attack}"), "a toast naming the button")
	check(d.intro_cutscene is CutsceneDefScript, "a cutscene hook")
	check_eq(d.intro_cutscene.duration_s, 7.0, "7 s")
	check(d.intro_cutscene.id != "", "with an id")


func test_the_noodle_row_makes_attacks_fail_and_water_swell_it() -> void:
	var table: ReactionTableScript = load(TABLE_PATH) as ReactionTableScript
	for attack: String in ["landing", "stomp"]:
		check_eq(table.lookup(attack, "noodle")["reaction"], "hurt_player", attack)
	for attack: String in ["roll", "slam", "sauce"]:
		check_eq(table.lookup(attack, "noodle")["reaction"], "absorb", attack)
	check_eq(table.lookup("water", "noodle")["reaction"], "swell", "water")
	check_eq(table.lookup("heavy_object", "noodle")["reaction"], "pin", "heavy object: as it was")


func test_attacks_soak_in_and_hurt_nothing() -> void:
	var ramen: RamenScript = _ramen(_state())
	for attack: String in ["roll", "slam", "sauce"]:
		ramen.receive_attack(attack)
	check_eq(ramen.absorb_count, 3, "each one is seen to be soaked up")
	for attack: String in ["landing", "stomp"]:
		ramen.receive_attack(attack)
	check(ramen.alive and ramen.hp == ramen.def.max_hp, "unhurt")


# --- Swell ------------------------------------------------------------------------------------------

func test_each_pour_is_a_stage_bigger_and_slower_and_the_third_kills() -> void:
	var gs: GameStateScript = _state()
	var ramen: RamenScript = _ramen(gs)
	var d: RamenDefScript = _def()
	check_eq(d.swell_stages, 3, "three stages")
	var height: float = ramen.body_height
	var speed: float = ramen.speed_factor()
	for stage: int in [1, 2]:
		ramen.receive_attack("water")
		check_eq(ramen.swell_stage, stage, "stage %d" % stage)
		check(ramen.body_height > height, "stage %d: bigger" % stage)
		check(ramen.speed_factor() < speed, "stage %d: slower" % stage)
		check_eq(ramen.speed_factor(), d.speed_at(stage), "by the data")
		height = ramen.body_height
		speed = ramen.speed_factor()
	check(ramen.alive and not gs.has_flag(FLAG), "still alive")
	ramen.receive_attack("water")
	check(not ramen.alive, "the third pour: it collapses")
	check(gs.has_flag(FLAG), "the flag")
	check(gs.has_skill("sauce_flick"), "the flick")
	check(ramen.first_defeat, "the first defeat")


func test_a_stage_wears_off_after_the_data_time_without_a_new_pour() -> void:
	var ramen: RamenScript = _ramen(_state())
	var wear: float = _def().swell_wear_off_s
	check_eq(wear, 8.0, "about 8 s")
	ramen.receive_attack("water")
	ramen.receive_attack("water")
	ramen.tick_status(wear - 0.1)
	check_eq(ramen.swell_stage, 2, "not yet")
	ramen.receive_attack("water")
	check(not ramen.alive, "a third within the time kills")
	ramen.reset()
	check_eq(ramen.swell_stage, 0, "reset: no swell")
	ramen.receive_attack("water")
	ramen.receive_attack("water")
	ramen.tick_status(wear + 0.01)
	check_eq(ramen.swell_stage, 1, "one stage wears off")
	ramen.tick_status(wear + 0.01)
	check_eq(ramen.swell_stage, 0, "then the other")
	check_eq(ramen.speed_factor(), 1.0, "full speed")


# --- Drop, unlock, flag, save ------------------------------------------------------------------------

func test_it_always_drops_a_larger_amount_of_natrium() -> void:
	var d: RamenDefScript = _def()
	var dummy: Resource = load("res://data/enemies/noodle_dummy.tres")
	check_eq(d.drops.size(), 1, "one entry")
	check_eq(d.drops[0].kind, "natrium", "나트륨")
	check_eq(d.drops[0].chance, 1.0, "always")
	check(d.drops[0].amount > dummy.get("drops")[0].amount, "more than a small noodle (%d)" % d.drops[0].amount)
	var gs: GameStateScript = _state()
	var ramen: RamenScript = _ramen(gs)
	ramen.debug_defeat()
	check_eq(ramen.last_drops.size(), 1, "dropped")
	check_eq(ramen.last_drops[0]["amount"], d.drops[0].amount, "that amount")


func test_the_flick_is_locked_until_the_first_defeat_and_a_second_one_is_not_first() -> void:
	var gs: GameStateScript = _state()
	gs.from_dict({"skills": ["roll", "slam"]}) # a save from before this fight
	check(not gs.has_skill("sauce_flick"), "not before")
	var ramen: RamenScript = _ramen(gs)
	ramen.debug_defeat()
	check(gs.has_skill("sauce_flick") and ramen.first_defeat, "unlocked")
	ramen.reset()
	ramen.debug_defeat()
	check(not ramen.first_defeat, "not a first defeat again")


func test_the_flag_and_the_seen_cutscene_are_saved_as_additive_keys() -> void:
	var s: SaveSystemScript = SaveSystemScript.new()
	_nodes.append(s)
	s.save_path = TEMP_DIR + "/slot.json"
	var a: GameStateScript = _state()
	a.set_flag(FLAG)
	a.seen_cutscenes.append(_def().intro_cutscene.id)
	check(s.save_game(a), "saved: " + s.last_error)
	check_eq(SaveSystemScript.SAVE_VERSION, 1, "save_version stays 1")
	var b: GameStateScript = _state()
	check(s.load_game(b), "loaded: " + s.last_error)
	check(b.has_flag(FLAG), "the flag")
	check_eq(b.seen_cutscenes, a.seen_cutscenes, "the seen cutscene")
	b.from_dict({})
	check(b.seen_cutscenes.is_empty() and not b.has_flag(FLAG), "an older save: neither")
	b.from_dict({"seen_cutscenes": "nonsense"})
	check(b.seen_cutscenes.is_empty(), "bad values are dropped")
	a.reset()
	check(a.seen_cutscenes.is_empty(), "a new game has seen nothing")
	DirAccess.remove_absolute(s.save_path)
	DirAccess.remove_absolute(TEMP_DIR)


# --- Layout data --------------------------------------------------------------------------------------

func test_it_stands_in_the_middle_of_the_kitchen_door_until_it_is_beaten() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var entry: SpawnEntryScript = _entry()
	check(entry != null, "a spawn")
	check_eq(entry.skip_if_flag, FLAG, "gone once beaten")
	var door_x: float = LayoutGeometryScript.item_x(placed, layout.find_fixture("kitchen_door"), layout)
	var marker: Resource = layout.section("kitchen_front").markers[0]
	check_eq(marker.id, "ramen_start_1", "the marker")
	check(absf(LayoutGeometryScript.item_x(placed, marker, layout) - door_x) < 0.01, "marker in the door's middle")
	check(absf(LayoutGeometryScript.spawn_position(placed, entry, layout).x - door_x) < 0.01, "and so is the spawn")
	for beaten: bool in [false, true]:
		await tree.process_frame
		var gs: GameStateScript = _state()
		gs.set_flag(FLAG, beaten)
		var builder: SectionBuilderScript = SectionBuilderScript.new()
		builder.game_state = gs
		tree.root.add_child(builder)
		_nodes.append(builder)
		builder.build(layout, placed, _data().m_per_cm(), _lane_depth())
		var found: int = 0
		for node: Node3D in builder.spawn_section("kitchen_front"):
			if node is CharacterBody3D and node.get("def") is RamenDefScript:
				found += 1
		check_eq(found, 0 if beaten else 1, "beaten %s" % beaten)
		builder.free()


func test_the_dispenser_never_runs_out_and_its_numbers_are_data() -> void:
	var fixture: Resource = _layout().find_fixture("water_dispenser_1")
	check(fixture.get("required_for_progress"), "required_for_progress")
	var params: Dictionary = fixture.get("params")
	check_eq(params.get("pour_zone_width_m"), 2.0, "zone")
	check_eq(params.get("sodium_cost"), 1, "cost")
	check_eq(params.get("use_range_m"), 3.0, "range")
	check_eq(params.get("pour_s"), 2.0, "pour time")


func test_the_door_switches_and_the_checkpoint_gate_are_read_from_data() -> void:
	var layout: MapLayoutScript = _layout()
	check(layout.ramen_follows_through_door, "follows")
	check_eq(layout.ramen_follow_range_m, 12.0, "12 m")
	check_eq(layout.ramen_follow_delay_s, 1.5, "1.5 s")
	check(not layout.door_lock_enforced, "the lock is not enforced for now")
	check_eq(layout.find_fixture("kitchen_door").get("locked_until_flag"), FLAG, "but the lock is still in the data")
	check_eq(layout.find_checkpoint("kitchen_start").get("requires_flag"), FLAG, "kitchen_start waits for the 라면")
	check_eq(layout.find_checkpoint("kitchen_front_start").get("requires_flag"), "", "the one before does not")


func test_the_progress_graph_and_lane_rules_pass_and_catch_a_fight_that_cannot_be_won() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var problems: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(problems.is_empty(), "progress graph: " + str(problems))
	await tree.process_frame
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, placed, _data().m_per_cm(), _lane_depth())
	builder.spawn_section("kitchen_front")
	var lane: Array[String] = LaneRulesScript.offenders(builder, _lane_depth())
	check(lane.is_empty(), "lane rules: " + str(lane))
	check(ProgressGraphScript.ramen_problems(layout, GameStateScript.FLAGS_SET_BY_GAME).is_empty(), "beatable")
	var unset: Array[String] = ProgressGraphScript.ramen_problems(layout, [] as Array[String])
	check(unset.size() == 2, "a flag nothing sets is reported for the death and the checkpoint: " + str(unset))
	var fixture: Resource = layout.find_fixture("water_dispenser_1")
	fixture.set("required_for_progress", false)
	check(not ProgressGraphScript.ramen_problems(layout, GameStateScript.FLAGS_SET_BY_GAME).is_empty(), "no lasting 정수기: reported")
	fixture.set("required_for_progress", true)


func test_a_start_past_its_section_counts_it_as_beaten_and_one_before_does_not() -> void:
	for id: String in ["kitchen_front_start", "kitchen_start"]:
		var flow: MapFlowScript = MapFlowScript.new()
		_nodes.append(flow)
		flow.layout = _layout()
		flow.reach = _reach()
		flow.index_layout(_anchor())
		var gs: GameStateScript = _state()
		DebugStartScript.apply(gs, flow, id)
		var past: bool = id == "kitchen_start"
		check_eq(gs.has_flag(FLAG), past, id + ": the flag")
		check_eq(gs.has_skill("sauce_flick"), past, id + ": the flick")
