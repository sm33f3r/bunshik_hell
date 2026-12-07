extends Node3D
## One burner of the K3 range: a grate flush with the range top, and a flame over its middle when it is lit.
##   lit, the grate is hot: standing on it costs the def's half-hearts every second (the first the moment he steps on);
##   lit, the flame hurts more (a heart, the same clock): in it the flame's hit replaces the grate's;
##   off, the grate is safe to walk on. A knob (hazards/stove_knob.gd) toggles it; the pot on it (hazards/stove_pot.gd) reads it.
## The heat is plain checks of where he stands (no physics overlap), so `step_heat` can be driven without a scene. The origin
## is the middle of the grate on the range top (world), the grate is a flat picture (nothing collides here).

signal toggled(lit: bool)
signal burned(half_hearts: int, why: String)

const BurnerDefScript := preload("res://hazards/stove_burner_def.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

## How far above the range top his feet may be and still stand on the grate.
const STAND_BAND_M: float = 0.15
## Half the body's length and height, when it cannot be asked.
const BODY_HALF_X: float = 0.48
const BODY_HALF_Y: float = 0.32
const IRON: Color = Color(0.12, 0.12, 0.13)
const GLOW: Color = Color(1.0, 0.42, 0.08, 0.55)
const FLAME_OUTER: Color = Color(1.0, 0.45, 0.1, 0.85)
const FLAME_INNER: Color = Color(1.0, 0.9, 0.35, 0.95)
const TONGUES: int = 7

var def: BurnerDefScript
var m_per_cm: float = 0.1745
var lit: bool = false
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null
## Where a pot stands on it (world x range), (0, 0) = none: the grate there is covered and the pot's wall is the thing in the way.
var pot_span: Vector2 = Vector2.ZERO
var grate_clock: HeatClockScript = HeatClockScript.new()
var flame_clock: HeatClockScript = HeatClockScript.new()
## How much damage it has dealt (tests).
var grate_burns: int = 0
var flame_burns: int = 0

var _glow: MeshInstance3D
var _tongues: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _flame_root: Node3D


func setup(p_def: BurnerDefScript, p_m_per_cm: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	lit = def.start_on
	add_to_group("burners")
	_build()
	_show()


func burner_id() -> String:
	return def.id if def != null else ""


func _origin() -> Vector3:
	if is_inside_tree():
		return global_position
	var parent: Node3D = get_parent() as Node3D
	return position + (parent.position if parent != null else Vector3.ZERO)


func grate_half_m() -> float:
	return def.grate_width_cm * m_per_cm * 0.5


func flame_half_m() -> float:
	return def.flame_width_cm * m_per_cm * 0.5


func flame_height_m() -> float:
	return def.flame_height_cm * m_per_cm


func center_x() -> float:
	return _origin().x


func top_y() -> float:
	return _origin().y


func set_lit(on: bool) -> void:
	if lit == on:
		return
	lit = on
	_show()
	toggled.emit(lit)


func toggle() -> void:
	set_lit(not lit)


# --- The heat -----------------------------------------------------------------------------------------

func _body(player: Node3D) -> Vector3:
	var at: Vector3 = player.global_position if player.is_inside_tree() else player.position
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else BODY_HALF_Y
	return Vector3(at.x, at.y - half, at.y + half) # x, feet, head


## On the grate: his middle over it, his feet at the range top, and not where a pot stands on it.
func on_grate(x: float, feet_y: float) -> bool:
	if def == null or absf(x - center_x()) > grate_half_m():
		return false
	if pot_span.y > pot_span.x and x >= pot_span.x and x <= pot_span.y:
		return false
	return feet_y >= top_y() - STAND_BAND_M and feet_y <= top_y() + STAND_BAND_M


## In the flame: any of his body over the flame's width and height.
func in_flame(x: float, feet_y: float, head_y: float) -> bool:
	if def == null or absf(x - center_x()) > flame_half_m() + BODY_HALF_X * 0.5:
		return false
	return feet_y < top_y() + flame_height_m() and head_y > top_y()


## One tick of the heat on `player`: nothing while it is off.
func step_heat(delta: float, player: Node3D) -> void:
	if def == null or player == null or not is_instance_valid(player):
		return
	var body: Vector3 = _body(player)
	var hot: bool = lit
	var flame: bool = hot and in_flame(body.x, body.y, body.z)
	var grate: bool = hot and not flame and on_grate(body.x, body.y)
	if flame_clock.step(flame, delta, def.flame_interval_s):
		_burn(player, def.flame_half_hearts, "flame")
		flame_burns += 1
	if grate_clock.step(grate, delta, def.grate_interval_s):
		_burn(player, def.grate_half_hearts, "grate")
		grate_burns += 1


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
	step_heat(delta, _find_player())


## Every life starts over.
func reset() -> void:
	grate_clock.reset()
	flame_clock.reset()
	grate_burns = 0
	flame_burns = 0
	lit = def.start_on if def != null else false
	_show()


# --- The picture --------------------------------------------------------------------------------------

func _build() -> void:
	if get_node_or_null("Grate") != null:
		return
	var half: float = grate_half_m()
	var grate: Node3D = Node3D.new()
	grate.name = "Grate"
	add_child(grate)
	# The burner pan, the colour tag on the range's front edge and the cast-iron grate: a flat plate with slots, flush.
	SetScript.add_mesh(grate, "Pan", SetScript.box_mesh(Vector3(half * 2.0, 0.06, 1.0)), IRON.lightened(0.05), Vector3(0.0, 0.03, 0.0))
	SetScript.add_mesh(grate, "Tag", SetScript.box_mesh(Vector3(half * 1.4, 0.1, 0.4)), def.color, Vector3(0.0, 0.05, 2.9))
	var bars: int = 7
	for i: int in bars:
		var x: float = (float(i) / float(bars - 1) - 0.5) * (half * 2.0 - 0.3)
		SetScript.add_mesh(grate, "Bar%d" % i, SetScript.box_mesh(Vector3(0.22, 0.14, 1.0)), IRON, Vector3(x, 0.1, 0.0))
	SetScript.add_mesh(grate, "Rail", SetScript.box_mesh(Vector3(half * 2.0, 0.1, 0.2)), IRON.lightened(0.1), Vector3(0.0, 0.1, 0.45))
	_glow = SetScript.add_mesh(grate, "Glow", SetScript.box_mesh(Vector3(half * 2.0, 0.05, 1.1)), GLOW, Vector3(0.0, 0.14, 0.0))
	_glow.material_override = ShapesScript.glow_material(GLOW, true)
	# The flame: a ring of tongues round the middle, seen from the side.
	_flame_root = Node3D.new()
	_flame_root.name = "Flame"
	add_child(_flame_root)
	var tall: float = flame_height_m()
	var spread: float = flame_half_m()
	for i: int in TONGUES:
		var u: float = float(i) / float(TONGUES - 1)
		var x: float = (u - 0.5) * spread * 1.9
		var edge: float = absf(u - 0.5) * 2.0
		var mesh: CapsuleMesh = CapsuleMesh.new()
		mesh.radius = 0.12 + 0.06 * (1.0 - edge)
		mesh.height = tall * (0.75 + 0.4 * (1.0 - edge))
		var tongue: MeshInstance3D = SetScript.add_mesh(_flame_root, "Tongue%d" % i, mesh, FLAME_OUTER, Vector3(x, 0.1 + mesh.height * 0.5, 0.3))
		tongue.material_override = ShapesScript.glow_material(FLAME_OUTER if i % 2 == 0 else FLAME_INNER, true)
		_tongues.append(tongue)


func _show() -> void:
	if _glow != null:
		_glow.visible = lit
	if _flame_root != null:
		_flame_root.visible = lit


func _process(delta: float) -> void:
	_clock += delta
	if not lit:
		return
	for i: int in _tongues.size():
		var flick: float = 0.9 + 0.18 * sin(_clock * 17.0 + float(i) * 1.9) + 0.07 * sin(_clock * 31.0 + float(i) * 0.7)
		_tongues[i].scale = Vector3(1.0, flick, 1.0)
		_tongues[i].position.y = 0.1 + (_tongues[i].mesh as CapsuleMesh).height * 0.5 * flick
