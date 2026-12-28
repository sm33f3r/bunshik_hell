extends Node3D
## The boss arena's background (task 3d-4b; data: KitchenBackdropDef, data/arena/kitchen_backdrop.tres): a small Korean snack-shop kitchen far behind the character lane, so the arena has depth instead of
## a flat colour: a tiled wall set well back, a steel extractor hood, a rail with hanging ladles and strainers, shelves with stacked steel bowls and pots, a gas pipe with a valve and a small steamed-up window
## that gives soft light. It is picture only: no collider of any kind, no text (no sign, label or logo), darker and less saturated than the fight. Everything lies behind the lane (`front_z()` and behind),
## so nothing can cut into the manager's face or the camera; a ceiling and a floor close the room over and under every view the camera can have in the arena. Real sizes 🔍 are real cm times the world
## scale. `set_enabled(false)` holds it (it has nothing that moves; the flag is kept for the arena's set-up).

const DefScript := preload("res://hazards/kitchen_backdrop_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")

var def: DefScript
var enabled: bool = true

var _m: float = 0.1745
var _depth: float = 0.0
var _left: float = 0.0
var _right: float = 0.0
var _floor_y: float = 0.0
var _wall_z: float = 0.0
var _layers: int = 1
var _light: OmniLight3D = null
var _steel: StandardMaterial3D = null
var _dark_steel: StandardMaterial3D = null
var _x0: float = 0.0
var _x1: float = 0.0
var _ceiling_y: float = 0.0
var _pieces: int = 0


func _cm(cm: float) -> float:
	return cm * _m


## Built with the arena. Returns false when its floor or its data are not there.
func build(builder: Node, arena_def: ArenaDefScript, backdrop: DefScript) -> bool:
	def = backdrop
	if def == null or arena_def == null or not builder.has_method("platform"):
		return false
	var floor_lane: Object = builder.call("platform", arena_def.floor_platform_id)
	if floor_lane == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("kitchen_backdrop")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	_left = float(floor_lane.get("left"))
	_right = float(floor_lane.get("right"))
	_floor_y = float(floor_lane.get("top"))
	_wall_z = -(_depth * 0.5 + _cm(def.wall_gap_cm))
	_layers = 1 | (1 << (def.light_layer - 1))
	_x0 = _left - def.margin_m
	_x1 = _right + def.margin_m
	_ceiling_y = _floor_y + _cm(def.ceiling_cm)
	_steel = _material(def.steel_color, 0.55, 0.35)
	_dark_steel = _material(def.dark_steel_color, 0.5, 0.45)
	_build_room()
	_build_counter()
	_build_hood()
	_build_rail()
	_build_shelf(def.shelf_a_x_m, def.shelf_a_height_cm, "A")
	_build_shelf(def.shelf_b_x_m, def.shelf_b_height_cm, "B")
	_build_pipe()
	_build_window()
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- What it is (tests) --------------------------------------------------------------------------------------

## The front of the wall's z, the nearest the background comes to the lane (everything is at this z or behind: the hood and the shelves stand on it).
func wall_front_z() -> float:
	return _wall_z


## The room's extent: x from, x to, floor y, ceiling y, wall z.
func room() -> Dictionary:
	return {"x0": _x0, "x1": _x1, "floor_y": _floor_y, "ceiling_y": _ceiling_y, "wall_z": _wall_z, "front_z": _depth * 0.5 + def.front_reach_m}


func piece_count() -> int:
	return _pieces


## The nearest the picture comes to the camera (the largest z of any of its meshes except the ceiling and the floor, which pass over and under the view).
func nearest_z() -> float:
	var nearest: float = -INF
	for node: Node in get_children():
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or mesh.has_meta("sealing"):
			continue
		nearest = maxf(nearest, (mesh.transform * mesh.get_aabb()).end.z) # (the picture stands at the origin: its children's own transforms are world ones)
	return nearest


func light() -> OmniLight3D:
	return _light


# --- Building ------------------------------------------------------------------------------------------------

func _material(color: Color, metallic: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func _piece(piece_name: String, mesh: Mesh, mat: Material, at: Vector3, sealing: bool = false) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = piece_name
	node.mesh = mesh
	node.material_override = mat
	node.layers = _layers
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if sealing:
		node.set_meta("sealing", true)
	add_child(node)
	node.position = at
	_pieces += 1
	return node


func _box(piece_name: String, size: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _piece(piece_name, mesh, mat, at)


func _cylinder(piece_name: String, top: float, bottom: float, height: float, mat: Material, at: Vector3, segments: int = 16) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return _piece(piece_name, mesh, mat, at)


func _ball(piece_name: String, radii: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var node: MeshInstance3D = _piece(piece_name, mesh, mat, at)
	node.scale = radii
	return node


## The tiles: a picture of 4 x 4 tiles with grout and each tile's own shade (made here from the data: no file, no lettering).
func _tile_texture() -> ImageTexture:
	var tiles: int = 4
	var px: int = 64
	var grout: int = maxi(int(round(def.grout_cm / def.tile_cm * float(px))), 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = def.tile_seed
	var img: Image = Image.create(px * tiles, px * tiles, true, Image.FORMAT_RGB8)
	for ty: int in tiles:
		for tx: int in tiles:
			var shade: float = 1.0 + rng.randf_range(-def.tile_variation, def.tile_variation)
			var colour: Color = Color(def.wall_color.r * shade, def.wall_color.g * shade, def.wall_color.b * shade, 1.0)
			for y: int in px:
				for x: int in px:
					var edge: bool = x < grout or y < grout
					img.set_pixel(tx * px + x, ty * px + y, def.grout_color if edge else colour)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_room() -> void:
	var width: float = _x1 - _x0
	var cx: float = (_x0 + _x1) * 0.5
	var height: float = _ceiling_y - _floor_y
	# The tiled wall.
	var wall_mat: StandardMaterial3D = _material(Color.WHITE, 0.0, 0.35)
	wall_mat.albedo_texture = _tile_texture()
	var tile_m: float = _cm(def.tile_cm)
	wall_mat.uv1_scale = Vector3(width / (tile_m * 4.0), height / (tile_m * 4.0), 1.0)
	wall_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var wall_mesh: QuadMesh = QuadMesh.new()
	wall_mesh.size = Vector2(width, height)
	_piece("TiledWall", wall_mesh, wall_mat, Vector3(cx, _floor_y + height * 0.5, _wall_z))
	# The floor and the ceiling reach from the wall to past the camera: no view ends in empty space.
	var reach: float = _depth * 0.5 + def.front_reach_m
	var run: float = reach - _wall_z
	var floor_mesh: QuadMesh = QuadMesh.new()
	floor_mesh.size = Vector2(width, run)
	var floor_node: MeshInstance3D = _piece("Floor", floor_mesh, _material(def.floor_color, 0.0, 0.5), Vector3(cx, _floor_y, _wall_z + run * 0.5), true)
	floor_node.rotation.x = -PI * 0.5
	var ceiling_node: MeshInstance3D = _piece("Ceiling", floor_mesh, _material(def.ceiling_color, 0.0, 0.9), Vector3(cx, _ceiling_y, _wall_z + run * 0.5), true)
	ceiling_node.rotation.x = PI * 0.5


func _build_counter() -> void:
	var size: Vector3 = Vector3(_cm(def.counter_cm.x), _cm(def.counter_cm.y), _cm(def.counter_cm.z))
	var cx: float = (_left + _right) * 0.5
	_box("BackCounter", size, _material(def.counter_color, 0.45, 0.45), Vector3(cx, _floor_y + size.y * 0.5, _wall_z + size.z * 0.5))
	# A steel worktop slab a little proud of it.
	_box("Worktop", Vector3(size.x, _cm(3.0), size.z + _cm(2.0)), _steel, Vector3(cx, _floor_y + size.y + _cm(1.5), _wall_z + (size.z + _cm(2.0)) * 0.5))


func _build_hood() -> void:
	var x: float = _left + def.hood_x_m
	var size: Vector3 = Vector3(_cm(def.hood_cm.x), _cm(def.hood_cm.y), _cm(def.hood_cm.z))
	var bottom: float = _floor_y + _cm(def.hood_bottom_cm)
	_box("Hood", size, _steel, Vector3(x, bottom + size.y * 0.5, _wall_z + size.z * 0.5))
	_box("HoodFilter", Vector3(size.x * 0.9, _cm(2.0), size.z * 0.85), _dark_steel, Vector3(x, bottom + _cm(0.5), _wall_z + size.z * 0.5))
	# The chimney up to the ceiling (a duct against the wall).
	var chimney: float = _cm(def.chimney_cm)
	var top: float = bottom + size.y
	_box("Chimney", Vector3(chimney, _ceiling_y - top, chimney), _steel, Vector3(x, (top + _ceiling_y) * 0.5, _wall_z + chimney * 0.5))
	_box("HoodLip", Vector3(size.x * 1.02, _cm(2.0), size.z * 1.02), _dark_steel, Vector3(x, bottom + size.y - _cm(1.0), _wall_z + size.z * 0.5))


func _build_rail() -> void:
	var x: float = _left + def.rail_x_m
	var length: float = _cm(def.rail_length_cm)
	var y: float = _floor_y + _cm(def.rail_height_cm)
	var z: float = _wall_z + _cm(7.0)
	var radius: float = _cm(def.rail_radius_cm)
	var rail: MeshInstance3D = _cylinder("Rail", radius, radius, length, _dark_steel, Vector3(x, y, z), 10)
	rail.rotation.z = PI * 0.5
	for side: float in [-1.0, 1.0]:
		_box("RailPost%d" % int(side + 1.0), Vector3(radius * 2.0, radius * 2.0, _cm(7.0)), _dark_steel, Vector3(x + side * length * 0.5, y, _wall_z + _cm(3.5)))
	var count: int = def.ladle_count + def.strainer_count
	var ladles_left: int = def.ladle_count
	var strainers_left: int = def.strainer_count
	for i: int in count:
		var hx: float = x + (float(i) + 0.5 - float(count) * 0.5) * (length / float(count))
		var ladle: bool = (i % 2 == 0 and ladles_left > 0) or strainers_left == 0
		if ladle:
			ladles_left -= 1
			_hang_ladle(i, hx, y, z)
		else:
			strainers_left -= 1
			_hang_strainer(i, hx, y, z)


func _hang_ladle(index: int, x: float, rail_y: float, z: float) -> void:
	var handle: float = _cm(def.ladle_cm.x)
	var bowl: float = _cm(def.ladle_cm.y) * 0.5
	var radius: float = _cm(0.7)
	_cylinder("LadleHandle_%d" % index, radius, radius, handle, _steel, Vector3(x, rail_y - handle * 0.5 - radius, z), 8)
	_ball("LadleBowl_%d" % index, Vector3(bowl, bowl * 0.8, bowl * 0.8), _steel, Vector3(x, rail_y - handle - bowl * 0.5, z))


func _hang_strainer(index: int, x: float, rail_y: float, z: float) -> void:
	var handle: float = _cm(def.strainer_cm.y)
	var bowl: float = _cm(def.strainer_cm.x) * 0.5
	var radius: float = _cm(0.8)
	_cylinder("StrainerHandle_%d" % index, radius, radius, handle, _dark_steel, Vector3(x, rail_y - handle * 0.5 - radius, z), 8)
	_ball("StrainerBowl_%d" % index, Vector3(bowl, bowl * 0.5, bowl * 0.5), _steel, Vector3(x, rail_y - handle - bowl * 0.25, z))
	_cylinder("StrainerMesh_%d" % index, bowl * 0.92, bowl * 0.92, _cm(0.6), _dark_steel, Vector3(x, rail_y - handle - bowl * 0.25, z + bowl * 0.2), 20).rotation.x = PI * 0.5


func _build_shelf(x_m: float, height_cm: float, tag: String) -> void:
	var x: float = _left + x_m
	var length: float = _cm(def.shelf_cm.x)
	var depth: float = _cm(def.shelf_cm.y)
	var thick: float = _cm(def.shelf_thickness_cm)
	var y: float = _floor_y + _cm(height_cm)
	var z: float = _wall_z + depth * 0.5
	_box("Shelf%s" % tag, Vector3(length, thick, depth), _dark_steel, Vector3(x, y - thick * 0.5, z))
	for side: float in [-1.0, 1.0]:
		_box("Bracket%s%d" % [tag, int(side + 1.0)], Vector3(_cm(2.0), _cm(12.0), depth * 0.8), _dark_steel, Vector3(x + side * length * 0.4, y - thick - _cm(6.0), z))
	# Two stacks of bowls (each bowl a steel cup, nested), then a pot with a lid and handles.
	var bowl_r: float = _cm(def.bowl_cm.x) * 0.5
	var bowl_h: float = _cm(def.bowl_cm.y)
	for stack: int in 2:
		var sx: float = x + (-0.36 + 0.2 * float(stack)) * length
		for i: int in def.bowl_stack:
			_cylinder("Bowl%s_%d_%d" % [tag, stack, i], bowl_r, bowl_r * 0.62, bowl_h, _steel, Vector3(sx, y + bowl_h * 0.5 + bowl_h * 0.45 * float(i), z), 20)
	var pot_r: float = _cm(def.pot_cm.x) * 0.5
	var pot_h: float = _cm(def.pot_cm.y)
	for pot: int in 2:
		var px: float = x + (0.14 + 0.22 * float(pot)) * length
		_cylinder("Pot%s_%d" % [tag, pot], pot_r, pot_r, pot_h, _steel, Vector3(px, y + pot_h * 0.5, z), 24)
		_cylinder("PotLid%s_%d" % [tag, pot], pot_r * 1.03, pot_r * 1.03, _cm(1.2), _dark_steel, Vector3(px, y + pot_h + _cm(0.6), z), 24)
		_ball("PotKnob%s_%d" % [tag, pot], Vector3.ONE * _cm(1.4), _dark_steel, Vector3(px, y + pot_h + _cm(1.6), z))
		for side: float in [-1.0, 1.0]:
			_box("PotHandle%s_%d_%d" % [tag, pot, int(side + 1.0)], Vector3(_cm(4.0), _cm(1.6), _cm(2.0)), _dark_steel, Vector3(px + side * (pot_r + _cm(1.8)), y + pot_h * 0.75, z))


func _build_pipe() -> void:
	var x: float = _left + def.pipe_x_m
	var radius: float = _cm(def.pipe_radius_cm)
	var mat: StandardMaterial3D = _material(def.pipe_color, 0.5, 0.5)
	var run_y: float = _floor_y + _cm(def.pipe_run_height_cm)
	var z: float = _wall_z + radius + _cm(3.0)
	_cylinder("PipeUp", radius, radius, run_y - _floor_y, mat, Vector3(x, (run_y + _floor_y) * 0.5, z), 12)
	var run: float = _cm(def.pipe_run_cm)
	var along: MeshInstance3D = _cylinder("PipeRun", radius, radius, run, mat, Vector3(x + run * 0.5, run_y, z), 12)
	along.rotation.z = PI * 0.5
	_ball("PipeElbow", Vector3.ONE * radius * 1.25, mat, Vector3(x, run_y, z))
	# The valve on the run: a body and a handle wheel.
	var vx: float = x + run * 0.3
	_box("ValveBody", Vector3(_cm(def.valve_cm.y), _cm(def.valve_cm.y) * 1.6, _cm(def.valve_cm.y)), mat, Vector3(vx, run_y, z))
	_box("ValveHandle", Vector3(_cm(def.valve_cm.x), _cm(def.valve_cm.y) * 0.5, _cm(def.valve_cm.z) * 0.5), _material(def.valve_color, 0.1, 0.6), Vector3(vx, run_y + _cm(def.valve_cm.y) * 1.2, z))


func _build_window() -> void:
	var x: float = _left + def.window_x_m
	var size: Vector2 = Vector2(_cm(def.window_cm.x), _cm(def.window_cm.y))
	var sill: float = _floor_y + _cm(def.window_sill_cm.x)
	var cy: float = sill + size.y * 0.5
	var frame_w: float = _cm(4.0)
	var z: float = _wall_z + _cm(1.0)
	var frame: StandardMaterial3D = _material(def.frame_color, 0.0, 0.7)
	_box("FrameTop", Vector3(size.x + frame_w * 2.0, frame_w, _cm(3.0)), frame, Vector3(x, sill + size.y + frame_w * 0.5, z))
	_box("FrameBottom", Vector3(size.x + frame_w * 2.0, frame_w, _cm(5.0)), frame, Vector3(x, sill - frame_w * 0.5, z + _cm(1.0)))
	for side: float in [-1.0, 1.0]:
		_box("FrameSide%d" % int(side + 1.0), Vector3(frame_w, size.y, _cm(3.0)), frame, Vector3(x + side * (size.x + frame_w) * 0.5, cy, z))
	_box("FrameMullion", Vector3(frame_w * 0.5, size.y, _cm(2.0)), frame, Vector3(x, cy, z + _cm(0.5)))
	# The pane: frosted with steam, so it glows a little.
	var pane_mat: StandardMaterial3D = _material(def.pane_color, 0.0, 0.2)
	pane_mat.emission_enabled = true
	pane_mat.emission = def.pane_color
	pane_mat.emission_energy_multiplier = def.pane_glow
	var pane: QuadMesh = QuadMesh.new()
	pane.size = size
	_piece("Pane", pane, pane_mat, Vector3(x, cy, z + _cm(0.3)))
	_light = OmniLight3D.new()
	_light.name = "WindowLight"
	_light.light_color = def.light_color
	_light.light_energy = def.light_energy
	_light.omni_range = def.light_range_m
	_light.shadow_enabled = false
	_light.light_cull_mask = 1 << (def.light_layer - 1)
	add_child(_light)
	_light.position = Vector3(x, cy, _wall_z + _cm(40.0))
