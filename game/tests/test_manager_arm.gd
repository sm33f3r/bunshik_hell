extends "res://tests/base_test.gd"
## Task 3c-iii-b2a-fix (the manager's jointed arm), fast checks on fresh instances (no autoload state, no scene tree): every joint, finger and thumb joint exists; the sizes are
## the real centimetres 🔍 times 17.45 game m per real m; the arm answers set_enabled; each phase has its pose in the data and the poses say what they should (the elbow bends
## back past 90 degrees in the wind-up, the fingers are closed from the catch to the swing and open at the release and after); the grip point is where the joints put it.
## The real-input version (the elbow bends, the fist is closed in the hold and open after the release): physics/test_arena_run.gd.

const ThrowDefScript := preload("res://hazards/manager_throw_def.gd")
const ArmScript := preload("res://hazards/manager_arm.gd")
const HandScript := preload("res://hazards/manager_hand.gd")
const MessageFontScript := preload("res://systems/message_font.gd")

const THROW_DEF_PATH := "res://data/arena/manager_throw.tres"
## Game metres per real centimetre at the stated scale (17.45 game m per real m), and the tolerance of a size (a fraction).
const M_PER_CM: float = 0.1745
const TOL: float = 0.01
## The gray-box colours of the clutter the flight passes (pots, shelf boards, crates, in manager_hand.gd).
const CLUTTER_COLORS: Array[Color] = [Color(0.42, 0.44, 0.48), Color(0.45, 0.36, 0.26), Color(0.55, 0.43, 0.28)]

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _def() -> ThrowDefScript:
	return load(THROW_DEF_PATH) as ThrowDefScript


func _arm() -> ArmScript:
	var arm: ArmScript = ArmScript.new()
	_nodes.append(arm)
	arm.build(_def(), M_PER_CM)
	return arm


func _approx(actual: float, real_cm: float, what: String) -> void:
	var want: float = real_cm * M_PER_CM
	check(absf(actual - want) <= maxf(want * TOL, 0.0005), "%s: %.4f m, %.2f real cm x 17.45 is %.4f m" % [what, actual, real_cm, want])


## A bone's picture: capsule height and radius.
func _capsule(arm: Node3D, path: String) -> CapsuleMesh:
	var node: MeshInstance3D = arm.get_node_or_null(path) as MeshInstance3D
	check(node != null, "'%s' exists" % path)
	return node.mesh as CapsuleMesh if node != null else null


# --- The chain ---------------------------------------------------------------------------------------------------

func test_every_joint_finger_and_thumb_exists_and_each_finger_bends_in_at_least_two_places() -> void:
	var arm: ArmScript = _arm()
	for path: String in ["Shoulder", "Shoulder/UpperArm", "Shoulder/Elbow", "Shoulder/Elbow/Forearm", "Shoulder/Elbow/Wrist", "Shoulder/Elbow/Wrist/Palm"]:
		check(arm.get_node_or_null(path) != null, "'%s' exists" % path)
	var wrist: Node3D = arm.get_node("Shoulder/Elbow/Wrist") as Node3D
	check_eq(arm.fingers.size(), 4, "four fingers")
	for i: int in 4:
		var joints: Array = arm.fingers[i]
		check(joints.size() >= 2, "finger %d has %d bending joints (at least two)" % [i, joints.size()])
		check_eq(joints.size(), 3, "finger %d: a base knuckle, a middle joint and a tip joint" % i)
		var node: Node = wrist.get_node_or_null("Finger%d_Base" % i)
		check(node != null, "finger %d starts at the palm" % i)
		for k: int in 3:
			check(joints[k] != null, "finger %d joint %d" % [i, k])
			check(wrist.find_child("Finger%d_Bone%d" % [i, k], true, false) != null, "finger %d bone %d is its own piece" % [i, k])
	check_eq(arm.thumb.size(), 2, "the thumb has two joints")
	check(wrist.find_child("Thumb_Bone0", true, false) != null and wrist.find_child("Thumb_Bone1", true, false) != null, "and two bones")
	for mesh_name: String in ["UpperArm", "Forearm", "Palm", "Finger1_Bone0", "Thumb_Bone0"]:
		var found: MeshInstance3D = arm.find_child(mesh_name, true, false) as MeshInstance3D
		check(found != null and not (found.mesh is BoxMesh), "'%s' is a rounded shape, not a box" % mesh_name)


func test_every_size_is_its_real_centimetres_times_the_world_scale() -> void:
	var arm: ArmScript = _arm()
	var def: ThrowDefScript = _def()
	check(absf(def.upper_arm_cm - 30.0) < 1.5 and absf(def.forearm_length_cm - 27.0) < 1.5, "the upper arm is about 30 cm 🔍 and the forearm about 27 cm 🔍")
	check(absf(def.upper_arm_width_cm - 14.0) < 1.0 and absf(def.forearm_width_cm - 11.0) < 1.0, "14 cm and 11 cm across 🔍")
	var upper: CapsuleMesh = _capsule(arm, "Shoulder/UpperArm")
	var fore: CapsuleMesh = _capsule(arm, "Shoulder/Elbow/Forearm")
	_approx(upper.height, 30.0, "the upper arm's length")
	_approx(upper.radius * 2.0, 14.0, "the upper arm's thickness")
	_approx(fore.height, 27.0, "the forearm's length")
	_approx(fore.radius * 2.0, 11.0, "the forearm's thickness")
	var elbow: Node3D = arm.get_node("Shoulder/Elbow") as Node3D
	var wrist: Node3D = arm.get_node("Shoulder/Elbow/Wrist") as Node3D
	_approx(elbow.position.x, 30.0, "the elbow is a whole upper arm from the shoulder")
	_approx(wrist.position.x, 27.0, "the wrist is a whole forearm from the elbow")
	var palm: MeshInstance3D = arm.get_node("Shoulder/Elbow/Wrist/Palm") as MeshInstance3D
	_approx(palm.scale.x * 2.0, 10.4, "the palm's length")
	_approx(palm.scale.y * 2.0, 3.2, "the palm's thickness")
	_approx(palm.scale.z * 2.0, 10.0, "the palm's width")
	var longest: float = 0.0
	for i: int in 4:
		var total: float = 0.0
		for k: int in 3:
			var bone: CapsuleMesh = _capsule(arm, "Shoulder/Elbow/Wrist/%s" % _finger_path(arm, i, k))
			if bone != null:
				total += bone.height
				# 2.2 cm across, but never thicker than the bone is long (the tip bone of a short finger)
				_approx(bone.radius * 2.0, minf(2.2, bone.height / M_PER_CM), "finger %d bone %d thickness" % [i, k])
		_approx(total, def.finger_length_cm[i], "finger %d's length" % i)
		longest = maxf(longest, total)
	_approx(palm.scale.x * 2.0 + longest, 19.0, "the hand: palm plus middle finger is about 19 cm 🔍")
	var thumb_bone: CapsuleMesh = arm.find_child("Thumb_Bone0", true, false).get("mesh") as CapsuleMesh
	_approx(thumb_bone.height, 3.6, "the thumb's base bone")


## The path of finger `i`'s bone `k` under the wrist.
func _finger_path(arm: ArmScript, i: int, k: int) -> String:
	var bone: Node = arm.find_child("Finger%d_Bone%d" % [i, k], true, false)
	return String((arm.get_node("Shoulder/Elbow/Wrist") as Node).get_path_to(bone))


func test_the_arm_and_hand_are_enabled_and_answer_set_enabled() -> void:
	var arm: ArmScript = _arm()
	for mesh: Node in arm.find_children("*", "MeshInstance3D", true, false):
		check((mesh as MeshInstance3D).visible, "'%s' is shown" % mesh.name)
		check_eq(mesh.process_mode, Node.PROCESS_MODE_INHERIT, "'%s' is not switched off" % mesh.name)
	var hand: Node = HandScript.new()
	_nodes.append(hand)
	check_eq(hand.get("enabled"), true, "the hand is enabled by default")
	hand.call("set_enabled", false)
	check_eq(hand.get("enabled"), false, "off")
	hand.call("set_enabled", true)
	check_eq(hand.get("enabled"), true, "and on again")


# --- The poses ---------------------------------------------------------------------------------------------------

func test_each_phase_has_its_pose_in_the_data() -> void:
	var def: ThrowDefScript = _def()
	for pose_id: String in ThrowDefScript.POSE_IDS:
		check(def.pose(pose_id) != null, "the data has a '%s' pose" % pose_id)
	check_eq(def.poses.size(), ThrowDefScript.POSE_IDS.size(), "one pose for each, no strays")
	for phase: String in ["cup", "enter", "lift", "hold", "windup", "swing", "follow", "retreat"]:
		check(ThrowDefScript.PHASE_POSES.has(phase), "phase '%s' blends between two poses" % phase)
		for pose_id: String in ThrowDefScript.PHASE_POSES[phase]:
			check(def.pose(pose_id) != null, "phase '%s' uses the '%s' pose, which exists" % [phase, pose_id])
	check_eq(def.pose("nothing"), null, "an unknown pose is none")


func test_the_poses_say_what_the_throw_needs() -> void:
	var def: ThrowDefScript = _def()
	var windup: Resource = def.pose("windup")
	var swing: Resource = def.pose("swing")
	check(windup.elbow_deg > 90.0, "the elbow bends back past 90 degrees in the wind-up: %.0f" % windup.elbow_deg)
	check(windup.wrist_deg > def.pose("hold").wrist_deg, "the wrist is cocked back in the wind-up")
	check(windup.shoulder_deg < def.pose("hold").shoulder_deg, "the shoulder is rotated back in the wind-up")
	check(windup.elbow_deg - swing.elbow_deg >= 60.0, "the swing snaps the elbow forward: %.0f -> %.0f" % [windup.elbow_deg, swing.elbow_deg])
	check(swing.shoulder_deg > windup.shoulder_deg and swing.wrist_deg < windup.wrist_deg, "the shoulder snaps forward and the wrist flicks")
	check(def.pose("reach").wrist_deg > 20.0, "the wrist is cocked up in the reach")
	check(def.pose("lift").elbow_deg > def.pose("catch").elbow_deg + 30.0, "the elbow bends in the lift")
	check(def.pose("follow").elbow_deg < swing.elbow_deg, "the arm extends past the release")
	for pose_id: String in ["reach", "swing", "follow"]:
		check(def.pose(pose_id).finger_deg.x < 20.0, "'%s': the fingers are open" % pose_id)
	for pose_id: String in ["catch", "lift", "hold", "windup"]:
		check(def.pose(pose_id).finger_deg.x > 60.0 and def.pose(pose_id).finger_deg.y > 60.0, "'%s': the fingers are curled into a fist" % pose_id)
	check(def.pose("catch").finger_start > 0.0 and swing.finger_start >= 0.5, "the fingers close after the contact and snap open at the release")


func test_the_fingers_snap_shut_at_the_end_of_the_reach_and_open_at_the_end_of_the_swing() -> void:
	var arm: ArmScript = _arm()
	var def: ThrowDefScript = _def()
	arm.apply(def.pose("cup"), def.pose("catch"), 0.2)
	check(arm.curl_deg() < def.pose("cup").finger_deg.y * def.finger_curl_scale[1] + 1.0, "early in the contact the fingers have not begun to close: %.0f" % arm.curl_deg())
	arm.apply(def.pose("cup"), def.pose("catch"), 1.0)
	check(absf(arm.curl_deg() - def.pose("catch").finger_deg.x * def.finger_curl_scale[1]) < 0.01, "closed at the catch: %.0f" % arm.curl_deg())
	arm.apply(def.pose("windup"), def.pose("swing"), 0.5)
	check(arm.curl_deg() > 60.0, "half way through the swing the fist is still closed: %.0f" % arm.curl_deg())
	arm.apply(def.pose("windup"), def.pose("swing"), 1.0)
	check(arm.curl_deg() < 15.0, "open at the release: %.0f" % arm.curl_deg())
	check(absf(arm.elbow_deg - def.pose("swing").elbow_deg) < 0.01, "and the elbow is at the swing's value")
	arm.apply(def.pose("lift"), def.pose("hold"), 0.0, 7.0)
	check(absf(arm.wrist_deg - (def.pose("lift").wrist_deg + 7.0)) < 0.01, "the hold's tip is added to the wrist")


func test_the_grip_point_is_where_the_joints_put_it() -> void:
	var arm: ArmScript = _arm()
	var def: ThrowDefScript = _def()
	var grip: Vector3 = Vector3(def.grip_cm.x * M_PER_CM, def.grip_cm.y * M_PER_CM, 0.0)
	var wrist: Node3D = arm.get_node("Shoulder/Elbow/Wrist") as Node3D
	for pair: Array in [["cup", "catch", 1.0], ["lift", "hold", 0.5], ["hold", "windup", 1.0], ["windup", "swing", 1.0], ["swing", "follow", 0.4]]:
		arm.apply(def.pose(pair[0]), def.pose(pair[1]), pair[2])
		var chain: Transform3D = arm.shoulder.transform * arm.elbow.transform * wrist.transform
		var by_nodes: Vector3 = chain * grip
		var by_angles: Vector2 = arm.grip_offset()
		check(absf(by_nodes.x - by_angles.x) < 0.001 and absf(by_nodes.y - by_angles.y) < 0.001, "%s -> %s: the grip is at (%.3f, %.3f) by the joints and (%.3f, %.3f) by the angles" % [pair[0], pair[1], by_nodes.x, by_nodes.y, by_angles.x, by_angles.y])


func test_the_skin_is_apart_from_the_kitchen_clutter_and_the_values_are_in_the_data() -> void:
	var def: ThrowDefScript = _def()
	for color: Color in CLUTTER_COLORS:
		var gap: float = Vector3(def.skin_color.r - color.r, def.skin_color.g - color.g, def.skin_color.b - color.b).length()
		check(gap > 0.3, "the skin tone is %.2f from a clutter colour %s" % [gap, str(color)])
	check(def.skin_color.r > def.skin_color.g and def.skin_color.g > def.skin_color.b, "and it is a skin tone")
	var source: String = FileAccess.get_file_as_string("res://hazards/manager_arm.gd")
	check(not source.contains("Color("), "no colour is written in the arm's code")


# --- The hold, and the manager's line (3c-iii-b2a-voice) -------------------------------------------------------------

func test_there_is_no_sniff_and_no_puff_in_the_data_or_the_code() -> void:
	var def: ThrowDefScript = _def()
	var names: Array[String] = []
	for property: Dictionary in def.get_property_list():
		names.append(String(property["name"]).to_lower())
	for name: String in names:
		check(not name.contains("sniff") and not name.contains("puff"), "no data field '%s' about a sniff or a puff" % name)
	for path: String in ["res://hazards/manager_hand.gd", "res://hazards/manager_throw_def.gd", "res://hazards/manager_arm.gd", "res://hazards/manager_pose_def.gd", THROW_DEF_PATH]:
		var source: String = FileAccess.get_file_as_string(path).to_lower()
		check(not source.contains("sniff") and not source.contains("puff"), "'%s' has no sniff or puff" % path)
	var hand: Node = HandScript.new()
	_nodes.append(hand)
	var bare: ThrowDefScript = def.duplicate() as ThrowDefScript
	bare.clutter = [] # the clutter needs a tree for its places; the arm is what is built here
	hand.set("def", bare)
	hand.call("_build")
	for child: Node in hand.get_children():
		check(not child.name.to_lower().contains("puff"), "no node '%s' is a puff" % child.name)


func test_the_phase_and_the_pose_are_called_hold_and_there_is_no_sniff() -> void:
	check(HandScript.Phase.has("HOLD") and not HandScript.Phase.has("SNIFF"), "the phase is HOLD")
	check(ThrowDefScript.PHASE_POSES.has("hold") and not ThrowDefScript.PHASE_POSES.has("sniff"), "the phase's poses are 'hold'")
	check(ThrowDefScript.POSE_IDS.has("hold") and not ThrowDefScript.POSE_IDS.has("sniff"), "the pose ids have 'hold'")
	var def: ThrowDefScript = _def()
	check(def.pose("hold") != null and def.pose("sniff") == null, "the data has the 'hold' pose and no 'sniff'")
	check(absf(def.hold_s - 1.5) < 0.0001, "the hold is 1.5 s at least 🟡: %.2f" % def.hold_s)
	check(absf(def.hold_wrist_tip_deg - 10.0) < 0.0001, "the wrist tip is kept: %.1f" % def.hold_wrist_tip_deg)


func test_the_line_is_in_the_data_exactly_as_approved() -> void:
	var def: ThrowDefScript = _def()
	var approved: String = "야!! 이게 뭐냐?!"
	check_eq(def.line_text.to_utf8_buffer(), approved.to_utf8_buffer(), "the subtitle in the data is the approved line, byte for byte")
	check(FileAccess.get_file_as_string(THROW_DEF_PATH).contains('line_text = "' + approved + '"'), "and it is written that way in the .tres")
	check_eq(def.line_audio_path, "res://audio/voice/manager_ya_ige_mwonya.ogg", "the voice file's path is in the data")
	check(ResourceLoader.exists(def.line_audio_path), "and the file is there")
	check(absf(def.line_delay_s - 1.0) < 0.0001, "it starts 1.0 s after the contact 🟡")
	check(absf(def.subtitle_min_s - 1.5) < 0.0001, "the subtitle shows 1.5 s at least 🟡")
	check_eq(def.catch_moment_s(), 0.0, "the catch moment is the contact, the start of the enter phase")
	var hand: Node = HandScript.new()
	_nodes.append(hand)
	hand.set("def", def)
	hand.call("_show_subtitle", true)
	check_eq(hand.call("subtitle_text"), approved, "the subtitle label shows the line as written")
	check(hand.call("subtitle_visible"), "visible")
	hand.call("_show_subtitle", false)
	check(not hand.call("subtitle_visible"), "and hidden again")


func test_the_font_has_a_glyph_for_every_character_of_the_line() -> void:
	var def: ThrowDefScript = _def()
	check_eq(MessageFontScript.missing(def.line_text), "", "the project's Korean-capable font covers the line (missing: '%s')" % MessageFontScript.missing(def.line_text))
	for i: int in def.line_text.length():
		var ch: String = def.line_text[i]
		if ch != " ":
			check(MessageFontScript.font().has_char(ch.unicode_at(0)), "a glyph for '%s' (U+%04X)" % [ch, ch.unicode_at(0)])


func test_the_hold_lasts_until_the_line_has_finished_or_its_data_time_and_a_missing_file_plays_nothing() -> void:
	var def: ThrowDefScript = _def()
	var hand: Node = HandScript.new()
	_nodes.append(hand)
	hand.set("def", def)
	var audio: AudioStream = hand.call("_load_line")
	check(audio != null, "the voice loads")
	hand.set("_line_audio", audio)
	hand.set("_line_t", 0.0)
	var length: float = audio.get_length()
	check_eq(hand.call("line_audio_s"), length, "the line's length is the file's")
	check(absf(float(hand.call("_hold_length")) - maxf(def.hold_s, def.line_delay_s + length)) < 0.0001, "the hold is the longer of %.2f s and the line (%.2f s)" % [def.hold_s, def.line_delay_s + length])
	hand.set("_line_t", def.line_delay_s + length + 1.0)
	check_eq(hand.call("_hold_length"), def.hold_s, "a line that is over adds nothing")
	var missing: ThrowDefScript = def.duplicate() as ThrowDefScript
	missing.line_audio_path = "res://audio/voice/nothing_here.ogg"
	var quiet: Node = HandScript.new()
	_nodes.append(quiet)
	quiet.set("def", missing)
	check_eq(quiet.call("_load_line"), null, "a missing file loads as nothing, with no failure")
	quiet.set("_line_audio", null)
	quiet.set("_line_t", 0.0)
	check_eq(quiet.call("_hold_length"), missing.hold_s, "the hold is the data time")
	check_eq(quiet.call("line_audio_s"), 0.0, "and the voice is no time at all")
	check(absf(float(quiet.call("_subtitle_end_t")) - (missing.line_delay_s + missing.subtitle_min_s)) < 0.0001, "the subtitle runs its minimum")


# --- The cup (b2a-catch) -----------------------------------------------------------------------------------------

func test_the_cup_pose_is_palm_up_with_slightly_curled_fingers_and_a_thumb_out_and_its_values_are_in_the_data() -> void:
	var def: ThrowDefScript = _def()
	var cup: Resource = def.pose("cup")
	check(cup != null, "the data has a 'cup' pose")
	check(absf(cup.shoulder_deg + cup.elbow_deg + cup.wrist_deg) <= 5.0, "palm up: the hand's total angle is level, %.0f degrees" % (cup.shoulder_deg + cup.elbow_deg + cup.wrist_deg))
	check(cup.finger_deg.x > 5.0 and cup.finger_deg.x < 45.0 and cup.finger_deg.y < 45.0 and cup.finger_deg.z < 45.0, "the fingers are slightly curled: %s" % str(cup.finger_deg))
	check(cup.thumb_deg.x < def.pose("catch").thumb_deg.x - 20.0, "the thumb is out, not closed like the catch's")
	var arm: ArmScript = _arm()
	arm.apply(def.pose("cup"), def.pose("cup"), 1.0)
	check(arm.curl_deg() > 5.0 and arm.curl_deg() < 45.0, "the arm in the cup: the fingers are curled %.0f degrees" % arm.curl_deg())
	check(def.cup_in_s > 0.0 and def.cup_track_speed_m_s > 0.0 and def.dip_m > 0.0, "the cup's times, tracking speed and dip are in the data")
	check(absf(def.dip_m - 2.0) < 0.01 and absf(def.dip_down_s + def.dip_up_s - def.enter_s) < 0.001, "the dip is 2 m and the contact phase is its way down and up: %.2f s" % def.enter_s)
	check(absf(def.dip_up_s - 0.25) < 0.01, "back up over about 0.25 s")
	var source: String = FileAccess.get_file_as_string("res://hazards/manager_hand.gd")
	check(not source.contains("dip_m ="), "no cup number is written in the hand's code")


func test_no_grab_on_a_height_trigger_alone_contact_is_only_his_feet_on_the_palm() -> void:
	var def: ThrowDefScript = _def()
	var hand: Node3D = HandScript.new()
	_nodes.append(hand)
	hand.set("def", def)
	hand.set("_catch_y", def.catch_height_m)
	var palm: float = def.catch_height_m
	var dt: float = 1.0 / 60.0
	check(not hand.call("contact_due", palm + 10.0, -10.0, dt, false), "10 m over the palm, falling: no contact")
	check(not hand.call("contact_due", palm + 10.0, 0.0, dt, false), "at the top of a jump over the palm: no contact")
	check(not hand.call("contact_due", palm + 0.6, -28.0, dt, false), "a fast fall that will not reach the palm this tick (0.47 m of 0.6 m): no contact")
	check(hand.call("contact_due", palm + 0.4, -28.0, dt, false), "a fall that crosses the palm this tick is a contact (no frame goes through it)")
	check(hand.call("contact_due", palm, 0.0, dt, false), "his centre on the grip point: contact")
	check(hand.call("contact_due", palm - 5.0, 0.0, dt, true), "standing under the palm's height (no soft lock): contact")
	check(not hand.call("contact_due", palm + 5.0, 0.0, dt, true), "standing high over it (a ledge): no contact")
