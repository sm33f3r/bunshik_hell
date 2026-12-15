extends Node3D
## The manager's office loft (ManagerLoftDef; task 3c-iii-a2-1): the picture of the room that stands on the layout's loft platform. A dim,
## cluttered office (its own back wall, invoices, binders, a calendar, a fax machine; no text), his desk, and behind a folding screen a
## sofa with the manager and an employee: whole bodies exist behind the screen, but only their legs and feet stick out past its end. The
## sofa and the two on it rock slowly (the amplitude and the period are data), their legs swinging a little behind.
## Nothing here is a collider or standable (the platforms of the loft are the layout's), nothing hurts him and nothing makes a sound.
## Every piece stands behind the character lane (LaneRules checks it, with the node out of the "hazards" group).
## The node's origin is the left end of the loft floor's top; it is a spawn of its section, built anew each life. `clock` is its time.

const DefScript := preload("res://hazards/manager_loft_def.gd")
const PieceDefScript := preload("res://hazards/manager_loft_piece_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
## Seconds the rocking has run (it stands still while the node is switched off or the game is paused).
var clock: float = 0.0
var lane_depth_m: float = 0.0

var _built: bool = false
var _rock: Node3D
## id -> the node of a piece (its mesh, or its pivot when it swings).
var _nodes: Dictionary = {}
## Each swinging piece: {"pivot": Node3D, "deg": float}.
var _swingers: Array[Dictionary] = []
var _glow: MeshInstance3D


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("manager_loft")


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out: put on the loft platform's top, then built.
func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	if def == null:
		return
	var loft: Object = builder.call("platform", def.loft_platform_id)
	if loft == null:
		push_warning("manager loft: no platform '%s'" % def.loft_platform_id)
		return
	setup(float(loft.get("left")), float(loft.get("top")), float(builder.get("depth_m")))


## Builds the picture with the loft floor's left end at x and its top at y. Tests call it without a scene.
func setup(left_x: float, floor_y: float, p_lane_depth_m: float) -> void:
	if _built or def == null:
		return
	_built = true
	m_per_cm = _scale()
	lane_depth_m = p_lane_depth_m
	if is_inside_tree():
		global_position = Vector3(left_x, floor_y, 0.0)
	else:
		position = Vector3(left_x, floor_y, 0.0)
	_rock = Node3D.new()
	_rock.name = "Rock"
	add_child(_rock)
	for piece: PieceDefScript in def.pieces:
		_build_piece(piece)
	_build_glow()
	apply_at(0.0)


## Everything is on or off: off, the rocking stands still.
func set_enabled(on: bool) -> void:
	enabled = on


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not _built or not enabled:
		return
	clock += delta
	apply_at(clock)


## Puts the rocking at time `t`: the sofa and the two on it slid and raised, the legs swung.
func apply_at(t: float) -> void:
	if not _built:
		return
	_rock.position = Vector3(_cm(def.rock_x_cm(t)), _cm(def.rock_y_cm(t)), 0.0)
	var swing: float = def.rock_phase(t, def.leg_lag_s)
	for item: Dictionary in _swingers:
		(item["pivot"] as Node3D).rotation.z = deg_to_rad(float(item["deg"])) * swing


## Where the rocking has moved things now: x and y (metres) of the rocking group.
func rock_offset() -> Vector2:
	if _rock == null:
		return Vector2.ZERO
	return Vector2(_rock.position.x, _rock.position.y)


## The node of a piece by id (null if none).
func piece_node(id: String) -> Node3D:
	return _nodes.get(id) as Node3D


## A piece's box in the node's own space (the loft floor's left end as 0; metres, y up, z the lane's z: negative is behind).
func piece_box(id: String) -> AABB:
	var node: Node3D = piece_node(id)
	if node == null:
		return AABB()
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh == null:
		mesh = node.get_child(0) as MeshInstance3D
	if mesh == null:
		return AABB()
	var xf: Transform3D = _local_transform(mesh)
	return xf * mesh.get_aabb()


## The transform of a node relative to this one (they need not be in the tree).
func _local_transform(node: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != self:
		var three: Node3D = at as Node3D
		if three != null:
			xf = three.transform * xf
		at = at.get_parent()
	return xf


func _build_piece(piece: PieceDefScript) -> void:
	var parent: Node3D = _rock if piece.rocks else self
	var at: Vector3 = _at(piece.pos_cm)
	var basis: Basis = Basis(Vector3.UP, deg_to_rad(piece.yaw_deg)) * Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(piece.roll_deg))
	var size: Vector3 = piece.size_cm * m_per_cm
	if absf(piece.swing_deg) > 0.001:
		var pivot: Node3D = Node3D.new()
		pivot.name = "Pivot_%s" % piece.id
		pivot.position = _at(piece.pivot_cm)
		parent.add_child(pivot)
		var swing_mesh: MeshInstance3D = SetScript.add_mesh(pivot, "Mesh_%s" % piece.id, SetScript.box_mesh(size), piece.color, at - pivot.position)
		swing_mesh.basis = basis
		_swingers.append({"pivot": pivot, "deg": piece.swing_deg})
		_nodes[piece.id] = pivot
		return
	var mesh: MeshInstance3D = SetScript.add_mesh(parent, "Piece_%s" % piece.id, SetScript.box_mesh(size), piece.color, at)
	mesh.basis = basis
	_nodes[piece.id] = mesh


## A point of the loft in real cm (x along the loft floor, y over it, z behind the lane's back edge) as a position of this node.
func _at(cm: Vector3) -> Vector3:
	return Vector3(_cm(cm.x), _cm(cm.y), -(lane_depth_m * 0.5 + _cm(cm.z)))


## The steam's glow on the back wall: a soft warm patch, strongest around the 찜기's lid and still faintly there at the floor, so it is
## seen from the shelf below long before the desk is. Additive and unshaded: a light, not a thing.
func _build_glow() -> void:
	if def.glow_alpha_peak <= 0.0 and def.glow_alpha_bottom <= 0.0:
		return
	var columns: Array[float] = [-0.5, -0.3, -0.1, 0.1, 0.3, 0.5]
	var rows: Array[float] = [-def.glow_below_cm, 0.0, def.glow_peak_cm * 0.5, def.glow_peak_cm, (def.glow_peak_cm + def.glow_height_cm) * 0.5, def.glow_height_cm]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for r: float in rows:
		var line: Array = []
		for c: float in columns:
			var across: float = 1.0 - absf(c) * 2.0 * 0.9
			var rise: float
			if r < 0.0:
				rise = lerpf(0.0, def.glow_alpha_bottom, 1.0 + r / maxf(def.glow_below_cm, 0.01))
			elif r <= def.glow_peak_cm:
				rise = lerpf(def.glow_alpha_bottom, def.glow_alpha_peak, r / maxf(def.glow_peak_cm, 0.01))
			else:
				rise = lerpf(def.glow_alpha_peak, 0.0, (r - def.glow_peak_cm) / maxf(def.glow_height_cm - def.glow_peak_cm, 0.01))
			var color: Color = def.glow_color
			color.a = maxf(rise * across, 0.0)
			line.append({"pos": Vector3(_cm(def.glow_width_cm * c), _cm(r), 0.0), "color": color})
		grid.append(line)
	for i: int in rows.size() - 1:
		for j: int in columns.size() - 1:
			var quad: Array = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				tool.set_color(quad[k]["color"])
				tool.add_vertex(quad[k]["pos"])
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow = MeshInstance3D.new()
	_glow.name = "SteamGlow"
	_glow.mesh = tool.commit()
	_glow.material_override = mat
	_glow.position = _at(Vector3(def.glow_x_cm, 0.0, def.glow_z_cm))
	add_child(_glow)
