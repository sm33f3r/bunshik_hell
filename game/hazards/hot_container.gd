extends Node3D
## A hot 라면 container on a break table (a styrofoam CUP or BOWL). It is a fixture of the kitchen: solid walls and
## base (he can stand on the rim, fall in, and jump out again), and HOT: standing on top of it or inside it
## costs the def's half-hearts every `damage_interval_s` seconds (HotContainerDef). It is also
##  - where a worker's chopsticks drop him when he does not wiggle free (begin_catch: 1 heart on landing, then the
##    per-second heat), and
##  - a spawn point of the later 라면 (the "cup" / "bowl" sources): its lid rattles for a second, then the 라면
##    climbs out (the source interface below, shared with the chopsticks).
## The origin is the middle of its base on the table's top. The heat is a plain check of where he stands (no
## physics overlap), so `step_heat` can be driven without a scene.

signal burned(half_hearts: int, why: String)

const HotContainerDefScript := preload("res://hazards/hot_container_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const Layers := preload("res://systems/layers.gd")
const GrayShapesScript := preload("res://hazards/gray_shapes.gd")

## How deep (z) its solid parts are: through the whole character lane's middle.
const SOLID_DEPTH_M: float = 2.0
## How long a thrown body has to land before the catch is given up.
const CATCH_TIMEOUT_S: float = 4.0
const LID_COLOR: Color = Color(0.85, 0.85, 0.8)
const STEAM_COLOR: Color = Color(1.0, 1.0, 1.0, 0.7)

var def: HotContainerDefScript
## Whose container it is (the chopsticks of that worker drop him here).
var worker_id: String = ""
var m_per_cm: float = -1.0
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

## Seconds he has been on or in it (the next tick comes at damage_interval_s).
var heat_time: float = 0.0
## How many ticks of heat and landings it has dealt (tests).
var burns: int = 0
var rattling: bool = false

var _catch: Node3D = null
var _catch_time: float = 0.0
var _lid: Node3D
var _steam: Node3D
var _clock: float = 0.0
var _wisps: Array[MeshInstance3D] = []


## Builds the solid walls and base and the picture, once it stands where it belongs.
func setup(p_def: HotContainerDefScript, p_m_per_cm: float, p_worker_id: String = "") -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	worker_id = p_worker_id
	add_to_group("fixtures")
	add_to_group("hot_containers")
	add_to_group("ramen_sources")
	set_meta("worker_id", worker_id)
	_build()


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


# --- Where it is (metres) ---------------------------------------------------------------------------

func _origin() -> Vector3:
	return global_position if is_inside_tree() else position


func outer_width_m() -> float:
	return def.width_cm * _scale()


func height_m() -> float:
	return def.height_cm * _scale()


func wall_m() -> float:
	return def.wall_cm * _scale()


func base_m() -> float:
	return def.base_cm * _scale()


func inner_width_m() -> float:
	return outer_width_m() - 2.0 * wall_m()


## The height of the rim over the table, and of the floor inside over the table.
func rim_m() -> float:
	return height_m()


func inside_floor_m() -> float:
	return base_m()


func left_x() -> float:
	return _origin().x - outer_width_m() * 0.5


func right_x() -> float:
	return _origin().x + outer_width_m() * 0.5


## World y of the table under it, of its rim, and of the floor inside.
func table_y() -> float:
	return _origin().y


func rim_y() -> float:
	return _origin().y + rim_m()


func inside_y() -> float:
	return _origin().y + inside_floor_m()


# --- The heat -----------------------------------------------------------------------------------------

## Is a body whose feet are at `feet_y` and whose middle is at x on top of it or inside it?
func is_hot_at(x: float, feet_y: float) -> bool:
	if def == null:
		return false
	return x >= left_x() and x <= right_x() and feet_y >= inside_y() - 0.15 and feet_y <= rim_y() + def.heat_band_m


func player_in_heat(player: Node3D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var at: Vector3 = player.global_position if player.is_inside_tree() else player.position
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	return is_hot_at(at.x, at.y - half)


## One tick of the heat on `player`: the clock runs while he is on or in it, and ticks every interval.
func step_heat(delta: float, player: Node3D) -> void:
	if def == null or player == null or not is_instance_valid(player):
		return
	if not player_in_heat(player):
		heat_time = 0.0
		return
	heat_time += delta
	while heat_time >= def.damage_interval_s - 0.0001:
		heat_time -= def.damage_interval_s
		_burn(player, def.damage_half_hearts, "heat")


func _burn(player: Node3D, half_hearts: int, why: String) -> void:
	if player.has_method("burn") and bool(player.call("burn", half_hearts)):
		burns += 1
		burned.emit(half_hearts, why)


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _physics_process(delta: float) -> void:
	var player: Node3D = _find_player()
	_clock += delta
	_step_catch(delta, player)
	step_heat(delta, player)
	_step_lid()
	_step_wisps()


# --- Dropped in by chopsticks ---------------------------------------------------------------------------

## Where the chopsticks let go of him, above the middle of it: the rim plus this much.
func drop_point(clearance_m: float, body_half_height: float) -> Vector3:
	return Vector3(_origin().x, rim_y() + clearance_m + body_half_height, _origin().z)


## He was let go above it: the first time he stands (in it), that is the landing, and the heat clock starts.
func begin_catch(player: Node3D) -> void:
	_catch = player
	_catch_time = 0.0


func catching() -> bool:
	return _catch != null


func _step_catch(delta: float, player: Node3D) -> void:
	if _catch == null:
		return
	if not is_instance_valid(_catch):
		_catch = null
		return
	_catch_time += delta
	var landed: bool = bool(_catch.get("grounded"))
	if landed and player_in_heat(_catch):
		var who: Node3D = _catch
		_catch = null
		heat_time = 0.0
		_burn(who, def.landing_half_hearts, "landing")
	elif landed or _catch_time >= CATCH_TIMEOUT_S:
		_catch = null # he came down somewhere else (or never did): nothing to land


# --- A source of later 라면 -----------------------------------------------------------------------------------

func source_kind() -> String:
	return def.kind if def != null else ""


func source_id() -> String:
	return String(name)


## A container can always be a source (it never goes away).
func can_source() -> bool:
	return def != null


## The lid rattles for `seconds`, then the 라면 climbs out.
func begin_telegraph(_seconds: float) -> void:
	rattling = true
	if _lid != null:
		_lid.visible = true
	if _steam != null:
		_steam.visible = true


func end_telegraph() -> void:
	rattling = false
	if _lid != null:
		_lid.visible = false
		_lid.position.x = 0.0
	if _steam != null:
		_steam.visible = false


## Where the 라면 starts: on the rim, in the middle of it.
func emerge_point() -> Vector3:
	return Vector3(_origin().x, rim_y(), _origin().z)


## Where it hops to: on the table, beside it on the side `toward` (+1 right, -1 left), clear of the rim.
func emerge_target(toward: float, ramen_width_m: float) -> Vector3:
	var side: float = 1.0 if toward >= 0.0 else -1.0
	return Vector3(_origin().x + side * (outer_width_m() * 0.5 + ramen_width_m * 0.5 + 0.3), table_y(), _origin().z)


## How high a hop over it has to arc (the rim, and room for the body).
func hop_clearance_m() -> float:
	return rim_m() + 0.35


## Every life starts over.
func reset() -> void:
	heat_time = 0.0
	burns = 0
	_catch = null
	end_telegraph()


# --- The picture and the solid parts -------------------------------------------------------------------

func _build() -> void:
	if get_node_or_null("Solid") != null:
		return
	var w: float = outer_width_m()
	var h: float = height_m()
	var wall: float = wall_m()
	var base: float = base_m()
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	var parts: Array[Dictionary] = [
		{"name": "Base", "size": Vector3(w, base, SOLID_DEPTH_M), "at": Vector3(0.0, base * 0.5, 0.0)},
		{"name": "WallLeft", "size": Vector3(wall, h, SOLID_DEPTH_M), "at": Vector3(-(w - wall) * 0.5, h * 0.5, 0.0)},
		{"name": "WallRight", "size": Vector3(wall, h, SOLID_DEPTH_M), "at": Vector3((w - wall) * 0.5, h * 0.5, 0.0)},
	]
	for part: Dictionary in parts:
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.name = String(part["name"])
		var box: BoxShape3D = BoxShape3D.new()
		box.size = part["size"]
		shape.shape = box
		shape.position = part["at"]
		body.add_child(shape)
	_build_picture(w, h, wall, base)
	_lid = Node3D.new()
	_lid.name = "Lid"
	add_child(_lid)
	PrologueSetScript.add_mesh(_lid, "LidDisc", PrologueSetScript.box_mesh(Vector3(w * 1.05, 0.08, SOLID_DEPTH_M * 1.05)),
		LID_COLOR, Vector3(0.0, h + 0.2, 0.0))
	_lid.visible = false
	_steam = Node3D.new()
	_steam.name = "Steam"
	add_child(_steam)
	for i: int in 3:
		var puff: SphereMesh = SphereMesh.new()
		puff.radius = 0.18 - 0.03 * float(i)
		puff.height = puff.radius * 2.0
		PrologueSetScript.add_mesh(_steam, "Puff%d" % i, puff, STEAM_COLOR, Vector3(0.25 * float(i - 1), h + 0.7 + 0.35 * float(i), 0.0))
	_steam.visible = false


func _step_lid() -> void:
	if rattling and _lid != null:
		_lid.position.x = sin(_clock * 70.0) * 0.07


## How much of the wall's thickness the outside leans in at the foot: the walls are thicker at the rim (a styrofoam
## cup is wider at the top). The inside stays straight, so he never looks inside the wall; the solid parts stay boxes.
const TAPER_OF_WALL: float = 0.8
## The rim flares out a little past the box (a picture only) so the top reads wider than the foot.
const FLARE_M: float = 0.07
const WISPS: int = 3
const WISP_RISE_M: float = 1.6
const FLAP_COLOR: Color = Color(0.95, 0.95, 0.92)


## The side wall's outline between two heights: side -1 left, +1 right.
func _wall_outline(w: float, h: float, wall: float, y0: float, y1: float, side: float, grow: float = 0.0) -> PackedVector2Array:
	var inset: float = wall * TAPER_OF_WALL
	var outer_top: float = w * 0.5
	var inner: float = w * 0.5 - wall
	var outer_0: float = outer_top - inset * (1.0 - y0 / h) + FLARE_M * y0 / h + grow
	var outer_1: float = outer_top - inset * (1.0 - y1 / h) + FLARE_M * y1 / h + grow
	return PackedVector2Array([
		Vector2(side * outer_0, y0), Vector2(side * outer_1, y1),
		Vector2(side * (inner - grow), y1), Vector2(side * (inner - grow), y0)])


## What he sees: tapered walls (white, a coloured band, orange glowing rims), a straight inside with a back wall,
## a lid flap (cups) and wisps of steam. Pictures only: nothing here collides (the Solid body is the boxes above).
func _build_picture(w: float, h: float, wall: float, base: float) -> void:
	var depth: float = SOLID_DEPTH_M
	var inset: float = wall * TAPER_OF_WALL
	var iw: float = w - 2.0 * wall
	var band_lo: float = h * 0.3
	var band_hi: float = h * 0.62
	for side: int in 2:
		var s: float = -1.0 if side == 0 else 1.0
		GrayShapesScript.add_prism(self, "Wall%d" % side, _wall_outline(w, h, wall, 0.0, h, s), depth, def.color)
		GrayShapesScript.add_prism(self, "Band%d" % side, _wall_outline(w, h, wall, band_lo, band_hi, s, 0.01), depth + 0.04, def.band_color)
		var rim: MeshInstance3D = PrologueSetScript.add_mesh(self, "HeatRim%d" % side,
			PrologueSetScript.box_mesh(Vector3(wall * 1.02, 0.1, depth * 1.02)), def.heat_color, Vector3(s * (w - wall) * 0.5, h + 0.05, 0.0))
		rim.material_override = GrayShapesScript.glow_material(def.heat_color, true)
	PrologueSetScript.add_mesh(self, "BaseMesh", PrologueSetScript.box_mesh(Vector3(w - 2.0 * inset, base, depth)), def.color,
		Vector3(0.0, base * 0.5, 0.0))
	# The inside: the back wall (with the band going round) and the glowing floor.
	PrologueSetScript.add_mesh(self, "BackWall", PrologueSetScript.box_mesh(Vector3(iw, h - base, 0.1)), def.inner_color,
		Vector3(0.0, base + (h - base) * 0.5, -depth * 0.5 + 0.05))
	PrologueSetScript.add_mesh(self, "BackBand", PrologueSetScript.box_mesh(Vector3(iw, band_hi - band_lo, 0.12)), def.band_color,
		Vector3(0.0, (band_lo + band_hi) * 0.5, -depth * 0.5 + 0.06))
	var floor_mesh: MeshInstance3D = PrologueSetScript.add_mesh(self, "HeatFloor",
		PrologueSetScript.box_mesh(Vector3(iw, 0.04, depth * 0.98)), def.heat_color, Vector3(0.0, base + 0.02, 0.0))
	floor_mesh.material_override = GrayShapesScript.glow_material(def.heat_color, true)
	if def.kind == "cup":
		# The foil lid, peeled back and standing up from the left rim.
		var hinge: Node3D = Node3D.new()
		hinge.name = "LidFlap"
		hinge.position = Vector3(-iw * 0.5, h + 0.02, 0.0)
		hinge.rotation.z = deg_to_rad(62.0)
		add_child(hinge)
		PrologueSetScript.add_mesh(hinge, "Foil", PrologueSetScript.box_mesh(Vector3(w * 0.62, 0.07, depth * 0.9)), FLAP_COLOR,
			Vector3(w * 0.31, 0.0, 0.0))
	# Steam wisps: slim translucent capsules that rise from the rim and fade, always (it is hot).
	for i: int in WISPS:
		var mesh: CapsuleMesh = CapsuleMesh.new()
		mesh.radius = 0.055
		mesh.height = 0.9
		var wisp: MeshInstance3D = PrologueSetScript.add_mesh(self, "Wisp%d" % i, mesh, STEAM_COLOR, Vector3(0.0, h + 0.5, 0.0))
		wisp.material_override = GrayShapesScript.glow_material(Color(1.0, 1.0, 1.0, 0.9))
		_wisps.append(wisp)


func _step_wisps() -> void:
	if _wisps.is_empty() or def == null:
		return
	var h: float = height_m()
	var iw: float = inner_width_m()
	for i: int in _wisps.size():
		var u: float = fposmod(_clock * 0.45 + float(i) / float(WISPS), 1.0)
		var sway: float = sin(_clock * 2.0 + float(i) * 2.1) * 0.12
		_wisps[i].position = Vector3((float(i) / float(WISPS - 1) - 0.5) * iw * 0.6 + sway, h + 0.4 + u * WISP_RISE_M, 0.0)
		_wisps[i].transparency = clampf(u * u, 0.0, 1.0)
