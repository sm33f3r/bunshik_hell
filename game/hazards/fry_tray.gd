extends Node3D
## The tray of frozen 튀김 on the K3 range: seven pieces (from data) standing frozen on a steel tray beside the burners. Each has
## its own thaw clock (a base time plus a stagger, so they wake one by one); the clocks run `heat_rate` times faster while a lit
## burner is within heat range of the tray. A clock that is out starts the piece's telegraph (it shakes, its ice cracks), and
## when that is over the piece comes alive. Nothing here is needed to get on: the 튀김 are never required for progress.
## The tray is a node of the range, which every life builds anew: death or a respawn refreezes all of them, clocks at zero.
## `step` is the whole clock, so a test can drive it without a scene.

signal piece_woke(index: int)

const TrayDefScript := preload("res://hazards/fry_tray_def.gd")
const FriedScript := preload("res://enemies/fried.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: TrayDefScript
var m_per_cm: float = 0.1745
## The burners of the range (id -> StoveBurner); the tray asks which are lit and near.
var burners: Dictionary = {}
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null
## Pieces in tray order (the left one first).
var pieces: Array[FriedScript] = []
## Thaw progress in seconds of 1x time, one per piece; the number of times each was started.
var progress: Array[float] = []
var started: Array[bool] = []
var activated: bool = false


## `p_origin` is the tray's left end on the range top, local to this node's parent (the range).
func setup(p_def: TrayDefScript, p_m_per_cm: float, p_burners: Dictionary) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	burners = p_burners
	add_to_group("fry_trays")
	_build_tray()
	var x: float = 0.0
	for piece_def: Resource in def.pieces:
		var piece: FriedScript = FriedScript.new()
		piece.name = "Fry%d" % pieces.size()
		piece.configure(piece_def, m_per_cm)
		var length: float = piece.length_m
		piece.position = Vector3(x + length * 0.5, 0.0, 0.0)
		x += length + def.gap_cm * m_per_cm
		add_child(piece)
		pieces.append(piece)
		progress.append(0.0)
		started.append(false)
	_sync()


func _sync() -> void:
	for piece: FriedScript in pieces:
		piece.target_player = target_player


func set_player(player: Node3D) -> void:
	target_player = player
	_sync()


func tray_left() -> float:
	return _origin().x


func tray_right() -> float:
	return _origin().x + def.length_cm * m_per_cm


func _origin() -> Vector3:
	if is_inside_tree():
		return global_position
	var parent: Node3D = get_parent() as Node3D
	return position + (parent.position if parent != null else Vector3.ZERO)


# --- The thaw -----------------------------------------------------------------------------------------

## When piece `index` starts to shake, in seconds of 1x thaw time.
func threshold(index: int) -> float:
	return def.thaw_base_s + def.thaw_stagger_s * float(index)


## Is a lit burner within heat range of the tray?
func heated() -> bool:
	if def == null:
		return false
	var reach: float = def.heat_range_cm * m_per_cm
	for burner: Node3D in burners.values():
		if not bool(burner.get("lit")):
			continue
		var x: float = float(burner.call("center_x"))
		var gap: float = maxf(maxf(tray_left() - x, x - tray_right()), 0.0)
		if gap <= reach:
			return true
	return false


## 1 normally, `heat_rate` while heated.
func rate() -> float:
	return def.heat_rate if heated() else 1.0


## He is close enough for the clocks to start (once started they keep running for the life).
func _check_activation() -> void:
	if activated:
		return
	var player: Node3D = target_player if (target_player != null and is_instance_valid(target_player)) else (
		get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null)
	if player == null:
		return
	var at: Vector3 = player.global_position if player.is_inside_tree() else player.position
	var origin: Vector3 = _origin()
	var gap: float = maxf(maxf(origin.x - at.x, at.x - tray_right()), 0.0)
	if gap <= def.activate_range_m:
		activated = true


## One physics tick of the thaw.
func step(delta: float) -> void:
	if def == null:
		return
	_check_activation()
	if not activated:
		return
	var speed: float = rate()
	for i: int in pieces.size():
		var piece: FriedScript = pieces[i]
		if not is_instance_valid(piece) or not piece.alive or started[i]:
			continue
		progress[i] += delta * speed
		piece.set_thaw(progress[i] / maxf(threshold(i), 0.01))
		if progress[i] >= threshold(i):
			started[i] = true
			piece.begin_shake(def.telegraph_s)
			if not piece.woke.is_connected(_on_woke):
				piece.woke.connect(_on_woke.bind(i))


func _on_woke(index: int) -> void:
	piece_woke.emit(index)


func _physics_process(delta: float) -> void:
	step(delta)


## Every life starts over: all frozen again on the tray, the clocks at zero.
func reset() -> void:
	activated = false
	for i: int in pieces.size():
		progress[i] = 0.0
		started[i] = false
		var piece: FriedScript = pieces[i]
		if not is_instance_valid(piece):
			continue
		piece.reset()
		piece.position = Vector3(piece.position.x, 0.0, 0.0)


func alive_count() -> int:
	var n: int = 0
	for piece: FriedScript in pieces:
		if is_instance_valid(piece) and piece.alive and piece.phase == FriedScript.Phase.ALIVE:
			n += 1
	return n


## A flat steel tray under the pieces: a picture only, flush with the range top.
func _build_tray() -> void:
	var length: float = def.length_cm * m_per_cm
	var h: float = def.tray_height_cm * m_per_cm
	SetScript.add_mesh(self, "Tray", SetScript.box_mesh(Vector3(length, h, 1.1)), def.tray_color, Vector3(length * 0.5, h * 0.5, 0.0))
	SetScript.add_mesh(self, "Rim", SetScript.box_mesh(Vector3(length + 0.1, h * 1.8, 0.1)), def.tray_color.darkened(0.2), Vector3(length * 0.5, h * 0.9, 0.55))
