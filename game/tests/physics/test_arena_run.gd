extends "res://tests/map1_base.gd"
## Task 3c-iii-b2a (the manager's catch and throw, and the empty boss arena) in the real room, with real input: from kitchen_preboss_start he walks off the loft's last board
## into the hole, the manager's fist catches him mid-fall, input is ignored while the hand lifts him, holds him, winds up and throws him, the picture cuts to the boss arena,
## he lands at the fixed point and his input works. It plays once per session: a death in the boss arena puts him back in the arena, with no second catch (a body put into the
## shaft afterwards falls to the floor). A save after the throw still holds the pre-boss 찜기 (a quit and Continue starts there, and the catch plays again); the debug start
## in the arena skips the catch. The map is opened on a --start-at state; a teleport only sets a test up (never mid-run). Cleanup: the room, the music and every sound, the
## held buttons, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const HandScript := preload("res://hazards/manager_hand.gd")

const START_ID := "kitchen_arena_start"
const PREBOSS_START := "kitchen_preboss_start"
const PREBOSS_ID := "map01_kitchen_preboss"
const SEED: int = 4242
const TEMP_DIR := "user://test_arena_run"
const TEMP_SAVE := "user://test_arena_run/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "special", "look_up", "roll", "sauce_attack", "look_down"]

var saves: Node
var real_path: String = ""


func after_each() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")
	if saves != null:
		saves.set("save_path", real_path)
		saves = null
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)
	if gs != null:
		gs.call("reset") # the autoload outlives the test: no session respawn, flag or debug state is left behind


func use_temp_saves() -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on a --start-at state (debug-only, so nothing is saved unless `real_run`), the seed fixed.
func open_at(start_id: String, real_run: bool = false) -> void:
	use_temp_saves()
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, start_id)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()
	if real_run:
		gs.set("debug_only_start", false)


func hearts() -> int:
	return int(gs.get("hearts"))


func hand() -> Node3D:
	return tree.get_first_node_in_group("manager_hand") as Node3D


## The rat, the fryer and the loft's other pieces have their own suites: only the hole matters here.
func quiet_the_loft() -> void:
	var rat_node: Node = tree.get_first_node_in_group("loft_rats")
	if rat_node != null:
		rat_node.call("set_enabled", false)
		rat_node.call("blind")
	var fryer: Node = tree.get_first_node_in_group("fryers")
	if fryer != null:
		fryer.spawner.set_enabled(false)
		if fryer.right_hand != null:
			fryer.right_hand.release_all()
			fryer.right_hand.set_enabled(false)


## Real input: from the loft's last board he walks right off it, into the hole, until the hand has him. Returns whether it caught him.
func walk_into_the_hole() -> bool:
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	await put_on("k4_loft", loft.length() - 3.0)
	if not on_top_of("k4_loft"):
		return false
	Input.action_press("move_right")
	var caught: bool = await until(func() -> bool: return hand().get("phase") != HandScript.Phase.IDLE, 300)
	Input.action_release("move_right")
	return caught


func in_the_boss_arena() -> bool:
	var lane: LayoutGeometryScript.Placed = plat("boss_floor")
	return player.get("grounded") and player.global_position.x > lane.left and player.global_position.x < lane.right and absf(feet_y() - lane.top) < 0.15


## Waits (real frames) until the hand is in this phase.
func until_phase(wanted: int, max_frames: int = 600) -> bool:
	return await until(func() -> bool: return hand().get("phase") == wanted, max_frames)


## Plays the whole thing through with buttons held down all the time; returns the phases seen, in order.
func play_through_pressing_everything() -> Array[int]:
	var seen: Array[int] = []
	var last: int = -1
	for action: String in ["move_left", "jump", "special", "roll", "sauce_attack", "look_down"]:
		Input.action_press(action)
	for i: int in 1500:
		await tree.physics_frame
		var phase: int = hand().get("phase")
		if phase != last:
			seen.append(phase)
			last = phase
		if phase == HandScript.Phase.DONE:
			break
	for action: String in ["move_left", "jump", "special", "roll", "sauce_attack", "look_down"]:
		Input.action_release(action)
	return seen


# --- The catch and the throw ------------------------------------------------------------------------------------

func test_walking_into_the_hole_he_is_caught_ignores_input_while_lifted_held_and_thrown_and_lands_in_the_boss_arena_with_input_back() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	check(hand() != null, "the manager's hand is in the room")
	var lane: LayoutGeometryScript.Placed = plat("k4_floor")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var arena: LayoutGeometryScript.Placed = plat("boss_floor")
	var def: Resource = hand().get("def")
	check(not gs.get("manager_throw_played"), "not played yet")
	check(not gs.call("has_session_respawn"), "no session respawn up in the loft")
	check(await walk_into_the_hole(), "he walks off the last board into the hole and the hand has him: " + describe())
	check(hand().get("phase") == HandScript.Phase.ENTER, "the fist comes in")
	check(player.get("held_by") == hand() and player.get("controlled"), "he is held by it")
	var caught_over: float = feet_y() - lane.top
	check(absf(caught_over - (float(def.catch_height_m) - float(player.get("body_half_height")))) < 2.5, "caught %.1f m over the floor, in the fall (the data says %.1f m)" % [caught_over, def.catch_height_m])
	check(player.global_position.x > loft.right and player.global_position.x < lane.right, "inside the catching area")
	check_eq(hearts(), 14, "unhurt")
	# Everything held down: the catch, the lift, the hold, the wind-up, the throw. No button moves him.
	var x_caught: float = player.global_position.x
	var seen: Array[int] = await play_through_pressing_everything()
	var order: Array[int] = [HandScript.Phase.ENTER, HandScript.Phase.LIFT, HandScript.Phase.HOLD, HandScript.Phase.WINDUP, HandScript.Phase.SWING, HandScript.Phase.FLIGHT,
		HandScript.Phase.CUT, HandScript.Phase.LAND, HandScript.Phase.DONE]
	check_eq(seen, order, "the phases, in order: catch, lift, hold, wind-up, swing, flight, cut, landing, done")
	await frames(30)
	check(in_the_boss_arena(), "he lands in the boss arena: " + describe())
	check(absf(player.global_position.x - (arena.left + float(def.landing_along_m))) < 0.3, "at the fixed point, %.1f m along (x %.2f)" % [def.landing_along_m, player.global_position.x])
	check(player.global_position.x - x_caught > 100.0, "far from the shaft: the throw took him %.0f m" % (player.global_position.x - x_caught))
	check(player.get("held_by") == null and not player.get("controlled"), "he is let go")
	check(gs.get("manager_throw_played"), "it has played this session")
	check_eq(hearts(), 14, "unhurt by the whole thing")
	check_eq(gs.get("session_respawn_id"), "arena_respawn", "the session respawn moved to the arena")
	check_eq(gs.get("checkpoint_id"), PREBOSS_START, "while the saved respawn point is untouched by it")
	# Input works again.
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(player.global_position.x > x0 + 1.0, "he walks (%.2f m)" % (player.global_position.x - x0))
	var feet0: float = feet_y()
	await tap("jump")
	await frames(10)
	check(feet_y() > feet0 + 0.3, "and jumps")


func test_the_hold_holds_him_still_and_the_hand_has_a_fist_of_about_ten_centimetres() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	check(await walk_into_the_hole(), "caught: " + describe())
	check(await until_phase(HandScript.Phase.HOLD), "the hold begins")
	var at: Vector3 = player.global_position
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(30)
	Input.action_release("move_right")
	Input.action_release("jump")
	check(absf(player.global_position.x - at.x) < 0.01 and absf(player.global_position.y - at.y) < 0.5, "a held direction and a jump during the hold move him nowhere (%.2f, %.2f)" % [player.global_position.x - at.x, player.global_position.y - at.y])
	var palm: MeshInstance3D = hand().get_node("Hand/Shoulder/Elbow/Wrist/Palm") as MeshInstance3D
	check(absf(palm.scale.z * 2.0 - 10.0 * 0.1745) < 0.02, "the hand is 10 cm x 17.45 = %.2f m wide" % (palm.scale.z * 2.0))
	check(hand().call("playing"), "the hand is playing")
	hand().call("set_enabled", false)
	var held: Vector3 = player.global_position
	await frames(20)
	check(player.global_position.distance_to(held) < 0.01, "switched off, it holds still")
	hand().call("set_enabled", true)


func test_the_arm_bends_through_the_throw_and_the_fist_is_closed_in_the_hold_and_open_after_the_release() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	check(await walk_into_the_hole(), "caught: " + describe())
	var def: Resource = hand().get("def")
	var arm: Node3D = hand().call("arm")
	var closed: float = float(def.pose("catch").finger_deg.x) * float(def.finger_curl_scale[1])
	var open_limit: float = float(def.pose("swing").finger_deg.x) * float(def.finger_curl_scale[1]) + 5.0
	check(await until_phase(HandScript.Phase.LIFT), "the lift")
	check(arm.visible and float(arm.call("curl_deg")) > closed * 0.9, "the fingers snapped shut on him: %.0f of %.0f degrees" % [arm.call("curl_deg"), closed])
	check(await until_phase(HandScript.Phase.HOLD), "the hold")
	await frames(40)
	check(hand().get("phase") == HandScript.Phase.HOLD, "still holding")
	check(float(arm.call("curl_deg")) > closed * 0.9, "the fist is closed in the hold: %.0f of %.0f degrees" % [arm.call("curl_deg"), closed])
	check(float(arm.get("elbow_deg")) > float(def.pose("catch").elbow_deg) + 30.0, "the elbow is bent in the hold: %.0f degrees" % arm.get("elbow_deg"))
	# The wind-up's end (the swing's first frame) and the release (the flight's first frame).
	check(await until_phase(HandScript.Phase.SWING), "the swing")
	var elbow_windup: float = arm.get("elbow_deg")
	var shoulder_windup: float = arm.get("shoulder_deg")
	check(await until_phase(HandScript.Phase.FLIGHT), "the flight (the release)")
	var elbow_release: float = arm.get("elbow_deg")
	var shoulder_release: float = arm.get("shoulder_deg")
	var asked: float = float(def.pose("windup").elbow_deg) - float(def.pose("swing").elbow_deg)
	check(elbow_windup > 90.0, "the elbow is bent back past 90 degrees at the wind-up: %.0f" % elbow_windup)
	check(elbow_windup - elbow_release >= asked - 8.0, "the elbow went from %.0f to %.0f degrees: it bent by %.0f, the poses ask %.0f" % [elbow_windup, elbow_release, elbow_windup - elbow_release, asked])
	check(shoulder_release - shoulder_windup >= float(def.pose("swing").shoulder_deg) - float(def.pose("windup").shoulder_deg) - 8.0, "the shoulder snapped forward: %.0f to %.0f" % [shoulder_windup, shoulder_release])
	check(float(arm.call("curl_deg")) < open_limit, "the fingers are open at the release: %.0f degrees" % arm.call("curl_deg"))
	await frames(10)
	check(float(arm.call("curl_deg")) < open_limit and arm.visible, "and still open after it: %.0f degrees" % arm.call("curl_deg"))
	check(await until_phase(HandScript.Phase.DONE, 1500), "the throw plays out")
	check(not arm.visible, "the arm has withdrawn out of the picture")


func test_a_paused_world_freezes_the_catch_and_the_throw() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	check(await walk_into_the_hole(), "caught")
	check(await until_phase(HandScript.Phase.HOLD), "in the hold")
	await frames(10)
	var t: float = hand().get("phase_t")
	var at: Vector3 = player.global_position
	tree.paused = true
	await frames(30)
	check(absf(float(hand().get("phase_t")) - t) < 0.0001 and player.global_position.distance_to(at) < 0.0001, "paused: the hold does not run and he does not move")
	tree.paused = false
	await frames(10)
	check(float(hand().get("phase_t")) > t, "unpaused: it goes on")


func test_the_manager_says_his_line_one_second_after_the_catch_with_a_subtitle_and_the_throw_waits_for_the_end_of_it() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	var def: Resource = hand().get("def")
	var audio: Node = tree.root.get_node("AudioManager")
	var voice: AudioStreamPlayer = audio.call("voice_player")
	voice.stop()
	var has_file: bool = ResourceLoader.exists(String(def.line_audio_path))
	check(has_file, "the voice file is in the project")
	check(await walk_into_the_hole(), "caught: " + describe())
	check(not hand().call("subtitle_visible") and not voice.playing, "no subtitle and no voice at the catch")
	var frame: float = 1.0 / float(Engine.physics_ticks_per_second)
	var moment_phase_t: float = -1.0
	var shown_at: float = -1.0
	var started_at: float = -1.0
	var gone_at: float = -1.0
	var flight_at: float = -1.0
	var hold_end_at: float = -1.0
	var last_phase: int = -1
	var text_seen: String = ""
	var voice_stream_ok: bool = false
	for i: int in 1500:
		await tree.physics_frame
		var t: float = hand().call("line_t")
		var phase: int = hand().get("phase")
		if moment_phase_t < 0.0 and t >= 0.0:
			moment_phase_t = float(hand().get("phase_t")) - t
			check(phase == HandScript.Phase.ENTER, "the catch moment is while the fingers close (enter phase)")
		if shown_at < 0.0 and hand().call("subtitle_visible"):
			shown_at = t
			text_seen = hand().call("subtitle_text")
		if started_at < 0.0 and voice.playing:
			started_at = t
			voice_stream_ok = voice.stream != null and voice.stream.resource_path == String(def.line_audio_path)
		if shown_at >= 0.0 and gone_at < 0.0 and not hand().call("subtitle_visible"):
			gone_at = t
		if last_phase == HandScript.Phase.HOLD and phase == HandScript.Phase.WINDUP:
			hold_end_at = t
		if phase == HandScript.Phase.FLIGHT and flight_at < 0.0:
			flight_at = t
		last_phase = phase
		if phase == HandScript.Phase.DONE:
			break
	var delay: float = float(def.line_delay_s)
	check(absf(moment_phase_t - float(def.call("catch_moment_s"))) < frame * 1.5, "the clock starts when the fingers close, %.3f s into the catch (data %.3f)" % [moment_phase_t, def.call("catch_moment_s")])
	check(shown_at >= delay - 0.0001 and shown_at <= delay + frame * 1.5, "the subtitle appears %.3f s after the catch moment (data %.2f s)" % [shown_at, delay])
	check_eq(text_seen, String(def.line_text), "it shows the data's line")
	if has_file:
		check(started_at >= delay - 0.0001 and started_at <= delay + frame * 2.5, "the voice starts at the same time: %.3f s" % started_at)
		check(voice_stream_ok, "and it is the manager's file")
		var length: float = float(hand().call("line_audio_s"))
		var line_end: float = delay + length
		check(length > 0.2, "the file has a length: %.2f s" % length)
		check(hold_end_at >= line_end - frame * 2.0, "the hold lasts until the line ends: it ended at %.2f s, the line at %.2f s" % [hold_end_at, line_end])
		check(flight_at >= line_end, "the throw never starts before the line ends: %.2f s against %.2f s" % [flight_at, line_end])
		check(gone_at >= delay + maxf(length, float(def.subtitle_min_s)) - frame * 2.0, "the subtitle stays until the audio ends (and for %.1f s at least): gone at %.2f s" % [def.subtitle_min_s, gone_at])
	check(gone_at >= 0.0 and not hand().call("subtitle_visible"), "the subtitle is gone after the landing")
	check(not voice.playing, "and the voice is quiet")
	check(await until_phase(HandScript.Phase.DONE, 60), "he has landed")


# --- Death and save -----------------------------------------------------------------------------------------------

func test_a_death_in_the_boss_arena_puts_him_back_there_and_the_catch_never_plays_again() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	check(await walk_into_the_hole(), "caught")
	check(await until_phase(HandScript.Phase.DONE, 1500), "the throw plays out")
	await until(func() -> bool: return in_the_boss_arena(), 120)
	check(in_the_boss_arena(), "in the boss arena: " + describe())
	var respawn_at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint("arena_respawn"))
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 240), "and came back")
	await frames(40)
	check(in_the_boss_arena(), "back in the boss arena, not in the loft: " + describe())
	check(absf(player.global_position.x - respawn_at.x) < 1.5, "at the arena point (x %.2f, the point %.2f)" % [player.global_position.x, respawn_at.x])
	check(gs.get("session_respawn_id") == "arena_respawn", "and it is still his respawn point")
	check(hand() != null and hand().get("phase") == HandScript.Phase.IDLE, "no catch replays")
	check(not player.get("controlled") and player.get("held_by") == null, "he is free")
	# Put into the shaft again (a setup, not a run): he is not caught any more, he falls to the floor.
	var catching: LayoutGeometryScript.Placed = plat("k4_floor")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	teleport(loft.right + 1.5, catching.top + float(hand().call("catch_y")) - catching.top - 1.0)
	await frames(60)
	check(hand().get("phase") == HandScript.Phase.IDLE, "the hand does not catch him again")
	check(player.get("grounded") and absf(feet_y() - catching.top) < 0.15, "he stands on the catching floor, as no one caught him: " + describe())


func test_a_save_after_the_throw_still_holds_the_steamer_and_a_load_starts_there_with_the_catch_to_play_again() -> void:
	use_temp_saves()
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, PREBOSS_ID)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 600)
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the respawn point is the pre-boss 찜기")
	check(not gs.get("debug_only_start"), "a real run: it saves")
	var steamer: Node3D = flow.builder.jjigi_nodes[PREBOSS_ID] as Node3D
	var steamer_at: Vector3 = steamer.call("spawn_point")
	await until(func() -> bool: return player.get("grounded"), 240)
	clear_enemies()
	quiet_the_loft()
	check(await walk_into_the_hole(), "the hand catches him")
	check(await until_phase(HandScript.Phase.DONE, 1500), "the throw plays out")
	await until(func() -> bool: return in_the_boss_arena(), 120)
	check(in_the_boss_arena(), "he is in the boss arena: " + describe())
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the saved respawn point did not move")
	var saver: Node = tree.root.get_node("SaveSystem")
	check(saver.call("save_game", gs), "saved")
	var file: FileAccess = FileAccess.open(TEMP_SAVE, FileAccess.READ)
	var text: String = file.get_as_text() if file != null else ""
	var parsed: Dictionary = JSON.parse_string(text) as Dictionary if text != "" else {}
	var data: Dictionary = (parsed.get("game", {}) as Dictionary)
	check_eq(data.get("checkpoint_id"), PREBOSS_ID, "the save holds the 찜기")
	check(not text.contains("arena_respawn") and not text.contains("manager_throw"), "and nothing of the arena respawn or the throw")
	# Quit + Continue: a fresh state loads it.
	gs.call("reset")
	check(saver.call("load_game", gs), "loaded")
	check(not gs.call("has_session_respawn"), "no session respawn after the load")
	check(not gs.get("manager_throw_played"), "the throw is to play again")
	check_eq(gs.get("checkpoint_id"), PREBOSS_ID, "the respawn point is the 찜기 again")
	var back: Vector3 = gs.call("respawn_position")
	check(back.distance_to(steamer_at) < 0.05, "a death would put him on the 찜기's lid (%.2f, %.2f), not in the arena" % [back.x, back.y])
	check(back.y > plat("k4_desk").top - 0.1 and back.x < plat("k4_loft").right, "on the desk, above the loft")
	player.call("respawn")
	await frames(10)
	check(player.global_position.distance_to(steamer_at) < 1.5, "and he is put there: " + describe())


func test_the_debug_start_in_the_boss_arena_skips_the_catch_and_the_throw() -> void:
	await open_at(START_ID)
	check(on_top_of("boss_floor"), "he starts on the boss floor: " + describe())
	check(gs.get("debug_only_start"), "a debug-only start")
	check(hand() == null or hand().get("phase") == HandScript.Phase.IDLE, "the hand does nothing (a start in the arena does not even build K4's pieces)")
	await frames(60)
	check(hand() == null or hand().get("phase") == HandScript.Phase.IDLE, "still nothing")
	check(not player.get("controlled") and player.get("held_by") == null, "and he is free")
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x > x0 + 0.5, "his input works at once")
	check(gs.get("session_respawn_id") == "arena_respawn" or gs.get("session_respawn_id") == "", "(a session respawn may be set by standing on the floor)")


func test_no_walking_route_leads_into_or_out_of_the_boss_arena() -> void:
	await open_at(START_ID)
	var lane: LayoutGeometryScript.Placed = plat("boss_floor")
	var left: LayoutGeometryScript.Placed = plat("boss_cabinet_left")
	var right: LayoutGeometryScript.Placed = plat("boss_cabinet_right")
	for side: Array in [["move_left", left.right], ["move_right", right.left]]:
		Input.action_press(side[0])
		for i: int in 4:
			Input.action_press("jump")
			await frames(26)
			Input.action_release("jump")
			await frames(30)
		Input.action_release(side[0])
		await frames(10)
		check(player.global_position.x > lane.left - 0.5 and player.global_position.x < lane.right + 0.5, "the wall stops him (%s): x %.2f in %.1f..%.1f" % [side[0], player.global_position.x, lane.left, lane.right])
		check(feet_y() < lane.top + 3.0, "no jump climbs it")
