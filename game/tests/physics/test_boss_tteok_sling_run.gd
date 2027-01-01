extends "res://tests/physics/boss_shell_base.gd"
## Task 3d-5c (the rice-cake sling, Phase 2), in the real arena with real input and NO teleport (boss_shell_base.gd). The attack is forced (--boss-attack=tteok_sling: it also starts phase 2 with the shell held
## MELTED). Two thick cheese strands stretch into a slingshot on his side of the mass with a rice cake pulled back in it for 1.0 s; the aim follows him and locks 0.3 s before the shot. Two shots leave 0.7 s apart,
## each with its own lock, each flying flat and fast (24 m/s) at the locked point: standing still costs a heart (once: the scheduler's one hurt per attack), a timed jump costs nothing, and so does moving after the
## lock. They land through the spat-rice-cake pool: hot, then cool, at most 3 lying around, and a ground roll into a cool one knocks it back as before. A blind boss aims at a spot 4 m or more from him. A death
## leaves nothing behind.
## SET-UP (not movement): the blind test tops up his sauce (`add_sauce`) for two flicks, the death test calls `kill_him()`.

const SAUCE_TOP_UP: int = 4


func sling_nodes() -> int:
	var n: int = 0
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.has_meta("kind") and String(node.get_meta("kind")).begins_with("cheese_sling"):
			n += 1
	return n


func flying() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: MeshInstance3D in spat().call("nodes"):
		if String(n.get_meta("state")) == "flying":
			out.append(n)
	return out


func sight() -> Node:
	return arena().call("sight")


func started_log() -> Array[int]:
	var count: Array[int] = [0]
	atk().connect("attack_started", func(_id: String) -> void: count[0] += 1)
	return count


func attack_over(max_frames: int = 900) -> bool:
	return await until(func() -> bool: return phase() == "idle" and runner() == null, max_frames)


## Blinds him with two real flicks from the lid (2.5 m from its right edge: in the flick's 8 m), and lets the scheduler go.
func blind_and_release() -> bool:
	gs.call("add_sauce", SAUCE_TOP_UP) # (a set-up: sauce for two flicks)
	if not await get_on_lid(2.5):
		return false
	await tap("sauce_attack")
	await frames(30)
	await frames(10)
	await tap("sauce_attack")
	await frames(30)
	if not bool(sight().call("is_blind")):
		return false
	release()
	return true


func test_standing_still_costs_one_heart_once_the_aim_locks_0_3_s_before_each_shot_and_they_fly_at_24_m_s() -> void:
	await open_arena("tteok_sling", true, -1, false, "")
	check_eq(shell_state(), MELTED, "--boss-attack=tteok_sling starts phase 2 with the shell MELTED")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var hearts_before: int = hearts()
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	check_eq(runner().get("side"), -1.0, "the sling is on his side of the mass (the left)")
	check_eq(runner().call("strand_nodes").size(), 4, "two arms and two strands")
	check(bool(runner().call("loaded_node").visible), "a rice cake is pulled back in it")
	var real: Vector2 = runner().call("loaded_node").get_meta("real_cm")
	check(real == Vector2(5.0, 1.5), "5 x 1.5 cm (real size)")
	check(not bool(runner().get("locked")), "the aim has not locked yet")
	var frames_left: int = 0
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the aim locks")
	var lock_frame: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return phase() == "active", 60), "then the shot comes")
	frames_left = Engine.get_physics_frames() - lock_frame
	check(absi(frames_left - 18) <= 3, "0.3 s after the lock (%d frames)" % frames_left)
	var lock: Vector3 = runner().get("lock_point")
	check(absf(lock.x - player.global_position.x) < 0.3, "it is locked on where he stands (%.2f, him %.2f)" % [lock.x, player.global_position.x])
	check_eq(int(runner().get("locks")), 1, "one lock for the first shot")
	check(await until(func() -> bool: return flying().size() >= 1, 10), "the first rice cake is in the air")
	var shot: MeshInstance3D = flying()[0]
	var prev: Vector3 = shot.global_position
	var speeds: Array[float] = []
	for i: int in 6:
		await tree.physics_frame
		if String(shot.get_meta("state")) != "flying":
			break
		speeds.append(shot.global_position.distance_to(prev) * 60.0)
		prev = shot.global_position
	var mean: float = 0.0
	for v: float in speeds:
		mean += v
	mean = mean / maxf(float(speeds.size()), 1.0)
	check(speeds.size() >= 2 and absf(mean - 24.0) < 3.0, "it flies at 24 m/s (%.1f over %d frames)" % [mean, speeds.size()])
	check(await until(func() -> bool: return hearts() < hearts_before, 60), "it hits: " + describe())
	check_eq(hearts(), hearts_before - 2, "a heart")
	check(await attack_over(), "the attack ends: " + phase())
	check_eq(hearts(), hearts_before - 2, "once: the second shot cost nothing more")
	check_eq(sling_nodes(), 0, "no strand is left")
	check(int(spat().call("nodes").size()) >= 2, "both rice cakes are in the pool (%d)" % int(spat().call("nodes").size()))


func test_a_timed_jump_costs_nothing_and_so_does_moving_after_the_lock() -> void:
	await open_arena("tteok_sling", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	var hearts_before: int = hearts()
	var started: Array[int] = started_log()
	release()
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	var seen: Dictionary = {}
	var jumped_at: int = -100
	for i: int in 900:
		await tree.physics_frame
		for n: MeshInstance3D in spat().call("nodes"):
			seen[n.name] = true
		if i - jumped_at == 26:
			Input.action_release("jump")
		var close: bool = false
		for n: MeshInstance3D in flying():
			close = close or absf(n.global_position.x - player.global_position.x) < 6.0
		# (a shot locked on him in the air flies over him once he is down: only one locked at his feet is jumped)
		var at_feet: bool = runner() != null and (runner().get("lock_point") as Vector3).y < lid_span().z + 1.0
		if close and at_feet and bool(player.get("grounded")) and i - jumped_at > 30:
			Input.action_press("jump")
			jumped_at = i
		if phase() == "idle" and runner() == null and started[0] >= 1:
			break
	Input.action_release("jump")
	check(jumped_at > -100, "he jumped when a rice cake came")
	check(seen.size() >= 2, "both shots flew (%d)" % seen.size())
	check_eq(hearts(), hearts_before, "no heart lost: " + describe())
	# moving after the lock: the second attack, walking away the moment the aim locks
	check(await until(func() -> bool: return phase() == "telegraph", 900), "the next attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the aim locks")
	var lock_x: float = (runner().get("lock_point") as Vector3).x
	Input.action_press("move_left")
	await frames(24)
	Input.action_release("move_left")
	check(absf(player.global_position.x - lock_x) > 1.5, "he has moved on from the locked point (%.2f from it)" % absf(player.global_position.x - lock_x))
	check_eq(hearts(), hearts_before, "still nothing lost: " + describe())


func test_they_land_hot_then_cool_never_more_than_3_lie_around_and_a_roll_knocks_a_cool_one_back() -> void:
	await open_arena("tteok_sling", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	hold()
	release()
	var max_lying: int = 0
	var hot_seen: bool = false
	var cool_seen: bool = false
	for i: int in 2400:
		await tree.physics_frame
		max_lying = maxi(max_lying, int(spat().call("lying_count")))
		for n: MeshInstance3D in spat().call("lying"):
			hot_seen = hot_seen or bool(n.get_meta("hot"))
			cool_seen = cool_seen or not bool(n.get_meta("hot"))
		if hearts() <= 4:
			gs.set("hearts", 14) # (keeps the run going: the damage is not what is measured)
		if int(spat().call("lying_count")) >= 3 and cool_seen and phase() == "idle":
			break
	check(hot_seen, "they land hot")
	check(cool_seen, "and cool after a second")
	check(max_lying <= 3, "never more than 3 lie around (%d)" % max_lying)
	hold()
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 180)
	var target: MeshInstance3D = null
	for n: MeshInstance3D in spat().call("lying"):
		if not bool(n.get_meta("hot")) and (target == null or absf(n.global_position.x - player.global_position.x) < absf(target.global_position.x - player.global_position.x)):
			target = n
	check(target != null, "a cool one lies there")
	if target == null:
		return
	var s: Vector3 = lid_span()
	var from: float = target.global_position.x + 3.0
	var dir: float = -1.0
	if from > s.y - 0.3:
		from = target.global_position.x - 3.0
		dir = 1.0
	check(await walk_to(from), "he walks to 3 m from it: " + describe())
	var knocked: bool = false
	await roll_toward(dir)
	for i: int in 60:
		await tree.physics_frame
		for n: MeshInstance3D in spat().call("nodes"):
			knocked = knocked or String(n.get_meta("state")) == "knocked"
	check(knocked, "the roll knocked it back toward the mouth as before")


func test_blind_he_can_stand_still_through_the_sling_and_the_shots_aim_at_least_4_m_away() -> void:
	await open_arena("tteok_sling", true, -1, false, "")
	check(await blind_and_release(), "blind, on the lid, the scheduler let go: " + describe())
	var hearts_before: int = hearts()
	var x: float = player.global_position.x
	check(await until(func() -> bool: return phase() == "telegraph", 400), "the attack starts: " + describe())
	check(await until(func() -> bool: return bool(runner().get("locked")), 90), "the aim locks")
	var lock: Vector3 = runner().get("lock_point")
	check(absf(lock.x - x) >= 4.0 - 0.01, "it is locked %.2f m from him" % absf(lock.x - x))
	check(await attack_over(), "it ends: " + describe())
	check_eq(hearts(), hearts_before, "standing still cost nothing")
	check(bool(sight().call("is_blind")), "(he was blind through it)")


func test_a_death_mid_attack_leaves_nothing_behind() -> void:
	await open_arena("tteok_sling", true, -1, false, "")
	check(await get_on_lid(5.4), "on the lid: " + describe())
	release()
	check(await until(func() -> bool: return phase() == "active", 400), "the shots begin: " + describe())
	await kill_him()
	await frames(30)
	check_eq(sling_nodes(), 0, "no strand is left")
	check_eq(int(spat().call("nodes").size()), 0, "no rice cake is left")
	check_eq(phase(), "idle", "idle")
