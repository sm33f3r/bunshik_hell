extends "res://items/usable_object.gd"
## The 정수기 (the water_dispenser fixture). It is a usable object like the water bottle and the pots, so
## `special` near it works the same way: the highlight (dim without the 나트륨), the cost, the refusal.
## What is its own: it never runs out, and it pours only when a 라면 stands in the zone under the spout
## (otherwise "no target", nothing spent). A pour runs for `pour_s`, and each thing that water swells
## takes ONE "water" hit per pour through the reaction table. Numbers: the fixture's params.
## Origin: the floor under the spout.

## A pour started (and was paid for).
signal poured
## `special` with nothing to pour on: nothing spent.
signal no_target

const FixturePlacementScript := preload("res://maps/layout/fixture_placement.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const EnemyBaseScript := preload("res://enemies/enemy_base.gd")

const NO_TARGET_TEXT: String = "no target"
const NO_TARGET_S: float = 0.8
const WATER_COLOR: Color = Color(0.35, 0.65, 1.0, 0.7)
## Feet within this of the floor count as standing under the spout.
const FLOOR_TOLERANCE_M: float = 1.0

var spout_x: float = 0.0
var floor_y: float = 0.0
var spout_height: float = 3.0
var zone_width_m: float = 2.0
## Seconds the current pour still runs (0 = idle).
var pour_left: float = 0.0
## Counters for tests.
var pours: int = 0
var no_targets: int = 0

var _stream: MeshInstance3D
var _feedback: Label3D
var _feedback_left: float = 0.0


## Called by the section builder once the meshes are there.
func setup_pour(fixture: FixturePlacementScript, state: GameStateScript, p_spout_height: float) -> void:
	zone_width_m = float(fixture.params.get("pour_zone_width_m", 2.0))
	def = EnvSpecialDefScript.new()
	def.id = fixture.id
	def.display_name = "정수기"
	def.kind = EnvSpecialDefScript.KIND_POUR_WATER
	def.natrium_cost = int(fixture.params.get("sodium_cost", 1))
	def.use_range_m = float(fixture.params.get("use_range_m", 3.0))
	def.sheet_lifetime_s = float(fixture.params.get("pour_s", 2.0))
	def.reach_m = zone_width_m
	if state != null:
		game_state = state
	var at: Vector3 = global_position if is_inside_tree() else position
	spout_x = at.x
	floor_y = at.y
	spout_height = p_spout_height
	var unit: MeshInstance3D = get_node_or_null("Unit") as MeshInstance3D
	if unit != null:
		_mat = (unit.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		unit.material_override = _mat
	_stream = PrologueSetScript.add_mesh(self, "Stream", PrologueSetScript.box_mesh(Vector3(0.35, spout_height, 0.35)),
		WATER_COLOR, Vector3(0.0, spout_height * 0.5, 0.0))
	_stream.visible = false
	_label = _text_label("%s\n[special: %d 나트륨]" % [def.display_name, def.natrium_cost], spout_height + 1.1)
	_feedback = _text_label(NO_TARGET_TEXT, spout_height - 0.8)
	set_highlight(Highlight.NONE)


func _text_label(text: String, height: float) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.pixel_size = 0.006
	label.outline_size = 10
	label.position = Vector3(0.0, height, 0.0)
	label.visible = false
	add_child(label)
	return label


func can_use() -> bool:
	return def != null and pour_left <= 0.0


## Along the floor only: the spout is high above his head.
func distance_to(point: Vector3) -> float:
	return absf(point.x - spout_x)


func in_range_of(point: Vector3) -> bool:
	return can_use() and distance_to(point) <= def.use_range_m \
		and point.y >= floor_y - FLOOR_TOLERANCE_M and point.y <= floor_y + spout_height


## The living things under the spout that water swells (a 라면), by the reaction table.
func targets() -> Array[EnemyBaseScript]:
	var out: Array[EnemyBaseScript] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: EnemyBaseScript = node as EnemyBaseScript
		if enemy == null or not enemy.alive or not enemy.is_visible_in_tree() or enemy.reaction_table == null:
			continue
		if enemy.reaction_table.lookup(ReactionTableScript.ATTACK_WATER, enemy.material_key())["reaction"] \
				!= ReactionTableScript.REACTION_SWELL:
			continue
		if absf(enemy.global_position.x - spout_x) <= zone_width_m * 0.5 \
				and absf(enemy.global_position.y - floor_y) <= FLOOR_TOLERANCE_M:
			out.append(enemy)
	return out


## Spends the 나트륨 and pours, if there is something to pour on. False = nothing happened, nothing spent.
func try_use(state: GameStateScript, _facing_dir: float) -> bool:
	if not can_use() or state == null or state.sodium < def.natrium_cost:
		return false
	if targets().is_empty():
		no_targets += 1
		_feedback_left = NO_TARGET_S
		_feedback.visible = true
		no_target.emit()
		return false
	if not state.spend_sodium(def.natrium_cost):
		return false
	pours += 1
	pour_left = def.sheet_lifetime_s
	hit_ids.clear()
	last_hits.clear()
	set_highlight(Highlight.NONE)
	_stream.visible = true
	_spill()
	_soak()
	poured.emit()
	return true


## The puddle: the water sheet, as a picture only (the pour does the hitting).
func _spill() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	var sheet: Node3D = WaterSheetScript.new()
	sheet.setup(zone_width_m, 1.0, def.sheet_lifetime_s)
	sheet.splashes = false
	add_child(sheet)
	sheet.position = Vector3(-zone_width_m * 0.5, 0.02, 0.0)
	_sheet = sheet


## Everything under the spout that has not been wetted by this pour is hit once.
func _soak() -> void:
	for enemy: EnemyBaseScript in targets():
		var id: int = enemy.get_instance_id()
		if hit_ids.has(id):
			continue
		hit_ids.append(id)
		last_hits.append(enemy)
		enemy.receive_attack(ReactionTableScript.ATTACK_WATER, 1.0)


func _physics_process(delta: float) -> void:
	if pour_left > 0.0:
		pour_left = maxf(pour_left - delta, 0.0)
		_soak()
		if pour_left <= 0.0:
			_stream.visible = false
	if _feedback_left > 0.0:
		_feedback_left = maxf(_feedback_left - delta, 0.0)
		if _feedback_left <= 0.0:
			_feedback.visible = false


func feedback_visible() -> bool:
	return _feedback != null and _feedback.visible


func pouring() -> bool:
	return pour_left > 0.0


func reset() -> void:
	pour_left = 0.0
	_feedback_left = 0.0
	hit_ids.clear()
	last_hits.clear()
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null
	if _stream != null:
		_stream.visible = false
	if _feedback != null:
		_feedback.visible = false
	set_highlight(Highlight.NONE)
