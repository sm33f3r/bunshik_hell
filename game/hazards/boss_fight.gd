extends Node3D
## The cheese-rabokki boss's fight core (task 3d-1; data: BossStandInDef, "The mouth", "The eyes follow him", "Being absorbed"). No attacks yet. It owns the boss's health, which is the number of captive
## rice-cake teeth left in the mouth (the stand-in draws them; there is no health bar), and the three things around it:
## - Hits. A ROLL from a pan rim into the mass takes him inside (BossInside) and knocks one tooth loose in the same action; a SLAM beside the mass's face (from outside) or the mid-air roll inside knocks one
##   loose. Stomping and plain contact do nothing. After a hit the mouth cannot be hurt for `hit_invulnerable_s` and flashes. A tooth that is out flies in a lob to the counter or the range's top, on
##   the side he hit from, and lies there (not solid). At 0 teeth GameState.boss_defeated is set; KitchenArena swaps in the defeated picture (no cutscene here).
## - The eyes: both yolks shift toward him (toward the spot inside the pan while he is inside).
## - Absorbing: inside the boss the meter fills in `absorb_fill_s` and drains `absorb_drain_mult` times as fast once he is out. Shown as a ghost of him through the mass, sinking and going red. Full: he
##   melts into the blob for `absorb_melt_s`, then dies. A death rebuilds the arena, and with it this node: 24 teeth (or --boss-teeth), the meter at 0, no loose teeth.
## It stands in world coordinates, like the cooking. KitchenArena makes it with the stand-in and frees it with the section.

signal tooth_knocked(left: int, source: String)
signal absorbed
## Task 3d-4: the phase changed (the cheese order is over, or a debug start began in phase 2).
signal phase_changed(phase: int)

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## The teeth still in the mouth: the boss's health.
var teeth: int = 0
## Seconds the mouth is still invulnerable.
var invulnerable_left: float = 0.0
## 0..1; full = absorbed.
var absorb: float = 0.0
## He is melting (the meter was full): the seconds it has run.
var melting: bool = false
var melt_t: float = 0.0
## Task 3d-2c: the mouth is clenched after he comes out (the seconds it still is), and whether the entry's invulnerability may still be passed by the first mid-air roll.
var clench_left: float = 0.0
var _entry_grace: bool = false
## Task 3d-3a: the noodles hang limp (water) for this many more seconds, and the boss's sight (set by the arena; null = none), which makes the yolks swing while he is blind.
var limp_left: float = 0.0
var sight: Object = null
## Task 3d-3b: the lid's steam stun (hazards/boss_lid.gd; null = none). While it stuns him every hit takes `teeth_multiplier()` times its teeth (never more than are left) and no clench starts.
var stun: Object = null
## Task 3d-4 (the cheese order, data/arena/cheese_order.tres): the boss's phase (1, then 2 once the order is over; 3d-5 reads it). `order_def` is the order's data and `order_hook` what a hit that leaves
## `teeth_trigger` teeth calls (both set by KitchenArena before the fight is built; with no hook no hit is held back). `order_running` = the scene is on: no hit lands and the fight's timers are held.
## `order_done` = it has played in this life (a death builds this node anew: phase 1, all the teeth, no cheese).
var phase: int = 1
var order_def: Resource = null
var order_hook: Callable = Callable()
var order_running: bool = false
var order_done: bool = false
## Task 3d-5a (the cheese shell, hazards/boss_shell.gd; null = none): in phase 2 it decides what a hit does (MELTED: nothing is lost, the cheese stretches; HARD: it cracks; CRACKED: as in phase 1), whether a roll from
## a rim lets him in, whether he is trapped inside, and (the re-melt) whether anything lands at all. Set by KitchenArena.
var shell: Object = null

var _arena: ArenaDefScript
var _boss: BossScript
var _inside: InsideScript
var _game_state: Object = null
var _wall_l: Object = null
var _wall_r: Object = null
var _stove: Object = null
var _counter: Object = null
var _step_one: Object = null
var _m: float = 0.1745
var _knocked: int = 0
var _flying: Array[Dictionary] = []
var _landed: Array[MeshInstance3D] = []
var _ghost: MeshInstance3D = null
var _ghost_mat: StandardMaterial3D = null
var _ghost_nub: MeshInstance3D = null
var _ghost_outline: MeshInstance3D = null
var _player: Node3D = null
var _killed: bool = false


## Built with the stand-in. Returns false when the arena's parts are not there.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript, boss: BossScript, inside_node: InsideScript, game_state: Object) -> bool:
	def = boss_def
	_arena = arena_def
	_boss = boss
	_inside = inside_node
	_game_state = game_state
	if def == null or _arena == null or _boss == null or not builder.has_method("platform"):
		return false
	_wall_l = builder.call("platform", _arena.pan_wall_left_id)
	_wall_r = builder.call("platform", _arena.pan_wall_right_id)
	_stove = builder.call("platform", _arena.stove_platform_id)
	_counter = builder.call("platform", _arena.counter_platform_id)
	if not _arena.shelf_step_ids.is_empty():
		_step_one = builder.call("platform", _arena.shelf_step_ids[0])
	if _wall_l == null or _wall_r == null or _stove == null or _counter == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	add_to_group("boss_fight")
	_m = float(builder.get("m_per_cm"))
	teeth = def.teeth_total
	var debug_teeth: int = int(game_state.get("debug_boss_teeth")) if game_state != null else -1
	if debug_teeth >= 1:
		teeth = mini(debug_teeth, def.teeth_total) # --boss-teeth=N (debug builds): the fight starts with N
	# --boss-shell=<melted|hard|cracked> (debug builds, task 3d-5a): phase 2 from the start in that state; with no --boss-teeth it has the teeth phase 2 starts with (the trigger and those that grow back).
	var shell_arg: String = def.debug_shell(String(game_state.get("debug_boss_shell")), String(game_state.get("debug_boss_attack"))) if game_state != null else ""
	var shell_forced: bool = order_def != null and def.shell != null and ["melted", "hard", "cracked"].has(shell_arg)
	if shell_forced and debug_teeth < 1:
		teeth = mini(int(order_def.get("teeth_trigger")) + int(order_def.get("teeth_regrow")), def.teeth_total)
	_boss.set_teeth_left(teeth)
	if order_def != null and (shell_forced or (debug_teeth >= 1 and teeth <= int(order_def.get("teeth_trigger")))):
		order_done = true # --boss-teeth=N of the trigger or fewer: phase 2 from the start, the cheese on and fully melted, no scene
		phase = int(order_def.get("phase_after"))
		_boss.set_cheese_done(order_def) # (all poured and fully melted: the melt value is 1)
	_build_ghost()
	if _inside != null:
		_inside.fight = self
		_inside.entered.connect(_on_entered)
		_inside.air_rolled.connect(_on_air_rolled)
		_inside.left.connect(_on_left)
	return true


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (tests, the arena) --------------------------------------------------------------------------

## The teeth that lie on the counter or the range (landed) and those still in the air.
func loose_teeth() -> Array[MeshInstance3D]:
	return _landed


func flying_teeth() -> int:
	return _flying.size()


func is_invulnerable() -> bool:
	return invulnerable_left > 0.0


## The mouth is clenched (he came out less than `clench_s` ago): a roll into it bounces off.
func is_clenched() -> bool:
	return clench_left > 0.0


func is_beaten() -> bool:
	return _game_state != null and bool(_game_state.get("boss_defeated"))


## The ghost of him inside (null before it is built).
func ghost() -> MeshInstance3D:
	return _ghost


# --- Hits ---------------------------------------------------------------------------------------------------

## A hit on the mouth (`source`: "roll_in", "air_roll", "slam"), from the side `from_side` (-1 = left, +1 = right). False when it does nothing (invulnerable, beaten, not risen, off).
func hit(source: String, from_side: float) -> bool:
	var grace: bool = source == "air_roll" and _entry_grace # the roll in's invulnerability does not stop the first mid-air roll
	if not enabled or order_running or is_beaten() or (invulnerable_left > 0.0 and not grace) or teeth <= 0 or not is_instance_valid(_boss) or _boss.rise < 0.999:
		return false
	if is_instance_valid(shell):
		# Task 3d-5a: the cheese shell decides first. A stretch (MELTED) and the re-melt take no tooth and do nothing else; a crack (HARD) takes none either, but the mouth cannot be hurt for a moment.
		match String(shell.call("hit_result", source)):
			"stretch", "none":
				return false
			"crack":
				invulnerable_left = float(shell.call("crack_grace_s"))
				_entry_grace = false
				_boss.set_flash(true)
				_boss.jolt()
				return true
	var per_hit: int = maxi(def.air_roll_teeth if source == "air_roll" else def.teeth_per_hit, 1)
	if is_stunned():
		per_hit *= maxi(int(stun.call("teeth_multiplier")), 1) # the lid's stun: double teeth (the mid-air roll 4)
	var count: int = mini(per_hit, teeth)
	var floor_teeth: int = order_floor()
	if floor_teeth > 0 and teeth > floor_teeth:
		count = mini(count, teeth - floor_teeth) # task 3d-4: no hit takes the teeth below the cheese order's trigger before it has played (below it already, nothing can be held back: a hit lands as ever)
	for i: int in count:
		var at: Vector3 = _boss.knock_tooth()
		if at != Vector3.INF:
			_launch(at, from_side)
	teeth -= count
	invulnerable_left = def.hit_invulnerable_s # (from here on every hit keeps the normal one)
	_entry_grace = source == "roll_in"
	_boss.set_flash(true)
	_boss.jolt()
	if source == "air_roll" and is_instance_valid(_inside):
		_inside.note_attack_landed()
	tooth_knocked.emit(teeth, source)
	if teeth <= 0:
		_game_state.set("boss_defeated", true) # KitchenArena swaps in the defeated picture; the spill's trigger is armed
	elif floor_teeth > 0 and teeth <= floor_teeth:
		order_running = true # the cheese order (task 3d-4): from this hit on nothing lands until it is over
		order_hook.call()
	return true


# --- The cheese order (task 3d-4) ---------------------------------------------------------------------------

## The teeth no hit may go below now (0 = no limit): the order's trigger until it has played, when something is there to play it.
func order_floor() -> int:
	if order_def == null or not order_hook.is_valid() or phase != 1 or order_done:
		return 0
	return int(order_def.get("teeth_trigger"))


func is_phase_two() -> bool:
	return phase >= 2


## The scene starts: the mouth opens, nothing flashes, the hit's invulnerability is over, he is out of the absorb meter. (The other timers are held by KitchenArena.)
func prepare_order() -> void:
	invulnerable_left = 0.0
	_entry_grace = false
	absorb = 0.0
	melting = false
	if is_instance_valid(_boss):
		_boss.set_flash(false)
	_end_clench()


## The scene is over: the teeth that grew back count, the phase is the next one, and hits land again.
func complete_order(regrown: int) -> void:
	teeth = mini(teeth + maxi(regrown, 0), def.teeth_total)
	phase = int(order_def.get("phase_after")) if order_def != null else 2
	order_done = true
	order_running = false
	phase_changed.emit(phase)


## Task 3d-3a: water on the noodles. They hang limp for `seconds` (a new soaking starts the time again) and the mouth hangs slack: a clench ends at once, and none starts while they are limp.
func soak(seconds: float) -> void:
	if not enabled or is_beaten() or not is_instance_valid(_boss) or _boss.rise < 0.999:
		return
	if is_instance_valid(shell):
		shell.call("on_water") # task 3d-5a: water hardens a MELTED shell at once
	limp_left = maxf(seconds, 0.0)
	_boss.set_limp(limp_left > 0.0)
	_end_clench()


func is_limp() -> bool:
	return limp_left > 0.0


## Task 3d-3b: the lid is on the mass and stuns it (the mouth hangs open, hits take double teeth, no clench).
func is_stunned() -> bool:
	return stun != null and is_instance_valid(stun) and bool(stun.call("is_stunned"))


## Task 3d-5a (the cheese shell): the state's name ("off" without a shell), whether he is sealed in if he is inside, whether the re-melt is on (no attack, nothing lands), what a roll into the mouth from a rim
## does ("enter" or "bounce"; a HARD shell is cracked by it), the lid landing, and the teeth that grew back (never above `cap`).
func shell_state() -> String:
	return String(shell.call("state_name")) if is_instance_valid(shell) else "off"


func shell_sealed() -> bool:
	return is_instance_valid(shell) and bool(shell.call("is_sealed"))


func is_remelting() -> bool:
	return is_instance_valid(shell) and bool(shell.call("is_remelting"))


func shell_roll_into() -> String:
	return String(shell.call("roll_into")) if is_instance_valid(shell) else "enter"


func wiggle_required() -> int:
	return int(shell.call("wiggle_required")) if is_instance_valid(shell) else 0


func on_lid_landed() -> void:
	if is_instance_valid(shell):
		shell.call("on_lid_landed")


func regrown(count: int, cap: int) -> void:
	teeth = mini(teeth + maxi(count, 0), maxi(cap, teeth))


## The mouth opens now, whatever it was doing (the lid came down).
func end_clench() -> void:
	_end_clench()


## He is out: the mouth clenches for `clench_s` (not while it hangs slack).
func _on_left(_side: float) -> void:
	if limp_left > 0.0 or is_stunned():
		return
	if is_instance_valid(shell) and bool(shell.call("suppresses_clench")):
		return # task 3d-5a: no clench while the shell is HARD
	clench_left = def.clench_s
	if is_instance_valid(_boss):
		_boss.set_clench(true, false)


func _end_clench() -> void:
	clench_left = 0.0
	if is_instance_valid(_boss):
		_boss.set_clench(false, false)


func _on_entered(side: float) -> void:
	if is_instance_valid(_inside) and _inside.entry_by_grab:
		return # task 3d-5b: pulled in by the cheese grab: no roll in, so no tooth and no crack
	hit("roll_in", side)


## The mid-air roll inside reached the teeth (from behind).
func _on_air_rolled() -> void:
	if is_instance_valid(_inside):
		hit("air_roll", _inside.side)


## A slam beside the mass's face from outside (he is on a rim, within reach of the face).
func _on_player_slammed() -> void:
	if not enabled or not is_instance_valid(_boss) or _boss.rise < 0.999 or (is_instance_valid(_inside) and _inside.inside) or not is_instance_valid(_player):
		return
	var half: float = _boss.inner_width() * 0.5
	var x: float = _player.global_position.x
	var side: float = 0.0
	var gap: float = INF
	var rim: Object = null
	if x < _boss.centre_x() - half:
		side = -1.0
		gap = (_boss.centre_x() - half) - (x + def.body_half_width_m)
		rim = _wall_l
	elif x > _boss.centre_x() + half:
		side = 1.0
		gap = (x - def.body_half_width_m) - (_boss.centre_x() + half)
		rim = _wall_r
	if rim == null or gap > def.enter_reach_m:
		return
	var feet: float = _player.global_position.y - float(_player.get("body_half_height"))
	if absf(feet - float(rim.get("top"))) > def.enter_rim_window_m:
		return
	hit("slam", side)


# --- The flight of a loose tooth ---------------------------------------------------------------------------

## Out of the mouth at `from`: a lob toward the side `side` onto the counter or the range's top.
func _launch(from: Vector3, side: float) -> void:
	var slot: int = _knocked % maxi(def.landing_slots, 1)
	_knocked += 1
	var radius: float = def.tteok_diameter_cm * _m * 0.5
	var land_x: float
	if side < 0.0:
		land_x = float(_wall_l.get("left")) - def.landing_gap_m - float(slot) * def.landing_spacing_m
	else:
		land_x = float(_wall_r.get("right")) + def.landing_gap_m + float(slot) * def.landing_spacing_m
		if _step_one != null:
			land_x = minf(land_x, float(_step_one.get("left")) - radius)
	var surface: float = float(_stove.get("top")) if land_x >= float(_stove.get("left")) else float(_counter.get("top"))
	var land: Vector3 = Vector3(land_x, surface + radius, from.z)
	var dx: float = land.x - from.x
	var dy: float = land.y - from.y
	var g: float = def.tooth_gravity_m_s2
	var s: float = def.launch_speed_m_s
	var disc: float = s * s * s * s - g * (g * dx * dx + 2.0 * dy * s * s)
	var angle: float = PI * 0.25
	if disc >= 0.0 and absf(dx) > 0.001:
		angle = atan((s * s + sqrt(disc)) / (g * absf(dx))) # the lob (the high arc: it clears the pan's wall)
	var vel: Vector3 = Vector3(signf(dx) * s * cos(angle), s * sin(angle), 0.0)
	var flight: float = (vel.y + sqrt(maxf(vel.y * vel.y - 2.0 * g * dy, 0.0))) / g
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "LooseTooth_%d" % _knocked
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = def.tteok_length_cm * _m
	capsule.radial_segments = 10
	capsule.rings = 4
	mesh.mesh = capsule
	mesh.material_override = PrologueSetScript.material(def.tteok_color)
	mesh.set_meta("kind", "loose_tooth")
	mesh.set_meta("real_cm", Vector2(def.tteok_length_cm, def.tteok_diameter_cm))
	add_child(mesh)
	mesh.global_position = from
	_flying.append({"node": mesh, "from": from, "vel": vel, "t": 0.0, "T": maxf(flight, 0.05), "land": land, "dir": -signf(dx)})


func _step_flight(delta: float) -> void:
	var still: Array[Dictionary] = []
	for shot: Dictionary in _flying:
		var node: MeshInstance3D = shot["node"]
		if not is_instance_valid(node):
			continue
		var t: float = float(shot["t"]) + delta
		shot["t"] = t
		var from: Vector3 = shot["from"]
		var vel: Vector3 = shot["vel"]
		if t >= float(shot["T"]):
			node.global_position = shot["land"]
			node.rotation = Vector3(0.0, 0.0, PI * 0.5) # lying on its side
			_landed.append(node)
			continue
		node.global_position = from + vel * t + Vector3(0.0, -0.5 * def.tooth_gravity_m_s2 * t * t, 0.0)
		node.rotation.z = float(shot["dir"]) * def.tooth_spin_rad_s * t
		still.append(shot)
	_flying = still


# --- Each frame ---------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled or def == null:
		return
	_watch_player()
	_step_flight(delta)
	_step_clench(delta)
	_step_limp(delta)
	if invulnerable_left > 0.0:
		invulnerable_left = maxf(invulnerable_left - delta, 0.0)
		if invulnerable_left <= 0.0:
			_entry_grace = false
			if is_instance_valid(_boss):
				_boss.set_flash(false)
	if not is_instance_valid(_boss):
		_update_ghost(false)
		return
	_aim_eyes(delta)
	_step_absorb(delta)
	_update_ghost(is_instance_valid(_inside) and _inside.inside and is_instance_valid(_player))


## Task 3d-3a: the soaked noodles dry (or the boss is beaten and they are as they were).
func _step_limp(delta: float) -> void:
	if limp_left <= 0.0:
		return
	limp_left = 0.0 if is_beaten() else maxf(limp_left - delta, 0.0)
	if limp_left <= 0.0 and is_instance_valid(_boss):
		_boss.set_limp(false)


func _step_clench(delta: float) -> void:
	if clench_left <= 0.0:
		return
	if is_beaten() or (is_instance_valid(_player) and String(_player.call("state_name")) == "dead"):
		_end_clench() # a death or the boss's end clears it
		return
	clench_left = maxf(clench_left - delta, 0.0)
	if clench_left <= 0.0:
		_end_clench()
	elif is_instance_valid(_boss):
		_boss.set_clench(true, clench_left <= def.clench_wobble_s)


func _watch_player() -> void:
	if is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if _player != null and _player.has_signal("slammed") and not _player.is_connected("slammed", _on_player_slammed):
		_player.connect("slammed", _on_player_slammed)


func _exit_tree() -> void:
	if is_instance_valid(_player) and _player.is_connected("slammed", _on_player_slammed):
		_player.disconnect("slammed", _on_player_slammed)


func _aim_eyes(delta: float) -> void:
	if sight != null and is_instance_valid(sight) and bool(sight.call("is_blind")):
		_boss.swing_eyes(float(sight.get("blind_t"))) # blind: the yolks swing about wildly (task 3d-3a)
		return
	var target: Vector3 = Vector3(_boss.centre_x(), _boss.sauce_y() + 1.0, 0.0)
	if is_instance_valid(_inside) and _inside.inside and is_instance_valid(_player):
		target = _inside.inside_spot(_player) # (the spot inside the pan, whatever his hop)
	elif is_instance_valid(_player):
		target = _player.global_position
	_boss.aim_eyes(target, delta)


func _inside_now() -> bool:
	return is_instance_valid(_inside) and _inside.inside


func _step_absorb(delta: float) -> void:
	if is_beaten() or _killed:
		return
	if melting:
		melt_t += delta
		if melt_t >= def.absorb_melt_s:
			_die()
		return
	if _inside_now():
		absorb = minf(absorb + delta / maxf(def.absorb_fill_s, 0.01), 1.0)
		if absorb >= 1.0:
			melting = true
			melt_t = 0.0
			_inside.locked = true
			_inside.hide_on_death = true
			absorbed.emit()
	else:
		absorb = maxf(absorb - delta * def.absorb_drain_mult / maxf(def.absorb_fill_s, 0.01), 0.0)


## The blob has him: he dies (the arena is rebuilt for his next life).
func _die() -> void:
	_killed = true
	if is_instance_valid(_player):
		_player.call("kill")


# --- The ghost of him inside (gray box) ------------------------------------------------------------------

func _build_ghost() -> void:
	_ghost = MeshInstance3D.new()
	_ghost.name = "InsideGhost"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	_ghost.mesh = sphere
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.no_depth_test = true # seen through the mass
	_ghost_mat.albedo_color = def.ghost_color
	_ghost.material_override = _ghost_mat
	_ghost.visible = false
	_ghost_outline = MeshInstance3D.new()
	_ghost_outline.name = "Outline"
	_ghost_outline.mesh = sphere
	_ghost_outline.scale = Vector3.ONE * def.ghost_outline_scale
	var outline_mat: StandardMaterial3D = StandardMaterial3D.new()
	outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT # the hull seen from inside: a rim around the ghost
	outline_mat.no_depth_test = true
	outline_mat.albedo_color = def.ghost_outline_color
	_ghost_outline.material_override = outline_mat
	_ghost.add_child(_ghost_outline)
	_ghost_nub = MeshInstance3D.new()
	_ghost_nub.name = "Nub"
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.9, 0.35, 0.35)
	_ghost_nub.mesh = box
	_ghost_nub.position = Vector3(0.0, 0.9, 0.0)
	var nub_mat: StandardMaterial3D = StandardMaterial3D.new()
	nub_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nub_mat.no_depth_test = true
	nub_mat.albedo_color = Color(0.1, 0.1, 0.1, 1)
	_ghost_nub.material_override = nub_mat
	_ghost_nub.visible = false
	_ghost.add_child(_ghost_nub)
	add_child(_ghost)


func _update_ghost(show: bool) -> void:
	if _ghost == null:
		return
	_ghost.visible = show
	if is_instance_valid(_boss):
		_boss.set_see_through(show) # the front of the mass shows him and the back of the teeth
	if not show:
		return
	var half_h: float = float(_player.get("body_half_height"))
	var sink: float = def.absorb_sink_m * absorb
	var scale_f: float = 1.0
	if melting:
		var u: float = clampf(melt_t / maxf(def.absorb_melt_s, 0.01), 0.0, 1.0)
		sink += def.melt_sink_m * u
		scale_f = lerpf(1.0, def.melt_end_scale, u)
	var rolling: bool = is_instance_valid(_inside) and _inside.air_rolling
	var progress: float = _inside.air_roll_progress() if is_instance_valid(_inside) else 0.0
	var squash_u: float = 0.0
	if is_instance_valid(_inside) and _inside.squash_left > 0.0:
		squash_u = clampf(_inside.squash_left / maxf(def.air_roll_squash_s, 0.01), 0.0, 1.0)
	var size: Vector3 = Vector3(half_h * 1.2, half_h, half_h) * scale_f
	var at: Vector3 = _player.global_position + Vector3(0.0, -sink, 0.0)
	if rolling:
		# Curled into a ball, tumbling fast about the sideways axis toward the teeth (the front).
		var ball: float = half_h * def.air_roll_curl
		size = Vector3(ball, ball, ball) * scale_f
		at.z += def.air_roll_reach_m * progress
		_ghost.rotation = Vector3(def.air_roll_spin_rad_s * _inside.air_roll_t, 0.0, 0.0)
	else:
		_ghost.rotation = Vector3.ZERO
		if squash_u > 0.0:
			# The impact: flat and wide, easing back.
			size = Vector3(size.x * (1.0 + def.air_roll_squash * squash_u), size.y * (1.0 - def.air_roll_squash * squash_u), size.z * (1.0 + def.air_roll_squash * squash_u))
			at.z += def.air_roll_reach_m
	_ghost.global_position = at
	_ghost.scale = size
	if _ghost_nub != null:
		_ghost_nub.visible = rolling # the mark that makes the tumble readable
	_ghost_mat.albedo_color = def.ghost_color.lerp(def.absorb_tint, absorb)
