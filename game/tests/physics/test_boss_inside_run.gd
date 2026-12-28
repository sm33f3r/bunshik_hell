extends "res://tests/physics/arena_attack_base.gd"
## Task 3d-2c: the attack inside the boss and the clench, in the real arena with real input and no teleport (arena_attack_base.gd: he hops onto the lid, over it, onto a pan rim; the right of the pan is
## reached by rolling through the boss). Jump then roll with gaps of 0, 0.05, 0.1, 0.2 and 0.3 s (starting 0.1 to 1.0 s after he is in) is the mid-air roll and knocks 2 teeth, from both sides; a roll up to 0.15 s
## before the jump counts too; a roll on the ground alone is the exit, at most 0.15 s after the press; two attacks fit in one visit and he can jump again the moment he lands; the meter fills in 5 s; the
## mouth clenches for 4 s when he is out (a roll bounces off, a slam and a knocked-back 떡 still take a tooth, the next attack starts within 1 s of his coming out, a death clears it); the front of the mass is
## see-through inside, his ghost is outlined, a hit jolts the mouth, and the jump and roll hint shows until his first mid-air roll of the session.
## (Two set-ups poke a number and say so: the boss beaten, and the session's "first attack" flag, reset in after_each.)

const BossInsideScript := preload("res://hazards/boss_inside.gd")
const GlyphsScript := preload("res://systems/action_glyphs.gd")

var _impacts: int = 0
var _bounces: int = 0
var _exits: int = 0
var _left_frame: int = -1


func after_each() -> void:
	BossInsideScript.reset_session()
	await super()


func inside_node() -> Node:
	return arena().call("inside")


func is_in() -> bool:
	var node: Node = inside_node()
	return node != null and bool(node.get("inside"))


func boss() -> Node:
	return arena().call("boss")


func _on_air() -> void:
	_impacts += 1


func _on_bounce(_side: float) -> void:
	_bounces += 1


func _on_left(_side: float) -> void:
	_exits += 1
	_left_frame = Engine.get_physics_frames()


func listen() -> void:
	_impacts = 0
	_bounces = 0
	_exits = 0
	for pair: Array in [["air_rolled", "_on_air"], ["bounced", "_on_bounce"], ["left", "_on_left"]]:
		if not inside_node().is_connected(pair[0], Callable(self, pair[1])):
			inside_node().connect(pair[0], Callable(self, pair[1]))


## Real input: `first` is pressed, `gap_f` physics frames later `second` (0 = the same frame), and both let go two frames after that.
func press_gap(first: String, second: String, gap_f: int) -> void:
	Input.action_press(first)
	if gap_f > 0:
		await frames(gap_f)
	Input.action_press(second)
	await frames(2)
	Input.action_release(first)
	Input.action_release(second)


## On the pan's near (left) or far (right) rim, from the debug start: over the lid, and for the right side through the boss.
func reach_rim(left: bool) -> bool:
	if not await get_on_lid(2.5):
		return false
	if left:
		if not await get_off_lid_right(1.2):
			return false
		if not await over_the_cup(1.0):
			return false
	elif not await get_right_of_pan():
		return false
	else:
		await settle()
		if not await wait_open(): # (rolling through the boss clenched its mouth: it opens 4 s after he came out)
			return false
	return await on_rim(left)


func on_rim(left: bool) -> bool:
	var rim: LayoutGeometryScript.Placed = wall_l() if left else wall_r()
	if left:
		return await hop_onto(rim.left, rim.right, rim.top, 1.0)
	return await hop_onto(rim.left, rim.right, rim.top, -1.0)


func roll_in(left: bool) -> bool:
	await roll_toward(1.0 if left else -1.0)
	return await until(func() -> bool: return is_in(), 60)


## A ground roll with nothing else: the exit. True when he is out.
func roll_out() -> bool:
	await tap("roll")
	return await until(func() -> bool: return not is_in(), 30)


## He is out and has stopped rolling.
func settle() -> void:
	await until(func() -> bool: return player.get("grounded") and state() != "roll", 90)
	await frames(8)


## The clench is over (4 s after he came out), the mouth open.
func wait_open() -> bool:
	return await until(func() -> bool: return not bool(fight_node().call("is_clenched")), 400)


## One visit, in and out: in from the rim, `start_f` frames inside, then the jump and (after `gap_f` frames) the roll, to the end of the attack. Returns the teeth it cost (the roll in counts).
func attack_visit(left: bool, start_f: int, gap_f: int, roll_first: bool = false) -> Dictionary:
	var before: int = teeth_left()
	if not await roll_in(left):
		return {"ok": false}
	listen()
	await frames(start_f)
	if roll_first:
		await press_gap("roll", "jump", gap_f)
	else:
		await press_gap("jump", "roll", gap_f)
	var impact: bool = await until(func() -> bool: return _impacts == 1, 90)
	var still_in: bool = is_in()
	await until(func() -> bool: return not bool(inside_node().get("airborne")), 90)
	return {"ok": true, "impact": impact, "cost": before - teeth_left(), "inside": still_in and is_in(), "impacts": _impacts}


## After a visit: out by a ground roll, the clench over, back on the rim. True when he stands on it.
func back_on_rim(left: bool) -> bool:
	if is_in():
		if not await roll_out():
			return false
		await settle()
		if not await wait_open():
			return false
	return await on_rim(left)


# --- Part 1 and 2: jump then roll, every gap, both sides -----------------------------------------------------

func gap_visits(left: bool) -> void:
	var side: String = "left" if left else "right"
	# (start after the roll in, gap between the two presses), in physics frames: 6 = 0.1 s, 60 = 1.0 s; gaps 0, 0.05, 0.1, 0.2, 0.3 s.
	var plan: Array[Vector2i] = [Vector2i(6, 0), Vector2i(6, 3), Vector2i(6, 6), Vector2i(24, 12), Vector2i(42, 18), Vector2i(60, 18)]
	check(await reach_rim(left), "on the %s rim: %s" % [side, describe()])
	for step: Vector2i in plan:
		var label: String = "%s rim, %d frames in, %d frames between the presses" % [side, step.x, step.y]
		var result: Dictionary = await attack_visit(left, step.x, step.y)
		check(bool(result.get("ok", false)), "%s: he is in" % label)
		check(bool(result.get("impact", false)), "%s: the mid-air roll reaches the teeth" % label)
		check_eq(int(result.get("cost", -1)), 3, "%s: the roll in (1) and the mid-air roll (2): 3 teeth in all" % label)
		check(bool(result.get("inside", false)), "%s: still inside, not out (it was the mid-air roll, not an exit)" % label)
		check(await back_on_rim(left), "%s: out and back on the rim" % label)


func test_jump_then_roll_with_every_gap_is_the_mid_air_roll_and_two_teeth_from_the_left() -> void:
	await open_arena("", true)
	fight_node().set("order_done", true) # (set-up: the cheese order, task 3d-4, starts at 12 teeth and would interrupt these visits; this test is about the attack inside, so its scene is off)
	await gap_visits(true)


func test_jump_then_roll_with_every_gap_is_the_mid_air_roll_and_two_teeth_from_the_right() -> void:
	await open_arena("", true)
	fight_node().set("order_done", true) # (set-up: the cheese order, task 3d-4, starts at 12 teeth and would interrupt these visits; this test is about the attack inside, so its scene is off)
	await gap_visits(false)


func test_a_roll_up_to_015_s_before_the_jump_counts_as_the_mid_air_roll_and_a_later_one_is_the_exit() -> void:
	await open_arena("", true)
	fight_node().set("order_done", true) # (set-up: the cheese order, task 3d-4, starts at 12 teeth and would interrupt these visits; this test is about the attack inside, so its scene is off)
	check(await reach_rim(true), "on the near rim: " + describe())
	for gap: int in [0, 3, 6, 8]:
		var result: Dictionary = await attack_visit(true, 12, gap, true)
		check(bool(result.get("impact", false)) and int(result.get("cost", -1)) == 3, "the roll %d frames before the jump: the mid-air roll, 2 teeth (cost %s)" % [gap, result.get("cost")])
		check(bool(result.get("inside", false)), "and he is still inside")
		check(await back_on_rim(true), "back on the rim")
	# 0.25 s apart is two things: the roll is the exit, and the jump comes too late.
	check(await roll_in(true), "in once more")
	listen()
	await frames(12)
	var before: int = teeth_left()
	await press_gap("roll", "jump", 15)
	check(await until(func() -> bool: return _exits == 1, 30), "a roll with no jump inside 0.15 s is the exit")
	await frames(60)
	check_eq(teeth_left(), before, "and knocks nothing")
	check_eq(_impacts, 0, "no mid-air roll")


func test_a_ground_roll_exits_at_most_015_s_after_the_press_and_knocks_nothing() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	listen()
	await frames(20)
	var teeth: int = teeth_left()
	var t0: int = Engine.get_physics_frames()
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	check(await until(func() -> bool: return _exits == 1, 30), "he is out")
	var frames_later: int = Engine.get_physics_frames() - t0
	check(frames_later <= 12, "within 0.15 s of the press (and 2 frames): %d frames" % frames_later)
	check_eq(teeth_left(), teeth, "no tooth")
	check_eq(hearts(), 14, "unhurt")


# --- Two attacks in a visit, jumping again, the normal 0.6 s after a hit -----------------------------------

func test_two_attacks_fit_in_one_visit_he_jumps_again_the_moment_he_lands_and_a_hit_keeps_the_normal_06_s() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	listen()
	await frames(12)
	await press_gap("jump", "roll", 3)
	check(await until(func() -> bool: return _impacts == 1, 60), "the first mid-air roll reaches the teeth")
	check_eq(teeth_left(), 21, "the roll in (1) and the first attack (2): 21")
	check(fight_node().call("is_invulnerable"), "the mouth cannot be hurt for the normal 0.6 s now")
	# A second roll in the same hop, inside that 0.6 s: nothing.
	await tap("roll")
	await until(func() -> bool: return _impacts == 2 or not inside_node().get("airborne"), 60)
	check_eq(teeth_left(), 21, "a second mid-air roll within 0.6 s of a hit knocks nothing")
	check(await until(func() -> bool: return not bool(inside_node().get("airborne")), 90), "he lands: " + describe())
	# He can jump the moment he lands: the very next press is a hop.
	Input.action_press("jump")
	await frames(3)
	check(bool(inside_node().get("airborne")), "he hops again at once: no lock after the landing")
	Input.action_release("jump")
	await frames(2)
	await tap("roll")
	check(await until(func() -> bool: return _impacts >= 3 or teeth_left() < 21, 90), "the second mid-air roll reaches the teeth")
	check_eq(teeth_left(), 19, "two attacks in one visit: 19 teeth")
	check(is_in(), "still inside")
	check(float(fight_node().get("absorb")) < 0.6, "and the meter is not full (%.2f)" % float(fight_node().get("absorb")))
	check_eq(hearts(), 14, "unhurt")


# --- The meter -----------------------------------------------------------------------------------------------

func test_the_meter_fills_in_5_s_and_drains_at_twice_the_speed() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	var node: Node = fight_node()
	var start: int = Engine.get_physics_frames()
	await frames(118)
	var two_s: float = float(node.get("absorb"))
	check(two_s > 0.36 and two_s < 0.44, "after 2 s: two fifths (%.2f)" % two_s)
	check(await roll_out(), "out")
	var t0: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return float(node.get("absorb")) <= 0.0, 240), "it drains to 0")
	var drain_s: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(drain_s > 0.8 and drain_s < 1.2, "in about 1 s: twice as fast as it filled (%.2f s)" % drain_s)
	check(await wait_open(), "the mouth opens")
	check(await on_rim(true), "on the rim again")
	check(await roll_in(true), "in again: " + describe())
	var again: int = Engine.get_physics_frames()
	check(await until(func() -> bool: return float(node.get("absorb")) >= 1.0, 420), "this time he stays in until it is full")
	var fill_s: float = float(Engine.get_physics_frames() - again) / 60.0
	check(absf(fill_s - 5.0) < 0.25, "full about 5.0 s after the roll in (%.2f s)" % fill_s)
	check(start > 0, "(timing taken from real frames)")
	check(await until(func() -> bool: return state() == "dead", 120), "then he melts and dies: " + describe())


# --- The clench -------------------------------------------------------------------------------------------

func test_the_mouth_clenches_for_4_s_a_roll_in_bounces_off_and_it_opens_after_a_wobble() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	listen()
	await frames(20)
	check(not bool(fight_node().call("is_clenched")), "while he is inside the mouth is open")
	check(await roll_out(), "out: " + describe())
	check(bool(fight_node().call("is_clenched")), "the mouth clenches")
	await frames(20)
	check(float(boss().call("clench_amount")) > 0.99, "the two rows of teeth are shut")
	var teeth: Array[MeshInstance3D] = boss().call("teeth")
	var upper: float = -INF
	var lower: float = INF
	for tooth: MeshInstance3D in teeth:
		if not tooth.visible:
			continue
		if String(tooth.get_meta("row")) == "upper":
			upper = maxf(upper, tooth.position.y)
		else:
			lower = minf(lower, tooth.position.y)
	var length: float = 5.0 * 0.1745
	check(upper - lower < length * 1.1, "(upper row's middle %.2f, lower row's %.2f: they meet)" % [upper, lower])
	await settle()
	var before: int = teeth_left()
	check(await on_rim(true), "back on the rim: " + describe())
	await roll_toward(1.0)
	await frames(50)
	check_eq(_bounces, 1, "the roll into the clenched mouth bounced him off")
	check(not is_in(), "no entry")
	check_eq(teeth_left(), before, "no tooth")
	check_eq(hearts(), 14, "no damage")
	check(await until(func() -> bool: return player.get("grounded"), 60), "he lands: " + describe())
	var rim: LayoutGeometryScript.Placed = wall_l()
	check(player.global_position.x > rim.left and player.global_position.x < rim.right and on_top_of("arena_pan_wall_l"), "back on the rim (x %.2f in %.2f to %.2f)" % [player.global_position.x, rim.left, rim.right])
	# The wobble in its last 0.5 s, then it opens 4.0 s after he came out.
	var first_wobble: int = -1
	var open_at: int = -1
	for i: int in 400:
		await tree.physics_frame
		if first_wobble < 0 and bool(boss().call("is_wobbling")):
			first_wobble = Engine.get_physics_frames() - _left_frame
		if not bool(fight_node().call("is_clenched")):
			open_at = Engine.get_physics_frames() - _left_frame
			break
	check(first_wobble >= 200 and first_wobble <= 215, "the teeth wobble in the last 0.5 s, before it opens (from frame %d of 240)" % first_wobble)
	check(absi(open_at - 240) <= 4, "it opens 4.0 s after he came out (%d frames)" % open_at)
	await frames(20)
	check(float(boss().call("clench_amount")) < 0.01 and not bool(boss().call("is_wobbling")), "the rows are apart again")
	await roll_toward(1.0)
	check(await until(func() -> bool: return is_in(), 60), "and he can go in: " + describe())
	check_eq(teeth_left(), before - 1, "with the tooth the roll in knocks")


func test_a_slam_on_the_face_still_takes_a_tooth_during_the_clench() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	await frames(40)
	check(await roll_out(), "out")
	await settle()
	check(bool(fight_node().call("is_clenched")), "the mouth is clenched")
	check(await on_rim(true), "back on the rim: " + describe())
	var before: int = teeth_left()
	Input.action_press("move_right")
	await frames(20)
	await tap("jump")
	await frames(10)
	await tap("roll")
	Input.action_release("move_right")
	check(await until(func() -> bool: return teeth_left() == before - 1, 90), "a slam on the face during the clench: one tooth: %d of %d" % [teeth_left(), before])
	check(bool(fight_node().call("is_clenched")), "(it was still clenched)")
	check(not is_in(), "(and a slam does not take him in)")


func test_a_cool_tteok_knocked_back_during_the_clench_takes_a_tooth() -> void:
	await open_arena(SPIT, true)
	check(await get_on_lid(2.5), "on the lid: " + describe())
	check(await get_off_lid_right(1.2), "on the counter beside the lid: " + describe())
	# The water cup of task 3d-3a would stand in the way of the roll back: a real roll into it tips it (it lies flat and is not solid for 25 s), and the limp noodles dry within 8 s (the clench needs them firm).
	var cup_node: Node = arena().call("water_cup")
	await roll_toward(1.0)
	check(await until(func() -> bool: return not bool(cup_node.call("is_standing")), 30), "he tips the water cup")
	check(await until(func() -> bool: return bool(fight_node().call("is_limp")), 60), "the water lands: the noodles hang limp")
	check(await until(func() -> bool: return not bool(fight_node().call("is_limp")), 700), "and the noodles dry: " + describe())
	await settle()
	release()
	check(await at_phase("telegraph", 400), "the spit begins")
	check(await until(func() -> bool: return phase() == "idle" and runner() == null, 900), "it ends")
	hold()
	var lying: Array = spat().call("lying")
	check(lying.size() >= 1, "떡 lie around: %d" % lying.size())
	var last: MeshInstance3D = lying.back()
	check(await until(func() -> bool: return not bool(last.get_meta("hot")), 120), "they are cool")
	await until(func() -> bool: return not player.call("is_invulnerable") and player.get("grounded"), 120)
	check(await on_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	await frames(20)
	var teeth_in: int = teeth_left()
	check(await roll_out(), "out")
	check(bool(fight_node().call("is_clenched")), "the mouth is clenched")
	await settle()
	var target: MeshInstance3D = null
	for n: MeshInstance3D in spat().call("lying"):
		if target == null or absf(n.global_position.x - player.global_position.x) < absf(target.global_position.x - player.global_position.x):
			target = n
	check(target != null, "one lies near him")
	if target == null:
		return
	var s: Vector3 = lid_span()
	var dir: float = 1.0 if target.global_position.x > player.global_position.x else -1.0
	var from: float = clampf(target.global_position.x - dir * 1.0, s.y + 0.6, wall_l().left - 0.7)
	check(await walk_to(from, 0.3), "he steps to about 1 m from it: " + describe())
	dir = 1.0 if target.global_position.x > player.global_position.x else -1.0
	check(bool(fight_node().call("is_clenched")), "(the clench is still on)")
	await roll_toward(dir)
	check(await until(func() -> bool: return teeth_left() == teeth_in - 1, 90), "the 떡 is knocked back into the mouth during the clench: a tooth (%d of %d)" % [teeth_left(), teeth_in])


func test_the_next_attack_starts_within_a_second_of_his_coming_out_and_the_clench_goes_with_a_death() -> void:
	await open_arena(LASH, true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	release()
	await frames(100)
	check_eq(phase(), "idle", "no attack starts while he is inside")
	listen()
	check(await roll_out(), "out")
	check(await at_phase("telegraph", 90), "an attack telegraph begins")
	var gap_s: float = float(Engine.get_physics_frames() - _left_frame) / 60.0
	check(gap_s > 0.45 and gap_s < 1.05, "0.5 to 1.0 s after he came out, not the full 1.5 to 2.5 s (%.2f s)" % gap_s)
	check(bool(fight_node().call("is_clenched")), "the mouth is clenched")
	hold()
	await kill_him()
	check(not bool(fight_node().call("is_clenched")), "a death clears the clench: the new fight's mouth is open")
	check(not bool(boss().call("is_clenched")) and float(boss().call("clench_amount")) < 0.01, "and the new mass's rows are apart")


func test_the_boss_beaten_clears_the_clench() -> void:
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	await frames(20)
	check(await roll_out(), "out")
	var fight: Node = fight_node()
	check(bool(fight.call("is_clenched")), "the mouth is clenched")
	gs.set("boss_defeated", true) # a set-up poke: what the last tooth sets
	await frames(30)
	check(not is_instance_valid(fight) or not bool(fight.call("is_clenched")), "the boss beaten clears it")


# --- Readable inside ---------------------------------------------------------------------------------------

func test_inside_the_mass_is_see_through_in_front_his_ghost_is_outlined_and_a_hit_jolts_the_mouth() -> void:
	await open_arena("", true)
	var head: MeshInstance3D = boss().find_child("Head", true, false) as MeshInstance3D
	var tooth: MeshInstance3D = (boss().call("teeth") as Array)[0]
	check(float((head.material_override as StandardMaterial3D).albedo_color.a) > 0.99, "outside the mass is solid")
	check(await reach_rim(true), "on the near rim: " + describe())
	var home: Array[Vector3] = []
	for t: MeshInstance3D in boss().call("teeth"):
		home.append(t.position)
	check(await roll_in(true), "in: " + describe())
	await frames(4)
	var def: Resource = load("res://data/arena/boss_stand_in.tres")
	check(bool(boss().call("is_see_through")), "the mass is see-through inside")
	check(absf((head.material_override as StandardMaterial3D).albedo_color.a - float(def.get("inside_front_alpha"))) < 0.01, "its front at the data's alpha")
	check(float((tooth.material_override as StandardMaterial3D).albedo_color.a) > 0.99, "the teeth stay solid")
	var ghost: MeshInstance3D = fight_node().call("ghost")
	check(ghost.visible, "his ghost shows")
	var mat: StandardMaterial3D = ghost.material_override as StandardMaterial3D
	check(mat.albedo_color.a > 0.9 and mat.albedo_color.r > 0.9 and mat.albedo_color.g > 0.9, "bright (almost opaque, near white)")
	var outline: MeshInstance3D = ghost.get_node_or_null("Outline") as MeshInstance3D
	check(outline != null and outline.visible and outline.scale.x > 1.05, "outlined by a hull a little bigger than he is")
	# The roll in knocked a tooth: the jolt runs now.
	check(bool(boss().call("is_jolting")), "the mouth jolted on the hit")
	var moved: float = 0.0
	for i: int in 8:
		await tree.physics_frame
		for k: int in home.size():
			var t: MeshInstance3D = (boss().call("teeth") as Array)[k]
			if t.visible:
				moved = maxf(moved, t.position.distance_to(home[k]))
	check(moved > 0.01, "the teeth moved with it (%.3f m)" % moved)
	check(await until(func() -> bool: return not bool(boss().call("is_jolting")), 60), "and it settles")
	var settled: float = 0.0
	for k: int in home.size():
		var t: MeshInstance3D = (boss().call("teeth") as Array)[k]
		if t.visible:
			settled = maxf(settled, t.position.distance_to(home[k]))
	check(settled < 0.001, "back where they were (%.4f m)" % settled)
	check(await roll_out(), "out")
	await frames(10)
	check(not bool(boss().call("is_see_through")) and float((head.material_override as StandardMaterial3D).albedo_color.a) > 0.99, "outside again it is solid")


func test_the_jump_icon_then_the_roll_icon_float_over_him_until_his_first_mid_air_roll_of_the_session() -> void:
	BossInsideScript.reset_session() # a set-up poke: this process may have had a first attack already
	await open_arena("", true)
	check(await reach_rim(true), "on the near rim: " + describe())
	check(await roll_in(true), "in: " + describe())
	await frames(4)
	var jump_glyph: String = "[%s]" % GlyphsScript.glyph("jump", false)
	var roll_glyph: String = "[%s]" % GlyphsScript.glyph("roll", false)
	check_eq(String(inside_node().call("hint_text")), jump_glyph, "the jump's key first")
	var label: Label3D = inside_node().get_node("JumpRollHint") as Label3D
	check(label.global_position.y > player.global_position.y + 1.0, "over him")
	await tap("jump")
	await frames(6)
	check_eq(String(inside_node().call("hint_text")), roll_glyph, "then the roll's, while he is in the air")
	await tap("roll")
	check(await until(func() -> bool: return teeth_left() == 21, 90), "his first mid-air roll lands: 21 teeth")
	await frames(2)
	check_eq(String(inside_node().call("hint_text")), "", "the hint is gone")
	await until(func() -> bool: return not bool(inside_node().get("airborne")), 90)
	check(await back_on_rim(true), "out and back on the rim")
	check(await roll_in(true), "in again: " + describe())
	await frames(6)
	check_eq(String(inside_node().call("hint_text")), "", "and it does not come back this session")
