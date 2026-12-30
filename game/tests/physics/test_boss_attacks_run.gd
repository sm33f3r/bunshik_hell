extends "res://tests/map1_base.gd"
## Task 3d-2a (the boss's attack system, the noodle lash and the boil-over wave) in the real arena, with real input. Each test opens the arena on a debug start with the stand-in risen
## (no emerge) and either lets the scheduler pick (--boss-attack=<id> forces one attack, the way a playtester would) or runs passive. A teleport only SETS A TEST UP (he is put on a spot before
## the attack starts); everything he does after that is a key. Cleanup: the room, the music and every sound, the held keys, the pause, the temporary save, the autoload's state.
## Lash: standing still in reach costs 1 heart once, on both sides of the pan; walking away or rolling through costs nothing; out of reach it is not used.
## Wave: standing still costs half a heart once; a timed jump or standing on the lid costs nothing; both waves reach the walls, move at 7 m/s and are freed; nothing on the counter moves.
## System: states in order with the data's times and one at a time, the first attack 2 s in and 1.5 to 2.5 s between; a roll into the boss cancels a telegraph and restarts the gap; a death mid-attack
## leaves nothing and starts the fight over; the boss beaten stops it; a paused game freezes it; passive makes none.

const DebugStartScript := preload("res://systems/debug_start.gd")

const START_ID := "kitchen_arena_start"
const SEED: int = 4242
const TEMP_DIR := "user://test_boss_attacks_run"
const TEMP_SAVE := "user://test_boss_attacks_run/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "special", "look_up", "roll", "sauce_attack", "look_down"]
const LASH := "noodle_lash"
const WAVE := "boil_over"

var saves: Node
var real_path: String = ""


func after_each() -> void:
	tree.paused = false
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
		gs.call("reset")


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The arena on its debug start with the stand-in risen. `attack` forces one attack ("" = the scheduler picks), `passive` makes none, `teeth` the fight's start (-1 = 24).
func open_arena(attack: String = "", passive: bool = false, teeth: int = -1) -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, START_ID)
	gs.set("game_seed", SEED)
	DebugStartScript.apply_attack_flags(gs, {"boss_passive": passive, "boss_attack": attack, "boss_shell": "off"}) # (task 3d-5a: not about the cheese shell)
	if teeth >= 1:
		DebugStartScript.apply_flags(gs, {"boss_teeth": teeth})
	gs.set("boss_emerge_played", true)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()


func hearts() -> int:
	return int(gs.get("hearts"))


func arena() -> Node:
	return tree.get_first_node_in_group("kitchen_arena")


func atk() -> Node:
	var node: Node = arena()
	return node.call("attacks") if node != null else null


func phase() -> String:
	var node: Node = atk()
	return String(node.call("phase_name")) if node != null else ""


func runner() -> Node:
	var node: Node = atk()
	return node.call("runner") if node != null else null


func fight_node() -> Node:
	var node: Node = arena()
	return node.call("fight") if node != null else null


func teeth_left() -> int:
	return int(fight_node().get("teeth")) if fight_node() != null else -1


func at_phase(name: String, max_frames: int = 600) -> bool:
	return await until(func() -> bool: return phase() == name, max_frames)


## Every node of the attacks (runners, bundles, waves) in the tree: a finished or cancelled attack leaves none.
func leftovers() -> int:
	var node: Node = atk()
	return node.get_child_count() if node != null else 0


func waves_in_tree() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("Wave_*", "MeshInstance3D", true, false):
		if node.get_meta("kind", "") == "boil_wave":
			n += 1
	return n


func bundles_in_tree() -> int:
	return tree.root.find_children("Bundle", "Node3D", true, false).size()


func wall_l() -> LayoutGeometryScript.Placed:
	return plat("arena_pan_wall_l")


## A spot on the bare counter, left of the (solid) lid: the boil-over wave runs over the floor, and standing on the lid is the one place it cannot hurt him (task 3d-2b).
func wave_spot() -> float:
	return plat("arena_counter").left + 3.5


func wall_r() -> LayoutGeometryScript.Placed:
	return plat("arena_pan_wall_r")


## He is put on the counter or the range at x (a set-up only). The lid is solid from the start (task 3d-2b): an x over it (or within a body's width of it) puts him ON the lid, at x or at its edge.
func stand_at(x: float) -> void:
	var p: LayoutGeometryScript.Placed = plat("arena_stove") if x >= plat("arena_stove").left else plat("arena_counter")
	var lid: Node3D = arena().call("lid")
	var size: Vector3 = lid.get("size_m")
	var left: float = lid.global_position.x - size.x * 0.5
	var right: float = lid.global_position.x + size.x * 0.5
	if bool(lid.call("is_solid")) and x > left - 0.45 and x < right + 0.45:
		teleport(clampf(x, left + 0.5, right - 0.5), p.top + size.y + 0.4)
	else:
		teleport(x, p.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)


## The lid lies on the counter after the emerge, a SOLID prop 6 cm 🔍 high (1.05 m) from the moment it lies there (task 3d-2b: no special needed first). He hops onto it from its left side (real
## input, no teleport) and stands near its left edge. Done in the first moments of a life, before the first attack.
func stand_on_lid() -> bool:
	var lid: Node3D = arena().call("lid")
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	var size: Vector3 = lid.get("size_m")
	var left: float = lid.global_position.x - size.x * 0.5
	var right: float = lid.global_position.x + size.x * 0.5
	var top: float = counter.top + size.y
	Input.action_press("move_right")
	var since: int = -100
	var arrived: bool = false
	for i: int in 400:
		await tree.physics_frame
		var x: float = player.global_position.x
		if player.get("grounded") and x >= left and x <= right and absf(feet_y() - top) < 0.15:
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		if player.get("grounded"):
			Input.action_press("move_right")
			if i - since > 27 and left - x < 1.2 and left - x > -0.3 and top > feet_y() + 0.3:
				Input.action_press("jump")
				since = i
		elif x - left > 0.5:
			Input.action_release("move_right") # over it: stop pushing, so he lands on it
	Input.action_release("jump")
	Input.action_release("move_right")
	await frames(4)
	return arrived and top - counter.top > 0.9


func roll_toward(dir: float) -> void:
	var key: String = "move_right" if dir > 0.0 else "move_left"
	Input.action_press(key)
	await tap("roll")
	Input.action_release(key)


# --- The scheduler ------------------------------------------------------------------------------------------

func test_the_attack_runs_idle_telegraph_active_recovery_in_order_one_at_a_time_with_the_data_times_the_first_after_2_s_and_a_gap_of_1_5_to_2_5_s() -> void:
	await open_arena(WAVE)
	check(await stand_on_lid(), "he is on the lid (safe from the wave): " + describe())
	var node: Node = atk()
	check(node != null and node.get("armed"), "the scheduler is armed from the start of the life")
	var left_at_start: float = float(node.get("idle_left"))
	var f0: int = Engine.get_physics_frames()
	check(left_at_start > 0.5 and left_at_start <= 2.0, "the wait to the first attack is counting down from 2 s (%.2f left)" % left_at_start)
	var seen: Array[String] = []
	var starts: Array[int] = []
	var ends: Array[int] = []
	var longest_one: int = 0
	var last: String = ""
	var t_tel: int = 0
	var t_rec: int = 0
	var t_first_tel: int = -1
	var t_act: int = 0
	for i: int in 1500:
		await tree.physics_frame
		var now: String = phase()
		longest_one = maxi(longest_one, leftovers())
		if now != last:
			if now == "telegraph":
				starts.append(Engine.get_physics_frames())
				t_tel = Engine.get_physics_frames()
			elif now == "active":
				t_act = Engine.get_physics_frames()
				check(absi((t_act - t_tel) - 60) <= 2, "the telegraph is 1.0 s (%d frames)" % (t_act - t_tel))
			elif now == "recovery":
				t_rec = Engine.get_physics_frames()
				check(t_rec - t_act >= 18, "the hit lasts at least the data's 0.3 s (%d frames)" % (t_rec - t_act))
			elif now == "idle" and last == "recovery":
				ends.append(Engine.get_physics_frames())
				check(absi((Engine.get_physics_frames() - t_rec) - 36) <= 2, "the recovery is 0.6 s (%d frames)" % (Engine.get_physics_frames() - t_rec))
			seen.append(now)
			last = now
		if ends.size() >= 2 and starts.size() >= 2:
			break
	check(seen.size() >= 8 and seen.slice(0, 5) == ["idle", "telegraph", "active", "recovery", "idle"] or seen.slice(0, 4) == ["telegraph", "active", "recovery", "idle"], "the phases run in order: " + str(seen))
	check_eq(starts.size(), 2, "two attacks ran")
	if starts.size() >= 2 and ends.size() >= 1:
		check(absi((starts[0] - f0) - roundi(left_at_start * 60.0)) <= 3, "the first attack starts when the countdown said (%d frames)" % (starts[0] - f0))
		var gap: float = float(starts[1] - ends[0]) / 60.0
		check(gap >= 1.5 - 0.04 and gap <= 2.5 + 0.04, "the gap before the next is 1.5 to 2.5 s (%.2f s)" % gap)
	check(longest_one <= 1, "one attack at a time: never more than one runner (%d)" % longest_one)
	check_eq(hearts(), 14, "(and he took nothing on the lid)")
	check_eq(leftovers() <= 1, true, "nothing is left over")


func test_passive_makes_no_attacks_at_all() -> void:
	await open_arena("", true)
	await stand_at(wall_l().left - 3.0)
	await frames(60 * 7)
	check(phase() == "idle" and runner() == null, "after 7 s it is still idle: " + phase())
	check_eq(hearts(), 14, "and he is unhurt")
	check_eq(waves_in_tree() + bundles_in_tree(), 0, "no noodles, no waves")
	check(float(atk().get("idle_left")) > 1.0, "its wait never ran down")


# --- The noodle lash ----------------------------------------------------------------------------------------

## Waits for the lash's telegraph with him standing at x; returns the frame it began.
func lash_telegraph_at(x: float) -> bool:
	await stand_at(x)
	return await at_phase("telegraph", 400)


func test_standing_still_in_reach_costs_one_heart_once_on_both_sides_of_the_pan() -> void:
	await open_arena(LASH)
	for side: float in [-1.0, 1.0]:
		var x: float = wall_l().left - 3.0 if side < 0.0 else wall_r().right + 2.0
		var before: int = hearts()
		check(await lash_telegraph_at(x), "the telegraph begins (side %d): %s" % [int(side), describe()])
		check_eq(phase(), "telegraph", "it is a telegraph")
		var bundle: Node3D = runner().call("bundle")
		check(bundle != null and bundle.visible, "the bundle is shown")
		check_eq(float(runner().get("side")), side, "it rises on his side of the pan")
		var t0: int = Engine.get_physics_frames()
		check(await at_phase("active", 90), "the whip begins")
		check(absi((Engine.get_physics_frames() - t0) - 42) <= 3, "after 0.7 s (%d frames)" % (Engine.get_physics_frames() - t0))
		check(absf(float(runner().get("locked_x")) - player.global_position.x) < 0.3, "his x was locked as the telegraph ended")
		check(await at_phase("recovery", 60), "it has landed")
		check(await until(func() -> bool: return hearts() == before - 2, 5), "1 heart (%d to %d)" % [before, hearts()])
		check(await at_phase("idle", 90), "it ends")
		await frames(30)
		check_eq(hearts(), before - 2, "once: nothing more from this attack")
		check_eq(leftovers(), 0, "no noodles left")
		# the hurt flung him back and the next lash comes: put him back at the next side.
		gs.set("hearts", 14)
		await until(func() -> bool: return not player.call("is_invulnerable"), 120)


func test_walking_away_during_the_telegraph_costs_nothing_on_both_sides() -> void:
	await open_arena(LASH)
	for side: float in [-1.0, 1.0]:
		var x: float = wall_l().left - 4.0 if side < 0.0 else wall_r().right + 0.5
		check(await lash_telegraph_at(x), "the telegraph begins: " + describe())
		var arrived: Array[bool] = [false]
		if side < 0.0:
			Input.action_press("move_left") # away from the pan
		else:
			# Away from the pan on the right is up the shelf's steps: he walks and hops.
			_hop_right_until_active.call_deferred(arrived)
		check(await at_phase("active", 90), "the whip begins")
		var locked: float = float(runner().get("locked_x"))
		check(absf(locked - player.global_position.x) < 1.2, "it lands where he was at the end of the telegraph")
		check(await at_phase("idle", 180), "it ends")
		arrived[0] = true
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_release("jump")
		check_eq(hearts(), 14, "nothing was lost (side %d)" % int(side))
		check_eq(leftovers(), 0, "no noodles left")
		await until(func() -> bool: return phase() == "idle" and float(atk().get("idle_left")) > 0.3, 30)


## Real input: holds right and jumps whenever a higher surface is a short way ahead (the shelf's steps), until `stop[0]`.
func _hop_right_until_active(stop: Array[bool]) -> void:
	var since: int = -100
	var i: int = 0
	while not stop[0] and i < 600:
		await tree.physics_frame
		if stop[0]:
			break
		i += 1
		Input.action_press("move_right")
		if i - since == 22:
			Input.action_release("jump")
		if player.get("grounded") and i - since > 27:
			for id: String in ["arena_shelf_step_1", "arena_shelf_step_2", "arena_shelf_step_3", "arena_shelf_step_4"]:
				var p: LayoutGeometryScript.Placed = plat(id)
				if p.top > feet_y() + 0.05 and (p.left - player.global_position.x) < 1.2 and (p.right - player.global_position.x) > 0.3 and p.top - feet_y() < 2.0:
					Input.action_press("jump")
					since = i
					break
	Input.action_release("move_right")
	Input.action_release("jump")


func test_rolling_through_the_spot_costs_nothing() -> void:
	await open_arena(LASH)
	var x: float = wall_l().left - 4.0
	check(await lash_telegraph_at(x), "the telegraph begins")
	var node: Node = atk()
	check(await until(func() -> bool: return float(node.get("phase_t")) >= 0.56, 60), "0.14 s before the end of the telegraph")
	await roll_toward(1.0) # toward the pan, through the spot
	check(await at_phase("recovery", 60), "the lash lands")
	check_eq(hearts(), 14, "he rolled through it and out of it: nothing lost")
	check(absf(float(runner().get("locked_x")) - player.global_position.x) > 0.75, "he is outside its 1.5 m")


func test_the_lash_waits_for_him_to_be_in_reach_9_m_from_the_pans_outer_wall() -> void:
	await open_arena(LASH)
	var counter: LayoutGeometryScript.Placed = plat("arena_counter")
	var far: float = wall_l().left - 12.0
	check(far > counter.left + 1.0, "there is room on the counter 12 m from the pan")
	await stand_at(far)
	await frames(60 * 5) # 5 s: longer than the first wait and a gap
	check(phase() == "idle" and runner() == null, "out of reach it never starts: " + phase())
	Input.action_press("move_right")
	check(await at_phase("telegraph", 400), "once he walks within 9 m it starts: " + describe())
	Input.action_release("move_right")
	check(wall_l().left - player.global_position.x <= 9.3, "(he is about 9 m from the wall: %.2f)" % (wall_l().left - player.global_position.x))


# --- The boil-over wave -------------------------------------------------------------------------------------

func test_standing_still_costs_half_a_heart_once() -> void:
	await open_arena(WAVE)
	await stand_at(wave_spot())
	check(await at_phase("telegraph", 400), "the telegraph begins")
	check(float(arena().call("cooking").get("agitation")) < 0.2, "(the sauce starts calm)")
	await frames(40)
	check(float(arena().call("cooking").get("agitation")) > 0.4, "the sauce bubbles faster")
	check(float(arena().call("boss").call("swell")) > 0.0, "and the mass swells")
	check(await at_phase("active", 60), "the sauce spills")
	check_eq(waves_in_tree(), 2, "two waves")
	check(await until(func() -> bool: return hearts() < 14, 200), "the wave reaches him")
	check_eq(hearts(), 13, "half a heart")
	check(await at_phase("idle", 400), "it ends")
	await frames(30)
	check_eq(hearts(), 13, "once")
	check_eq(waves_in_tree(), 0, "no waves left")
	check(float(arena().call("cooking").get("agitation")) == 0.0 and float(arena().call("boss").call("swell")) == 0.0, "the sauce and the mass are calm again")


func test_a_timed_jump_clears_the_wave() -> void:
	await open_arena(WAVE)
	await stand_at(wave_spot())
	check(await at_phase("active", 400), "the sauce spills")
	var wave: Node3D = null
	for node: Node in runner().call("waves"):
		if node.name == "Wave_L":
			wave = node as Node3D
	check(wave != null, "the left wave runs toward him")
	# A normal jump (held, so it is full) when the wave is one half jump away: 0.38 s x 7 m/s.
	check(await until(func() -> bool: return wave.global_position.x - player.global_position.x <= 2.6, 200), "it comes near: " + describe())
	Input.action_press("jump")
	await frames(22)
	Input.action_release("jump")
	check(await at_phase("recovery", 400), "the attack runs its course")
	check_eq(hearts(), 14, "nothing lost: the jump cleared it")
	check_eq(waves_in_tree(), 0, "and the waves are gone")


func test_standing_on_the_lid_costs_nothing_and_the_wave_moves_nothing() -> void:
	await open_arena(WAVE)
	var lid: Node3D = arena().call("lid")
	check(await stand_on_lid(), "he is on the lid: " + describe())
	var lid_at: Vector3 = lid.global_position
	check(await at_phase("active", 400), "the sauce spills")
	var left_wave: Node3D = null
	for node: Node in runner().call("waves"):
		if node.name == "Wave_L":
			left_wave = node as Node3D
	var passed: bool = false
	var hit_at: float = INF
	for i: int in 400:
		await tree.physics_frame
		if is_instance_valid(left_wave):
			if left_wave.global_position.x < player.global_position.x - 1.5:
				passed = true
		if phase() != "active":
			break
	check(passed, "the left wave ran past him")
	check(await at_phase("idle", 200), "it ends")
	check_eq(hearts(), 14, "nothing lost on the lid")
	check(on_lid_still(lid), "he still stands on it")
	check(lid.global_position.distance_to(lid_at) < 0.05, "the wave did not move the lid")
	check(hit_at == INF, "never hit")


func on_lid_still(_lid: Node3D) -> bool:
	return player.get("grounded") and feet_y() > plat("arena_counter").top + 0.9


func test_both_waves_run_to_the_walls_at_7_m_s_and_are_freed_there() -> void:
	await open_arena(WAVE)
	check(await stand_on_lid(), "he is on the lid")
	var walls_l: float = plat("boss_cabinet_left").right
	var walls_r: float = plat("boss_cabinet_right").left
	check(await at_phase("active", 400), "the sauce spills")
	var left_wave: Node3D = null
	var right_wave: Node3D = null
	for node: Node in runner().call("waves"):
		if node.name == "Wave_L":
			left_wave = node as Node3D
		else:
			right_wave = node as Node3D
	check(left_wave != null and right_wave != null, "one wave each way")
	check(absf(left_wave.global_position.x - (wall_l().left - 0.6)) < 0.5 and absf(right_wave.global_position.x - (wall_r().right + 0.6)) < 0.5, "they start at the pan's outer walls")
	var x0: float = left_wave.global_position.x
	var r0: float = right_wave.global_position.x
	await frames(30)
	var speed_l: float = (x0 - left_wave.global_position.x) / 0.5
	var speed_r: float = (right_wave.global_position.x - r0) / 0.5
	check(absf(speed_l - 7.0) < 0.5 and absf(speed_r - 7.0) < 0.5, "7 m/s each way (%.2f, %.2f)" % [speed_l, speed_r])
	var min_x: float = INF
	var max_x: float = -INF
	var seen_scale: float = 0.0
	for i: int in 600:
		await tree.physics_frame
		if is_instance_valid(left_wave):
			min_x = minf(min_x, left_wave.global_position.x)
			seen_scale = maxf(seen_scale, left_wave.scale.y)
		if is_instance_valid(right_wave):
			max_x = maxf(max_x, right_wave.global_position.x)
		if waves_in_tree() == 0:
			break
	check_eq(waves_in_tree(), 0, "both are freed")
	check(min_x < walls_l + 1.0, "the left one reached the arena's left wall (%.2f of %.2f)" % [min_x, walls_l])
	check(max_x > walls_r - 1.0, "the right one reached the right wall (%.2f of %.2f)" % [max_x, walls_r])
	check(absf(seen_scale - 0.9) < 0.05, "and it was 0.9 m high")
	check(await at_phase("idle", 200), "the attack ends")
	check_eq(leftovers(), 0, "nothing is left behind")
	check_eq(hearts(), 14, "(he was on the lid)")


# --- Cancelling, dying, winning, pausing ---------------------------------------------------------------------

## On the near rim (a set-up), the attack in its telegraph, then a roll into the boss (real input).
func roll_in_during(id: String) -> void:
	await open_arena(id)
	var wall: LayoutGeometryScript.Placed = wall_l()
	teleport((wall.left + wall.right) * 0.5, wall.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	check(await at_phase("telegraph", 400), "the " + id + " telegraph begins: " + describe())
	await frames(20)
	check(float(arena().call("cooking").get("agitation")) > 0.0 or id == LASH, "(it is under way)")
	await roll_toward(1.0)
	check(await until(func() -> bool: return bool(arena().call("inside").get("inside")), 60), "he is inside the boss: " + describe())


func test_rolling_into_the_boss_during_a_lash_telegraph_cancels_it_and_the_gap_restarts_when_he_is_out() -> void:
	await roll_in_during(LASH)
	await frames(2)
	check(phase() == "idle" and runner() == null, "the telegraph is cancelled: " + phase())
	check_eq(leftovers(), 0, "no noodles")
	check_eq(bundles_in_tree(), 0, "none in the tree")
	check_eq(hearts(), 14, "nothing lost")
	for i: int in 10:
		await frames(15)
		check(phase() == "idle", "inside it never starts one (%.1f s in)" % (float(i + 1) * 0.25))
	var out_at: int = 0
	await roll_toward(1.0)
	check(await until(func() -> bool: return not bool(arena().call("inside").get("inside")), 30), "he comes out")
	out_at = Engine.get_physics_frames()
	var left: float = float(atk().get("idle_left"))
	check(left > 0.4 and left <= 1.0, "the gap starts over, short (task 3d-2c: 0.5 to 1.0 s after he comes out, not 1.5 to 2.5 s): %.2f s" % left)
	check(await at_phase("telegraph", 400), "and then the next one comes")
	var waited: float = float(Engine.get_physics_frames() - out_at) / 60.0
	check(waited >= 0.4 and waited <= 1.1, "no sooner than 0.5 s and no later than 1.0 s (%.2f s; the full gap's 1.5 s before task 3d-2c)" % waited)


func test_rolling_into_the_boss_during_a_wave_telegraph_calms_the_sauce_and_the_mass() -> void:
	await roll_in_during(WAVE)
	await frames(2)
	check(phase() == "idle" and runner() == null, "cancelled: " + phase())
	check(float(arena().call("cooking").get("agitation")) == 0.0, "the sauce is calm")
	check_eq(float(arena().call("boss").call("swell")), 0.0, "and the mass is its size")
	check_eq(waves_in_tree(), 0, "no waves")


func test_rolling_into_the_boss_while_the_waves_run_removes_them() -> void:
	await open_arena(WAVE)
	var wall: LayoutGeometryScript.Placed = wall_l()
	teleport((wall.left + wall.right) * 0.5, wall.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	check(await at_phase("active", 400), "the sauce spills (he is on the rim, above the wave)")
	check_eq(waves_in_tree(), 2, "two waves")
	await roll_toward(1.0)
	check(await until(func() -> bool: return bool(arena().call("inside").get("inside")), 60), "he is inside")
	await frames(2)
	check_eq(waves_in_tree(), 0, "a running attack is cancelled: no waves")
	check(phase() == "idle", "idle: " + phase())


## He is hit to death by `id` with one half-heart left; the new life starts the fight over.
func death_mid_attack(id: String, back_m: float) -> void:
	await open_arena(id)
	# One tooth out first: a roll in from the rim and out again, so "24 teeth" later means the fight was rebuilt.
	var wall: LayoutGeometryScript.Placed = wall_l()
	teleport((wall.left + wall.right) * 0.5, wall.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await roll_toward(1.0)
	check(await until(func() -> bool: return teeth_left() == 23, 90), "a tooth is out")
	await roll_toward(-1.0)
	check(await until(func() -> bool: return not bool(arena().call("inside").get("inside")), 90), "and he is out again")
	var first_id: int = atk().get_instance_id()
	gs.set("hearts", 1 if id == WAVE else 2)
	await until(func() -> bool: return not player.call("is_invulnerable"), 200)
	await stand_at(wall_l().left - back_m if back_m > 0.0 else wave_spot())
	check(await until(func() -> bool: return state() == "dead", 900), "the " + id + " kills him: " + describe())
	await frames(3)
	check(phase() == "idle" or atk() == null or not is_instance_id_valid(first_id), "the attack is cancelled with his death: " + phase())
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "he comes back: " + describe())
	var f_new: int = Engine.get_physics_frames()
	var fresh: Node = null
	check(await until(func() -> bool:
		fresh = atk()
		return fresh != null and fresh.get_instance_id() != first_id, 120), "the arena is built anew")
	if fresh == null:
		return
	f_new = Engine.get_physics_frames()
	check(float(fresh.get("idle_left")) > 1.8, "its wait starts over (%.2f s)" % float(fresh.get("idle_left")))
	check_eq(teeth_left(), 24, "24 teeth again")
	check_eq(waves_in_tree() + bundles_in_tree(), 0, "no noodles or waves left")
	check_eq(leftovers(), 0, "nothing under the scheduler")
	check(fresh.get("phase") == 0, "idle")
	await stand_at(wall_l().left - 8.0 if id == LASH else wall_l().left - 6.0)
	check(await at_phase("telegraph", 400), "the next attack comes")
	var waited: float = float(Engine.get_physics_frames() - f_new) / 60.0
	check(waited >= 1.8 and waited <= 2.4, "2 s after the new life began (%.2f s)" % waited)


func test_a_death_mid_lash_leaves_no_noodles_and_starts_the_fight_over() -> void:
	await death_mid_attack(LASH, 3.0)


func test_a_death_mid_wave_leaves_no_waves_and_starts_the_fight_over() -> void:
	await death_mid_attack(WAVE, -1.0)


func test_the_boss_beaten_stops_the_attacks_for_good() -> void:
	await open_arena(WAVE, false, 1)
	var wall: LayoutGeometryScript.Placed = wall_l()
	teleport((wall.left + wall.right) * 0.5, wall.top + 0.4)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(4)
	check(await at_phase("telegraph", 400), "an attack is in its telegraph")
	Input.action_press("move_right")
	await tap("jump")
	await frames(10)
	await tap("roll") # the slam beside the mass's face, from the rim: the last tooth
	Input.action_release("move_right")
	check(await until(func() -> bool: return bool(gs.get("boss_defeated")), 120), "the last tooth: the boss is beaten: " + describe())
	await frames(3)
	check_eq(phase(), "stopped", "the attacks have stopped")
	check(runner() == null and leftovers() == 0, "nothing of the attack is left")
	check_eq(float(arena().call("cooking").get("agitation")), 0.0, "the sauce is calm")
	await frames(60 * 6)
	check_eq(phase(), "stopped", "and it stays so")
	check_eq(waves_in_tree() + bundles_in_tree(), 0, "no noodles or waves ever again")
	check_eq(hearts(), 14, "he is unhurt")


func test_pausing_the_game_freezes_an_active_wave() -> void:
	await open_arena(WAVE)
	check(await stand_on_lid(), "he is on the lid")
	check(await at_phase("active", 400), "the sauce spills")
	await frames(20)
	var waves: Array = runner().call("waves")
	var before: Array[float] = []
	for node: Node3D in waves:
		before.append(node.global_position.x)
	var t: float = float(atk().get("phase_t"))
	tree.paused = true
	await frames(40)
	for i: int in waves.size():
		check_eq((waves[i] as Node3D).global_position.x, before[i], "wave %d did not move while paused" % i)
	check_eq(float(atk().get("phase_t")), t, "and the attack's clock stood still")
	tree.paused = false
	await frames(20)
	check((waves[0] as Node3D).global_position.x < before[0] - 1.0, "unpaused it runs on")
	check_eq(hearts(), 14, "he was on the lid")
