extends "res://tests/base_test.gd"
## Task 3d-4b (the kitchen behind the boss arena), fast checks on fresh instances (no autoload state): the background is a picture only (no collider of any kind, no text, no sign, label or logo), lies entirely
## behind the character lane (so it cannot cut into the manager's face or the camera), is darker and less saturated than the fight, has every piece the brief names (a tiled wall set well back, a steel extractor
## hood, a rail with hanging ladles and strainers, shelves with stacked steel bowls and pots, a gas pipe with a valve, a small steamed-up window that gives light), uses real sizes (🔍 real cm x 17.45),
## keeps every value in data and answers set_enabled; and it covers the whole view at every camera position in the arena (no ray of the picture's frustum ends in empty space), including the tilt up to the manager.
## The arena builds it with the fight (the real-input versions: physics/test_arena_run.gd and test_cheese_melt_run.gd read the same piece).

const BackdropScript := preload("res://hazards/kitchen_backdrop.gd")
const BackdropDefScript := preload("res://hazards/kitchen_backdrop_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const SectionBuilderScript := preload("res://maps/layout/section_builder.gd")
const KitchenArenaScript := preload("res://hazards/kitchen_arena.gd")
const GameStateScript := preload("res://systems/game_state.gd")

const BACKDROP_PATH := "res://data/arena/kitchen_backdrop.tres"
const ARENA_PATH := "res://data/arena/kitchen_arena.tres"
const M: float = 0.1745
## The widest picture the game could be shown in (21:9) and the camera's vertical field of view (the scene's: 50 degrees, height kept).
const ASPECT: float = 21.0 / 9.0
const FOV_DEG: float = 50.0

var _nodes: Array[Object] = []


class LaneStub extends RefCounted:
	var left: float = 100.0
	var right: float = 147.0
	var top: float = 0.0


class BuilderStub extends Node:
	var m_per_cm: float = 0.1745
	var depth_m: float = 6.98
	var lane: LaneStub = LaneStub.new()

	func platform(_id: String) -> Object:
		return lane


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()


func _def() -> BackdropDefScript:
	return load(BACKDROP_PATH) as BackdropDefScript


func _arena_def() -> ArenaDefScript:
	return load(ARENA_PATH) as ArenaDefScript


## The picture built on a stub floor (47 m long, like the arena's) with the data's values.
func _built() -> BackdropScript:
	var builder: BuilderStub = BuilderStub.new()
	_nodes.append(builder)
	var backdrop: BackdropScript = BackdropScript.new()
	_nodes.append(backdrop)
	tree.root.add_child(backdrop)
	check(backdrop.build(builder, _arena_def(), _def()), "the picture builds from the data")
	return backdrop


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	for child: Node in root.get_children():
		out.append_array(_all_nodes(child))
	return out


func _unset_fields(script_object: Object, path: String) -> Array[String]:
	var text: String = FileAccess.get_file_as_string(path)
	var out: Array[String] = []
	for prop: Dictionary in script_object.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (int(prop["usage"]) & PROPERTY_USAGE_EDITOR) == 0:
			continue
		if not text.contains("\n%s = " % String(prop["name"])):
			out.append(String(prop["name"]))
	return out


# --- Data ----------------------------------------------------------------------------------------------------

func test_every_value_is_in_data_and_the_arena_names_the_picture() -> void:
	var def: BackdropDefScript = _def()
	check(def != null, "the data loads")
	check_eq(_unset_fields(def, BACKDROP_PATH), [] as Array[String], "every field of the picture is set in kitchen_backdrop.tres")
	check(_arena_def().backdrop == def, "the arena's data names the picture")
	var source: String = FileAccess.get_file_as_string("res://hazards/kitchen_backdrop.gd")
	for needle: String in ["200.0", "270.0", "15.0", "100.0"]:
		check(not source.contains(" = " + needle), "the code does not hold the number %s (it is in data)" % needle)


func test_real_sizes_are_real_centimetres() -> void:
	var def: BackdropDefScript = _def()
	check_eq(def.ceiling_cm, 270.0, "a kitchen's 270 cm ceiling 🔍")
	check_eq(def.tile_cm, 15.0, "15 cm wall tiles 🔍")
	check_eq(def.hood_cm.x, 90.0, "a 90 cm extractor hood 🔍")
	check_eq(def.counter_cm.y, 90.0, "a 90 cm worktop 🔍")
	var backdrop: BackdropScript = _built()
	var room: Dictionary = backdrop.room()
	check(absf((float(room["ceiling_y"]) - float(room["floor_y"])) - 270.0 * M) < 0.01, "the room is 270 cm x 17.45 high (%.2f m)" % (float(room["ceiling_y"]) - float(room["floor_y"])))
	var hood: MeshInstance3D = backdrop.get_node("Hood") as MeshInstance3D
	check(hood != null and absf((hood.mesh as BoxMesh).size.x - 90.0 * M) < 0.01, "the hood is 90 cm wide")
	var wall_gap: float = -float(room["wall_z"]) - 6.98 * 0.5
	check(absf(wall_gap - def.wall_gap_cm * M) < 0.01, "the wall stands %.0f cm behind the lane (%.1f m): well back" % [def.wall_gap_cm, wall_gap])
	check(def.wall_gap_cm >= 100.0, "at least a metre back, so the picture has depth")


# --- A picture only: no collider, no text, nothing in front of the lane -----------------------------------------------

func test_it_has_no_collider_of_any_kind() -> void:
	var backdrop: BackdropScript = _built()
	var bodies: int = 0
	for node: Node in _all_nodes(backdrop):
		if node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D or node is Area3D:
			bodies += 1
	check_eq(bodies, 0, "no body, area or shape anywhere in it")
	check(backdrop.piece_count() >= 60, "it is built from many pieces (%d)" % backdrop.piece_count())
	var meshes: int = 0
	for node: Node in _all_nodes(backdrop):
		if node is MeshInstance3D:
			meshes += 1
	check_eq(meshes, backdrop.piece_count(), "and every piece is a plain mesh")


func test_it_has_no_text_no_sign_no_label_no_logo() -> void:
	var backdrop: BackdropScript = _built()
	for node: Node in _all_nodes(backdrop):
		check(not (node is Label3D or node is Sprite3D or node is AnimatedSprite3D or node is Decal or node is Label or node is RichTextLabel), "'%s' is not a text or picture node" % node.name)
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh != null:
			check(not (mesh.mesh is TextMesh), "'%s' is not a text mesh" % node.name)
			var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
			if mat != null and mat.albedo_texture != null:
				check(String(mat.albedo_texture.resource_path) == "", "'%s' uses no image file (the tiles are made from the data)" % node.name)
	var def: BackdropDefScript = _def()
	for prop: Dictionary in def.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and int(prop["type"]) == TYPE_STRING:
			check_eq(String(def.get(String(prop["name"]))), "", "the data holds no string (%s)" % prop["name"])
	var text: String = FileAccess.get_file_as_string(BACKDROP_PATH) + FileAccess.get_file_as_string("res://hazards/kitchen_backdrop.gd") + FileAccess.get_file_as_string("res://hazards/kitchen_backdrop_def.gd")
	var hangul: int = 0
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F):
			hangul += 1
	check_eq(hangul, 0, "no Korean (or any new game text) in it")


func test_everything_lies_behind_the_lane_so_it_cannot_cut_into_the_face_or_the_camera() -> void:
	var backdrop: BackdropScript = _built()
	var front_of_lane: float = -6.98 * 0.5
	check(backdrop.nearest_z() < front_of_lane - 10.0, "its nearest piece is %.1f m behind the lane's back edge" % (front_of_lane - backdrop.nearest_z()))
	check(backdrop.nearest_z() <= backdrop.wall_front_z() + 11.0 + 0.5, "the hood and the shelves stand on the wall, at most 60 cm real deep (nearest z %.1f, wall %.1f)" % [backdrop.nearest_z(), backdrop.wall_front_z()])
	check(backdrop.light() != null and backdrop.light().light_cull_mask == (1 << (_def().light_layer - 1)), "the window's light lights only the picture's own layer")
	check(not backdrop.light().shadow_enabled, "and casts no shadow")
	for node: Node in _all_nodes(backdrop):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh != null:
			check(mesh.layers & 1 == 1, "'%s' is on the ordinary layer" % node.name)
			check_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "'%s' casts no shadow" % node.name)


func test_it_is_darker_and_less_saturated_than_the_fight() -> void:
	var def: BackdropDefScript = _def()
	var seen: int = 0
	for prop: Dictionary in def.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or int(prop["type"]) != TYPE_COLOR:
			continue
		var name: String = String(prop["name"])
		if name.contains("light"):
			continue # (a light, not a surface)
		var colour: Color = def.get(name)
		seen += 1
		check(colour.v <= 0.7, "%s is dark (%.2f)" % [name, colour.v])
		check(colour.s <= 0.5, "%s is not saturated (%.2f)" % [name, colour.s])
	check(seen >= 10, "%d colours checked" % seen)
	check(def.wall_color.v < 0.45 and def.wall_color.s < 0.15, "the wall is a dull dark tile")


func test_it_has_every_piece_of_the_brief() -> void:
	var backdrop: BackdropScript = _built()
	var names: Array[String] = []
	for node: Node in _all_nodes(backdrop):
		names.append(String(node.name))
	for want: String in ["TiledWall", "Hood", "Chimney", "Rail", "LadleHandle_0", "LadleBowl_0", "StrainerHandle_1", "StrainerBowl_1", "ShelfA", "ShelfB", "BowlA_0_0", "BowlA_0_3", "PotA_0", "PipeUp", "PipeRun", "ValveBody", "ValveHandle", "Pane", "FrameTop", "WindowLight", "BackCounter", "Floor", "Ceiling"]:
		check(names.has(want), "there is a '%s'" % want)
	var ladles: int = 0
	var strainers: int = 0
	for entry: String in names:
		if entry.begins_with("LadleBowl_"):
			ladles += 1
		if entry.begins_with("StrainerBowl_"):
			strainers += 1
	check_eq(ladles, _def().ladle_count, "the rail's ladles")
	check_eq(strainers, _def().strainer_count, "the rail's strainers")
	var wall: MeshInstance3D = backdrop.get_node("TiledWall") as MeshInstance3D
	var mat: StandardMaterial3D = wall.material_override as StandardMaterial3D
	check(mat != null and mat.albedo_texture != null and mat.uv1_scale.x > 10.0 and mat.uv1_scale.y > 3.0, "the wall is tiled (the picture repeats %.0f x %.0f)" % [mat.uv1_scale.x, mat.uv1_scale.y])
	var pane: StandardMaterial3D = (backdrop.get_node("Pane") as MeshInstance3D).material_override as StandardMaterial3D
	check(pane.emission_enabled and pane.emission_energy_multiplier > 0.0, "the window glows")
	check(backdrop.light().light_energy > 0.0 and backdrop.light().light_energy <= 3.0, "and gives a soft light")


func test_it_answers_set_enabled() -> void:
	var backdrop: BackdropScript = _built()
	check(backdrop.enabled and backdrop.has_method("set_enabled"), "enabled, and answers set_enabled")
	backdrop.set_enabled(false)
	check(not backdrop.enabled, "off")
	backdrop.set_enabled(true)
	check(backdrop.enabled, "on")


# --- It covers the whole view -------------------------------------------------------------------------------------

## The first thing a ray from `from` along `dir` meets of the room (the wall, the ceiling, the floor), or an empty dictionary when it leaves the room's picture.
func _first_hit(from: Vector3, dir: Vector3, room: Dictionary) -> Dictionary:
	var best: float = INF
	var kind: String = ""
	if dir.z < -0.0001:
		var t: float = (float(room["wall_z"]) - from.z) / dir.z
		if t > 0.0 and t < best:
			best = t
			kind = "wall"
	if dir.y > 0.0001:
		var t: float = (float(room["ceiling_y"]) - from.y) / dir.y
		if t > 0.0 and t < best:
			best = t
			kind = "ceiling"
	if dir.y < -0.0001:
		var t: float = (float(room["floor_y"]) - from.y) / dir.y
		if t > 0.0 and t < best:
			best = t
			kind = "floor"
	if kind == "":
		return {}
	var p: Vector3 = from + dir * best
	var inside: bool = p.x >= float(room["x0"]) and p.x <= float(room["x1"])
	match kind:
		"wall":
			inside = inside and p.y >= float(room["floor_y"]) and p.y <= float(room["ceiling_y"])
		_:
			inside = inside and p.z >= float(room["wall_z"]) and p.z <= float(room["front_z"])
	return {"kind": kind, "p": p} if inside else {}


func test_it_covers_the_whole_view_at_every_camera_position_with_no_gap() -> void:
	var backdrop: BackdropScript = _built()
	var room: Dictionary = backdrop.room()
	var left: float = 100.0
	var right: float = 147.0
	var tan_v: float = tan(deg_to_rad(FOV_DEG * 0.5))
	var checked: int = 0
	var misses: Array[String] = []
	for cam_x: float in [left - 12.0, (left + right) * 0.5, right + 12.0]:
		for cam_y: float in [13.0, 20.0, 27.0, 34.0]:
			for pitch: float in [0.0, 12.0, 20.0, 30.0, 40.0]:
				var basis: Basis = Basis(Vector3.RIGHT, deg_to_rad(pitch))
				for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					for v: float in [-1.0, 0.0, 1.0]:
						var dir: Vector3 = basis * Vector3(u * tan_v * ASPECT, v * tan_v, -1.0)
						checked += 1
						if _first_hit(Vector3(cam_x, cam_y, 14.0), dir, room).is_empty():
							misses.append("cam (%.0f, %.0f) pitch %.0f ray (%.1f, %.1f)" % [cam_x, cam_y, pitch, u, v])
	check_eq(misses.size(), 0, "no ray of %d ends in empty space: %s" % [checked, str(misses.slice(0, 4))])


func test_the_room_extends_past_the_arena_floor_and_reaches_behind_the_camera() -> void:
	var backdrop: BackdropScript = _built()
	var room: Dictionary = backdrop.room()
	check(float(room["x0"]) <= 100.0 - 60.0 and float(room["x1"]) >= 147.0 + 60.0, "the wall runs well past both ends of the floor (%.0f to %.0f)" % [room["x0"], room["x1"]])
	check(float(room["front_z"]) >= 14.0 + 10.0, "the floor and the ceiling reach in front of the camera (z %.0f)" % float(room["front_z"]))
	check(float(room["ceiling_y"]) >= 40.0, "and the ceiling is high enough for the manager's head")


# --- The arena builds it ---------------------------------------------------------------------------------------------

func test_the_arena_builds_the_picture_with_the_fight_and_it_has_no_collider() -> void:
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
	builder.game_state = state
	var piece: KitchenArenaScript = builder.enemies_of("kitchen_boss_arena")[0] as KitchenArenaScript
	piece.bind_section(builder, "kitchen_boss_arena", 1)
	check(piece.backdrop() != null, "the arena has built the picture")
	if piece.backdrop() == null:
		return
	var lane: LayoutGeometryScript.Placed = builder.platform("boss_floor")
	var room: Dictionary = piece.backdrop().room()
	check(float(room["x0"]) < lane.left - 40.0 and float(room["x1"]) > lane.right + 40.0, "it runs past both ends of the real arena floor")
	check(absf(float(room["floor_y"]) - lane.top) < 0.001, "its floor is the arena's floor")
	check(piece.backdrop().nearest_z() < -data.dims().counter_depth_cm * data.m_per_cm() * 0.5, "behind the real lane")
	var colliders: int = 0
	for node: Node in _all_nodes(piece.backdrop()):
		if node is CollisionObject3D or node is CollisionShape3D:
			colliders += 1
	check_eq(colliders, 0, "no collider in it")
	piece.set_enabled(false)
	check(not piece.backdrop().enabled, "the arena's set_enabled reaches it")
	piece.set_enabled(true)
	check(piece.backdrop().enabled, "and back")
