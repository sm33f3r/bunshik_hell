extends Node3D
## The boss's spat rice cakes (task 3d-2b; BossSpitDef, data/arena/attacks/tteok_spit.tres). The spit attack (boss_spit.gd) launches them and hands them over, because they outlive the attack: this node
## owns every one of them from the launch on and is built with the fight (KitchenArena), so a death, which builds the arena anew, clears them with it, and so does the boss being beaten.
## They are extra 떡 (the teeth, and the boss's health, never change) and never solid, never in his way.
## - FLYING: an arc from the bulge to the spot it was aimed at, coated in boiling red sauce and steaming. A hit on him burns (`def.damage`, through the attack's one-hurt rule). A flight that is cut short
##   (he went inside the boss, the attack was cancelled) drops the rice cake (`drop_flying`).
## - LANDED: on the counter, the range's top or the lid. Hot (steaming, bright red) for `def.hot_s`, then cool (dark red sauce coat, no steam). Never hurts on the ground. At most `def.max_lying` lie
##   around: when one more lands (or returns) the oldest melts away.
## - KNOCKED: a ground roll into a cool one (one per roll) sends it in an arc into the mouth: BossFight.hit("spit") takes one tooth and the rice cake is gone; with the mouth invulnerable it drops back
##   (BACK) to where it lay, cool and usable again. A hot one does nothing.
## Gray box: a capsule of the rice cake's real size lying on its side, a white puff while hot.

const SpitDefScript := preload("res://hazards/boss_spit_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const ContextScript := preload("res://hazards/boss_attack_context.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var enabled: bool = true
## The spit's data (set by the first launch).
var def: SpitDefScript = null

var _boss: BossScript
var _fight: FightScript
var _game_state: Object = null
var _m: float = 0.1745
var _ctx: ContextScript = null
var _shots: Array[Dictionary] = []
var _seq: int = 0
var _roll_used: bool = false


func build(boss: BossScript, fight: FightScript, game_state: Object, m_per_cm: float) -> void:
	_boss = boss
	_fight = fight
	_game_state = game_state
	_m = m_per_cm
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("boss_spat")


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (tests) -----------------------------------------------------------------------------------

## Every rice cake of this pool, in any state (nodes; meta "state": flying, landed, knocked, back, melting; meta "hot").
func nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for shot: Dictionary in _shots:
		out.append(shot["node"])
	return out


## The ones that lie on a surface now (not melting).
func lying() -> Array[MeshInstance3D]:
	return _in_state("landed")


func lying_count() -> int:
	return _in_state("landed").size()


func flying_count(owner_id: int = -1) -> int:
	var n: int = 0
	for shot: Dictionary in _shots:
		if String(shot["state"]) == "flying" and (owner_id < 0 or int(shot["owner"]) == owner_id):
			n += 1
	return n


## How many are in the air for any reason (spat, knocked back, dropping back).
func airborne_count() -> int:
	var n: int = 0
	for shot: Dictionary in _shots:
		if ["flying", "knocked", "back", "drop"].has(String(shot["state"])):
			n += 1
	return n


func _in_state(state: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for shot: Dictionary in _shots:
		if String(shot["state"]) == state:
			out.append(shot["node"])
	return out


func is_hot(node: MeshInstance3D) -> bool:
	return bool(node.get_meta("hot", false))


func radius_m() -> float:
	return (def.tteok_diameter_cm if def != null else 1.5) * _m * 0.5


# --- Launching ---------------------------------------------------------------------------------------------

## Launches one from `from` (the bulge) toward `aim_x`: it lands at the nearest place a 떡 may land (ctx.landing_ranges). `owner_id` is the attack that spat it. Returns its node.
func launch(context: ContextScript, spit_def: SpitDefScript, from: Vector3, aim_x: float, owner_id: int) -> MeshInstance3D:
	def = spit_def
	_ctx = context
	var radius: float = radius_m()
	var land_x: float = ContextScript.landing_x(aim_x, context.landing_ranges(def.land_margin_m))
	var land: Vector3 = Vector3(land_x, context.walk_top(land_x) + radius, 0.0)
	var flight: float = clampf(absf(land.x - from.x) / maxf(def.speed_m_s, 0.1), def.min_flight_s, maxf(def.max_flight_s, def.min_flight_s))
	return _new_shot(spit_def, from, land, land, flight, def.arc_height_m, owner_id, false, 0.0)


## Task 3d-5c (the 떡 sling): one flies from `from` in a straight line at `aim` (the point the sling locked: his middle) at the def's speed, and from there falls `drop_s` onto the nearest place a 떡 may land.
## In flight it burns him (`def.damage`, through the attack's one-hurt rule); landed, it is a spat 떡 like any: hot, then cool, counted in `max_lying`, knocked back by a roll.
func launch_flat(context: ContextScript, sling_def: SpitDefScript, from: Vector3, aim: Vector3, owner_id: int) -> MeshInstance3D:
	if def == null:
		def = sling_def # (the pool's numbers are the spit's: the sling's data repeats them)
	_ctx = context
	var radius: float = radius_m()
	var land_x: float = ContextScript.landing_x(aim.x, context.landing_ranges(sling_def.land_margin_m))
	var land: Vector3 = Vector3(land_x, context.walk_top(land_x) + radius, 0.0)
	var flight: float = from.distance_to(aim) / maxf(sling_def.speed_m_s, 0.1)
	return _new_shot(sling_def, from, aim, land, maxf(flight, 0.02), 0.0, owner_id, true, float(sling_def.get("drop_s")))


func _new_shot(spit_def: SpitDefScript, from: Vector3, to: Vector3, land: Vector3, flight: float, arc: float, owner_id: int, flat: bool, drop_s: float) -> MeshInstance3D:
	var radius: float = radius_m()
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "SpatTteok_%d" % _seq
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = spit_def.tteok_length_cm * _m
	capsule.radial_segments = 10
	capsule.rings = 4
	node.mesh = capsule
	var material: StandardMaterial3D = PrologueSetScript.material(spit_def.hot_color)
	node.material_override = material
	node.set_meta("kind", "spat_tteok")
	node.set_meta("real_cm", Vector2(spit_def.tteok_length_cm, spit_def.tteok_diameter_cm))
	add_child(node)
	node.global_position = from
	var steam: MeshInstance3D = MeshInstance3D.new()
	steam.name = "Steam"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	steam.mesh = sphere
	var steam_mat: StandardMaterial3D = PrologueSetScript.material(spit_def.steam_color)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.material_override = steam_mat
	steam.scale = Vector3.ONE * spit_def.steam_radius_m
	add_child(steam)
	var shot: Dictionary = {"node": node, "steam": steam, "state": "flying", "from": from, "to": to, "rest": land, "t": 0.0, "T": flight,
		"arc": arc, "owner": owner_id, "age": 0.0, "order": _seq, "melt_t": 0.0, "side": 0.0, "flat": flat, "drop_s": drop_s, "damage": spit_def.damage}
	_seq += 1
	_shots.append(shot)
	_set_look(shot)
	return node


# --- Each frame ---------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	if _beaten():
		clear_all()
		return
	var body: Node3D = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	var keep: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		if _step(shot, delta, body):
			keep.append(shot)
		else:
			_free_shot(shot)
	_shots = keep
	_watch_roll(body)


func _beaten() -> bool:
	return (_game_state != null and bool(_game_state.get("boss_defeated"))) or (is_instance_valid(_fight) and _fight.is_beaten())


## One step of one rice cake; false = it is gone.
func _step(shot: Dictionary, delta: float, body: Node3D) -> bool:
	var node: MeshInstance3D = shot["node"]
	var state: String = String(shot["state"])
	match state:
		"flying", "knocked", "back", "drop":
			var prev: Vector3 = node.global_position
			var t: float = float(shot["t"]) + delta
			shot["t"] = t
			var u: float = clampf(t / maxf(float(shot["T"]), 0.01), 0.0, 1.0)
			var at: Vector3 = arc_point(shot["from"], shot["to"], u, float(shot["arc"]))
			node.global_position = at
			if bool(shot["flat"]) and state == "flying":
				var span: Vector3 = shot["to"] - shot["from"]
				node.rotation.z = atan2(span.y, span.x) - PI * 0.5 # (a sling shot flies point first)
			else:
				node.rotation.z = (PI * 0.5) + 9.0 * t * (1.0 if float(shot["to"].x - shot["from"].x) >= 0.0 else -1.0)
			_place_steam(shot)
			if state == "flying":
				_hit_him(shot, prev, at, body)
			if u >= 1.0:
				return _arrive(shot, state)
		"landed":
			shot["age"] = float(shot["age"]) + delta
			_set_look(shot)
			_place_steam(shot)
		"melting":
			var mt: float = float(shot["melt_t"]) + delta
			shot["melt_t"] = mt
			var k: float = 1.0 - clampf(mt / maxf(def.melt_s, 0.01), 0.0, 1.0)
			node.scale = Vector3.ONE * maxf(k, 0.01)
			if mt >= def.melt_s:
				return false
	return true


## The end of a flight. Landing and returning are a landing; a knocked one meets the mouth.
func _arrive(shot: Dictionary, state: String) -> bool:
	var node: MeshInstance3D = shot["node"]
	if state == "flying" and bool(shot["flat"]):
		shot["state"] = "drop" # task 3d-5c: a sling shot has reached its locked point: it falls onto the surface
		shot["from"] = node.global_position
		shot["to"] = shot["rest"]
		shot["t"] = 0.0
		shot["T"] = maxf(float(shot["drop_s"]), 0.02)
		shot["arc"] = 0.0
		_set_look(shot)
		return true
	if state == "knocked":
		var side: float = float(shot["side"])
		if is_instance_valid(_fight) and _fight.hit("spit", side):
			return false # the tooth is out; the rice cake is gone
		shot["state"] = "back" # the mouth cannot be hurt: it drops back where it lay
		shot["from"] = node.global_position
		shot["to"] = shot["rest"]
		shot["t"] = 0.0
		shot["T"] = def.fall_back_s
		shot["arc"] = def.knock_arc_m * 0.3
		_set_look(shot)
		return true
	node.global_position = shot["to"]
	node.rotation = Vector3(0.0, 0.0, PI * 0.5) # lying on its side
	shot["state"] = "landed"
	shot["age"] = def.hot_s if state == "back" else 0.0
	shot["order"] = _seq
	_seq += 1
	_set_look(shot)
	_enforce_max()
	return true


## At most `max_lying` lie around: the oldest melts away.
func _enforce_max() -> void:
	while lying_count() > def.max_lying:
		var oldest: Dictionary = {}
		for shot: Dictionary in _shots:
			if String(shot["state"]) == "landed" and (oldest.is_empty() or int(shot["order"]) < int(oldest["order"])):
				oldest = shot
		if oldest.is_empty():
			return
		oldest["state"] = "melting"
		oldest["melt_t"] = 0.0
		_set_look(oldest)


static func arc_point(from: Vector3, to: Vector3, u: float, height: float) -> Vector3:
	var p: Vector3 = from.lerp(to, u)
	p.y += height * 4.0 * u * (1.0 - u)
	return p


## In flight it burns him if it passes through his body.
func _hit_him(shot: Dictionary, prev: Vector3, cur: Vector3, body: Node3D) -> void:
	if body == null or _ctx == null:
		return
	var half: float = float(body.get("body_half_height"))
	var r: float = radius_m()
	var steps: int = maxi(int(prev.distance_to(cur) / 0.15) + 1, 1)
	for i: int in range(1, steps + 1):
		var p: Vector3 = prev.lerp(cur, float(i) / float(steps))
		if absf(p.x - body.global_position.x) < half + r and absf(p.y - body.global_position.y) < half + r:
			_ctx.hurt(int(shot.get("damage", def.damage)), p.x)
			return


## A ground roll into a cool one knocks it into the mouth (one per roll).
func _watch_roll(body: Node3D) -> void:
	if body == null or not is_instance_valid(_boss):
		return
	var rolling: bool = String(body.call("state_name")) == "roll" and bool(body.get("grounded")) and body.get("held_by") == null
	if not rolling:
		_roll_used = false
		return
	if _roll_used:
		return
	var face: float = float(body.get("facing"))
	var half: float = float(body.get("body_half_height"))
	var reach: float = _boss.def.body_half_width_m + def.tteok_length_cm * _m * 0.5 + def.roll_reach_m
	for shot: Dictionary in _shots:
		if String(shot["state"]) != "landed" or float(shot["age"]) < def.hot_s:
			continue
		var node: MeshInstance3D = shot["node"]
		var dx: float = node.global_position.x - body.global_position.x
		if signf(dx) != signf(face) or absf(dx) > reach:
			continue
		if absf((body.global_position.y - half) - (node.global_position.y - radius_m())) > 0.6:
			continue
		_roll_used = true
		shot["state"] = "knocked"
		shot["from"] = node.global_position
		shot["to"] = _boss.mouth_point()
		shot["t"] = 0.0
		shot["T"] = def.knock_flight_s
		shot["arc"] = def.knock_arc_m
		shot["side"] = signf(body.global_position.x - _boss.centre_x())
		_set_look(shot)
		return


# --- The look ------------------------------------------------------------------------------------------------

## Hot (in the air, or `hot_s` after landing): bright red sauce, steaming. Cool: the dark red sauce coat (never the pale of a tooth).
func _set_look(shot: Dictionary) -> void:
	var node: MeshInstance3D = shot["node"]
	var state: String = String(shot["state"])
	var hot: bool = state == "flying" or state == "drop" or (state == "landed" and float(shot["age"]) < def.hot_s)
	node.set_meta("state", state)
	node.set_meta("hot", hot)
	var material: StandardMaterial3D = node.material_override as StandardMaterial3D
	material.albedo_color = def.hot_color if hot else def.cool_color
	material.emission_enabled = hot
	material.emission = def.hot_color
	material.emission_energy_multiplier = 1.2
	(shot["steam"] as MeshInstance3D).visible = hot


func _place_steam(shot: Dictionary) -> void:
	var steam: MeshInstance3D = shot["steam"]
	var node: MeshInstance3D = shot["node"]
	var bob: float = 0.12 * sin(float(Engine.get_physics_frames()) * 0.25 + float(shot["order"]))
	steam.global_position = node.global_position + Vector3(0.0, def.steam_lift_m + bob, 0.0)


# --- Cutting it short -----------------------------------------------------------------------------------------

## The attack was cut short: what is still in the air from it is dropped (what lies on the counter stays).
func drop_flying(owner_id: int = -1) -> void:
	var keep: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		if String(shot["state"]) == "flying" and (owner_id < 0 or int(shot["owner"]) == owner_id):
			_free_shot(shot)
		else:
			keep.append(shot)
	_shots = keep


## Task 3d-4 (the cheese order): every rice cake that is in the air for any reason (spat, knocked back, dropping back) is gone; the ones that lie on a surface stay.
func drop_airborne() -> void:
	var keep: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		if ["flying", "knocked", "back", "drop"].has(String(shot["state"])):
			_free_shot(shot)
		else:
			keep.append(shot)
	_shots = keep


## A death or the boss beaten: nothing of it is left.
func clear_all() -> void:
	for shot: Dictionary in _shots:
		_free_shot(shot)
	_shots.clear()


func _free_shot(shot: Dictionary) -> void:
	for key: String in ["node", "steam"]:
		var n: Node = shot[key] as Node
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()
