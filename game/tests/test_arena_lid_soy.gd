extends "res://tests/base_test.gd"
## Task 3d-3b, fast checks on fresh instances: the lid's steam stun (its numbers are data, double teeth never go below 0, the special costs 2 나트륨) and the hidden 간장 shelf (about 25 cm 🔍 over the spice
## shelf, the route up spice jars and boxes and the way back pass the progress graph, never under it, the way to the tin clear, room for the bottle, the bottle's own scene and data, out of the camera's view
## from the counter). The real-input versions: physics/test_arena_lid_stun_run.gd and physics/test_arena_soy_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const LidDefScript := preload("res://hazards/boss_lid_def.gd")
const DripDefScript := preload("res://hazards/soy_drip_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const EnvSpecialDefScript := preload("res://systems/env_special_def.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const KitchenArenaScript := preload("res://hazards/kitchen_arena.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const BottleDefScript := preload("res://items/bottle_def.gd")

const M_PER_CM: float = 0.1745
const LID_DEF_PATH := "res://data/arena/lid_stun.tres"
const DRIP_DEF_PATH := "res://data/arena/soy_drip.tres"
const ARENA_DEF_PATH := "res://data/arena/kitchen_arena.tres"
const LID_PATH := "res://data/env_specials/cast_iron_lid.tres"


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), M_PER_CM)


func _placed(layout: MapLayoutScript) -> Array[LayoutGeometryScript.Placed]:
	var d: PrologueDataScript = _data()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	return LayoutGeometryScript.resolve(layout, _reach(), anchor)


func _def() -> ArenaDefScript:
	return load(ARENA_DEF_PATH) as ArenaDefScript


func _problems(layout: MapLayoutScript) -> Array[String]:
	return ProgressGraphScript.arena_problems(layout, _placed(layout), _reach())


func _edited(id: String, edit: Callable) -> MapLayoutScript:
	var layout: MapLayoutScript = _layout().duplicate(true) as MapLayoutScript
	for p: Resource in layout.section("kitchen_boss_arena").platforms:
		if p.id == id:
			edit.call(p)
	return layout


func _plat(placed: Array[LayoutGeometryScript.Placed], id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, id)


# --- The lid's stun: values in data ---------------------------------------------------------------------------

func test_the_lid_stun_numbers_are_data_4_s_double_teeth_10_s_cooldown_08_s_shadow_and_1_s_before_the_next_attack() -> void:
	var def: LidDefScript = load(LID_DEF_PATH) as LidDefScript
	check(def != null, "data/arena/lid_stun.tres loads as a BossLidDef")
	check_eq(def.stun_s, 4.0, "4.0 s stun")
	check_eq(def.teeth_multiplier, 2, "double teeth")
	check_eq(def.cooldown_s, 10.0, "10 s before it can be used again")
	check_eq(def.shadow_s, 0.8, "the shadow shows 0.8 s")
	check_eq(def.throw_s, 0.8, "the throw back takes 0.8 s")
	check_eq(def.attack_after_land_s, 1.0, "the next attack starts 1.0 s after the lid lands")
	check(def.steam_puffs > 0 and def.rattle_hz > 0.0 and def.fly_s > 0.0, "it rattles, steams and flies")
	check(_def().lid_stun == def or _def().lid_stun.resource_path == LID_DEF_PATH, "the arena def holds it")


func test_the_special_beside_the_lid_costs_2_natrium() -> void:
	var special: EnvSpecialDefScript = load(LID_PATH) as EnvSpecialDefScript
	check_eq(special.natrium_cost, 2, "2 나트륨 (it was 0)")


func test_no_new_values_are_in_code_the_lid_and_the_drip_scripts_hold_no_stun_numbers() -> void:
	for path: String in ["res://hazards/boss_lid.gd", "res://hazards/soy_drip.gd"]:
		var text: String = FileAccess.get_file_as_string(path)
		check(text != "", path + " is readable")
		for bad: String in ["= 4.0", "= 10.0", "stun_s =", "cooldown_s ="]:
			check(not text.contains(bad), "%s has no number '%s' of its own" % [path, bad])


func test_the_drip_numbers_are_data_and_harmless() -> void:
	var def: DripDefScript = load(DRIP_DEF_PATH) as DripDefScript
	check(def != null, "data/arena/soy_drip.tres loads")
	check(def.period_s > 2.0, "a slow drip (%.1f s between drops)" % def.period_s)
	check(def.drop_cm < 2.0, "a small drop (🔍 %.1f cm)" % def.drop_cm)
	var text: String = FileAccess.get_file_as_string("res://hazards/soy_drip.gd")
	check(not text.contains("CollisionShape3D") and not text.contains("Area3D") and not text.contains("take_damage"), "a picture only: nothing collides or hurts")


# --- Double teeth never go below 0 ----------------------------------------------------------------------------

class StunStub extends RefCounted:
	var stunned: bool = true

	func is_stunned() -> bool:
		return stunned

	func teeth_multiplier() -> int:
		return 2


var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()


## A bound arena piece with the boss risen (its emerge has played) and its fight.
func _fight() -> FightScript:
	await tree.process_frame
	var d: PrologueDataScript = _data()
	var layout: MapLayoutScript = _layout()
	var anchor: Dictionary = {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, LayoutGeometryScript.resolve(layout, _reach(), anchor), d.m_per_cm(), d.dims().counter_depth_cm * d.m_per_cm())
	builder.spawn_section("kitchen_boss_arena")
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.boss_emerge_played = true
	builder.game_state = state
	var piece: KitchenArenaScript = builder.enemies_of("kitchen_boss_arena")[0] as KitchenArenaScript
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	return piece.fight() as FightScript


func test_double_teeth_never_take_more_than_are_left() -> void:
	var fight: FightScript = await _fight()
	fight.stun = StunStub.new()
	check(fight.is_stunned(), "stunned")
	var full: int = fight.teeth
	check(fight.hit("roll_in", 1.0), "a roll in lands")
	check_eq(fight.teeth, full - 2, "a roll in takes 2")
	fight.invulnerable_left = 0.0
	check(fight.hit("slam", 1.0), "a slam lands")
	check_eq(fight.teeth, full - 4, "a slam takes 2")
	fight.invulnerable_left = 0.0
	check(fight.hit("air_roll", 1.0), "a mid-air roll lands")
	check_eq(fight.teeth, full - 8, "the mid-air roll takes 4")
	fight.invulnerable_left = 0.0
	(fight.stun as StunStub).stunned = false
	check(not fight.is_stunned(), "not stunned")
	var before: int = fight.teeth
	check(fight.hit("roll_in", 1.0), "a roll in lands")
	check_eq(fight.teeth, before - 1, "not stunned: 1 as ever")
	(fight.stun as StunStub).stunned = true
	fight.invulnerable_left = 0.0
	fight.teeth = 3
	check(fight.hit("air_roll", 1.0), "3 left: the mid-air roll lands")
	check_eq(fight.teeth, 0, "3 left, the mid-air roll takes 4: 0, never below")


func test_one_tooth_left_a_double_hit_takes_only_that_one() -> void:
	var fight: FightScript = await _fight()
	fight.stun = StunStub.new()
	fight.teeth = 1
	check(fight.hit("roll_in", 1.0), "with 1 tooth left a hit still lands")
	check_eq(fight.teeth, 0, "1 left, a double hit takes 1: never below 0")


func test_a_stun_does_not_change_the_invulnerability() -> void:
	var fight: FightScript = await _fight()
	fight.stun = StunStub.new()
	fight.hit("slam", 1.0)
	check(fight.is_invulnerable(), "invulnerable after the hit")
	check(not fight.hit("slam", 1.0), "a second hit at once does nothing")
	fight._physics_process(0.61)
	check(not fight.is_invulnerable(), "0.6 s on: vulnerable again")


# --- The hidden shelf ---------------------------------------------------------------------------------------------

func test_the_hidden_shelf_is_25_cm_over_the_spice_shelf_over_it_and_its_route_and_way_back_pass_the_progress_graph() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "arena_shelf")
	var soy: LayoutGeometryScript.Placed = _plat(placed, "arena_soy_shelf")
	check(soy != null, "the hidden shelf is placed")
	if soy == null:
		return
	check_eq(_problems(layout), [] as Array[String], "the arena passes its checks, hidden shelf and route included")
	var cm: float = (soy.top - shelf.top) / M_PER_CM
	check(absf(cm - 25.0) < 0.1, "25 cm 🔍 over the spice shelf's top (%.2f)" % cm)
	check(soy.left >= shelf.left and soy.right <= shelf.right, "over the spice shelf")
	check_eq(_def().spice_route_ids, ["arena_spice_box", "arena_spice_jar"] as Array[String], "the route: a box, then a jar")
	for id: String in _def().spice_route_ids:
		var piece: LayoutGeometryScript.Placed = _plat(placed, id)
		check(piece.right <= soy.left or piece.left >= soy.right, "'%s' is not under the hidden shelf" % id)
		check(piece.top < soy.top, "'%s' is below it" % id)
	var reach: JumpReachScript = _reach()
	var counter: LayoutGeometryScript.Placed = _plat(placed, "arena_counter")
	var ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(counter, placed, reach):
		ids.append(p.def.id)
	check(ids.has("arena_soy_shelf"), "from the counter he can climb to it")
	var back: Array[String] = []
	for p: LayoutGeometryScript.Placed in ProgressGraphScript.hop_reach(soy, placed, reach):
		back.append(p.def.id)
	check(back.has("arena_counter"), "and from it the way leads back to the counter")


func test_the_progress_graph_fails_when_the_route_is_broken() -> void:
	var too_high: MapLayoutScript = _edited("arena_soy_shelf", func(p: Resource) -> void: p.rise_cm = 60.0)
	check(not _problems(too_high).is_empty(), "a shelf too high above the spice shelf is a problem")
	var under: MapLayoutScript = _edited("arena_spice_jar", func(p: Resource) -> void: p.host = "arena_shelf"; p.along_cm = 5.0; p.length_cm = 4.0)
	check(not _problems(under).is_empty(), "a jar standing under the hidden shelf is a problem")
	var in_the_way: MapLayoutScript = _edited("arena_spice_box", func(p: Resource) -> void: p.along_cm = 10.0; p.length_cm = 4.0)
	check(not _problems(in_the_way).is_empty(), "a box between the spice shelf's left end and the tin is a problem")
	var far: MapLayoutScript = _edited("arena_spice_jar", func(p: Resource) -> void: p.rise_cm = 40.0)
	check(not _problems(far).is_empty(), "a hop too high is a problem")


func test_the_way_to_the_tin_is_clear_and_the_hidden_shelf_has_room_for_the_fallen_bottle_and_him() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "arena_shelf")
	var soy: LayoutGeometryScript.Placed = _plat(placed, "arena_soy_shelf")
	var tin: Resource = layout.find_fixture(_def().tin_fixture_id)
	var tin_edge: float = LayoutGeometryScript.item_x(placed, tin, layout) + float(tin.width_cm) * M_PER_CM * 0.5
	for id: String in _def().spice_route_ids:
		check(_plat(placed, id).left > tin_edge, "'%s' stands right of the tin (%.2f > %.2f)" % [id, _plat(placed, id).left, tin_edge])
	var scene: PackedScene = _def().soy_bottle_scene
	check(scene != null and scene.resource_path == "res://items/ganjang_bottle.tscn", "the dining room's own scene")
	var bottle: Node = scene.instantiate()
	var bdef: BottleDefScript = bottle.get("def") as BottleDefScript
	bottle.free()
	check(bdef != null and bdef.resource_path == "res://data/props/ganjang_bottle.tres", "and its own data")
	check_eq(bdef.squirts_max, 5, "5 squirts")
	check_eq(bdef.sodium_per_squirt, 3, "+3 나트륨 each")
	var length: float = bdef.height_cm * M_PER_CM
	var at: float = soy.left + _def().soy_bottle_along_m
	check(at - length * 0.5 > soy.left and at + length * 0.5 < soy.right, "lying down it stays on the shelf (it cannot roll off)")
	check(soy.right - (at + length * 0.5) >= _def().soy_room_m, "room for him beside it (%.2f m)" % (soy.right - (at + length * 0.5)))
	check(soy.right <= shelf.right, "(on the spice shelf's width)")


func test_the_hidden_shelf_is_out_of_the_camera_view_from_the_counter_and_in_it_from_the_spice_shelf() -> void:
	# The side camera: offset (0, 2.5, 14), fov 50 (map01.tscn): the view reaches 14 * tan(25 deg) = 6.5 m above its centre line, which is 2.5 m over his feet (look_up pans it 2.5 m more).
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var counter: LayoutGeometryScript.Placed = _plat(placed, "arena_counter")
	var shelf: LayoutGeometryScript.Placed = _plat(placed, "arena_shelf")
	var soy: LayoutGeometryScript.Placed = _plat(placed, "arena_soy_shelf")
	var view_top: float = 2.5 + 14.0 * tan(deg_to_rad(25.0))
	var under: float = soy.top - soy.thickness
	check(under > counter.top + view_top, "its underside (%.2f m) is above the view from the counter (%.2f m)" % [under, counter.top + view_top])
	check(under < shelf.top + view_top, "from the spice shelf it is in view (%.2f m < %.2f m)" % [under, shelf.top + view_top])
