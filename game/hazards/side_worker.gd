extends Node3D
## A side worker (the gap worker of K1): a seated adult in profile, in the lane plane, facing LEFT, between two
## tables. His chair and legs close the floor lane, so he is the way across:
##   REST (his palm up beside the left table, at its height) -> he lands on it -> LIFT (the worker raises it to look
##   at him) -> WINDOW (jump to the shoulder; the table behind it is next) -> still on it: TELEGRAPH (the hand goes to
##   the mouth, the mouth opens; jump off to escape) -> still on it: eaten (damage, spat onto the floor lane; or death
##   with eaten_kills) -> RETURN -> COOLDOWN -> REST, for ever.
## His arm, hand, shoulder and body are solid and harmless. The head sits behind the lane plane (in profile the near
## shoulder is in it, the head is on the body's middle), so he passes in front of it. Enemies pass through the hand
## and forearm. Where everything is: SideWorkerFrame; every number: SideWorkerDef. The node stays at the origin.
## `step()` is the whole clock.

signal lifted
signal telegraph_started
signal ate
signal escaped

enum Phase { REST, LIFT, WINDOW, TELEGRAPH, RETURN, COOLDOWN }

const SideWorkerDefScript := preload("res://maps/layout/side_worker_def.gd")
const SideWorkerFrameScript := preload("res://maps/layout/side_worker_frame.gd")
const GrayShapesScript := preload("res://hazards/gray_shapes.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const HandScript := preload("res://prologue/prologue_hand.gd")
const Layers := preload("res://systems/layers.gd")

const SKIN: Color = HandScript.SKIN
const MOUTH_COLOR: Color = Color(0.35, 0.04, 0.05)
const LIP_COLOR: Color = Color(0.72, 0.36, 0.34)
## Depth (z) of the solid body, of the palm and of the forearm. The player is at z = 0.
const BODY_DEPTH_M: float = 2.4
const PALM_DEPTH_M: float = 2.0
const FOREARM_DEPTH_M: float = 1.4
## The near side of the body as drawn, and where the near arm's elbow and wrist are drawn.
const NEAR_Z: float = 1.0
const ARM_Z: float = 1.35
const WRIST_Z: float = 0.45
## The head's middle, behind the lane plane (the body's middle line).
const HEAD_Z: float = -2.9
const JAW_OPEN: float = 0.6
## He counts as on the hand: this far past its ends, this far below its top, and (while it decides) this far above.
const ON_X_M: float = 0.45
const ON_BELOW_M: float = 0.35
const LANDED_ABOVE_M: float = 0.25
const STILL_ABOVE_M: float = 0.7

var def: SideWorkerDefScript
var frame: SideWorkerFrameScript
var m_per_cm: float = 0.0
var worker_id: String = ""
var enabled: bool = true
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

var phase: Phase = Phase.REST
## Seconds into the phase.
var clock: float = 0.0
## The palm now: x = its middle, y = its top.
var palm: Vector2
## 0 shut .. 1 wide open.
var mouth_open: float = 0.0
var lifts: int = 0
var eaten: int = 0

var palm_body: AnimatableBody3D
var forearm_body: AnimatableBody3D
var body: StaticBody3D
var _upper_arm: MeshInstance3D
var _forearm_mesh: MeshInstance3D
var _elbow_ball: MeshInstance3D
var _jaw: Node3D
var _mouth_hole: Node3D
var _from: Vector2
var _spitting: Node3D = null
var _spit_clock: float = 0.0
var _spit_from: Vector3
var _excepted: Dictionary = {}
var _time: float = 0.0


func setup(p_id: String, p_def: SideWorkerDefScript, p_frame: SideWorkerFrameScript, p_m_per_cm: float) -> void:
	worker_id = p_id
	def = p_def
	frame = p_frame
	m_per_cm = p_m_per_cm
	palm = frame.rest
	add_to_group("hazards")
	add_to_group("side_workers")
	_build_solids()
	_build_picture()
	_apply()


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		reset()


## Every life starts over.
func reset() -> void:
	_end_spit()
	phase = Phase.REST
	clock = 0.0
	palm = frame.rest
	mouth_open = 0.0
	lifts = 0
	eaten = 0
	_apply()


func _cm(cm: float) -> float:
	return cm * m_per_cm


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _half(player: Node3D) -> float:
	var value: Variant = player.get("body_half_height")
	return float(value) if value != null else 0.32


func _within(player: Node3D, slack_x: float, above: float) -> bool:
	var at: Vector3 = _pos(player)
	var feet: float = at.y - _half(player)
	return absf(at.x - palm.x) <= frame.palm_length * 0.5 + slack_x and feet >= palm.y - ON_BELOW_M and feet <= palm.y + above


func _free(player: Node3D) -> bool:
	return player != null and player.get("held_by") == null \
		and not (player.has_method("state_name") and player.call("state_name") == "dead")


## He is standing on the hand (the trigger).
func landed_on_hand(player: Node3D) -> bool:
	if not _free(player) or not bool(player.get("grounded")):
		return false
	return _pos(player).x >= palm.x - frame.palm_length * 0.5 + 0.1 and _within(player, 0.2, LANDED_ABOVE_M)


## He is still on it (or only just off it in a small hop): what the window and the telegraph decide on.
func still_on_hand(player: Node3D) -> bool:
	return _free(player) and _within(player, ON_X_M, STILL_ABOVE_M)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if def == null:
		return
	_time += delta
	_except_enemies()
	_step_spit(delta)
	if not enabled:
		return
	var player: Node3D = _find_player()
	clock += delta
	match phase:
		Phase.REST:
			if landed_on_hand(player):
				_go(Phase.LIFT)
				lifts += 1
				lifted.emit()
		Phase.LIFT:
			var u: float = clampf(clock / maxf(def.raise_s, 0.01), 0.0, 1.0)
			palm = frame.rest.lerp(frame.raised, smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				_go(Phase.WINDOW)
		Phase.WINDOW:
			if clock >= def.window_s:
				if still_on_hand(player):
					_go(Phase.TELEGRAPH)
					telegraph_started.emit()
				else:
					_go(Phase.RETURN)
		Phase.TELEGRAPH:
			var u: float = clampf(clock / maxf(def.telegraph_s, 0.01), 0.0, 1.0)
			palm = frame.raised.lerp(frame.mouth_pose, smoothstep(0.0, 1.0, u))
			mouth_open = clampf(u * 1.6, 0.0, 1.0)
			if clock >= def.telegraph_s:
				if still_on_hand(player):
					_eat(player)
				else:
					escaped.emit()
				_go(Phase.RETURN)
		Phase.RETURN:
			var u: float = clampf(clock / maxf(def.return_s, 0.01), 0.0, 1.0)
			palm = _from.lerp(frame.rest, smoothstep(0.0, 1.0, u))
			mouth_open = move_toward(mouth_open, 0.0, delta * 3.0)
			if u >= 1.0:
				_go(Phase.COOLDOWN)
		Phase.COOLDOWN:
			mouth_open = 0.0
			if clock >= def.cooldown_s:
				_go(Phase.REST)
	_apply()


func _go(next: Phase) -> void:
	phase = next
	clock = 0.0
	_from = palm


# --- Eaten, and spat out --------------------------------------------------------------------------------

func _eat(player: Node3D) -> void:
	eaten += 1
	mouth_open = 0.0
	ate.emit()
	if def.eaten_kills:
		player.call("kill")
		return
	player.call("burn", def.damage_half_hearts)
	if not bool(player.call("grab", self)):
		return # that was the last of his hearts
	_spitting = player
	_spit_clock = 0.0
	_spit_from = _pos(player)


## He flies out of the mouth, down past the table's end, and lands on the floor lane in front of the legs. It is a
## scripted flight (no collisions), like the chopsticks' carry.
func _step_spit(delta: float) -> void:
	if _spitting == null:
		return
	if not is_instance_valid(_spitting) or _spitting.get("held_by") != self:
		_spitting = null
		return
	_spit_clock += delta
	var u: float = clampf(_spit_clock / maxf(def.spit_s, 0.01), 0.0, 1.0)
	var half: float = _half(_spitting)
	var past_x: float = frame.rest.x - frame.palm_length * 0.5 + 0.25
	var over: Vector3 = Vector3(past_x, frame.table_y + 1.2, 0.0)
	var under: Vector3 = Vector3(past_x, frame.floor_y + 3.0, 0.0)
	var down: Vector3 = Vector3(frame.spit.x, frame.spit.y + half + 0.05, 0.0)
	var at: Vector3
	if u < 0.4:
		at = _spit_from.lerp(over, u / 0.4)
		at.y += sin(u / 0.4 * PI) * 1.0
	elif u < 0.75:
		at = over.lerp(under, (u - 0.4) / 0.35)
	else:
		at = under.lerp(down, (u - 0.75) / 0.25)
	_spitting.global_position = at
	if u >= 1.0:
		_spitting.call("reset_physics_interpolation")
		_end_spit()


func _end_spit() -> void:
	if _spitting != null and is_instance_valid(_spitting) and _spitting.get("held_by") == self:
		_spitting.call("release_grab")
	_spitting = null


## Is he in the middle of being spat out?
func spitting() -> bool:
	return _spitting != null


## A 라면 (or anything else that walks) cannot use his hand: it goes through the palm and the forearm.
func _except_enemies() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: PhysicsBody3D = node as PhysicsBody3D
		if enemy == null or _excepted.has(enemy.get_instance_id()):
			continue
		_excepted[enemy.get_instance_id()] = true
		for part: AnimatableBody3D in [palm_body, forearm_body]:
			enemy.add_collision_exception_with(part)
			part.add_collision_exception_with(enemy)


# --- The solid parts ------------------------------------------------------------------------------------

func _add_box(parent: CollisionObject3D, shape_name: String, size: Vector3, at: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = shape_name
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	parent.add_child(shape)


func _build_solids() -> void:
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	for part: Array in [["Torso", frame.torso], ["Thigh", frame.thigh], ["Shin", frame.shin], ["Chair", frame.chair]]:
		var rect: Rect2 = part[1]
		var middle: Vector2 = rect.get_center()
		_add_box(body, part[0], Vector3(rect.size.x, rect.size.y, BODY_DEPTH_M), Vector3(middle.x, middle.y, 0.0))
	palm_body = AnimatableBody3D.new()
	palm_body.name = "Palm"
	palm_body.collision_layer = Layers.WORLD
	palm_body.collision_mask = 0
	_add_box(palm_body, "CollisionShape3D", Vector3(frame.palm_length, frame.palm_thickness, PALM_DEPTH_M),
		Vector3(0.0, -frame.palm_thickness * 0.5, 0.0))
	palm_body.position = Vector3(frame.rest.x, frame.rest.y, 0.0)
	add_child(palm_body)
	forearm_body = AnimatableBody3D.new()
	forearm_body.name = "Forearm"
	forearm_body.collision_layer = Layers.WORLD
	forearm_body.collision_mask = 0
	_add_box(forearm_body, "CollisionShape3D", Vector3(frame.forearm, frame.forearm_thickness, FOREARM_DEPTH_M), Vector3.ZERO)
	forearm_body.transform = _forearm_transform(frame.rest)
	add_child(forearm_body)
	palm_body.sync_to_physics = true
	forearm_body.sync_to_physics = true


func _forearm_transform(pose: Vector2) -> Transform3D:
	var wrist: Vector2 = frame.wrist(pose)
	var elbow: Vector2 = frame.elbow(wrist)
	var along: Vector2 = elbow - wrist
	var middle: Vector2 = (elbow + wrist) * 0.5
	return Transform3D(Basis(Vector3.BACK, along.angle()), Vector3(middle.x, middle.y, 0.0))


func _apply() -> void:
	if palm_body == null:
		return
	var shiver: float = sin(_time * 40.0) * 0.03 if phase == Phase.TELEGRAPH else 0.0
	palm_body.position = Vector3(palm.x + shiver, palm.y, 0.0)
	forearm_body.transform = _forearm_transform(palm)
	var wrist: Vector2 = frame.wrist(palm)
	var elbow: Vector2 = frame.elbow(wrist)
	var e: Vector3 = Vector3(elbow.x, elbow.y, ARM_Z)
	GrayShapesScript.set_segment(_upper_arm, Vector3(frame.shoulder_joint.x, frame.shoulder_joint.y, NEAR_Z), e)
	GrayShapesScript.set_segment(_forearm_mesh, e, Vector3(wrist.x, wrist.y, WRIST_Z))
	_elbow_ball.position = e
	_jaw.rotation.z = JAW_OPEN * mouth_open
	_mouth_hole.visible = mouth_open > 0.02
	_mouth_hole.scale.y = maxf(mouth_open, 0.08)


# --- The picture ----------------------------------------------------------------------------------------

func _build_picture() -> void:
	var breadth: float = _cm(def.shoulder_breadth_cm)
	var middle_z: float = NEAR_Z - breadth * 0.5
	var sx: float = frame.shoulder_joint.x
	var seat: float = frame.seat_top
	var top: float = frame.shoulder_top
	var left: float = frame.torso.position.x
	var right: float = frame.torso.end.x
	var h: float = top - seat
	# The torso in profile: chest to the left, a rounded back to the right, flat shoulders on top.
	var outline: PackedVector2Array = PackedVector2Array([
		Vector2(left + 0.5, seat), Vector2(right - 0.2, seat), Vector2(right - 0.4, seat + h * 0.35), Vector2(right, seat + h * 0.72),
		Vector2(right, top - 0.45), Vector2(right - 0.45, top), Vector2(left + 0.35, top), Vector2(left, top - 0.4),
		Vector2(left + 0.05, seat + h * 0.68), Vector2(left + 0.55, seat + h * 0.4)])
	GrayShapesScript.add_prism(self, "TorsoMesh", outline, breadth, def.shirt_color, Vector3(0.0, 0.0, middle_z))
	# The near shoulder, rounded (its top is the top of the torso: what he stands on).
	var round_r: float = _cm(5.5)
	GrayShapesScript.add_ball(self, "Deltoid", Vector3(round_r * 2.3, round_r * 2.0, round_r * 1.4), def.shirt_color,
		Vector3(sx, top - round_r, NEAR_Z))
	_build_head()
	_build_legs(middle_z)
	_build_chair(middle_z)
	_build_arms(middle_z)
	_build_hand()


## Neck and head on the body's middle line (behind the lane), in profile, the lower jaw on a hinge by the ear.
func _build_head() -> void:
	var depth: float = _cm(def.head_depth_cm)
	var width: float = _cm(15.0)
	var head_top: float = frame.seat_top + _cm(def.head_top_above_seat_cm)
	var mouth: Vector2 = frame.mouth
	var face: float = mouth.x
	var height: float = head_top - mouth.y + 0.55
	var centre: Vector3 = Vector3(face + depth * 0.52, head_top - height * 0.5, HEAD_Z)
	var neck: MeshInstance3D = GrayShapesScript.add_segment(self, "Neck", _cm(6.0), SKIN.darkened(0.06))
	GrayShapesScript.set_segment(neck, Vector3(frame.shoulder_joint.x + 0.2, frame.shoulder_top - 0.3, HEAD_Z),
		Vector3(face + depth * 0.58, mouth.y + 0.3, HEAD_Z))
	GrayShapesScript.add_ball(self, "Head", Vector3(depth, height, width), SKIN, centre)
	GrayShapesScript.add_ball(self, "Hair", Vector3(depth * 0.98, height * 0.62, width * 1.1), def.hair_color,
		centre + Vector3(depth * 0.12, height * 0.27, 0.0))
	var near: float = HEAD_Z + width * 0.46
	GrayShapesScript.add_ball(self, "Eye", Vector3(0.24, 0.24, 0.2), def.hair_color, Vector3(face + 0.55, mouth.y + 1.3, near))
	GrayShapesScript.add_ball(self, "Brow", Vector3(0.65, 0.12, 0.2), def.hair_color, Vector3(face + 0.58, mouth.y + 1.68, near))
	GrayShapesScript.add_ball(self, "Nose", Vector3(0.75, 0.55, 0.5), SKIN.darkened(0.06), Vector3(face + 0.28, mouth.y + 0.72, HEAD_Z + width * 0.28))
	GrayShapesScript.add_ball(self, "Ear", Vector3(0.5, 0.85, 0.3), SKIN.darkened(0.12),
		Vector3(face + depth * 0.68, mouth.y + 0.85, HEAD_Z + width * 0.5))
	GrayShapesScript.add_ball(self, "UpperLip", Vector3(0.75, 0.2, width * 0.55), LIP_COLOR, Vector3(face + 0.5, mouth.y + 0.18, HEAD_Z + width * 0.18))
	# The mouth: a dark hole that opens as the jaw drops.
	_mouth_hole = Node3D.new()
	_mouth_hole.name = "MouthHole"
	_mouth_hole.position = Vector3(face + 0.95, mouth.y + 0.15, HEAD_Z)
	add_child(_mouth_hole)
	GrayShapesScript.add_ball(_mouth_hole, "Hole", Vector3(1.7, 1.25, width * 0.9), MOUTH_COLOR, Vector3(0.0, -0.45, 0.0))
	_jaw = Node3D.new()
	_jaw.name = "Jaw"
	_jaw.position = Vector3(face + depth * 0.62, mouth.y + 0.35, HEAD_Z)
	add_child(_jaw)
	var span: float = depth * 0.62
	GrayShapesScript.add_ball(_jaw, "Chin", Vector3(span * 0.98, 0.95, width * 0.86), SKIN.darkened(0.03),
		Vector3(-span * 0.43, -0.62, 0.0))
	GrayShapesScript.add_ball(_jaw, "LowerLip", Vector3(0.7, 0.2, width * 0.55), LIP_COLOR, Vector3(-span + 0.62, -0.24, width * 0.2))


func _build_legs(middle_z: float) -> void:
	var thigh: Rect2 = frame.thigh
	var shin: Rect2 = frame.shin
	var radius: float = thigh.size.y * 0.5
	var knee_x: float = shin.get_center().x
	for side: int in 2:
		var z: float = 0.0 if side == 0 else middle_z * 2.0
		var tone: Color = def.trouser_color if side == 0 else def.trouser_color.darkened(0.25)
		var upper: MeshInstance3D = GrayShapesScript.add_segment(self, "Thigh%d" % side, radius, tone)
		var knee: Vector3 = Vector3(thigh.position.x + radius, thigh.position.y + radius, z)
		GrayShapesScript.set_segment(upper, Vector3(frame.torso.get_center().x, knee.y, z), knee)
		var lower: MeshInstance3D = GrayShapesScript.add_segment(self, "Shin%d" % side, shin.size.x * 0.45, tone)
		GrayShapesScript.set_segment(lower, Vector3(knee_x, knee.y, z), Vector3(knee_x, shin.position.y + _cm(8.0), z))
		# The shoe, toes to the left.
		var length: float = _cm(25.0)
		PrologueSetScript.add_mesh(self, "Shoe%d" % side, PrologueSetScript.box_mesh(Vector3(length, _cm(8.0), _cm(10.0))),
			def.hair_color, Vector3(shin.end.x - length * 0.5, shin.position.y + _cm(4.0), z))
		GrayShapesScript.add_ball(self, "Toe%d" % side, Vector3(_cm(9.0), _cm(8.0), _cm(10.0)), def.hair_color,
			Vector3(shin.end.x - length, shin.position.y + _cm(4.0), z))


func _build_chair(middle_z: float) -> void:
	var chair: Rect2 = frame.chair
	var depth: float = -middle_z * 2.0 + 1.8
	var seat_h: float = _cm(4.0)
	PrologueSetScript.add_mesh(self, "Seat", PrologueSetScript.box_mesh(Vector3(chair.size.x, seat_h, depth)), def.chair_color,
		Vector3(chair.get_center().x, chair.end.y - seat_h * 0.5, middle_z))
	var leg: float = _cm(3.5)
	for i: int in 4:
		var x: float = chair.position.x + leg * 0.5 if i < 2 else chair.end.x - leg * 0.5
		var z: float = NEAR_Z - leg * 0.5 if i % 2 == 0 else NEAR_Z - depth + leg * 0.5
		PrologueSetScript.add_mesh(self, "ChairLeg%d" % i, PrologueSetScript.box_mesh(Vector3(leg, chair.size.y - seat_h, leg)),
			def.chair_color.darkened(0.2), Vector3(x, chair.position.y + (chair.size.y - seat_h) * 0.5, z))
	# Boards between the legs, just behind where he walks: the floor is closed here.
	var panel_h: float = chair.size.y - seat_h
	PrologueSetScript.add_mesh(self, "SidePanel", PrologueSetScript.box_mesh(Vector3(chair.size.x - leg, panel_h, 0.2)),
		def.chair_color.darkened(0.35), Vector3(chair.get_center().x, chair.position.y + panel_h * 0.5, -1.2))
	for i: int in 2:
		PrologueSetScript.add_mesh(self, "Rung%d" % i, PrologueSetScript.box_mesh(Vector3(chair.size.x, leg * 0.8, leg * 0.8)),
			def.chair_color, Vector3(chair.get_center().x, chair.position.y + panel_h * (0.32 + 0.4 * float(i)), NEAR_Z - leg * 0.5))
	# The backrest, up to about the table's height, behind his back.
	var rest_h: float = _cm(38.0)
	for z: float in [NEAR_Z - leg * 0.5, NEAR_Z - depth + leg * 0.5]:
		PrologueSetScript.add_mesh(self, "BackPost", PrologueSetScript.box_mesh(Vector3(leg, rest_h, leg)), def.chair_color.darkened(0.2),
			Vector3(chair.end.x - leg * 0.5, chair.end.y + rest_h * 0.5, z))
	PrologueSetScript.add_mesh(self, "BackBoard", PrologueSetScript.box_mesh(Vector3(leg, _cm(12.0), depth)), def.chair_color,
		Vector3(chair.end.x - leg * 0.5, chair.end.y + rest_h - _cm(6.0), middle_z))


## The near arm (upper arm and forearm follow the hand, see _apply) and the far one resting on his lap.
func _build_arms(middle_z: float) -> void:
	_upper_arm = GrayShapesScript.add_segment(self, "UpperArm", _cm(4.6), def.shirt_color.darkened(0.12))
	_forearm_mesh = GrayShapesScript.add_segment(self, "ForearmMesh", frame.forearm_thickness * 0.5, SKIN)
	_elbow_ball = GrayShapesScript.add_ball(self, "Elbow", Vector3.ONE * _cm(8.0), def.shirt_color.darkened(0.12), Vector3.ZERO)
	var far_z: float = middle_z * 2.0 - 0.2
	var shoulder: Vector3 = Vector3(frame.shoulder_joint.x, frame.shoulder_joint.y, far_z)
	var elbow: Vector3 = shoulder + Vector3(-0.8, -frame.upper_arm * 0.97, 0.0)
	var hand: Vector3 = Vector3(frame.torso.position.x - frame.forearm * 0.8, frame.thigh.end.y + 0.4, far_z)
	GrayShapesScript.set_segment(GrayShapesScript.add_segment(self, "FarUpperArm", _cm(4.5), def.shirt_color.darkened(0.3)), shoulder, elbow)
	GrayShapesScript.set_segment(GrayShapesScript.add_segment(self, "FarForearm", frame.forearm_thickness * 0.45, SKIN.darkened(0.2)), elbow, hand)


## The palm, up: a flat heel and four fingers, their tips curled a little up, the thumb along the far side.
func _build_hand() -> void:
	var length: float = frame.palm_length
	var thick: float = frame.palm_thickness
	var heel: float = length * 0.55
	PrologueSetScript.add_mesh(palm_body, "Heel", PrologueSetScript.box_mesh(Vector3(heel, thick, _cm(def.hand_breadth_cm))), SKIN,
		Vector3(length * 0.5 - heel * 0.5, -thick * 0.5, 0.0))
	var finger: float = thick * 0.5
	var spread: float = _cm(def.hand_breadth_cm) - finger * 2.0
	for i: int in 4:
		var z: float = spread * (float(i) / 3.0 - 0.5)
		var root: Vector3 = Vector3(length * 0.5 - heel, -finger, z)
		var joint: Vector3 = Vector3(-length * 0.5 + 0.45, -finger, z)
		GrayShapesScript.set_segment(GrayShapesScript.add_segment(palm_body, "Finger%d" % i, finger * 0.85, SKIN), root, joint)
		GrayShapesScript.set_segment(GrayShapesScript.add_segment(palm_body, "Tip%d" % i, finger * 0.8, SKIN.darkened(0.04)),
			joint, Vector3(-length * 0.5, 0.22, z))
	GrayShapesScript.set_segment(GrayShapesScript.add_segment(palm_body, "Thumb", finger * 1.1, SKIN),
		Vector3(length * 0.3, -finger, -_cm(def.hand_breadth_cm) * 0.5), Vector3(-length * 0.1, 0.55, -_cm(def.hand_breadth_cm) * 0.75))
