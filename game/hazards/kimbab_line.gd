extends Node3D
## The kimbab prep line of K2 and its one cook. The stations of kimbab_line_def stand on the counter in their data order,
## left to right, and the cook's two hands work them one at a time, then walk back and start over, for ever:
##   rice      a tub he pats, and a patch of spread sticky rice (the gum's stick: wiggle / timeout / jump over)
##   fillings  piles of strips as stepping platforms (one slippery, one springy)
##   mat       a sheet of 김 on a bamboo mat: the hands take its edge (the telegraph), roll it up, press, and carry the
##             roll to the knife. Whoever is on the sheet as it closes is rolled inside: he wiggles out of the roll's end,
##             or is sliced when the knife comes down on it (death, or damage and spat onto the floor: sliced_kills)
##   knife     the roll is chopped on a beat, each chop with its shadow first; the slices stand as platforms until the
##             hand sweeps them off. The knife cuts enemies too (the reaction table's "stab")
##   uncut     finished rolls go to a tray. Sometimes (seeded) one comes alive as the knife work begins and charges
##             along the counter (enemies/kimbab_roll_uncut.gd); the knife cuts it into a 김밥 slice train
## The node is a spawn of its section: its origin is the line's left end on the counter's top, and each life builds a new
## one, rolled from the run's seed and the life (every random number comes from `rng` or the clogs' own streams).
## `step()` is the whole clock.

signal station_entered(index: int, kind: String)
signal rolled_inside
signal wiggled_out
signal sliced
signal chopped(index: int)
signal slices_swept
signal uncut_woke(roll: Node3D)
signal train_cut(train: Node3D)

enum Phase { START, WALK, WORK, MAT_TELEGRAPH, MAT_ROLL, MAT_PRESS, CARRY, KNIFE_SET, KNIFE_CHOP, KNIFE_LINGER, KNIFE_SWEEP }

const LineDefScript := preload("res://hazards/kimbab_line_def.gd")
const StationDefScript := preload("res://hazards/kimbab_station_def.gd")
const StripDefScript := preload("res://hazards/kimbab_strip_def.gd")
const CookScript := preload("res://hazards/kimbab_cook.gd")
const FeetScript := preload("res://hazards/kimbab_cook_feet.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const UncutRollScript := preload("res://enemies/kimbab_roll_uncut.gd")
const Layers := preload("res://systems/layers.gd")
const GumPatchScene: PackedScene = preload("res://hazards/gum_patch.tscn")

const SOLID_DEPTH_M: float = 2.4
## Half the body's length and height, when it cannot be asked.
const BODY_HALF_X: float = 0.48
const BODY_HALF_Y: float = 0.32
const BAMBOO: Color = Color(0.78, 0.66, 0.38)
const BAMBOO_DARK: Color = Color(0.58, 0.47, 0.24)
const NORI: Color = Color(0.09, 0.15, 0.1)
const RICE: Color = Color(0.96, 0.95, 0.9)
const STEEL: Color = Color(0.5, 0.53, 0.58)
const WOOD: Color = Color(0.86, 0.72, 0.5)
const SHADOW: Color = Color(0.08, 0.0, 0.0, 0.62)
const SHADOW_LINE: Color = Color(0.95, 0.12, 0.08, 0.95)
const OUTLINE: Color = Color(1.0, 0.55, 0.15, 0.55)
## Seconds the rolled-up shake lasts after a wiggle.
const SHAKE_S: float = 0.2
const FILL_COLORS: Array[Color] = [Color(0.95, 0.8, 0.15), Color(0.3, 0.6, 0.2), Color(0.9, 0.45, 0.4)]

@export var def: LineDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0
## false: the cook stands still (tests).
@export var enabled: bool = true

var cook: CookScript
var feet: FeetScript
## World places.
var left_x: float = 0.0
var counter_y: float = 0.0
var floor_y: float = 0.0
## Each station's x range on the counter, in the data's order.
var spans: Array[Vector2] = []

var phase: Phase = Phase.START
## Seconds into the phase, and how long it lasts (rolled).
var clock: float = 0.0
var duration: float = 0.0
var station: int = 0
var cycles: int = 0
## The kinds of station the hands worked, in order; every rolled duration.
var visited: Array[String] = []
var rolled_durations: Array[float] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

## The knife's beat: which chop, and how long this beat is.
var chop_index: int = 0
var beat: float = 1.1
var struck: bool = false
var chops_done: int = 0

## Rolled inside: who, and his wiggle.
var captive: Node3D = null
var wiggle: WiggleScript = null
var captures: int = 0
var wiggle_outs: int = 0
var times_sliced: int = 0
## "" (none) | "mat" | "hands" | "board"
var roll_at: String = ""
var tray_has_roll: bool = true
var uncut_left: float = -1.0
var uncut_roll: UncutRollScript = null
var uncut_wakes: int = 0
var trains_cut: int = 0
var slices: Array[StaticBody3D] = []

## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

## The ends of the counter (world x): the uncut roll falls off past them.
var counter_left: float = -INF
var counter_right: float = INF

var _builder: Node = null
var _section_id: String = ""
var _root: Node3D
var _strip_spans: Array[Vector2] = []
var _strip_tops: Array[float] = []
var _tub: Vector2
var _tub_top: float = 0.0
var _patch: Area3D
var _mat_flat: Node3D
var _mat_flap: Node3D
var _mat_wrap: Node3D
var _roll_visual: Node3D
var _roll_center: Vector3
var _roll_length: float = 0.0
var _tray_body: StaticBody3D
var _tray_visual: Node3D
var _tray_face: Node3D
var _shadow: MeshInstance3D
var _outline: Node3D
var _shake: float = 0.0
var _last_dir: float = 1.0
var _spitting: Node3D = null
var _spit_clock: float = 0.0
var _spit_from: Vector3
var _spit_to: Vector3
var _carry_from: int = 0
var _time: float = 0.0
var _built: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("kimbab_lines")


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out.
func bind_section(builder: Node, section_id: String, life: int) -> void:
	_builder = builder
	_section_id = section_id
	var platform_id: String = String((get_meta("entry") as Resource).get("platform_id"))
	var counter: Object = builder.call("platform", platform_id)
	var depth: float = float(builder.get("depth_m"))
	var back_z: float = depth * 0.5 - maxf(float((counter.get("def") as Resource).get("depth_cm")) * _scale(), depth)
	counter_left = float(counter.get("left"))
	counter_right = float(counter.get("right"))
	setup(global_position.x, float(counter.get("top")), float(builder.call("floor_top_at", global_position.x)), back_z,
		int(builder.call("run_seed")), life)


## Builds the stations, the cook and his clogs at these world places and seeds every roll. Tests call it without a scene.
func setup(p_left_x: float, p_counter_y: float, p_floor_y: float, p_back_z: float, seed_value: int, life: int) -> void:
	if _built or def == null:
		return
	_built = true
	m_per_cm = _scale()
	left_x = p_left_x
	counter_y = p_counter_y
	floor_y = p_floor_y
	rng.seed = SpawnPickScript.mix(seed_value, "kimbab_line", life)
	for span: Vector2 in def.station_spans_cm():
		spans.append(Vector2(left_x + _cm(span.x), left_x + _cm(span.y)))
	_root = Node3D.new()
	_root.name = "World"
	add_child(_root)
	_root.top_level = true
	_root.transform = Transform3D.IDENTITY
	for i: int in def.stations.size():
		match def.stations[i].kind:
			"rice":
				_build_rice(spans[i])
			"fillings":
				_build_fillings(spans[i])
			"mat":
				_build_mat(spans[i])
			"knife":
				_build_board(spans[i])
			"uncut":
				_build_tray(spans[i])
	feet = FeetScript.new()
	feet.name = "Clogs"
	feet.def = def.clog
	feet.m_per_cm = m_per_cm
	feet.stride_m = _cm(def.stride_cm)
	feet.shift_m = _cm(def.shift_cm)
	feet.position = Vector3(station_x(0), floor_y, 0.0)
	var half_pair: float = _cm(def.clog.width_cm) + _cm(def.clog.pair_gap_cm) * 0.5
	feet.limit_left = left_x + half_pair - 1.0
	feet.limit_right = (spans[-1].y if not spans.is_empty() else left_x) + 2.0
	_root.add_child(feet)
	feet.build()
	feet.place(maxf(station_x(0), feet.limit_left))
	feet.seed_with(seed_value, life)
	cook = CookScript.new()
	cook.name = "Cook"
	_root.add_child(cook)
	cook.setup(def, m_per_cm, floor_y, counter_y, p_back_z, feet)
	for i: int in 2:
		cook.place_hand(i, _hover(i))
	cook.show_knife(false)
	cook.pose()
	phase = Phase.START
	clock = 0.0
	duration = def.start_delay_s
	# A life starts with a finished roll already on the tray.
	tray_has_roll = true
	_show_tray_roll(true)


## The middle of station `index`.
func station_x(index: int) -> float:
	return (spans[index].x + spans[index].y) * 0.5 if index >= 0 and index < spans.size() else left_x


func station_x_of(span: Vector2) -> float:
	return (span.x + span.y) * 0.5


## Where he stands to work station `index`.
func stand_x(index: int) -> float:
	return clampf(station_x(index), feet.limit_left, feet.limit_right)


func station_span(kind: String) -> Vector2:
	var i: int = def.station_index(kind)
	return spans[i] if i >= 0 else Vector2(left_x, left_x)


func kind_now() -> String:
	return def.stations[station].kind if station < def.stations.size() else ""


func set_enabled(on: bool) -> void:
	enabled = on
	if feet != null:
		feet.set_enabled(on)


# --- Where things are (metres) --------------------------------------------------------------------------

func roll_length_m() -> float:
	return _cm(def.roll_length_cm)


func roll_diameter_m() -> float:
	return _cm(def.roll_diameter_cm)


## The sheet of 김 on the mat (x range).
func sheet_span() -> Vector2:
	var middle: float = (station_span("mat").x + station_span("mat").y) * 0.5
	return Vector2(middle - _cm(def.sheet_width_cm) * 0.5, middle + _cm(def.sheet_width_cm) * 0.5)


## The roll on the board: its x range before the first chop.
func board_roll_span() -> Vector2:
	var left: float = station_span("knife").x + _cm(def.hand_width_cm) + 0.25
	return Vector2(left, left + roll_length_m())


func chop_x(index: int) -> float:
	var span: Vector2 = board_roll_span()
	return span.y - (float(index) + 0.5) * roll_length_m() / float(maxi(def.chops, 1))


## Half the width the blade hurts, round its chop (without the body's own).
func knife_half_zone() -> float:
	return _cm(def.knife_zone_cm) * 0.5


## Is the knife at work (a chop coming or falling)?
func knife_busy() -> bool:
	return phase == Phase.KNIFE_CHOP or (phase == Phase.KNIFE_SET and roll_at == "board")


## Is the mat about to roll, or rolling?
func mat_busy() -> bool:
	return phase == Phase.MAT_TELEGRAPH or phase == Phase.MAT_ROLL


func strip_span(index: int) -> Vector2:
	return _strip_spans[index]


func strip_top(index: int) -> float:
	return _strip_tops[index]


func tub_span() -> Vector2:
	return _tub


func tub_top() -> float:
	return _tub_top


func patch() -> Area3D:
	return _patch


func tray_body() -> StaticBody3D:
	return _tray_body


## Where the roll being made or cut is (its middle).
func roll_center() -> Vector3:
	return _roll_center


func outline_shown() -> bool:
	return _outline != null and _outline.visible


# --- The clock ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not _built:
		return
	_time += delta
	_shake = maxf(_shake - delta, 0.0)
	cook.except_enemies()
	_step_spit(delta)
	_step_captive()
	_step_strips()
	if enabled:
		clock += delta
		_step_phase()
		_step_uncut(delta)
	_move_hands(delta)
	cook.pose()
	_pose_roll()
	_eject_from_hands()


func _jitter(base: float, spread: float) -> float:
	return maxf(base + rng.randf_range(-spread, spread), 0.05)


func _go(next: Phase, seconds: float = 0.0) -> void:
	phase = next
	clock = 0.0
	duration = seconds
	rolled_durations.append(seconds)


func _step_phase() -> void:
	match phase:
		Phase.START:
			if clock >= duration:
				_enter(0)
		Phase.WALK:
			if not feet.walking():
				_enter(station)
		Phase.WORK:
			if clock >= duration:
				if kind_now() == "uncut" and uncut_left < 0.0:
					# A finished roll goes onto the tray.
					tray_has_roll = true
					_show_tray_roll(true)
				_next(station)
		Phase.MAT_TELEGRAPH:
			if clock >= duration:
				_go(Phase.MAT_ROLL, def.mat_roll_s)
		Phase.MAT_ROLL:
			if clock >= duration:
				_close_roll()
				_go(Phase.MAT_PRESS, _jitter(def.mat_press_s, def.jitter_s))
		Phase.MAT_PRESS:
			if clock >= duration:
				_carry_from = station
				roll_at = "hands"
				var knife_at: int = def.station_index("knife")
				_go(Phase.CARRY)
				if knife_at >= 0:
					feet.walk_to(stand_x(knife_at))
		Phase.CARRY:
			if not feet.walking() and clock >= 0.6:
				_set_down()
		Phase.KNIFE_SET:
			if clock >= duration:
				if roll_at == "board":
					_begin_chop(0)
				else:
					_next(station) # nothing to cut
		Phase.KNIFE_CHOP:
			if not struck and clock >= def.knife_warn_s + def.knife_strike_s:
				struck = true
				_strike(chop_index)
			if clock >= beat:
				if chop_index + 1 < def.chops:
					_begin_chop(chop_index + 1)
				else:
					_clear_roll()
					_go(Phase.KNIFE_LINGER, def.slice_lifetime_s)
		Phase.KNIFE_LINGER:
			if clock >= duration:
				_go(Phase.KNIFE_SWEEP, def.sweep_s)
		Phase.KNIFE_SWEEP:
			if clock >= duration:
				_sweep_all()
				_next(station)


## Walks on to the station after `from` (round again after the last).
func _next(from: int) -> void:
	var to: int = (from + 1) % def.stations.size()
	if to == 0:
		cycles += 1
	station = to
	_go(Phase.WALK)
	feet.walk_to(stand_x(to))


func _enter(index: int) -> void:
	station = index
	var s: StationDefScript = def.stations[index]
	visited.append(s.kind)
	station_entered.emit(index, s.kind)
	match s.kind:
		"mat":
			_go(Phase.MAT_TELEGRAPH, _jitter(def.mat_telegraph_s, def.jitter_s))
		"knife":
			_begin_knife()
		_:
			_go(Phase.WORK, _jitter(s.work_s, def.jitter_s))


func _begin_knife() -> void:
	_go(Phase.KNIFE_SET, def.knife_set_s)
	# The chance is rolled every time, so the stream never depends on what is on the tray.
	var roll: float = rng.randf()
	if roll < def.uncut_chance and tray_has_roll and uncut_left < 0.0 and not _uncut_alive():
		uncut_left = def.uncut_telegraph_s


## The carried roll reaches the board.
func _set_down() -> void:
	var knife_at: int = def.station_index("knife")
	if knife_at < 0:
		_clear_roll()
		_next(_carry_from)
		return
	roll_at = "board"
	_roll_length = roll_length_m()
	if (_carry_from + 1) % def.stations.size() == knife_at:
		_enter(knife_at)
	else:
		_next(_carry_from)


# --- The mat: rolled inside -----------------------------------------------------------------------------

func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _put(node: Node3D, at: Vector3, snap: bool = false) -> void:
	if node.is_inside_tree():
		node.global_position = at
		if snap:
			node.call("reset_physics_interpolation")
	else:
		node.position = at


func _half_y(player: Node3D) -> float:
	var value: Variant = player.get("body_half_height")
	return float(value) if value != null else BODY_HALF_Y


func _free(player: Node3D) -> bool:
	return player != null and player.get("held_by") == null \
		and not (player.has_method("state_name") and player.call("state_name") == "dead")


## Is he on the sheet: his middle over it, his feet lower than the roll is thick?
func on_sheet(player: Node3D) -> bool:
	if not _free(player):
		return false
	var at: Vector3 = _pos(player)
	var feet_y: float = at.y - _half_y(player)
	var sheet: Vector2 = sheet_span()
	return at.x >= sheet.x and at.x <= sheet.y and feet_y >= counter_y - 0.3 and feet_y <= counter_y + roll_diameter_m()


## The mat closes: a roll, with him in it if he was on the sheet.
func _close_roll() -> void:
	roll_at = "mat"
	_roll_length = roll_length_m()
	var sheet: Vector2 = sheet_span()
	_roll_center = Vector3((sheet.x + sheet.y) * 0.5, counter_y + roll_diameter_m() * 0.5, 0.0)
	var player: Node3D = _find_player()
	if player != null and on_sheet(player) and bool(player.call("grab", self)):
		captive = player
		wiggle = WiggleScript.new(def.wiggle_required)
		captures += 1
		_put(captive, _roll_center, true)
		rolled_inside.emit()


func _step_captive() -> void:
	if captive == null:
		return
	if not is_instance_valid(captive) or captive.get("held_by") != self:
		captive = null
		return
	_put(captive, _roll_center)
	if GameplayInputScript.just_pressed(&"move_left"):
		wiggle_press(-1)
	if captive != null and GameplayInputScript.just_pressed(&"move_right"):
		wiggle_press(1)


## One wiggle inside the roll. Enough of them and he comes out of the end he pushed toward last.
func wiggle_press(dir: int) -> void:
	if captive == null:
		return
	_last_dir = float(dir)
	_shake = SHAKE_S
	if not wiggle.press(dir):
		return
	var out: Node3D = captive
	captive = null
	wiggle_outs += 1
	var x: float = _roll_center.x + _last_dir * (roll_length_m() * 0.5 + BODY_HALF_X + _cm(def.hand_width_cm) + 0.1)
	out.call("release_grab")
	_put(out, Vector3(x, maxf(_roll_center.y, counter_y + _half_y(out) + 0.05), 0.0), true)
	wiggled_out.emit()


## The knife comes down on the roll he is in.
func _slice_captive() -> void:
	var player: Node3D = captive
	captive = null
	times_sliced += 1
	sliced.emit()
	if def.sliced_kills:
		player.call("release_grab")
		player.call("kill")
		return
	# burn() leaves a held body alone: let go, hurt, and take him again for the flight.
	player.call("release_grab")
	player.call("burn", def.sliced_damage_half_hearts)
	if player.call("state_name") == "dead" or not bool(player.call("grab", self)):
		return
	_spitting = player
	_spit_clock = 0.0
	_spit_from = _pos(player)
	_spit_to = Vector3(spit_x(), floor_y + _half_y(player) + 0.05, 0.0)


## Where he lands when he is spat out: on the floor under the knife, beside the clogs if they stand there.
func spit_x() -> float:
	var x: float = (board_roll_span().x + board_roll_span().y) * 0.5
	var half: float = feet.half_pair_m() + BODY_HALF_X + 0.4
	if absf(x - feet.center_x()) < half:
		x = feet.center_x() - half
	return x


## A scripted flight (no collisions), like the gap worker's: up out of the roll and down onto the floor lane.
func _step_spit(delta: float) -> void:
	if _spitting == null:
		return
	if not is_instance_valid(_spitting) or _spitting.get("held_by") != self:
		_spitting = null
		return
	_spit_clock += delta
	var u: float = clampf(_spit_clock / maxf(def.spit_s, 0.01), 0.0, 1.0)
	var at: Vector3 = _spit_from.lerp(_spit_to, u)
	at.y += sin(u * PI) * 3.0
	_put(_spitting, at, u >= 1.0)
	if u >= 1.0:
		_spitting.call("release_grab")
		_spitting = null


func spitting() -> bool:
	return _spitting != null


# --- The knife ------------------------------------------------------------------------------------------

func _begin_chop(index: int) -> void:
	chop_index = index
	struck = false
	beat = maxf(_jitter(def.knife_beat_s, def.beat_jitter_s), def.knife_warn_s + def.knife_strike_s + 0.1)
	_go(Phase.KNIFE_CHOP, beat)


## The blade lands at chop `index`.
func _strike(index: int) -> void:
	var x: float = chop_x(index)
	chops_done += 1
	var player: Node3D = _find_player()
	if captive != null:
		_slice_captive()
	elif player != null and under_blade(player, x):
		player.call("hurt", def.knife_damage_half_hearts, x)
	_cut_enemies(x)
	_roll_length = roll_length_m() * (1.0 - float(index + 1) / float(def.chops))
	_add_slice(index)
	chopped.emit(index)


func under_blade(player: Node3D, x: float) -> bool:
	if not _free(player):
		return false
	var at: Vector3 = _pos(player)
	var feet_y: float = at.y - _half_y(player)
	return absf(at.x - x) <= knife_half_zone() + BODY_HALF_X \
		and feet_y <= counter_y + roll_diameter_m() + _cm(def.hand_height_cm) and feet_y >= counter_y - 0.6


func _cut_enemies(x: float) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = node as Node3D
		if enemy == null or not bool(enemy.get("alive")):
			continue
		var half: float = BODY_HALF_X
		if enemy is UncutRollScript:
			half = (enemy as UncutRollScript).length_m * 0.5
		var at: Vector3 = enemy.global_position
		if absf(at.x - x) > knife_half_zone() + half or at.y > counter_y + 2.0 or at.y < counter_y - 0.6:
			continue
		enemy.call("receive_attack", ReactionTableScript.ATTACK_STAB, signf(at.x - x), {"by_ddeok": false})


## Where the cut slice of chop `index` goes: two short stacks right of the board's roll, a step and a higher step.
func slice_place(index: int) -> Vector3:
	var width: float = _cm(def.slice_width_cm)
	var thick: float = _cm(def.slice_thickness_cm)
	var first: int = maxi(def.chops / 3, 1)
	var column: int = 0 if index < first else 1
	var level: int = index if index < first else index - first
	var x: float = board_roll_span().y + 0.2 + width * (float(column) + 0.5)
	return Vector3(x, counter_y + thick * float(level), 0.0)


func _add_slice(index: int) -> void:
	var width: float = _cm(def.slice_width_cm)
	var thick: float = _cm(def.slice_thickness_cm)
	var at: Vector3 = slice_place(index)
	var body: StaticBody3D = _solid("Slice%d" % index, at, Vector3(width, thick, SOLID_DEPTH_M * 0.6))
	var depth: float = SOLID_DEPTH_M * 0.6
	SetScript.add_mesh(body, "Nori", SetScript.box_mesh(Vector3(width, thick * 0.94, depth)), NORI, Vector3(0.0, thick * 0.5, 0.0))
	SetScript.add_mesh(body, "Rice", SetScript.box_mesh(Vector3(width * 0.84, thick * 0.66, 0.06)), RICE,
		Vector3(0.0, thick * 0.5, depth * 0.5 + 0.02))
	for i: int in 3:
		SetScript.add_mesh(body, "Fill%d" % i, SetScript.box_mesh(Vector3(width * 0.15, thick * 0.32, 0.05)), FILL_COLORS[i],
			Vector3((float(i) - 1.0) * width * 0.18, thick * 0.5, depth * 0.5 + 0.06))
	slices.append(body)
	# Whoever stands where it lands is put on top of it.
	var player: Node3D = _find_player()
	if player != null and _free(player):
		var p: Vector3 = _pos(player)
		if absf(p.x - at.x) < width * 0.5 + BODY_HALF_X and p.y - _half_y(player) < at.y + thick - 0.02 and p.y + _half_y(player) > at.y:
			_put(player, Vector3(p.x, at.y + thick + _half_y(player) + 0.02, 0.0), true)


func _sweep_all() -> void:
	if slices.is_empty():
		return
	for body: StaticBody3D in slices:
		_drop(body)
	slices.clear()
	slices_swept.emit()


func _drop(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func _clear_roll() -> void:
	roll_at = ""
	_roll_length = 0.0


# --- The uncut roll -------------------------------------------------------------------------------------

func _uncut_alive() -> bool:
	return uncut_roll != null and is_instance_valid(uncut_roll) and uncut_roll.alive


func _step_uncut(delta: float) -> void:
	if uncut_left < 0.0:
		return
	uncut_left -= delta
	if _tray_visual != null:
		_tray_visual.rotation.z = sin(_time * 38.0) * 0.07
		_tray_face.visible = true # its eyes open: the telegraph
	if uncut_left > 0.0:
		return
	uncut_left = -1.0
	wake_uncut_roll()


## The roll on the tray comes alive and charges toward the knife's board.
func wake_uncut_roll() -> UncutRollScript:
	var tray_at: int = def.station_index("uncut")
	if def.uncut_scene == null or tray_at < 0:
		return null
	tray_has_roll = false
	_show_tray_roll(false)
	var from: float = station_x(tray_at)
	var toward: float = -1.0 if station_x(maxi(def.station_index("knife"), 0)) < from else 1.0
	var at: Vector3 = Vector3(from, counter_y + 0.03, 0.0)
	var params: Dictionary = {"start_dir": toward, "counter_y": counter_y, "length_m": roll_length_m(), "diameter_m": roll_diameter_m(),
		"min_x": counter_left, "max_x": counter_right}
	uncut_roll = _spawn(def.uncut_scene, at, "kimbab_uncut", params) as UncutRollScript
	if uncut_roll != null:
		uncut_roll.cut_open.connect(_on_uncut_cut)
		uncut_wakes += 1
		uncut_woke.emit(uncut_roll)
	return uncut_roll


## The knife cut it: a 김밥 slice train (the dining room's) walks on where it was.
func _on_uncut_cut(at: Vector3, direction: float) -> void:
	_spawn_train.call_deferred(at, direction)


func _spawn_train(at: Vector3, direction: float) -> void:
	if def.train_scene == null:
		return
	var head: Vector3 = at + Vector3(direction * roll_length_m() * 0.4, 0.05, 0.0)
	var train: Node3D = _spawn(def.train_scene, head, "kimbab_train", {"start_dir": direction})
	if train != null:
		trains_cut += 1
		train_cut.emit(train)


func _spawn(scene: PackedScene, at: Vector3, group: String, params: Dictionary) -> Node3D:
	if _builder != null:
		return _builder.call("spawn_extra", scene, _section_id, at, group, params) as Node3D
	var node: Node3D = scene.instantiate() as Node3D
	for key: Variant in params:
		node.set(String(key), params[key])
	node.set("m_per_cm", m_per_cm)
	node.position = at
	_root.add_child(node)
	return node


# --- The strips -----------------------------------------------------------------------------------------

## Is he standing on strip `index`?
func on_strip(player: Node3D, index: int) -> bool:
	if not _free(player) or not bool(player.get("grounded")):
		return false
	var at: Vector3 = _pos(player)
	return at.x >= _strip_spans[index].x - 0.2 and at.x <= _strip_spans[index].y + 0.2 \
		and absf(at.y - _half_y(player) - _strip_tops[index]) < 0.12


func _step_strips() -> void:
	var player: Node3D = _find_player()
	if player == null:
		return
	for i: int in _strip_spans.size():
		if not on_strip(player, i):
			continue
		match def.strips[i].effect:
			"slippery":
				player.call("apply_slip", def.slip_linger_s)
			"springy":
				player.call("spring", def.spring_multiplier)


# --- The hands ------------------------------------------------------------------------------------------

func _hover(index: int) -> Vector3:
	var side: float = -1.0 if index == 0 else 1.0
	return Vector3(feet.center_x() + side * 2.6, counter_y + _cm(def.hover_cm), 0.0)


## Where each hand's underside should be now; the third value: the right hand is exactly there (the knife's fall).
func _hand_goals() -> Array:
	var left: Vector3 = _hover(0)
	var right: Vector3 = _hover(1)
	var exact_right: bool = false
	var half_hand: float = _cm(def.hand_width_cm) * 0.5
	var u: float = clampf(clock / maxf(duration, 0.01), 0.0, 1.0)
	match phase:
		Phase.WORK:
			var middle: float = station_x(station)
			match kind_now():
				"rice":
					var x: float = (_tub.x + _tub.y) * 0.5
					left = Vector3(x - half_hand - 0.1, _tub_top + 0.08 + 0.9 * absf(sin(clock * 3.4)), 0.0)
					right = Vector3(x + half_hand + 0.1, _tub_top + 0.08 + 0.9 * absf(cos(clock * 3.4)), 0.0)
				"fillings":
					var count: int = maxi(_strip_spans.size(), 1)
					var turn: float = clampf(u * float(count), 0.0, float(count) - 0.001)
					var k: int = int(turn)
					if k < _strip_spans.size():
						var dip: float = sin((turn - float(k)) * PI)
						right = Vector3((_strip_spans[k].x + _strip_spans[k].y) * 0.5, _strip_tops[k] + 0.1 + 1.6 * (1.0 - dip), 0.0)
					left = Vector3(spans[station].x + half_hand, counter_y + _cm(def.hover_cm), 0.0)
				_:
					var reach: float = roll_length_m() * 0.5 + half_hand
					var down: float = lerpf(_cm(def.hover_cm), roll_diameter_m() + 0.1, sin(u * PI))
					left = Vector3(middle - reach, counter_y + down, 0.0)
					right = Vector3(middle + reach, counter_y + down, 0.0)
		Phase.MAT_TELEGRAPH, Phase.MAT_ROLL, Phase.MAT_PRESS:
			var sheet: Vector2 = sheet_span()
			var middle: float = (sheet.x + sheet.y) * 0.5
			var outer: float = _cm(def.mat_width_cm) * 0.5 + half_hand
			var inner: float = roll_length_m() * 0.5 + half_hand
			var reach: float = outer
			var y: float = counter_y + 0.04
			if phase == Phase.MAT_TELEGRAPH:
				y += absf(sin(clock * 16.0)) * 0.12 * u
			elif phase == Phase.MAT_ROLL:
				reach = lerpf(outer, inner, u)
				y += u * roll_diameter_m() * 0.5
			else:
				reach = inner
				y += roll_diameter_m() * (0.35 + 0.2 * absf(sin(clock * 9.0)))
			left = Vector3(middle - reach, y, 0.0)
			right = Vector3(middle + reach, y, 0.0)
		Phase.CARRY:
			var reach: float = roll_length_m() * 0.5 + half_hand
			var middle: float = feet.center_x()
			var y: float = counter_y + _cm(def.carry_height_cm)
			if not feet.walking():
				middle = (board_roll_span().x + board_roll_span().y) * 0.5
				y = counter_y + 0.05
			left = Vector3(middle - reach, y, 0.0)
			right = Vector3(middle + reach, y, 0.0)
		Phase.KNIFE_SET, Phase.KNIFE_CHOP:
			var span: Vector2 = board_roll_span()
			left = Vector3(span.x - half_hand - 0.05, counter_y + 0.04, 0.0)
			var up: float = counter_y + _cm(def.knife_raise_cm)
			var low: float = counter_y + roll_diameter_m() * 0.15 + _cm(4.6)
			if phase == Phase.KNIFE_SET:
				right = Vector3(chop_x(0), up, 0.0)
			else:
				var y: float = up
				var after: float = clock - def.knife_warn_s - def.knife_strike_s - 0.12
				if after > 0.0:
					y = low + after * 14.0
				elif clock >= def.knife_warn_s:
					y = lerpf(up, low, clampf((clock - def.knife_warn_s) / maxf(def.knife_strike_s, 0.01), 0.0, 1.0))
				var x: float = chop_x(chop_index)
				if clock < def.knife_warn_s:
					x = lerpf(chop_x(maxi(chop_index - 1, 0)), x, clampf(clock / (def.knife_warn_s * 0.6), 0.0, 1.0))
				right = Vector3(x, minf(y, up), 0.0)
				exact_right = clock >= def.knife_warn_s * 0.6
		Phase.KNIFE_LINGER:
			right = Vector3(slice_place(def.chops - 1).x + _cm(def.hand_width_cm), counter_y + _cm(def.knife_raise_cm), 0.0)
		Phase.KNIFE_SWEEP:
			var from: float = slice_place(def.chops - 1).x + _cm(def.slice_width_cm) + half_hand
			var to: float = board_roll_span().x
			right = Vector3(lerpf(from, to, u), counter_y + 0.04, 0.0)
	return [left, right, exact_right]


func _move_hands(delta: float) -> void:
	var goals: Array = _hand_goals()
	var speed: float = _cm(def.hand_speed_cm_s)
	for i: int in 2:
		var goal: Vector3 = goals[i]
		var at: Vector3 = goal if (i == 1 and bool(goals[2])) else cook.hand_at(i).move_toward(goal, speed * delta)
		cook.place_hand(i, at)
	cook.show_knife(phase == Phase.KNIFE_SET or phase == Phase.KNIFE_CHOP or phase == Phase.KNIFE_LINGER)
	if phase == Phase.KNIFE_SWEEP and not slices.is_empty():
		for i: int in range(slices.size() - 1, -1, -1):
			if cook.hand_at(1).x - _cm(def.hand_width_cm) * 0.5 <= slices[i].position.x:
				_drop(slices[i])
				slices.remove_at(i)
				if slices.is_empty():
					slices_swept.emit()
	if _shadow != null:
		_shadow.visible = (phase == Phase.KNIFE_CHOP and not struck) or (phase == Phase.KNIFE_SET and roll_at == "board")
		if _shadow.visible:
			var index: int = chop_index if phase == Phase.KNIFE_CHOP else 0
			var grow: float = clampf(clock / maxf(def.knife_warn_s, 0.01), 0.0, 1.0) if phase == Phase.KNIFE_CHOP else 0.3
			_shadow.position = Vector3(chop_x(index), counter_y + roll_diameter_m() * 0.5 + 0.06, 0.0)
			_shadow.scale = Vector3(lerpf(0.35, 1.0, grow), 1.0, 1.0)


func shadow_shown() -> bool:
	return _shadow != null and _shadow.visible


## A hand is solid; one that comes down on him (or sweeps into him) pushes him out to its nearer side.
func _eject_from_hands() -> void:
	var player: Node3D = _find_player()
	if player == null or not _free(player):
		return
	var size: Vector3 = cook.hand_size()
	for i: int in 2:
		var hand: Vector3 = cook.hand_at(i)
		var at: Vector3 = _pos(player)
		var half: float = _half_y(player)
		var dx: float = at.x - hand.x
		if absf(dx) >= size.x * 0.5 + BODY_HALF_X - 0.12:
			continue
		if at.y - half >= hand.y + size.y - 0.3 or at.y + half <= hand.y + 0.08:
			continue # on top of it, or under it
		var side: float = signf(dx) if dx != 0.0 else (-1.0 if i == 0 else 1.0)
		_put(player, Vector3(hand.x + side * (size.x * 0.5 + BODY_HALF_X), at.y, 0.0))
		var velocity: Vector3 = player.get("velocity")
		player.set("velocity", Vector3(0.0, minf(velocity.y, 0.0), 0.0))


# --- Building the stations ------------------------------------------------------------------------------

func _solid(node_name: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	body.position = at
	_root.add_child(body)
	return body


## A flat picture on the counter's top.
func _flat(parent: Node3D, mesh_name: String, left: float, right: float, lift: float, depth: float, color: Color) -> MeshInstance3D:
	return SetScript.add_mesh(parent, mesh_name, SetScript.box_mesh(Vector3(right - left, 0.05, depth)), color,
		Vector3((left + right) * 0.5, counter_y + lift, 0.0))


func _build_rice(span: Vector2) -> void:
	var width: float = _cm(def.tub_width_cm)
	var height: float = _cm(def.tub_height_cm)
	_tub = Vector2(span.x, span.x + width)
	_tub_top = counter_y + height
	var tub: StaticBody3D = _solid("RiceTub", Vector3(span.x + width * 0.5, counter_y, 0.0), Vector3(width, height, SOLID_DEPTH_M))
	var wall: PackedVector2Array = PackedVector2Array([Vector2(-width * 0.44, 0.0), Vector2(width * 0.44, 0.0),
		Vector2(width * 0.5, height * 0.9), Vector2(-width * 0.5, height * 0.9)])
	ShapesScript.add_prism(tub, "Wall", wall, SOLID_DEPTH_M, Color(0.64, 0.38, 0.2))
	SetScript.add_mesh(tub, "Band", SetScript.box_mesh(Vector3(width * 0.96, height * 0.12, SOLID_DEPTH_M + 0.06)),
		Color(0.35, 0.22, 0.12), Vector3(0.0, height * 0.45, 0.0))
	SetScript.add_mesh(tub, "Rim", SetScript.box_mesh(Vector3(width, height * 0.1, SOLID_DEPTH_M)),
		Color(0.75, 0.48, 0.26), Vector3(0.0, height * 0.95, 0.0))
	for i: int in 9:
		var middle_ness: float = 1.0 - absf(float(i) / 8.0 - 0.5) * 1.4
		ShapesScript.add_ball(tub, "Heap%d" % i, Vector3(width * 0.24, height * 0.5 * middle_ness, 1.0), Color(1.0, 0.99, 0.95).darkened(0.03 * float(i % 2)),
			Vector3((float(i) / 8.0 - 0.5) * width * 0.72, height * 0.97, 0.45 * float(i % 3 - 1)))
	var patch_left: float = _tub.y + _cm(2.0)
	var patch_width: float = _cm(def.patch_width_cm)
	_patch = GumPatchScene.instantiate() as Area3D
	_patch.name = "StickyRice"
	_patch.set("def", def.stick)
	_patch.set("width_m", patch_width)
	_patch.set("m_per_cm", m_per_cm)
	_patch.set("color", Color(1.0, 0.97, 0.82))
	_patch.set("used_color", Color(0.85, 0.84, 0.8, 0.5))
	_patch.position = Vector3(patch_left + patch_width * 0.5, counter_y, 0.0)
	_root.add_child(_patch)
	for i: int in 16:
		ShapesScript.add_ball(_root, "Grain%d" % i, Vector3(0.34, 0.24, 0.26), Color(1.0, 0.98, 0.88).darkened(0.07 * float(i % 2)),
			Vector3(patch_left + patch_width * (float(i) + 0.5) / 16.0, counter_y + 0.12, 0.6 - 0.15 * float(i % 7)))


func _build_fillings(span: Vector2) -> void:
	var x: float = span.x
	_flat(_root, "Tray", span.x - 0.15, span.y + 0.15, 0.025, SOLID_DEPTH_M + 0.9, STEEL)
	for i: int in def.strips.size():
		var strip: StripDefScript = def.strips[i]
		var width: float = _cm(strip.width_cm)
		var height: float = _cm(strip.height_cm)
		var body: StaticBody3D = _solid("Strip%d" % i, Vector3(x + width * 0.5, counter_y, 0.0), Vector3(width, height, SOLID_DEPTH_M))
		var rows: int = maxi(roundi(height / 0.34), 1)
		var each: float = height / float(rows)
		for row: int in rows:
			var inset: float = 0.08 * float((row + i) % 2)
			SetScript.add_mesh(body, "Row%d" % row, SetScript.box_mesh(Vector3(width - inset, each * 0.84, SOLID_DEPTH_M - inset)),
				strip.color.darkened(0.12 * float(row % 2)), Vector3(0.0, each * (float(row) + 0.5), 0.0))
		match strip.effect:
			"slippery": # wet shine
				for k: int in 4:
					ShapesScript.add_ball(body, "Wet%d" % k, Vector3(0.3, 0.07, 0.22), Color(0.82, 1.0, 0.9),
						Vector3((float(k) / 3.0 - 0.5) * width * 0.75, height + 0.01, 0.6 - 0.35 * float(k % 3)))
			"springy": # it bulges
				ShapesScript.add_ball(body, "Bulge", Vector3(width * 0.96, 0.36, SOLID_DEPTH_M), strip.color.lightened(0.2),
					Vector3(0.0, height - 0.1, 0.0))
		_strip_spans.append(Vector2(x, x + width))
		_strip_tops.append(counter_y + height)
		x += width + _cm(def.strip_gap_cm)


func _build_mat(span: Vector2) -> void:
	var middle: float = (span.x + span.y) * 0.5
	var width: float = _cm(def.mat_width_cm)
	var sheet: float = _cm(def.sheet_width_cm)
	var depth: float = SOLID_DEPTH_M + 0.6
	_mat_flat = Node3D.new()
	_mat_flat.name = "Mat"
	_root.add_child(_mat_flat)
	var count: int = 16
	for i: int in count:
		var left: float = middle - width * 0.5 + width * float(i) / float(count)
		_flat(_mat_flat, "Slat%d" % i, left + 0.02, left + width / float(count) - 0.02, 0.02, depth, BAMBOO if i % 2 == 0 else BAMBOO_DARK)
	_flat(_mat_flat, "Sheet", middle - sheet * 0.5, middle + sheet * 0.5, 0.06, depth - 0.5, NORI)
	_flat(_mat_flat, "Spread", middle - sheet * 0.42, middle + sheet * 0.42, 0.085, 0.8, RICE)
	for i: int in 3:
		SetScript.add_mesh(_mat_flat, "Fill%d" % i, SetScript.box_mesh(Vector3(sheet * 0.8, 0.07, 0.17)), FILL_COLORS[i],
			Vector3(middle, counter_y + 0.12, -0.22 + 0.22 * float(i)))
	# The half of the mat that comes over: hinged behind, its front edge rising.
	_mat_flap = Node3D.new()
	_mat_flap.name = "Flap"
	_mat_flap.position = Vector3(middle, counter_y + 0.1, -depth * 0.5)
	_root.add_child(_mat_flap)
	for i: int in count:
		SetScript.add_mesh(_mat_flap, "Slat%d" % i, SetScript.box_mesh(Vector3(width / float(count) - 0.04, 0.09, depth)),
			BAMBOO if i % 2 == 0 else BAMBOO_DARK, Vector3(-width * 0.5 + width * (float(i) + 0.5) / float(count), 0.0, depth * 0.5))
	_mat_flap.visible = false
	# The mat round the roll while he presses it.
	_mat_wrap = Node3D.new()
	_mat_wrap.name = "Wrap"
	_root.add_child(_mat_wrap)
	var radius: float = roll_diameter_m() * 0.5 + 0.12
	for i: int in count:
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = radius + 0.04 * float(i % 2)
		disc.bottom_radius = disc.top_radius
		disc.height = sheet / float(count) - 0.03
		var ring: MeshInstance3D = SetScript.add_mesh(_mat_wrap, "Ring%d" % i, disc, BAMBOO if i % 2 == 0 else BAMBOO_DARK,
			Vector3(-sheet * 0.5 + sheet * (float(i) + 0.5) / float(count), 0.0, 0.0))
		ring.rotation.z = PI * 0.5
	_mat_wrap.visible = false
	_build_outline()


## His shape, drawn through the roll round him.
func _build_outline() -> void:
	_outline = Node3D.new()
	_outline.name = "Outline"
	_root.add_child(_outline)
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.0
	var shape: MeshInstance3D = SetScript.add_mesh(_outline, "Body", capsule, OUTLINE, Vector3.ZERO)
	shape.rotation.z = PI * 0.5
	var material: StandardMaterial3D = ShapesScript.glow_material(OUTLINE)
	material.no_depth_test = true
	material.render_priority = 1
	shape.material_override = material
	for s: float in [-1.0, 1.0]:
		var eye: MeshInstance3D = ShapesScript.add_ball(_outline, "Eye", Vector3.ONE * 0.15, Color.WHITE, Vector3(0.2 + s * 0.12, 0.06, 0.4))
		var white: StandardMaterial3D = ShapesScript.glow_material(Color(1.0, 1.0, 1.0, 0.95))
		white.no_depth_test = true
		white.render_priority = 2
		eye.material_override = white
	_outline.visible = false


func _build_board(span: Vector2) -> void:
	var width: float = _cm(def.board_width_cm)
	_flat(_root, "Board", span.x, span.x + width, 0.03, SOLID_DEPTH_M + 0.9, WOOD)
	SetScript.add_mesh(_root, "BoardEdge", SetScript.box_mesh(Vector3(width, 0.24, 0.1)),
		WOOD.darkened(0.25), Vector3(span.x + width * 0.5, counter_y - 0.08, SOLID_DEPTH_M * 0.5 + 0.5))
	var band: float = _cm(def.knife_zone_cm) + 0.45
	var deep: float = roll_diameter_m() + 0.14
	_shadow = SetScript.add_mesh(_root, "Shadow", SetScript.box_mesh(Vector3(band, roll_diameter_m() + 0.1, deep)),
		SHADOW, Vector3.ZERO)
	_shadow.material_override = ShapesScript.glow_material(SHADOW)
	var cut: MeshInstance3D = SetScript.add_mesh(_shadow, "Line", SetScript.box_mesh(Vector3(0.2, 0.16, deep + 0.9)),
		SHADOW_LINE, Vector3(0.0, roll_diameter_m() * 0.5 + 0.12, 0.0))
	cut.material_override = ShapesScript.glow_material(SHADOW_LINE)
	_shadow.visible = false


func _build_tray(span: Vector2) -> void:
	var middle: float = (span.x + span.y) * 0.5
	_flat(_root, "FinishedTray", span.x, span.y, 0.025, SOLID_DEPTH_M + 0.6, STEEL.darkened(0.12))
	_tray_body = _solid("TrayRoll", Vector3(middle, counter_y, 0.0), Vector3(roll_length_m(), roll_diameter_m(), roll_diameter_m()))
	_tray_visual = Node3D.new()
	_tray_visual.name = "Look"
	_tray_visual.position = Vector3(0.0, roll_diameter_m() * 0.5, 0.0)
	_tray_body.add_child(_tray_visual)
	UncutRollScript.build_roll(_tray_visual, roll_length_m(), roll_diameter_m())
	var toward: float = -1.0 if station_x_of(span) > station_span("knife").x else 1.0
	_tray_face = UncutRollScript.build_face(_tray_visual, roll_length_m(), roll_diameter_m(), toward)
	_tray_face.visible = false


func _show_tray_roll(on: bool) -> void:
	if _tray_body == null:
		return
	_tray_body.visible = on
	_tray_body.collision_layer = Layers.WORLD if on else 0
	_tray_visual.rotation = Vector3.ZERO
	_tray_face.visible = false


# --- The roll and the mat, drawn ------------------------------------------------------------------------

func _pose_roll() -> void:
	if _mat_flap != null:
		var u: float = clampf(clock / maxf(duration, 0.01), 0.0, 1.0)
		match phase:
			Phase.MAT_TELEGRAPH:
				_mat_flap.visible = true
				_mat_flap.rotation.x = -deg_to_rad(8.0 + 12.0 * u + 5.0 * sin(clock * 20.0))
			Phase.MAT_ROLL:
				_mat_flap.visible = true
				_mat_flap.rotation.x = -deg_to_rad(lerpf(20.0, 165.0, u))
			_:
				_mat_flap.visible = false
		_mat_flat.visible = phase != Phase.MAT_PRESS
		_mat_wrap.visible = phase == Phase.MAT_PRESS
	var shake: Vector3 = Vector3(sin(_time * 90.0) * 0.12, 0.0, 0.0) if _shake > 0.0 else Vector3.ZERO
	if roll_at == "hands":
		var between: Vector3 = (cook.hand_at(0) + cook.hand_at(1)) * 0.5
		_roll_center = Vector3(between.x, between.y + roll_diameter_m() * 0.5, 0.0)
	elif roll_at == "board":
		var span: Vector2 = board_roll_span()
		var middle: float = (span.x + span.y) * 0.5 if captive != null else span.x + _roll_length * 0.5
		_roll_center = Vector3(middle, counter_y + roll_diameter_m() * 0.5, 0.0)
	if _mat_wrap != null and _mat_wrap.visible:
		_mat_wrap.position = _roll_center + shake
	var show: bool = roll_at != "" and _roll_length > 0.05 and phase != Phase.MAT_PRESS
	if show and (_roll_visual == null or absf(float(_roll_visual.get_meta("length")) - _roll_length) > 0.01):
		if _roll_visual != null:
			_drop(_roll_visual)
		_roll_visual = Node3D.new()
		_roll_visual.name = "LineRoll"
		_roll_visual.set_meta("length", _roll_length)
		_root.add_child(_roll_visual)
		UncutRollScript.build_roll(_roll_visual, _roll_length, roll_diameter_m())
	if _roll_visual != null:
		_roll_visual.visible = show
		_roll_visual.position = _roll_center + shake
	if _outline != null:
		_outline.visible = captive != null
		if captive != null:
			_outline.position = _roll_center + shake * 2.0
			_outline.scale.x = -1.0 if _last_dir < 0.0 else 1.0
