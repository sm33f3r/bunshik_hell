extends Node3D
## The manager's office loft (ManagerLoftDef; task 3c-iii-a2-1): the picture of the room that stands on the layout's loft platform. A dim,
## cluttered office (its own back wall, invoices, binders, a calendar, a fax machine; no text), his desk, and behind a folding screen an
## empty sofa. Since a2-7 the desk shakes: every 2, 3 or 4 s (the data's list, one picked at random each time, seeded per life), while he is
## in the loft, its pieces jiggle a little and a burst of translucent creamy drops spatters around him (LoftSplat): they land within a radius of him
## on the surface he stands on and lie there slippery (like the 시금치 patch) and fade; never in the hole, the passage, under the cup or on the 찜기.
## Nothing here is a collider or standable (the platforms of the loft are the layout's), nothing hurts him and nothing makes a sound.
## Every piece stands behind the character lane (LaneRules checks it, with the node out of the "hazards" group); the splats lie in the lane
## like the rat's sauce does (the node is in "hazards").
## The node's origin is the left end of the loft floor's top; it is a spawn of its section, built anew each life (so the splats go with a death).
## `clock` is its time; everything stands still while the node is switched off or the game is paused.

const DefScript := preload("res://hazards/manager_loft_def.gd")
const PieceDefScript := preload("res://hazards/manager_loft_piece_def.gd")
const SplatScript := preload("res://hazards/loft_splat.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")

const INTERVAL_KEY: String = "loft_shake_interval"
const SPLAT_KEY: String = "loft_shake_splat"
## A keep-out only counts on the surface it stands on: its top is this close (m) to the surface's.
const KEEPOUT_TOP_TOLERANCE_M: float = 0.1

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
## Seconds the loft has run (it stands still while the node is switched off or the game is paused).
var clock: float = 0.0
var lane_depth_m: float = 0.0
## Tests: him, instead of the node of the group "player".
var target: Node3D = null
## Tests and the section: more places a splat may not land: {"x0", "x1" (world metres), "top" (the surface's top)}.
var keepouts: Array[Dictionary] = []

## The shake: seconds since the last one started (-1 = none running), how many events have fired, and the intervals picked so far.
var shake_t: float = -1.0
var events: int = 0
var intervals: Array[float] = []
var splats: Array[SplatScript] = []

var _built: bool = false
var _desk: Node3D
## id -> the node of a piece (its mesh).
var _nodes: Dictionary = {}
var _glow: MeshInstance3D
## The surfaces of the loft he can be on: {"id", "left", "right", "top"} (world metres).
var _surfaces: Array[Dictionary] = []
var _steamer: Node3D = null
var _desk_top: float = 0.0
## The desk top's own pictures (the layout's meshes): {"mesh", "x"} at rest.
var _desk_meshes: Array[Dictionary] = []
var _rng_interval: RandomNumberGenerator = RandomNumberGenerator.new()
var _rng_splat: RandomNumberGenerator = RandomNumberGenerator.new()
var _until_event: float = 0.0


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("manager_loft")


func _exit_tree() -> void:
	_rest_desk()


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out: put on the loft platform's top, then built.
func bind_section(builder: Node, section_id: String, life: int) -> void:
	if def == null:
		return
	var loft: Object = builder.call("platform", def.loft_platform_id)
	if loft == null:
		push_warning("manager loft: no platform '%s'" % def.loft_platform_id)
		return
	setup(float(loft.get("left")), float(loft.get("top")), float(builder.get("depth_m")))
	var list: Array[Dictionary] = []
	for id: String in def.splat_surface_ids:
		var p: Object = builder.call("platform", id)
		if p != null:
			list.append({"id": id, "left": float(p.get("left")), "right": float(p.get("right")), "top": float(p.get("top"))})
	var desk: Object = builder.call("platform", def.desk_platform_id)
	_desk_top = float(desk.get("top")) if desk != null else 0.0
	var bodies: Dictionary = builder.get("platform_nodes")
	var desk_body: Node3D = bodies.get(def.desk_platform_id) as Node3D
	_desk_meshes.clear()
	if desk_body != null:
		for child: Node in desk_body.get_children():
			if child is MeshInstance3D:
				_desk_meshes.append({"mesh": child, "x": (child as MeshInstance3D).position.x})
	var steamers: Dictionary = builder.get("jjigi_nodes")
	_steamer = steamers.get(def.steamer_id) as Node3D
	start_run(list, int(builder.call("run_seed")), life)


## The surfaces he may be on and the run's seed and the life: the shake's timeline and the splats' places are made from them.
func start_run(surfaces: Array[Dictionary], run_seed: int, life: int) -> void:
	_surfaces = surfaces
	_rng_interval.seed = SpawnPickScript.mix(run_seed, INTERVAL_KEY, life)
	_rng_splat.seed = SpawnPickScript.mix(run_seed, SPLAT_KEY, life)
	intervals.clear()
	_until_event = _pick_interval()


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
	_desk = Node3D.new()
	_desk.name = "Desk"
	add_child(_desk)
	for piece: PieceDefScript in def.pieces:
		_build_piece(piece)
	_build_glow()
	if _surfaces.is_empty():
		start_run([] as Array[Dictionary], 1, 1)


## Everything is on or off: off, the desk, the drops and the splats stand still.
func set_enabled(on: bool) -> void:
	enabled = on
	for splat: SplatScript in splats:
		if is_instance_valid(splat):
			splat.set_enabled(on)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not _built or not enabled:
		return
	clock += delta
	_step_shake(delta)
	_step_splats(delta)
	_step_events(delta)
	_apply_slip()


# --- The shake --------------------------------------------------------------------------------------------------

func _pick_interval() -> float:
	if def == null or def.shake_intervals_s.is_empty():
		return 3.0
	var gap: float = def.shake_intervals_s[_rng_interval.randi() % def.shake_intervals_s.size()]
	intervals.append(gap)
	return gap


func _him() -> Node3D:
	if target != null and is_instance_valid(target):
		return target
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _feet_y(him: Node3D) -> float:
	var half: Variant = him.get("body_half_height")
	return _pos(him).y - (float(half) if half != null else 0.32)


## The highest surface of the loft under his feet (his x within it, its top no more than the tolerance over his feet and no further under them
## than the window); empty when he is not in the loft (outside it, over the hole, in the crawl passage, dead or under the floor).
func surface_of(x: float, feet_y: float) -> Dictionary:
	var best: Dictionary = {}
	for surface: Dictionary in _surfaces:
		if x < float(surface["left"]) or x > float(surface["right"]):
			continue
		var gap: float = feet_y - float(surface["top"])
		if gap < -def.splat_surface_tolerance_m or gap > def.splat_feet_window_m:
			continue
		if best.is_empty() or float(surface["top"]) > float(best["top"]):
			best = surface
	return best


func _in_loft_surface() -> Dictionary:
	var him: Node3D = _him()
	if him == null or not is_instance_valid(him):
		return {}
	if him.has_method("state_name") and str(him.call("state_name")) == "dead":
		return {}
	return surface_of(_pos(him).x, _feet_y(him))


## Time runs for the next event only while he is in the loft; then the desk shakes and the drops fall around him.
func _step_events(delta: float) -> void:
	var surface: Dictionary = _in_loft_surface()
	if surface.is_empty():
		return
	_until_event -= delta
	if _until_event > 0.0:
		return
	_until_event += _pick_interval()
	events += 1
	shake_t = 0.0
	burst(surface, _pos(_him()).x)


func _step_shake(delta: float) -> void:
	if shake_t < 0.0:
		return
	shake_t += delta
	if shake_t >= def.shake_duration_s:
		shake_t = -1.0
	_apply_shake()


## How far the desk has slid (real cm) `t` seconds into a shake: a wobble that dies away.
func shake_offset_cm(t: float) -> float:
	if t < 0.0 or t >= def.shake_duration_s:
		return 0.0
	return def.shake_amp_cm * sin(TAU * def.shake_hz * t) * (1.0 - t / def.shake_duration_s)


## The desk's pieces and its top's picture at the offset the shake gives now. (The desk top's collider and the 찜기 on it stand still.)
func _apply_shake() -> void:
	var x: float = _cm(shake_offset_cm(shake_t))
	_desk.position.x = x
	for item: Dictionary in _desk_meshes:
		var mesh: MeshInstance3D = item["mesh"] as MeshInstance3D
		if is_instance_valid(mesh):
			mesh.position.x = float(item["x"]) + x


func _rest_desk() -> void:
	for item: Dictionary in _desk_meshes:
		var mesh: MeshInstance3D = item["mesh"] as MeshInstance3D
		if is_instance_valid(mesh):
			mesh.position.x = float(item["x"])
	if _desk != null and is_instance_valid(_desk):
		_desk.position.x = 0.0


## How far the desk is from its place now (metres, x), for tests.
func shake_offset_m() -> float:
	return _desk.position.x if _desk != null else 0.0


# --- The splatter -----------------------------------------------------------------------------------------------

## Places where a burst around x on `surface` may drop: {"x", "z", "width", "depth"} (world x, the lane's z, metres): inside the radius and the
## surface's ends, out of every keep-out. Fewer than the drops when there was no room.
func splat_spots(surface: Dictionary, around_x: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var drops: int = _rng_splat.randi_range(def.splat_drops_min, def.splat_drops_max)
	var blocked: Array[Dictionary] = _keepouts_on(float(surface["top"]))
	var margin: float = _cm(def.splat_edge_margin_cm)
	for i: int in drops:
		var width: float = _rng_splat.randf_range(def.splat_width_cm_min, def.splat_width_cm_max) * m_per_cm
		var depth: float = width * _rng_splat.randf_range(0.5, 0.9)
		var z: float = _rng_splat.randf_range(-0.25, 0.25) * lane_depth_m
		var lo: float = maxf(around_x - _cm(def.splat_radius_cm), float(surface["left"]) + margin + width * 0.5)
		var hi: float = minf(around_x + _cm(def.splat_radius_cm), float(surface["right"]) - margin - width * 0.5)
		if hi < lo:
			continue
		for attempt: int in 6:
			var x: float = _rng_splat.randf_range(lo, hi)
			if _clear_of(x, width * 0.5, blocked):
				out.append({"x": x, "z": z, "width": width, "depth": depth})
				break
	return out


func _clear_of(x: float, half: float, blocked: Array[Dictionary]) -> bool:
	var keep: float = _cm(def.splat_keepout_margin_cm)
	for b: Dictionary in blocked:
		if x + half + keep > float(b["x0"]) and x - half - keep < float(b["x1"]):
			return false
	return true


## The places a splat may not land on a surface with this top: the 찜기 on the desk, a cup on the floor, the passage's lip, and the tests'.
func _keepouts_on(top: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Dictionary in keepouts:
		if absf(float(k["top"]) - top) <= KEEPOUT_TOP_TOLERANCE_M:
			out.append(k)
	if _steamer != null and is_instance_valid(_steamer) and absf(_desk_top - top) <= KEEPOUT_TOP_TOLERANCE_M:
		var x: float = _pos(_steamer).x
		var half: float = 0.0
		var steamer_def: Variant = _steamer.get("def")
		if steamer_def != null:
			half = float(steamer_def.call("widest_cm")) * m_per_cm * 0.5
		if _steamer.has_method("lid_span"):
			var span: Vector2 = _steamer.call("lid_span")
			x = (span.x + span.y) * 0.5
			half = maxf(half, (span.y - span.x) * 0.5)
		out.append({"x0": x - half, "x1": x + half, "top": top})
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("hiding_cups"):
			var cup: Node3D = node as Node3D
			var cup_def: Variant = cup.get("def") if cup != null else null
			if cup == null or cup_def == null or absf(cup.global_position.y - top) > KEEPOUT_TOP_TOLERANCE_M:
				continue
			var cup_half: float = float(cup_def.get("rim_width_cm")) * m_per_cm * 0.5
			out.append({"x0": cup.global_position.x - cup_half, "x1": cup.global_position.x + cup_half, "top": top})
		for node: Node in get_tree().get_nodes_in_group("crawl_passages"):
			if absf(float(node.get("lip_top")) - top) <= KEEPOUT_TOP_TOLERANCE_M:
				out.append({"x0": float(node.get("lip_left")), "x1": float(node.get("lip_right")), "top": top})
	return out


## A burst around `around_x` on `surface` (a dictionary of surface_of): the drops fall and the oldest splats make room.
func burst(surface: Dictionary, around_x: float) -> Array[SplatScript]:
	var made: Array[SplatScript] = []
	for spot: Dictionary in splat_spots(surface, around_x):
		var splat: SplatScript = SplatScript.new()
		splat.name = "Splat%d" % (events * 100 + made.size())
		add_child(splat)
		splat.setup(def, Vector3(float(spot["x"]) - _pos(self).x, float(surface["top"]) - _pos(self).y, float(spot["z"])), float(spot["x"]),
			float(surface["top"]), float(spot["width"]), float(spot["depth"]), m_per_cm)
		splat.set_enabled(enabled)
		splats.append(splat)
		made.append(splat)
	_make_room()
	return made


## Over the cap, the oldest splat fades out first.
func _make_room() -> void:
	var solid: Array[SplatScript] = []
	for splat: SplatScript in splats:
		if splat.landed and not splat.is_evicting():
			solid.append(splat)
	var over: int = splats.size() - evicting_count() - def.splat_cap
	for splat: SplatScript in solid:
		if over <= 0:
			break
		splat.evict()
		over -= 1


func evicting_count() -> int:
	var n: int = 0
	for splat: SplatScript in splats:
		if splat.is_evicting():
			n += 1
	return n


## The splats that count against the cap (not already on their way out).
func solid_count() -> int:
	return splats.size() - evicting_count()


func _step_splats(delta: float) -> void:
	var keep: Array[SplatScript] = []
	for splat: SplatScript in splats:
		if not is_instance_valid(splat):
			continue
		splat.step(delta)
		if splat.is_gone():
			if splat.is_inside_tree():
				splat.queue_free()
			else:
				splat.free()
		else:
			keep.append(splat)
	splats = keep


## While he stands on a slippery splat his ground is slippery (the same `apply_slip` the 시금치 patch uses).
func _apply_slip() -> void:
	if not def.splat_slippery or splats.is_empty():
		return
	var him: Node3D = _him()
	if him == null or not is_instance_valid(him) or not him.has_method("apply_slip"):
		return
	var at: Vector3 = _pos(him)
	var feet: float = _feet_y(him)
	for splat: SplatScript in splats:
		if splat.slippery_at(at.x, feet, _cm(def.splat_slip_reach_cm), def.splat_surface_tolerance_m):
			him.call("apply_slip", def.splat_slip_linger_s)
			return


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
	var parent: Node3D = _desk if piece.shakes else self
	var at: Vector3 = _at(piece.pos_cm)
	var basis: Basis = Basis(Vector3.UP, deg_to_rad(piece.yaw_deg)) * Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(piece.roll_deg))
	var size: Vector3 = piece.size_cm * m_per_cm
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
