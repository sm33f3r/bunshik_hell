extends "res://tests/base_test.gd"
## Task 3c-iii-a: every 찜기 is a solid, standable prop (the dining room's single bamboo tier and the pre-boss stacked
## commercial steamer). Fast checks on fresh instances (no autoload state): the sizes and every rise, the layout checks, the
## solid body and its colliders, the lane rules, the hop route, working it only by up on the lid, once per save, the respawn
## on the lid, the steam, debug_unlimited, a debug-only start, set_enabled.
## Real input / real physics: physics/test_jjigi_solid_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const DebugStartScript := preload("res://systems/debug_start.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const SteamerScript := preload("res://items/steamer.gd")
const JjigiDefScript := preload("res://items/jjigi_def.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const Layers := preload("res://systems/layers.gd")

const DINING_ID := "map01_dining_mid"
const PREBOSS_ID := "map01_kitchen_preboss"
const DINING_ROOM_M: float = 275.81
const TEMP_DIR := "user://test_jjigi_solid"

var _nodes: Array[Object] = []


## A stand-in for him: a body on the player layer with what the 찜기 reads.
class FakePlayer extends CharacterBody3D:
	var grounded: bool = true
	var body_half_height: float = 0.32


func after_each() -> void:
	Input.action_release("look_up")
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _lane_depth() -> float:
	return _data().dims().counter_depth_cm * _m()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), _anchor())


func _placement(id: String) -> Resource:
	return _layout().find_jjigi(id)


func _own(node: Object) -> Object:
	_nodes.append(node)
	return node


## The real map's builder (every platform and both 찜기 built).
func _builder() -> SectionBuilderScript:
	var builder: SectionBuilderScript = _own(SectionBuilderScript.new()) as SectionBuilderScript
	tree.root.add_child(builder)
	builder.build(_layout(), _placed(), _m(), _lane_depth())
	return builder


## A 찜기 of a def at x on a floor at y = 0, in the tree, with its own state and (optionally) a save in the temp folder.
func _steamer(id: String, def: JjigiDefScript, gs: GameStateScript, scale: float, saves: SaveSystemScript = null) -> SteamerScript:
	var steamer: SteamerScript = _own(SteamerScript.new()) as SteamerScript
	steamer.steamer_id = id
	steamer.def = def
	steamer.m_per_cm = scale
	steamer.lane_depth_m = 20.0
	steamer.game_state = gs
	steamer.save_system = saves
	steamer.position = Vector3(50.0, 0.0, 0.0)
	tree.root.add_child(steamer)
	return steamer


func _gs() -> GameStateScript:
	return _own(GameStateScript.new()) as GameStateScript


func _saves() -> SaveSystemScript:
	var saves: SaveSystemScript = _own(SaveSystemScript.new()) as SaveSystemScript
	saves.save_path = TEMP_DIR + "/slot.json"
	return saves


## He, standing with his feet at (x, feet_y), for the zone to see after a few physics frames.
func _player_at(x: float, feet_y: float, grounded: bool = true) -> FakePlayer:
	var body: FakePlayer = _own(FakePlayer.new()) as FakePlayer
	body.collision_layer = Layers.PLAYER
	body.collision_mask = 0
	body.add_to_group("player")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 0.96
	shape.shape = capsule
	shape.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	body.add_child(shape)
	body.grounded = grounded
	tree.root.add_child(body)
	body.global_position = Vector3(x, feet_y + 0.32, 0.0)
	return body


func _settle() -> void:
	for i: int in 4:
		await tree.physics_frame


## Presses up for two physics ticks (the 찜기 reads it in its own physics step, like any button).
func _press_up(_steamer: SteamerScript) -> void:
	Input.action_press("look_up")
	for i: int in 2:
		await tree.physics_frame
	Input.action_release("look_up")
	await tree.physics_frame


func _def(path: String) -> JjigiDefScript:
	return load(path) as JjigiDefScript


# --- The sizes and the climb ------------------------------------------------------------------------

func test_the_dining_steamer_is_a_single_bamboo_tier_25_by_8_cm_one_hop_from_the_table() -> void:
	var def: JjigiDefScript = _def("res://data/jjigi/jjigi_map.tres")
	check_eq(def.built_parts().size(), 2, "a tier and a lid")
	check(absf(def.widest_cm() - 25.0) < 0.001, "25 cm wide (🔍)")
	check(absf(def.lid_top_cm() - 8.0) < 0.001, "8 cm tall (🔍)")
	var rises: Array[float] = def.rises_cm()
	check_eq(rises.size(), 1, "one rise: onto the lid")
	var rise_m: float = rises[0] * _m()
	check(rise_m <= _reach().max_rise("jump"), "the rise %.2f m is within a safe jump (%.2f m)" % [rise_m, _reach().max_rise("jump")])
	print("      [찜기] dining: 25 cm wide, 8 cm tall (🔍) = %.2f m by %.2f m; one rise of %.2f m (safe jump %.2f m)" % [
		25.0 * _m(), 8.0 * _m(), rise_m, _reach().max_rise("jump")])


func test_the_pre_boss_steamer_is_45_by_40_cm_a_staircase_of_five_safe_rises() -> void:
	var def: JjigiDefScript = _def("res://data/jjigi/jjigi_preboss.tres")
	check_eq(def.built_parts().size(), 5, "burner base, three tiers and a lid")
	check(absf(def.widest_cm() - 45.0) < 0.001, "45 cm wide (🔍)")
	check(absf(def.lid_top_cm() - 40.0) < 0.001, "40 cm tall (🔍)")
	var rises: Array[float] = def.rises_cm()
	check_eq(rises.size(), 5, "five rises: floor to the burner base, then each tier, then the lid")
	var line: String = ""
	for cm: float in rises:
		var metres: float = cm * _m()
		line += " %.2f" % metres
		check(metres <= _reach().max_rise("jump"), "a rise of %.2f m is within a safe jump" % metres)
	var widths: Array[float] = []
	for part: Resource in def.built_parts():
		widths.append(part.width_cm)
	for i: int in widths.size() - 1:
		check(widths[i + 1] < widths[i], "part %d is narrower than the one under it (the tops form a staircase)" % (i + 1))
		check((widths[i] - widths[i + 1]) * 0.5 * _m() >= 0.6, "and each ledge is wide enough to stand on (%.2f m)" % ((widths[i] - widths[i + 1]) * 0.5 * _m()))
	print("      [찜기] pre-boss: 45 cm wide, 40 cm tall (🔍) = %.2f m by %.2f m; rises (m):%s; safe jump %.2f m" % [
		45.0 * _m(), 40.0 * _m(), line, _reach().max_rise("jump")])


func test_the_layout_places_both_on_their_platforms_and_the_checks_pass() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	check(_placement(DINING_ID) != null and _placement(PREBOSS_ID) != null, "both 찜기 are in the layout")
	check_eq(_placement(DINING_ID).platform_id, "r_t8", "the dining one keeps its table")
	check_eq(_placement(PREBOSS_ID).platform_id, "k4_floor", "the pre-boss one is on the K4 floor")
	check(ProgressGraphScript.jjigi_problems(layout, placed, _reach()).is_empty(), "the 찜기 checks: " + str(ProgressGraphScript.jjigi_problems(layout, placed, _reach())))
	var validate: Array[String] = LayoutGeometryScript.validate(placed, _reach(), layout)
	check(validate.is_empty(), "layout: " + str(validate))
	var graph: Array[String] = ProgressGraphScript.problems(layout, placed, _reach(), load(MapFlowScript.WHEEL_DEF_PATH))
	check(graph.is_empty(), "progress graph (the whole map, dining room and kitchen): " + str(graph))
	var dining: Resource = _placement(DINING_ID)
	var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "r_t8")
	var x: float = LayoutGeometryScript.x_on(table, dining.along_m)
	print("      [찜기] dining: id and table unchanged; along %.1f m (was 2.0: its left edge would hang %.2f m over the gap); body %.2f..%.2f m of the table's %.2f..%.2f m" % [
		dining.along_m, 2.0 - 25.0 * _m() * 0.5, x - 12.5 * _m(), x + 12.5 * _m(), table.left, table.right])


func test_the_checks_catch_a_steamer_that_is_too_tall_or_hangs_off_its_table() -> void:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var pre: Resource = layout.find_jjigi(PREBOSS_ID)
	# All parts as wide as the first: no ledges, so one rise of 40 cm.
	var flat: JjigiDefScript = (pre.def as JjigiDefScript).duplicate(true) as JjigiDefScript
	for part: Resource in flat.parts:
		part.width_cm = 45.0
	pre.def = flat
	check("over a safe jump" in " ".join(ProgressGraphScript.jjigi_problems(layout, placed, _reach())), "a stack with no ledges (one 6.98 m rise) is caught")
	var layout2: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	layout2.find_jjigi(DINING_ID).along_m = 2.0
	check("at an end" in " ".join(ProgressGraphScript.jjigi_problems(layout2, _placed(layout2), _reach())), "the old place (over the table's left end) is caught")
	var layout3: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	layout3.find_jjigi(PREBOSS_ID).platform_id = "nowhere"
	check("no platform" in " ".join(ProgressGraphScript.jjigi_problems(layout3, _placed(layout3), _reach())), "a missing platform is caught")


# --- Built: solid, standable ------------------------------------------------------------------------

func test_both_steamers_are_solid_world_bodies_the_size_of_their_data() -> void:
	await tree.process_frame
	var builder: SectionBuilderScript = _builder()
	for id: String in [DINING_ID, PREBOSS_ID]:
		var node: Node3D = builder.jjigi_nodes.get(id)
		check(node != null, "%s is built" % id)
		if node == null:
			continue
		var base: StaticBody3D = node.get_node_or_null("Base") as StaticBody3D
		check(base != null and base.collision_layer == Layers.WORLD, "%s: a solid body on the world layer" % id)
		var def: JjigiDefScript = _placement(id).def
		var bounds: AABB = LaneRulesScript.collision_bounds(base)
		check(absf(bounds.size.x - def.widest_cm() * _m()) < 0.01, "%s: as wide as its data (%.2f m)" % [id, bounds.size.x])
		check(absf(bounds.size.y - def.lid_top_cm() * _m()) < 0.01, "%s: as tall as its data (%.2f m)" % [id, bounds.size.y])
		check(absf(bounds.position.y - node.global_position.y) < 0.01, "%s: standing on its platform" % id)
		var shapes: int = 0
		for child: Node in base.get_children():
			if child is CollisionShape3D:
				shapes += 1
		check_eq(shapes, def.built_parts().size(), "%s: one box per part (every tier a step)" % id)
		check(is_instance_valid(node.get_node_or_null("Base/Lid")) and node.get_node("UseZone") is Area3D, "%s: a lid and a use zone" % id)
		check(absf(node.call("lid_top_y") - (node.global_position.y + def.lid_top_cm() * _m())) < 0.001, "%s: the lid top" % id)
		check(node.call("spawn_point").y > node.call("lid_top_y"), "%s: the respawn point is above its lid" % id)
		check(absf(node.call("spawn_point").x - node.global_position.x) < 0.001, "%s: ... in the middle of it" % id)


func test_the_lane_rules_pass_with_both_steamers_in_the_lane() -> void:
	await tree.process_frame
	var builder: SectionBuilderScript = _builder()
	builder.spawn_section("kitchen_k4")
	await tree.process_frame
	var offenders: Array[String] = LaneRulesScript.offenders(builder, _lane_depth())
	check(offenders.is_empty(), "lane rules:\n        " + "\n        ".join(offenders))
	var count: int = 0
	for node: Node in builder.get_children():
		if node.is_in_group("jjigi"):
			count += 1
	check_eq(count, 2, "and both are checked now (they are no longer exempt as props in the lane)")


func test_the_hop_graph_includes_every_steamer() -> void:
	await tree.process_frame
	var builder: SectionBuilderScript = _builder()
	var surfaces: Array = builder.route_surfaces()
	for id: String in [DINING_ID, PREBOSS_ID]:
		var node: Node3D = builder.jjigi_nodes[id]
		var def: JjigiDefScript = _placement(id).def
		var found_lid: bool = false
		var tops: int = 0
		for s: Variant in surfaces:
			if absf(s.top - node.call("lid_top_y")) < 0.001 and absf(s.left - node.call("lid_span").x) < 0.001:
				found_lid = true
			if s.left >= node.call("body_span").x - 0.001 and s.right <= node.call("body_span").y + 0.001 and s.top > node.global_position.y + 0.1 \
					and s.top <= node.call("lid_top_y") + 0.001:
				tops += 1
		check(found_lid, "%s: its lid is a surface for the 라면" % id)
		check_eq(tops, def.surfaces_cm().size(), "%s: every bare ledge and the lid are surfaces" % id)


# --- Working it: only by up, standing on the lid ------------------------------------------------------

func test_up_on_the_lid_uses_it_and_up_beside_it_or_below_it_does_nothing() -> void:
	await tree.process_frame
	var def: JjigiDefScript = _def("res://data/jjigi/jjigi_preboss.tres")
	var gs: GameStateScript = _gs()
	var steamer: SteamerScript = _steamer("jj_pre", def, gs, _m(), _saves())
	gs.take_damage(8)
	var lid: float = steamer.lid_top_y()
	var beside: FakePlayer = _player_at(50.0 + 22.5 * _m() + 2.0, 0.0) # on the floor next to it
	await _settle()
	check(not steamer.standing_on_lid(), "on the floor beside it: not on the lid")
	await _press_up(steamer)
	check_eq(gs.hearts, 6, "up beside it heals nothing")
	check(not gs.is_jjigi_used("jj_pre"), "... and uses nothing")
	beside.global_position = Vector3(50.0 - 18.0 * _m() * 0.5 - 0.4, 3.0 * 8.0 * _m() + 0.32, 0.0) # on the ledge of the third tier, next to the lid
	await _settle()
	check(not steamer.standing_on_lid(), "on a lower tier beside the lid: not on the lid")
	await _press_up(steamer)
	check(not gs.is_jjigi_used("jj_pre"), "up on a tier does nothing")
	beside.global_position = Vector3(50.0, lid + 0.32, 0.0)
	beside.grounded = false # at the lid's height, but in the air
	await _settle()
	check(not steamer.standing_on_lid(), "in the air over the lid: not standing")
	await _press_up(steamer)
	check(not gs.is_jjigi_used("jj_pre"), "up in the air does nothing")
	beside.grounded = true
	await _settle()
	check(steamer.standing_on_lid(), "standing on the lid")
	await _press_up(steamer)
	check(gs.is_jjigi_used("jj_pre"), "up on the lid uses it")
	check_eq(gs.hearts, 14, "a full heal")


func test_it_works_once_per_save_heals_saves_and_sets_the_respawn_on_the_lid() -> void:
	await tree.process_frame
	var gs: GameStateScript = _gs()
	var saves: SaveSystemScript = _saves()
	var steamer: SteamerScript = _steamer("jj_once", _def("res://data/jjigi/jjigi_map.tres"), gs, _m(), saves)
	var body: FakePlayer = _player_at(50.0, steamer.lid_top_y())
	await _settle()
	gs.take_damage(9)
	await _press_up(steamer)
	check_eq(gs.hearts, 14, "healed in full")
	check(FileAccess.file_exists(saves.save_path), "auto-saved")
	check_eq([gs.checkpoint_id, gs.respawn_type], ["jj_once", "jjigi"], "it is the respawn point")
	check_eq(gs.checkpoint_position, steamer.spawn_point(), "standing on its lid")
	gs.take_damage(14)
	check_eq(gs.respawn(), steamer.spawn_point(), "death puts him back on the lid")
	check(gs.respawn().y > steamer.lid_top_y() and gs.respawn().y < steamer.lid_top_y() + 1.0, "just over the lid (%.2f m)" % (gs.respawn().y - steamer.lid_top_y()))
	DirAccess.remove_absolute(saves.save_path)
	gs.take_damage(6)
	await tree.process_frame
	body.global_position = Vector3(50.0, steamer.lid_top_y() + 0.32, 0.0)
	await _settle()
	await _press_up(steamer)
	check_eq(gs.hearts, 8, "a second up on the lid heals nothing")
	check(not FileAccess.file_exists(saves.save_path), "and does not save again")
	check_eq(gs.used_jjigi, ["jj_once"] as Array[String], "used once")


func test_the_steam_rises_while_unused_billows_on_use_and_stays_off_for_good_also_after_a_load() -> void:
	await tree.process_frame
	var gs: GameStateScript = _gs()
	var def: JjigiDefScript = _def("res://data/jjigi/jjigi_map.tres")
	var steamer: SteamerScript = _steamer("jj_steam", def, gs, _m(), _saves())
	check(steamer.steam_on(), "steaming while unused")
	var steam: CPUParticles3D = steamer.get_node("Steam") as CPUParticles3D
	check(steam.position.y < steamer.lid_top_m() and steam.position.y > steamer.lid_top_m() - 8.0 * _m(), "it starts inside the lid and rises through it")
	var steam_node: Node = steam
	check(steam_node.get_children().is_empty() and not (steam_node is CollisionObject3D), "the steam is only a picture: nothing to hurt him")
	check(steamer.get_node("UseZone") is Area3D and (steamer.get_node("UseZone") as Area3D).collision_layer == 0, "and nothing of it is a hazard")
	var body: FakePlayer = _player_at(50.0, steamer.lid_top_y())
	await _settle()
	await _press_up(steamer)
	var puff: MeshInstance3D = steamer.get_node("Puff") as MeshInstance3D
	check(puff.visible, "it billows when used")
	check(not steamer.steam_on() and steamer.is_spent(), "then the steam is off")
	await tree.create_timer(def.feedback_time + 0.3).timeout
	check(not puff.visible and not steamer.steam_on(), "the billow ends and the steam stays off")
	# A load: the id is in the used list of a save.
	var loaded: GameStateScript = _gs()
	loaded.used_jjigi = ["jj_steam"]
	var again: SteamerScript = _steamer("jj_steam", def, loaded, _m())
	check(not again.steam_on() and again.is_spent(), "after a load its steam is off at once")
	body.global_position = Vector3(50.0, again.lid_top_y() + 0.32, 0.0)
	again.get_node("Steam").set("emitting", true)
	again._refresh_look()
	check(not again.steam_on(), "and a refresh keeps it off")


func test_debug_unlimited_still_works_from_the_lid_and_never_saves() -> void:
	await tree.process_frame
	var gs: GameStateScript = _gs()
	var saves: SaveSystemScript = _saves()
	var steamer: SteamerScript = _steamer("jj_room", _def("res://data/jjigi/jjigi_test_room.tres"), gs, 0.01, saves)
	_player_at(50.0, steamer.lid_top_y())
	await _settle()
	for round: int in 3:
		gs.take_damage(6)
		await _press_up(steamer)
		check_eq(gs.hearts, 14, "use %d from the lid heals" % (round + 1))
	check(not FileAccess.file_exists(saves.save_path), "the test room's does not touch the save")
	check(not steamer.is_spent() and steamer.steam_on(), "and never looks used")
	check(absf(steamer.lid_top_m() - 0.96) < 0.001, "the room's box is 0.96 m (1 m wide, 0.9 m and a 6 cm lid), solid")


func test_a_debug_only_start_still_moves_the_respawn_point_but_never_saves() -> void:
	await tree.process_frame
	var gs: GameStateScript = _gs()
	gs.debug_only_start = true
	var saves: SaveSystemScript = _saves()
	var steamer: SteamerScript = _steamer("jj_dbg", _def("res://data/jjigi/jjigi_preboss.tres"), gs, _m(), saves)
	gs.take_damage(8)
	check(steamer.activate(gs), "used")
	check_eq(gs.hearts, 14, "healed")
	check_eq([gs.checkpoint_id, gs.checkpoint_position], ["jj_dbg", steamer.spawn_point()], "the respawn point is the lid")
	check(not FileAccess.file_exists(saves.save_path), "nothing was written")


func test_set_enabled_off_stops_the_zone_the_steam_and_the_billow() -> void:
	await tree.process_frame
	var gs: GameStateScript = _gs()
	var steamer: SteamerScript = _steamer("jj_off", _def("res://data/jjigi/jjigi_map.tres"), gs, _m())
	_player_at(50.0, steamer.lid_top_y())
	await _settle()
	steamer.set_enabled(false)
	check(not steamer.is_enabled(), "off")
	await _press_up(steamer)
	check(not gs.is_jjigi_used("jj_off"), "up on the lid does nothing while it is off")
	check_eq((steamer.get_node("Steam") as CPUParticles3D).speed_scale, 0.0, "the steam stands still")
	steamer.set_enabled(true)
	check_eq((steamer.get_node("Steam") as CPUParticles3D).speed_scale, 1.0, "and runs again")
	await _press_up(steamer)
	check(gs.is_jjigi_used("jj_off"), "on: it works")


# --- The pre-boss stretch of the kitchen ------------------------------------------------------------

func test_the_pre_boss_steamer_is_past_both_landings_and_the_end_wall_is_15_m_beyond_it() -> void:
	await tree.process_frame
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var floor_k4: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_floor")
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_shelf")
	var rim3: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_rim_3")
	var rim1: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k4_rim_1")
	var def: JjigiDefScript = _placement(PREBOSS_ID).def
	var centre: float = LayoutGeometryScript.x_on(floor_k4, _placement(PREBOSS_ID).along_m)
	var left: float = centre - def.widest_cm() * _m() * 0.5
	var right: float = centre + def.widest_cm() * _m() * 0.5
	var fryer_def: Resource = load("res://data/fryer/fryer.tres")
	var landing_end: float = rim1.left
	for r: Vector2 in fryer_def.spawner.landing_ranges_cm:
		landing_end = maxf(landing_end, rim1.left + maxf(r.x, r.y) * _m())
	check(left > landing_end + 1.0, "right of the fryer's landings (%.1f m clear)" % (left - landing_end))
	check(left > shelf.right + 1.0, "right of the shelf's end, with room for the drop (%.1f m clear)" % (left - shelf.right))
	check(left > rim3.right + 1.0, "right of the basket route's last rim")
	var open: float = floor_k4.right - right
	check(open >= 14.5 and open <= 15.5, "about 15 m of open floor beyond it: %.2f m" % open)
	var builder: SectionBuilderScript = _builder()
	var wall: Node3D = builder.end_walls.get("kitchen_k4")
	check(wall != null and wall.global_position.x - SectionBuilderScript.WALL_THICKNESS_M * 0.5 > right + 14.0, "the end wall is past it")
	var start: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "kitchen_room_floor")
	var kitchen: float = floor_k4.right - start.left
	print("      [찜기] kitchen now %.1f m, %.0f%% of the dining room (%.2f m); pre-boss body %.1f..%.1f m, %.2f m of open floor beyond" % [
		kitchen, kitchen / DINING_ROOM_M * 100.0, DINING_ROOM_M, left, right, open])
	check(kitchen > DINING_ROOM_M, "the kitchen is longer than the dining room")


func test_kitchen_preboss_start_is_debug_only_a_few_metres_before_it() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	check(DebugStartScript.start_ids(layout).has("kitchen_preboss_start"), "--start-at accepts it")
	var cp: Resource = layout.find_checkpoint("kitchen_preboss_start")
	check(cp != null and cp.debug_only, "debug-only: never a respawn point, never saved")
	var at: Vector3 = LayoutGeometryScript.checkpoint_position(placed, cp)
	var def: JjigiDefScript = _placement(PREBOSS_ID).def
	var body_left: float = LayoutGeometryScript.x_on(LayoutGeometryScript.find(placed, "k4_floor"), _placement(PREBOSS_ID).along_m) - def.widest_cm() * _m() * 0.5
	check(body_left - at.x >= 3.0 and body_left - at.x <= 6.0, "a few metres before it (%.1f m)" % (body_left - at.x))
	var parse: Dictionary = DebugStartScript.parse(PackedStringArray(["--start-at=kitchen_preboss_start"]), layout, true)
	check_eq(parse["id"], "kitchen_preboss_start", "parsed")
