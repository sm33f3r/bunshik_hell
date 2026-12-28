extends Node3D
## The cheese that the manager's bag drops on the boss (task 3d-4b; data: CheeseOrderDef "The shreds of mozzarella", "The melt"). Shredded mozzarella: several hundred thin, slightly curled strips (real 3 to 5 cm long,
## 0.3 cm wide 🔍), pale ivory-yellow, one MultiMesh, lying on the mass in a pile; they fall in while the bag shakes (`set_cover`, 0..1) and stay visible as shreds. ONE melt value (`set_melt`, 0 = shreds, 1 = melted;
## BossStandIn.cheese_melt holds it and other code may set it) turns them into one smooth, glossy, uneven skin: the strips slide down, widen, flatten and sink into it, the skin rises out of the mass with a lobed
## lower edge, drips and thin stretchy strings hang from it and a few spots are browned. It is a picture only (no collider); the melt is driven by whoever calls `set_melt` (the stand-in does it in
## physics ticks, so it holds with the game). Built in the stand-in's body frame from the mass's lumps (`surfaces`: {"c", "r"}) and what it keeps clear of (`blockers`: the mouth and the eyes, each {"rect": Rect2 in x and y, "z": where it stands}; a point of the cheese is clear of one when it is behind it by more than `clear_depth_cm`, like the lump inside the head).

const DefScript := preload("res://hazards/cheese_order_def.gd")

var def: DefScript

var _m: float = 0.1745
var _cover: float = 0.0
var _melt: float = 0.0
var _fall_u: float = 0.2
var _alpha: float = 1.0
var _multi: MultiMesh = null
var _multi_node: MultiMeshInstance3D = null
var _shred_mat: StandardMaterial3D = null
var _skin_mat: StandardMaterial3D = null
var _brown_mat: StandardMaterial3D = null
var _origin: PackedVector3Array = PackedVector3Array()
var _axes: Array[Basis] = []
var _size: PackedVector3Array = PackedVector3Array() # (width, length, curl) in game metres
var _land: PackedFloat32Array = PackedFloat32Array()
var _drift: PackedFloat32Array = PackedFloat32Array()
var _slide: PackedVector3Array = PackedVector3Array()
var _tint: Array[Color] = []
var _skins: Array[Dictionary] = [] # {"node", "r"}
var _drips: Array[Dictionary] = [] # {"pivot", "mesh", "length", "from"}
var _strings: Array[Dictionary] = [] # {"pivot", "mesh", "length", "from"}
var _spots: Array[Dictionary] = [] # {"node", "scale"}
var _falling: int = 0
## What the strips look like now (the same as the MultiMesh holds; kept here because the headless renderer does not hold them, and so tests can read them).
var _xforms: Array[Transform3D] = []
var _colors: Array[Color] = []


func _cm(cm: float) -> float:
	return cm * _m


static func _smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


# --- Building --------------------------------------------------------------------------------------------------

## Builds everything for `order` on the mass's lumps. `fall_u` is how much of the pour one strip's fall takes (0..1).
func build(order: DefScript, surfaces: Array[Dictionary], blockers: Array[Dictionary], scale_m_per_cm: float, fall_u: float) -> void:
	def = order
	_m = scale_m_per_cm
	_fall_u = clampf(fall_u, 0.01, 0.99)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = def.shred_seed
	_build_shreds(surfaces, blockers, rng)
	rng.seed = def.topping_seed
	_build_skin(surfaces, blockers, rng)
	_apply_alpha()
	set_cover(0.0)
	set_melt(0.0)


## A thin curled ribbon one unit long along y, one wide along x, its curl along z (scaled by the instance): three vertices across and eight along, pointed at the ends.
static func ribbon_mesh() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: int = 8
	var rows: Array[Array] = []
	for k: int in along + 1:
		var t: float = float(k) / float(along)
		var width: float = 0.3 + 0.7 * sin(t * PI)
		var bend: float = 0.5 * sin(t * PI * 1.7 + 0.4)
		var row: Array = []
		for c: int in 3:
			var x: float = (float(c) - 1.0) * 0.5 * width
			row.append(Vector3(x, t - 0.5, bend + 0.45 * (1.0 - 4.0 * x * x) * 0.5))
		rows.append(row)
	for k: int in along:
		for c: int in 2:
			var a: Vector3 = rows[k][c]
			var b: Vector3 = rows[k][c + 1]
			var d: Vector3 = rows[k + 1][c]
			var e: Vector3 = rows[k + 1][c + 1]
			for v: Vector3 in [a, d, b, b, d, e]:
				tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


func _material(color: Color, rough: float, spec: float = 0.5) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic_specular = spec
	return mat


func _build_shreds(surfaces: Array[Dictionary], blockers: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	_shred_mat = _material(Color.WHITE, 0.55, 0.4)
	_shred_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shred_mat.vertex_color_use_as_albedo = true
	_multi = MultiMesh.new()
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.use_colors = true
	_multi.mesh = ribbon_mesh()
	_multi.instance_count = def.shred_count
	_multi.custom_aabb = AABB(Vector3(-60.0, -40.0, -30.0), Vector3(120.0, 120.0, 60.0))
	_multi_node = MultiMeshInstance3D.new()
	_multi_node.name = "Shreds"
	_multi_node.multimesh = _multi
	_multi_node.material_override = _shred_mat
	_multi_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_multi_node.set_meta("kind", "cheese_shreds")
	add_child(_multi_node)
	for i: int in def.shred_count:
		var surface: Dictionary = surfaces[0] if (surfaces.size() == 1 or rng.randf() < 0.7) else surfaces[1]
		var c: Vector3 = surface["c"]
		var r: Vector3 = surface["r"]
		var p: Vector3 = Vector3.ZERO
		var n: Vector3 = Vector3.UP
		for attempt: int in 40:
			var lon: float = rng.randf_range(-1.3, 1.3)
			var lat: float = rng.randf_range(0.35, PI * 0.5 - 0.04)
			p = c + Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
			n = Vector3(sin(lon) * cos(lat) / r.x, sin(lat) / r.y, cos(lon) * cos(lat) / r.z).normalized()
			if not _blocked(p, blockers):
				break
		var axis: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		axis = axis - n * axis.dot(n)
		if axis.length() < 0.01:
			axis = n.cross(Vector3.RIGHT)
		axis = axis.normalized()
		var tilt: float = deg_to_rad(rng.randf_range(-def.shred_tilt_deg, def.shred_tilt_deg))
		var y_axis: Vector3 = (axis * cos(tilt) + n * sin(tilt)).normalized()
		var z_axis: Vector3 = (n - y_axis * n.dot(y_axis)).normalized().rotated(y_axis, deg_to_rad(rng.randf_range(-40.0, 40.0)))
		var x_axis: Vector3 = y_axis.cross(z_axis).normalized()
		_axes.append(Basis(x_axis, y_axis, z_axis))
		var length: float = _cm(rng.randf_range(def.shred_length_cm_min, def.shred_length_cm_max))
		_size.append(Vector3(_cm(def.shred_width_cm), length, _cm(def.shred_curl_cm)))
		_origin.append(p + n * _cm(rng.randf_range(0.15, 1.0) * def.shred_pile_cm))
		_land.append(_fall_u + (1.0 - _fall_u) * rng.randf())
		_drift.append(rng.randf_range(-1.0, 1.0))
		var down: Vector3 = Vector3.DOWN - n * Vector3.DOWN.dot(n)
		down = down.normalized() if down.length() > 0.01 else x_axis
		_slide.append(down * _cm(def.melt_sag_cm) * rng.randf_range(0.5, 1.3))
		var shade: float = 1.0 + rng.randf_range(-def.shred_color_var, def.shred_color_var)
		_tint.append(Color(def.shred_color.r * shade, def.shred_color.g * shade, def.shred_color.b * shade, 1.0))


# --- The pour and the melt -------------------------------------------------------------------------------------

## How much of the bag has been poured (0 = none, 1 = all of it): the strips fall in turn and land on the mass.
func set_cover(u: float) -> void:
	_cover = clampf(u, 0.0, 1.0)
	_update_shreds()


func cover() -> float:
	return _cover


## The melt: 0 = shreds, 1 = one smooth glossy skin with drips and strings.
func set_melt(u: float) -> void:
	_melt = clampf(u, 0.0, 1.0)
	_update_shreds()
	_update_skin()


func melt() -> float:
	return _melt


## The strips in the air now (spawned, not yet landed).
func falling_count() -> int:
	return _falling


func shred_count() -> int:
	return _land.size()


func shreds() -> MultiMeshInstance3D:
	return _multi_node


func multimesh() -> MultiMesh:
	return _multi


## One strip's real size in cm before it melts: x its length, y its width.
func shred_real_cm(index: int) -> Vector2:
	return Vector2(_size[index].y / _m, _size[index].x / _m)


## One strip's transform now (in the stand-in's body frame) and its colour.
func shred_transform(index: int) -> Transform3D:
	return _xforms[index]


func shred_color_of(index: int) -> Color:
	return _colors[index]


func skins() -> Array[Dictionary]:
	return _skins


func drips() -> Array[Dictionary]:
	return _drips


func strings() -> Array[Dictionary]:
	return _strings


func spots() -> Array[Dictionary]:
	return _spots


func _update_shreds() -> void:
	if _multi == null:
		return
	_multi_node.visible = _cover > 0.0
	var e: float = _smooth(_melt)
	var gone: float = 1.0 - _smooth((_melt - def.shreds_gone_from) / maxf(1.0 - def.shreds_gone_from, 0.01))
	var widen: float = 1.0 + (def.melt_widen - 1.0) * e
	var flat: float = 1.0 - def.melt_flatten * e
	var stretch: float = 1.0 + 0.3 * e
	_falling = 0
	if _xforms.size() != _land.size():
		_xforms.resize(_land.size())
		_colors.resize(_land.size())
	for i: int in _land.size():
		var off: float = clampf((_land[i] - _cover) / _fall_u, 0.0, 1.0)
		var size: Vector3 = _size[i]
		var at: Vector3 = _origin[i] + _slide[i] * e
		var scale_now: float = gone
		if off >= 1.0 or _cover <= 0.0:
			scale_now = 0.0 # (not dropped yet)
		elif off > 0.0:
			_falling += 1
			at += Vector3(_drift[i] * off * 1.2, def.shred_fall_m * off, 0.0)
		var b: Basis = _axes[i]
		var scaled: Basis = Basis(b.x * size.x * widen * scale_now, b.y * size.y * stretch * scale_now, b.z * size.z * flat * scale_now)
		var xform: Transform3D = Transform3D(scaled, at)
		var tint: Color = _tint[i].lerp(def.cheese_skin_color, e * 0.6)
		_xforms[i] = xform
		_colors[i] = tint
		_multi.set_instance_transform(i, xform)
		_multi.set_instance_color(i, tint)


# --- The skin, the drips, the strings and the spots ------------------------------------------------------------

func _build_skin(surfaces: Array[Dictionary], blockers: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	_skin_mat = _material(def.cheese_skin_color, def.skin_roughness_melted, 0.8)
	_skin_mat.clearcoat_enabled = true
	_skin_mat.clearcoat = 0.7
	_skin_mat.clearcoat_roughness = 0.1
	_brown_mat = _material(def.brown_color, 0.4, 0.5)
	var phase: float = rng.randf() * TAU
	var edges: Array[PackedFloat32Array] = []
	var lon_max: float = 1.5
	var cols: int = 56
	for index: int in surfaces.size():
		var surface: Dictionary = surfaces[index]
		var c: Vector3 = surface["c"]
		var r: Vector3 = surface["r"]
		var edge: PackedFloat32Array = PackedFloat32Array()
		for col: int in cols + 1:
			var lon: float = lerpf(-lon_max, lon_max, float(col) / float(cols))
			var lobe: float = pow(0.5 + 0.5 * sin(lon * float(def.skin_lobes) + phase + float(index) * 1.7), 1.6)
			var wanted: float = deg_to_rad(def.skin_min_lat_deg + def.skin_lobe_deg * (1.0 - lobe))
			var lat: float = PI * 0.5
			while lat > wanted:
				lat -= 0.01
				var p: Vector3 = c + Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
				if _blocked(p, blockers):
					lat += 0.01
					break
			edge.append(maxf(lat, wanted))
		edges.append(edge)
		var node: MeshInstance3D = MeshInstance3D.new()
		node.name = "CheeseSkin_%d" % index
		node.mesh = skin_mesh(edge, lon_max, float(index) * 3.1 + phase, _cm(def.skin_bump_cm) / maxf(r.x, 0.01))
		node.material_override = _skin_mat
		node.set_meta("kind", "cheese_skin")
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.position = c
		node.visible = false
		_skins.append({"node": node, "r": r, "c": c, "edge": edge, "lon_max": lon_max})
	_build_drips(rng, blockers)
	_build_spots(rng)


## The skin's mesh on a unit sphere: longitudes from -lon_max to lon_max, each column from its own lower edge (`edge`, latitudes in radians) up to the top, with a gentle unevenness of `bump` (a fraction of the radius).
static func skin_mesh(edge: PackedFloat32Array, lon_max: float, phase: float, bump: float) -> ArrayMesh:
	var cols: int = edge.size() - 1
	var rows: int = 14
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[Array] = []
	for col: int in cols + 1:
		var lon: float = lerpf(-lon_max, lon_max, float(col) / float(cols))
		var line: Array = []
		for row: int in rows + 1:
			var lat: float = lerpf(edge[col], PI * 0.5, float(row) / float(rows))
			var lumpy: float = 1.0 + bump * (sin(lon * 7.0 + lat * 3.0 + phase) + 0.6 * sin(lon * 13.0 - lat * 5.0 + phase * 2.0) + 0.4 * sin(lat * 11.0 + phase))
			line.append(Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon)) * lumpy)
		grid.append(line)
	for col: int in cols:
		for row: int in rows:
			var a: Vector3 = grid[col][row]
			var b: Vector3 = grid[col + 1][row]
			var d: Vector3 = grid[col][row + 1]
			var e: Vector3 = grid[col + 1][row + 1]
			for v: Vector3 in [a, b, d, b, e, d]:
				tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


## True when the point is over the mouth or an eye (inside its rectangle, grown by the margin, and not far behind it).
func _blocked(p: Vector3, blockers: Array[Dictionary]) -> bool:
	for blocker: Dictionary in blockers:
		if p.z <= float(blocker["z"]) - _cm(def.clear_depth_cm):
			continue
		if (blocker["rect"] as Rect2).grow(_cm(def.clear_margin_cm)).has_point(Vector2(p.x, p.y)):
			return true
	return false


## The point of a lump's skin at a longitude and latitude (body frame), its outward normal.
func _skin_point(skin: Dictionary, lon: float, lat: float) -> Dictionary:
	var c: Vector3 = skin["c"]
	var r: Vector3 = skin["r"]
	var p: Vector3 = c + Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
	var n: Vector3 = Vector3(sin(lon) * cos(lat) / r.x, sin(lat) / r.y, cos(lon) * cos(lat) / r.z).normalized()
	return {"p": p, "n": n}


func _build_drips(rng: RandomNumberGenerator, blockers: Array[Dictionary]) -> void:
	var drip_mesh: SphereMesh = SphereMesh.new()
	drip_mesh.radius = 1.0
	drip_mesh.height = 2.0
	drip_mesh.radial_segments = 14
	drip_mesh.rings = 8
	var string_mesh: CylinderMesh = CylinderMesh.new()
	string_mesh.top_radius = _cm(def.string_width_cm) * 0.5
	string_mesh.bottom_radius = _cm(def.string_width_cm) * 0.25
	string_mesh.height = 1.0
	string_mesh.radial_segments = 6
	string_mesh.rings = 1
	var tries: int = 0
	var kept: Array[Vector2] = []
	while _drips.size() < def.drip_count and tries < def.drip_count * 60:
		tries += 1
		var skin: Dictionary = _skins[tries % _skins.size()]
		var edge: PackedFloat32Array = skin["edge"]
		var col: int = rng.randi_range(2, edge.size() - 3)
		var lon: float = lerpf(-float(skin["lon_max"]), float(skin["lon_max"]), float(col) / float(edge.size() - 1))
		var point: Dictionary = _skin_point(skin, lon, edge[col])
		var top: Vector3 = point["p"]
		var n: Vector3 = point["n"]
		var width: float = _cm(def.drip_width_cm)
		var length: float = _cm(rng.randf_range(def.drip_length_cm_min, def.drip_length_cm_max))
		var string_len: float = 0.0
		if _drips.size() < def.string_count:
			string_len = _cm(rng.randf_range(def.string_length_cm_min, def.string_length_cm_max))
		# Never over the mouth or an eye: it hangs down only as far as the gap above one.
		var room: float = INF
		var inside: bool = false
		for blocker: Dictionary in blockers:
			if top.z <= float(blocker["z"]) - _cm(def.clear_depth_cm):
				continue
			var wide: Rect2 = (blocker["rect"] as Rect2).grow_individual(_cm(def.clear_margin_cm) + width * 0.5, _cm(def.clear_margin_cm), _cm(def.clear_margin_cm) + width * 0.5, _cm(def.clear_margin_cm))
			if top.x > wide.position.x and top.x < wide.end.x:
				if top.y >= wide.position.y and top.y <= wide.end.y:
					inside = true
				elif wide.end.y < top.y:
					room = minf(room, top.y - wide.end.y)
		if inside or room < _cm(2.5):
			continue
		length = minf(length, room * 0.6)
		string_len = minf(string_len, maxf(room - length, 0.0))
		var crowded: bool = false
		for other: Vector2 in kept:
			if absf(other.x - top.x) < width * 2.5 and absf(other.y - top.y) < length * 1.5:
				crowded = true
				break
		if crowded:
			continue
		kept.append(Vector2(top.x, top.y))
		var down: Vector3 = Vector3.DOWN - n * Vector3.DOWN.dot(n)
		down = down.normalized() if down.length() > 0.01 else n.cross(Vector3.RIGHT).normalized()
		var radius: float = maxf((skin["r"] as Vector3).x, 1.0)
		var hang: Vector3 = (down * cos(length / radius) - n * sin(length / radius)).normalized()
		var pivot: Node3D = Node3D.new()
		pivot.name = "CheeseDrip_%d" % _drips.size()
		pivot.set_meta("kind", "cheese_drip")
		add_child(pivot)
		var side: Vector3 = hang.cross(n).normalized()
		pivot.basis = Basis(side, hang, side.cross(hang).normalized())
		pivot.position = top - n * width * 0.2
		var blob: MeshInstance3D = MeshInstance3D.new()
		blob.name = "Drip"
		blob.mesh = drip_mesh
		blob.material_override = _skin_mat
		blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blob.set_meta("kind", "cheese_drip_mesh")
		blob.set_meta("real_cm", Vector2(def.drip_width_cm, length / _m))
		pivot.add_child(blob)
		pivot.visible = false
		_drips.append({"pivot": pivot, "mesh": blob, "length": length, "width": width, "from": def.drip_from + rng.randf_range(0.0, 0.2)})
		if string_len > _cm(1.0):
			var strand: Node3D = Node3D.new()
			strand.name = "CheeseString_%d" % _strings.size()
			strand.set_meta("kind", "cheese_string")
			pivot.add_child(strand)
			strand.position = Vector3(0.0, length, 0.0)
			var thread: MeshInstance3D = MeshInstance3D.new()
			thread.name = "String"
			thread.mesh = string_mesh
			thread.material_override = _skin_mat
			thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			thread.set_meta("kind", "cheese_string_mesh")
			thread.set_meta("real_cm", Vector2(def.string_width_cm, string_len / _m))
			strand.add_child(thread)
			strand.visible = false
			_strings.append({"pivot": strand, "mesh": thread, "length": string_len, "from": def.drip_from + 0.15 + rng.randf_range(0.0, 0.2)})


func _build_spots(rng: RandomNumberGenerator) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var tries: int = 0
	while _spots.size() < def.brown_spots and tries < def.brown_spots * 60:
		tries += 1
		var skin: Dictionary = _skins[tries % _skins.size()]
		var edge: PackedFloat32Array = skin["edge"]
		var col: int = rng.randi_range(4, edge.size() - 5)
		var lon: float = lerpf(-float(skin["lon_max"]), float(skin["lon_max"]), float(col) / float(edge.size() - 1))
		var lat: float = rng.randf_range(edge[col] + 0.25, PI * 0.5 - 0.1)
		if lat <= edge[col] + 0.2:
			continue
		var point: Dictionary = _skin_point(skin, lon, lat)
		var n: Vector3 = point["n"]
		var spot: MeshInstance3D = MeshInstance3D.new()
		spot.name = "BrownSpot_%d" % _spots.size()
		spot.mesh = sphere
		spot.material_override = _brown_mat
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spot.set_meta("kind", "cheese_spot")
		add_child(spot)
		var tangent: Vector3 = n.cross(Vector3.RIGHT).normalized()
		spot.basis = Basis(tangent, n.cross(tangent).normalized(), n)
		var across: float = _cm(def.brown_spot_cm) * 0.5 * rng.randf_range(0.7, 1.2)
		var scale: Vector3 = Vector3(across, across * 0.8, _cm(0.3))
		spot.position = (point["p"] as Vector3) + n * _cm(def.skin_thickness_cm * 0.85)
		spot.visible = false
		_spots.append({"node": spot, "scale": scale, "from": 0.6 + rng.randf_range(0.0, 0.25)})


func _update_skin() -> void:
	if _skins.is_empty():
		return
	var rise: float = _smooth((_melt - def.skin_from) / maxf(1.0 - def.skin_from, 0.01))
	var thick: float = lerpf(-_cm(def.skin_hidden_cm), _cm(def.skin_thickness_cm), rise)
	for skin: Dictionary in _skins:
		var node: MeshInstance3D = skin["node"]
		var r: Vector3 = skin["r"]
		node.visible = rise > 0.001
		node.scale = r + Vector3(thick, thick, thick)
	for drip: Dictionary in _drips:
		var g: float = _smooth((_melt - float(drip["from"])) / maxf(1.0 - float(drip["from"]), 0.01))
		var pivot: Node3D = drip["pivot"]
		pivot.visible = g > 0.001
		var length: float = float(drip["length"]) * g
		var width: float = float(drip["width"])
		var blob: MeshInstance3D = drip["mesh"]
		blob.scale = Vector3(width * 0.5, maxf(length * 0.5, 0.001), width * 0.5)
		blob.position = Vector3(0.0, length * 0.5, 0.0)
	for strand: Dictionary in _strings:
		var g: float = _smooth((_melt - float(strand["from"])) / maxf(1.0 - float(strand["from"]), 0.01))
		var node: Node3D = strand["pivot"]
		node.visible = g > 0.001
		var thread: MeshInstance3D = strand["mesh"]
		var length: float = float(strand["length"]) * g
		thread.scale = Vector3(1.0, maxf(length, 0.001), 1.0)
		thread.position = Vector3(0.0, length * 0.5, 0.0)
	for spot: Dictionary in _spots:
		var g: float = _smooth((_melt - float(spot["from"])) / 0.25)
		var node: MeshInstance3D = spot["node"]
		node.visible = g > 0.001
		node.scale = (spot["scale"] as Vector3) * maxf(g, 0.001)


# --- Seeing through it while he is inside --------------------------------------------------------------------------

## The cheese turns see-through (`alpha` < 1) while he is inside the mass, or is solid again.
func set_alpha(alpha: float) -> void:
	_alpha = alpha
	_apply_alpha()


func _apply_alpha() -> void:
	for mat: StandardMaterial3D in [_shred_mat, _skin_mat, _brown_mat]:
		if mat == null:
			continue
		var colour: Color = mat.albedo_color
		colour.a = _alpha
		mat.albedo_color = colour
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if _alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED


# --- Thin strings (the teeth's, and others) -------------------------------------------------------------------------

## A thin tapering cylinder from `a` to `b` (in `parent`'s frame).
static func link(parent: Node3D, link_name: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.6
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	mesh.rings = 1
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = link_name
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = (a + b) * 0.5
	var up: Vector3 = (a - b).normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(side, up, side.cross(up).normalized())
	return node


func glossy_material() -> StandardMaterial3D:
	return _skin_mat
