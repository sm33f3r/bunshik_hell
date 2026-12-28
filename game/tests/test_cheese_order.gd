extends "res://tests/base_test.gd"
## Task 3d-4 (the cheese order at 50%), fast checks on fresh instances (no autoload state): the four approved lines match byte for byte, the project's font covers every character of them, every value of the
## scene is in data (each exported field is set in the .tres) and the brief's values are the ones in it, the manager's face is a head about 24 cm high whose mouth opens and which turns to the side, the
## session flag is never saved, and the only new game Korean is those four lines. The real-input versions: physics/test_cheese_order_run.gd and physics/test_cheese_order_more_run.gd.

const OrderDefScript := preload("res://hazards/cheese_order_def.gd")
const LineDefScript := preload("res://hazards/cheese_line_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const FaceScript := preload("res://hazards/boss_manager_face.gd")
const MessageFontScript := preload("res://systems/message_font.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")

const ORDER_PATH := "res://data/arena/cheese_order.tres"
const CUTSCENE_PATH := "res://data/cutscenes/cheese_order.tres"
const BOSS_PATH := "res://data/arena/boss_stand_in.tres"
const NEW_CODE: Array[String] = ["res://hazards/boss_cheese_order.gd", "res://hazards/boss_manager_face.gd", "res://hazards/cheese_order_def.gd", "res://hazards/cheese_line_def.gd"]
const M: float = 0.1745

var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _order() -> OrderDefScript:
	return load(ORDER_PATH) as OrderDefScript


func _is_hangul(code: int) -> bool:
	return (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F)


# --- The four lines -------------------------------------------------------------------------------------------

func test_the_four_lines_match_the_approved_text_byte_for_byte() -> void:
	var order: OrderDefScript = _order()
	check(order != null, "the order's data loads")
	var expected: Array[String] = ["저기요!", "네?", "라볶이에 치즈 추가 가능할까요?", "네, 치즈 한 개 추가!"]
	var speakers: Array[String] = ["customer", "manager", "customer", "manager"]
	var files: Array[String] = ["cheese_order_1_customer_jeogiyo.ogg", "cheese_order_2_manager_ne.ogg", "cheese_order_3_customer_chuga.ogg", "cheese_order_4_manager_hangae_chuga.ogg"]
	check_eq(order.lines.size(), 4, "four lines")
	for i: int in mini(order.lines.size(), 4):
		var line: LineDefScript = order.lines[i]
		check(line.text.to_utf8_buffer() == expected[i].to_utf8_buffer(), "line %d is byte for byte the approved text (%s)" % [i + 1, line.text])
		check_eq(line.speaker, speakers[i], "line %d is said by the %s" % [i + 1, speakers[i]])
		check_eq(line.audio_path, "res://audio/voice/" + files[i], "line %d has its voice file" % [i + 1])
		check(ResourceLoader.exists(line.audio_path), "line %d's file is there" % [i + 1])


func test_the_font_covers_every_character_of_the_lines() -> void:
	var font: Font = MessageFontScript.font()
	for line: LineDefScript in _order().lines:
		check_eq(MessageFontScript.missing(line.text, font), "", "the font has every character of '%s'" % line.text)


func test_the_only_new_game_korean_is_the_four_lines() -> void:
	for path: String in NEW_CODE + [CUTSCENE_PATH]:
		var text: String = FileAccess.get_file_as_string(path)
		check(text != "", "%s is readable" % path)
		var count: int = 0
		for i: int in text.length():
			if _is_hangul(text.unicode_at(i)):
				count += 1
		check_eq(count, 0, "%s holds no Korean" % path)
	var lines_with_korean: int = 0
	for row: String in FileAccess.get_file_as_string(ORDER_PATH).split("\n"):
		var korean: bool = false
		for i: int in row.length():
			if _is_hangul(row.unicode_at(i)):
				korean = true
				break
		if korean:
			lines_with_korean += 1
			check(row.begins_with("text = "), "Korean only in a line's text: " + row)
	check_eq(lines_with_korean, 4, "exactly four rows of Korean in the order's data")


# --- Values in data -------------------------------------------------------------------------------------------

## Every exported field is set in the .tres, so no default hides in the script.
func _unset_fields(script_object: Object, path: String) -> Array[String]:
	var text: String = FileAccess.get_file_as_string(path)
	var out: Array[String] = []
	for prop: Dictionary in script_object.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (int(prop["usage"]) & PROPERTY_USAGE_EDITOR) == 0:
			continue
		if not text.contains("\n%s = " % String(prop["name"])):
			out.append(String(prop["name"]))
	return out


func test_every_value_of_the_scene_is_in_data() -> void:
	var order: OrderDefScript = _order()
	check_eq(_unset_fields(order, ORDER_PATH), [] as Array[String], "every field of the order is set in cheese_order.tres")
	var text: String = FileAccess.get_file_as_string(ORDER_PATH)
	for field: String in ["speaker", "text", "audio_path"]:
		check_eq(text.count("\n%s = " % field), 4, "each of the four lines sets its %s" % field)
	for field: String in ["id", "duration_s", "skip_guard_s"]:
		check(FileAccess.get_file_as_string(CUTSCENE_PATH).contains("\n%s = " % field), "the cutscene sets %s" % field)
	for path: String in NEW_CODE.slice(0, 2):
		var source: String = FileAccess.get_file_as_string(path)
		for needle: String in ["12", "1.5", "0.3", "0.6"]:
			# (a loose guard against the brief's own numbers written into the scene's code)
			check(not source.contains(" = " + needle + "\n") and not source.contains(" >= " + needle + ":"), "%s does not hold the brief's number %s as code" % [path, needle])


func test_the_briefs_numbers() -> void:
	var order: OrderDefScript = _order()
	check_eq(order.teeth_trigger, 12, "the scene starts at 12 teeth")
	check_eq(order.teeth_regrow, 4, "4 teeth grow back")
	check_eq(order.teeth_trigger + order.teeth_regrow, 16, "16 in all")
	check_eq(order.phase_after, 2, "the boss is in phase 2 after it")
	check_eq(order.tilt_s, 1.0, "the camera tilts up over 1.0 s")
	check_eq(order.return_s, 0.6, "and returns over 0.6 s")
	check_eq(order.line_gap_s, 0.3, "the lines are 0.3 s apart")
	check_eq(order.line_min_s, 1.0, "a line lasts at least 1.0 s")
	check_eq(order.missing_subtitle_s, 1.5, "a missing file shows its subtitle for 1.5 s")
	check_eq(order.shake_s, 1.5, "the bag shakes for 1.5 s")
	check(order.next_attack_s > 0.0 and order.next_attack_s <= 1.0, "the next attack starts within 1.0 s")
	check_eq(order.head_height_cm, 24.0, "the head is 24 cm high 🔍")
	check_eq(order.cutscene.id, "cheese_order", "the cutscene id")
	check(order.cutscene.skip_guard_s > 0.0, "the skip input has a guard")
	check(order.arm != null and order.arm.pose("reach") != null, "the hand has the arm's data")
	check(order.pose_hold != null and order.pose_shake != null, "and its two poses")
	check(order.melt_s >= 11.0 and order.melt_s <= 13.0, "the cheese melts over about 12 s (%.1f s)" % order.melt_s)
	check_eq(order.head_scale, 3.0, "the head is drawn 3 times its real size (the one deliberate exception)")
	check(order.grow_delay_s + order.grow_s <= order.shake_s + 0.0001, "and the teeth are back by then")
	var boss: BossDefScript = load(BOSS_PATH) as BossDefScript
	check(boss.cheese_order == order, "the boss's data names the order")
	check_eq(order.teeth_trigger * 2, boss.teeth_total, "12 is half of the boss's teeth")


func test_a_line_lasts_as_long_as_its_audio_but_at_least_a_second_and_a_missing_file_shows_1_5_s() -> void:
	var order: OrderDefScript = _order()
	check_eq(order.line_length_s(0.0), 1.5, "no audio: 1.5 s")
	check_eq(order.line_length_s(0.4), 1.0, "a short sound: 1.0 s")
	check_eq(order.line_length_s(2.25), 2.25, "a long one: its length")
	for line: LineDefScript in order.lines:
		var stream: AudioStream = load(line.audio_path) as AudioStream
		check(stream != null and stream.get_length() > 0.0, "%s loads and has a length" % line.audio_path)


# --- The face ------------------------------------------------------------------------------------------------

func test_the_face_is_a_head_24_cm_high_times_the_head_scale_that_turns_aside_and_whose_mouth_opens() -> void:
	var order: OrderDefScript = _order()
	var face: FaceScript = FaceScript.new()
	_nodes.append(face)
	face.build(order, M)
	check(absf(face.head_height_m() - 24.0 * order.head_scale * M) < 0.001, "the head is 24 cm times the head scale times the world scale: %.3f m" % face.head_height_m())
	for kind: String in ["head", "eye_white", "pupil", "nose", "jowl", "mouth"]:
		var found: int = 0
		for child: Node in face.get_node("Head").get_children():
			if String(child.get_meta("kind", "")) == kind:
				found += 1
		check(found >= 1, "the face has a %s" % kind)
	check_eq(face.look_amount(), 0.0, "he faces front")
	face.set_looking_away(true)
	for i: int in 30:
		face.step(1.0 / 60.0)
	check_eq(face.look_amount(), 1.0, "he looks off to the side within %.2f s" % order.look_ease_s)
	var head: Node3D = face.get_node("Head")
	check(absf(rad_to_deg(head.rotation.y) - order.look_deg * order.look_side) < 0.01, "turned by the data's angle")
	face.set_looking_away(false)
	for i: int in 30:
		face.step(1.0 / 60.0)
	check_eq(face.look_amount(), 0.0, "and back")
	check_eq(face.mouth_open(), 0.0, "the mouth is shut")
	face.set_talking(true)
	var widest: float = 0.0
	for i: int in 30:
		face.step(1.0 / 60.0)
		widest = maxf(widest, face.mouth_open())
	check(widest > 0.5, "the mouth opens while he speaks (%.2f)" % widest)
	face.set_talking(false)
	for i: int in 30:
		face.step(1.0 / 60.0)
	check_eq(face.mouth_open(), 0.0, "and shuts when he stops")


# --- Session state and the small fix ------------------------------------------------------------------------------

func test_the_full_scene_is_a_session_flag_that_is_never_saved() -> void:
	var state: GameStateScript = GameStateScript.new()
	check_eq(state.cheese_order_played, false, "a new game has not seen it")
	state.cheese_order_played = true
	check(not state.to_dict().has("cheese_order_played"), "it is not saved")
	state.reset()
	check_eq(state.cheese_order_played, false, "a new session resets it")
	state.cheese_order_played = true
	state.from_dict({})
	check_eq(state.cheese_order_played, false, "and so does loading a game")


func test_the_comment_in_gameplay_input_calls_r2_the_flick() -> void:
	var source: String = FileAccess.get_file_as_string("res://systems/gameplay_input.gd")
	check(source.contains("R2 is the flick"), "R2 is the flick")
	check(not source.contains("square is the flick"), "the square no longer is")
