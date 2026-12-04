extends "res://hazards/strike_zone.gd"
## A kitchen worker's toothpick (K1): the only stabbing hazard of the kitchen. It is the prologue woman's stab put
## over a break table. Her hand and wooden pick (prologue_hand.gd, her WOOD colour), her shadow (the ground ellipse
## that grows while she aims, her colour and her scale) and her motion (comes in, hovers, pulls back, drops with an
## ease-in, stays down, retracts, see PrologueActor.apply) are reused here; the zone clock is strike_zone.gd's.
## The shadow on the ground is the only telegraph. A stab on him: the def's damage (1 heart). A stab on an enemy
## kills it through the reaction table ("stab"), like her stab on a 만두. Numbers: data/hazards/worker_toothpick.tres.

const ToothpickDefScript := preload("res://hazards/toothpick_def.gd")
const ActorScript := preload("res://prologue/prologue_actor.gd")
const HandScript := preload("res://prologue/prologue_hand.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")

## Which worker holds it (the layout's per-worker data: a worker has exactly one tool).
var worker_id: String = ""

var _pick_rig: Node3D
var _pick_shadow: MeshInstance3D
var _pick_length_m: float = 1.2


## The def as toothpick data.
var tdef: ToothpickDefScript:
	get: return def as ToothpickDefScript


func tool_kind() -> String:
	return "toothpick"


func _physics_process(delta: float) -> void:
	super(delta)
	_pose()


## The stab: on him, then on any enemy under it.
func _on_strike() -> void:
	var player: Node3D = _find_player()
	if player != null and under_strike(_xy(player), tdef.player_half_width_m):
		player.call("hurt", def.damage_half_hearts, strike_x)
	for enemy: Node3D in enemies_under_strike():
		var dir: float = signf(enemy.global_position.x - strike_x)
		enemy.call("receive_attack", ReactionTableScript.ATTACK_STAB, dir if dir != 0.0 else 1.0, {"by_ddeok": false})


func _build_picture() -> void:
	_pick_length_m = tdef.pick_length_cm * _scale()
	var thickness: float = tdef.pick_thickness_cm * _scale()
	var point_len: float = minf(_pick_length_m * 0.2, 0.3)
	var shaft_len: float = _pick_length_m - point_len
	_pick_rig = Node3D.new()
	_pick_rig.name = "PickRig"
	_pick_rig.top_level = true
	_pick_rig.visible = false
	add_child(_pick_rig)
	PrologueSetScript.add_mesh(_pick_rig, "Shaft", PrologueSetScript.cylinder_mesh(thickness * 0.5, thickness * 0.5, shaft_len),
		ActorScript.WOOD, Vector3(0.0, point_len + shaft_len * 0.5, 0.0))
	PrologueSetScript.add_mesh(_pick_rig, "Point", PrologueSetScript.cylinder_mesh(thickness * 0.5, 0.0, point_len),
		ActorScript.WOOD, Vector3(0.0, point_len * 0.5, 0.0))
	var hand: HandScript = HandScript.new()
	hand.name = "Hand"
	_pick_rig.add_child(hand)
	hand.build(_pick_length_m, tdef.hand_length_cm * _scale())
	(hand.get_node("Forearm") as Node3D).visible = false # the worker's own arm reaches to it
	# Her shadow: an ellipse on the surface that grows while he is being aimed at.
	_pick_shadow = MeshInstance3D.new()
	_pick_shadow.name = "PickShadow"
	_pick_shadow.mesh = PrologueSetScript.cylinder_mesh(1.0, 1.0, 0.02)
	var material: StandardMaterial3D = PrologueSetScript.material(ActorScript.SHADOW_COLOR)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pick_shadow.material_override = material
	_pick_shadow.top_level = true
	_pick_shadow.visible = false
	add_child(_pick_shadow)


func _hide_picture() -> void:
	if _pick_rig != null:
		_pick_rig.visible = false
	if _pick_shadow != null:
		_pick_shadow.visible = false


## Where the tip of the pick is now (world space) and whether the pick and the shadow show: a pure function of the
## zone's phase, like PrologueActor.apply is of the director's.
func tip_position() -> Vector3:
	var origin: Vector3 = _origin()
	var rest: float = origin.y + tdef.rest_height_m
	var down: float = origin.y + 0.02
	var pulled: float = origin.y + ActorScript.PULL_HEIGHT + ActorScript.PULL_BACK
	var x: float = strike_x
	match phase:
		Phase.TELEGRAPH:
			var u: float = telegraph_progress()
			var come: float = smoothstep(0.0, 0.35, u)
			var pull: float = smoothstep(0.7, 1.0, u)
			return Vector3(x, lerpf(rest, origin.y + ActorScript.PULL_HEIGHT, come) + ActorScript.PULL_BACK * pull, origin.z)
		Phase.STRIKE:
			var u: float = clampf(1.0 - timer / maxf(def.strike_hold_s, 0.001), 0.0, 1.0)
			return Vector3(x, lerpf(pulled, down, pow(clampf(u * 4.0, 0.0, 1.0), 2.0)), origin.z)
		Phase.RECOVER:
			var u: float = smoothstep(0.0, 1.0, clampf(1.0 - timer / maxf(def.recover_s, 0.001), 0.0, 1.0))
			return Vector3(x, lerpf(down, rest, u), origin.z)
	return Vector3(x, rest, origin.z)


## Where the arm joins the hand that holds the pick (world space).
func wrist_point() -> Vector3:
	var hand_len: float = tdef.hand_length_cm * _scale()
	return tip_position() + Vector3(0.0, _pick_length_m - HandScript.GRIP_BELOW_TOP_M + hand_len, hand_len * 0.03)


## 0..1 through the telegraph.
func telegraph_progress() -> float:
	if phase != Phase.TELEGRAPH:
		return 0.0 if phase == Phase.COOLDOWN else 1.0
	return clampf(1.0 - timer / maxf(def.telegraph_s, 0.001), 0.0, 1.0)


func pick_visible() -> bool:
	return phase != Phase.COOLDOWN and enabled


## The shadow shows through the telegraph and the strike only (not while it goes back up).
func shadow_shown() -> bool:
	return enabled and (phase == Phase.TELEGRAPH or phase == Phase.STRIKE)


func _pose() -> void:
	if _pick_rig == null:
		return
	_pick_rig.visible = pick_visible()
	if _pick_rig.visible:
		_pick_rig.global_position = tip_position()
	var shown: bool = shadow_shown()
	_pick_shadow.visible = shown
	if shown:
		var grow: float = lerpf(0.35, 1.0, telegraph_progress())
		var half: float = strike_width_m() * 0.5
		_pick_shadow.global_position = Vector3(strike_x, _origin().y + 0.025, _origin().z)
		_pick_shadow.scale = Vector3(maxf(half * 1.7 * grow, 0.05), 1.0, 0.75 * grow)


## The base class's box shadow is not used: hide it (the ellipse above is the telegraph).
func _show_shadow() -> void:
	pass
