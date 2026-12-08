extends Node3D
## A machine that prints slips from a message pool while he is near (data: hazards/printer_def.gd; the pool is a JSON file, see
## systems/message_pool.gd and systems/message_picker.gd). While he is within range it beeps and prints a slip every few seconds
## (never more than `max_hanging` at once); a slip is a paper platform (hazards/printed_slip.gd) and, if its line carries DDEOK, bears a
## token he collects by touching it. Each reward line pays ONCE per save file: the paid ids are kept in GameState and saved.
## The printer also shows a card with the slip's text (ui/slip_card.gd). Generic: for another machine make another PrinterDef and
## another JSON file. A node of the range: its origin is the range's left end at the height of the hood top. `step` is the clock.

signal printed(slip: Node3D, text: String)
signal beeped
signal reward_paid(line_id: String, amount: int)

const PrinterDefScript := preload("res://hazards/printer_def.gd")
const SlipScript := preload("res://hazards/printed_slip.gd")
const SlipCardScript := preload("res://ui/slip_card.gd")
const MessagePoolScript := preload("res://systems/message_pool.gd")
const MessagePickerScript := preload("res://systems/message_picker.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: PrinterDefScript
var m_per_cm: float = 0.1745
var pool: MessagePoolScript
var picker: MessagePickerScript
var slips: Array[SlipScript] = []
var target_player: Node3D = null
## Injected by tests; else the autoloads.
var game_state: GameStateScript = null
var save_system: SaveSystemScript = null
var beep_enabled: bool = true
## Say a bad pool file with push_error (tests of the bad file turn it off).
var report_errors: bool = true
var pool_errors: Array[String] = []
var card: SlipCardScript = null
var print_count: int = 0
## The seconds until the next slip (counted only while he is in range); -1 = not started.
var timer_s: float = -1.0

var _timing: RandomNumberGenerator = RandomNumberGenerator.new()
var _enabled: bool = true
var _back_z: float = -5.0
var _slip_y: float = 0.0


## `seed_value` makes a life's slips (a new life passes a new one); `back_z` is where the machine stands behind the lane.
func setup(p_def: PrinterDefScript, p_m_per_cm: float, seed_value: int, back_z: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	_back_z = back_z
	add_to_group("hazards")
	add_to_group("message_printers")
	pool = MessagePoolScript.load_file(def.pool_path) as MessagePoolScript
	if not pool.valid():
		pool_errors = pool.errors.duplicate()
		for error: String in (pool.errors if report_errors else [] as Array[String]):
			push_error("message printer %s: %s" % [def.slot_id, error])
		pool = null
	else:
		picker = MessagePickerScript.new(pool, seed_value)
	_timing.seed = seed_value ^ 0x5bd1e995
	_slip_y = def.slip_height_cm * m_per_cm
	_build_machine()
	if def.show_slip_card:
		card = SlipCardScript.new()
		card.name = "SlipCard"
		add_child(card)


func _cm(cm: float) -> float:
	return cm * m_per_cm


func slot_x(index: int) -> float:
	return _cm(def.x_cm - def.first_slot_gap_cm - float(index) * def.slot_spacing_cm)


func _build_machine() -> void:
	var w: float = _cm(def.width_cm)
	var h: float = _cm(def.height_cm)
	var x: float = _cm(def.x_cm)
	SetScript.add_mesh(self, "Printer", SetScript.box_mesh(Vector3(w, h, w)), def.body_color, Vector3(x, h * 0.5, _back_z))
	SetScript.add_mesh(self, "Slot", SetScript.box_mesh(Vector3(w * 0.7, 0.15, 0.2)), Color(0.02, 0.02, 0.03), Vector3(x, h + 0.01, _back_z + w * 0.5))
	SetScript.add_mesh(self, "Lamp", SetScript.box_mesh(Vector3(0.3, 0.3, 0.1)), Color(0.3, 0.9, 0.35), Vector3(x + w * 0.3, h * 0.6, _back_z + w * 0.5 + 0.05))
	var rail_left: float = slot_x(def.max_hanging - 1) - _cm(def.slip_width_cm) * 0.5
	var rail_right: float = x - w * 0.5
	SetScript.add_mesh(self, "TicketRail", SetScript.box_mesh(Vector3(rail_right - rail_left, 0.25, 0.3)), def.rail_color,
		Vector3((rail_left + rail_right) * 0.5, _slip_y + 0.9, _back_z + w * 0.5))


func set_player(player: Node3D) -> void:
	target_player = player
	for slip: SlipScript in slips:
		slip.set_player(player)


func _player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


## Tests and tools: no printing and no slip timers while off; on again they carry on. A slip printed later follows the state.
func set_enabled(on: bool) -> void:
	_enabled = on
	set_physics_process(on)
	for slip: SlipScript in slips:
		if is_instance_valid(slip):
			slip.set_enabled(on)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if card != null:
		card.tick(delta)
	if pool == null:
		return
	var player: Node3D = _player()
	var origin_x: float = (global_position.x if is_inside_tree() else position.x) + _cm(def.x_cm)
	if player == null or absf(player.global_position.x - origin_x) > def.range_m:
		return
	if timer_s < 0.0:
		timer_s = def.first_print_s
	timer_s -= delta
	if timer_s > 0.0:
		return
	if print_slip() != null:
		timer_s = _timing.randf_range(def.interval_min_s, def.interval_max_s)
	else:
		timer_s = 0.5 # all slots taken: try again soon


func hanging_count() -> int:
	var n: int = 0
	for slip: SlipScript in slips:
		if is_instance_valid(slip) and slip.is_hanging():
			n += 1
	return n


func _free_slot() -> int:
	for i: int in def.max_hanging:
		var taken: bool = false
		for slip: SlipScript in slips:
			if is_instance_valid(slip) and slip.phase != SlipScript.Phase.GONE and slip.get_meta("slot", -1) == i and slip.is_hanging():
				taken = true
		if not taken:
			return i
	return -1


## Prints one slip now (a beep, the slip, the card). null when all the places are taken or there is no pool.
func print_slip() -> SlipScript:
	if pool == null or picker == null or hanging_count() >= def.max_hanging:
		return null
	var slot: int = _free_slot()
	if slot < 0:
		return null
	var pick: Dictionary = picker.next_slip()
	var line: Dictionary = pick["line"]
	var amount: int = int(line["ddeok"])
	if amount > 0 and _state() != null and _state().is_reward_paid(String(line["id"])):
		amount = 0 # a line that paid already shows no token
	var slip: SlipScript = SlipScript.new()
	slip.name = "Slip%d" % print_count
	slip.set_meta("slot", slot)
	slip.position = Vector3(slot_x(slot), _slip_y, 0.0)
	add_child(slip)
	slip.setup(def, m_per_cm, String(pick["text"]), String(line["id"]), amount)
	slip.target_player = target_player
	slip.token_taken.connect(_on_token_taken)
	slip.gone.connect(_on_slip_gone.bind(slip))
	slips.append(slip)
	if not _enabled:
		slip.set_enabled(false)
	print_count += 1
	beeped.emit()
	if beep_enabled:
		var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
		if audio != null and def.beep_sfx_id != "":
			audio.call("play_sfx_id", def.beep_sfx_id)
	if card != null:
		card.show_text(String(pick["text"]), def.slip_card_s)
	printed.emit(slip, String(pick["text"]))
	return slip


func _on_slip_gone(slip: SlipScript) -> void:
	slips.erase(slip)
	slip.queue_free()


func _state() -> GameStateScript:
	if game_state != null:
		return game_state
	if is_inside_tree():
		return get_node_or_null("/root/GameState") as GameStateScript
	return null


## A token was touched: the line pays once per save file (GameState), and the game is saved so it stays paid.
func _on_token_taken(line_id: String, amount: int) -> void:
	var state: GameStateScript = _state()
	if state == null or not state.pay_reward(line_id, amount):
		return
	reward_paid.emit(line_id, amount)
	var saves: SaveSystemScript = save_system
	if saves == null and is_inside_tree():
		saves = get_node_or_null("/root/SaveSystem") as SaveSystemScript
	if saves != null:
		saves.save_game(state)


## A new life: the slips are gone (the range is built again; a test may call this).
func reset() -> void:
	for slip: SlipScript in slips:
		if is_instance_valid(slip):
			slip.queue_free()
	slips.clear()
	timer_s = -1.0
	if card != null:
		card.tick(1000.0)
