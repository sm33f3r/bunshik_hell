extends "res://tests/map1_base.gd"
## Task 3c-i-b, real Map 1 scene, REAL input for everything he does (stomp, roll, slam, the flick, the
## bottle's squirts, the pour, W at the doors, skipping the cutscene, the menus, key 0): the first 라면,
## the 정수기 pour, the flick unlock, the cutscene placeholder, following through the door, and respawn.
## (Teleports, putting the 라면 somewhere, taking other enemies and hazards away and refilling hearts or
## 나트륨 only set a scene up.) The save goes to a temp file, never the player's slot.

const RamenScript := preload("res://enemies/ramen.gd")
const DispenserScript := preload("res://items/water_dispenser.gd")
const WallDoorScript := preload("res://maps/layout/wall_door.gd")
const GameStateScript := preload("res://systems/game_state.gd")

const FLAG: String = "ramen1_defeated"
const CUT: String = "ep01_ramen_first_intro"
const TEMP_SAVE := "user://test_ramen_fight/slot.json"
const MENU_FRAMES: int = 20
const DROP_HEIGHT_M: float = 3.5

var saves: Node
var real_path: String = ""


func after_each() -> void:
	Input.action_release("pause")
	if saves != null:
		saves.set("save_path", real_path)
		saves = null
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_SAVE.get_base_dir() + "/" + file)
	DirAccess.remove_absolute(TEMP_SAVE.get_base_dir())
	await super()


# --- Helpers ----------------------------------------------------------------------------------------

func ramen() -> RamenScript:
	var found: Array[Node3D] = flow.builder.enemies_in_group("kitchen_front", "ramen")
	return found[0] as RamenScript if not found.is_empty() else null


func dispenser() -> DispenserScript:
	return flow.builder.fixture_nodes["water_dispenser_1"] as DispenserScript


func door(id: String = "kitchen_door") -> WallDoorScript:
	return flow.builder.door_nodes[id]


func spout() -> float:
	return dispenser().spout_x


func floor_y() -> float:
	return plat("kitchen_floor").top


## Only the 라면 and the bottle are left (taken away, so no kill is on the books), and no hazards.
func quiet() -> void:
	for node: Node in tree.get_nodes_in_group("enemies"):
		var file: String = (node.get_script() as Script).resource_path.get_file()
		if file != "ramen.gd" and file != "ganjang_bottle.gd" and node.get("alive"):
			node.call("take_away", 0.0, 0.01)
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])


## The dining room with the tutorial skipped, nothing else about; the cutscene already seen unless asked.
func setup_fight(cutscene_seen: bool = true) -> void:
	await open_dining()
	if cutscene_seen:
		(gs.get("seen_cutscenes") as Array).append(CUT)
	quiet()
	await frames(3)


func place(x: float) -> void:
	teleport(x, floor_y() + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Sets the 라면 down at x, already after him.
func put_ramen(x: float) -> void:
	var r: RamenScript = ramen()
	r.global_position = Vector3(x, floor_y() + 0.02, 0.0)
	r.velocity = Vector3.ZERO
	r.awake = true
	r.reset_physics_interpolation()


func recover() -> void:
	await until(func() -> bool: return state() != "hurt" and not player.call("is_invulnerable"), 200)


func sauce_flicks() -> int:
	var count: int = 0
	var todo: Array[Node] = [room]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		todo.append_array(node.get_children())
		var script: Script = node.get_script() as Script
		if script != null and script.resource_path == "res://projectiles/sauce_flick.gd":
			count += 1
	return count


## Drops onto the 라면 from above: "roll" in the air slams, "look_down" stomps, "" just lands.
func from_above(action: String) -> void:
	var r: RamenScript = ramen()
	teleport(r.global_position.x, r.global_position.y + r.body_height + DROP_HEIGHT_M)
	await frames(4)
	if action != "":
		await tap(action)
	await until(func() -> bool: return player.get("grounded") or state() == "hurt", 120)
	await frames(8)


func squirt_bottle() -> void:
	var forced: Dictionary = gs.get("debug_spawn_overrides")
	forced["ganjang_bottle"] = "under_last_table_left"
	flow.reset_sections()
	await frames(3)
	quiet()
	var b: Node3D = flow.builder.enemies_in_group("kitchen_front", "bottle")[0]
	teleport(b.global_position.x - 3.0, b.global_position.y + 0.5)
	player.set("facing", 1.0)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)
	Input.action_press("move_right")
	await frames(2)
	await tap("roll")
	await until(func() -> bool: return b.get("fallen"), 60)
	Input.action_release("move_right")
	await frames(30)
	for how: String in ["roll", "look_down"]:
		teleport(b.global_position.x, b.global_position.y + float(b.get("body_height")) + DROP_HEIGHT_M)
		await frames(4)
		await tap(how)
		await until(func() -> bool: return player.get("grounded"), 120)
		await frames(8)


func die_and_come_back() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back")
	await frames(6)


func playing_cutscene() -> bool:
	return flow.phase == MapFlowScript.Phase.CUTSCENE


## Walks right (real input) until `cond`.
func walk_right_until(cond: Callable, max_frames: int = 900) -> bool:
	Input.action_press("move_right")
	var got: bool = await until(cond, max_frames)
	Input.action_release("move_right")
	return got


# --- a) Attacks fail ----------------------------------------------------------------------------------

func test_stomp_and_landing_hurt_him_roll_and_slam_are_soaked_up_and_the_flick_is_locked() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await place(spout())
	put_ramen(spout() + 8.0)
	r.lash_cooldown = 1000.0 # no lash while the attacks are looked at
	await frames(4)
	for how: String in ["look_down", ""]:
		await recover()
		gs.set("hearts", 14)
		await from_above(how)
		check(gs.hearts < 14, "%s on it hurts him: %s" % ["a stomp" if how != "" else "a landing", describe()])
		check(r.alive and r.hp == r.def.max_hp, "the 라면 takes nothing")
	await recover()
	gs.set("hearts", 14)
	var soaked: int = r.absorb_count
	await from_above("roll")
	check(r.absorb_count > soaked, "a slam is soaked up: " + describe())
	check(r.get_node_or_null("AbsorbBurst") != null, "and it shows")
	check(r.alive, "alive")
	await recover()
	await frames(60)
	await place(r.global_position.x - 3.0)
	soaked = r.absorb_count
	Input.action_press("move_right")
	await frames(2)
	await tap("roll")
	await frames(30)
	Input.action_release("move_right")
	check(r.absorb_count > soaked, "a roll is soaked up: " + describe())
	check(r.alive and r.hp == r.def.max_hp and r.swell_stage == 0, "still untouched")
	# No flick yet.
	gs.call("add_sauce", 10)
	var sauce: int = gs.sauce
	check(not gs.call("has_skill", "sauce_flick"), "the flick is locked")
	await recover()
	await tap("sauce_attack")
	await frames(10)
	check_eq(gs.sauce, sauce, "the button does nothing")
	check_eq(sauce_flicks(), 0, "nothing flies")


# --- b) The full kill ---------------------------------------------------------------------------------

func test_squirt_the_bottle_kite_it_under_the_spout_and_pour_three_times() -> void:
	await setup_fight(false)
	check(not gs.call("has_skill", "sauce_flick"), "no flick before")
	gs.call("add_sauce", 10)
	await squirt_bottle()
	check_eq(gs.sodium, 6, "나트륨 from the 간장 bottle")
	var r: RamenScript = ramen()
	await place(spout() - 9.0)
	check(await walk_right_until(playing_cutscene), "it comes into view and the cutscene plays: " + describe())
	await frames(30)
	await tap("ui_accept")
	check(await until(func() -> bool: return not tree.paused, 30), "skipped")
	var drops: Array = []
	r.drops_rolled.connect(func(d: Array[Dictionary]) -> void: drops.append_array(d))
	var side: float = -1.0 # which side of the spout he waits on: away from where the 라면 is
	var refills: int = 0
	var best_stage: int = 0
	for i: int in 3600:
		if not r.alive:
			break
		best_stage = maxi(best_stage, r.swell_stage)
		if gs.hearts <= 6:
			gs.set("hearts", 14)
			refills += 1
		var x: float = r.global_position.x
		var px: float = player.global_position.x
		if x > spout() + 0.8:
			side = -1.0
		elif x < spout() - 0.8:
			side = 1.0
		var goal: float = spout() + side * 2.7
		var toward: float = signf(goal - px) if absf(goal - px) > 0.25 else 0.0
		Input.action_release("move_left")
		Input.action_release("move_right")
		if toward != 0.0:
			Input.action_press("move_right" if toward > 0.0 else "move_left")
		if absf(x - spout()) <= 0.9 and absf(px - spout()) <= 3.0 and not dispenser().pouring() and gs.sodium > 0:
			await tap("special")
		elif toward != 0.0 and (x - px) * toward > 0.0 and absf(x - px) < 2.6 and player.get("grounded"):
			await tap("roll") # through it to the other side (it soaks the roll up)
		else:
			await tree.physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	check(not r.alive, "it collapsed (stage reached %d, pours %d, 나트륨 %d): %s" % [best_stage, dispenser().pours, gs.sodium, describe()])
	if r.alive:
		return
	print("        (full kill: %d pours, %d heart refills)" % [dispenser().pours, refills])
	check(dispenser().pours >= 3, "three pours or more (%d)" % dispenser().pours)
	check_eq(drops.size(), 1, "one drop")
	check_eq(drops[0]["kind"], "natrium", "of 나트륨")
	check_eq(drops[0]["amount"], 5, "the larger amount")
	check(gs.call("has_flag", FLAG), "the flag")
	check(gs.call("has_skill", "sauce_flick"), "the flick")
	await frames(3)
	check(flow.ui.toast_visible() and "New skill: Sauce Flick" in flow.ui.toast_text(), "the new-skill toast: " + flow.ui.toast_text())
	await frames(120)
	check(r.visible, "a soggy heap stays")
	await recover()
	gs.set("hearts", 14)
	var sauce: int = gs.sauce
	await tap("sauce_attack")
	await frames(3)
	check(gs.sauce < sauce, "the flick works now")


# --- c) Pour: no target, no 나트륨 ---------------------------------------------------------------------

func test_with_nothing_under_the_spout_or_no_natrium_a_press_costs_and_does_nothing() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await place(spout() - 2.0)
	gs.set("sodium", 3)
	await frames(3)
	check_eq(player.get("special_target"), dispenser(), "the 정수기 is the thing in reach")
	check_eq(dispenser().highlight, DispenserScript.Highlight.BRIGHT, "highlighted")
	await tap("special")
	await frames(3)
	check_eq(gs.sodium, 3, "nothing under it: no cost")
	check_eq(dispenser().pours, 0, "no pour")
	check(dispenser().no_targets == 1 and dispenser().feedback_visible(), "'no target' shows")
	await frames(70)
	check(not dispenser().feedback_visible(), "briefly")
	# Just outside the zone is still nothing.
	put_ramen(spout() + 1.4)
	r.set_physics_process(false)
	await tap("special")
	await frames(3)
	check(gs.sodium == 3 and dispenser().pours == 0, "1.4 m off the spout is outside the 2 m zone")
	# No 나트륨: dim, nothing.
	put_ramen(spout())
	gs.set("sodium", 0)
	await frames(3)
	check_eq(dispenser().highlight, DispenserScript.Highlight.DIM, "dim without 나트륨")
	await tap("special")
	await frames(3)
	check(dispenser().pours == 0 and r.swell_stage == 0, "nothing")
	# Out of reach of him: not a target of the button.
	gs.set("sodium", 3)
	await place(spout() + 8.0)
	await tap("special")
	await frames(3)
	check(gs.sodium == 3 and dispenser().pours == 0, "8 m from the spout is out of reach")
	# And with all of it in place, it pours, once per pour on the 라면.
	await place(spout() - 2.5)
	await tap("special")
	await frames(3)
	check(dispenser().pours == 1 and gs.sodium == 2 and r.swell_stage == 1, "in place: one pour, 1 나트륨, one stage")
	await frames(60)
	check_eq(r.swell_stage, 1, "once per pour, however long it stands in it")
	await tap("special")
	await frames(3)
	check(dispenser().pours == 1 and gs.sodium == 2, "not again while it still pours")
	await frames(90)
	check(not dispenser().pouring(), "about 2 s of water")
	await tap("special")
	await frames(3)
	check(dispenser().pours == 2 and r.swell_stage == 2, "it never runs out")


## To the right of the spout: on the left, the steel bowl on the shelf is the nearer thing at 6 to 7 m.
func test_he_pours_from_about_6_m_and_not_from_about_8_m() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	r.lash_cooldown = 1000.0
	gs.set("sodium", 3)
	await place(spout() + 8.0)
	put_ramen(spout())
	await tap("special")
	await frames(3)
	check(player.get("special_target") == null, "8 m: nothing in reach")
	check(gs.sodium == 3 and dispenser().pours == 0 and dispenser().no_targets == 0, "nothing happens")
	check_eq(r.swell_stage, 0, "dry")
	await place(spout() + 6.0)
	put_ramen(spout())
	await tap("special")
	await frames(3)
	check_eq(dispenser().pours, 1, "6 m: it pours " + describe())
	check_eq(gs.sodium, 2, "1 나트륨")
	check_eq(r.swell_stage, 1, "+1 swell stage")


# --- d) The swell wears off ----------------------------------------------------------------------------

func test_a_swell_stage_wears_off_without_a_new_pour() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await place(spout() - 2.5)
	put_ramen(spout())
	r.lash_cooldown = 1000.0
	gs.set("sodium", 1)
	var height: float = r.body_height
	await tap("special")
	await frames(3)
	check(r.swell_stage == 1 and r.body_height > height, "swollen: bigger")
	await put_on("kf_t2", 3.0) # out of its way
	await frames(420)
	check_eq(r.swell_stage, 1, "still after 7 s")
	await frames(70)
	check_eq(r.swell_stage, 0, "worn off after about 8 s")
	check(absf(r.body_height - height) < 0.01 and r.speed_factor() == 1.0, "its old size and speed")


# --- e) Chase, lash, contact ---------------------------------------------------------------------------

func test_it_chases_warns_before_the_lash_and_hurts_on_contact() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await place(spout())
	put_ramen(spout() + 10.0)
	r.lash_cooldown = 1000.0
	await frames(10)
	var from: float = r.global_position.x
	await frames(60)
	var speed: float = from - r.global_position.x
	check(absf(speed - 2.2) < 0.15, "it comes at about 2.2 m/s, 40%% of his walk (%.2f)" % speed)
	var warned: Array[int] = []
	var ticks: Array[int] = [0]
	r.lash_warned.connect(func() -> void: warned.append(ticks[0]))
	await recover()
	gs.set("hearts", 14)
	put_ramen(spout() + 3.8)
	r.lash_cooldown = 0.0
	var hit_at: int = -1
	for i: int in 120:
		ticks[0] = i
		await tree.physics_frame
		if gs.hearts < 14:
			hit_at = i
			break
	check(not warned.is_empty(), "a warning first")
	check(hit_at >= 0, "then it hurts: " + describe())
	if not warned.is_empty() and hit_at >= 0:
		check(hit_at - warned[0] >= 34, "about 0.6 s later (%d ticks)" % (hit_at - warned[0]))
	check_eq(gs.hearts, 12, "one heart")
	check(absf(r.global_position.x - player.global_position.x) > r.body_size().x, "from range, not by touching")
	await frames(30)
	check_eq(gs.hearts, 12, "once per lash")
	# Contact.
	r.lash_cooldown = 1000.0
	await frames(30)
	await recover()
	gs.set("hearts", 14)
	teleport(r.global_position.x - r.body_size().x * 0.5 - 0.2, floor_y() + 0.4)
	check(await until(func() -> bool: return gs.hearts < 14, 60), "touching it hurts")
	check_eq(gs.hearts, 12, "one heart")


# --- f) The cutscene placeholder -----------------------------------------------------------------------

func test_the_cutscene_plays_when_first_seen_freezes_everything_skips_and_never_replays() -> void:
	await setup_fight(false)
	var r: RamenScript = ramen()
	await place(door().global_position.x - 30.0)
	await frames(60)
	check(not playing_cutscene() and not r.awake, "not while it is out of view")
	var home: float = r.global_position.x
	check(await walk_right_until(playing_cutscene), "it plays: " + describe())
	var gap: float = home - player.global_position.x
	check(gap > 6.0 and gap < 16.0, "as it comes into view (%.1f m away)" % gap)
	check(tree.paused and flow.ui.cutscene_visible(), "frozen, overlay up")
	check_eq(flow.ui.cutscene_text(), "[cutscene placeholder]", "the label")
	check((gs.get("seen_cutscenes") as Array).has(CUT), "marked seen")
	var at: Vector3 = player.global_position
	Input.action_press("move_right")
	await tap("special")
	await frames(120)
	Input.action_release("move_right")
	check_eq(player.global_position, at, "input frozen")
	check_eq(r.global_position.x, home, "the 라면 frozen")
	check(playing_cutscene(), "still playing after 2 s")
	await tap("ui_accept")
	check(await until(func() -> bool: return not tree.paused, 20), "skipped")
	check(not flow.ui.cutscene_visible(), "overlay gone")
	await frames(10)
	check(player.get("grounded"), "the skip press did not jump: " + describe())
	check(await until(func() -> bool: return r.global_position.x < home - 0.3, 120), "then it comes after him")
	await die_and_come_back()
	await place(door().global_position.x - 20.0)
	check(await walk_right_until(func() -> bool: return playing_cutscene() or ramen().awake, 400), "seen again: " + describe())
	await frames(30)
	check(ramen().awake and not playing_cutscene() and not tree.paused, "not replayed after a respawn")


func test_left_alone_the_cutscene_ends_after_7_seconds_and_does_not_play_once_it_is_beaten() -> void:
	await setup_fight(false)
	await place(door().global_position.x - 30.0)
	check(await walk_right_until(playing_cutscene), "it plays")
	await frames(400)
	check(playing_cutscene(), "still at 6.7 s")
	await frames(40)
	check(not playing_cutscene() and not tree.paused, "over at 7 s")
	(gs.get("seen_cutscenes") as Array).clear()
	gs.call("set_flag", FLAG)
	flow.reset_sections()
	await frames(3)
	quiet()
	check(ramen() == null, "beaten: no 라면")
	await place(door().global_position.x - 8.0)
	await frames(30)
	check(not playing_cutscene(), "and no cutscene")


# --- g) Through the door ------------------------------------------------------------------------------

func in_kitchen(x: float) -> bool:
	var lane: LayoutGeometryScript.Placed = plat("kitchen_room_floor")
	return x >= lane.left and x <= lane.right


## W at door `id` (he stands in its zone), the 라면 `away` metres to its left.
func go_through(id: String, away: float) -> void:
	var d: WallDoorScript = door(id)
	await recover()
	gs.set("hearts", 14)
	teleport(d.global_position.x, d.global_position.y + 0.4)
	await until(func() -> bool: return player.get("grounded") and d.near, 90)
	var r: RamenScript = ramen()
	r.lash_cooldown = 1000.0
	r.global_position = Vector3(d.global_position.x - away, d.global_position.y + 0.02, 0.0)
	r.reset_physics_interpolation()
	r.awake = true
	await frames(2)
	await tap("look_up")
	await frames(2)
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE, 180)


## After he arrived: it is gone, then at `id`'s door about 1.5 s later.
func check_follows_to(id: String, why: String) -> void:
	var r: RamenScript = ramen()
	check(r.in_transit and not r.visible, why + ": on its way")
	await frames(60)
	check(r.in_transit, why + ": not yet after about 1 s")
	check(await until(func() -> bool: return not r.in_transit, 45), why + ": there by about 1.5 s")
	check(r.visible and absf(r.global_position.x - door(id).global_position.x) < 1.0,
		"%s: at the other door (%.1f, door %.1f)" % [why, r.global_position.x, door(id).global_position.x])
	var x: float = r.global_position.x
	await recover()
	gs.set("hearts", 14)
	teleport(x - 8.0, door(id).global_position.y + 0.4)
	await frames(60)
	check(r.global_position.x < x - 0.5, why + ": and keeps chasing")


func test_it_follows_him_through_the_door_both_ways_when_near() -> void:
	await setup_fight()
	await put_on("kf_t1", 2.0)
	check(await until(func() -> bool: return gs.checkpoint_id == "kitchen_front_start", 60), "checkpoint before")
	await go_through("kitchen_door", 7.0)
	check(in_kitchen(player.global_position.x), "he is in the kitchen: " + describe())
	await check_follows_to("kitchen_arrival_door", "into the kitchen")
	check(in_kitchen(ramen().global_position.x), "it is in the kitchen")
	check_eq(gs.checkpoint_id, "kitchen_front_start", "kitchen_start is not a respawn point while it lives")
	await go_through("kitchen_arrival_door", 7.0)
	check(not in_kitchen(player.global_position.x), "back out: " + describe())
	await check_follows_to("kitchen_door", "back out")
	check(not in_kitchen(ramen().global_position.x), "and so is it")


func test_it_does_not_follow_from_far_away_and_stays_where_it_was() -> void:
	await setup_fight()
	await go_through("kitchen_door", 15.0)
	check(in_kitchen(player.global_position.x), "he is through: " + describe())
	var r: RamenScript = ramen()
	await frames(150)
	check(not r.in_transit and r.visible, "not carried")
	check(not in_kitchen(r.global_position.x), "still in its section")


# --- h) Dying mid-fight -------------------------------------------------------------------------------

func test_dying_mid_fight_puts_him_before_the_kitchen_and_everything_back() -> void:
	await setup_fight()
	await put_on("kf_t1", 2.0)
	check(await until(func() -> bool: return gs.checkpoint_id == "kitchen_front_start", 60), "checkpoint")
	await squirt_bottle()
	var r: RamenScript = ramen()
	var home: float = r.global_position.x
	var bottle: Node3D = flow.builder.enemies_in_group("kitchen_front", "bottle")[0]
	check(bottle.get("fallen") and bottle.get("squirts_left") == 3, "two squirts used")
	await place(spout() - 2.5)
	put_ramen(spout())
	await tap("special")
	await frames(3)
	check_eq(r.swell_stage, 1, "swollen")
	await go_through("kitchen_door", 20.0) # leave it behind, so the death is in the kitchen
	check(in_kitchen(player.global_position.x), "in the kitchen")
	await die_and_come_back()
	quiet()
	var lane: LayoutGeometryScript.Placed = plat("kf_t1")
	check_eq(gs.checkpoint_id, "kitchen_front_start", "all the way back")
	check(player.global_position.x >= lane.left and player.global_position.x <= lane.right, "on kf_t1: " + describe())
	var fresh: RamenScript = ramen()
	check(fresh != r and fresh.alive and fresh.swell_stage == 0 and not fresh.awake, "a fresh 라면")
	check(absf(fresh.global_position.x - home) < 0.1, "at its start")
	var second: Node3D = flow.builder.enemies_in_group("kitchen_front", "bottle")[0]
	check(not second.get("fallen") and second.get("squirts_left") == 5, "the bottle upright with five")
	check(not dispenser().pouring(), "the 정수기 idle")
	check(not gs.call("has_flag", FLAG), "no flag")


# --- i) Paused ----------------------------------------------------------------------------------------

func test_paused_nothing_moves_and_special_and_w_do_nothing() -> void:
	await setup_fight()
	var r: RamenScript = ramen()
	await place(spout() - 2.5)
	put_ramen(spout())
	gs.set("sodium", 3)
	await tap("special")
	await frames(20)
	check(dispenser().pouring(), "pouring")
	for action: String in ["pause", "inventory"]:
		await tap(action)
		await frames(MENU_FRAMES)
		check(tree.paused, action + ": open")
		var snapshot: Array = [r.global_position, r.swell_stage, r.wear_left, r.lash, r.lash_timer, r.lash_cooldown,
			dispenser().pour_left, gs.sodium, gs.hearts, player.global_position]
		await tap("special")
		await tap("look_up")
		await frames(300)
		check_eq([r.global_position, r.swell_stage, r.wear_left, r.lash, r.lash_timer, r.lash_cooldown,
			dispenser().pour_left, gs.sodium, gs.hearts, player.global_position], snapshot, action + ": nothing moved")
		await tap("ui_cancel")
		check(await until(func() -> bool: return not tree.paused, MENU_FRAMES), action + ": closed")
		await frames(4)
		check_eq(dispenser().pours, 1, action + ": no second pour")
		await frames(4)
	await frames(150)
	check(not dispenser().pouring(), "then the pour ends")
	# The press that closes a menu is not also a pour.
	await place(spout() - 2.5)
	put_ramen(spout())
	await tap("pause")
	await frames(MENU_FRAMES)
	Input.action_press("ui_cancel")
	Input.action_press("special")
	await frames(3)
	Input.action_release("ui_cancel")
	Input.action_release("special")
	await frames(MENU_FRAMES)
	check_eq(dispenser().pours, 1, "closing press: no pour")


# --- j) Saved after the kill --------------------------------------------------------------------------

func test_saved_after_the_kill_and_loaded_with_key_0_it_is_gone_for_good() -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	await setup_fight(false)
	await place(spout() - 2.5)
	check(await walk_right_until(playing_cutscene, 600) or playing_cutscene(), "seen")
	await frames(30)
	await tap("ui_accept")
	await until(func() -> bool: return not tree.paused, 20)
	var r: RamenScript = ramen()
	gs.set("sodium", 3)
	await place(spout() - 2.5)
	for i: int in 3:
		put_ramen(spout() + 12.0) # out of his way between pours
		await until(func() -> bool: return not dispenser().pouring(), 150)
		await recover()
		gs.set("hearts", 14)
		await place(spout() - 2.5)
		put_ramen(spout())
		r.lash_cooldown = 1000.0
		await tap("special")
		await frames(4)
	check(not r.alive, "three pours: dead")
	check(saves.call("save_game", gs), "saved")
	gs.call("reset")
	var old: Node3D = room
	await key_event(KEY_0)
	check(await until(func() -> bool: return tree.current_scene != null, 60), "loaded")
	old.queue_free()
	room = tree.current_scene as Node3D
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(30)
	flow = map.get("flow")
	check(gs.call("has_flag", FLAG), "the flag")
	check(gs.call("has_skill", "sauce_flick"), "the flick stays")
	check(ramen() == null, "no 라면")
	await place(door().global_position.x - 8.0)
	await frames(60)
	check(not playing_cutscene() and not tree.paused, "no cutscene")


func test_loading_a_save_made_before_the_kill_leaves_the_flick_locked() -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	var before: GameStateScript = GameStateScript.new()
	before.prologue_intro_seen = true
	before.prologue_complete = true
	before.tutorial_done = true
	before.current_map = "map01"
	check(saves.call("save_game", before), "written")
	before.free()
	await setup_fight()
	gs.call("unlock_skill", "sauce_flick") # as if this run had earned it
	var old: Node3D = room
	await key_event(KEY_0)
	check(await until(func() -> bool: return tree.current_scene != null, 60), "loaded")
	old.queue_free()
	room = tree.current_scene as Node3D
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(40)
	flow = map.get("flow")
	check(not gs.call("has_skill", "sauce_flick"), "locked")
	check(ramen() != null, "and the 라면 is there")
	gs.call("add_sauce", 10)
	var sauce: int = gs.sauce
	await tap("sauce_attack")
	await frames(6)
	check_eq(gs.sauce, sauce, "the button does nothing")
