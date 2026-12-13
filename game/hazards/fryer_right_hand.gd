extends Node3D
## The K4 fryer cook's RIGHT hand (task 3c-ii-e2; data: hazards/fryer_hand_def.gd, which also holds its timeline). Two tools, one in
## the hand at a time, the other lying on the fryer's control panel behind the lane; a loop on the fryer's clock:
##   SWEEP   the SKIMMER comes over the swept vat, lowers to the oil, skims across it at the surface, lifts and flicks up and to
##           the right. Its head is a platform (hazards/fryer_skimmer.gd): what stands on it rides with it, and the flick throws
##           what is on it on one fixed arc (data) onto the high shelf. Standing on it is not being in the oil.
##   PAUSE
##   TONGS   (hazards/fryer_tongs.gd) aimed at the start of the turn at where he is (on a rim, a basket or in the skimmer's reach)
##           or else at a 튀김; open over the spot with a ground shadow for `aim_s`, then they snap. He is held without damage
##           and wiggles left and right to get free (the 집게's wiggle) within `wiggle_s`; free, he drops where he is; not free, the
##           cook carries him over the nearest vat and lets him fall into the oil. A 튀김 they catch is dropped into the oil
##           (re-fried).
##   PAUSE
## The cook's left hand and the baskets are not touched. `step(delta, player)` is the whole clock (the fryer calls it).
## The node stays at the world origin; every place here is a world coordinate.

signal flicked(thrown: Array)
signal aimed(kind: String, at: Vector3)
signal grabbed(thing: Node3D)
signal freed(thing: Node3D)
signal dropped(thing: Node3D, vat_index: int)

const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const SkimmerScript := preload("res://hazards/fryer_skimmer.gd")
const TongsScript := preload("res://hazards/fryer_tongs.gd")
const CookScript := preload("res://hazards/fryer_cook.gd")
const VatScript := preload("res://hazards/fryer_vat.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const WiggleScript := preload("res://systems/wiggle.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")

enum Tongs { IDLE, APPROACH, TELEGRAPH, CLOSING, HELD, CARRY, RETURN }

## The tongs' pitch when the cook holds them (degrees over the horizontal): the tips point down and forward.
const TONGS_PITCH_DEG: float = 50.0
## The tips grip a body this far over its feet (metres).
const GRIP_OVER_FEET_M: float = 0.5

var def: HandDefScript
var m_per_cm: float = 0.1745
var cook: CookScript
var vats: Array[VatScript] = []
var baskets: Array[BasketScript] = []
## Each rim's x range, left to right.
var rims: Array[Vector2] = []
var rim_y: float = 0.0
var floor_y: float = 0.0
var left_x: float = 0.0
var panel_top_y: float = 0.0
var panel_z: float = 0.0
var skimmer: SkimmerScript
var tongs: TongsScript
var enabled: bool = true
## The right hand's own clock (the fryer's).
var clock: float = 0.0
## Where the pieces are asked for and put: set by the fryer (its fried pieces; alive enemies on the head; position helpers).
var fried_source: Callable = Callable()
var enemy_source: Callable = Callable()
var pos_fn: Callable = Callable()
var place_fn: Callable = Callable()

# The tongs' turn.
var tongs_state: Tongs = Tongs.IDLE
var aim_kind: String = "none"
## The spot: its x and the surface's y (the z is 0).
var aim_at: Vector3 = Vector3.ZERO
var aim_zone: String = ""
var held: Node3D = null
var wiggle: WiggleScript = null
## Counters for tests.
var sweeps: int = 0
var flicks: int = 0
var thrown_total: int = 0
var turns: int = 0
var skipped: int = 0
var grabs: int = 0
var escapes: int = 0
var drops: int = 0
var misses: int = 0

var _player: Node3D = null
var _seg_key: int = -1
var _seg_kind: int = -1
var _thrown: bool = false
var _snapped: bool = false
var _turn_t: float = 0.0
var _carry_t0: float = 0.0
var _carry_from: Vector3 = Vector3.ZERO
var _carry_to: Vector3 = Vector3.ZERO
var _drop_vat: int = -1
var _ret_t0: float = 0.0
var _ret_from: Dictionary = {}


## `p_cook`: the cook (his right hand is index 1); `p_vats` and `p_baskets`: the fryer's; `p_rims`: each rim's x range; the rest are
## world places: the rim top, the floor, the fryer's left end, the control panel's top and its z.
func setup(p_def: HandDefScript, p_m_per_cm: float, p_cook: CookScript, p_vats: Array[VatScript], p_baskets: Array[BasketScript],
		p_rims: Array[Vector2], p_rim_y: float, p_floor_y: float, p_left_x: float, p_panel_top_y: float, p_panel_z: float, p_lane_depth: float) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	cook = p_cook
	vats = p_vats
	baskets = p_baskets
	rims = p_rims
	rim_y = p_rim_y
	floor_y = p_floor_y
	left_x = p_left_x
	panel_top_y = p_panel_top_y
	panel_z = p_panel_z
	name = "RightHand"
	add_to_group("fryer_hands")
	skimmer = SkimmerScript.new()
	add_child(skimmer)
	skimmer.setup(def, m_per_cm, p_lane_depth)
	tongs = TongsScript.new()
	add_child(tongs)
	tongs.setup(def, m_per_cm)
	_pose_skimmer(0.0)
	_pose_tongs_rest()


func _exit_tree() -> void:
	release_all()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func set_enabled(on: bool) -> void:
	enabled = on


## Lets go of whatever the tongs hold (the room is going away, or a new life).
func release_all() -> void:
	if held != null and is_instance_valid(held):
		if held.has_method("release_grab"):
			held.call("release_grab")
		elif held.has_method("set_physics_process"):
			held.set_physics_process(true)
	held = null
	wiggle = null


func _pos(node: Node3D) -> Vector3:
	if pos_fn.is_valid():
		return pos_fn.call(node)
	return node.global_position if node.is_inside_tree() else node.position


func _set_pos(node: Node3D, at: Vector3) -> void:
	if place_fn.is_valid():
		place_fn.call(node, at)
	elif node.is_inside_tree():
		node.global_position = at
	else:
		node.position = at


func swept_vat() -> VatScript:
	return vats[clampi(def.vat_index, 0, vats.size() - 1)]


func _vat_cm() -> Vector2:
	var vat: VatScript = swept_vat()
	return Vector2((vat.left_x - left_x) / m_per_cm, (vat.right_x - left_x) / m_per_cm)


func _rest_top_cm() -> float:
	return (rim_y - swept_vat().oil_y) / m_per_cm + def.rest_over_rim_cm


# --- The clock -------------------------------------------------------------------------------------------

## One tick. `player`: the 떡 (or null).
func step(delta: float, player: Node3D) -> void:
	if not enabled or def == null or cook == null:
		return
	_player = player
	clock += delta
	var seg: Dictionary = def.segment_at(clock)
	var key: int = def.loop_number(clock) * 4 + int(seg["kind"])
	if key != _seg_key:
		if _seg_kind == HandDefScript.Kind.TONGS:
			_end_turn()
		_seg_key = key
		_seg_kind = int(seg["kind"])
		_begin_segment(_seg_kind)
	var local: float = float(seg["local"])
	match _seg_kind:
		HandDefScript.Kind.SWEEP:
			_step_sweep(local)
		HandDefScript.Kind.TONGS:
			_step_tongs(local)
		_:
			_pose_skimmer(0.0)
			_pose_tongs_rest()
			_drive_hand(0.0, Vector3.ZERO)


func _begin_segment(kind: int) -> void:
	if kind == HandDefScript.Kind.SWEEP:
		_thrown = false
		sweeps += 1
	elif kind == HandDefScript.Kind.TONGS:
		_begin_turn()


# --- The skimmer ------------------------------------------------------------------------------------------

func _pose_skimmer(local: float) -> float:
	var vc: Vector2 = _vat_cm()
	var pose: Dictionary = def.skimmer_at(local, vc.x, vc.y, _rest_top_cm())
	var vat: VatScript = swept_vat()
	var rest_z: float = panel_z - 0.12
	var head: Vector3 = Vector3(left_x + _cm(float(pose["x"])), vat.oil_y + _cm(float(pose["y"])), lerpf(0.0, rest_z, float(pose["z_k"])))
	var length: float = _cm(def.handle_length_cm)
	var angle: float = deg_to_rad(def.held_angle_deg)
	var held_vec: Vector3 = Vector3(0.0, sin(angle), -cos(angle)) * length
	var rest_vec: Vector3 = Vector3(-length, 0.0, 0.0)
	var vec: Vector3 = rest_vec.lerp(held_vec, float(pose["handle_k"]))
	var t_skim: float = def.reach_s + def.carry_s + def.lower_s + def.skim_s
	var tilt: float = 0.0
	if local > t_skim - 0.05:
		tilt = 0.5 * clampf(1.0 - absf(local - (t_skim + 0.6 * def.flick_s)) / (0.5 * def.flick_s + 0.15), 0.0, 1.0)
	skimmer.place(head, head + vec, tilt)
	return float(pose["hand"])


func _step_sweep(local: float) -> void:
	var hand: float = _pose_skimmer(local)
	_pose_tongs_rest()
	_drive_hand(hand, skimmer.grip)
	if not _thrown and local >= def.launch_time():
		_thrown = true
		_flick()


## The flick: everything standing on the head is thrown on the same arc (data).
func _flick() -> void:
	var launch: Vector2 = def.launch_mps
	var thrown: Array[Node3D] = []
	if _player != null and is_instance_valid(_player):
		var at: Vector3 = _pos(_player)
		var half: Variant = _player.get("body_half_height")
		if skimmer.holds(at.x, at.y - (float(half) if half != null else 0.32)) and _player.has_method("toss") and bool(_player.call("toss", launch)):
			thrown.append(_player)
	if enemy_source.is_valid():
		for node: Node3D in enemy_source.call():
			if is_instance_valid(node) and skimmer.holds(_pos(node).x, _pos(node).y):
				node.set("velocity", Vector3(launch.x, launch.y, 0.0))
				thrown.append(node)
	flicks += 1
	thrown_total += thrown.size()
	flicked.emit(thrown)


# --- The tongs: what they go for ---------------------------------------------------------------------------

## What is under (x, feet_y): the surface he is "on" and its y, as {"zone": "basket"|"rim"|"skimmer"|"floor", "y": float}, or empty.
## A body is on a surface when its feet are not under it and not more than `target_height_cm` over it.
func surface_under(x: float, feet_y: float) -> Dictionary:
	var up: float = _cm(def.target_height_cm)
	for basket: BasketScript in baskets:
		var top: float = basket.floor_top()
		if x >= basket.left_x() and x <= basket.right_x() and feet_y >= top - 0.3 and feet_y <= top + up:
			return {"zone": "basket", "y": top}
	for rim: Vector2 in rims:
		if x >= rim.x and x <= rim.y and feet_y >= rim_y - 0.3 and feet_y <= rim_y + up:
			return {"zone": "rim", "y": rim_y}
	var vat: VatScript = swept_vat()
	if x >= vat.left_x and x <= vat.right_x and feet_y >= vat.float_y - 0.3 and feet_y <= rim_y + 0.3:
		return {"zone": "skimmer", "y": maxf(feet_y, vat.float_y)}
	if absf(feet_y - floor_y) <= 0.3:
		return {"zone": "floor", "y": floor_y}
	return {}


## How far the cook's right shoulder and the tongs reach together (metres): his arm and the tongs' length.
func reach_m() -> float:
	return _cm(cook.def.upper_arm_cm + cook.def.forearm_cm) + _cm(def.tongs_length_cm) * def.tool_reach_fraction


## Can the tongs' tips get over a spot on this surface?
func reachable(x: float, surface_y: float) -> bool:
	var to: Vector3 = Vector3(x, surface_y + GRIP_OVER_FEET_M + _cm(def.hover_cm), 0.0)
	return cook.shoulder(1).distance_to(to) <= reach_m()


## The turn's target, chosen now: {"kind": "ddeok"|"fried"|"none", "at": Vector3 (x, the surface's y), "zone": String, "piece": Node3D}.
## Him first (when he is on a rim, a basket or in the skimmer's reach, and the tongs can get there), else the nearest 튀김 on one
## of those or on the floor; the floor is 1.4 m under the cook's shoulder, out of reach at the true scale, so it counts only when
## the numbers say so.
func choose_target(player: Node3D) -> Dictionary:
	var out: Dictionary = {"kind": "none", "at": Vector3.ZERO, "zone": "", "piece": null}
	if player != null and is_instance_valid(player) and not (player.has_method("state_name") and String(player.call("state_name")) == "dead"):
		var at: Vector3 = _pos(player)
		var half: Variant = player.get("body_half_height")
		var surf: Dictionary = surface_under(at.x, at.y - (float(half) if half != null else 0.32))
		if not surf.is_empty() and reachable(at.x, float(surf["y"])):
			return {"kind": "ddeok", "at": Vector3(at.x, float(surf["y"]), 0.0), "zone": String(surf["zone"]), "piece": null}
	if fried_source.is_valid():
		var best: float = INF
		var shoulder: Vector3 = cook.shoulder(1)
		for piece: Node3D in fried_source.call():
			if not is_instance_valid(piece):
				continue
			var p: Vector3 = _pos(piece)
			var surf: Dictionary = surface_under(p.x, p.y)
			if surf.is_empty() or not reachable(p.x, float(surf["y"])):
				continue
			var d: float = shoulder.distance_to(Vector3(p.x, float(surf["y"]), 0.0))
			if d < best:
				best = d
				out = {"kind": "fried", "at": Vector3(p.x, float(surf["y"]), 0.0), "zone": String(surf["zone"]), "piece": piece}
	return out


# --- The tongs: the turn ------------------------------------------------------------------------------------

func _begin_turn() -> void:
	turns += 1
	held = null
	wiggle = null
	_snapped = false
	tongs.hide_shadow()
	var target: Dictionary = choose_target(_player)
	aim_kind = String(target["kind"])
	aim_at = target["at"]
	aim_zone = String(target["zone"])
	if aim_kind == "none":
		tongs_state = Tongs.IDLE
		skipped += 1
		return
	tongs_state = Tongs.APPROACH
	aimed.emit(aim_kind, aim_at)


## A turn is over (its segment ended): nothing stays in the tongs.
func _end_turn() -> void:
	release_all()
	tongs.hide_shadow()
	tongs_state = Tongs.IDLE


func _hover_tip() -> Vector3:
	return Vector3(aim_at.x, aim_at.y + GRIP_OVER_FEET_M + _cm(def.hover_cm), 0.0)


func _hold_feet_y() -> float:
	return aim_at.y + _cm(def.lift_cm)


func _hold_tip() -> Vector3:
	return Vector3(aim_at.x, _hold_feet_y() + GRIP_OVER_FEET_M, 0.0)


func _rest_tip() -> Vector3:
	return Vector3(left_x + _cm(def.tongs_rest_x_cm), panel_top_y + _cm(def.tongs_thickness_cm) * 0.5, panel_z + 0.2)


## The vec from the tips to the hinge: at rest the tongs lie along the panel, held they point down and forward.
func _hinge_vec(k: float) -> Vector3:
	var length: float = _cm(def.tongs_length_cm)
	var pitch: float = deg_to_rad(TONGS_PITCH_DEG)
	return Vector3(-length, 0.0, 0.0).lerp(Vector3(0.0, sin(pitch), -cos(pitch)) * length, k)


func _pose_tongs(tip: Vector3, k: float, open: float, warn: bool = false) -> Vector3:
	var hinge: Vector3 = tip + _hinge_vec(k)
	tongs.place(tip, hinge, open, warn)
	return hinge


func _pose_tongs_rest() -> void:
	_pose_tongs(_rest_tip(), 0.0, 0.0)


func _step_tongs(local: float) -> void:
	_pose_skimmer(0.0)
	if tongs_state == Tongs.IDLE:
		_pose_tongs_rest()
		_drive_hand(0.0, Vector3.ZERO)
		return
	var hand: float = 1.0
	var hinge: Vector3
	if tongs_state == Tongs.RETURN:
		hinge = _step_return(local)
		hand = _return_hand(local)
	elif local < def.t_arrive():
		var u: float = BasketDefScript.smooth((local - def.t_reach_s) / maxf(def.t_carry_s, 0.001))
		hand = BasketDefScript.smooth(local / maxf(def.t_reach_s, 0.001)) if local < def.t_reach_s else 1.0
		var tip: Vector3 = _rest_tip().lerp(_hover_tip(), u) if local > def.t_reach_s else _rest_tip()
		hinge = _pose_tongs(tip, u, u * 0.6)
	elif local < def.t_snap():
		tongs_state = Tongs.TELEGRAPH
		tongs.show_shadow(Vector3(aim_at.x, aim_at.y, 0.0))
		var u: float = (local - def.t_arrive()) / maxf(def.aim_s, 0.001)
		hinge = _pose_tongs(_hover_tip(), 1.0, lerpf(0.6, 1.0, minf(u * 4.0, 1.0)), true)
	elif local < def.t_grip_end():
		if not _snapped:
			_snap()
		tongs_state = Tongs.CLOSING
		var u: float = (local - def.t_snap()) / maxf(def.close_s, 0.001)
		hinge = _pose_tongs(_hover_tip().lerp(_hold_tip(), BasketDefScript.smooth(u)), 1.0, 1.0 - u)
		if held != null:
			_hold_at(_hold_feet_y())
	else:
		if not _snapped:
			_snap()
		hinge = _step_after_grip(local)
		if tongs_state == Tongs.RETURN:
			hand = _return_hand(local)
	_drive_hand(hand, hinge)
	_turn_t = local


## From the end of the closing on: held, carrying, or a miss.
func _step_after_grip(local: float) -> Vector3:
	tongs.hide_shadow()
	if held == null:
		_start_return(local + def.miss_hold_s, _hold_tip(), 1.0, 0.0)
		misses += 1
		return _pose_tongs(_hold_tip(), 1.0, 0.0)
	if tongs_state != Tongs.CARRY:
		tongs_state = Tongs.HELD
	if tongs_state == Tongs.HELD:
		_hold_at(_hold_feet_y())
		var is_player: bool = wiggle != null
		if is_player:
			_poll_wiggle()
			if tongs_state != Tongs.HELD:
				return _pose_tongs(_hold_tip(), 1.0, 1.0)
		if is_player and local < def.t_wiggle_end():
			return _pose_tongs(_hold_tip(), 1.0, 0.0)
		_begin_carry(local) # his wiggle window is over (a 튀김 is carried at once)
	if tongs_state == Tongs.CARRY:
		var u: float = BasketDefScript.smooth((local - _carry_t0) / maxf(def.oil_carry_s, 0.001))
		var tip: Vector3 = _carry_from.lerp(_carry_to, u)
		_hold_at(tip.y - GRIP_OVER_FEET_M, tip.x)
		if local >= _carry_t0 + def.oil_carry_s:
			_drop(_carry_to)
			return _pose_tongs(_carry_to, 1.0, 0.0)
		return _pose_tongs(tip, 1.0, 0.0)
	return _pose_tongs(_hold_tip(), 1.0, 0.0)


func _return_hand(local: float) -> float:
	var u: float = (local - _ret_t0) / maxf(def.return_s, 0.001)
	return 1.0 - BasketDefScript.smooth((u - 0.7) / 0.3)


func _start_return(at_local: float, from_tip: Vector3, k: float, open: float) -> void:
	tongs_state = Tongs.RETURN
	_ret_t0 = at_local
	_ret_from = {"tip": from_tip, "k": k, "open": open}


func _step_return(local: float) -> Vector3:
	var from: Dictionary = _ret_from
	var from_tip: Vector3 = from["tip"]
	if local < _ret_t0:
		# The jaws open first (they let go), then the tongs go back.
		var o: float = clampf((local - (_ret_t0 - def.open_s)) / maxf(def.open_s, 0.001), 0.0, 1.0)
		return _pose_tongs(from_tip, float(from["k"]), lerpf(float(from["open"]), 1.0, o))
	var u: float = BasketDefScript.smooth((local - _ret_t0) / maxf(def.return_s, 0.001))
	if local >= _ret_t0 + def.return_s:
		tongs_state = Tongs.IDLE
		_pose_tongs_rest()
		return _rest_tip() + _hinge_vec(0.0)
	return _pose_tongs(from_tip.lerp(_rest_tip(), u), lerpf(float(from["k"]), 0.0, u), lerpf(1.0, 0.0, u))


# --- The tongs: the grab, the wiggle, the drop ---------------------------------------------------------------

func _in_zone(at: Vector3, feet_y: float) -> bool:
	return absf(at.x - aim_at.x) <= _cm(def.grab_half_width_cm) and feet_y >= aim_at.y - 0.3 and feet_y <= aim_at.y + _cm(def.grab_height_cm)


## The jaws shut: him first when he is in them, else a 튀김. Nothing hurts.
func _snap() -> void:
	_snapped = true
	if _player != null and is_instance_valid(_player):
		var at: Vector3 = _pos(_player)
		var half: Variant = _player.get("body_half_height")
		var feet: float = at.y - (float(half) if half != null else 0.32)
		if _in_zone(at, feet) and _player.has_method("grab") and not (_player.has_method("is_invulnerable") and bool(_player.call("is_invulnerable"))) \
				and bool(_player.call("grab", self)):
			held = _player
			wiggle = WiggleScript.new(def.wiggle_required)
			grabs += 1
			grabbed.emit(held)
			return
	if fried_source.is_valid():
		for piece: Node3D in fried_source.call():
			if not is_instance_valid(piece) or not bool(piece.get("alive")):
				continue
			var p: Vector3 = _pos(piece)
			if _in_zone(p, p.y):
				piece.set_physics_process(false)
				piece.set("velocity", Vector3.ZERO)
				held = piece
				wiggle = null
				grabs += 1
				grabbed.emit(held)
				return


## Puts what the tongs hold with its feet at `feet_y` (and at x, else the spot's).
func _hold_at(feet_y: float, x: float = INF) -> void:
	if held == null or not is_instance_valid(held):
		return
	var at_x: float = aim_at.x if x == INF else x
	var half: float = 0.0
	if wiggle != null:
		var h: Variant = held.get("body_half_height")
		half = float(h) if h != null else 0.32
	_set_pos(held, Vector3(at_x, feet_y + half, 0.0))
	if held.get("velocity") != null:
		held.set("velocity", Vector3.ZERO)


## Wiggle left and right (the 집게's wiggle): every press in a different direction counts.
func _poll_wiggle() -> void:
	if GameplayInputScript.just_pressed(&"move_left"):
		wiggle_press(-1)
	if GameplayInputScript.just_pressed(&"move_right"):
		wiggle_press(1)


func wiggle_press(dir: int) -> void:
	if tongs_state != Tongs.HELD or wiggle == null or held == null:
		return
	if wiggle.press(dir):
		_free()


## He wiggled free: he drops where he is, the tongs open and go back.
func _free() -> void:
	var thing: Node3D = held
	escapes += 1
	if thing != null and is_instance_valid(thing) and thing.has_method("release_grab"):
		thing.call("release_grab")
	held = null
	wiggle = null
	_start_return(_turn_t + def.open_s, _hold_tip(), 1.0, 0.0)
	freed.emit(thing)


func _begin_carry(local: float) -> void:
	tongs_state = Tongs.CARRY
	_carry_t0 = local
	_carry_from = _hold_tip()
	var x: float = _hold_tip().x
	var vat_i: int = nearest_vat(x)
	_drop_vat = vat_i
	_carry_to = Vector3(drop_x(vat_i, x), rim_y + _cm(def.hover_cm) + GRIP_OVER_FEET_M, 0.0)


## The vat nearest to x (its index).
func nearest_vat(x: float) -> int:
	var best: int = 0
	var best_d: float = INF
	for i: int in vats.size():
		var d: float = maxf(0.0, maxf(vats[i].left_x - x, x - vats[i].right_x))
		if d < best_d:
			best_d = d
			best = i
	return best


## Where over vat `index` he is let go: the middle of the free strip beside its basket, the nearer one to x (no strip is
## needed when the basket is sunk, but one rule is easier to learn).
func drop_x(index: int, x: float) -> float:
	var vat: VatScript = vats[index]
	if index >= baskets.size():
		return (vat.left_x + vat.right_x) * 0.5
	var basket: BasketScript = baskets[index]
	var left_strip: float = (vat.left_x + basket.left_x()) * 0.5
	var right_strip: float = (basket.right_x() + vat.right_x) * 0.5
	return left_strip if absf(x - left_strip) <= absf(x - right_strip) else right_strip


## The cook lets go over the oil.
func _drop(tip: Vector3) -> void:
	var thing: Node3D = held
	drops += 1
	if thing != null and is_instance_valid(thing):
		if thing.has_method("release_grab"):
			thing.call("release_grab")
		else:
			thing.set_physics_process(true)
			thing.set("velocity", Vector3.ZERO)
	held = null
	wiggle = null
	_start_return(_carry_t0 + def.oil_carry_s + def.open_s, tip, 1.0, 0.0)
	dropped.emit(thing, _drop_vat)


# --- The hand ----------------------------------------------------------------------------------------------

## The right hand to the tool's handle (weight 1) or at rest (0).
func _drive_hand(weight: float, grip: Vector3) -> void:
	if weight <= 0.0:
		if cook.has_hand_target(1):
			cook.clear_hand_target(1)
		return
	var at: Vector3 = grip - Vector3(0.0, _cm(cook.def.hand_height_cm) * 0.5, 0.0)
	cook.set_hand_target(1, cook.rest_at(1).lerp(at, weight))
