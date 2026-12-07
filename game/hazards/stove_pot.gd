extends Node3D
## A big stock pot of 라면 water on a burner of the K3 range. It is solid (he cannot walk through it): a hill he climbs by a
## stack of trays, then its handle, then its lid.
##   Heat: while its burner is lit it heats up and, after `heat_up_s`, BOILS; after the burner goes off it keeps boiling
##   for `cool_down_s`, then stops. Boiling shows: the lid rattles, bubbles, and a steam column over the lid.
##   Its sides hurt only while it boils (½ heart a second, the first the moment he touches); the handles and the lid
##   never do. A pot that stands on a burner that is lit when the section starts starts already boiling.
##   Steam: over a boiling pot a column carries him up (`lift_speed_mps`, up to `steam_top_cm` over the lid) and burns
##   `steam_half_hearts` every second he is in it; he steers out sideways as in the air.
## The origin is the middle of the pot's foot on the range top (world). `step` is the whole clock, so a test can drive it
## without a scene.

signal boil_started
signal boil_stopped
signal burned(half_hearts: int, why: String)

const PotDefScript := preload("res://hazards/stove_pot_def.gd")
const BurnerScript := preload("res://hazards/stove_burner.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const Layers := preload("res://systems/layers.gd")

const SOLID_DEPTH_M: float = 2.4
const BODY_HALF_X: float = 0.48
const BODY_HALF_Y: float = 0.32
const STEAM_COLOR: Color = Color(1.0, 1.0, 1.0, 0.5)
const COLUMN_COLOR: Color = Color(0.95, 0.97, 1.0, 0.16)
const WATER_COLOR: Color = Color(0.9, 0.95, 1.0, 0.95)
const PUFFS: int = 6
const BUBBLES: int = 5

var def: PotDefScript
var burner: BurnerScript
var m_per_cm: float = 0.1745
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

## Seconds heated (0 .. heat_up_s) and whether it is boiling now; seconds the burner has been off.
var heat: float = 0.0
var boiling: bool = false
var off_time: float = 0.0
var side_clock: HeatClockScript = HeatClockScript.new()
var steam_clock: HeatClockScript = HeatClockScript.new()
var side_burns: int = 0
var steam_burns: int = 0
## Times he was carried up (a tick the lift was applied), for tests.
var lifts: int = 0

var _lid: Node3D
var _lid_rest: Vector3
var _glow: MeshInstance3D
var _steam: Node3D
var _column: MeshInstance3D
var _puffs: Array[MeshInstance3D] = []
var _bubbles: Array[MeshInstance3D] = []
var _clock: float = 0.0


func setup(p_def: PotDefScript, p_burner: BurnerScript, p_m_per_cm: float) -> void:
	def = p_def
	burner = p_burner
	m_per_cm = p_m_per_cm
	add_to_group("stove_pots")
	# A burner that is lit as the section starts has been lit for ever: the pot starts boiling.
	if burner != null and burner.lit:
		heat = def.heat_up_s
		boiling = true
	_build()
	_show()


func pot_id() -> String:
	return def.id if def != null else ""


func _origin() -> Vector3:
	if is_inside_tree():
		return global_position
	var parent: Node3D = get_parent() as Node3D
	return position + (parent.position if parent != null else Vector3.ZERO)


# --- Where it is (world metres) -------------------------------------------------------------------------

func width_m() -> float:
	return def.width_cm * m_per_cm


func height_m() -> float:
	return def.height_cm * m_per_cm


func left_x() -> float:
	return _origin().x - width_m() * 0.5


func right_x() -> float:
	return _origin().x + width_m() * 0.5


func base_y() -> float:
	return _origin().y


func center_x() -> float:
	return _origin().x


## The lid's top (the pot's top): where he stands on it, and where the steam starts.
func lid_y() -> float:
	return base_y() + height_m()


func handle_top_y() -> float:
	return base_y() + def.handle_height_cm * m_per_cm


func handle_length_m() -> float:
	return def.handle_length_cm * m_per_cm


func steam_top_y() -> float:
	return lid_y() + def.steam_top_cm * m_per_cm


func steam_half_width_m() -> float:
	return width_m() * def.steam_width_fraction * 0.5


# --- The heat -------------------------------------------------------------------------------------------

## One tick of the water: heats on a lit burner, keeps boiling a while after it goes off, then cools.
func step_boil(delta: float) -> void:
	if def == null:
		return
	var lit: bool = burner != null and burner.lit
	if lit:
		off_time = 0.0
		heat = minf(heat + delta, def.heat_up_s)
		if heat >= def.heat_up_s and not boiling:
			boiling = true
			boil_started.emit()
	else:
		off_time += delta
		if boiling:
			if off_time >= def.cool_down_s:
				boiling = false
				heat = 0.0
				boil_stopped.emit()
		else:
			heat = maxf(heat - delta * def.heat_up_s / maxf(def.cool_down_s, 0.01), 0.0)
	_show()


func heat_fraction() -> float:
	return clampf(heat / maxf(def.heat_up_s, 0.01), 0.0, 1.0) if def != null else 0.0


func _body(player: Node3D) -> Vector3:
	var at: Vector3 = player.global_position if player.is_inside_tree() else player.position
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else BODY_HALF_Y
	return Vector3(at.x, at.y - half, at.y + half) # x, feet, head


## Touching a side wall: beside it, below the lid, and not standing on a handle.
func touching_side(x: float, feet_y: float, grounded: bool) -> bool:
	if def == null or feet_y >= lid_y() - 0.05 or feet_y < base_y() - 0.3:
		return false
	var reach: float = BODY_HALF_X + def.side_margin_m
	var by_left: bool = x >= left_x() - reach and x <= left_x() + def.side_margin_m
	var by_right: bool = x <= right_x() + reach and x >= right_x() - def.side_margin_m
	if not (by_left or by_right):
		return false
	if grounded and absf(feet_y - handle_top_y()) <= 0.15:
		return false # standing on a handle
	var over_left: bool = x >= left_x() - handle_length_m() - 0.3 and x <= left_x() + 0.1
	var over_right: bool = x <= right_x() + handle_length_m() + 0.3 and x >= right_x() - 0.1
	if (over_left or over_right) and feet_y >= handle_top_y() - 0.3:
		return false # over a handle, coming down onto it or off it
	return true


## In the steam column: over the lid, up to the top of the column.
func in_steam(x: float, feet_y: float) -> bool:
	if def == null:
		return false
	return absf(x - _origin().x) <= steam_half_width_m() and feet_y >= lid_y() - 0.12 and feet_y < steam_top_y()


## One tick of what he feels from it: the hot sides and the steam (only while it boils).
func step_heat(delta: float, player: Node3D) -> void:
	if def == null or player == null or not is_instance_valid(player):
		return
	var body: Vector3 = _body(player)
	var grounded: bool = bool(player.get("grounded"))
	var side: bool = boiling and touching_side(body.x, body.y, grounded)
	var steam: bool = boiling and in_steam(body.x, body.y)
	if side_clock.step(side, delta, def.side_interval_s):
		_burn(player, def.side_half_hearts, "side")
		side_burns += 1
	if steam_clock.step(steam, delta, def.steam_interval_s):
		_burn(player, def.steam_half_hearts, "steam")
		steam_burns += 1
	if steam and player.has_method("steam_lift"):
		player.call("steam_lift", def.lift_speed_mps)
		lifts += 1


func _burn(player: Node3D, half_hearts: int, why: String) -> void:
	if player.has_method("burn") and bool(player.call("burn", half_hearts)):
		burned.emit(half_hearts, why)


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _physics_process(delta: float) -> void:
	step_boil(delta)
	step_heat(delta, _find_player())


## Every life starts over.
func reset() -> void:
	side_clock.reset()
	steam_clock.reset()
	side_burns = 0
	steam_burns = 0
	lifts = 0
	off_time = 0.0
	boiling = burner != null and burner.lit
	heat = def.heat_up_s if boiling else 0.0
	_show()


# --- The picture and the solid parts ---------------------------------------------------------------------

func _solid(solid_name: String, size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = solid_name
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _build() -> void:
	if get_node_or_null("Body") != null:
		return
	var w: float = width_m()
	var h: float = height_m()
	var handle_h: float = def.handle_thick_cm * m_per_cm
	var handle_len: float = handle_length_m()
	var handle_y: float = def.handle_height_cm * m_per_cm
	# Solid: the body (top = the lid) and the two handles.
	_solid("Body", Vector3(w, h, SOLID_DEPTH_M), Vector3(0.0, h * 0.5, 0.0))
	for side: float in [-1.0, 1.0]:
		var name_part: String = "HandleL" if side < 0.0 else "HandleR"
		_solid(name_part, Vector3(handle_len, handle_h, SOLID_DEPTH_M),
			Vector3(side * (w * 0.5 + handle_len * 0.5), handle_y - handle_h * 0.5, 0.0))
	# The picture: a steel pot, a band, bakelite ear handles, the lid with its knob.
	var pot: Node3D = Node3D.new()
	pot.name = "Picture"
	add_child(pot)
	ShapesScript.add_shell(pot, "Shell", w * 0.5, w * 0.5 + 0.04, h - 0.25, def.color, Vector3(0.0, 0.0, 0.0), true)
	SetScript.add_mesh(pot, "Band", SetScript.cylinder_mesh(w * 0.5 + 0.05, w * 0.5 + 0.05, 0.28), def.color.darkened(0.25),
		Vector3(0.0, h * 0.42, 0.0))
	SetScript.add_mesh(pot, "Foot", SetScript.cylinder_mesh(w * 0.5 - 0.05, w * 0.5 - 0.05, 0.14), def.color.darkened(0.45),
		Vector3(0.0, 0.07, 0.0))
	for side: float in [-1.0, 1.0]:
		var x: float = side * (w * 0.5 + handle_len * 0.5)
		SetScript.add_mesh(pot, "Ear%d" % int(side + 1.0), SetScript.box_mesh(Vector3(handle_len, handle_h, 0.7)), def.handle_color,
			Vector3(x, handle_y - handle_h * 0.5, 0.0))
		SetScript.add_mesh(pot, "EarRivet%d" % int(side + 1.0), SetScript.box_mesh(Vector3(0.22, handle_h + 0.3, 0.8)), def.color.darkened(0.3),
			Vector3(side * (w * 0.5 + 0.05), handle_y - handle_h * 0.5, 0.0))
	_glow = SetScript.add_mesh(pot, "Glow", SetScript.box_mesh(Vector3(w * 0.9, 0.3, 0.1)), Color(1.0, 0.4, 0.1, 0.6), Vector3(0.0, 0.2, 0.5 * SOLID_DEPTH_M))
	_glow.material_override = ShapesScript.glow_material(Color(1.0, 0.4, 0.1, 0.6), true)
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = Vector3(0.0, h, 0.0)
	_lid_rest = _lid.position
	add_child(_lid)
	SetScript.add_mesh(_lid, "Disc", SetScript.cylinder_mesh(w * 0.5 + 0.06, w * 0.5 + 0.06, 0.12), def.lid_color, Vector3(0.0, 0.0, 0.0))
	SetScript.add_mesh(_lid, "Dome", SetScript.cylinder_mesh(w * 0.3, w * 0.42, 0.2), def.lid_color.lightened(0.08), Vector3(0.0, 0.14, 0.0))
	SetScript.add_mesh(_lid, "Knob", SetScript.cylinder_mesh(0.22, 0.28, 0.22), def.handle_color, Vector3(0.0, 0.34, 0.0))
	# Bubbles that pop up round the lid's edge, the steam column and its puffs.
	for i: int in BUBBLES:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.14
		sphere.height = 0.28
		var bubble: MeshInstance3D = SetScript.add_mesh(_lid, "Bubble%d" % i, sphere, WATER_COLOR, Vector3(0.0, 0.0, 0.0))
		bubble.material_override = ShapesScript.glow_material(WATER_COLOR)
		_bubbles.append(bubble)
	_steam = Node3D.new()
	_steam.name = "Steam"
	_steam.position = Vector3(0.0, h, 0.0)
	add_child(_steam)
	var column_h: float = def.steam_top_cm * m_per_cm
	var column_w: float = steam_half_width_m() * 2.0
	_column = SetScript.add_mesh(_steam, "Column", SetScript.box_mesh(Vector3(column_w, column_h, 0.3)), COLUMN_COLOR, Vector3(0.0, column_h * 0.5 + 0.1, 0.0))
	_column.material_override = ShapesScript.glow_material(COLUMN_COLOR)
	for i: int in PUFFS:
		var puff_mesh: SphereMesh = SphereMesh.new()
		puff_mesh.radius = 0.45
		puff_mesh.height = 0.9
		var puff: MeshInstance3D = SetScript.add_mesh(_steam, "Puff%d" % i, puff_mesh, STEAM_COLOR, Vector3.ZERO)
		puff.material_override = ShapesScript.glow_material(STEAM_COLOR)
		_puffs.append(puff)


func _show() -> void:
	if _steam != null:
		_steam.visible = boiling
	if _glow != null:
		_glow.visible = heat > 0.0 and burner != null and burner.lit
		_glow.transparency = 1.0 - 0.7 * heat_fraction()
	for bubble: MeshInstance3D in _bubbles:
		bubble.visible = boiling


func _process(delta: float) -> void:
	_clock += delta
	if _lid == null:
		return
	if boiling:
		_lid.position = _lid_rest + Vector3(0.0, absf(sin(_clock * 31.0)) * 0.1, 0.0)
		_lid.rotation.z = sin(_clock * 43.0) * 0.07
		var half: float = width_m() * 0.5
		for i: int in _bubbles.size():
			var u: float = fposmod(_clock * 2.1 + float(i) * 0.37, 1.0)
			var side: float = -1.0 if i % 2 == 0 else 1.0
			_bubbles[i].position = Vector3(side * (half * 0.55 + 0.1 * float(i)) , 0.06 + u * 0.5 * (1.0 - u) * 4.0, 0.0)
			_bubbles[i].scale = Vector3.ONE * (0.4 + 0.9 * (1.0 - u))
		var column_h: float = def.steam_top_cm * m_per_cm
		for i: int in _puffs.size():
			var v: float = fposmod(_clock * 0.55 + float(i) / float(PUFFS), 1.0)
			var sway: float = sin(_clock * 2.3 + float(i) * 1.7) * steam_half_width_m() * 0.4
			_puffs[i].position = Vector3(sway, 0.3 + v * column_h, 0.45)
			_puffs[i].scale = Vector3.ONE * (0.6 + 0.8 * v)
			_puffs[i].transparency = clampf(v * v, 0.0, 1.0)
	else:
		_lid.position = _lid_rest
		_lid.rotation.z = 0.0
