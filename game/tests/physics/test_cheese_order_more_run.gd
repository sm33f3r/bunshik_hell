extends "res://tests/physics/cheese_order_base.gd"
## Task 3d-4 (the cheese order), the rest, in the real arena with real input and no teleport (cheese_order_base.gd). A 4-tooth hit (the lid's stun doubles the mid-air roll's 2) at 13 teeth stops at 12 and
## starts the scene; the lid, which is on the boss, goes home first and the fight's timers stop while the scene plays (the lid's cooldown does not run). A hit from inside the boss (the mid-air roll) puts him
## out on the side he came in on, from either rim, with the absorb meter at 0. A running attack is cancelled when a slam from outside starts it (the boil-over's wave and a spat rice cake in the air are gone).
## Pausing freezes the scene, its subtitle and its voice, and it goes on when the game does.
## SET-UP POKES (not the thing under test): the 나트륨 for the lid (GameState.add_sodium, as test_arena_lid_stun_run.gd does) and the probe `hurt()`.

const COST: int = 2


func stun() -> Node:
	return arena().call("lid_stun")


## Real input: on the lid, then off its right edge to the right-most place in the slot where the lid still reaches.
func to_the_slot_end() -> bool:
	if not await get_on_lid(2.5):
		return false
	return await get_off_lid_right(0.95)


## From the slot: over the cup, onto the pan's near rim and a roll in. True when he is inside.
func into_the_boss() -> bool:
	if not await over_the_cup(1.0):
		return false
	var rim: LayoutGeometryScript.Placed = wall_l()
	if not await hop_onto(rim.left, rim.right, rim.top, 1.0):
		return false
	await roll_toward(1.0)
	return await until(func() -> bool: return is_in(), 60)


func feet() -> float:
	return player.global_position.y - float(player.get("body_half_height"))


func test_a_4_tooth_hit_at_13_stops_at_12_the_lid_goes_home_first_and_the_fights_timers_stop() -> void:
	await open_arena("", true, 15)
	check(await to_the_slot_end(), "at the end of the slot: " + describe())
	gs.call("add_sodium", COST)
	await tap("special")
	check(await until(func() -> bool: return bool(stun().call("in_use")), 30), "the lid flies to the boss")
	check(await into_the_boss(), "he rolls into the boss: " + describe())
	check(bool(stun().call("is_stunned")), "it is stunned")
	check_eq(teeth_left(), 13, "the roll in took 2 teeth (the stun doubles it)")
	await frames(20)
	await air_roll()
	check(await scene_begun(90), "the mid-air roll (4 teeth in a stun) starts the scene: " + describe())
	check_eq(teeth_left(), 12, "it stopped at 12, not at 9")
	check_eq(int(fight().get("teeth")), 12, "and the fight counts 12")
	check(await until(part_is("tilt"), 240), "he is out and the camera tilts: " + order_part())
	check_eq(String(stun().call("phase_name")), "ready", "the lid has gone home")
	check(not bool(stun().call("is_stunned")) and not bool(boss().call("is_stunned")), "the mass is not stunned")
	var home: Vector3 = stun().call("home_point")
	check(absf(lid().global_position.x - home.x) < 0.05 and bool(lid().call("is_solid")), "the lid lies at its place on the counter, solid")
	check(not is_in(), "he is out of the boss")
	check(player.global_position.x < wall_l().left, "on the side he came in on (the left)")
	check(absf(feet() - plat("arena_stove").top) < 0.1, "on the range's top (%.2f, the top is %.2f)" % [feet(), plat("arena_stove").top])
	check_eq(float(fight().get("absorb")), 0.0, "the absorb meter is 0")
	# Every fight timer is held: the lid's cooldown, the scheduler's wait, the mouth's invulnerability.
	var cooldown: float = float(stun().get("cooldown_left"))
	var idle_left: float = float(atk().get("idle_left"))
	check(cooldown > 0.0, "the lid's cooldown is running (%.2f)" % cooldown)
	await frames(90)
	check(order_part() == "tilt" or order_part() == "lines", "(still in the first parts: " + order_part() + ")")
	check_eq(float(stun().get("cooldown_left")), cooldown, "the lid's cooldown has not moved")
	check_eq(float(atk().get("idle_left")), idle_left, "nor the scheduler's wait")
	check_eq(phase(), "idle", "no attack")
	check_eq(float(fight().get("invulnerable_left")), 0.0, "and the mouth is not flashing")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")
	check_eq(teeth_left(), 16, "16 teeth")
	await frames(30)
	check(float(stun().get("cooldown_left")) < cooldown, "afterwards the lid's cooldown runs again")


func test_a_hit_from_inside_the_boss_puts_him_out_on_the_side_he_came_in_on_with_the_meter_at_0_from_the_left_rim() -> void:
	await open_arena("", true, 14)
	check(await to_near_rim(), "on the near rim: " + describe())
	check(await roll_in(true), "in from the left: " + describe())
	check_eq(teeth_left(), 13, "13 teeth")
	await frames(40)
	check(float(fight().get("absorb")) > 0.0, "the meter has started (%.2f)" % float(fight().get("absorb")))
	await air_roll()
	check(await scene_begun(90), "the mid-air roll starts the scene: " + describe())
	check_eq(teeth_left(), 12, "a 2-tooth hit at 13 stops at 12")
	check(await until(part_is("tilt"), 240), "the camera tilts: " + order_part())
	check(not is_in(), "he is out of the boss")
	check(player.global_position.x < wall_l().left, "on the left, where he came in (x %.2f, the wall's left edge %.2f)" % [player.global_position.x, wall_l().left])
	check(bool(player.get("grounded")) and absf(feet() - plat("arena_stove").top) < 0.1, "standing on the range's top")
	check(player.get("held_by") == order(), "held by the scene, not by the boss")
	check(player.visible, "and seen")
	check_eq(float(fight().get("absorb")), 0.0, "the absorb meter is 0")
	check(not bool(fight().get("melting")), "nothing melts")
	await frames(60)
	check_eq(float(fight().get("absorb")), 0.0, "and it stays 0")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")
	check(not bool(player.get("controlled")), "input is back")
	check(not is_in(), "he is still out")


func test_a_hit_from_inside_the_boss_puts_him_out_on_the_right_when_he_came_in_from_the_right_rim() -> void:
	await open_arena("", true, 15)
	check(await to_far_rim(), "on the far rim: " + describe())
	check_eq(teeth_left(), 14, "(the way through the boss cost a tooth)")
	check(await roll_in(false), "in from the right: " + describe())
	await frames(30)
	await air_roll()
	check(await scene_begun(90), "the mid-air roll starts the scene: " + describe())
	check_eq(teeth_left(), 12, "12 teeth")
	check(await until(part_is("tilt"), 240), "the camera tilts: " + order_part())
	check(not is_in(), "he is out of the boss")
	check(player.global_position.x > wall_r().right, "on the right, where he came in (x %.2f, the wall's right edge %.2f)" % [player.global_position.x, wall_r().right])
	check(bool(player.get("grounded")) and absf(feet() - plat("arena_stove").top) < 0.1, "standing on the range's top")
	check_eq(float(fight().get("absorb")), 0.0, "the absorb meter is 0")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")


func test_a_slam_from_outside_cancels_a_running_wave_and_the_scene_clears_the_attack() -> void:
	await open_arena(WAVE, true, 13)
	check(await to_near_rim(), "on the near rim: " + describe())
	release()
	check(await until(func() -> bool: return waves_in_tree() > 0, 600), "the boil-over's wave runs: " + phase())
	var phase_before: String = phase()
	Input.action_press("move_right")
	await tap("jump")
	await frames(10)
	await tap("roll")
	Input.action_release("move_right")
	check(await scene_begun(90), "a slam beside the mass starts the scene: " + describe())
	check(phase_before != "idle", "(an attack was running when it hit: %s)" % phase_before)
	check_eq(teeth_left(), 12, "12 teeth")
	await frames(2)
	check_eq(phase(), "idle", "the attack is cancelled")
	check_eq(waves_in_tree(), 0, "the wave is gone")
	check_eq(leftovers(), 0, "and nothing of the attack is left")
	await frames(120)
	check_eq(phase(), "idle", "and none starts while the scene plays")
	check_eq(waves_in_tree(), 0, "no wave")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")


func waves_in_tree() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("Wave_*", "MeshInstance3D", true, false):
		if node.get_meta("kind", "") == "boil_wave":
			n += 1
	return n


func test_a_slam_from_outside_drops_the_rice_cakes_in_the_air() -> void:
	await open_arena(SPIT, true, 13)
	check(await to_near_rim(), "on the near rim: " + describe())
	release()
	check(await until(func() -> bool: return int(spat().call("airborne_count")) > 0, 600), "a rice cake is spat: " + phase())
	var airborne_before: int = int(spat().call("airborne_count"))
	Input.action_press("move_right")
	await tap("jump")
	await frames(10)
	await tap("roll")
	Input.action_release("move_right")
	var begun: bool = await scene_begun(90)
	check(begun, "a slam beside the mass starts the scene: " + describe())
	await frames(2)
	check_eq(int(spat().call("airborne_count")), 0, "no rice cake is in the air (there were %d)" % airborne_before)
	check_eq(phase(), "idle", "no attack runs")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")


func test_pausing_freezes_the_scene_its_subtitle_and_its_voice_and_it_goes_on_when_the_game_does() -> void:
	await open_arena("", true, 13)
	check(await to_near_rim(), "on the near rim: " + describe())
	release()
	check(await roll_into_the_scene(true), "the scene starts: " + describe())
	check(await until(func() -> bool: return (order().get("line_log") as Array).size() >= 1, 300), "the first line starts")
	await frames(10)
	var p0: float = voice().get_playback_position()
	await frames(10)
	var moving: bool = voice().get_playback_position() > p0 + 0.01
	check(voice().playing and not voice().stream_paused, "the voice is playing")
	tree.paused = true
	await frames(3)
	var t0: float = float(order().get("t"))
	var line_t0: float = float(order().get("line_t"))
	var scene0: float = float(order().get("scene_t"))
	var pitch0: float = pitch()
	var text0: String = String(order().call("subtitle_text"))
	var pos0: float = voice().get_playback_position()
	var spot: Vector3 = player.global_position
	await frames(90)
	check_eq(float(order().get("t")), t0, "the scene's clock stands still")
	check_eq(float(order().get("line_t")), line_t0, "and the line's")
	check_eq(float(order().get("scene_t")), scene0, "and the skip guard's")
	check_eq(pitch(), pitch0, "the camera holds")
	check(bool(order().call("subtitle_visible")) and String(order().call("subtitle_text")) == text0, "the subtitle stays")
	check(voice().stream_paused, "the voice is paused")
	if moving:
		check(absf(voice().get_playback_position() - pos0) < 0.05, "and holds its place (the 1.5 s the pause lasted would show as 1.5) (%.3f -> %.3f)" % [pos0, voice().get_playback_position()])
	check(player.global_position.distance_to(spot) < 0.001, "he does not move")
	tree.paused = false
	await frames(20)
	check(float(order().get("line_t")) > line_t0 + 0.2, "it goes on when the game does (%.2f -> %.2f)" % [line_t0, float(order().get("line_t"))])
	check(not voice().stream_paused, "the voice goes on")
	if moving:
		check(voice().get_playback_position() > pos0 + 0.1 or not voice().playing, "from where it was")
	await tap("ui_accept")
	check(await scene_over(900), "the scene ends")
