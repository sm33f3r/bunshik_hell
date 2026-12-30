extends "res://tests/map1_base.gd"
## Tasks 3c-iii-b2a and b2b-1 (the manager's catch and throw, and the boss arena with its fight set) in the real room, with real input: from kitchen_preboss_start he walks off the loft's last board
## into the hole, the manager's fist catches him mid-fall, input is ignored while the hand lifts him, holds him, winds up and throws him, the picture cuts to the boss arena,
## he lands on the counter at the fixed point, a safe distance from the pan, and his input works. From kitchen_arena_start (on the counter) he climbs onto the pan's rim and through the
## pan, up the shelf's steps onto the shelf, pushes the 고추장 tin onto the spare burner (burner_blocked, once; the burner's glow goes out), drops down to the floor, climbs the seven steps
## back up to the counter and pushes the lid; a death puts him back on the counter with the tin, the lid, the flag and the glow reset. It plays once per session: a death in the boss arena puts him back in the arena, with no second catch (a body put into the
## shaft afterwards falls to the floor). A save after the throw still holds the pre-boss 찜기 (a quit and Continue starts there, and the catch plays again); the debug start
## in the arena skips the catch. The map is opened on a --start-at state; a teleport only sets a test up (never mid-run). Cleanup: the room, the music and every sound, the
## held buttons, the temporary save.
## Task 3c-iii-b2b-2: after the landing (a real run, not a debug start) the boss's emerge placeholder plays once: input is ignored while the sauce heaves and the stand-in rises (camera
## on it), then returns; the stand-in stays in the pan, solid (a death rebuilds it there, with no second emerge). --play-emerge plays it from a debug start. With the boss beaten
## (--boss-defeated) a crust and loose rice cakes replace it, and walking into the spill asks for the cutscene "delivery" once: input locks, a black card shows 3 s, the game leaves for
## the boot scene; unarmed the zone does nothing.
## Task 3c-iii-b2b-3: the counter and the range span the arena from wall to wall (no floor, no floor steps); the cast-iron lid covers the pan until the emerge (--play-emerge, or a real run), is pushed
## up and slides off onto the counter during it, and lies there (a debug start, a death) as an ordinary heavy object; with the stand-in risen, a roll into it from a rim takes him inside (hidden,
## untouchable, only the roll input works, the camera on the pan) and the roll input again takes him out on the side he points to (neutral: the side he came from): the only way to the shelf.

const DebugStartScript := preload("res://systems/debug_start.gd")
const HandScript := preload("res://hazards/manager_hand.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")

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
func open_at(start_id: String, real_run: bool = false, defeated: bool = false, emerged: bool = false, play_emerge: bool = false, boss_teeth: int = -1) -> void:
	use_temp_saves()
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, start_id)
	gs.set("game_seed", SEED)
	DebugStartScript.apply_attack_flags(gs, {"boss_passive": true, "boss_shell": "off"}) # (task 3d-5a: not about the cheese shell: off) (task 3d-2a) these tests are not about the boss's attacks: --boss-passive; physics/test_boss_attacks_run.gd runs them
	if defeated:
		DebugStartScript.apply_flags(gs, {"boss_defeated": true}) # what --boss-defeated does after the start
	if play_emerge:
		DebugStartScript.apply_flags(gs, {"play_emerge": true}) # what --play-emerge does after the start
	if boss_teeth >= 1:
		DebugStartScript.apply_flags(gs, {"boss_teeth": boss_teeth}) # what --boss-teeth=N does after the start
	if emerged:
		gs.set("boss_emerge_played", true) # as after a real run's emerge: the stand-in stands risen in the pan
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


## Real input: from the loft's last board he walks right off it, into the hole, until the hand has him (the contact: the hand's cup phase is not a catch). Returns whether it caught him.
func walk_into_the_hole() -> bool:
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	await put_on("k4_loft", loft.length() - 3.0)
	if not on_top_of("k4_loft"):
		return false
	Input.action_press("move_right")
	var caught: bool = await until(func() -> bool: return hand().get("phase") != HandScript.Phase.IDLE and hand().get("phase") != HandScript.Phase.CUP, 300)
	Input.action_release("move_right")
	return caught


## Grounded anywhere in the boss arena (on the floor, a step, the counter, the range).
func in_the_boss_arena() -> bool:
	var lane: LayoutGeometryScript.Placed = plat("boss_floor")
	return player.get("grounded") and player.global_position.x > lane.left and player.global_position.x < lane.right and feet_y() > lane.top - 0.15 and feet_y() < lane.top + 20.0


func heavy(id: String) -> HeavyObjectScript:
	return flow.builder.fixture_nodes[id] as HeavyObjectScript


func cooking() -> Node:
	return tree.get_first_node_in_group("kitchen_arena").call("cooking")


## Real input: holds right and jumps whenever the next platform of `ids` is higher than his feet and a short way ahead, until he stands on the last one.
func hop_route(ids: Array[String], max_frames: int = 1800, stop_over: float = 0.5) -> bool:
	if not await cross_the_lid():
		return false
	Input.action_press("move_right")
	var target: LayoutGeometryScript.Placed = plat(ids[ids.size() - 1])
	var arrived: bool = false
	var since: int = -100
	var aim: LayoutGeometryScript.Placed = null
	for i: int in max_frames:
		await tree.physics_frame
		if on_top_of(ids[ids.size() - 1]):
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		var grounded: bool = player.get("grounded")
		var x: float = player.global_position.x
		if grounded:
			Input.action_press("move_right")
		elif aim != null and (x - aim.left) > stop_over:
			Input.action_release("move_right") # over the step he is hopping onto: stop pushing, so he lands on it
		if grounded and i - since > 27:
			var feet: float = feet_y()
			var cup: Node = arena().call("water_cup") if arena() != null else null # (task 3d-3a: the water cup stands between the lid and the pan, 1.31 m wide and 1.40 m high: a plain hop over it)
			if cup != null and bool(cup.call("is_solid")):
				var cs: Vector2 = cup.call("span")
				if cs.x - x < 1.3 and cs.y - x > 0.0 and float(cup.call("top")) + float((cup.call("cup_size") as Vector2).y) > feet + 0.05:
					Input.action_press("jump")
					since = i
					continue
			for id: String in ids:
				var p: LayoutGeometryScript.Placed = plat(id)
				if p.top > feet + 0.05 and (p.left - x) < 1.5 and (p.right - x) > 0.3 and p.top - feet < 2.0:
					Input.action_press("jump")
					since = i
					aim = p
					break
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(6)
	return arrived and target != null


## The lid is solid wherever it lies on the counter (task 3d-2b), so a walk right from the counter's left end goes OVER it: real input, he hops onto it (the jump held, a full one) and walks off its right
## edge. Nothing to do when he is already past its left edge or the lid is not solid. True when he is beyond its right edge, or there was nothing to cross.
func cross_the_lid(gap: float = 1.0) -> bool:
	var lid: HeavyObjectScript = heavy("arena_lid")
	if lid == null or not lid.is_solid():
		return true
	var left: float = lid.global_position.x - lid.size_m.x * 0.5
	var right: float = lid.global_position.x + lid.size_m.x * 0.5
	var top: float = lid.global_position.y + lid.size_m.y
	if player.global_position.x > left - 0.3:
		return true
	Input.action_press("move_right")
	var since: int = -100
	var arrived: bool = false
	for i: int in 600:
		await tree.physics_frame
		var x: float = player.global_position.x
		if player.get("grounded") and x >= left and absf(feet_y() - top) < 0.15:
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		if player.get("grounded"):
			Input.action_press("move_right")
			if i - since > 27 and left - x < 1.2 and left - x > -0.3:
				Input.action_press("jump")
				since = i
		elif x - left > 0.5:
			Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release("move_right")
	if not arrived:
		return false
	var cup: Node = arena().call("water_cup") if arena() != null else null # (task 3d-3a: the water cup stands 1.16 m past the lid and stops him 0.33 m short of a gap of 1.0 m)
	if cup != null and bool(cup.call("is_solid")):
		gap = minf(gap, 0.55)
	return await walk_to(right + gap, 0.3)


## Walks right (or left) until x is within `dx` of `to`, then lets go.
func walk_to(to: float, dx: float = 0.15, max_frames: int = 900) -> bool:
	var ok: bool = false
	for i: int in max_frames:
		var d: float = to - player.global_position.x
		if absf(d) <= dx:
			ok = true
			break
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_press("move_right" if d > 0.0 else "move_left")
		await tree.physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	await frames(8)
	return ok


## From the counter: onto the pan's near rim, down into the pan, out over the far rim, up the shelf's steps onto the shelf. Returns whether he stands on the shelf.
func climb_to_shelf() -> bool:
	if not await hop_route(["arena_pan_wall_l"], 1800, 0.1):
		return false
	Input.action_press("move_right")
	var in_pan: bool = await until(func() -> bool: return on_top_of("arena_pan_base"), 240)
	Input.action_release("move_right")
	if not in_pan:
		return false
	if not await hop_route(["arena_pan_wall_r"], 1800, 0.1):
		return false
	return await hop_route(["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4", "arena_shelf"], 1800, 0.1)


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 240), "and came back")
	await frames(30)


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
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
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
	check(absf(player.global_position.x - (counter.left + float(def.landing_along_m))) < 0.3, "at the fixed point, %.1f m along the counter (x %.2f)" % [def.landing_along_m, player.global_position.x])
	check(on_top_of("arena_counter"), "he stands on the counter, %.1f m over the arena floor: %s" % [feet_y() - arena.top, describe()])
	check(absf((feet_y() - arena.top) - 85.0 * 0.1745) < 0.15, "85 cm x 17.45 over the floor")
	check(plat("arena_pan_wall_l").left - player.global_position.x >= float(def.landing_pan_clearance_m), "a safe distance from the pan: %.1f m" % (plat("arena_pan_wall_l").left - player.global_position.x))
	check(player.global_position.x - x_caught > 100.0, "far from the shaft: the throw took him %.0f m" % (player.global_position.x - x_caught))
	check(player.get("held_by") == null and not player.get("controlled"), "he is let go")
	check(gs.get("manager_throw_played"), "it has played this session")
	check_eq(hearts(), 14, "unhurt by the whole thing")
	check_eq(gs.get("session_respawn_id"), "arena_respawn", "the session respawn moved to the arena")
	check_eq(gs.get("checkpoint_id"), PREBOSS_START, "while the saved respawn point is untouched by it")
	check(cooking().pan_lit and cooking().spare_lit, "both burners glow when he arrives")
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


func grip_of_hand() -> Vector2:
	var arm: Node3D = hand().call("arm")
	var grip: Vector2 = arm.call("grip_offset")
	return Vector2(arm.global_position.x + grip.x, arm.global_position.y + grip.y)


## The top of the palm (the ellipsoid's top, the arm's palm being level in the cup).
func palm_top() -> float:
	var palm: MeshInstance3D = hand().get_node("Hand/Shoulder/Elbow/Wrist/Palm") as MeshInstance3D
	return palm.global_position.y + palm.scale.y


func test_he_falls_into_the_cupped_hand_it_is_in_place_before_him_and_he_falls_freely_until_his_feet_meet_the_palm() -> void:
	await open_at(PREBOSS_START)
	quiet_the_loft()
	var def: Resource = hand().get("def")
	var loft: LayoutGeometryScript.Placed = plat("k4_loft")
	var frame: float = 1.0 / float(Engine.physics_ticks_per_second)
	await put_on("k4_loft", loft.length() - 3.0)
	check(on_top_of("k4_loft"), "he stands on the loft's last board")
	check_eq(hand().get("phase"), HandScript.Phase.IDLE, "the hand has not moved while he stands there")
	var cup_curl: float = float(def.call("pose", "cup").finger_deg.x) * float(def.finger_curl_scale[1])
	var catch_curl: float = float(def.call("pose", "catch").finger_deg.x) * float(def.finger_curl_scale[1])
	Input.action_press("move_right")
	var falling: bool = false
	var last_speed: float = 0.0
	var speed_ok: bool = true
	var worst: String = ""
	var no_lock_before: bool = true
	var cup_frames: int = 0
	var cup_time_before_contact: float = 0.0
	var max_curl_before: float = 0.0
	var palm_up_before: bool = true
	var hand_under_him: bool = true
	var started_with_him_falling: bool = false
	var contact_frame: int = -1
	var feet_gap: float = 999.0
	var gap_text: String = ""
	var frame_no: int = 0
	var shown_frame: int = -1
	var min_dip: float = 0.0
	var curl_at_end_of_enter: float = -1.0
	var dip_end_gap: float = 999.0
	for i: int in 900:
		await tree.physics_frame
		frame_no += 1
		var phase: int = hand().get("phase")
		if phase == HandScript.Phase.CUP:
			cup_frames += 1
			if cup_frames == 1:
				started_with_him_falling = not bool(player.get("grounded")) and float(player.velocity.y) <= 0.0
			if bool(player.get("controlled")) or player.get("held_by") != null:
				no_lock_before = false
			var arm: Node3D = hand().call("arm")
			max_curl_before = maxf(max_curl_before, float(arm.call("curl_deg")))
			if cup_frames * frame > float(def.cup_in_s) + 0.05:
				if absf(float(arm.get("shoulder_deg")) + float(arm.get("elbow_deg")) + float(arm.get("wrist_deg"))) > 5.0:
					palm_up_before = false
				if absf(grip_of_hand().x - player.global_position.x) > 0.5 or absf(grip_of_hand().y - float(hand().call("catch_y"))) > 0.05:
					hand_under_him = false
			cup_time_before_contact = float(hand().get("phase_t"))
		if phase == HandScript.Phase.CUP or (phase == HandScript.Phase.ENTER and contact_frame < 0):
			var below_edge: bool = feet_y() < plat("k4_loft").top - 1.0
			if below_edge and not player.get("grounded"):
				var speed: float = -float(player.velocity.y)
				if not falling:
					falling = true
				elif phase == HandScript.Phase.CUP and speed < last_speed - 0.0001:
					speed_ok = false
					worst = "frame %d: %.3f after %.3f" % [frame_no, speed, last_speed]
				if phase == HandScript.Phase.CUP and speed < 3.0:
					speed_ok = false
					worst = "frame %d: speed only %.3f" % [frame_no, speed]
				last_speed = speed
		if phase == HandScript.Phase.ENTER and contact_frame < 0:
			contact_frame = frame_no
			feet_gap = absf(feet_y() - palm_top())
			gap_text = "feet %.3f, palm top %.3f, centre %.3f, grip %s" % [feet_y(), palm_top(), player.global_position.y, str(grip_of_hand())]
			check(bool(player.get("controlled")) and player.get("held_by") == hand(), "contact: input locks and the hand holds him")
		if contact_frame >= 0 and phase == HandScript.Phase.ENTER:
			min_dip = minf(min_dip, grip_of_hand().y - float(hand().call("catch_y")))
			curl_at_end_of_enter = float((hand().call("arm") as Node3D).call("curl_deg"))
		if contact_frame >= 0 and shown_frame < 0 and hand().call("subtitle_visible"):
			shown_frame = frame_no
		if phase == HandScript.Phase.DONE:
			break
	Input.action_release("move_right")
	await frames(30)
	check(started_with_him_falling, "the hand starts its entry while he is falling through the hole")
	check(falling and cup_frames > 0, "he fell and the hand waited (%d frames)" % cup_frames)
	check(speed_ok, "his downward speed never drops while he falls and is never near zero, up to the fall's cap: " + worst)
	check(no_lock_before, "no input lock and no hold before contact")
	check(cup_frames * frame >= float(def.cup_in_s), "the hand had the whole of its way in before contact: %.2f s of cupping (%.2f s way in)" % [cup_frames * frame, def.cup_in_s])
	check(palm_up_before and hand_under_him, "palm up and under his fall line, in place before contact (the last %s)" % str(grip_of_hand()))
	check(max_curl_before <= cup_curl + 1.0, "the fingers stay slightly curled until contact: %.0f of the cup's %.0f degrees" % [max_curl_before, cup_curl])
	check(contact_frame > 0, "he made contact with the palm")
	check(feet_gap <= 0.2, "at contact his feet are at the palm's top: %.2f m (%s)" % [feet_gap, gap_text])
	check(min_dip < -float(def.dip_m) * 0.8 and min_dip > -float(def.dip_m) * 1.2, "the hand dips with the impact: %.2f m (data %.1f m)" % [min_dip, def.dip_m])
	check(curl_at_end_of_enter >= catch_curl - 5.0 and curl_at_end_of_enter > max_curl_before + 20.0, "the fingers close after contact: %.0f degrees" % curl_at_end_of_enter)
	check(shown_frame > 0 and absf(float(shown_frame - contact_frame) * frame - float(def.line_delay_s)) <= frame * 3.0, "the line comes %.2f s after contact (data %.1f s)" % [float(shown_frame - contact_frame) * frame, def.line_delay_s])
	check_eq(hand().get("phase"), HandScript.Phase.DONE, "the throw and the landing play out as before")
	check(in_the_boss_arena() and on_top_of("arena_counter"), "he lands on the arena's counter: " + describe())
	check(gs.get("manager_throw_played") and player.get("held_by") == null, "played, and he is let go")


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
	check(in_the_boss_arena() and on_top_of("arena_counter"), "back on the arena's counter, not in the loft: " + describe())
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
	await until(func() -> bool: return not arena().get("emerging"), 600) # (a real run: the boss's emerge follows the landing; see its own tests)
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
	check(on_top_of("arena_counter"), "he starts on the counter: " + describe())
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
	# Left: down the steps and jumping against the cabinet. Right: over the pan and against the refrigerator.
	for side: Array in [["move_left", left.right], ["move_right", right.left]]:
		Input.action_press(side[0])
		for i: int in 8:
			Input.action_press("jump")
			await frames(26)
			Input.action_release("jump")
			await frames(30)
		Input.action_release(side[0])
		await frames(10)
		check(player.global_position.x > lane.left - 0.5 and player.global_position.x < lane.right + 0.5, "the wall stops him (%s): x %.2f in %.1f..%.1f" % [side[0], player.global_position.x, lane.left, lane.right])
		check(feet_y() < left.top - 3.0 and feet_y() < right.top - 3.0, "no jump climbs it (feet %.1f m over the floor, the walls %.1f and %.1f m)" % [feet_y() - lane.top, left.top - lane.top, right.top - lane.top])


# --- The fight set ----------------------------------------------------------------------------------------------

func test_from_the_counter_he_climbs_the_pan_rim_and_the_shelf_pushes_the_tin_onto_the_spare_burner_walks_back_to_the_counter_and_pushes_the_lid() -> void:
	await open_at(START_ID)
	check(on_top_of("arena_counter") and gs.get("debug_only_start"), "he starts on the counter (a debug-only start): " + describe())
	check_eq(gs.get("session_respawn_id"), "arena_respawn", "standing on the counter moved the session respawn")
	check(cooking().pan_lit and cooking().spare_lit, "both burners glow")
	check(await hop_route(["arena_pan_wall_l"], 1800, 0.1), "onto the pan's near rim: " + describe())
	check(absf(feet_y() - plat("arena_pan_wall_l").top) < 0.15, "standing on the rim")
	Input.action_press("move_right")
	check(await until(func() -> bool: return on_top_of("arena_pan_base"), 240), "walking on he drops into the pan and stands on its base: " + describe())
	Input.action_release("move_right")
	check(await hop_route(["arena_pan_wall_r"], 1800, 0.1), "out onto the far rim: " + describe())
	check(await hop_route(["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4", "arena_shelf"], 1800, 0.1), "up the four steps onto the shelf's top: " + describe())
	check(absf(feet_y() - plat("arena_shelf").top) < 0.15, "on the shelf, 35 cm over the range top")
	check_eq(hearts(), 14, "no damage on the way")
	# The tin: pushed off, it falls on the spare burner, sets burner_blocked once and the burner's glow goes out.
	var tin: HeavyObjectScript = heavy("arena_tin")
	var burner: LayoutGeometryScript.Placed = plat("arena_burner_spare")
	var landings: Array[int] = [0]
	tin.landed.connect(func(_pinned: Node3D) -> void: landings[0] += 1)
	check(not gs.call("has_flag", "burner_blocked") and cooking().spare_lit, "no burner_blocked yet, the spare burner glows")
	check(await walk_to(tin.global_position.x - 1.0, 0.3), "he walks along the shelf to the tin: " + describe())
	check(tin.in_range_of(player.global_position), "in reach of it")
	await tap("special")
	check(await until(func() -> bool: return tin.phase == HeavyObjectScript.Phase.SPENT, 240), "the tin falls")
	check(absf(tin.global_position.y - burner.top) < 0.05 and tin.global_position.x > burner.left and tin.global_position.x < burner.right, "it lies on arena_burner_spare (y %.2f, the burner's top %.2f)" % [tin.global_position.y, burner.top])
	check(gs.call("has_flag", "burner_blocked"), "burner_blocked is set")
	check_eq(landings[0], 1, "once")
	check(not cooking().spare_lit and cooking().pan_lit, "the spare burner's glow is out, the pan's burns on")
	await tap("special")
	await frames(30)
	check_eq(landings[0], 1, "a second push cannot happen")
	check(gs.call("has_flag", "burner_blocked") and not cooking().spare_lit, "the flag stays set and the glow stays out")
	# Back: left off the shelf, over the pan (rims are a hop), along the range to the counter. There is no floor below it.
	check(await climb_route(["arena_pan_wall_r", "arena_pan_wall_l", "arena_counter"], 3000, true), "he walks back to the counter: " + describe())
	check(on_top_of("arena_counter") and absf(feet_y() - plat("arena_counter").top) < 0.15, "standing on the counter")
	# The lid.
	var lid: HeavyObjectScript = heavy("arena_lid")
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	check(absf(lid.global_position.y - counter.top) < 0.05, "the lid lies on the counter")
	check(absf(lid.size_m.x - 62.0 * 0.1745) < 0.05, "62 cm across: %.2f m" % lid.size_m.x)
	check(await walk_to(lid.global_position.x + lid.size_m.x * 0.5 + 0.5, 0.4), "he walks up to its right side (it is solid, he cannot walk into it): " + describe())
	check(lid.in_range_of(player.global_position), "in reach")
	gs.call("add_sodium", 2) # (task 3d-3b set-up: the special beside the lid now costs 2 나트륨 and, with the boss up, stuns it: the lid leaves and comes back)
	await tap("special")
	check(await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.SPENT, 120), "the lid is pushed")
	await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.READY and lid.is_solid(), 700) # (3d-3b: it comes back from the boss after the stun)
	await frames(10)
	check(absf(lid.global_position.y - counter.top) < 0.05, "it stays on the counter")
	check(lid.is_solid() or lid.holding != null, "a solid prop (or carrying what it pinned)")
	check_eq(hearts(), 14, "unhurt from start to end")


func test_a_death_in_the_arena_puts_him_on_the_counter_and_resets_the_tin_the_lid_the_flag_and_the_spare_burners_glow() -> void:
	await open_at(START_ID)
	var respawn_at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint("arena_respawn"))
	check_eq(gs.get("session_respawn_id"), "arena_respawn", "the session respawn is the arena's")
	var lid: HeavyObjectScript = heavy("arena_lid")
	var lid_home: float = lid.global_position.x
	check(await walk_to(lid.global_position.x - lid.size_m.x * 0.5 - 0.5, 0.4), "he walks to the lid: " + describe())
	gs.call("add_sodium", 2) # (task 3d-3b set-up: the special beside the lid now costs 2 나트륨 and, with the boss up, stuns it: the lid leaves and comes back)
	await tap("special")
	check(await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.SPENT, 120), "the lid is pushed")
	check(await climb_to_shelf(), "up on the shelf: " + describe())
	var tin: HeavyObjectScript = heavy("arena_tin")
	var tin_home: Vector3 = Vector3(tin.global_position.x, plat("arena_shelf").top, 0.0)
	check(await walk_to(tin.global_position.x - 1.0, 0.3), "to the tin")
	await tap("special")
	check(await until(func() -> bool: return tin.phase == HeavyObjectScript.Phase.SPENT, 240), "the tin falls")
	check(gs.call("has_flag", "burner_blocked") and not cooking().spare_lit, "burner_blocked is set and the spare burner's glow is out")
	await die_and_come_back()
	check(absf(player.global_position.x - respawn_at.x) < 1.5, "he is back at the arena point (x %.2f, the point %.2f): %s" % [player.global_position.x, respawn_at.x, describe()])
	check(on_top_of("arena_counter"), "on the counter, not the arena floor and not the 찜기's desk: " + describe())
	check(not gs.call("has_flag", "burner_blocked"), "burner_blocked is cleared")
	check(cooking().spare_lit and cooking().pan_lit, "and the spare burner glows again")
	var tin_now: HeavyObjectScript = heavy("arena_tin")
	check(tin_now.phase == HeavyObjectScript.Phase.READY and not tin_now.used and not tin_now.is_solid(), "the tin is ready again")
	check(absf(tin_now.global_position.x - tin_home.x) < 0.05 and absf(tin_now.global_position.y - tin_home.y) < 0.05, "back on the shelf (%.2f, %.2f)" % [tin_now.global_position.x, tin_now.global_position.y])
	var lid_now: HeavyObjectScript = heavy("arena_lid")
	check(lid_now.phase == HeavyObjectScript.Phase.READY and lid_now.is_solid() and absf(lid_now.global_position.x - lid_home) < 0.05, "the lid is back in place (solid, ready: task 3d-2b)")
	check(gs.get("session_respawn_id") == "arena_respawn" and not hand_played_again(), "the arena point is still his respawn point and the catch does not play again")


func hand_played_again() -> bool:
	return hand() != null and hand().get("phase") != HandScript.Phase.IDLE


# --- The boss's emerge and the post-defeat trigger (task 3c-iii-b2b-2) ------------------------------------------------

func arena() -> Node:
	return tree.get_first_node_in_group("kitchen_arena")


## Records every cutscene id the arena asks for.
func record_requests(node: Node) -> Array[String]:
	var asked: Array[String] = []
	node.connect("cutscene_requested", func(id: String) -> void: asked.append(id))
	return asked


## Real input: he walks right, jumping whenever he is stopped, until x is at least `to` (or something locks him: the spill's trigger).
func walk_right_hopping(to: float, max_frames: int = 900) -> bool:
	var last_x: float = player.global_position.x
	var still: int = 0
	var jumped: int = -100
	Input.action_press("move_right")
	for i: int in max_frames:
		await tree.physics_frame
		if player.global_position.x >= to or player.get("controlled"):
			Input.action_release("move_right")
			Input.action_release("jump")
			return true
		still = still + 1 if absf(player.global_position.x - last_x) < 0.01 else 0
		last_x = player.global_position.x
		if i - jumped == 26:
			Input.action_release("jump")
		if still > 6 and player.get("grounded") and i - jumped > 30:
			Input.action_press("jump")
			jumped = i
	Input.action_release("move_right")
	Input.action_release("jump")
	return false


## Holds every button for `n` frames; returns how far he moved (x) meanwhile.
func press_everything(n: int) -> float:
	var x0: float = player.global_position.x
	for action: String in ["move_left", "jump", "special", "roll", "sauce_attack", "look_down"]:
		Input.action_press(action)
	await frames(n)
	for action: String in ["move_left", "jump", "special", "roll", "sauce_attack", "look_down"]:
		Input.action_release(action)
	return player.global_position.x - x0


## From the range's start: onto the pan's near rim, then pushing right against the stand-in. Returns how far past the rim's inner edge his centre got (<= 0.05 = blocked).
func push_against_the_pan() -> float:
	await put_on("arena_stove", 2.2) # (past the water cup of task 3d-3a: it stands 0.2 to 1.5 m along the range)
	if not await hop_route(["arena_pan_wall_l"], 1800, 0.1):
		return INF
	Input.action_press("move_right")
	await frames(90)
	Input.action_release("move_right")
	return player.global_position.x - plat("arena_pan_wall_l").right


## The real run to the end of the throw: the emerge starts at the landing. Returns the arena node (null if he was not caught).
func throw_him_into_the_arena() -> Node:
	await open_at(PREBOSS_START, true)
	quiet_the_loft()
	if not await walk_into_the_hole():
		return null
	if not await until_phase(HandScript.Phase.DONE, 1500):
		return null
	return arena()


func test_after_the_landing_the_boss_emerges_once_input_is_ignored_then_returns_and_the_stand_in_stays_in_the_pan_solid() -> void:
	await open_at(PREBOSS_START, true)
	quiet_the_loft()
	check(not gs.get("debug_only_start"), "a real run, not a debug start")
	var node: Node = arena()
	check(node != null and node.get("def").boss != null and not node.get("emerging") and node.call("boss") == null, "the arena is out and nothing has risen yet")
	var asked: Array[String] = record_requests(node)
	check(await walk_into_the_hole(), "caught: " + describe())
	check(await until(func() -> bool: return node.get("emerging"), 1500), "the emerge starts: " + describe())
	var lane: LayoutGeometryScript.Placed = plat("boss_floor")
	check(hand().get("phase") == HandScript.Phase.DONE and player.global_position.x > lane.left and player.global_position.x < lane.right and absf(feet_y() - plat("arena_counter").top) < 0.2, "right after the landing, on the arena's counter: " + describe())
	check_eq(asked, ["boss_emerge"] as Array[String], "the cutscene id 'boss_emerge' is asked for, once")
	check(player.get("controlled") and player.get("held_by") == null, "his input is locked (not by the hand)")
	check_eq(node.call("label_text"), "[boss emerge cutscene]", "the English placeholder label shows")
	var boss: Node3D = node.call("boss")
	check(boss != null and boss.get("rise") < 0.05, "the stand-in is there and has not risen")
	check(map.get("camera_focus") == boss.call("focus"), "the camera holds on it")
	var frames_run: int = 0
	var x0: float = player.global_position.x
	var feet0: float = feet_y()
	# The heave: the sauce's bubbles run faster than the clock, then the mass rises.
	var moved: float = await press_everything(90)
	frames_run += 90
	check(absf(moved) < 0.02 and absf(feet_y() - feet0) < 0.02, "every button held: he does not move (%.3f m)" % moved)
	check(node.call("cooking").agitation > 0.99, "the sauce is at full heave")
	check(node.call("cooking").bubble_clock_s > node.call("cooking").clock_s + 0.5, "and bubbles faster than usual")
	check(boss.get("rise") > 0.0 and boss.get("rise") < 1.0, "the mass is rising (%.2f)" % boss.get("rise"))
	var rise_seen: float = boss.get("rise")
	await frames(30)
	frames_run += 30
	check(boss.get("rise") > rise_seen, "and still rising")
	check(await until(func() -> bool: return not node.get("emerging"), 600), "the emerge ends")
	var total: float = float(node.get("def").boss.emerge_cutscene.duration_s)
	check(absf(float(node.get("emerge_t")) - total) < 0.05, "after %.2f s (the data's %.1f s)" % [node.get("emerge_t"), total])
	check_eq(asked, ["boss_emerge"] as Array[String], "still asked for once")
	check(not player.get("controlled") and map.get("camera_focus") == null and node.call("label_text") == "", "input is back, the camera is his again, the label is gone")
	check(boss.get("rise") == 1.0 and node.call("cooking").agitation == 0.0, "the stand-in is up, the sauce is calm")
	check(gs.get("boss_emerge_played") and gs.get("manager_throw_played"), "played this session")
	x0 = player.global_position.x
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x > x0 + 0.5, "he walks again")
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	check(boss.call("centre_x") > wall_l.right and boss.call("centre_x") < wall_r.left, "the stand-in is in the pan")
	check(boss.call("solid").collision_layer == 1, "and solid")
	var past: float = await push_against_the_pan()
	check(past <= 0.05, "he cannot walk into the pan: pushing right on the rim he got %.2f m past its edge: %s" % [past, describe()])
	check(absf(feet_y() - wall_l.top) < 0.15, "he stands on the rim")
	check_eq(hearts(), 14, "unhurt: it does nothing")
	await frames(120)
	check_eq(asked, ["boss_emerge"] as Array[String], "and it never plays again")


func test_a_death_after_the_emerge_keeps_the_stand_in_in_the_pan_and_never_plays_it_again() -> void:
	var node: Node = await throw_him_into_the_arena()
	check(node != null, "thrown into the arena")
	if node == null:
		return
	check(await until(func() -> bool: return not node.get("emerging"), 600), "the first emerge ends")
	await die_and_come_back()
	var again: Node = arena()
	check(again != node, "the arena was built anew")
	var asked: Array[String] = record_requests(again)
	await frames(120)
	check(not again.get("emerging") and asked.is_empty(), "no replay after the death")
	check(not player.get("controlled") and on_top_of("arena_counter"), "he is free on the counter: " + describe())
	var boss: Node3D = again.call("boss")
	check(boss != null and boss.get("rise") == 1.0 and boss.call("solid").collision_layer == 1, "the stand-in is still in the pan, whole and solid")
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	check(player.global_position.x > x0 + 0.3, "his input works at once")
	var past: float = await push_against_the_pan()
	check(past <= 0.05, "and it still blocks the pan (%.2f m)" % past)
	check(hand().get("phase") == HandScript.Phase.IDLE, "no second catch")


func test_a_death_during_the_emerge_still_leaves_the_stand_in_and_does_not_replay_it() -> void:
	var node: Node = await throw_him_into_the_arena()
	check(node != null and await until(func() -> bool: return node.get("emerging"), 60), "the emerge is running")
	await frames(40)
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he died in the middle of it")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 240), "and came back")
	await frames(30)
	var again: Node = arena()
	var asked: Array[String] = record_requests(again)
	await frames(60)
	check(not again.get("emerging") and asked.is_empty() and not player.get("controlled"), "no replay, input free: " + describe())
	check(again.call("boss") != null and again.call("boss").get("rise") == 1.0, "the stand-in is in the pan, risen")
	check(map.get("camera_focus") == null, "the camera is his")


func test_a_debug_start_in_the_arena_does_not_play_the_emerge_but_play_emerge_plays_it_once() -> void:
	await open_at(START_ID)
	var node: Node = arena()
	await frames(120)
	check(not node.get("emerging") and node.call("boss") == null and not gs.get("boss_emerge_played"), "a debug start: nothing emerges")
	check(not player.get("controlled"), "and he is free")
	var asked: Array[String] = record_requests(node)
	gs.set("debug_play_emerge", true) # what --play-emerge sets
	check(await until(func() -> bool: return node.get("emerging"), 60), "--play-emerge: it plays")
	var moved: float = await press_everything(60)
	check(absf(moved) < 0.02 and player.get("controlled"), "input is ignored during it")
	check(await until(func() -> bool: return not node.get("emerging"), 600), "it ends")
	check_eq(asked, ["boss_emerge"] as Array[String], "once")
	check(not player.get("controlled") and node.call("boss").get("rise") == 1.0 and not gs.get("debug_play_emerge"), "input back, the stand-in up, the request used")
	await die_and_come_back()
	var again: Node = arena()
	var asked_again: Array[String] = record_requests(again)
	await frames(90)
	check(asked_again.is_empty() and again.call("boss") != null, "a death neither replays it nor removes it")


func test_with_the_boss_beaten_a_crust_and_loose_rice_cakes_replace_the_stand_in_and_walking_into_the_spill_asks_for_the_delivery_once_then_the_card_then_the_boot_scene() -> void:
	await open_at(START_ID, false, true)
	check(gs.get("boss_defeated"), "the boss is beaten (what --boss-defeated sets)")
	var node: Node = arena()
	check(node.call("boss") == null, "no stand-in")
	var defeated: Node = node.call("defeated")
	check(defeated.call("showing") and defeated.call("crust").size() == 7 and defeated.call("spill").size() == 16, "the cracked crust and the spilled rice cakes show")
	var zone: Rect2 = defeated.call("zone")
	var left_for: Array[String] = []
	node.set("leave", func(path: String) -> void: left_for.append(path))
	var asked: Array[String] = record_requests(node)
	check(await cross_the_lid(0.4), "he hops over the lid (solid since task 3d-2b) and lands 0.4 m past it: " + describe())
	check(await walk_right_hopping(zone.position.x - 0.6), "he walks right up to the spill: " + describe())
	await frames(20)
	check(asked.is_empty() and not player.get("controlled"), "outside the zone nothing happens: x %.2f zone %.2f..%.2f asked %s" % [player.global_position.x, zone.position.x, zone.end.x, str(asked)])
	check(await walk_right_hopping(zone.position.x + 0.4), "and into it: " + describe())
	await frames(2)
	check_eq(asked, ["delivery"] as Array[String], "cutscene_requested('delivery') once")
	check(player.get("controlled"), "his input is locked")
	var x_in: float = player.global_position.x
	var moved: float = await press_everything(30)
	check(absf(moved) < 0.02, "buttons do nothing now (%.3f m)" % moved)
	var card: Node = node.call("card")
	check(card != null, "the card is coming")
	check(await until(func() -> bool: return card.get("phase") == 1, 120), "the screen has faded to black")
	check(card.call("alpha") == 1.0 and card.call("card_visible") and card.call("card_text") == "[delivery cutscene]", "the English card shows")
	var shown: int = 0
	while left_for.is_empty() and shown < 400:
		await tree.physics_frame
		shown += 1
	check(shown >= 176 and shown <= 186, "it stays 3 s: %d frames" % shown)
	check_eq(left_for.size(), 1, "then it leaves, once")
	check_eq(left_for[0], String(ProjectSettings.get_setting("application/run/main_scene")), "for the scene the game boots into (there is no title screen yet)")
	await frames(240)
	check_eq(asked, ["delivery"] as Array[String], "and the zone never fires again")
	check_eq(left_for.size(), 1, "nor does the card repeat")
	check(absf(player.global_position.x - x_in) < 0.05, "he did not move in all that time")


func test_without_the_boss_beaten_the_spill_zone_does_nothing() -> void:
	await open_at(START_ID)
	check(not gs.get("boss_defeated"), "the boss lives")
	var node: Node = arena()
	var defeated: Node = node.call("defeated")
	check(not defeated.call("showing") and not defeated.call("armed"), "no crust, no spill, and the zone is not armed")
	var asked: Array[String] = record_requests(node)
	var zone: Rect2 = defeated.call("zone")
	check(await walk_right_hopping(zone.position.x + 0.8), "he walks into the spill's place: " + describe())
	await frames(120)
	check(player.global_position.x >= zone.position.x, "and stands in it")
	check(asked.is_empty() and not player.get("controlled") and node.call("card") == null, "nothing is asked for, he is not locked, no card")
	check_eq(hearts(), 14, "unhurt")
	var x0: float = player.global_position.x
	Input.action_press("move_left")
	await frames(20)
	Input.action_release("move_left")
	check(player.global_position.x < x0 - 0.3, "and he walks back")


# --- The lid on the boss and rolling through it (task 3c-iii-b2b-3) -------------------------------------------------

## The boss's stand-in is risen in the pan (the emerge has played): a debug start on the counter.
func open_risen() -> void:
	await open_at(START_ID, false, false, true)


func inside_node() -> Node:
	var node: Node = arena()
	return node.call("inside") if node != null else null


func is_inside() -> bool:
	var node: Node = inside_node()
	return node != null and bool(node.get("inside"))


## Real input: on the range's top beside the pan (left: before the near rim; right: past the far rim), then onto the rim by hopping.
func stand_on_rim(left: bool) -> bool:
	if left:
		await put_on("arena_stove", 2.2) # (past the water cup of task 3d-3a: it stands 0.2 to 1.5 m along the range)
		return await hop_route(["arena_pan_wall_l"], 1800, 0.1)
	await put_on("arena_stove", 14.5)
	return await climb_route(["arena_pan_wall_r"], 1800, true)


## Real input: a roll toward the mass (the move key held, the roll button tapped).
func roll_toward(dir: float) -> void:
	var key: String = "move_right" if dir > 0.0 else "move_left"
	Input.action_press(key)
	await tap("roll")
	Input.action_release(key)


func test_with_play_emerge_the_lid_starts_on_the_pan_ends_on_the_counter_after_the_emerge_and_can_then_be_pushed() -> void:
	await open_at(START_ID, false, false, false, true)
	var node: Node = arena()
	var lid: HeavyObjectScript = heavy("arena_lid")
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	var pan_x: float = (wall_l.left + wall_r.right) * 0.5
	check(node.get("emerging") or lid.is_solid(), "the emerge is on its way: " + describe())
	check(lid.is_solid() and lid.phase == HeavyObjectScript.Phase.SPENT, "the lid is solid (a cover, not a thing to push)")
	check(absf(lid.global_position.x - pan_x) < 0.02 and absf(lid.global_position.y - maxf(wall_l.top, wall_r.top)) < 0.02, "and rests on the pan's walls, centred (x %.2f of %.2f, y %.2f)" % [lid.global_position.x, pan_x, lid.global_position.y])
	check(lid.size_m.x >= wall_r.right - wall_l.left, "wide enough to cover the pan")
	var home_x: float = counter.left + 10.4
	check(await until(func() -> bool: return not lid.is_solid() and lid.global_position.x < pan_x - 0.5, 400), "the rising mass pushes it off: " + describe())
	check(lid.global_position.y > maxf(wall_l.top, wall_r.top) - 0.05, "up and over the rim, not through it (y %.2f)" % lid.global_position.y)
	check(await until(func() -> bool: return not node.get("emerging"), 600), "the emerge ends")
	check(lid.phase == HeavyObjectScript.Phase.READY and lid.is_solid(), "the lid is an ordinary heavy object again, and solid from the moment it lies there (task 3d-2b)")
	check(absf(lid.global_position.x - home_x) < 0.05 and absf(lid.global_position.y - counter.top) < 0.02, "on the counter, %.1f m from its left end (x %.2f of %.2f)" % [lid.global_position.x - counter.left, lid.global_position.x, home_x])
	check(lid.global_position.x + lid.size_m.x * 0.5 < wall_l.left, "left of the pan (%.2f m clear)" % (wall_l.left - lid.global_position.x - lid.size_m.x * 0.5))
	var zone: Rect2 = node.call("defeated").call("zone")
	check(lid.global_position.x + lid.size_m.x * 0.5 < zone.position.x, "and clear of the spill zone (%.2f m before it)" % (zone.position.x - lid.global_position.x - lid.size_m.x * 0.5))
	check(not player.get("controlled"), "he is free: " + describe())
	# And it can be pushed.
	check(await walk_to(lid.global_position.x - lid.size_m.x * 0.5 - 0.5, 0.4), "he walks to it: " + describe())
	check(lid.in_range_of(player.global_position), "in reach")
	gs.call("add_sodium", 2) # (task 3d-3b set-up: the special beside the lid now costs 2 나트륨 and, with the boss up, stuns it: the lid leaves and comes back)
	await tap("special")
	check(await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.SPENT, 120), "the lid is pushed")
	await until(func() -> bool: return lid.phase == HeavyObjectScript.Phase.READY and lid.is_solid(), 700) # (3d-3b: it comes back from the boss after the stun)
	await frames(10)
	check(absf(lid.global_position.y - counter.top) < 0.05 and (lid.is_solid() or lid.holding != null), "it lands where it lies, on the counter, solid")
	check_eq(hearts(), 14, "unhurt")


func test_a_debug_start_without_the_emerge_starts_the_lid_on_the_counter_and_a_death_keeps_it_there() -> void:
	await open_at(START_ID)
	var lid: HeavyObjectScript = heavy("arena_lid")
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var home_x: float = counter.left + 10.4
	check(not arena().get("emerging") and lid.is_solid() and lid.phase == HeavyObjectScript.Phase.READY, "no emerge, the lid is an ordinary object, solid at rest (task 3d-2b)")
	check(absf(lid.global_position.x - home_x) < 0.05 and absf(lid.global_position.y - counter.top) < 0.02, "it lies on the counter at its after-emerge spot (x %.2f of %.2f)" % [lid.global_position.x, home_x])
	check(lid.global_position.x + lid.size_m.x * 0.5 < wall_l.left, "left of the pan")
	await die_and_come_back()
	var again: HeavyObjectScript = heavy("arena_lid")
	check(again.phase == HeavyObjectScript.Phase.READY and again.is_solid() and absf(again.global_position.x - home_x) < 0.05, "a death keeps it there")


func test_after_a_real_runs_emerge_the_lid_is_on_the_pan_at_the_start_and_on_the_counter_after_a_death() -> void:
	var node: Node = await throw_him_into_the_arena()
	check(node != null and await until(func() -> bool: return node.get("emerging"), 60), "the emerge starts at the landing")
	var lid: HeavyObjectScript = heavy("arena_lid")
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	check(lid.is_solid() and absf(lid.global_position.x - (wall_l.left + wall_r.right) * 0.5) < 0.02, "the lid covers the pan as the boss rises")
	check(await until(func() -> bool: return not node.get("emerging"), 600), "the emerge ends")
	var home_x: float = plat("arena_counter").left + 10.4
	check(absf(lid.global_position.x - home_x) < 0.05 and lid.is_solid() and lid.phase == HeavyObjectScript.Phase.READY, "the lid lies on the counter, solid")
	await die_and_come_back()
	var again: HeavyObjectScript = heavy("arena_lid")
	check(absf(again.global_position.x - home_x) < 0.05 and again.is_solid() and again.phase == HeavyObjectScript.Phase.READY, "after a death it is still there, not on the pan, solid and ready (x %.2f)" % again.global_position.x)


func test_rolling_into_the_stand_in_from_the_left_takes_him_inside_untouchable_and_rolling_out_to_the_right_lands_him_on_the_range_side() -> void:
	await open_risen()
	var node: Node = arena()
	var boss: Node3D = node.call("boss")
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	var step_one: LayoutGeometryScript.Placed = plat("arena_shelf_step_1")
	check(boss != null and boss.get("rise") == 1.0 and inside_node() != null and not is_inside(), "the stand-in stands risen, nobody inside")
	check(await stand_on_rim(true), "he stands on the near rim: " + describe())
	check(not is_inside(), "walking onto the rim does not take him in")
	await roll_toward(1.0)
	check(await until(is_inside, 60), "a roll into the mass takes him inside: " + describe())
	check(not player.visible, "he is hidden")
	check(player.get("controlled") and player.get("held_by") == inside_node(), "held by it")
	check(map.get("camera_focus") == boss.call("focus"), "the camera stays on the pan")
	check(absf(player.global_position.x - boss.call("centre_x")) < 0.05, "he is in the pan (x %.2f of %.2f)" % [player.global_position.x, boss.call("centre_x")])
	# Nothing hurts him.
	check(not player.call("hurt", 2, player.global_position.x + 1.0) and not player.call("burn", 1) and not player.call("smoosh", 2, 1.0), "hurt, burn and smoosh are refused")
	check_eq(hearts(), 14, "no damage")
	# Every button but the roll does nothing.
	var at: Vector3 = player.global_position
	for action: String in ["move_left", "special", "sauce_attack", "look_down", "look_up"]:
		Input.action_press(action) # (jump is a hop inside since task 3d-1: its own test)
	await frames(60)
	for action: String in ["move_left", "special", "sauce_attack", "look_down", "look_up"]:
		Input.action_release(action)
	check(player.global_position.distance_to(at) < 0.01 and is_inside() and not player.visible, "buttons do nothing (still inside, still hidden)")
	check_eq(hearts(), 14, "still unhurt")
	# The roll again, the stick right: out on the right, on the range's top.
	Input.action_press("move_right")
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "the roll button takes him out")
	Input.action_release("move_right")
	check(player.visible and player.get("held_by") == null and not player.get("controlled"), "visible, free")
	check(map.get("camera_focus") == null, "the camera is his again")
	check(await until(func() -> bool: return on_top_of("arena_stove") and state() != "roll", 90), "he lands on the range's top: " + describe())
	check(player.global_position.x > wall_r.right and player.global_position.x < step_one.left, "right of the pan, clear of the mass (x %.2f, the pan ends %.2f)" % [player.global_position.x, wall_r.right])
	check(player.global_position.x - wall_r.right > 0.3, "%.2f m from the pan" % (player.global_position.x - wall_r.right))
	check_eq(hearts(), 14, "unhurt from start to end")
	# It does nothing to enter again by walking: the way back is a roll from the far rim.
	check(not is_inside() and wall_l.left < player.global_position.x, "(and he is not inside)")


func test_rolling_in_from_the_right_and_out_with_no_direction_puts_him_back_on_the_right_and_a_stick_to_the_left_sends_him_left() -> void:
	await open_risen()
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	check(await stand_on_rim(false), "he stands on the far rim: " + describe())
	await roll_toward(-1.0)
	check(await until(is_inside, 60), "a roll into the mass from the right takes him inside: " + describe())
	check_eq(inside_node().get("side"), 1.0, "he came in from the right")
	await frames(20)
	await tap("roll") # no direction
	check(await until(func() -> bool: return not is_inside(), 30), "the roll button takes him out")
	check(await until(func() -> bool: return on_top_of("arena_stove") and state() != "roll", 90), "on the range's top: " + describe())
	check(player.global_position.x > wall_r.right, "neutral: back on the side he came from, the right (x %.2f, the pan ends %.2f)" % [player.global_position.x, wall_r.right])
	# Again: in from the right, out with the stick to the LEFT: on the left of the pan. (Task 3d-2c: the mouth is clenched for 4 s after he comes out, so he waits for it to open first.)
	check(await until(func() -> bool: return not fight_node().call("is_clenched"), 300), "the clench is over")
	check(await climb_route(["arena_pan_wall_r"], 1800, true), "back onto the far rim")
	await roll_toward(-1.0)
	check(await until(is_inside, 60), "inside again")
	await frames(10)
	Input.action_press("move_left")
	await tap("roll")
	Input.action_release("move_left")
	check(await until(func() -> bool: return not is_inside(), 30), "out again")
	check(await until(func() -> bool: return (on_top_of("arena_stove") or on_top_of("arena_counter")) and state() != "roll", 90), "on the range's top or the counter (he rolls on to the left): " + describe())
	check(player.global_position.x < wall_l.left, "the stick to the left: out on the left of the pan (x %.2f, the pan starts %.2f)" % [player.global_position.x, wall_l.left])
	check_eq(hearts(), 14, "unhurt")


func test_walking_or_a_roll_not_from_a_rim_into_the_stand_in_does_not_take_him_in() -> void:
	await open_risen()
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	var past: float = await push_against_the_pan()
	check(past <= 0.05 and not is_inside() and player.visible, "walking into the mass from the rim only blocks (%.2f m past the edge)" % past)
	check(player.get("held_by") == null and not player.get("controlled"), "he is free")
	# A roll along the range's top into the pan's wall (not from a rim): the wall stops him.
	await put_on("arena_stove", 2.2) # (past the water cup of task 3d-3a: it stands 0.2 to 1.5 m along the range)
	await roll_toward(1.0)
	await frames(60)
	check(not is_inside() and player.visible and player.global_position.x < wall_l.left, "a roll from the range's top is stopped by the pan's wall, nobody inside (x %.2f, the wall %.2f)" % [player.global_position.x, wall_l.left])
	# A roll away from the mass on the rim does nothing either.
	check(await hop_route(["arena_pan_wall_l"], 1800, 0.1), "back on the rim: " + describe())
	await roll_toward(-1.0)
	await frames(30)
	check(not is_inside(), "a roll away from it is nothing")
	# No second way: the shelf is not a walk from here.
	check_eq(hearts(), 14, "unhurt")


func test_rolling_through_the_boss_is_the_only_way_to_the_shelf_and_the_tin_falls_on_the_spare_burner_once() -> void:
	await open_risen()
	var shelf: LayoutGeometryScript.Placed = plat("arena_shelf")
	var burner: LayoutGeometryScript.Placed = plat("arena_burner_spare")
	var wall_r: LayoutGeometryScript.Placed = plat("arena_pan_wall_r")
	# Walking does not get him past the pan.
	var past: float = await push_against_the_pan()
	check(past <= 0.05, "walking on from the near rim is blocked: %.2f m" % past)
	check(not on_top_of("arena_shelf") and player.global_position.x < wall_r.left, "he is on this side of the boss (x %.2f)" % player.global_position.x)
	# A roll through: in from the left rim, out to the right.
	await roll_toward(1.0)
	check(await until(is_inside, 60), "a roll takes him in: " + describe())
	await frames(15)
	Input.action_press("move_right")
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "and out")
	Input.action_release("move_right")
	check(await until(func() -> bool: return on_top_of("arena_stove") and state() != "roll", 90), "on the range's top, right of the pan: " + describe())
	check(player.global_position.x > wall_r.right, "past the boss (x %.2f)" % player.global_position.x)
	check(await hop_route(["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4", "arena_shelf"], 1800, 0.1), "up the shelf's steps onto the shelf: " + describe())
	check(absf(feet_y() - shelf.top) < 0.15, "on the shelf")
	var tin: HeavyObjectScript = heavy("arena_tin")
	var landings: Array[int] = [0]
	tin.landed.connect(func(_pinned: Node3D) -> void: landings[0] += 1)
	check(not gs.call("has_flag", "burner_blocked") and cooking().spare_lit, "no burner_blocked yet")
	check(await walk_to(tin.global_position.x - 1.0, 0.3), "he walks to the tin: " + describe())
	await tap("special")
	check(await until(func() -> bool: return tin.phase == HeavyObjectScript.Phase.SPENT, 240), "the tin falls")
	check(tin.global_position.x > burner.left and tin.global_position.x < burner.right and absf(tin.global_position.y - burner.top) < 0.05, "it lies on the spare burner")
	check(gs.call("has_flag", "burner_blocked") and not cooking().spare_lit, "burner_blocked is set, the glow is out")
	check_eq(landings[0], 1, "once")
	await tap("special")
	await frames(30)
	check_eq(landings[0], 1, "and not twice")
	check_eq(hearts(), 14, "unhurt")


func test_an_arena_death_while_inside_respawns_him_on_the_counter_not_inside() -> void:
	await open_risen()
	var respawn_at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint("arena_respawn"))
	check(await stand_on_rim(true), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	var first: Node = arena()
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 30), "he dies inside")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 300), "and comes back: " + describe())
	await frames(30)
	var again: Node = arena()
	check(again != first, "the arena was built anew")
	check(player.visible and player.get("held_by") == null and not player.get("controlled"), "visible, free, not held")
	check(on_top_of("arena_counter") and absf(player.global_position.x - respawn_at.x) < 1.5, "on the counter at the arena's point, not inside (x %.2f, the point %.2f): %s" % [player.global_position.x, respawn_at.x, describe()])
	check(not is_inside() and inside_node() != null, "the new life's stand-in has nobody inside")
	check(map.get("camera_focus") == null, "the camera is his")
	# He can go in again from the new life.
	check(await stand_on_rim(true), "back on the rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "and can roll through again")


# --- The boss's core: the teeth, the eyes, being absorbed, the defeat (task 3d-1) ---------------------------------------------

func fight_node() -> Node:
	var node: Node = arena()
	return node.call("fight") if node != null else null


func teeth_left() -> int:
	var node: Node = fight_node()
	return int(node.get("teeth")) if node != null else -1


## Real input: from the counter onto the pan's near (left) rim, hopping.
func on_near_rim() -> bool:
	return await hop_route(["arena_pan_wall_l"], 1800, 0.1)


## Real input: the jump button tapped, then (after `wait` frames) the roll button: a hop, and the roll in the air.
func hop_and_air_roll(wait: int = 8) -> void:
	await tap("jump")
	await frames(wait)
	await tap("roll")


func loose_count() -> int:
	return (fight_node().call("loose_teeth") as Array).size() if fight_node() != null else -1


func yolk_dx() -> Array[float]:
	var out: Array[float] = []
	for offset: Vector2 in arena().call("boss").call("yolk_offsets"):
		out.append(offset.x)
	return out


func yolk_dy() -> Array[float]:
	var out: Array[float] = []
	for offset: Vector2 in arena().call("boss").call("yolk_offsets"):
		out.append(offset.y)
	return out


func test_a_roll_from_the_rim_knocks_one_tooth_loose_and_takes_him_inside_a_second_roll_within_06_s_takes_him_out_and_knocks_nothing() -> void:
	await open_risen()
	var wall_l: LayoutGeometryScript.Placed = plat("arena_pan_wall_l")
	check_eq(teeth_left(), 24, "24 teeth to start")
	check_eq(arena().call("boss").call("teeth_left"), 24, "and the mouth shows 24")
	check(await on_near_rim(), "he stands on the near rim: " + describe())
	check_eq(teeth_left(), 24, "walking onto the rim knocks nothing")
	await roll_toward(1.0)
	check(await until(is_inside, 60), "the roll takes him inside: " + describe())
	check_eq(teeth_left(), 23, "and knocks one tooth loose in the same action")
	check(fight_node().call("is_invulnerable"), "the mouth is invulnerable for a moment")
	check(await until(func() -> bool: return loose_count() == 1 and fight_node().call("flying_teeth") == 0, 120), "the tooth lands")
	var tooth: MeshInstance3D = (fight_node().call("loose_teeth") as Array)[0]
	var stove: LayoutGeometryScript.Placed = plat("arena_stove")
	check(tooth.global_position.x < wall_l.left and absf(tooth.global_position.y - stove.top) < 0.3, "it lies on the counter or the range, left of the pan (x %.2f, y %.2f over %.2f)" % [tooth.global_position.x, tooth.global_position.y, stove.top])
	# The second roll, inside the 0.6 s: out, and still 23.
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "a second roll takes him out")
	check_eq(teeth_left(), 23, "still 23")
	check_eq(loose_count(), 1, "still one loose tooth")
	check_eq(hearts(), 14, "unhurt")


func test_a_mid_air_roll_inside_after_the_invulnerable_moment_knocks_another_loose_and_one_inside_it_knocks_nothing() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	check_eq(teeth_left(), 23, "23 after the roll in")
	# A hop and a mid-air roll straight away (inside the 0.6 s): nothing.
	var frame: int = Engine.get_physics_frames()
	await hop_and_air_roll(4)
	check(await until(func() -> bool: return float(inside_node().get("squash_left")) > 0.0, 60), "the roll reaches the teeth: " + describe())
	check(float(Engine.get_physics_frames() - frame) / 60.0 < 0.6, "(inside 0.6 s of the roll in)")
	check(await until(func() -> bool: return not inside_node().get("airborne"), 90), "he lands: " + describe())
	check_eq(teeth_left(), 21, "a mid-air roll in the roll in's invulnerable moment still lands, and knocks 2 (task 3d-2c: 3d-1b's 'does nothing' and 1 tooth changed)")
	check(is_inside(), "he is still inside (a mid-air roll is not the ground roll)")
	# After it: the mid-air roll knocks the next one.
	check(await until(func() -> bool: return not fight_node().call("is_invulnerable"), 60), "the mouth is vulnerable again")
	await hop_and_air_roll(4)
	check(await until(func() -> bool: return teeth_left() == 19, 90), "a mid-air roll after 0.6 s: 2 more, 19 teeth: " + str(teeth_left()))
	check(await until(func() -> bool: return loose_count() == 5 and fight_node().call("flying_teeth") == 0, 150), "five teeth lie out")
	check(is_inside(), "still inside")
	check_eq(hearts(), 14, "unhurt")


func test_the_mid_air_roll_tumbles_fast_toward_the_teeth_and_squashes_on_impact() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	check(await until(func() -> bool: return not fight_node().call("is_invulnerable"), 60), "vulnerable")
	var ghost: MeshInstance3D = fight_node().call("ghost")
	var base_z: float = player.global_position.z
	var base_scale: Vector3 = ghost.scale
	await tap("jump")
	await frames(8)
	await tap("roll")
	await frames(6)
	check(inside_node().get("air_rolling"), "rolling in the air")
	check(absf(ghost.rotation.x) > 0.5, "tumbling about the sideways axis (%.2f rad)" % ghost.rotation.x)
	check(ghost.global_position.z > base_z + 0.05, "driven toward the teeth, the front (z +%.2f)" % (ghost.global_position.z - base_z))
	check(ghost.scale.y < base_scale.y * 0.9, "curled into a ball")
	check(ghost.get_child(0).visible, "with its mark showing")
	check(await until(func() -> bool: return inside_node().get("squash_left") > 0.0, 60), "the impact comes: " + describe())
	await frames(1)
	check(ghost.scale.y < base_scale.y * 0.9 and ghost.scale.x > base_scale.x * 1.1, "squashed flat and wide on impact: %s over %s" % [ghost.scale, base_scale])
	check(await until(func() -> bool: return inside_node().get("squash_left") <= 0.0, 60), "and it eases back")
	check(await until(func() -> bool: return not inside_node().get("airborne"), 90), "he lands")
	await frames(2)
	check(absf(ghost.rotation.x) < 0.001 and absf(ghost.scale.y - base_scale.y) < 0.02, "and stands as before")


func test_a_stomp_or_a_slam_inside_the_boss_does_nothing_and_a_ground_roll_still_takes_him_out() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	check(not inside_node().has_signal("slammed"), "there is no slam inside")
	# A stomp: a hop, then down in the air.
	await tap("jump")
	await frames(8)
	await tap("look_down")
	check(String(player.call("state_name")) != "stomp", "no stomp state inside")
	check(await until(func() -> bool: return not inside_node().get("airborne"), 90), "he lands: " + describe())
	check_eq(teeth_left(), 23, "a stomp inside does nothing")
	check(is_inside(), "still inside")
	# Neither does the plain hop, nor does the roll become a slam: no dive, no slam state.
	await tap("jump")
	await frames(8)
	await tap("roll")
	var slammed_state: bool = false
	for i: int in 40:
		await frames(1)
		if String(player.call("state_name")) == "slam":
			slammed_state = true
	check(not slammed_state, "the roll in the air is not a slam inside")
	# The ground roll takes him out.
	check(is_inside(), "still inside before the ground roll")
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "a roll on the ground still takes him out: " + describe())
	check_eq(hearts(), 14, "unhurt")


func test_outside_the_boss_the_roll_in_the_air_is_still_the_slam() -> void:
	await open_risen()
	check_eq(teeth_left(), 24, "24 teeth")
	var slams: Array[int] = [0]
	player.connect("slammed", func() -> void: slams[0] += 1)
	await tap("jump")
	await frames(10)
	await tap("roll")
	var seen_slam: bool = false
	for i: int in 60:
		await frames(1)
		if String(player.call("state_name")) == "slam" or slams[0] > 0:
			seen_slam = true
	check(seen_slam, "the roll in the air slams, as everywhere else: " + describe())
	check(not inside_node().get("air_rolling") and not is_inside(), "and is no mid-air roll")
	check_eq(teeth_left(), 24, "nowhere near the mouth: no tooth")
	check_eq(hearts(), 14, "unhurt")


func test_a_slam_beside_the_mass_from_a_rim_knocks_one_loose_but_a_stomp_or_walking_into_it_does_nothing() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	# Plain contact: pushed against the mass for 1.5 s.
	Input.action_press("move_right")
	await frames(90)
	check_eq(teeth_left(), 24, "walking into it does nothing")
	check(not is_inside(), "and does not take him in")
	# A stomp against its face (down in the air).
	Input.action_press("jump")
	await frames(14)
	Input.action_release("jump")
	await tap("look_down")
	check(await until(func() -> bool: return player.get("grounded"), 90), "he lands: " + describe())
	check_eq(teeth_left(), 24, "a stomp does nothing")
	# A slam from the same place.
	await tap("jump")
	await frames(10)
	await tap("roll")
	Input.action_release("move_right")
	check(await until(func() -> bool: return teeth_left() == 23, 90), "a slam beside the mouth: 23 teeth: " + describe())
	check(not is_inside(), "(a slam from outside does not take him in)")
	check(await until(func() -> bool: return loose_count() == 1, 120), "a loose tooth lies out")
	check_eq(hearts(), 14, "unhurt")


func test_inside_the_boss_he_is_absorbed_in_3_s_melts_for_1_s_dies_and_the_next_life_starts_the_fight_over() -> void:
	await open_risen()
	var respawn_at: Vector3 = LayoutGeometryScript.checkpoint_position(flow.placed, flow.layout.find_checkpoint("arena_respawn"))
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	var first_fight: Node = fight_node()
	var start: int = Engine.get_physics_frames()
	var ghost: MeshInstance3D = first_fight.call("ghost")
	await frames(30)
	check(ghost.visible, "he is shown on the inside as a ghost")
	var y_early: float = ghost.global_position.y - player.global_position.y
	var half_meter: float = float(first_fight.get("absorb"))
	check(half_meter > 0.08 and half_meter < 0.16, "after 0.5 s the meter is about a tenth (%.2f; a sixth before task 3d-2c's 5 s meter)" % half_meter)
	check(await until(func() -> bool: return float(first_fight.get("absorb")) >= 1.0, 300), "the meter fills: " + describe())
	var fill_s: float = float(Engine.get_physics_frames() - start) / 60.0
	check(absf(fill_s - 5.0) < 0.25, "about 5.0 s after the roll in (%.2f s; was 3.0 s before task 3d-2c)" % fill_s)
	check(ghost.global_position.y - player.global_position.y < y_early - 0.2, "he sank deeper as it filled")
	check(ghost.material_override.albedo_color.r > 0.8 and ghost.material_override.albedo_color.g < 0.2, "and went red")
	check(first_fight.get("melting"), "full: he melts")
	var melt_start: int = Engine.get_physics_frames()
	var width: float = ghost.scale.x
	await frames(30)
	check(ghost.scale.x < width * 0.7, "and shrinks into the blob")
	check(await until(func() -> bool: return state() == "dead", 120), "then he dies: " + describe())
	var melt_s: float = float(Engine.get_physics_frames() - melt_start) / 60.0
	check(absf(melt_s - 1.0) < 0.2, "about 1 s after it was full (%.2f s)" % melt_s)
	check(not player.visible, "(and he stays out of sight)")
	check(await until(func() -> bool: return state() != "dead" and hearts() == 14, 400), "he comes back: " + describe())
	await frames(30)
	check(fight_node() != first_fight, "the arena, and the fight, were built anew")
	check_eq(teeth_left(), 24, "24 teeth")
	check_eq(loose_count(), 0, "no loose teeth")
	check_eq(float(fight_node().get("absorb")), 0.0, "the meter is 0")
	check(player.visible and player.get("held_by") == null and not player.get("controlled"), "he is visible and free")
	check(on_top_of("arena_counter") and absf(player.global_position.x - respawn_at.x) < 1.5, "on the counter at the arena's point (x %.2f of %.2f): %s" % [player.global_position.x, respawn_at.x, describe()])
	check(not gs.get("boss_defeated"), "not beaten")


func test_out_after_2_s_the_meter_drains_to_0_at_twice_the_speed_and_he_does_not_die() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	var node: Node = fight_node()
	await frames(118) # 2 s after the roll in
	var at_exit: float = float(node.get("absorb"))
	check(at_exit > 0.36 and at_exit < 0.44, "two fifths full after 2 s (%.2f; two thirds before task 3d-2c's 5 s meter)" % at_exit)
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "out")
	var t0: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return float(node.get("absorb")) <= 0.0, 240), "the meter drains to 0")
	var drain_s: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(drain_s > 0.8 and drain_s < 1.2, "in about 1 s, twice as fast as it filled (%.2f s)" % drain_s)
	await frames(90)
	check(state() != "dead" and hearts() == 14, "he did not die: " + describe())
	check(not node.get("melting"), "and never melted")


func test_with_boss_teeth_1_the_last_tooth_beats_the_boss_the_crust_replaces_the_stand_in_and_the_spill_trigger_is_armed() -> void:
	await open_at(START_ID, false, false, true, false, 1)
	check_eq(gs.get("debug_boss_teeth"), 1, "--boss-teeth=1")
	check_eq(teeth_left(), 1, "the fight starts with one tooth")
	check_eq(arena().call("boss").call("teeth_left"), 1, "and the mouth shows one")
	check(not gs.get("boss_defeated") and not arena().call("defeated").call("showing"), "not beaten yet")
	check(await on_near_rim(), "on the near rim: " + describe())
	await roll_toward(1.0)
	check(await until(func() -> bool: return bool(gs.get("boss_defeated")), 90), "the last tooth: boss_defeated is set: " + describe())
	check_eq(teeth_left(), 0, "no teeth")
	check(await until(func() -> bool: return arena().call("defeated").call("showing") and arena().call("boss") == null, 60), "the crust and the spill replace the stand-in")
	check(arena().call("inside") == null and not is_inside_any(), "nobody is inside any more")
	check(arena().call("defeated").call("armed"), "the spill's trigger is armed")
	check(player.visible and player.get("held_by") == null and not player.get("controlled"), "he is free: " + describe())
	check(arena().call("fight") != null and loose_count() >= 0, "(the loose tooth stays on the counter)")
	check(await until(func() -> bool: return loose_count() == 1, 120), "it lies on the counter")
	check_eq(hearts(), 14, "unhurt")


func is_inside_any() -> bool:
	var node: Node = inside_node()
	return node != null and bool(node.get("inside"))


func test_both_yolks_look_toward_him_on_either_side_of_the_pan_and_toward_the_spot_inside_it_while_he_is_inside() -> void:
	await open_risen()
	check(await on_near_rim(), "on the near rim: " + describe())
	await frames(60)
	var dx: Array[float] = yolk_dx()
	check(dx.size() == 2 and dx[0] < -0.03 and dx[1] < -0.03, "both yolks look left when he is on the left rim: %s" % str(dx))
	# Roll in: toward the spot inside the pan (the left eye sees it to its right, the right eye to its left, both below).
	await roll_toward(1.0)
	check(await until(is_inside, 60), "inside: " + describe())
	await frames(40)
	dx = yolk_dx()
	var dy: Array[float] = yolk_dy()
	check(dx[0] > 0.03 and dx[1] < 0.0, "inside: the left yolk looks right and the right yolk left, toward the spot in the pan: %s" % str(dx))
	check(dy[0] < 0.0 and dy[1] < 0.0, "and both look down")
	# Out to the right: both look right.
	await frames(30)
	Input.action_press("move_right")
	await tap("roll")
	check(await until(func() -> bool: return not is_inside(), 30), "out to the right")
	Input.action_release("move_right")
	check(await until(func() -> bool: return on_top_of("arena_stove") and state() != "roll", 90), "on the range's top, right of the pan: " + describe())
	await frames(60)
	dx = yolk_dx()
	check(dx[0] > 0.03 and dx[1] > 0.03, "both yolks look right when he is on the right: %s" % str(dx))
