extends Node3D
## The boss's cheese sheets and the cheese that sticks to him (task 3d-5c; data: the curtain's and the blanket's defs). The curtain's sheets outlive their attack (the scheduler frees a runner when its attack
## is over), so this node owns them from the pour on, and is built with the fight (KitchenArena): a death, which builds the arena anew, clears them with it. It is also what holds him: the curtain's sheets and the
## blanket stick him through it (`stick_body`: the existing `stick` status, with this node as its source), the scheduler asks `holds_him()` (no new attack starts while he is stuck in cheese) and it shows the
## existing wiggle hint while he is.
## - A sheet (`add_sheet`): a box `sheet_thick_m` thick that pours down from the top in `pour_s`, stays until `life_s` is up and is then gone. At most `max_sheets` are alive: one more takes the oldest's place.
## - Walking or jumping into a poured part sticks him (no damage) and puts him beside the sheet on the side he came from; a body that rolls through tears it open and removes it; boss attacks, thrown rice cake
##   and sauce pass through it (it has no collision at all: the body is checked here). After he got free he is held out for `free_grace_s`.
## - When the shell stops being MELTED (water, time, the lid, the re-melt) every sheet hardens and shatters at once: nothing of it can stick him, and he is let go if it held him. The boss beaten or his death clears them.
## Gray box: a translucent yellow box.

const CurtainDefScript := preload("res://hazards/boss_cheese_curtain_def.gd")
const StickDefScript := preload("res://hazards/stick_def.gd")
const FightScript := preload("res://hazards/boss_fight.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const PrologueUiScript := preload("res://prologue/prologue_ui.gd")

var enabled: bool = true

var _fight: FightScript = null
var _game_state: Object = null
var _m: float = 0.1745
var _half_w: float = 0.48
var _sheets: Array[Dictionary] = []
var _hint: Node = null
var _stick_time_s: float = 10.0
var _was_holding: bool = false
var _grace_left: float = 0.0
var _seq: int = 0


func build(fight: FightScript, game_state: Object, m_per_cm: float, body_half_width_m: float) -> void:
	_fight = fight
	_game_state = game_state
	_m = m_per_cm
	_half_w = body_half_width_m
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("boss_cheese_sheets")


func set_enabled(on: bool) -> void:
	enabled = on


# --- Reading it (tests) ------------------------------------------------------------------------------------

## The sheets that can stick him (poured or pouring; not the ones that are breaking up).
func live_count() -> int:
	var n: int = 0
	for sheet: Dictionary in _sheets:
		if String(sheet["state"]) == "live":
			n += 1
	return n


## Every sheet node still in the tree (the breaking ones too).
func nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for sheet: Dictionary in _sheets:
		out.append(sheet["node"])
	return out


func live_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for sheet: Dictionary in _sheets:
		if String(sheet["state"]) == "live":
			out.append(sheet["node"])
	return out


func sheet_age(node: MeshInstance3D) -> float:
	for sheet: Dictionary in _sheets:
		if sheet["node"] == node:
			return float(sheet["age"])
	return -1.0


func player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


## He is stuck to cheese of this node's (a sheet, or the blanket).
func holds_him() -> bool:
	var body: Node3D = player()
	return body != null and body.has_method("is_stuck_by") and bool(body.call("is_stuck_by", self))


func wiggle_hint_visible() -> bool:
	return _hint != null and bool(_hint.call("wiggle_visible"))


# --- Making sheets and sticking him -------------------------------------------------------------------------

## A sheet pours down at x onto the surface whose top is `floor_y`. `depth` is the lane's depth (m).
func add_sheet(def: CurtainDefScript, x: float, floor_y: float, depth: float) -> MeshInstance3D:
	while live_count() >= maxi(def.max_sheets, 1):
		var oldest: Dictionary = {}
		for sheet: Dictionary in _sheets:
			if String(sheet["state"]) == "live" and (oldest.is_empty() or int(sheet["order"]) < int(oldest["order"])):
				oldest = sheet
		if oldest.is_empty():
			break
		_kill(oldest, "melt")
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "CheeseSheet_%d" % _seq
	node.mesh = PrologueSetScript.box_mesh(Vector3.ONE)
	var mat: StandardMaterial3D = PrologueSetScript.material(def.sheet_color)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.2
	node.material_override = mat
	node.set_meta("kind", "cheese_sheet")
	add_child(node)
	var sheet: Dictionary = {"node": node, "mat": mat, "def": def, "x": x, "floor": floor_y, "top": floor_y + def.sheet_height_m, "depth": depth, "age": 0.0, "state": "live", "t": 0.0, "order": _seq, "poured": 0.0}
	_seq += 1
	_sheets.append(sheet)
	_pose(sheet)
	return node


## The existing `stick` status with this node as its source: no walking, no jumping, `wiggle_required` presses, `hits` enemy hits or `timeout_s` free him. False when he cannot be stuck (already stuck,
## held, dead).
func stick_body(body: Node3D, wiggle_required: int, hits: int, timeout_s: float) -> bool:
	var def: StickDefScript = StickDefScript.new()
	def.wiggle_required = wiggle_required
	def.enemy_hits_required = hits
	def.timeout_s = timeout_s
	def.rearm_s = 0.0
	if not bool(body.call("apply_stick", def, self)):
		return false
	_stick_time_s = timeout_s
	_was_holding = true
	_ensure_hint()
	return true


## He is let go (the cheese that held him hardened, shattered or was cleared).
func free_him() -> void:
	var body: Node3D = player()
	if body != null and holds_him():
		body.set("stuck", null)
		body.emit_signal("stick_released", "shatter")
	_hide_hint()
	_was_holding = false


func _ensure_hint() -> void:
	if _hint == null:
		_hint = PrologueUiScript.new()
		_hint.name = "WiggleHint"
		add_child(_hint)


func _hide_hint() -> void:
	if _hint != null and is_instance_valid(_hint):
		_hint.call("set_wiggle", false, 0.0, 1.0)


# --- Breaking and clearing ----------------------------------------------------------------------------------

## Every sheet hardens and shatters at once, harmlessly; he is let go if one holds him.
func shatter_all() -> void:
	for sheet: Dictionary in _sheets:
		if String(sheet["state"]) == "live":
			_kill(sheet, "shatter")
	if holds_him():
		free_him()


## Nothing of it is left (a death, the boss beaten, the fight held): no sheet, no hint, and he is let go.
func clear_all() -> void:
	if holds_him():
		free_him()
	for sheet: Dictionary in _sheets:
		_free_node(sheet["node"])
	_sheets.clear()
	_hide_hint()
	_was_holding = false
	_grace_left = 0.0


func _kill(sheet: Dictionary, why: String) -> void:
	if String(sheet["state"]) != "live":
		return
	sheet["state"] = "breaking"
	sheet["t"] = 0.0
	sheet["why"] = why
	var def: CurtainDefScript = sheet["def"]
	if why == "shatter":
		(sheet["mat"] as StandardMaterial3D).albedo_color = def.hard_color


func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


# --- Each frame ----------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if _beaten():
		clear_all()
		return
	var body: Node3D = player()
	if body != null and String(body.call("state_name")) == "dead":
		clear_all()
		return
	if live_count() > 0 and _fight != null and is_instance_valid(_fight) and String(_fight.call("shell_state")) != "melted":
		shatter_all()
	var keep: Array[Dictionary] = []
	for sheet: Dictionary in _sheets:
		if _step(sheet, delta, body):
			keep.append(sheet)
		else:
			_free_node(sheet["node"])
	_sheets = keep
	_step_him(delta, body)


func _beaten() -> bool:
	return (_game_state != null and bool(_game_state.get("boss_defeated"))) or (_fight != null and is_instance_valid(_fight) and _fight.is_beaten())


## One sheet; false = it is gone.
func _step(sheet: Dictionary, delta: float, body: Node3D) -> bool:
	var def: CurtainDefScript = sheet["def"]
	if String(sheet["state"]) == "breaking":
		var t: float = float(sheet["t"]) + delta
		sheet["t"] = t
		if t >= def.shatter_s:
			return false
		var node: MeshInstance3D = sheet["node"]
		node.scale.x = def.sheet_thick_m * (1.0 - t / maxf(def.shatter_s, 0.01))
		return true
	var age: float = float(sheet["age"]) + delta
	sheet["age"] = age
	if age >= def.life_s:
		return false
	sheet["poured"] = clampf(age / maxf(def.pour_s, 0.01), 0.0, 1.0)
	_pose(sheet)
	if body != null and not _is_free_of_sheets(body):
		_touch(sheet, body)
	return true


## The poured part of the sheet is a box from the surface's top up to the top of the pour.
func _pose(sheet: Dictionary) -> void:
	var def: CurtainDefScript = sheet["def"]
	var node: MeshInstance3D = sheet["node"]
	var full: float = float(sheet["top"]) - float(sheet["floor"])
	var len: float = maxf(full * float(sheet["poured"]), 0.01)
	var mat: StandardMaterial3D = sheet["mat"]
	mat.albedo_color = def.sheet_color
	node.scale = Vector3(def.sheet_thick_m, len, float(sheet["depth"]))
	node.global_position = Vector3(float(sheet["x"]), float(sheet["top"]) - len * 0.5, 0.0)


## The bottom of the poured part (it pours from the top down).
func _bottom(sheet: Dictionary) -> float:
	var full: float = float(sheet["top"]) - float(sheet["floor"])
	return float(sheet["top"]) - full * float(sheet["poured"])


func _overlaps(sheet: Dictionary, body: Node3D) -> bool:
	var def: CurtainDefScript = sheet["def"]
	var hh: float = float(body.get("body_half_height"))
	var dx: float = absf(body.global_position.x - float(sheet["x"]))
	return dx < def.sheet_thick_m * 0.5 + _half_w and body.global_position.y + hh > _bottom(sheet) and body.global_position.y - hh < float(sheet["top"])


func _is_free_of_sheets(body: Node3D) -> bool:
	return String(body.call("state_name")) == "dead" or body.get("held_by") != null


func _touch(sheet: Dictionary, body: Node3D) -> void:
	if not _overlaps(sheet, body):
		return
	var def: CurtainDefScript = sheet["def"]
	if String(body.call("state_name")) == "roll":
		_kill(sheet, "tear") # a roll tears it open
		return
	var side: float = signf(body.global_position.x - float(sheet["x"]))
	if side == 0.0:
		side = -signf(float(body.get("facing")))
		if side == 0.0:
			side = 1.0
	var out_x: float = float(sheet["x"]) + side * (def.sheet_thick_m * 0.5 + _half_w + def.stick_gap_m)
	if _grace_left > 0.0 or bool(body.call("is_stuck")):
		if _grace_left > 0.0 and not bool(body.call("is_stuck")):
			body.global_position.x = out_x # just free: it holds him out on the side he came from
			body.set("velocity", Vector3(0.0, (body.get("velocity") as Vector3).y, 0.0))
		return
	if stick_body(body, def.wiggle_required, def.enemy_hits_required, def.timeout_s):
		body.global_position.x = out_x # he comes out on the side he came from


## The stuck him: the wiggle hint, and the grace once he is free.
func _step_him(delta: float, body: Node3D) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)
	if body == null:
		return
	if holds_him():
		_ensure_hint()
		var status: Object = body.get("stuck")
		var wiggle: Object = status.get("wiggle")
		_hint.call("set_wiggle", true, float(wiggle.call("progress")), clampf(float(status.get("time")) / maxf(_stick_time_s, 0.01), 0.0, 1.0))
		_was_holding = true
	elif _was_holding:
		_was_holding = false
		_hide_hint()
		var curtain_grace: float = 0.0
		for sheet: Dictionary in _sheets:
			curtain_grace = maxf(curtain_grace, (sheet["def"] as CurtainDefScript).free_grace_s)
		_grace_left = curtain_grace


func _exit_tree() -> void:
	_was_holding = false
