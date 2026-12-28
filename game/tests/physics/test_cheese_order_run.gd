extends "res://tests/physics/cheese_order_base.gd"
## Task 3d-4 (the cheese order at 50%) in the real arena, real input and NO teleport (cheese_order_base.gd: from the debug start with --boss-teeth=N he hops onto the lid, over the cup, onto the pan's rim and
## rolls into the boss). From 13 teeth a real roll in takes the 13th tooth and the scene starts: he is put out of the boss, input is ignored and nothing hurts him from the hit to the end, the camera tilts up
## over 1.0 s to the manager's face, the four lines play in order 0.3 s apart (subtitle, voice on the Dialogue bus, the face turning aside for the customer and the mouth working for the manager), the camera
## returns over 0.6 s, the hand shakes out the cheese for 1.5 s (shredded mozzarella that falls onto the mass and stays shreds, then melts: test_cheese_melt_run.gd), 4 teeth grow back held by strings of cheese (16 in all), the boss is in phase 2, his input is back at once
## and the next attack starts within 1.0 s. Then: the skip input jumps to the dump (and is ignored in its first 0.25 s); a death resets the fight (24 teeth, phase 1, no cheese) and the second time plays
## only the dump (no face, no lines, no tilt); a boss that starts with 12 or fewer teeth (--boss-teeth) is in phase 2 with the cheese on and no scene.
## SET-UP POKES (not the thing under test): the autoload's debug option of the teeth is set before a death, to say what the next life starts with; the probe that nothing hurts him calls his hurt().

const EXPECTED: Array[String] = ["저기요!", "네?", "라볶이에 치즈 추가 가능할까요?", "네, 치즈 한 개 추가!"]
const FILES: Array[String] = ["cheese_order_1_customer_jeogiyo.ogg", "cheese_order_2_manager_ne.ogg", "cheese_order_3_customer_chuga.ogg", "cheese_order_4_manager_hangae_chuga.ogg"]


func test_a_hit_at_13_teeth_starts_the_scene_input_is_ignored_the_lines_play_in_order_and_it_ends_at_16_teeth_in_phase_2_with_input_back() -> void:
	await open_arena("", true, 13)
	check_eq(teeth_left(), 13, "the fight starts with 13 teeth")
	check_eq(int(fight().get("phase")), 1, "in phase 1")
	check(await to_near_rim(), "on the near rim: " + describe())
	check_eq(order_part(), "idle", "no scene yet")
	release()
	var hearts_before: int = hearts()
	check(await roll_into_the_scene(true), "a real roll into the boss starts the scene: " + describe())
	check_eq(teeth_left(), 12, "the hit took the 13th tooth: 12 left")
	check(bool(fight().get("order_running")), "from the hit on nothing lands")
	check(bool(gs.get("cheese_order_played")), "the session has seen it")
	# Part 1: frozen, out of the boss, on his feet.
	check(await until(part_is("tilt"), 240), "he is put on his feet and the camera starts to tilt: " + order_part())
	check(not is_in(), "he is not inside the boss")
	check(player.get("held_by") == order(), "the scene holds him")
	check(float(fight().get("absorb")) == 0.0, "the absorb meter is 0")
	check_eq(phase(), "idle", "no attack runs")
	var spot: Vector3 = player.global_position
	var parts: Dictionary = {}
	var tilt_start: int = Engine.get_physics_frames()
	var sub_texts: Array[String] = []
	var voice_files: Array[String] = []
	var looked: Array[bool] = [false, false, false, false]
	var mouth: Array[bool] = [false, false, false, false]
	var max_pitch_seen: float = 0.0
	var tilt_end: int = -1
	var mid_pitch: float = -1.0
	var guard: int = 0
	Input.action_press("move_right")
	Input.action_press("jump")
	while order_part() != "return" and guard < 2000:
		guard += 1
		await tree.physics_frame
		watch_parts(parts)
		if guard == 30:
			mid_pitch = pitch()
		if guard % 40 == 0:
			Input.action_press("roll")
			Input.action_press("sauce_attack")
		if guard % 40 == 3:
			Input.action_release("roll")
			Input.action_release("sauce_attack")
		max_pitch_seen = maxf(max_pitch_seen, pitch())
		if tilt_end < 0 and order_part() == "lines":
			tilt_end = Engine.get_physics_frames()
		var o: Node = order()
		if bool(o.call("subtitle_visible")):
			var text: String = String(o.call("subtitle_text"))
			if sub_texts.is_empty() or sub_texts.back() != text:
				sub_texts.append(text)
		var voice_player: AudioStreamPlayer = voice()
		if voice_player.playing and voice_player.stream != null:
			var file: String = voice_player.stream.resource_path.get_file()
			if voice_files.is_empty() or voice_files.back() != file:
				voice_files.append(file)
			check_eq(String(voice_player.bus), "Dialogue", "the voice is on the Dialogue bus")
		var idx: int = int(o.get("line_index"))
		var face: Node = o.call("face")
		if face != null and idx >= 0 and idx < 4 and order_part() == "lines":
			if float(face.call("look_amount")) > 0.99:
				looked[idx] = true
			if float(face.call("mouth_open")) > 0.3:
				mouth[idx] = true
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release("roll")
	Input.action_release("sauce_attack")
	check(guard < 2000, "the lines end")
	check(player.global_position.distance_to(spot) < 0.01, "input was ignored all through parts 1 and 2: he did not move (%s -> %s)" % [spot, player.global_position])
	check_eq(hearts(), hearts_before, "nothing hurt him")
	check(not bool(player.call("hurt", 1, spot.x + 1.0)), "(the probe: a hit on him lands nowhere)")
	check_eq(teeth_left(), 12, "no tooth fell in the lines")
	check(absi(tick_frames(parts, "tilt", "lines") - 60) <= 2, "the camera tilts up over 1.0 s (%d frames)" % tick_frames(parts, "tilt", "lines"))
	check(mid_pitch > 0.0 and mid_pitch < float(order().call("face_pitch_deg")), "half way it is part of the way up (%.1f of %.1f)" % [mid_pitch, float(order().call("face_pitch_deg"))])
	check(float(order().call("face_pitch_deg")) > 10.0, "the face is above the pan: tilt %.1f degrees" % float(order().call("face_pitch_deg")))
	check(absf(max_pitch_seen - float(order().call("face_pitch_deg"))) < 0.01, "the camera reaches the face")
	check(tilt_end > tilt_start, "(the tilt ended)")
	# Part 2: the four lines, in order, 0.3 s apart.
	var log: Array = order().get("line_log")
	check_eq(log.size(), 4, "four lines were played")
	check_eq(sub_texts, EXPECTED, "the subtitles are the four approved lines, in order")
	check_eq(voice_files, FILES, "and the four voice files, in order")
	for i: int in mini(log.size(), 4):
		check(String(log[i]["text"]).to_utf8_buffer() == EXPECTED[i].to_utf8_buffer(), "line %d's text" % [i + 1])
		var stream: AudioStream = load("res://audio/voice/" + FILES[i]) as AudioStream
		var want: float = maxf(stream.get_length(), 1.0)
		check(absf(float(log[i]["len"]) - want) < 0.001, "line %d lasts as long as its audio (%.2f s), at least 1.0 s: %.2f" % [i + 1, want, float(log[i]["len"])])
		if i < 3:
			var gap_frames: int = int(log[i + 1]["frame"]) - int(log[i]["frame"]) - int(round(float(log[i]["len"]) * 60.0))
			check(absi(gap_frames - 18) <= 2, "line %d starts 0.3 s after line %d ends (%d frames)" % [i + 2, i + 1, gap_frames])
	check(looked[0] and looked[2], "he looks off to the side while the customer speaks")
	check(mouth[1] and mouth[3], "and his mouth works on his own lines")
	check(not looked[1] and not looked[3], "he faces front for his own lines")
	# Part 3: the camera returns over 0.6 s, the hand shakes out the cheese, the teeth grow back.
	check_eq(order_part(), "return", "then the camera returns")
	var cover_max: float = 0.0
	var shreds_max: int = 0
	var arm_seen: bool = false
	var pitch_last: float = pitch()
	var rising: bool = false
	guard = 0
	while order_part() != "tail" and order_part() != "done" and guard < 600:
		guard += 1
		await tree.physics_frame
		watch_parts(parts)
		var o2: Node = order()
		cover_max = maxf(cover_max, float(boss().call("cheese_cover")))
		shreds_max = maxi(shreds_max, int(o2.call("shred_count")))
		arm_seen = arm_seen or (o2.call("arm") != null and bool((o2.call("arm") as Node3D).visible))
		if pitch() > pitch_last + 0.001:
			rising = true
		pitch_last = pitch()
		check_eq(teeth_left() <= 16, true, "never more than 16")
	check(guard < 600, "part 3 ends")
	check(not rising, "the camera only comes down")
	check_eq(pitch(), 0.0, "level again")
	check(absi(tick_frames(parts, "return", "dump") - 36) <= 2, "it returns over 0.6 s (%d frames)" % tick_frames(parts, "return", "dump"))
	check(absi(tick_frames(parts, "dump", "tail") - 90) <= 2, "the bag shakes for 1.5 s (%d frames)" % tick_frames(parts, "dump", "tail"))
	check(arm_seen, "the manager's hand is there")
	check(shreds_max > 10, "shreds of cheese fall (%d at most at once)" % shreds_max)
	check(cover_max > 0.99, "all of the cheese is poured on the mass")
	check_eq(teeth_left(), 16, "16 teeth in the mouth")
	check_eq(int(fight().get("teeth")), 16, "and the fight counts 16")
	check_eq(int(fight().get("phase")), 2, "the boss is in phase 2")
	check(not bool(fight().get("order_running")), "hits land again")
	check_eq(boss().call("held_teeth").size(), 4, "4 teeth grew back")
	for index: int in boss().call("held_teeth"):
		check(bool(boss().call("is_held_in_cheese", index)), "tooth %d is held in cheese" % index)
	var topping: Node = boss().call("cheese_topping")
	check(topping != null and int(topping.call("shred_count")) >= 300, "several hundred shreds of mozzarella lie on the mass (%d)" % (int(topping.call("shred_count")) if topping != null else 0))
	check(float(boss().call("cheese_melt")) < 0.05, "and they are still shreds as the fight resumes (melt %.3f)" % float(boss().call("cheese_melt")))
	# Input is back at once.
	check(not bool(player.get("controlled")) and player.get("held_by") == null, "he is let go")
	var y0: float = player.global_position.y
	var top: float = y0
	Input.action_press("jump")
	for i: int in 20:
		await tree.physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release("jump")
	check(top > y0 + 0.5, "and jumps at once (%.2f -> %.2f)" % [y0, top])
	# The next attack starts within 1.0 s of the end.
	var since: int = Engine.get_physics_frames() - int(parts["tail"])
	check(await until(func() -> bool: return phase() != "idle", 62 - since), "the next attack starts within 1.0 s of the scene's end")
	# The cheese stays for the rest of the fight.
	await frames(180)
	check(boss().call("cheese_topping") == topping and boss().call("cheese_cover") == 1.0 and bool((topping.call("shreds") as Node3D).visible), "the cheese is still all there and shows")
	check(float(boss().call("cheese_melt")) > 0.1 and float(boss().call("cheese_melt")) < 0.4, "melting (%.2f after 3 s)" % float(boss().call("cheese_melt")))
	check_eq(teeth_left(), 16, "the teeth stayed")


func tick_frames(parts: Dictionary, from: String, to: String) -> int:
	return int(parts.get(to, 0)) - int(parts.get(from, 0))


## Starts the scene from the near rim with `teeth` teeth: a real roll in. True when it has begun.
func start_scene(teeth: int) -> bool:
	await open_arena("", true, teeth)
	if not await to_near_rim():
		return false
	release()
	return await roll_into_the_scene(true)


func test_the_skip_input_jumps_to_the_dump_and_is_ignored_in_the_first_quarter_second() -> void:
	check(await start_scene(13), "the scene starts: " + describe())
	await tap("ui_accept") # (a press within the skip guard: nothing)
	await frames(4)
	check(order_part() == "prep" or order_part() == "tilt", "a press in the first 0.25 s does nothing: " + order_part())
	check(not bool(order().get("skipped")), "it is not a skip")
	check(await until(func() -> bool: return (order().get("line_log") as Array).size() >= 1, 240), "the first line starts")
	await frames(20)
	check(voice().playing and order().call("subtitle_visible"), "the customer's first line is playing, with its subtitle")
	await tap("ui_accept")
	check(await until(part_is("return"), 6), "the skip input goes straight to the camera's return: " + order_part())
	check(bool(order().get("skipped")), "it was a skip")
	check(not bool(order().call("subtitle_visible")), "the subtitle is gone")
	check(not voice().playing, "and the voice is stopped")
	check_eq((order().get("line_log") as Array).size(), 1, "no other line was played")
	check(await scene_over(600), "part 3 plays to its end")
	check_eq(pitch(), 0.0, "the camera is level")
	check_eq(teeth_left(), 16, "16 teeth")
	check_eq(int(fight().get("phase")), 2, "phase 2")
	check_eq(boss().call("held_teeth").size(), 4, "the teeth grew back in cheese")
	check(float(boss().call("cheese_cover")) == 1.0, "and the cheese is on")
	check(bool(gs.get("cheese_order_played")), "the session has seen it")
	check(not bool(player.get("controlled")), "input is back")


func test_a_death_resets_the_fight_and_the_second_time_plays_only_the_dump() -> void:
	check(await start_scene(13), "the scene starts: " + describe())
	await frames(30)
	await tap("ui_accept") # (the skip: this test is about what comes after it)
	check(await scene_over(900), "the first scene is over")
	check_eq(int(fight().get("phase")), 2, "phase 2")
	check_eq(teeth_left(), 16, "16 teeth")
	# A death in the arena (the next life starts with 24 teeth: the debug option of the teeth is cleared first, a set-up poke).
	gs.set("debug_boss_teeth", -1)
	await kill_him()
	check_eq(teeth_left(), 24, "a death resets the boss to 24 teeth")
	check_eq(int(fight().get("phase")), 1, "to phase 1")
	check_eq(float(boss().call("cheese_cover")), 0.0, "with no cheese")
	check(boss().call("cheese_topping") == null and float(boss().call("cheese_melt")) == 0.0 and (boss().call("held_teeth") as Array).is_empty(), "and no cheese on the mass or the teeth, and the melt back at 0")
	check_eq(order_part(), "idle", "no scene")
	check(bool(gs.get("cheese_order_played")), "(the session has seen it)")
	# The next life: down to 13 again (a poke), and a real hit.
	gs.set("debug_boss_teeth", 13)
	await kill_him()
	check_eq(teeth_left(), 13, "the life starts with 13 teeth")
	check(await to_near_rim(), "on the near rim: " + describe())
	release()
	check(await roll_into_the_scene(true), "a real hit starts it again: " + describe())
	var parts: Dictionary = {}
	var max_pitch: float = 0.0
	var subtitle_seen: bool = false
	var face_seen: bool = false
	var guard: int = 0
	while order_part() != "tail" and order_part() != "done" and guard < 900:
		guard += 1
		await tree.physics_frame
		watch_parts(parts)
		max_pitch = maxf(max_pitch, absf(pitch()))
		subtitle_seen = subtitle_seen or bool(order().call("subtitle_visible"))
		face_seen = face_seen or order().call("face") != null
	check(guard < 900, "it ends")
	check(not parts.has("tilt") and not parts.has("lines"), "the second time has no tilt and no lines (%s)" % str(parts.keys()))
	check_eq(max_pitch, 0.0, "the camera never tilts")
	check(not subtitle_seen and not face_seen, "no subtitle and no face")
	check_eq((order().get("line_log") as Array).size(), 0, "no line was played")
	check(parts.has("return") and parts.has("dump"), "only the dump plays: the camera's return and the shake")
	check(absi(tick_frames(parts, "dump", "tail") - 90) <= 2, "the shake is 1.5 s")
	check_eq(teeth_left(), 16, "16 teeth")
	check_eq(int(fight().get("phase")), 2, "phase 2")
	check_eq(boss().call("held_teeth").size(), 4, "the teeth grew back in cheese")
	check(float(boss().call("cheese_cover")) == 1.0, "the cheese is on")


func test_a_boss_that_starts_with_12_or_fewer_teeth_is_in_phase_2_with_the_cheese_on_and_no_scene() -> void:
	await open_arena("", true, 12)
	check_eq(teeth_left(), 12, "12 teeth")
	check_eq(int(fight().get("phase")), 2, "phase 2 from the start")
	check_eq(float(boss().call("cheese_cover")), 1.0, "the cheese is on")
	check(float(boss().call("cheese_melt")) == 1.0 and not (boss().call("drips") as Array).is_empty(), "fully melted, with its drips")
	check_eq(order_part(), "idle", "no scene")
	check(not bool(gs.get("cheese_order_played")), "and it is not counted as seen")
	check(await to_near_rim(), "on the near rim: " + describe())
	release()
	check(await roll_in(true), "a real roll in: " + describe())
	check_eq(teeth_left(), 11, "takes a tooth as it always did")
	check_eq(order_part(), "idle", "and starts no scene")
	check(not bool(fight().get("order_running")), "nothing is held")
	check_eq(int(fight().get("phase")), 2, "still phase 2")
