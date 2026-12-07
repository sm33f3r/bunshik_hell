extends Node3D
## What a tipped pot pours on the K3 range top: a boiling WAVE that runs along the top from the pot to the end of the splash path,
## then a boiling PUDDLE that stays for 30 s and cools in three phases (data: StovePotDef, group Splash).
##   wave    at `splash_speed_mps`, `splash_height_cm` tall over the top (it washes round the pots: the range is deeper than they
##           are wide). Everything that stands in it when the front reaches it is hit: him for a heart (once, with the usual
##           knock back), fried food killed through the reaction table (attack "boiling_water"). On a handle, a lid or a ledge
##           he is over it.
##   puddle  behind the wave, on the top only (feet at the top, not on a step or a lid): phase 1 (0-10 s) hurts him ½ heart every
##           second and kills fried food that is in it, phase 2 (10-20 s) ½ heart every 2 s, phase 3 (20-30 s) ½ heart every 3 s;
##           then it is gone. The picture cools with it (less steam, fewer bubbles). The puddle's age starts when the wave has
##           arrived at its end.
## `step` is the whole clock, so a test can drive it without a scene.

signal finished
signal burned(half_hearts: int, why: String)

const PotDefScript := preload("res://hazards/stove_pot_def.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

## His feet are on the top when they are this near it (metres), as on a grate.
const STAND_BAND_M: float = 0.15
## Half his length, when it cannot be asked.
const BODY_HALF_X: float = 0.48
const BODY_HALF_Y: float = 0.32
const BUBBLES: int = 9
const PUFFS: int = 5

var def: PotDefScript
var m_per_cm: float = 0.1745
## Tests set these; in a scene the first node of group "player" and the group "enemies" are used.
var target_player: Node3D = null
var targets: Array[Node] = []

## The wave runs from `start_x` to `end_x` (world) over the top at `top_y`.
var start_x: float = 0.0
var end_x: float = 0.0
var top_y: float = 0.0
var dir: float = 1.0
var front_x: float = 0.0
var wave_done: bool = false
var gone: bool = false
## Seconds since the wave arrived.
var age: float = 0.0
var wave_hit: bool = false
var puddle_clock: HeatClockScript = HeatClockScript.new()
var puddle_burns: int = 0
var killed: int = 0

var _sheet: MeshInstance3D
var _wave: MeshInstance3D
var _bubbles: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _table: ReactionTableScript


func setup(p_def: PotDefScript, p_m_per_cm: float, p_start_x: float, p_end_x: float, p_top_y: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	start_x = p_start_x
	end_x = p_end_x
	top_y = p_top_y
	dir = signf(end_x - start_x) if end_x != start_x else 1.0
	front_x = start_x
	_table = load("res://data/reaction_table.tres") as ReactionTableScript
	add_to_group("pot_splashes")
	_build()
	_show()


func wave_height_m() -> float:
	return def.splash_height_cm * m_per_cm


func lifetime_s() -> float:
	return def.puddle_phase_end_s[def.puddle_phase_end_s.size() - 1] if def != null and def.puddle_phase_end_s.size() > 0 else 0.0


## 0, 1, 2: which phase of the cooling the puddle is in (the last one for ever after the end).
func phase() -> int:
	for i: int in def.puddle_phase_end_s.size():
		if age < def.puddle_phase_end_s[i]:
			return i
	return maxi(def.puddle_phase_end_s.size() - 1, 0)


func phase_half_hearts() -> int:
	return def.puddle_phase_half_hearts[mini(phase(), def.puddle_phase_half_hearts.size() - 1)]


func phase_interval_s() -> float:
	return def.puddle_phase_interval_s[mini(phase(), def.puddle_phase_interval_s.size() - 1)]


## Does the puddle kill fried food now?
func kills_now() -> bool:
	return age < def.puddle_kill_until_s


## The wet part of the top: from the pot to the wave's front (all of it once the wave has arrived).
func span() -> Vector2:
	return Vector2(minf(start_x, front_x), maxf(start_x, front_x))


## Is a body of this half width, with its feet at `feet_y`, standing in the puddle (on the top, in the wet stretch)?
func in_puddle(x: float, feet_y: float, half_width: float = 0.0) -> bool:
	if gone or def == null or absf(feet_y - top_y) > STAND_BAND_M:
		return false
	var wet: Vector2 = span()
	return x + half_width >= wet.x and x - half_width <= wet.y


## What a later 라면 keeps out of, like a lit grate: standing there would burn.
func hot_at(x: float, feet_y: float, half_width: float) -> bool:
	return in_puddle(x, feet_y, half_width)


# --- The clock ----------------------------------------------------------------------------------------

func _player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _enemies() -> Array[Node]:
	if is_inside_tree():
		return get_tree().get_nodes_in_group("enemies")
	return targets


func _feet_of(node: Node3D) -> Vector3:
	var at: Vector3 = node.global_position if node.is_inside_tree() else node.position
	return at


## One physics tick of the wave and the puddle.
func step(delta: float) -> void:
	if def == null or gone:
		return
	var player: Node3D = _player()
	var before: float = front_x
	if not wave_done:
		front_x += dir * def.splash_speed_mps * delta
		if (front_x - end_x) * dir >= 0.0:
			front_x = end_x
			wave_done = true
		_wave_hits(player, before, front_x)
	else:
		age += delta
		if age >= lifetime_s():
			_end()
			return
	_puddle_hurts(delta, player)
	_puddle_kills()
	_show()


## The wave front moved from `from_x` to `to_x`: everything it swept over in its height is hit.
func _wave_hits(player: Node3D, from_x: float, to_x: float) -> void:
	var low: float = minf(from_x, to_x)
	var high: float = maxf(from_x, to_x)
	if player != null and is_instance_valid(player) and not wave_hit:
		var at: Vector3 = _feet_of(player)
		var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else BODY_HALF_Y
		var feet: float = at.y - half
		if at.x + BODY_HALF_X >= low and at.x - BODY_HALF_X <= high and feet >= top_y - STAND_BAND_M and feet <= top_y + wave_height_m():
			wave_hit = true
			# He stands in the puddle the wave leaves: its first tick is not on top of the wave's hit.
			puddle_clock.step(true, 0.0, phase_interval_s())
			var hit: bool = false
			if player.has_method("hurt"):
				hit = bool(player.call("hurt", def.splash_half_hearts, from_x))
			elif player.has_method("burn"):
				hit = bool(player.call("burn", def.splash_half_hearts))
			if hit:
				burned.emit(def.splash_half_hearts, "wave")
	for node: Node in _enemies():
		var enemy: Node3D = node as Node3D
		if enemy == null or not is_instance_valid(enemy) or not bool(enemy.get("alive")):
			continue
		var at: Vector3 = _feet_of(enemy)
		var half: float = float(enemy.call("half_width")) if enemy.has_method("half_width") else 0.4
		if at.x + half >= low and at.x - half <= high and at.y >= top_y - STAND_BAND_M and at.y <= top_y + wave_height_m():
			_scald(enemy)


## The boiling water on a fried piece: through the reaction table (anything that does not react is left alone).
func _scald(enemy: Node3D) -> void:
	if not enemy.has_method("receive_attack") or not enemy.has_method("material_key"):
		return
	var material: String = String(enemy.call("material_key"))
	var cell: Array[Dictionary] = _table.lookup_all(ReactionTableScript.ATTACK_BOILING_WATER, material)
	if cell[0]["reaction"] == ReactionTableScript.REACTION_ABSORB:
		return
	var result: Dictionary = enemy.call("receive_attack", ReactionTableScript.ATTACK_BOILING_WATER, dir, {"by_ddeok": false})
	if bool(result.get("killed", false)):
		killed += 1


func _puddle_hurts(delta: float, player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	var at: Vector3 = _feet_of(player)
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else BODY_HALF_Y
	var inside: bool = in_puddle(at.x, at.y - half, BODY_HALF_X * 0.5)
	if puddle_clock.step(inside, delta, phase_interval_s()):
		var hearts: int = phase_half_hearts()
		if player.has_method("burn") and bool(player.call("burn", hearts)):
			puddle_burns += 1
			burned.emit(hearts, "puddle")


func _puddle_kills() -> void:
	if not kills_now():
		return
	for node: Node in _enemies():
		var enemy: Node3D = node as Node3D
		if enemy == null or not is_instance_valid(enemy) or not bool(enemy.get("alive")):
			continue
		var at: Vector3 = _feet_of(enemy)
		var half: float = float(enemy.call("half_width")) if enemy.has_method("half_width") else 0.4
		if in_puddle(at.x, at.y, half * 0.5):
			_scald(enemy)


func _end() -> void:
	gone = true
	visible = false
	puddle_clock.reset()
	finished.emit()


func _physics_process(delta: float) -> void:
	step(delta)


# --- The picture --------------------------------------------------------------------------------------

func _build() -> void:
	var length: float = absf(end_x - start_x)
	var color: Color = def.puddle_color
	# The origin is the pot's mouth on the range top; children are placed along the path.
	_sheet = SetScript.add_mesh(self, "Sheet", SetScript.box_mesh(Vector3(1.0, 0.1, 1.5)), color, Vector3.ZERO)
	_sheet.material_override = ShapesScript.glow_material(color, true)
	_wave = SetScript.add_mesh(self, "Wave", SetScript.box_mesh(Vector3(0.9, 1.0, 1.5)), Color(0.9, 0.96, 1.0, 0.6), Vector3.ZERO)
	_wave.material_override = ShapesScript.glow_material(Color(0.9, 0.96, 1.0, 0.6), true)
	for i: int in BUBBLES:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.14
		sphere.height = 0.28
		var bubble: MeshInstance3D = SetScript.add_mesh(self, "Bubble%d" % i, sphere, Color(1, 1, 1, 0.8), Vector3.ZERO)
		bubble.material_override = ShapesScript.glow_material(Color(1, 1, 1, 0.8))
		_bubbles.append(bubble)
	for i: int in PUFFS:
		var puff_mesh: SphereMesh = SphereMesh.new()
		puff_mesh.radius = 0.4
		puff_mesh.height = 0.8
		var puff: MeshInstance3D = SetScript.add_mesh(self, "Puff%d" % i, puff_mesh, Color(1, 1, 1, 0.4), Vector3.ZERO)
		puff.material_override = ShapesScript.glow_material(Color(1, 1, 1, 0.4))
		_puffs.append(puff)
	if length <= 0.0:
		visible = false


## 1.0 hot and fresh down to a third at the end.
func heat_level() -> float:
	if def == null:
		return 0.0
	return clampf(1.0 - age / maxf(lifetime_s(), 0.01) * 0.7, 0.0, 1.0) if wave_done else 1.0


func _show() -> void:
	if _sheet == null:
		return
	var wet: Vector2 = span()
	var width: float = maxf(wet.y - wet.x, 0.01)
	var level: float = heat_level()
	_sheet.position = Vector3(wet.x + width * 0.5 - _origin_x(), 0.06, 0.0)
	_sheet.scale = Vector3(width, 1.0, 1.0)
	_sheet.transparency = clampf(1.0 - 0.75 * level, 0.0, 1.0)
	_wave.visible = not wave_done
	if not wave_done:
		_wave.position = Vector3(front_x - _origin_x() - dir * 0.45, wave_height_m() * 0.5, 0.0)
		_wave.scale = Vector3(1.0, wave_height_m(), 1.0)


func _origin_x() -> float:
	if is_inside_tree():
		return global_position.x
	var parent: Node3D = get_parent() as Node3D
	return position.x + (parent.position.x if parent != null else 0.0)


func _process(delta: float) -> void:
	_clock += delta
	if _sheet == null or gone:
		return
	var wet: Vector2 = span()
	var level: float = heat_level()
	var origin: float = _origin_x()
	for i: int in _bubbles.size():
		var u: float = fposmod(_clock * (1.6 * level + 0.3) + float(i) * 0.31, 1.0)
		var along: float = fposmod(float(i) * 0.6180339, 1.0)
		_bubbles[i].visible = float(i) / float(BUBBLES) < level and wet.y > wet.x
		_bubbles[i].position = Vector3(wet.x + (wet.y - wet.x) * along - origin, 0.08 + u * 0.35 * level, 0.0)
		_bubbles[i].scale = Vector3.ONE * (0.3 + 0.7 * (1.0 - u)) * (0.5 + 0.5 * level)
	for i: int in _puffs.size():
		var v: float = fposmod(_clock * 0.5 * level + float(i) / float(PUFFS), 1.0)
		var along: float = fposmod(float(i) * 0.4142 + 0.1, 1.0)
		_puffs[i].visible = float(i) / float(PUFFS) < level * 1.2 and wet.y > wet.x
		_puffs[i].position = Vector3(wet.x + (wet.y - wet.x) * along - origin, 0.3 + v * 1.8, 0.2)
		_puffs[i].scale = Vector3.ONE * (0.5 + 0.8 * v)
		_puffs[i].transparency = clampf(v * v + (1.0 - level) * 0.5, 0.0, 1.0)
