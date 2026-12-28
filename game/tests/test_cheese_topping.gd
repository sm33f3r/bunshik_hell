extends "res://tests/base_test.gd"
## Task 3d-4b (the cheese), fast checks on fresh instances (no autoload state): the bag drops shredded mozzarella, several hundred thin slightly curled strips (real 3 to 5 cm long, 0.3 cm wide 🔍) of varied length
## and angle in one MultiMesh (no capsule, no thick rounded piece), pale ivory-yellow; they fall in turn and land on the mass and stay shreds; ONE melt value from 0 to 1 (BossStandIn.set_cheese_melt, which other
## code may set) softens, widens and flattens them and sinks them into one smooth glossy uneven skin with drips, thin stretchy strings and a few browned spots, all clear of the mouth and the eyes; it runs on its own
## over the data's melt_s (about 12 s) in physics ticks and holds when the piece is switched off; 12 or fewer teeth shows it all melted; the regrown teeth are held by thin strings (no lumps). The real-input
## versions: physics/test_cheese_melt_run.gd and physics/test_cheese_order_run.gd.

const ToppingScript := preload("res://hazards/cheese_topping.gd")
const OrderDefScript := preload("res://hazards/cheese_order_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const KitchenArenaScript := preload("res://hazards/kitchen_arena.gd")
const GameStateScript := preload("res://systems/game_state.gd")

const ORDER_PATH := "res://data/arena/cheese_order.tres"
const M: float = 0.1745

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()


func _order() -> OrderDefScript:
	return load(ORDER_PATH) as OrderDefScript


func _surfaces() -> Array[Dictionary]:
	return [{"c": Vector3(1.0, 0.0, 0.0), "r": Vector3(8.0, 9.0, 3.5)}, {"c": Vector3.ZERO, "r": Vector3(11.0, 5.0, 3.5)}]


## The mouth and the two eyes, as rectangles in the body frame (what the topping keeps clear of).
func _blockers() -> Array[Dictionary]:
	return [{"rect": Rect2(-3.5, -3.0, 7.0, 2.2), "z": 3.3}, {"rect": Rect2(-2.2, 1.0, 1.6, 1.2), "z": 2.7}, {"rect": Rect2(0.6, 1.0, 1.6, 1.2), "z": 2.7}]


func _topping() -> ToppingScript:
	var topping: ToppingScript = ToppingScript.new()
	_nodes.append(topping)
	tree.root.add_child(topping)
	var order: OrderDefScript = _order()
	topping.build(order, _surfaces(), _blockers(), M, order.shred_fall_s / order.shake_s)
	return topping


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	for child: Node in root.get_children():
		out.append_array(_all_nodes(child))
	return out


# --- The data --------------------------------------------------------------------------------------------------

func test_the_sizes_and_the_melt_time_are_in_data() -> void:
	var order: OrderDefScript = _order()
	check(order.shred_count >= 300 and order.shred_count <= 1500, "several hundred strips (%d)" % order.shred_count)
	check(order.shred_length_cm_min >= 3.0 and order.shred_length_cm_max <= 5.0 and order.shred_length_cm_max > order.shred_length_cm_min, "3 to 5 cm long")
	check_eq(order.shred_width_cm, 0.3, "0.3 cm wide")
	check(order.melt_s >= 11.0 and order.melt_s <= 13.0, "melts over about 12 s (%.1f)" % order.melt_s)
	check_eq(order.head_scale, 3.0, "the head is 3 times its size")
	check_eq(order.head_height_cm, 24.0, "from a real 24 cm head")
	check(order.string_width_cm <= 0.3 and order.tooth_string_width_cm <= 0.3, "strings are thin: %.2f and %.2f cm" % [order.string_width_cm, order.tooth_string_width_cm])
	var text: String = FileAccess.get_file_as_string(ORDER_PATH)
	for field: String in ["shred_count", "shred_length_cm_min", "shred_length_cm_max", "shred_width_cm", "shred_curl_cm", "melt_s", "head_scale", "skin_thickness_cm", "drip_count", "string_count", "brown_spots", "tooth_strings"]:
		check(text.contains("\n%s = " % field), "%s is set in the .tres" % field)
	var source: String = FileAccess.get_file_as_string("res://hazards/cheese_topping.gd") + FileAccess.get_file_as_string("res://hazards/boss_stand_in.gd")
	check(not source.contains("12.0") and not source.contains("600"), "the code holds neither the melt time nor the strip count")


# --- The shreds --------------------------------------------------------------------------------------------------

func test_the_shreds_are_one_multimesh_of_thin_strips_of_varied_length_and_angle_and_no_capsules() -> void:
	var topping: ToppingScript = _topping()
	var order: OrderDefScript = _order()
	check(topping.shreds() is MultiMeshInstance3D, "a MultiMeshInstance3D")
	var multi: MultiMesh = topping.multimesh()
	check_eq(multi.instance_count, order.shred_count, "one instance per strip")
	check(multi.instance_count >= 300, "several hundred (%d)" % multi.instance_count)
	check(multi.mesh is ArrayMesh, "a ribbon mesh")
	for node: Node in _all_nodes(topping):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh != null:
			check(not (mesh.mesh is CapsuleMesh), "'%s' is no capsule" % node.name)
			check(not (mesh.has_meta("kind") and String(mesh.get_meta("kind")) == "shred"), "'%s' is no loose strip node" % node.name)
	var shortest: float = INF
	var longest: float = 0.0
	var thick: int = 0
	var first_axis: Vector3 = Vector3.ZERO
	var most_apart: float = 1.0
	for i: int in topping.shred_count():
		var real: Vector2 = topping.shred_real_cm(i)
		shortest = minf(shortest, real.x)
		longest = maxf(longest, real.x)
		if real.x < order.shred_length_cm_min - 0.001 or real.x > order.shred_length_cm_max + 0.001:
			thick += 1000
		if absf(real.y - 0.3) > 0.0001:
			thick += 1
	check_eq(thick, 0, "every strip is 3 to 5 cm long and 0.3 cm wide")
	check(shortest < 3.3 and longest > 4.7, "the lengths vary from %.2f to %.2f cm" % [shortest, longest])
	topping.set_cover(1.0)
	for i: int in topping.shred_count():
		var axis: Vector3 = topping.shred_transform(i).basis.y.normalized()
		if first_axis == Vector3.ZERO:
			first_axis = axis
		most_apart = minf(most_apart, axis.dot(first_axis))
		if i < 3:
			var size: Vector3 = Vector3(topping.shred_transform(i).basis.x.length(), topping.shred_transform(i).basis.y.length(), topping.shred_transform(i).basis.z.length())
			check(absf(size.x - 0.3 * M) < 0.001 and size.y > 2.9 * M and size.y < 5.1 * M and size.z < 0.5 * M, "strip %d on the mass is %.3f x %.3f x %.3f m: thin" % [i, size.x, size.y, size.z])
	check(most_apart < 0.5, "the angles vary (the most different axis: %.2f)" % most_apart)
	var colour: Color = topping.shred_color_of(0)
	check(colour.r > 0.8 and colour.g > 0.75 and colour.b > 0.4 and colour.b < colour.r - 0.1 and colour.s < 0.5, "pale ivory-yellow: %s" % colour)
	var aabb: AABB = (multi.mesh as ArrayMesh).get_aabb()
	check(aabb.size.x <= 1.01 and absf(aabb.size.y - 1.0) < 0.01 and aabb.size.z <= 1.3, "the ribbon is one unit long, at most one wide, and curls a little (%s)" % aabb.size)


func test_the_shreds_fall_in_turn_land_on_the_mass_and_stay_shreds() -> void:
	var topping: ToppingScript = _topping()
	check(not topping.shreds().visible, "nothing is poured yet: no strip shows")
	check_eq(topping.falling_count(), 0, "none in the air")
	topping.set_cover(0.5)
	check(topping.shreds().visible, "from the first strip they show")
	check(topping.falling_count() > 0, "some are in the air (%d)" % topping.falling_count())
	var landed: int = 0
	for i: int in topping.shred_count():
		if topping.shred_transform(i).basis.y.length() > 0.01:
			landed += 1
	check(landed > topping.falling_count(), "and more than that have landed or are falling (%d)" % landed)
	topping.set_cover(1.0)
	check_eq(topping.falling_count(), 0, "when the bag is empty none is in the air")
	var visible_all: int = 0
	for i: int in topping.shred_count():
		if topping.shred_transform(i).basis.y.length() > 0.5:
			visible_all += 1
	check_eq(visible_all, topping.shred_count(), "every strip lies on the mass, still a strip")
	check_eq(topping.melt(), 0.0, "and none has melted")


# --- The melt ----------------------------------------------------------------------------------------------------

func test_the_melt_turns_the_strips_into_one_glossy_skin_with_drips_strings_and_spots() -> void:
	var topping: ToppingScript = _topping()
	var order: OrderDefScript = _order()
	topping.set_cover(1.0)
	var before: Transform3D = topping.shred_transform(7)
	check_eq(topping.skins().size(), 2, "one skin on each lump of the mass")
	for skin: Dictionary in topping.skins():
		check(not (skin["node"] as MeshInstance3D).visible, "no skin at melt 0")
	for drip: Dictionary in topping.drips():
		check(not (drip["pivot"] as Node3D).visible, "no drip at melt 0")
	topping.set_melt(0.5)
	var half: Transform3D = topping.shred_transform(7)
	check(half.basis.x.length() > before.basis.x.length() * 1.2, "at half melt a strip is wider (%.3f -> %.3f)" % [before.basis.x.length(), half.basis.x.length()])
	check(half.basis.z.length() < before.basis.z.length() * 0.7, "flatter (%.3f -> %.3f)" % [before.basis.z.length(), half.basis.z.length()])
	check(half.origin.distance_to(before.origin) > 0.1, "and has slid (%.2f m)" % half.origin.distance_to(before.origin))
	var scale_last: float = 0.0
	for step: int in 11:
		topping.set_melt(float(step) / 10.0)
		var skin: MeshInstance3D = topping.skins()[0]["node"]
		check(skin.scale.x >= scale_last - 0.00001, "the skin only grows as it melts (%.3f)" % skin.scale.x)
		scale_last = skin.scale.x
	check_eq(topping.melt(), 1.0, "melt 1")
	for i: int in 3:
		check(topping.shred_transform(i).basis.y.length() < 0.05, "at 1 strip %d has sunk into the skin" % i)
	var drips_seen: int = 0
	var strings_seen: int = 0
	var spots_seen: int = 0
	for skin: Dictionary in topping.skins():
		var node: MeshInstance3D = skin["node"]
		check(node.visible and node.mesh is ArrayMesh, "the skin shows at 1, one smooth mesh")
		var r: Vector3 = skin["r"]
		check(node.scale.x > r.x and node.scale.y > r.y, "outside the mass: %.3f > %.3f" % [node.scale.x, r.x])
	for drip: Dictionary in topping.drips():
		if (drip["pivot"] as Node3D).visible:
			drips_seen += 1
			var real: Vector2 = (drip["mesh"] as MeshInstance3D).get_meta("real_cm")
			check(real.x <= order.drip_width_cm + 0.001, "a drip is %.1f cm wide" % real.x)
	for strand: Dictionary in topping.strings():
		if (strand["pivot"] as Node3D).visible:
			strings_seen += 1
			var real: Vector2 = (strand["mesh"] as MeshInstance3D).get_meta("real_cm")
			check(real.x <= 0.3 and real.y >= 1.0, "a string is thin (%.2f cm) and stretched (%.1f cm)" % [real.x, real.y])
	for spot: Dictionary in topping.spots():
		if (spot["node"] as MeshInstance3D).visible:
			spots_seen += 1
	check(drips_seen >= 6, "drips hang from the skin (%d)" % drips_seen)
	check(strings_seen >= 3, "with thin stretchy strings (%d)" % strings_seen)
	check(spots_seen >= 3 and spots_seen <= 12, "and a few browned spots (%d)" % spots_seen)
	var gloss: StandardMaterial3D = topping.glossy_material()
	check(gloss.roughness <= 0.25 and gloss.clearcoat_enabled, "the skin is glossy (roughness %.2f)" % gloss.roughness)


func test_drips_and_strings_stop_short_of_the_mouth_and_the_eyes() -> void:
	var topping: ToppingScript = _topping()
	topping.set_melt(1.0)
	var blockers: Array[Dictionary] = _blockers()
	var checked: int = 0
	var inside: int = 0
	for group: Array[Dictionary] in [topping.drips(), topping.strings()]:
		for entry: Dictionary in group:
			var pivot: Node3D = entry["pivot"]
			if not pivot.visible:
				continue
			var xf: Transform3D = pivot.transform
			var up: Node3D = pivot.get_parent() as Node3D
			while up != null and up != topping:
				xf = up.transform * xf
				up = up.get_parent() as Node3D
			var from: Vector3 = xf.origin
			var down: Vector3 = xf.basis.y.normalized()
			var length: float = float(entry["length"])
			for k: int in 6:
				var p: Vector3 = from + down * length * float(k) / 5.0
				checked += 1
				for blocker: Dictionary in blockers:
					if (blocker["rect"] as Rect2).has_point(Vector2(p.x, p.y)) and p.z > float(blocker["z"]) - 1.0:
						inside += 1
	check(checked > 20, "%d points along drips and strings checked" % checked)
	check_eq(inside, 0, "none lies over the mouth or an eye")


# --- Through the stand-in ----------------------------------------------------------------------------------------

func _built_boss() -> BossScript:
	await tree.process_frame
	var data: PrologueDataScript = load("res://data/prologue/prologue.tres") as PrologueDataScript
	var layout: MapLayoutScript = load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript
	var reach: JumpReachScript = JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), data.m_per_cm())
	var anchor: Dictionary = {"left": data.next_table_min_x, "right": data.next_table_max_x, "top": data.next_table_top_y, "thickness": data.dims().next_table_thickness_cm * data.m_per_cm()}
	var builder: SectionBuilderScript = SectionBuilderScript.new()
	tree.root.add_child(builder)
	_nodes.append(builder)
	builder.build(layout, LayoutGeometryScript.resolve(layout, reach, anchor), data.m_per_cm(), data.dims().counter_depth_cm * data.m_per_cm())
	builder.spawn_section("kitchen_boss_arena")
	var state: GameStateScript = GameStateScript.new()
	_nodes.append(state)
	state.boss_emerge_played = true
	builder.game_state = state
	var piece: KitchenArenaScript = builder.enemies_of("kitchen_boss_arena")[0] as KitchenArenaScript
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	return piece.boss()


func test_the_melt_value_is_the_stand_ins_to_set_and_it_runs_in_about_12_s_and_holds_when_off() -> void:
	var boss: BossScript = await _built_boss()
	check(boss != null, "the stand-in stands")
	if boss == null:
		return
	var order: OrderDefScript = _order()
	check_eq(boss.cheese_melt(), 0.0, "no melt before the cheese")
	check(boss.cheese_topping() == null, "and no cheese")
	boss.set_cheese_cover(order, 1.0)
	check(boss.cheese_topping() != null, "the pour makes it")
	check_eq(boss.cheese_melt(), 0.0, "still shreds")
	boss.set_cheese_melt(0.4)
	check_eq(boss.cheese_melt(), 0.4, "other code can set the melt value")
	check_eq(boss.cheese_topping().melt(), 0.4, "and the cheese follows it")
	boss.set_cheese_melt(0.0)
	boss.start_cheese_melt()
	check(boss.is_cheese_melting(), "it runs by itself")
	var frames: int = 0
	var half_at: int = -1
	while boss.cheese_melt() < 1.0 and frames < 2000:
		boss._physics_process(1.0 / 60.0)
		frames += 1
		if half_at < 0 and boss.cheese_melt() >= 0.5:
			half_at = frames
	var seconds: float = float(frames) / 60.0
	check(absf(seconds - order.melt_s) <= 0.1, "it goes from 0 to 1 in %.2f s (the data's %.1f s)" % [seconds, order.melt_s])
	check(absf(float(half_at) / 60.0 - order.melt_s * 0.5) <= 0.1, "half way at half the time (%.2f s)" % [float(half_at) / 60.0])
	check(not boss.is_cheese_melting(), "and stops at 1")
	# It holds when the piece is switched off, and goes on from where it was.
	boss.set_cheese_melt(0.3)
	boss.start_cheese_melt()
	for i: int in 60:
		boss._physics_process(1.0 / 60.0)
	var held: float = boss.cheese_melt()
	check(held > 0.3, "it runs (%.3f)" % held)
	boss.set_enabled(false)
	for i: int in 120:
		boss._physics_process(1.0 / 60.0)
	check_eq(boss.cheese_melt(), held, "switched off, it holds")
	boss.set_enabled(true)
	boss._physics_process(1.0 / 60.0)
	check(boss.cheese_melt() > held, "and goes on")
	# Setting it stops the run (it is the caller's now).
	boss.set_cheese_melt(0.9)
	boss._physics_process(1.0 / 60.0)
	check_eq(boss.cheese_melt(), 0.9, "a value set by other code is not run over")


func test_a_start_in_phase_2_is_all_poured_and_fully_melted_and_the_stand_in_is_clean_otherwise() -> void:
	var boss: BossScript = await _built_boss()
	if boss == null:
		check(false, "the stand-in stands")
		return
	var order: OrderDefScript = _order()
	boss.set_cheese_done(order)
	check_eq(boss.cheese_cover(), 1.0, "all poured")
	check_eq(boss.cheese_melt(), 1.0, "fully melted")
	for skin: Dictionary in boss.cheese_topping().skins():
		check((skin["node"] as MeshInstance3D).visible, "the skin shows")
	check(boss.cheese_topping().shred_transform(0).basis.y.length() < 0.05, "and the strips have sunk into it")
	check(not boss.drips().is_empty(), "with its drips")


func test_the_regrown_teeth_are_held_by_thin_strings_not_lumps() -> void:
	var boss: BossScript = await _built_boss()
	if boss == null:
		check(false, "the stand-in stands")
		return
	var order: OrderDefScript = _order()
	boss.set_teeth_left(12)
	var grown: Array[int] = boss.begin_regrow(order.teeth_regrow, order)
	check_eq(grown.size(), order.teeth_regrow, "4 teeth grow back")
	boss.set_regrow(1.0)
	boss.finish_regrow()
	for index: int in grown:
		check(boss.is_held_in_cheese(index), "tooth %d is held in cheese" % index)
		var strings: int = 0
		var lumps: int = 0
		for child: Node in boss.teeth()[index].get_children():
			var kind: String = String(child.get_meta("kind", ""))
			if kind == "tooth_string":
				strings += 1
				var real: Vector2 = child.get_meta("real_cm")
				check(real.x <= 0.3, "a string is %.2f cm thick" % real.x)
				check(child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh, "a thin cylinder")
			if kind == "tooth_cheese" or child.name == "HeldInCheese" or ((child as MeshInstance3D) != null and (child as MeshInstance3D).mesh is SphereMesh):
				lumps += 1
		check_eq(strings, order.tooth_strings, "tooth %d has its %d strings" % [index, order.tooth_strings])
		check_eq(lumps, 0, "and no lump")
	check_eq(boss.held_teeth().size(), 4, "four held")
