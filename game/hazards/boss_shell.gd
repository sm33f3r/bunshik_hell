extends Node3D
## The cheese shell and the spare burner (task 3d-5a, Phase 2, gray box; data: BossShellDef, data/arena/boss_shell.tres). It comes with the stand-in (KitchenArena) anew with every life and is idle until phase 2 begins
## (`start`), when the order is over; a death builds the arena anew and with it this node, and the boss being beaten clears it (`clear`).
## The states and their clock are BossShellCycle's (no scene: the fast tests run it alone); this node steps it in physics ticks (so it holds with the game and with `set_enabled(false)`), asks the fight's
## questions of it (what a hit does: BossFight asks `hit_result`; what a roll from the rim does: BossInside asks `roll_into`), and shows it:
## - MELTED: a glossy yellow lens of cheese over the mouth (the SEAL) that wobbles a little; a hit stretches it and it springs back.
## - HARD: the cheese turns pale and matte with hairline cracks, stiff (no wobble).
## - CRACKED: the seal is gone (chunks broke off it and vanish), wide dark cracks run over a dry skin, the mouth is open.
## - The RE-MELT: the upper mass leans to the right, a rope of its cheese reaches over to the spare burner and is held in the flame, then comes back; two teeth grow back held in cheese (BossStandIn.begin_regrow).
## The seal, the cracks and the lean are on the stand-in's body (they move with it); the rope and the chunks are in world coordinates. Water from the cup (`on_water`) and the lid landing (`on_lid_landed`) come
## from their own pieces through the fight. Gray box.

signal state_changed(state_name: String)

const DefScript := preload("res://hazards/boss_shell_def.gd")
const CycleScript := preload("res://hazards/boss_shell_cycle.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
var cycle: CycleScript

var _boss: BossScript = null
var _fight: FightScript = null
var _inside: InsideScript = null
var _game_state: Object = null
var _attacks_fn: Callable = Callable()
var _blocked_fn: Callable = Callable()
var _m: float = 0.1745
var _depth: float = 0.0
var _burner: Object = null
var _flame_h: float = 0.5
var _clock: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# The picture.
var _topping: Object = null
var _parts_built: bool = false
var _skins: Array[MeshInstance3D] = []
var _skin_base: Array[Vector3] = []
var _seal: MeshInstance3D = null
var _seal_radii: Vector3 = Vector3.ONE
var _seal_at: Vector3 = Vector3.ZERO
var _cracks: Array[MeshInstance3D] = []
var _crack_len: Array[float] = []
var _seal_u: float = 0.0
var _hard_u: float = 0.0
var _dry_u: float = 0.0
var _crack_amt: float = 0.0
var _crack_wide: float = 0.0
var _pulse_t: float = -1.0
var _lean_u: float = 0.0
var _rope_u: float = 0.0
var _chunks: Array[Dictionary] = []
var _rope: Node3D = null
var _rope_segments: Array[MeshInstance3D] = []
var _tip: MeshInstance3D = null
var _tip_mat: StandardMaterial3D = null
var _grown: Array[int] = []
var _mat_colour: Color = Color.WHITE


## Built with the stand-in. `attacks_fn` gives the scheduler (null before it is built), `blocked_fn` says whether the tin has landed on the spare burner. Returns false when the parts are not there.
func build(shell_def: DefScript, boss: BossScript, fight: FightScript, inside_node: InsideScript, builder: Node, arena_def: ArenaDefScript, game_state: Object, attacks_fn: Callable, blocked_fn: Callable) -> bool:
	def = shell_def
	_boss = boss
	_fight = fight
	_inside = inside_node
	_game_state = game_state
	_attacks_fn = attacks_fn
	_blocked_fn = blocked_fn
	if def == null or _boss == null or _fight == null or arena_def == null or not builder.has_method("platform"):
		return false
	_burner = builder.call("platform", arena_def.burner_spare_id)
	if _burner == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_shell")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	_flame_h = arena_def.flame_height_m
	_rng.seed = def.crack_seed
	cycle = CycleScript.new(def)
	cycle.changed.connect(_on_changed)
	cycle.remelt_phase_changed.connect(_on_remelt_phase)
	cycle.remelt_finished.connect(_on_remelt_finished)
	cycle.remelt_cancelled.connect(_on_remelt_cancelled)
	return true


func set_enabled(on: bool) -> void:
	enabled = on


func _cm(cm: float) -> float:
	return cm * _m


static func _smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


# --- Reading it (the fight, the way in, the tests) ------------------------------------------------------------------

func state_name() -> String:
	return cycle.state_name() if cycle != null else "off"


func is_active() -> bool:
	return cycle != null and cycle.is_active()


## He can be trapped inside by it (MELTED, HARD).
func is_sealed() -> bool:
	return cycle != null and cycle.is_sealed()


func is_remelting() -> bool:
	return cycle != null and cycle.is_remelting()


## A HARD shell starts no clench (and the mouth is sealed anyway).
func suppresses_clench() -> bool:
	return cycle != null and cycle.state == CycleScript.State.HARD


func remelt_phase_name() -> String:
	return String(CycleScript.Remelt.keys()[cycle.remelt_phase]).to_lower() if cycle != null and cycle.is_remelting() else ""


func seal_amount() -> float:
	return _seal_u


func hard_amount() -> float:
	return _hard_u


func crack_amount() -> float:
	return _crack_amt


func lean_amount() -> float:
	return _lean_u


func rope_amount() -> float:
	return _rope_u


func stretch_value() -> float:
	return _stretch_now()


func chunk_count_now() -> int:
	return _chunks.size()


## The cracks that show now (hairlines in HARD, all of them in CRACKED).
func cracks_visible() -> int:
	var n: int = 0
	for crack: MeshInstance3D in _cracks:
		if crack.visible:
			n += 1
	return n


func skin_colour() -> Color:
	return _mat_colour


func is_seal_visible() -> bool:
	return _seal != null and _seal.visible


func seal_node() -> MeshInstance3D:
	return _seal


func rope_tip() -> MeshInstance3D:
	return _tip


## Where the rope's tip is now (world); INF when there is no rope.
func rope_tip_point() -> Vector3:
	return _tip.global_position if _tip != null and _rope != null and _rope.visible else Vector3.INF


## The spare burner's place the rope reaches (world).
func burner_point() -> Vector3:
	return Vector3((float(_burner.get("left")) + float(_burner.get("right"))) * 0.5, float(_burner.get("top")) + _flame_h * 0.5, _depth * 0.5 + 0.05)


# --- Starting and ending ---------------------------------------------------------------------------------------------

## Phase 2 has begun: "forming" (after the order: the shreds still melt), or a debug start in "melted", "hard" or "cracked" (the look is there at once).
func start(initial: String) -> void:
	if cycle == null:
		return
	var wanted: CycleScript.State = CycleScript.State.FORMING
	match initial:
		"melted":
			wanted = CycleScript.State.MELTED
		"hard":
			wanted = CycleScript.State.HARD
		"cracked":
			wanted = CycleScript.State.CRACKED
	cycle.start(wanted)
	if wanted != CycleScript.State.FORMING:
		_ensure_parts()
		_snap_look()


## The boss is beaten (or this piece is leaving): nothing of it is left.
func clear() -> void:
	if cycle != null:
		cycle.clear()
	for chunk: Dictionary in _chunks:
		if is_instance_valid(chunk["node"]):
			(chunk["node"] as Node).queue_free()
	_chunks.clear()
	_lean_u = 0.0
	_rope_u = 0.0
	_seal_u = 0.0
	_apply_all()
	if is_instance_valid(_boss):
		_boss.set_lean(0.0)


func _exit_tree() -> void:
	if is_instance_valid(_boss):
		_boss.set_lean(0.0)


# --- What the fight asks ---------------------------------------------------------------------------------------------

## A hit on the mouth from `source`: "pass", "stretch", "crack" or "none" (BossShellCycle.hit). A stretch shakes the cheese.
func hit_result(source: String) -> String:
	if cycle == null:
		return "pass"
	var result: String = cycle.hit(source)
	if result == "stretch":
		_pulse_t = 0.0
	return result


## A roll into the mouth from a rim: "enter" or "bounce" (a HARD shell is cracked by it).
func roll_into() -> String:
	if cycle == null:
		return "enter"
	var result: String = cycle.roll_into()
	if result == "bounce" and cycle.state == CycleScript.State.REMELT:
		_pulse_t = 0.0
	return result


## How long a crack leaves the mouth unhurtable, and the alternations the wiggle out of the seal takes (BossFight and BossInside read them).
func crack_grace_s() -> float:
	return def.crack_grace_s


func wiggle_required() -> int:
	return def.wiggle_required


func on_water() -> void:
	if cycle != null:
		cycle.water()


func on_lid_landed() -> void:
	if cycle != null:
		cycle.lid_landed()


# --- Each frame ------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null or cycle == null or not is_instance_valid(_boss) or not is_instance_valid(_fight):
		return
	if _fight.is_beaten():
		if cycle.is_active():
			clear()
		return
	_clock += delta
	if not cycle.is_active():
		return
	var blocked: bool = _blocked_fn.is_valid() and bool(_blocked_fn.call())
	cycle.step(delta, blocked, _fight.is_stunned(), _boss.cheese_melt() >= 0.999)
	_ensure_parts()
	_step_look(delta)
	_step_motion(delta)
	_step_regrow()
	_step_chunks(delta)
	_apply_all()


func _on_changed(from_state: int, to_state: int) -> void:
	var hard: int = int(CycleScript.State.HARD)
	var cracked: int = int(CycleScript.State.CRACKED)
	var remelt: int = int(CycleScript.State.REMELT)
	if to_state == hard or to_state == cracked:
		_fight.end_clench() # the mouth is sealed, or cracked open: no clench is left over
	if to_state == cracked and from_state == hard:
		_spawn_chunks()
	if to_state == remelt:
		if is_instance_valid(_inside):
			_inside.eject() # spat out before it leans
		_fight.end_clench()
	state_changed.emit(cycle.state_name())


func _on_remelt_phase(phase: int) -> void:
	if phase == int(CycleScript.Remelt.RETURN):
		_begin_regrow()


func _on_remelt_finished() -> void:
	_boss.finish_regrow()
	_fight.regrown(_grown.size(), def.heal_cap)
	_grown.clear()
	var attacks: Object = _attacks_fn.call() if _attacks_fn.is_valid() else null
	if attacks != null and is_instance_valid(attacks):
		attacks.call("set_idle_left", def.attack_after_s)


func _on_remelt_cancelled() -> void:
	_boss.set_regrow(0.0) # no healing: whatever had started to grow is gone
	_grown.clear()


## The teeth that grow back: `heal_teeth`, never above the cap (the most recently knocked out first).
func _begin_regrow() -> void:
	var n: int = def.healed_teeth(_fight.teeth)
	var order: Resource = _fight.order_def
	if n <= 0 or order == null:
		_grown = []
		return
	_grown = _boss.begin_regrow(n, order)


func _step_regrow() -> void:
	if cycle.state == CycleScript.State.REMELT and cycle.remelt_phase == CycleScript.Remelt.RETURN and not _grown.is_empty():
		_boss.set_regrow(cycle.remelt_t / maxf(def.return_s, 0.01))


# --- The look --------------------------------------------------------------------------------------------------------

## The target of each look value for the state now (the re-melt keeps the look it started from until the flame has the cheese).
func _look_target(for_state: int) -> Dictionary:
	match for_state:
		int(CycleScript.State.MELTED):
			return {"seal": 1.0, "hard": 0.0, "dry": 0.0, "crack": 0.0, "wide": 0.0}
		int(CycleScript.State.HARD):
			return {"seal": 1.0, "hard": 1.0, "dry": 0.0, "crack": def.crack_hair_frac, "wide": 0.0}
		int(CycleScript.State.CRACKED):
			return {"seal": 0.0, "hard": 1.0, "dry": 1.0, "crack": 1.0, "wide": 1.0}
		int(CycleScript.State.REMELT):
			if cycle.remelt_phase == CycleScript.Remelt.HOLD or cycle.remelt_phase == CycleScript.Remelt.RETURN:
				return _look_target(int(CycleScript.State.MELTED))
			return _look_target(int(cycle.from_state))
	return {"seal": 0.0, "hard": 0.0, "dry": 0.0, "crack": 0.0, "wide": 0.0}


func _step_look(delta: float) -> void:
	var target: Dictionary = _look_target(int(cycle.state))
	var blend: float = def.look_blend_s
	if cycle.state == CycleScript.State.REMELT and cycle.remelt_phase == CycleScript.Remelt.HOLD:
		blend = maxf(def.hold_s * 0.9, 0.05)
	_seal_u = move_toward(_seal_u, float(target["seal"]), delta / maxf(def.seal_s if cycle.state != CycleScript.State.REMELT else blend, 0.01))
	_hard_u = move_toward(_hard_u, float(target["hard"]), delta / maxf(blend, 0.01))
	_dry_u = move_toward(_dry_u, float(target["dry"]), delta / maxf(blend, 0.01))
	_crack_amt = move_toward(_crack_amt, float(target["crack"]), delta / maxf(blend, 0.01))
	_crack_wide = move_toward(_crack_wide, float(target["wide"]), delta / maxf(blend, 0.01))


## A debug start: the look is at its target at once.
func _snap_look() -> void:
	var target: Dictionary = _look_target(int(cycle.state))
	_seal_u = float(target["seal"])
	_hard_u = float(target["hard"])
	_dry_u = float(target["dry"])
	_crack_amt = float(target["crack"])
	_crack_wide = float(target["wide"])
	_apply_all()


func _stretch_now() -> float:
	if _pulse_t < 0.0:
		return 0.0
	return (1.0 - clampf(_pulse_t / maxf(def.stretch_s, 0.01), 0.0, 1.0)) * cos(TAU * def.stretch_hz * _pulse_t)


func _step_motion(delta: float) -> void:
	if _pulse_t >= 0.0:
		_pulse_t += delta
		if _pulse_t >= def.stretch_s:
			_pulse_t = -1.0
	var remelt: bool = cycle.state == CycleScript.State.REMELT
	var phase: CycleScript.Remelt = cycle.remelt_phase
	var lean_to: float = 0.0
	var lean_secs: float = def.cancel_s
	var rope_to: float = 0.0
	var rope_secs: float = def.cancel_s
	if remelt:
		match phase:
			CycleScript.Remelt.LEAN:
				lean_to = 1.0
				lean_secs = def.telegraph_s
			CycleScript.Remelt.REACH:
				lean_to = 1.0
				rope_to = 1.0
				rope_secs = def.reach_s
			CycleScript.Remelt.HOLD:
				lean_to = 1.0
				rope_to = 1.0
			CycleScript.Remelt.RETURN:
				lean_secs = def.return_s
				rope_secs = def.return_s
	_lean_u = move_toward(_lean_u, lean_to, delta / maxf(lean_secs, 0.01))
	_rope_u = move_toward(_rope_u, rope_to, delta / maxf(rope_secs, 0.01))


# --- The parts (built once the shell first shows) -------------------------------------------------------------------

func _ensure_parts() -> void:
	if _parts_built or cycle == null or cycle.state == CycleScript.State.OFF or cycle.state == CycleScript.State.FORMING:
		return
	_topping = _boss.cheese_topping()
	var info: Dictionary = _boss.mouth_info()
	var body: Node3D = _boss.body_node()
	if _topping == null or body == null or info.is_empty() or (_topping.call("skins") as Array).is_empty():
		return
	_parts_built = true
	for skin: Dictionary in (_topping.call("skins") as Array[Dictionary]):
		var node: MeshInstance3D = skin["node"]
		_skins.append(node)
		_skin_base.append(node.scale)
	var rad: Vector3 = info["radii"]
	var margin: float = _cm(def.seal_margin_cm)
	var tooth: float = float(info["tooth_width"])
	_seal_radii = Vector3(rad.x + margin, rad.y + margin, _cm(def.seal_depth_cm))
	_seal_at = (info["at"] as Vector3) + Vector3(0.0, 0.0, tooth * 0.2)
	_seal = MeshInstance3D.new()
	_seal.name = "CheeseSeal"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 28
	sphere.rings = 14
	_seal.mesh = sphere
	_seal.material_override = _topping.call("glossy_material")
	_seal.set_meta("kind", "cheese_seal")
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(_seal)
	_seal.position = _seal_at
	_seal.visible = false
	_build_cracks(body)


func _build_cracks(body: Node3D) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	var mat: StandardMaterial3D = PrologueSetScript.material(def.crack_color)
	var blockers: Array[Dictionary] = _boss.shell_blockers()
	var skins: Array = _topping.call("skins")
	var tries: int = 0
	while _cracks.size() < def.crack_count and tries < def.crack_count * 80:
		tries += 1
		var skin: Dictionary = skins[0] if (skins.size() == 1 or _rng.randf() < 0.75) else skins[1]
		var edge: PackedFloat32Array = skin["edge"]
		var node_scale: Vector3 = (skin["node"] as MeshInstance3D).scale
		var c: Vector3 = skin["c"]
		var col: int = _rng.randi_range(4, edge.size() - 5)
		var lon: float = lerpf(-float(skin["lon_max"]), float(skin["lon_max"]), float(col) / float(edge.size() - 1))
		var lat: float = _rng.randf_range(edge[col] + 0.15, PI * 0.5 - 0.1)
		var p: Vector3 = c + Vector3(node_scale.x * cos(lat) * sin(lon), node_scale.y * sin(lat), node_scale.z * cos(lat) * cos(lon))
		var n: Vector3 = Vector3(sin(lon) * cos(lat) / node_scale.x, sin(lat) / node_scale.y, cos(lon) * cos(lat) / node_scale.z).normalized()
		if n.z < 0.25 or _near_a_part(p, blockers):
			continue
		var along: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		along = along - n * along.dot(n)
		if along.length() < 0.05:
			continue
		along = along.normalized()
		var crack: MeshInstance3D = MeshInstance3D.new()
		crack.name = "CheeseCrack_%d" % _cracks.size()
		crack.mesh = box
		crack.material_override = mat
		crack.set_meta("kind", "cheese_crack")
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(crack)
		var side: Vector3 = along.cross(n).normalized()
		crack.basis = Basis(side, along, n)
		crack.position = p + n * _cm(0.12)
		crack.visible = false
		_cracks.append(crack)
		_crack_len.append(_cm(_rng.randf_range(def.crack_len_cm_min, def.crack_len_cm_max)))


func _near_a_part(p: Vector3, blockers: Array[Dictionary]) -> bool:
	for blocker: Dictionary in blockers:
		if (blocker["rect"] as Rect2).grow(_cm(def.crack_clear_cm)).has_point(Vector2(p.x, p.y)):
			return true
	return false


# --- Showing it ------------------------------------------------------------------------------------------------------

func _apply_all() -> void:
	if not _parts_built or _topping == null or not is_instance_valid(_boss):
		_step_rope()
		return
	var mat: StandardMaterial3D = _topping.call("glossy_material") as StandardMaterial3D
	var active: bool = cycle != null and cycle.state != CycleScript.State.OFF and cycle.state != CycleScript.State.FORMING
	if mat != null and active:
		var col: Color = def.melted_color.lerp(def.hard_color, _hard_u).lerp(def.cracked_color, _dry_u)
		_mat_colour = col
		mat.albedo_color = Color(col.r, col.g, col.b, mat.albedo_color.a)
		mat.roughness = lerpf(def.melted_roughness, def.hard_roughness, _hard_u)
		mat.clearcoat = lerpf(def.melted_clearcoat, def.hard_clearcoat, _hard_u)
	var stretch: float = _stretch_now()
	var melted: bool = cycle != null and cycle.state == CycleScript.State.MELTED
	var wobble: float = def.melted_wobble * sin(TAU * def.melted_wobble_hz * _clock) if melted else 0.0
	if _seal != null:
		_seal.visible = _seal_u > 0.01 and active
		var grow: Vector3 = Vector3.ONE + def.stretch_scale * stretch + Vector3(wobble * 0.3, wobble * 0.3, wobble)
		_seal.scale = Vector3(_seal_radii.x * _seal_u, _seal_radii.y * _seal_u, _seal_radii.z * _seal_u) * grow
	for i: int in _skins.size():
		if is_instance_valid(_skins[i]) and active:
			_skins[i].scale = _skin_base[i] * (Vector3.ONE + def.stretch_scale * (stretch * 0.5) + Vector3(0.0, 0.0, wobble * 0.2))
	var shown: int = ceili(_crack_amt * float(_cracks.size()) - 0.0001)
	var width: float = _cm(lerpf(def.crack_hair_cm, def.crack_wide_cm, _crack_wide))
	for i: int in _cracks.size():
		var crack: MeshInstance3D = _cracks[i]
		crack.visible = active and i < shown
		if crack.visible:
			crack.scale = Vector3(width, _crack_len[i], _cm(0.05))
	if is_instance_valid(_boss):
		_boss.set_lean(def.lean_deg * _smooth(_lean_u))
	_step_rope()


# --- The rope to the spare burner ------------------------------------------------------------------------------------

func _ensure_rope() -> void:
	if _rope != null:
		return
	_rope = Node3D.new()
	_rope.name = "Rope"
	add_child(_rope)
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	cylinder.rings = 1
	var mat: StandardMaterial3D = PrologueSetScript.material(def.rope_color)
	mat.roughness = 0.2
	for i: int in def.rope_segments:
		var segment: MeshInstance3D = MeshInstance3D.new()
		segment.name = "RopePart_%d" % i
		segment.mesh = cylinder
		segment.material_override = mat
		segment.set_meta("kind", "cheese_rope")
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rope.add_child(segment)
		_rope_segments.append(segment)
	_tip = MeshInstance3D.new()
	_tip.name = "RopeTip"
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	_tip.mesh = ball
	_tip_mat = PrologueSetScript.material(def.rope_tip_color)
	_tip_mat.emission_enabled = true
	_tip_mat.emission = def.rope_tip_color
	_tip.material_override = _tip_mat
	_tip.set_meta("kind", "cheese_rope_tip")
	_rope.add_child(_tip)
	_rope.visible = false


func _rope_start() -> Vector3:
	var body: Node3D = _boss.body_node()
	var half: float = _boss.inner_width() * 0.5
	var height: float = _boss.full_height()
	if body == null:
		return Vector3(_boss.centre_x(), _boss.sauce_y() + height * 0.8, 0.0)
	return body.to_global(Vector3(half * 0.45, height * 0.85, 0.0))


func _step_rope() -> void:
	if _rope_u <= 0.001:
		if _rope != null:
			_rope.visible = false
		return
	if cycle == null or def == null or not is_instance_valid(_boss):
		return
	_ensure_rope()
	_rope.visible = true
	var from: Vector3 = _rope_start()
	var to: Vector3 = burner_point()
	var control: Vector3 = (from + to) * 0.5 + Vector3(0.0, def.rope_arc_m, 0.0)
	var reach: float = _smooth(_rope_u)
	var thick: float = _cm(def.rope_thick_cm)
	var count: int = _rope_segments.size()
	var prev: Vector3 = from
	for k: int in count:
		var t: float = reach * float(k + 1) / float(count)
		var at: Vector3 = _bezier(from, control, to, t)
		at.z = lerpf(from.z, to.z, t * t)
		var segment: MeshInstance3D = _rope_segments[k]
		var span: Vector3 = at - prev
		var length: float = maxf(span.length(), 0.001)
		var up: Vector3 = span / length
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var width: float = lerpf(thick, thick * 0.45, float(k) / float(maxi(count - 1, 1)))
		segment.global_transform = Transform3D(Basis(side * width, up * length, side.cross(up).normalized() * width), (prev + at) * 0.5)
		prev = at
	var held: bool = cycle.state == CycleScript.State.REMELT and cycle.remelt_phase == CycleScript.Remelt.HOLD
	_tip.global_position = prev
	_tip.scale = Vector3.ONE * thick * 0.9
	_tip_mat.emission_energy_multiplier = (1.4 + 0.8 * sin(_clock * def.rope_tip_flicker_hz * TAU)) if held else 0.8


static func _bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return a * (u * u) + b * (2.0 * u * t) + c * (t * t)


# --- The chunks that break off ----------------------------------------------------------------------------------------

func _spawn_chunks() -> void:
	if not _parts_built or not is_instance_valid(_boss):
		return
	var body: Node3D = _boss.body_node()
	if body == null:
		return
	var mat: StandardMaterial3D = PrologueSetScript.material(def.hard_color)
	for i: int in def.chunk_count:
		var size: float = _cm(_rng.randf_range(def.chunk_cm.x, def.chunk_cm.y))
		var node: MeshInstance3D = MeshInstance3D.new()
		node.name = "CheeseChunk_%d" % i
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(size, size * _rng.randf_range(0.5, 1.0), size * 0.6)
		node.mesh = box
		node.material_override = mat
		node.set_meta("kind", "cheese_chunk")
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var local: Vector3 = _seal_at + Vector3(_rng.randf_range(-0.8, 0.8) * _seal_radii.x, _rng.randf_range(-0.8, 0.8) * _seal_radii.y, _seal_radii.z * 0.8)
		node.global_position = body.to_global(local)
		var vel: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0) * def.chunk_speed_m_s, _rng.randf_range(0.2, 1.0) * def.chunk_speed_m_s, _rng.randf_range(0.2, 1.0) * def.chunk_speed_m_s * 0.5)
		_chunks.append({"node": node, "vel": vel, "t": 0.0, "spin": Vector3(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0))})


func _step_chunks(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for chunk: Dictionary in _chunks:
		var node: MeshInstance3D = chunk["node"]
		if not is_instance_valid(node):
			continue
		var t: float = float(chunk["t"]) + delta
		chunk["t"] = t
		if t >= def.chunk_life_s:
			node.queue_free() # it vanishes
			continue
		var vel: Vector3 = chunk["vel"]
		vel.y -= def.chunk_gravity_m_s2 * delta
		chunk["vel"] = vel
		node.global_position += vel * delta
		node.rotation += (chunk["spin"] as Vector3) * delta
		node.scale = Vector3.ONE * clampf(1.0 - (t - def.chunk_life_s * 0.4) / maxf(def.chunk_life_s * 0.6, 0.01), 0.01, 1.0)
		keep.append(chunk)
	_chunks = keep
