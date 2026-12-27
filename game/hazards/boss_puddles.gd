extends Node3D
## The sauce puddles the boil-over leaves (task 3d-3a; data: BossStandInDef "Sauce puddles from the boil-over"). The wave's runner (boss_wave.gd) lives only as long as the attack, so the puddles are owned
## here, by the fight, like the spat rice cakes: a death, which builds the arena anew, clears them with it, and so does the boss being beaten.
## When a wave fades it leaves `puddle_count` small puddles on its side of the pan (the counter's and the range's top: never the pan, its rims, the shelf steps, the lid or the cup, `puddle_margin_m` clear,
## and `puddle_gap_m` from each other). They are harmless and not solid. They last `puddle_life_s`. Touching one gives him `puddle_gain` sauce (never above the cap) and uses it up; at the cap it stays.
## At most `puddle_max` exist: a new one takes the oldest's place. Gray box: a flat red disc.

signal collected(sauce: int)

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const GameStateScript := preload("res://systems/game_state.gd")

var def: DefScript
var enabled: bool = true
## How many he has taken in this life.
var taken: int = 0

var _inside: InsideScript
var _game_state: Object = null
var _m: float = 0.1745
var _puddles: Array[Dictionary] = [] # {"node": MeshInstance3D, "x": float, "top": float, "left": float}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _player: Node3D = null
var _cleared: bool = false


func build(boss_def: DefScript, inside_node: InsideScript, game_state: Object, m_per_cm: float) -> void:
	def = boss_def
	_inside = inside_node
	_game_state = game_state
	_m = m_per_cm
	_rng.seed = def.attack_seed * 7 + (int(game_state.get("game_seed")) if game_state != null else 0)
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_puddles")


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (tests) ------------------------------------------------------------------------------------

func nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for puddle: Dictionary in _puddles:
		out.append(puddle["node"])
	return out


func count() -> int:
	return _puddles.size()


## The x of each puddle.
func positions() -> Array[float]:
	var out: Array[float] = []
	for puddle: Dictionary in _puddles:
		out.append(float(puddle["x"]))
	return out


func half_width() -> float:
	return def.puddle_width_cm * _m * 0.5


# --- Leaving them ----------------------------------------------------------------------------------------------

## A wave faded on the side `side` (-1 = left of the pan, +1 = right): `count` puddles on that side's stretch.
func leave(ctx: ContextScript, side: float, how_many: int) -> void:
	if not enabled or _cleared or def == null:
		return
	var ranges: Array[Vector2] = ctx.landing_ranges(def.puddle_margin_m)
	var stretch: Vector2 = ranges[0] if side < 0.0 else ranges[1]
	for i: int in how_many:
		var blocked: Array[Vector2] = []
		for span: Vector2 in ctx.blocked_spans():
			blocked.append(Vector2(span.x - def.puddle_margin_m, span.y + def.puddle_margin_m))
		for puddle: Dictionary in _puddles:
			blocked.append(Vector2(float(puddle["x"]) - def.puddle_gap_m, float(puddle["x"]) + def.puddle_gap_m))
		var only: Array[Vector2] = [stretch]
		var x: float = ContextScript.pick_spot(only, blocked, -1.0e9, 0.0, _rng)
		if x < stretch.x or x > stretch.y:
			continue
		var clear_of_blocked: bool = true
		for span: Vector2 in blocked:
			if x > span.x and x < span.y:
				clear_of_blocked = false
		if clear_of_blocked:
			_add(x, ctx.floor_at(x))
	while _puddles.size() > maxi(def.puddle_max, 1):
		_remove(0)


func _add(x: float, top: float) -> void:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Puddle"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 1.0
	disc.radial_segments = 20
	node.mesh = disc
	var material: StandardMaterial3D = PrologueSetScript.material(def.puddle_color)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = material
	node.set_meta("kind", "sauce_puddle")
	add_child(node)
	var h: float = maxf(def.puddle_height_cm * _m, 0.02)
	node.scale = Vector3(half_width(), h * 0.5, half_width() * 0.6)
	node.global_position = Vector3(x, top + h * 0.5, 0.0)
	_puddles.append({"node": node, "x": x, "top": top, "left": def.puddle_life_s})


func _remove(index: int) -> void:
	var puddle: Dictionary = _puddles[index]
	if is_instance_valid(puddle["node"]):
		(puddle["node"] as MeshInstance3D).queue_free()
	_puddles.remove_at(index)


## Everything gone (a defeat). It stays so.
func clear() -> void:
	_cleared = true
	while not _puddles.is_empty():
		_remove(0)


# --- Each frame ------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	if _game_state != null and bool(_game_state.get("boss_defeated")):
		clear()
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	var i: int = 0
	while i < _puddles.size():
		var puddle: Dictionary = _puddles[i]
		puddle["left"] = float(puddle["left"]) - delta
		var left: float = float(puddle["left"])
		if left <= 0.0:
			_remove(i)
			continue
		var node: MeshInstance3D = puddle["node"]
		var fade: float = clampf(left / maxf(def.puddle_fade_s, 0.01), 0.0, 1.0)
		node.scale.x = half_width() * fade
		node.scale.z = half_width() * 0.6 * fade
		if _touched(puddle) and _take():
			_remove(i)
			continue
		i += 1


## Is he on it (his feet near its top, his body over it)?
func _touched(puddle: Dictionary) -> bool:
	if not is_instance_valid(_player) or (is_instance_valid(_inside) and _inside.inside) or String(_player.call("state_name")) == "dead":
		return false
	var half_body: float = float(_player.get("body_half_height"))
	var dx: float = absf(_player.global_position.x - float(puddle["x"]))
	if dx > half_width() + half_body:
		return false
	var feet: float = _player.global_position.y - half_body
	return feet <= float(puddle["top"]) + 0.5 and feet >= float(puddle["top"]) - 0.3


## +`puddle_gain` sauce, unless he is full (it then stays).
func _take() -> bool:
	if _game_state == null or int(_game_state.get("sauce")) >= GameStateScript.MAX_SAUCE:
		return false
	_game_state.call("add_sauce", def.puddle_gain)
	taken += 1
	collected.emit(int(_game_state.get("sauce")))
	return true
