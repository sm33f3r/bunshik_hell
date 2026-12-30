extends Node3D
## The cast-iron lid's steam stun on the boss (task 3d-3b; data: BossLidDef, data/arena/lid_stun.tres). Built with the stand-in, anew with every life, and idle until the special is used beside the lid
## (2 나트륨, data/env_specials/cast_iron_lid.tres; with less the usual "not enough" feedback and nothing else):
## - FLYING: the lid leaves the counter, arcs over the water cup and drops onto the top of the mass (`fly_s`), pressing it down. From the use on no new attack starts.
## - STUNNED (`stun_s`): the lid rattles and harmless steam jets round its edge. A running attack is cancelled and none starts, a clench ends and none starts, the mouth hangs open below the lid (still
##   reachable from both rims) and every hit takes `teeth_multiplier` times its teeth (BossFight reads `is_stunned()`). Invulnerability and the absorb meter are as they were.
## - THROWN: the boss throws the lid off, back to its home on the counter (`throw_s`); a shadow marks the spot for `shadow_s`. The lid never hurts or traps him: if he stands where it lands he is moved to the
##   nearest side. The next attack starts `attack_after_land_s` after it landed; it can be used again `cooldown_s` after it landed, and it is highlighted (a usable object) only when it can be used.
## It cannot be used while he is inside the boss, before the boss has risen or after it is beaten (the arena gates the emerge). A death builds the arena anew: nothing of this survives (the lid goes back with
## the fixtures). Gray box; `set_enabled(false)` holds it still.

signal stun_started
signal stun_ended
signal lid_landed

enum Phase { READY, FLYING, STUNNED, THROWN }

const DefScript := preload("res://hazards/boss_lid_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
var phase: Phase = Phase.READY
## The seconds the phase has run, the seconds of stun still to run, and the seconds before the lid may be used again.
var phase_t: float = 0.0
var stun_left: float = 0.0
var cooldown_left: float = 0.0
## How many times it was used in this life.
var uses: int = 0

var _lid: Node3D = null
var _boss: BossScript = null
var _fight: FightScript = null
var _inside: InsideScript = null
var _game_state: Object = null
var _attacks_fn: Callable = Callable()
var _cup_fn: Callable = Callable()
var _m: float = 0.1745
var _counter_left: float = 0.0
var _home: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _shadow: MeshInstance3D = null
var _puffs: Array[MeshInstance3D] = []
var _clock: float = 0.0


## Built with the stand-in. `lid` is the arena's lid (a heavy object), `attacks_fn` gives the scheduler (null before it is built), `cup_fn` the cup's span (x of its edges, INF when none).
## Returns false when the parts are not there.
func build(lid_def: DefScript, lid: Node3D, boss: BossScript, fight: FightScript, inside_node: InsideScript, game_state: Object, attacks_fn: Callable, cup_fn: Callable,
		counter_left: float, m_per_cm: float) -> bool:
	def = lid_def
	_lid = lid
	_boss = boss
	_fight = fight
	_inside = inside_node
	_game_state = game_state
	_attacks_fn = attacks_fn
	_cup_fn = cup_fn
	_counter_left = counter_left
	_m = m_per_cm
	if def == null or _lid == null or _boss == null or not _lid.has_method("slide_to") or not _lid.has_method("home_position"):
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_lid")
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (the fight, the scheduler, the arena, the tests) -----------------------------------------------------

## The lid is on the mass and stuns it.
func is_stunned() -> bool:
	return phase == Phase.STUNNED


## The lid is away from the counter (flying, on the mass or flying back).
func in_use() -> bool:
	return phase != Phase.READY


func teeth_multiplier() -> int:
	return def.teeth_multiplier if def != null else 1


func phase_name() -> String:
	return String(Phase.keys()[phase]).to_lower()


## The shadow is showing on the counter.
func shadow_visible() -> bool:
	return _shadow != null and is_instance_valid(_shadow) and _shadow.visible


## The steam puffs in the picture now.
func puff_count() -> int:
	return _puffs.size()


## Where the lid lies on the counter (its home), and where it rests on the mass.
func home_point() -> Vector3:
	return _lid.call("home_position") if is_instance_valid(_lid) else Vector3.ZERO


func rest_point() -> Vector3:
	return Vector3(_boss.centre_x(), _boss.top_y(), 0.0)


## May it be used now? (The arena's gate; the lid checks its own READY state first.)
func can_use() -> bool:
	if not enabled or def == null or phase != Phase.READY or cooldown_left > 0.0 or not is_instance_valid(_lid) or not is_instance_valid(_boss):
		return false
	if _boss.rise < 0.999 or is_beaten() or (is_instance_valid(_inside) and _inside.inside):
		return false
	return true


func is_beaten() -> bool:
	return _game_state != null and bool(_game_state.get("boss_defeated"))


# --- Using it ---------------------------------------------------------------------------------------------------

## The use hook of the lid (the 나트륨 is paid): it flies to the boss. True when it took the use over.
func start(_facing: float) -> bool:
	if not can_use():
		return false
	phase = Phase.FLYING
	phase_t = 0.0
	uses += 1
	_home = home_point()
	_from = _lid.global_position
	return true


func _physics_process(delta: float) -> void:
	if not enabled or def == null or not is_instance_valid(_lid):
		return
	if cooldown_left > 0.0:
		cooldown_left = maxf(cooldown_left - delta, 0.0)
	if phase == Phase.READY:
		return
	if is_beaten() or not is_instance_valid(_boss):
		_abort()
		return
	phase_t += delta
	_clock += delta
	match phase:
		Phase.FLYING:
			_step_flying()
		Phase.STUNNED:
			_step_stunned(delta)
		Phase.THROWN:
			_step_thrown()


func _step_flying() -> void:
	var u: float = clampf(phase_t / maxf(def.fly_s, 0.01), 0.0, 1.0)
	var rest: Vector3 = rest_point()
	var e: float = u * u * (3.0 - 2.0 * u)
	var at: Vector3 = _from.lerp(rest, e)
	at.y += def.fly_arc_m * 4.0 * u * (1.0 - u)
	_lid.call("slide_to", at, deg_to_rad(def.tilt_deg) * sin(PI * u) * signf(rest.x - _from.x))
	if u >= 1.0:
		_land_on_boss()


## The lid is on the mass: the stun begins.
func _land_on_boss() -> void:
	phase = Phase.STUNNED
	phase_t = 0.0
	stun_left = def.stun_s
	_boss.set_stunned(true, def.press_fraction)
	if is_instance_valid(_fight):
		_fight.end_clench()
		_fight.on_lid_landed() # task 3d-5a: the lid landing cracks a HARD cheese shell (and the shell's clock stops while it stuns)
	var attacks: Object = _attacks_fn.call() if _attacks_fn.is_valid() else null
	if attacks != null and is_instance_valid(attacks):
		attacks.call("cancel_all")
	_lid.call("slide_to", rest_point(), 0.0)
	_make_puffs()
	stun_started.emit()


func _step_stunned(delta: float) -> void:
	stun_left = maxf(stun_left - delta, 0.0)
	var shake: float = sin(_clock * def.rattle_hz * TAU) * def.rattle_cm * _m
	var rest: Vector3 = rest_point()
	_lid.call("slide_to", rest + Vector3(shake * 0.5, absf(shake), 0.0), deg_to_rad(def.rattle_tilt_deg) * sin(_clock * def.rattle_hz * TAU * 0.7))
	_step_puffs()
	if stun_left <= 0.0:
		_throw_off()


## The boss throws the lid off: it flies home, the shadow marks where.
func _throw_off() -> void:
	_boss.set_stunned(false)
	_free_puffs()
	phase = Phase.THROWN
	phase_t = 0.0
	_from = _lid.global_position
	_home = home_point()
	_make_shadow()
	stun_ended.emit()


func _step_thrown() -> void:
	var u: float = clampf(phase_t / maxf(def.throw_s, 0.01), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var at: Vector3 = _from.lerp(_home, e)
	at.y += def.throw_arc_m * 4.0 * u * (1.0 - u)
	_lid.call("slide_to", at, deg_to_rad(def.tilt_deg) * sin(PI * u) * signf(_home.x - _from.x))
	var shadow_u: float = clampf((phase_t - (def.throw_s - def.shadow_s)) / maxf(def.shadow_s, 0.01), 0.0, 1.0)
	if _shadow != null:
		_shadow.visible = phase_t >= def.throw_s - def.shadow_s
		_shadow.scale = Vector3(0.4 + 0.6 * shadow_u, 1.0, 0.4 + 0.6 * shadow_u)
	if u >= 1.0:
		_land_home()


## The lid is back on the counter, a solid prop again; he is not under it or stuck in it.
func _land_home() -> void:
	_free_shadow()
	_nudge_player()
	_lid.call("reset")
	phase = Phase.READY
	phase_t = 0.0
	cooldown_left = def.cooldown_s
	var attacks: Object = _attacks_fn.call() if _attacks_fn.is_valid() else null
	if attacks != null and is_instance_valid(attacks):
		attacks.call("set_idle_left", def.attack_after_land_s)
	lid_landed.emit()


## If he stands where the lid lands (inside its footprint, below its top) he is moved to the side of it that is nearest and free: not into the water cup's side, not past the counter's end.
func _nudge_player() -> void:
	var body: Node3D = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if body == null or not is_instance_valid(_lid):
		return
	var half: float = float(body.get("body_half_height"))
	var size: Vector3 = _lid.get("size_m")
	var left: float = _home.x - size.x * 0.5
	var right: float = _home.x + size.x * 0.5
	var feet: float = body.global_position.y - half
	if feet >= _home.y + size.y - 0.05:
		return # above it: he lands on its top
	var x: float = body.global_position.x
	if x + half <= left or x - half >= right:
		return
	var to_left: float = left - half - def.nudge_margin_m
	var to_right: float = right + half + def.nudge_margin_m
	var cup: Vector2 = _cup_fn.call() if _cup_fn.is_valid() else Vector2(INF, INF)
	var right_ok: bool = cup.x == INF or to_right + half <= cup.x
	var left_ok: bool = to_left - half >= _counter_left
	var target: float = to_left
	if right_ok and (not left_ok or absf(to_right - x) < absf(to_left - x)):
		target = to_right
	body.global_position.x = target
	body.velocity.x = 0.0


## Task 3d-4 (the cheese order): wherever the lid is (flying to the boss, on it, or thrown back) it goes home at once; if he stands where it lands he is moved clear, and it cannot be used again for `cooldown_s`.
func send_home() -> void:
	if phase == Phase.READY or not is_instance_valid(_lid):
		return
	_home = home_point()
	_nudge_player()
	_abort()
	cooldown_left = def.cooldown_s


## The lid goes home at once and the mass is as it was (the boss was beaten, or this piece is leaving).
func _abort() -> void:
	if is_instance_valid(_boss):
		_boss.set_stunned(false)
	_free_puffs()
	_free_shadow()
	if phase != Phase.READY and is_instance_valid(_lid):
		_lid.call("reset")
	phase = Phase.READY
	phase_t = 0.0
	stun_left = 0.0


func _exit_tree() -> void:
	if phase != Phase.READY:
		_abort()


# --- Steam and the shadow (gray box) -------------------------------------------------------------------------------

func _make_puffs() -> void:
	_free_puffs()
	var size: float = def.steam_puff_m
	for i: int in def.steam_puffs:
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Steam%d" % i
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = size * 0.5
		sphere.height = size
		sphere.radial_segments = 10
		sphere.rings = 5
		puff.mesh = sphere
		var mat: StandardMaterial3D = PrologueSetScript.material(def.steam_color)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material_override = mat
		puff.set_meta("side", -1.0 if i % 2 == 0 else 1.0)
		puff.set_meta("offset", float(i) / float(maxi(def.steam_puffs, 1)))
		add_child(puff)
		_puffs.append(puff)
	_step_puffs()


func _step_puffs() -> void:
	var size: Vector3 = _lid.get("size_m")
	var at: Vector3 = _lid.global_position
	for puff: MeshInstance3D in _puffs:
		var age: float = fposmod(_clock / maxf(def.steam_period_s, 0.01) + float(puff.get_meta("offset")), 1.0)
		var side: float = float(puff.get_meta("side"))
		puff.global_position = Vector3(at.x + side * (size.x * 0.5 + def.steam_out_m * age), at.y + size.y * 0.5 + def.steam_rise_m * age, 0.0)
		puff.scale = Vector3.ONE * lerpf(0.6, 1.5, age)
		var mat: StandardMaterial3D = puff.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(def.steam_color.r, def.steam_color.g, def.steam_color.b, def.steam_color.a * (1.0 - age))


func _free_puffs() -> void:
	for puff: MeshInstance3D in _puffs:
		if is_instance_valid(puff):
			puff.queue_free()
	_puffs.clear()


func _make_shadow() -> void:
	_free_shadow()
	var size: Vector3 = _lid.get("size_m")
	_shadow = MeshInstance3D.new()
	_shadow.name = "LidShadow"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = size.x * 0.5
	disc.bottom_radius = size.x * 0.5
	disc.height = 0.03
	disc.radial_segments = 24
	_shadow.mesh = disc
	var mat: StandardMaterial3D = PrologueSetScript.material(def.shadow_color)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow.material_override = mat
	_shadow.visible = def.shadow_s >= def.throw_s
	add_child(_shadow)
	_shadow.global_position = Vector3(_home.x, _home.y + 0.03, _home.z)
	_shadow.scale = Vector3(0.4, 1.0, 0.4)


func _free_shadow() -> void:
	if _shadow != null and is_instance_valid(_shadow):
		_shadow.queue_free()
	_shadow = null
