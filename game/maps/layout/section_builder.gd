extends Node3D
## Builds the gray-box platforms of a MapLayout (tables, ledges, the end wall) and puts the
## sections' enemies on them. Everything it makes comes from the layout data and the resolved places
## (LayoutGeometry); nothing here is a typed-in coordinate.
##
## Node names (tests look things up by them):
##   Platform_<id>   StaticBody3D, solid (world layer): tables, ledges, napkin boxes, sills, the floor
##     lane and the chair steps
##   FloorWall_<id>   StaticBody3D, a low wall at the left end of a floor lane (it keeps him on it)
##   EndWall_<section>   StaticBody3D, a tall wall at the end of a section (with a sign when it has a text)
##   Fixture_<id>   Node3D in the group "fixtures": a prop he may use (the 정수기, a wall door, a heavy object), NOT solid
##     (a heavy object turns solid once it has been dropped: see items/heavy_object.gd). A hot container is a
##     fixture too (group "hot_containers"), with solid walls and base: hazards/hot_container.gd.
##   SideWorker_<id>   Node3D in the group "side_workers": a worker in the lane plane who is the way across
##     (hazards/side_worker.gd), with his own solid parts
##   Shelf_<platform>   Node3D: the shelf on the back wall under the heavy objects of that floor (decor)
##   BackWall_<section>_<n>   Node3D: a room's back wall behind the lane (decor), open where its doors are

const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const MapSectionScript := preload("res://maps/layout/map_section.gd")
const SpawnEntryScript := preload("res://maps/layout/spawn_entry.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const Layers := preload("res://systems/layers.gd")
const LaneRulesScript := preload("res://maps/layout/lane_rules.gd")
const FixturePlacementScript := preload("res://maps/layout/fixture_placement.gd")
const DoorPlacementScript := preload("res://maps/layout/door_placement.gd")
const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const WaterDispenserScript := preload("res://items/water_dispenser.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const HeavyObjectPlacementScript := preload("res://maps/layout/heavy_object_placement.gd")
const BackWallDefScript := preload("res://maps/layout/back_wall_def.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const HotContainerScript := preload("res://hazards/hot_container.gd")
const HotContainerPlacementScript := preload("res://maps/layout/hot_container_placement.gd")
const SideWorkerScript := preload("res://hazards/side_worker.gd")
const SideWorkerPlacementScript := preload("res://maps/layout/side_worker_placement.gd")
const SideWorkerFrameScript := preload("res://maps/layout/side_worker_frame.gd")
## An enemy or other spawned thing was just built.
signal spawned(node: Node3D)

const STEAMER_SCENE: PackedScene = preload("res://items/steamer.tscn")

const WALL_HEIGHT_M: float = 40.0
const WALL_THICKNESS_M: float = 0.6
const END_WALL_COLOR: Color = Color(0.95, 0.75, 0.15)
## An end wall without a text is a plain, thick piece of the room (no bright dev colour).
const PLAIN_END_WALL_COLOR: Color = Color(0.5, 0.48, 0.45)
const PLAIN_END_WALL_THICKNESS_M: float = 12.0
## ... and it goes this far down past the floor, so nothing shows under it.
const PLAIN_END_WALL_BELOW_M: float = 12.0
## A door's frame stands this far in front of its wall (real centimetres): level with the 정수기's panel.
const DOOR_PROUD_CM: float = 1.0
## A shelf stays this far behind the lane, sticks out this far past its end objects, and is this thick.
const SHELF_CLEAR_M: float = 0.02
const SHELF_END_M: float = 0.6
const SHELF_THICKNESS_M: float = 0.25
## About how tall one cardboard box of a stack is.
const BOX_HEIGHT_M: float = 1.75
const SHELF_COLOR: Color = Color(0.42, 0.3, 0.2)

var layout: MapLayoutScript
var placed: Array[LayoutGeometryScript.Placed] = []
## Game metres per real centimetre, and the depth (z) of a table.
var m_per_cm: float = 0.0
var depth_m: float = 0.0
## Platform id -> its node (the "existing" prologue table is not built here).
var platform_nodes: Dictionary = {}
var end_walls: Dictionary = {}
## 찜기 placement id -> its node (Jjigi_<id>): solid, standable, worked by up on its lid (items/steamer.gd).
var jjigi_nodes: Dictionary = {}
## Fixture id -> its node; the wall doors among them again by id; section id -> its back walls.
var fixture_nodes: Dictionary = {}
var door_nodes: Dictionary = {}
var back_wall_nodes: Dictionary = {}
## Side worker id -> its node.
var side_worker_nodes: Dictionary = {}
## Where a thing with a spawn choice gets its pick (and the pick is kept). null = always the first spot.
var game_state: GameStateScript

var _spawned: Dictionary = {}
## Section id -> how many times its enemies were put out: the number of the life it is on (a new life rolls the
## section's random things anew: see enemies/ramen_spawner.gd).
var _lives: Dictionary = {}
var _extra_count: int = 0


func build(p_layout: MapLayoutScript, p_placed: Array[LayoutGeometryScript.Placed], p_m_per_cm: float, p_depth_m: float) -> void:
	layout = p_layout
	placed = p_placed
	m_per_cm = p_m_per_cm
	depth_m = p_depth_m
	# Everything built here pauses with the game (and so does all it spawns under itself): MapFlow, the
	# parent, always runs, and its children would inherit that.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind == "existing":
			continue
		platform_nodes[p.def.id] = _build_platform(p)
		if p.def.kind == "floor" and p.def.wall_cm > 0.0:
			_build_floor_wall(p)
	for section: MapSectionScript in layout.sections:
		if section.external:
			continue
		for placement: Resource in section.jjigi:
			var steamer: Node3D = _build_jjigi(placement)
			if steamer != null:
				jjigi_nodes[placement.id] = steamer
	for section: MapSectionScript in layout.sections:
		if section.external:
			continue
		for fixture: FixturePlacementScript in section.fixtures:
			var node: Node3D = _build_fixture(fixture)
			if node != null:
				fixture_nodes[fixture.id] = node
		for i: int in section.back_walls.size():
			_build_back_wall(section, section.back_walls[i], i)
		_build_shelves(section)
		for placement: SideWorkerPlacementScript in section.side_workers:
			_build_side_worker(placement)
	for section: MapSectionScript in layout.sections:
		if section.external or (section.end_wall_text == "" and section.end_wall_after == ""):
			continue
		var last: LayoutGeometryScript.Placed = null
		if section.end_wall_after != "":
			last = LayoutGeometryScript.find(placed, section.end_wall_after)
		else:
			for p: LayoutGeometryScript.Placed in placed:
				if p.section_id == section.id and p.chain and p.def.kind != "floor":
					last = p
		if last != null:
			end_walls[section.id] = _build_end_wall(section, last)


## A worker in the lane plane (an empty slot builds nothing).
func _build_side_worker(placement: SideWorkerPlacementScript) -> void:
	var frame: SideWorkerFrameScript = LayoutGeometryScript.worker_frame(placed, placement, m_per_cm)
	if frame == null:
		return
	var node: SideWorkerScript = SideWorkerScript.new()
	node.name = "SideWorker_%s" % placement.id
	add_child(node)
	node.setup(placement.id, placement.def, frame, m_per_cm)
	side_worker_nodes[placement.id] = node


## The x of every side worker of a section: where neither he nor a 라면 gets past along the floor.
func crossing_barriers(section_id: String) -> Array[float]:
	var out: Array[float] = []
	var section: MapSectionScript = layout.section(section_id)
	if section == null:
		return out
	for placement: SideWorkerPlacementScript in section.side_workers:
		var node: SideWorkerScript = side_worker_nodes.get(placement.id)
		if node != null:
			out.append(node.frame.torso.get_center().x)
	return out


## The surfaces a hopping enemy plans its way over: the platforms, and every side worker's chair and legs as
## something on the floor it cannot get past (never his hand: he is no way for it).
func route_surfaces() -> Array[HopRouteScript.Surface]:
	var out: Array[HopRouteScript.Surface] = HopRouteScript.surfaces_from(placed)
	for node: SideWorkerScript in side_worker_nodes.values():
		var block: Vector2 = node.frame.floor_block()
		var top: float = node.frame.thigh.end.y
		out.append(HopRouteScript.Surface.new(block.x, block.y, top, top - node.frame.floor_y))
	for node: Node3D in jjigi_nodes.values(): # every 찜기 is a prop he and the 라면 can stand on
		out.append_array(node.call("route_surfaces"))
	for list: Variant in _spawned.values(): # the stove range: its steps, handles and lids
		for item: Variant in list:
			if is_instance_valid(item) and (item as Node).has_method("route_surfaces"):
				out.append_array((item as Node).call("route_surfaces"))
	return out


## The top of the floor lane under x (0 where there is none).
func floor_top_at(x: float) -> float:
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.floor_at(placed, x)
	return lane.top if lane != null else 0.0


## A 찜기 standing on its platform. Its id and def come from the placement (the layout data).
func _build_jjigi(placement: Resource) -> Node3D:
	if LayoutGeometryScript.find(placed, placement.platform_id) == null:
		return null
	var node: Node3D = STEAMER_SCENE.instantiate() as Node3D
	node.name = "Jjigi_%s" % placement.id
	node.set("steamer_id", placement.id)
	node.set("def", placement.def)
	node.set("m_per_cm", m_per_cm)
	node.set("lane_depth_m", depth_m)
	add_child(node)
	node.global_position = LayoutGeometryScript.jjigi_position(placed, placement)
	return node


## A prop he may use, standing on its platform: gray box, no collider while it can be used (like the 찜기 it
## stands in the lane, so it is a "fixtures" node the lane rules know). `kind` picks the picture.
func _build_fixture(fixture: FixturePlacementScript) -> Node3D:
	if LayoutGeometryScript.find(placed, fixture.platform_id) == null:
		return null
	var node: Node3D
	match fixture.kind:
		"wall_door":
			node = WallDoorScript.new()
		"water_dispenser":
			node = WaterDispenserScript.new()
		"heavy_object":
			node = HeavyObjectScript.new()
		"hot_container":
			node = HotContainerScript.new()
		_:
			node = Node3D.new()
	node.name = "Fixture_%s" % fixture.id
	node.add_to_group("fixtures")
	node.set_meta("fixture_id", fixture.id)
	node.set_meta("fixture_kind", fixture.kind)
	add_child(node)
	node.global_position = LayoutGeometryScript.item_position(placed, fixture, layout, fixture.lift_m)
	if fixture.kind == "heavy_object":
		_build_heavy_object(node as HeavyObjectScript, fixture as HeavyObjectPlacementScript)
		return node
	if fixture.kind == "hot_container":
		_build_hot_container(node, fixture as HotContainerPlacementScript)
		return node
	var width: float = fixture.width_cm * m_per_cm
	var height: float = fixture.height_cm * m_per_cm
	var lane_depth: float = depth_m * 0.6
	match fixture.kind:
		"wall_door":
			_build_wall_door(node as WallDoorScript, fixture as DoorPlacementScript)
		"water_dispenser":
			_build_water_dispenser(node, fixture, width, height)
			(node as WaterDispenserScript).setup_pour(fixture, game_state, fixture.mount_cm * m_per_cm)
		_:
			PrologueSetScript.add_mesh(node, "Box", PrologueSetScript.box_mesh(Vector3(width, height, lane_depth)),
				fixture.color, Vector3(0.0, height * 0.5, 0.0))
	return node


## A hot container on its table: solid walls and base, the heat, and the table's ends (a 라면 climbing out of it
## lands on the table, never past its edge).
func _build_hot_container(node: Node3D, item: HotContainerPlacementScript) -> void:
	if item == null or item.def == null:
		return
	node.call("setup", item.def, m_per_cm, item.worker_id)
	var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, item.platform_id)
	if table != null:
		node.set_meta("table_left", table.left)
		node.set_meta("table_right", table.right)


## A heavy object: on a table (mount_cm 0) it stands in the lane; mounted, it rests on a shelf behind the lane.
## Either way it drops to the floor lane under its x.
func _build_heavy_object(node: HeavyObjectScript, item: HeavyObjectPlacementScript) -> void:
	if item == null or item.def == null:
		return
	var stand_y: float = node.global_position.y
	var shelf_depth: float = 0.0
	if item.mount_cm > 0.0:
		shelf_depth = _shelf_depth(item.platform_id)
		node.global_position += Vector3(0.0, item.mount_cm * m_per_cm, -depth_m * 0.5 - SHELF_CLEAR_M - shelf_depth * 0.5)
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.floor_at(placed, node.global_position.x)
	if item.drop_platform_id != "":
		lane = LayoutGeometryScript.find(placed, item.drop_platform_id)
	node.game_state = game_state
	node.setup_drop(item.def, m_per_cm, stand_y, lane.top if lane != null else stand_y, shelf_depth)


## From just behind the lane back to the floor's back wall.
func _shelf_depth(platform_id: String) -> float:
	var wall: BackWallDefScript = _back_wall_of(platform_id)
	var gap: float = (wall.gap_cm if wall != null else BackWallDefScript.new().gap_cm) * m_per_cm
	if wall != null and wall.shelf_gap_cm >= 0.0:
		gap = wall.shelf_gap_cm * m_per_cm
	return maxf(gap - SHELF_CLEAR_M, 0.1)


## One plank per floor, under all of its mounted objects of this section.
func _build_shelves(section: MapSectionScript) -> void:
	var spans: Dictionary = {} # platform id -> Vector3(left, right, top)
	for fixture: FixturePlacementScript in section.fixtures:
		if fixture.kind != "heavy_object" or fixture.mount_cm <= 0.0:
			continue
		var at: Vector3 = LayoutGeometryScript.item_position(placed, fixture, layout, fixture.mount_cm * m_per_cm)
		var half: float = fixture.width_cm * m_per_cm * 0.5 + SHELF_END_M
		var span: Vector3 = spans.get(fixture.platform_id, Vector3(INF, -INF, at.y))
		spans[fixture.platform_id] = Vector3(minf(span.x, at.x - half), maxf(span.y, at.x + half), at.y)
	for platform_id: String in spans:
		var span: Vector3 = spans[platform_id]
		var plank_depth: float = _shelf_depth(platform_id)
		var node: Node3D = Node3D.new()
		node.name = "Shelf_%s" % platform_id
		add_child(node)
		node.global_position = Vector3((span.x + span.y) * 0.5, span.z, -depth_m * 0.5 - SHELF_CLEAR_M - plank_depth * 0.5)
		PrologueSetScript.add_mesh(node, "Plank", PrologueSetScript.box_mesh(Vector3(span.y - span.x, SHELF_THICKNESS_M, plank_depth)),
			SHELF_COLOR, Vector3(0.0, -SHELF_THICKNESS_M * 0.5, 0.0))
		var wall: BackWallDefScript = _back_wall_of(platform_id)
		var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, platform_id)
		if wall == null or wall.shelf_gap_cm < 0.0 or lane == null:
			continue
		var leg_h: float = span.z - SHELF_THICKNESS_M - lane.top
		for side: float in [-1.0, 1.0]: # a rack: it stands on the floor, the wall is far behind it
			PrologueSetScript.add_mesh(node, "Post%d" % int(side + 1.0), PrologueSetScript.box_mesh(Vector3(0.3, leg_h, plank_depth * 0.5)),
				SHELF_COLOR.darkened(0.2), Vector3(side * ((span.y - span.x) * 0.5 - 0.15), -SHELF_THICKNESS_M - leg_h * 0.5, 0.0))


## The 정수기: a unit hung on the back wall (behind the character lane), its spout reaching out over the
## lane, and a drip tray with a wet patch on the floor that shows the pour zone. All gray box, nothing
## solid. The node's x is the spout's. The data a later task reads is kept as meta on the node.
func _build_water_dispenser(node: Node3D, fixture: FixturePlacementScript, width: float, height: float) -> void:
	var zone: float = float(fixture.params.get("pour_zone_width_m", 2.0))
	node.set_meta("spout_x", node.global_position.x)
	node.set_meta("pour_zone_width_m", zone)
	node.set_meta("sodium_cost", int(fixture.params.get("sodium_cost", 1)))
	var mount: float = fixture.mount_cm * m_per_cm
	var unit_depth: float = 6.0 * m_per_cm
	var wall_depth: float = 1.0 * m_per_cm
	# The unit's front is just behind the lane, the wall behind the unit.
	var front_z: float = -depth_m * 0.5 - 1.0 * m_per_cm
	var unit_z: float = front_z - unit_depth * 0.5
	var wall_z: float = front_z - unit_depth - wall_depth * 0.5
	var wall_height: float = mount + height + 6.0 * m_per_cm
	PrologueSetScript.add_mesh(node, "BackWall", PrologueSetScript.box_mesh(Vector3(width * 1.5, wall_height, wall_depth)),
		fixture.color.lightened(0.35), Vector3(0.0, wall_height * 0.5, wall_z))
	PrologueSetScript.add_mesh(node, "Unit", PrologueSetScript.box_mesh(Vector3(width, height * 0.65, unit_depth)),
		fixture.color, Vector3(0.0, mount + height * 0.325, unit_z))
	PrologueSetScript.add_mesh(node, "Tank", PrologueSetScript.box_mesh(Vector3(width * 0.8, height * 0.35, unit_depth * 0.8)),
		Color(0.62, 0.78, 0.9), Vector3(0.0, mount + height * 0.825, unit_z))
	# The spout: an arm from the unit's front to the middle of the lane, and the nozzle hanging from it.
	var arm: float = 2.0 * m_per_cm
	var arm_length: float = -front_z + arm * 0.5
	PrologueSetScript.add_mesh(node, "SpoutArm", PrologueSetScript.box_mesh(Vector3(arm, arm, arm_length)),
		fixture.color.darkened(0.4), Vector3(0.0, mount + arm * 0.5, front_z + arm_length * 0.5))
	PrologueSetScript.add_mesh(node, "Spout", PrologueSetScript.box_mesh(Vector3(arm * 0.7, arm, arm * 0.7)),
		fixture.color.darkened(0.55), Vector3(0.0, mount - arm * 0.5, 0.0))
	# Flat marks on the floor (a hair above it): the wet patch as wide as the pour zone, the tray on it.
	PrologueSetScript.add_mesh(node, "WetPatch", PrologueSetScript.box_mesh(Vector3(zone, 0.02, depth_m * 0.8)),
		Color(0.35, 0.55, 0.75), Vector3(0.0, 0.011, 0.0))
	PrologueSetScript.add_mesh(node, "DripTray", PrologueSetScript.box_mesh(Vector3(zone * 0.5, 0.03, depth_m * 0.4)),
		fixture.color.darkened(0.55), Vector3(0.0, 0.025, 0.0))


## A door on the back wall (see DoorPlacement / WallDoor): its frame level with the 정수기's panel.
func _build_wall_door(node: WallDoorScript, door: DoorPlacementScript) -> void:
	if door == null:
		return
	var wall: BackWallDefScript = _back_wall_of(door.platform_id)
	var gap: float = (wall.gap_cm if wall != null else BackWallDefScript.new().gap_cm) * m_per_cm
	node.game_state = game_state
	node.lock_enforced = layout.door_lock_enforced
	node.build(door, m_per_cm, -depth_m * 0.5 - gap, DOOR_PROUD_CM * m_per_cm, depth_m)
	door_nodes[door.id] = node


func _back_wall_of(platform_id: String) -> BackWallDefScript:
	for section: MapSectionScript in layout.sections:
		for wall: BackWallDefScript in section.back_walls:
			if wall.platform_id == platform_id:
				return wall
	return null


## A room's back wall: pieces beside and above each door of its floor (the door replaces the wall
## there), and a strip of floor from the back edge of the lane to the wall. Decor only, behind the lane.
func _build_back_wall(section: MapSectionScript, wall: BackWallDefScript, index: int) -> void:
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, wall.platform_id)
	if lane == null:
		return
	var start: float = LayoutGeometryScript.item_x(placed, wall, layout)
	if is_nan(start):
		return
	var left: float = start - wall.extra_left_m
	var right: float = lane.right + wall.extra_right_m
	var height: float = wall.height_cm * m_per_cm
	var thickness: float = 1.0 * m_per_cm
	var front: float = -depth_m * 0.5 - wall.gap_cm * m_per_cm
	var node: Node3D = Node3D.new()
	node.name = "BackWall_%s_%d" % [section.id, index]
	add_child(node)
	node.global_position = Vector3(0.0, lane.top, 0.0)
	# The holes, left to right: each a little inside the door's outer edges, so the frame covers the cut.
	var holes: Array[Vector3] = [] # x = left, y = right, z = height
	for other: MapSectionScript in layout.sections:
		for fixture: FixturePlacementScript in other.fixtures:
			var door: DoorPlacementScript = fixture as DoorPlacementScript
			if door == null or door.platform_id != wall.platform_id:
				continue
			var x: float = LayoutGeometryScript.item_x(placed, door, layout)
			var half: float = (door.width_cm - door.post_cm) * m_per_cm * 0.5
			holes.append(Vector3(x - half, x + half, (door.height_cm - door.lintel_cm * 0.5) * m_per_cm))
	holes.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var from: float = left
	var piece: int = 0
	for hole: Vector3 in holes:
		_wall_piece(node, "Piece%d" % piece, from, hole.x, 0.0, height, front, thickness, wall.color)
		_wall_piece(node, "Above%d" % piece, hole.x, hole.y, hole.z, height, front, thickness, wall.color)
		from = hole.y
		piece += 1
	_wall_piece(node, "Piece%d" % piece, from, right, 0.0, height, front, thickness, wall.color)
	var skirt: float = wall.gap_cm * m_per_cm
	PrologueSetScript.add_mesh(node, "FloorSkirt", PrologueSetScript.box_mesh(Vector3(right - left, 0.2, skirt)),
		lane.def.color, Vector3((left + right) * 0.5, -0.1, -depth_m * 0.5 - skirt * 0.5))
	var walls: Array = back_wall_nodes.get(section.id, [])
	walls.append(node)
	back_wall_nodes[section.id] = walls


func _wall_piece(parent: Node3D, piece_name: String, left: float, right: float, bottom: float, top: float,
		front: float, thickness: float, color: Color) -> void:
	if right - left <= 0.01 or top - bottom <= 0.01:
		return
	PrologueSetScript.add_mesh(parent, piece_name, PrologueSetScript.box_mesh(Vector3(right - left, top - bottom, thickness)),
		color, Vector3((left + right) * 0.5, (bottom + top) * 0.5, front - thickness * 0.5))


func _build_platform(p: LayoutGeometryScript.Placed) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Platform_%s" % p.def.id
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = Vector3(p.center_x(), p.top - p.thickness * 0.5, 0.0)
	var size: Vector3 = Vector3(p.length(), p.thickness, depth_m)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	PrologueSetScript.add_mesh(body, "Mesh", PrologueSetScript.box_mesh(size), p.def.color, Vector3.ZERO)
	if p.def.kind == "table":
		var back: float = _table_extra_depth(p)
		if back > 0.0:
			# The rest of the table, behind the character lane: a picture only.
			PrologueSetScript.add_mesh(body, "TopBack", PrologueSetScript.box_mesh(Vector3(p.length(), p.thickness, back)),
				p.def.color.darkened(0.06), Vector3(0.0, 0.0, -depth_m * 0.5 - back * 0.5))
		# Legs (decor): from the underside down to the floor (or to y = 0 where there is no lane).
		var floor_y: float = _floor_top_under(p)
		var leg_h: float = maxf(p.top - p.thickness - floor_y, 0.1)
		for i: int in 2:
			var leg_x: float = (-0.5 + 0.06 + 0.88 * float(i)) * p.length()
			_add_leg(body, p, "Leg%d" % i, leg_x, -p.thickness * 0.5 - leg_h * 0.5, leg_h)
	elif p.def.kind == "block":
		# A chair step is a seat: one leg under it, down to the floor.
		var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.floor_at(placed, p.center_x())
		if lane != null:
			var seat_h: float = maxf(p.top - p.thickness - lane.top, 0.1)
			if p.def.cardboard:
				_add_boxes(body, p, seat_h)
			else:
				_add_leg(body, p, "Leg0", 0.0, -p.thickness * 0.5 - seat_h * 0.5, seat_h)
	add_child(body)
	return body


## The stack of cardboard boxes under a step (decor behind the lane): boxes one on another from the floor up to the step,
## each with its tape.
func _add_boxes(body: StaticBody3D, p: LayoutGeometryScript.Placed, height: float) -> void:
	var width: float = p.length() * 0.97
	var deep: float = p.def.leg_depth_cm * m_per_cm
	var z: float = LaneRulesScript.decor_z(p.def.decor_layer, depth_m, p.def.decor_gap_cm * m_per_cm, deep)
	var count: int = maxi(roundi(height / BOX_HEIGHT_M), 1)
	var each: float = height / float(count)
	var bottom: float = -p.thickness * 0.5 - height
	var flap: Color = Color(0.88, 0.79, 0.56)
	PrologueSetScript.add_mesh(body, "TopTape", PrologueSetScript.box_mesh(Vector3(width * 0.18, p.thickness + 0.02, depth_m - 0.02)),
		flap, Vector3.ZERO)
	for i: int in count:
		var y: float = bottom + each * (float(i) + 0.5)
		var tone: Color = p.def.color.darkened(0.1 + 0.12 * float((i + p.index) % 2))
		PrologueSetScript.add_mesh(body, "Box%d" % i, PrologueSetScript.box_mesh(Vector3(width, each - 0.1, deep)), tone, Vector3(0.0, y, z))
		PrologueSetScript.add_mesh(body, "Tape%d" % i, PrologueSetScript.box_mesh(Vector3(width * 0.18, each - 0.1, 0.04)),
			Color(0.88, 0.79, 0.56), Vector3(0.0, y, z + deep * 0.5 + 0.03))


## How much further back than the lane a table's top runs.
func _table_extra_depth(p: LayoutGeometryScript.Placed) -> float:
	return maxf(p.def.depth_cm * m_per_cm - depth_m, 0.0)


## A leg of decor under `body` (not a collider): behind the character lane, never in it.
func _add_leg(body: StaticBody3D, p: LayoutGeometryScript.Placed, leg_name: String, x: float, y: float, height: float) -> void:
	var width: float = p.def.leg_width_cm * m_per_cm
	var leg_depth: float = p.def.leg_depth_cm * m_per_cm
	var z: float = LaneRulesScript.decor_z(p.def.decor_layer, depth_m, p.def.decor_gap_cm * m_per_cm, leg_depth)
	if p.def.kind == "table" and _table_extra_depth(p) > leg_depth:
		z = -depth_m * 0.5 - _table_extra_depth(p) + leg_depth * 0.5 # at the back edge, out of the sitters' way
	PrologueSetScript.add_mesh(body, leg_name, PrologueSetScript.box_mesh(Vector3(width, height, leg_depth)),
		p.def.color.darkened(0.35), Vector3(x, y, z))


func _floor_top_under(p: LayoutGeometryScript.Placed) -> float:
	if p.def.legs_to_id != "":
		var base: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, p.def.legs_to_id)
		if base != null:
			return base.top
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.floor_at(placed, p.center_x())
	return lane.top if lane != null else 0.0


## A wall at the left end of the floor lane, as high as the data says: it keeps him on the lane but
## is lower than the tables above, so the jump over from the tutorial is not blocked.
func _build_floor_wall(lane: LayoutGeometryScript.Placed) -> void:
	var height: float = lane.def.wall_cm * m_per_cm
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "FloorWall_%s" % lane.def.id
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = Vector3(lane.left - WALL_THICKNESS_M * 0.5, lane.top + height * 0.5, 0.0)
	var size: Vector3 = Vector3(WALL_THICKNESS_M, height, depth_m + 4.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	PrologueSetScript.add_mesh(body, "Mesh", PrologueSetScript.box_mesh(Vector3(WALL_THICKNESS_M, height, depth_m)), lane.def.color.darkened(0.2), Vector3.ZERO)
	add_child(body)


func _build_end_wall(section: MapSectionScript, last: LayoutGeometryScript.Placed) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "EndWall_%s" % section.id
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var plain: bool = section.end_wall_text == ""
	var thickness: float = PLAIN_END_WALL_THICKNESS_M if plain else WALL_THICKNESS_M
	var below: float = PLAIN_END_WALL_BELOW_M if plain else 0.0
	body.position = Vector3(last.right + thickness * 0.5, last.top + (WALL_HEIGHT_M - below) * 0.5, 0.0)
	var size: Vector3 = Vector3(thickness, WALL_HEIGHT_M + below, depth_m + 4.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if plain:
		# From the back wall to the front edge of the lane: a corner of the room.
		var back: float = BackWallDefScript.new().gap_cm * m_per_cm
		PrologueSetScript.add_mesh(body, "Band", PrologueSetScript.box_mesh(Vector3(thickness, size.y, depth_m + back)),
			PLAIN_END_WALL_COLOR, Vector3(0.0, 0.0, -back * 0.5))
		add_child(body)
		return body
	# A bright, low band so the wall cannot be missed, and the sign.
	PrologueSetScript.add_mesh(body, "Band", PrologueSetScript.box_mesh(Vector3(WALL_THICKNESS_M, 12.0, depth_m)),
		END_WALL_COLOR, Vector3(0.0, -WALL_HEIGHT_M * 0.5 + 6.0, 0.0))
	var sign_label: Label3D = Label3D.new()
	sign_label.name = "Sign"
	sign_label.text = section.end_wall_text
	sign_label.pixel_size = 0.025
	sign_label.font_size = 64
	sign_label.modulate = Color(0.15, 0.1, 0.0)
	sign_label.outline_modulate = Color(1.0, 0.95, 0.6)
	sign_label.outline_size = 16
	sign_label.position = Vector3(-WALL_THICKNESS_M * 0.5 - 0.1, -WALL_HEIGHT_M * 0.5 + 4.0, 0.0)
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(sign_label)
	add_child(body)
	return body


# --- Enemies ----------------------------------------------------------------------------------------

## Puts every enemy of the section on its platform (first removing the ones from an earlier call).
## Returns the new nodes.
func spawn_section(section_id: String) -> Array[Node3D]:
	clear_section(section_id)
	var out: Array[Node3D] = []
	var section: MapSectionScript = layout.section(section_id)
	if section == null:
		return out
	_lives[section_id] = life_of(section_id) + 1
	var index: int = 0
	for entry: SpawnEntryScript in section.spawns:
		if entry.scene == null:
			continue
		index += 1
		if entry.skip_if_flag != "" and game_state != null and game_state.has_flag(entry.skip_if_flag):
			continue # beaten once and for all (it keeps its index, so the names do not move)
		var node: Node3D = _make(resolve_entry(entry), section_id, index)
		if node != null:
			out.append(node)
	_spawned[section_id] = out
	for node: Node3D in out:
		if node.has_method("bind_section"):
			node.call("bind_section", self, section_id, life_of(section_id))
	return out


## A placed platform by id (null when there is none): its left and right x.
func platform(platform_id: String) -> LayoutGeometryScript.Placed:
	return LayoutGeometryScript.find(placed, platform_id)


## How many times the section's enemies were put out: 1 is the first life, each death or fall starts the next.
func life_of(section_id: String) -> int:
	return int(_lives.get(section_id, 0))


## The seed the section's random things are made from (the run's; 1 when there is no game state).
func run_seed() -> int:
	return game_state.run_seed() if game_state != null else 1


## The things of a section that later 라면 may come out of, in the order of the layout data: its hot containers
## (fixtures), then what it put out that has the source interface (a worker's chopsticks).
func section_sources(section_id: String) -> Array[Node]:
	var out: Array[Node] = []
	var section: MapSectionScript = layout.section(section_id)
	if section == null:
		return out
	for fixture: FixturePlacementScript in section.fixtures:
		var node: Node3D = fixture_nodes.get(fixture.id)
		if node != null and node.is_in_group("hot_containers"):
			out.append(node)
	for node: Node3D in enemies_of(section_id):
		if node.has_method("source_kind") and node.has_method("can_source"):
			out.append(node)
	return out


## Puts one more thing into a section on top of its data entries (a 라면 that came out of a container): it goes
## away with the rest when the section starts over. Returns the new node.
func spawn_extra(scene: PackedScene, section_id: String, at: Vector3, group: String, params: Dictionary = {}) -> Node3D:
	var node: Node3D = scene.instantiate() as Node3D
	if node == null:
		return null
	_extra_count += 1
	node.name = "%s%d" % [group.to_upper(), _extra_count]
	if "m_per_cm" in node:
		node.set("m_per_cm", m_per_cm)
	if "lanes" in node:
		node.set("lanes", floor_lanes())
	if "surfaces" in node:
		node.set("surfaces", route_surfaces())
	for key: Variant in params:
		node.set(String(key), params[key])
	add_child(node)
	node.global_position = at
	node.set_meta("section_id", section_id)
	node.set_meta("group", group)
	var list: Array = _spawned.get(section_id, [])
	list.append(node)
	_spawned[section_id] = list
	spawned.emit(node)
	return node


## The entry as it is built: one with a spawn choice gets the spot picked for this game (the first one
## when there is no GameState to keep the pick); any other entry is itself.
func resolve_entry(entry: SpawnEntryScript) -> SpawnEntryScript:
	if not entry.has_choice():
		return entry
	var ids: Array[String] = entry.candidate_ids()
	var spot: String = game_state.spawn_pick(entry.choice_id, ids) if game_state != null else ids[0]
	return entry.resolved(spot) as SpawnEntryScript


## One spawn entry as a node in the tree.
func _make(entry: SpawnEntryScript, section_id: String, index: int) -> Node3D:
	var node: Node3D = entry.scene.instantiate() as Node3D
	if node == null:
		return null
	node.name = "%s%d" % [entry.group.to_upper() if entry.group != "" else "E", index]
	if entry.size_cm > 0.0:
		node.set("width_m", entry.size_cm * m_per_cm)
	if "m_per_cm" in node:
		node.set("m_per_cm", m_per_cm)
	node.set("start_dir", entry.start_dir)
	for key: Variant in entry.params:
		node.set(String(key), entry.params[key])
	if node.has_method("set_cover"):
		node.call("set_cover", cover_ranges())
	if "lanes" in node:
		node.set("lanes", floor_lanes())
	if "surfaces" in node:
		node.set("surfaces", route_surfaces())
	add_child(node)
	node.global_position = LayoutGeometryScript.spawn_position(placed, entry, layout)
	node.set_meta("section_id", section_id)
	node.set_meta("group", entry.group)
	node.set_meta("entry", entry)
	node.set_meta("entry_index", index)
	spawned.emit(node)
	return node


## The x ranges of everything above the floor lane (tables, ledges, boxes, sills, chair steps): a zone
## that lets things fall onto the lane keeps clear of them.
func cover_ranges() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor" and p.def.kind != "existing":
			out.append(Vector2(p.left, p.right))
	return out


## The floor lanes as x ranges, those that overlap joined into one (the dining lane runs on into the
## kitchen front's).
func floor_lanes() -> Array[Vector2]:
	var ranges: Array[Vector2] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind == "floor":
			ranges.append(Vector2(p.left, p.right))
	ranges.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out: Array[Vector2] = []
	for r: Vector2 in ranges:
		if not out.is_empty() and r.x <= out[-1].y:
			out[-1] = Vector2(out[-1].x, maxf(out[-1].y, r.y))
		else:
			out.append(r)
	return out


## Every fixture that keeps state starts over (a new life).
func reset_fixtures() -> void:
	for node: Node3D in fixture_nodes.values():
		if node.has_method("reset"):
			node.call("reset")
	for node: SideWorkerScript in side_worker_nodes.values():
		node.reset()


## Puts one spawned thing back as it started (a 단무지 that ended up out of reach). Returns the new node.
func respawn_node(node: Node3D) -> Node3D:
	if not is_instance_valid(node) or not node.has_meta("entry"):
		return null
	var section_id: String = String(node.get_meta("section_id"))
	var entry: SpawnEntryScript = node.get_meta("entry") as SpawnEntryScript
	var index: int = int(node.get_meta("entry_index"))
	var list: Array = _spawned.get(section_id, [])
	var slot: int = list.find(node)
	if node.get_parent() == self:
		remove_child(node)
	node.queue_free()
	var fresh: Node3D = _make(entry, section_id, index)
	if fresh == null:
		return null
	if slot >= 0:
		list[slot] = fresh
	else:
		list.append(fresh)
	_spawned[section_id] = list
	return fresh


func clear_section(section_id: String) -> void:
	for node: Node3D in _spawned.get(section_id, []):
		if is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node) # out of the tree now, so its name is free for the new one
			node.queue_free()
	_spawned[section_id] = [] as Array[Node3D]


## The enemies placed for a section (those still in the tree).
func enemies_of(section_id: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for item: Variant in _spawned.get(section_id, []):
		if is_instance_valid(item): # a freed one (a train's slice, a defeated enemy) must not be assigned to a typed var
			out.append(item as Node3D)
	return out


func enemies_in_group(section_id: String, group: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in enemies_of(section_id):
		if String(node.get_meta("group", "")) == group:
			out.append(node)
	return out
