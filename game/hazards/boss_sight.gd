extends Node3D
## The boss's eyes and what sauce does to them (task 3d-3a; data: BossStandInDef "Sauce on the eyes"). Built with the fight (KitchenArena); a death builds the arena anew and with it this node, so every eye is clear.
## - A sauce flick (the player's `sauce_fired`) fired toward the mass from within `eye_reach_m` of the pan's outer wall, either side, is taken over: the straight flick is replaced by a shot that arcs up to
##   an uncovered eye in `sauce_shot_s` and splats on it. From farther away the flick flies on, hits the pan or the noodles and does nothing. The flick's normal cost is paid; nothing here hurts a tooth.
## - A covered eye clears after `eye_cover_s`. Both covered: the boss is BLIND for `blind_s` (the yolks swing about, the lash, slam and spit aim at a spot: boss_attack_context.gd), then both clear, and for
##   `blind_immune_s` more the sauce slides off (a shot still arcs up to an eye and does nothing).
## - It holds still with `set_enabled(false)` and with the game. `clear()` (a defeat) puts everything back.

signal eye_covered(index: int)
signal blinded
signal sight_back

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const SauceFlickScript := preload("res://projectiles/sauce_flick.gd")

var def: DefScript
var enabled: bool = true
## The seconds each eye is still covered (0 = clear), and the blindness and the immunity left.
var cover_left: Array[float] = [0.0, 0.0]
var blind_left: float = 0.0
var immune_left: float = 0.0
## The seconds the boss has been blind (the yolks' swing).
var blind_t: float = 0.0
## Counts: the shots that landed on an eye, and the flicks that were taken over.
var covers: int = 0
var shots_taken: int = 0

var _boss: BossScript
var _inside: InsideScript
var _game_state: Object = null
var _wall_l: Object = null
var _wall_r: Object = null
var _player: Node3D = null
var _shots: Array[Dictionary] = []
var _cleared: bool = false


## Built with the stand-in. Returns false when the arena's parts are not there.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript, boss: BossScript, inside_node: InsideScript, game_state: Object) -> bool:
	def = boss_def
	_boss = boss
	_inside = inside_node
	_game_state = game_state
	if def == null or _boss == null or not builder.has_method("platform"):
		return false
	_wall_l = builder.call("platform", arena_def.pan_wall_left_id)
	_wall_r = builder.call("platform", arena_def.pan_wall_right_id)
	if _wall_l == null or _wall_r == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_sight")
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (the attacks, the fight, the tests) ----------------------------------------------------------

func is_blind() -> bool:
	return blind_left > 0.0


func is_covered(index: int) -> bool:
	return index >= 0 and index < cover_left.size() and cover_left[index] > 0.0


func covered_count() -> int:
	return (1 if cover_left[0] > 0.0 else 0) + (1 if cover_left[1] > 0.0 else 0)


## Sauce slides off the eyes (they were just cleared after blindness).
func is_immune() -> bool:
	return immune_left > 0.0


func shots_in_flight() -> int:
	return _shots.size()


## How far x is from the pan's outer walls (0 anywhere over the pan's span), either side.
func reach_distance(x: float) -> float:
	return maxf(maxf(float(_wall_l.get("left")) - x, x - float(_wall_r.get("right"))), 0.0)


# --- A flick toward the boss -----------------------------------------------------------------------------

func _on_sauce_fired() -> void:
	if not enabled or _cleared or not is_instance_valid(_boss) or _boss.rise < 0.999 or not is_instance_valid(_player):
		return
	if is_instance_valid(_inside) and _inside.inside:
		return
	var x: float = _player.global_position.x
	var facing: float = float(_player.get("facing"))
	var toward: float = signf(_boss.centre_x() - x)
	if toward == 0.0 or toward != signf(facing) or reach_distance(x) > def.eye_reach_m:
		return # not toward the mass, or too far: the flick flies on and does nothing
	var flick: SauceFlickScript = _latest_flick()
	if flick == null:
		return
	var from: Vector3 = flick.global_position
	var color: Color = flick.color
	flick.finish()
	var index: int = _eye_for(x)
	var effect: bool = not is_blind() and not is_immune() and not is_covered(index) and not _reserved(index)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "SauceShot"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = flick.radius
	sphere.height = flick.radius * 2.0
	mesh.mesh = sphere
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)
	mesh.global_position = from
	_shots.append({"node": mesh, "from": from, "t": 0.0, "eye": index, "effect": effect, "color": color})
	shots_taken += 1


## The newest sauce flick in the player's parent (the one just fired).
func _latest_flick() -> SauceFlickScript:
	var parent: Node = _player.get_parent()
	if parent == null:
		return null
	for i: int in range(parent.get_child_count() - 1, -1, -1):
		var flick: SauceFlickScript = parent.get_child(i) as SauceFlickScript
		if flick != null and not flick.is_queued_for_deletion():
			return flick
	return null


## The eye a flick from x goes for: an eye with nothing on it and nothing on its way (the one on his side first), else the one on his side.
func _eye_for(x: float) -> int:
	var near: int = 0 if x < _boss.centre_x() else 1
	for index: int in [near, 1 - near]:
		if not is_covered(index) and not _reserved(index):
			return index
	return near


func _reserved(index: int) -> bool:
	for shot: Dictionary in _shots:
		if int(shot["eye"]) == index and bool(shot["effect"]):
			return true
	return false


func _step_shots(delta: float) -> void:
	var flying: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		var node: MeshInstance3D = shot["node"]
		if not is_instance_valid(node):
			continue
		var t: float = float(shot["t"]) + delta
		shot["t"] = t
		var u: float = clampf(t / maxf(def.sauce_shot_s, 0.01), 0.0, 1.0)
		var from: Vector3 = shot["from"]
		var to: Vector3 = _boss.eye_point(int(shot["eye"])) if is_instance_valid(_boss) else from
		node.global_position = from.lerp(to, u) + Vector3(0.0, def.sauce_shot_arc_m * 4.0 * u * (1.0 - u), 0.0)
		if u >= 1.0:
			_land(shot)
			node.queue_free()
			continue
		flying.append(shot)
	_shots = flying


func _land(shot: Dictionary) -> void:
	var index: int = int(shot["eye"])
	if not bool(shot["effect"]) or is_blind() or is_immune() or is_covered(index) or not is_instance_valid(_boss):
		return
	cover_left[index] = def.eye_cover_s
	covers += 1
	_boss.set_eye_cover(index, true, shot["color"])
	eye_covered.emit(index)
	if covered_count() >= 2:
		blind_left = def.blind_s
		blind_t = 0.0
		blinded.emit()


# --- Each frame ------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	_watch_player()
	if _game_state != null and bool(_game_state.get("boss_defeated")):
		clear() # the boss is beaten: the eyes are clear
		return
	_step_shots(delta)
	if blind_left > 0.0:
		blind_t += delta
		blind_left = maxf(blind_left - delta, 0.0)
		if blind_left <= 0.0:
			_clear_eyes()
			immune_left = def.blind_immune_s
			sight_back.emit()
		return
	if immune_left > 0.0:
		immune_left = maxf(immune_left - delta, 0.0)
	for index: int in 2:
		if cover_left[index] > 0.0:
			cover_left[index] = maxf(cover_left[index] - delta, 0.0)
			if cover_left[index] <= 0.0 and is_instance_valid(_boss):
				_boss.set_eye_cover(index, false)


func _clear_eyes() -> void:
	cover_left = [0.0, 0.0]
	if is_instance_valid(_boss):
		_boss.set_eye_cover(0, false)
		_boss.set_eye_cover(1, false)


## Everything back: clear eyes, no blindness, no immunity, no shot in the air (a defeat). It stays so.
func clear() -> void:
	_cleared = true
	_clear_eyes()
	blind_left = 0.0
	immune_left = 0.0
	blind_t = 0.0
	for shot: Dictionary in _shots:
		if is_instance_valid(shot["node"]):
			(shot["node"] as MeshInstance3D).queue_free()
	_shots.clear()


func _watch_player() -> void:
	if is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if _player != null and _player.has_signal("sauce_fired") and not _player.is_connected("sauce_fired", _on_sauce_fired):
		_player.connect("sauce_fired", _on_sauce_fired)


func _exit_tree() -> void:
	if is_instance_valid(_player) and _player.is_connected("sauce_fired", _on_sauce_fired):
		_player.disconnect("sauce_fired", _on_sauce_fired)
