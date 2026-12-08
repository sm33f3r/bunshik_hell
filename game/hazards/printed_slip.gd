extends AnimatableBody3D
## One slip of paper printed by a MessagePrinter (hazards/message_printer.gd): a paper platform he can jump up through (a one-way
## ledge, like the table-top ledges). It sags under his weight, tears off `tear_after_s` after he first lands on it and falls; a slip
## nobody lands on drops after `drop_unused_s`. A slip whose line carries DDEOK shows a token he collects by touching it.
## Its origin is the middle of its top surface. `step` is the whole clock, so a test can drive it without a scene.

signal torn
signal gone
signal token_taken(line_id: String, amount: int)

enum Phase { PRINTING, HANGING, FALLING, GONE }

const PrinterDefScript := preload("res://hazards/printer_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const MessageFontScript := preload("res://systems/message_font.gd")
const Layers := preload("res://systems/layers.gd")

const DEPTH_M: float = 2.4
const SHEET_HEIGHT_M: float = 1.7

var def: PrinterDefScript
var m_per_cm: float = 0.1745
var text: String = ""
var line_id: String = ""
var token_amount: int = 0
var token_active: bool = false
var phase: Phase = Phase.PRINTING
var age_s: float = 0.0
## Seconds since he first landed on it (-1 = nobody has) and whether he stands on it now.
var landed_s: float = -1.0
var standing: bool = false
var sag: float = 0.0
var target_player: Node3D = null

var _rest_y: float = 0.0
var _vy: float = 0.0
var _fall_age: float = 0.0
var _shape: CollisionShape3D
var _picture: Node3D
var _token: Node3D


func setup(p_def: PrinterDefScript, p_m_per_cm: float, p_text: String, p_line_id: String, p_token_amount: int) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	text = p_text
	line_id = p_line_id
	token_amount = p_token_amount
	token_active = p_token_amount > 0
	collision_layer = Layers.ONE_WAY
	collision_mask = 0
	sync_to_physics = false
	add_to_group("one_way")
	add_to_group("hazards")
	add_to_group("printed_slips")
	var width: float = width_m()
	var thick: float = thickness_m()
	_shape = CollisionShape3D.new()
	_shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, thick, DEPTH_M)
	_shape.shape = box
	_shape.position = Vector3(0.0, -thick * 0.5, 0.0)
	add_child(_shape)
	_picture = Node3D.new()
	_picture.name = "Picture"
	add_child(_picture)
	SetScript.add_mesh(_picture, "Paper", SetScript.box_mesh(Vector3(width, thick, 1.6)), def.paper_color, Vector3(0.0, -thick * 0.5, 0.0))
	# The part that curls down in front of the printer: a hanging sheet with the text on it.
	SetScript.add_mesh(_picture, "Sheet", SetScript.box_mesh(Vector3(width, SHEET_HEIGHT_M, 0.05)), def.paper_color.darkened(0.04), Vector3(0.0, -SHEET_HEIGHT_M * 0.5, 0.9))
	var label: Label3D = Label3D.new()
	label.name = "Text"
	label.text = text
	label.font = MessageFontScript.font()
	label.font_size = 28
	label.pixel_size = 0.0045
	label.modulate = Color(0.1, 0.1, 0.12)
	label.outline_size = 0
	label.width = width / 0.0045
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.position = Vector3(0.0, -0.1, 0.95)
	_picture.add_child(label)
	if token_active:
		_token = Node3D.new()
		_token.name = "Token"
		_token.position = Vector3(0.0, 0.55, 0.0)
		add_child(_token)
		var disc: MeshInstance3D = SetScript.add_mesh(_token, "Ddeok", SetScript.cylinder_mesh(def.token_radius_cm * m_per_cm, def.token_radius_cm * m_per_cm, 0.35), def.token_color, Vector3.ZERO)
		disc.rotation.x = PI * 0.5
	_picture.scale.x = 0.05
	_rest_y = position.y


func width_m() -> float:
	return def.slip_width_cm * m_per_cm


func thickness_m() -> float:
	return maxf(def.slip_thickness_cm * m_per_cm, 0.15)


## The top of the paper where he stands, in the world.
func top_y() -> float:
	return global_position.y if is_inside_tree() else position.y


func set_player(player: Node3D) -> void:
	target_player = player


## Tests and tools: the slip's timers (printing, hanging, falling) stop while off and go on again after.
func set_enabled(on: bool) -> void:
	set_physics_process(on)


func _player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	match phase:
		Phase.PRINTING, Phase.HANGING:
			_step_hanging(delta)
		Phase.FALLING:
			_step_falling(delta)


func _step_hanging(delta: float) -> void:
	age_s += delta
	if phase == Phase.PRINTING:
		_picture.scale.x = clampf(age_s / maxf(def.print_in_s, 0.01), 0.05, 1.0)
		if age_s >= def.print_in_s:
			phase = Phase.HANGING
			_picture.scale.x = 1.0
	var player: Node3D = _player()
	standing = _is_standing(player)
	if standing and landed_s < 0.0:
		landed_s = 0.0
	elif landed_s >= 0.0:
		landed_s += delta
	var rate: float = def.sag_m / maxf(def.sag_s, 0.01)
	sag = clampf(sag + (rate if standing else -rate) * delta, 0.0, def.sag_m)
	_set_y(_rest_y - sag)
	if token_active and player != null:
		_try_token(player)
	if (landed_s >= 0.0 and landed_s >= def.tear_after_s) or age_s >= def.drop_unused_s:
		tear_off()


func _is_standing(player: Node3D) -> bool:
	if player == null or not bool(player.get("grounded")):
		return false
	var half: float = float(player.get("body_half_height")) if player.get("body_half_height") != null else 0.32
	var origin: Vector3 = global_position if is_inside_tree() else position
	var feet: float = player.global_position.y - half
	return absf(player.global_position.x - origin.x) <= width_m() * 0.5 + 0.1 and absf(feet - origin.y) <= 0.3


func _try_token(player: Node3D) -> void:
	var origin: Vector3 = global_position if is_inside_tree() else position
	var dy: float = player.global_position.y - (origin.y + 0.55)
	if absf(player.global_position.x - origin.x) <= width_m() * 0.5 + def.token_radius_cm * m_per_cm and absf(dy) <= 1.2:
		take_token()


## He touched the token: it is his (the printer pays it) and gone from the slip.
func take_token() -> void:
	if not token_active:
		return
	token_active = false
	if _token != null:
		_token.visible = false
	token_taken.emit(line_id, token_amount)


## Local to the printer, like `_rest_y`.
func _set_y(y: float) -> void:
	position.y = y


## The slip lets go (torn by his weight, or unused too long): it falls and is gone a moment later; no collision any more.
func tear_off() -> void:
	if phase == Phase.FALLING or phase == Phase.GONE:
		return
	phase = Phase.FALLING
	_vy = 0.0
	_fall_age = 0.0
	collision_layer = 0
	standing = false
	if token_active and _token != null:
		_token.visible = false
		token_active = false
	torn.emit()


func _step_falling(delta: float) -> void:
	_fall_age += delta
	_vy -= def.fall_gravity * delta
	_set_y(position.y + _vy * delta)
	_picture.rotation.z = minf(_fall_age * 1.2, 0.8)
	if _fall_age >= def.fall_life_s:
		phase = Phase.GONE
		gone.emit()


func is_hanging() -> bool:
	return phase == Phase.PRINTING or phase == Phase.HANGING
