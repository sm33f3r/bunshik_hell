extends "res://tests/map1_base.gd"
## Task 3c-ii-e2 (K4 part 2b) in the real room, with real input: riding the skimmer across the oil without damage, the flick onto the
## high shelf (and where it lands), walking the shelf and dropping to the floor, dodging the tongs by moving, wiggling free in time,
## failing and being dropped into the oil (first tick 0.25 s), a 튀김 grabbed and re-fried, and everything standing still while a
## menu pauses the game. The map is opened on the kitchen_k4_start state (the way --start-at sets it up); a teleport only puts him
## at the start of a test. Cleanup: the room, the music and every sound, the held buttons.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const RightHandScript := preload("res://hazards/fryer_right_hand.gd")
const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")
const FriedScript := preload("res://enemies/fried.gd")

const START_ID := "kitchen_k4_start"
const SEED: int = 4242
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "pause", "ui_cancel"]


func after_each() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on the kitchen_k4_start state, the seed fixed, the spawner off, the baskets and the right hand RUNNING from clock 0
## (`sync` sets them all to the same time), or the baskets held up (`still`).
func open_k4(still: bool = false) -> void:
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, START_ID)
	gs.set("game_seed", SEED)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()
	fryer().spawner.set_enabled(false)
	if still:
		for i: int in fryer().baskets.size():
			hold_basket(i, 2.0)
	else:
		sync(0.0)
	await frames(2)


func fryer() -> FryerScript:
	return tree.get_first_node_in_group("fryers") as FryerScript


func hand() -> RightHandScript:
	return fryer().right_hand


func def() -> HandDefScript:
	return fryer().def.right_hand


func basket(index: int) -> BasketScript:
	return fryer().baskets[index]


func hearts() -> int:
	return int(gs.get("hearts"))


## Every clock of the fryer at `t` seconds (the baskets keep their offsets), all running.
func sync(t: float) -> void:
	for b: BasketScript in fryer().baskets:
		b.clock = t
		b._last_kick = -1
		b.set_enabled(true)
		b.pose()
	hand().clock = t
	hand()._seg_key = -1
	hand().set_enabled(true)


## Basket `index` held still at `local` seconds of its own cycle.
func hold_basket(index: int, local: float) -> void:
	var b: BasketScript = fryer().baskets[index]
	b.clock = local - fryer().def.basket.offset_for(index)
	b._last_kick = -1
	b.set_enabled(false)
	b.pose()


## Puts him at (x, y) and waits until he has landed.
func land_at(x: float, y: float) -> void:
	teleport(x, y)
	await frames(3)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


func where_is_he() -> String:
	if not player.get("grounded"):
		return "air"
	var f: FryerScript = fryer()
	var x: float = player.global_position.x
	var feet: float = feet_y()
	if absf(feet - f.rim_y) < 0.12 and x > f.left_x - 0.4 and x < f.right_x + 0.4:
		return "rim"
	for b: BasketScript in f.baskets:
		var wall_top: float = b.floor_top() + f.def.basket.side_height_cm * f.m_per_cm
		if x >= b.left_x() - 0.35 and x <= b.right_x() + 0.35 and b.standable() and (absf(feet - b.floor_top()) < 0.15 or absf(feet - wall_top) < 0.15):
			return "basket"
	if hand().skimmer.holds(x, feet):
		return "skimmer"
	if f.vat_at(x, feet) != null:
		return "oil"
	if absf(feet - plat("k4_floor").top) < 0.15:
		return "floor"
	return "other"


## Waits until the right hand's clock is at `t` (of the loop) or later, up to `max_frames`.
func wait_clock(t: float, max_frames: int = 1500) -> bool:
	return await until(func() -> bool: return def().local_clock(hand().clock) >= t and def().local_clock(hand().clock) < t + 1.0, max_frames)


## Presses `action` for `n` physics frames.
func press_for(action: String, n: int) -> void:
	Input.action_press(action)
	await frames(n)
	Input.action_release(action)


# --- The skimmer and the shelf ---------------------------------------------------------------------------

## He walks off the right end of rim 2 as the head lowers over vat B and lands on it.
func board_the_skimmer() -> bool:
	var f: FryerScript = fryer()
	var rim2: LayoutGeometryScript.Placed = plat("k4_rim_2")
	sync(0.0)
	await land_at(rim2.right - 0.45, rim2.top + 0.4)
	sync(0.45)
	if not await until(func() -> bool: return hand().clock >= 0.78, 120):
		return false
	Input.action_press("move_right")
	var boarded: bool = await until(func() -> bool: return player.get("grounded") and hand().skimmer.holds(player.global_position.x, feet_y()), 90)
	Input.action_release("move_right")
	return boarded


func test_he_rides_the_skimmer_across_the_oil_with_no_damage_and_is_thrown_onto_the_high_shelf() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	gs.set("hearts", 14)
	check(await board_the_skimmer(), "he walked off rim 2 and stands on the skimmer's head: " + describe())
	check_eq(where_is_he(), "skimmer", "on it, not in the oil")
	check(f.vat_at(player.global_position.x, feet_y()) == null, "the oil does not count him in")
	var start_x: float = player.global_position.x
	var head_y: float = hand().skimmer.head_top.y
	var oil_y: float = f.vats[def().vat_index].oil_y
	var moved: float = 0.0
	var worst_dy: float = 0.0
	var ticks_in_oil: int = 0
	for i: int in 40:
		await tree.physics_frame
		if hand().clock > def().reach_s + def().carry_s + def().lower_s + def().skim_s - 0.05:
			break
		moved = player.global_position.x - start_x
		worst_dy = maxf(worst_dy, absf(hand().skimmer.head_top.y - head_y))
		if f.vat_at(player.global_position.x, feet_y()) != null:
			ticks_in_oil += 1
	check(moved > 0.8, "the head carried him across the oil: %.2f m" % moved)
	check(worst_dy < 0.05 and absf(head_y - oil_y) < 0.2, "at the oil's surface the whole way (head %.2f m over the oil)" % (head_y - oil_y))
	check_eq(ticks_in_oil, 0, "never counted in the oil")
	check_eq(hearts(), 14, "no damage riding it")
	check(player.get("grounded") and hand().skimmer.holds(player.global_position.x, feet_y()), "still standing on it: " + describe())
	# The flick: thrown on the fixed arc, onto the shelf.
	var shelf: LayoutGeometryScript.Placed = plat("k4_shelf")
	var launched: Array[Vector3] = []
	hand().flicked.connect(func(things: Array) -> void:
		if things.has(player):
			launched.append(player.global_position))
	check(await until(func() -> bool: return not launched.is_empty(), 200), "the flick threw him")
	var from: Vector3 = launched[0]
	var t0: int = Engine.get_physics_frames()
	var peak: float = player.global_position.y
	check(await until(func() -> bool:
		peak = maxf(peak, player.global_position.y)
		return player.get("grounded"), 240), "he comes down")
	var air_s: float = float(Engine.get_physics_frames() - t0) / 60.0
	check(on_top_of("k4_shelf"), "on the high shelf: " + describe())
	check(shelf.top - plat("k4_floor").top > 20.0, "(%.1f m over the floor)" % (shelf.top - plat("k4_floor").top))
	var m: float = f.m_per_cm
	print("      [K4e2] flick: thrown from x=%.2f y=%.2f (%.0f cm from the fryer's left end), landed on the shelf at x=%.2f m (%.0f cm from the left end; shelf %.0f..%.0f cm), %.2f s in the air" % [
		from.x, from.y, (from.x - f.left_x) / m, player.global_position.x, (player.global_position.x - f.left_x) / m,
		(shelf.left - f.left_x) / m, (shelf.right - f.left_x) / m, air_s])
	check(player.global_position.x > shelf.left + 0.3 and player.global_position.x < shelf.right - 0.3, "well inside the shelf")
	check_eq(hearts(), 14, "no damage on the way up")
	# Walk the shelf to its right end and drop to the floor.
	var floor_top: float = plat("k4_floor").top
	Input.action_press("move_right")
	await until(func() -> bool: return player.get("grounded") and absf(feet_y() - floor_top) < 0.15 and player.global_position.x > shelf.right, 400)
	Input.action_release("move_right")
	check(player.get("grounded") and absf(feet_y() - floor_top) < 0.15, "down on the floor beyond the shelf: " + describe())
	check(player.global_position.x > f.right_x + 1.0, "ahead of where the basket route lands (rim 3 ends at %.2f)" % f.right_x)
	check_eq(hearts(), 14, "the drop is safe")


func test_the_shelf_is_walked_to_its_right_end_and_dropped_from_and_the_tongs_leave_him_alone_up_there() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var shelf: LayoutGeometryScript.Placed = plat("k4_shelf")
	var floor_top: float = plat("k4_floor").top
	gs.set("hearts", 14)
	await put_on("k4_shelf", 0.5)
	check(on_top_of("k4_shelf"), "standing on the shelf: " + describe())
	check_eq(String(hand().choose_target(player)["kind"]), "none", "the tongs have no target up here (and no 튀김 about)")
	Input.action_press("move_right")
	await until(func() -> bool: return player.global_position.x > shelf.right + 0.2, 300)
	Input.action_release("move_right")
	await until(func() -> bool: return player.get("grounded") and feet_y() < shelf.top - 1.0, 400)
	await frames(10)
	check(absf(feet_y() - floor_top) < 0.15 and player.global_position.x > f.right_x + 1.0, "the way down lands on the open floor: " + describe())
	check_eq(hearts(), 14, "unhurt")
	# And off its left end he lands on rim 3 or the fryer's side, never in a hole.
	await put_on("k4_shelf", 0.1)
	Input.action_press("move_left")
	await until(func() -> bool: return player.global_position.x < shelf.left - 1.0 and player.get("grounded") and feet_y() < shelf.top - 1.0, 400)
	Input.action_release("move_left")
	check(where_is_he() == "rim" or where_is_he() == "floor" or where_is_he() == "basket", "off its left end he lands somewhere solid: " + where_is_he() + " " + describe())


# --- The tongs ---------------------------------------------------------------------------------------------

## Stands him still on basket B (held up), the right hand about to begin its turn; waits for the telegraph.
func stand_for_the_tongs(along: float = -0.4) -> void:
	await open_k4(true)
	var b: BasketScript = basket(1)
	await land_at(b.center_x + along, b.floor_top() + 0.4)
	check_eq(where_is_he(), "basket", "standing on basket B: " + describe())
	hand().clock = def().segment_start(HandDefScript.Kind.TONGS) - 0.02
	hand()._seg_key = -1
	hand().set_enabled(true)


func test_he_dodges_the_tongs_by_moving_out_of_the_spot_during_the_telegraph() -> void:
	await stand_for_the_tongs()
	gs.set("hearts", 14)
	check(await until(func() -> bool: return hand().tongs_state == RightHandScript.Tongs.TELEGRAPH, 120), "the tongs open over the spot")
	check(hand().tongs.shadow_shown, "with the ground shadow")
	var aim_x: float = hand().aim_at.x
	check(absf(aim_x - (basket(1).center_x - 0.4)) < 0.3, "over where he stood when the turn began: %.2f" % aim_x)
	Input.action_press("move_right")
	await until(func() -> bool: return player.global_position.x > aim_x + 1.0, 60)
	Input.action_release("move_right")
	check(player.global_position.x - aim_x > def().grab_half_width_cm * fryer().m_per_cm + 0.2, "he is out of the jaws: %.2f m from the spot" % (player.global_position.x - aim_x))
	check(await until(func() -> bool: return hand().tongs_state == RightHandScript.Tongs.RETURN or hand().tongs_state == RightHandScript.Tongs.IDLE, 120), "the jaws shut")
	await frames(30)
	check_eq(hand().grabs, 0, "on nothing")
	check_eq(hand().misses, 1, "a miss")
	check(player.get("held_by") == null, "he is not held")
	check_eq(hearts(), 14, "and nothing hurt him")


func test_the_tongs_hold_him_and_wiggling_left_and_right_frees_him_in_time_where_he_is() -> void:
	await stand_for_the_tongs()
	gs.set("hearts", 14)
	check(await until(func() -> bool: return hand().held == player, 150), "the jaws shut on him: " + describe())
	check(player.get("held_by") == hand(), "held by the tongs")
	check_eq(hearts(), 14, "no damage")
	var held_at: Vector3 = player.global_position
	var frames_held: int = 0
	var dirs: Array[String] = ["move_left", "move_right", "move_left", "move_right", "move_left"]
	for dir: String in dirs:
		if hand().held == null:
			break
		await press_for(dir, 3)
		await frames(3)
		frames_held += 6
	check(await until(func() -> bool: return hand().escapes == 1, 30), "four alternations free him (%d frames of wiggling)" % frames_held)
	check(frames_held < 120, "well inside the 2.0 s window: %.2f s" % (float(frames_held) / 60.0))
	check(player.get("held_by") == null, "he is free")
	check(absf(player.global_position.x - held_at.x) < 0.5, "he drops where he is (x %.2f, was %.2f)" % [player.global_position.x, held_at.x])
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(10)
	check_eq(where_is_he(), "basket", "back down on the basket, not in the oil: " + describe())
	check_eq(hearts(), 14, "unhurt")
	check_eq(hand().drops, 0, "not dropped into the oil")
	await frames(240)
	check_eq(hand().held, null, "and the tongs went back empty")


func test_not_wiggling_for_2_s_drops_him_into_the_oil_and_the_first_burn_is_a_quarter_second_in() -> void:
	await stand_for_the_tongs()
	var f: FryerScript = fryer()
	gs.set("hearts", 14)
	check(await until(func() -> bool: return hand().held == player, 150), "held")
	var held_frames: int = 0
	while hand().held == player and held_frames < 240:
		await tree.physics_frame
		held_frames += 1
	check(held_frames > 120 and held_frames < 150, "held for the 2.0 s window and the short carry: %.2f s" % (float(held_frames) / 60.0))
	check_eq(hand().drops, 1, "the cook dropped him")
	check_eq(hearts(), 14, "(no damage from the tongs themselves)")
	check_eq(hand().escapes, 0, "he did not get free")
	var in_oil_at: int = -1
	var burned_at: int = -1
	for i: int in 200:
		await tree.physics_frame
		if in_oil_at < 0 and f.vat_at(player.global_position.x, feet_y()) != null:
			in_oil_at = i
		if burned_at < 0 and hearts() < 14:
			burned_at = i
			break
	check(in_oil_at >= 0, "he fell into the vat's oil: " + describe())
	check(burned_at >= 0 and absi((burned_at - in_oil_at) - 15) <= 3, "the first burn 0.25 s after he was in the oil (%d frames)" % (burned_at - in_oil_at))
	check_eq(hearts(), 12, "one heart")
	var vat = f.vats[1]
	check(player.global_position.x > vat.left_x and player.global_position.x < vat.right_x, "in the nearest vat (the one he stood over)")


func test_a_worn_fried_piece_the_tongs_catch_is_dropped_into_the_oil_and_refried() -> void:
	await open_k4(true)
	var f: FryerScript = fryer()
	var b: BasketScript = basket(1)
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4) # he is far away, out of reach
	var far: Node3D = Node3D.new() # what the piece looks for is far away: it stays where it is put
	far.position = Vector3(-5000.0, 0.0, 0.0)
	tree.root.add_child(far)
	var piece: FriedScript = f.spawn_piece("fried_small", 1, b.center_x - 0.3, b.center_x - 0.3)
	f._flights.clear()
	piece.target_player = far
	piece.set_physics_process(true)
	f._place(piece, Vector3(b.center_x - 0.3, b.floor_top() + 0.05, 0.0))
	piece.receive_attack("stomp", 1.0)
	piece.receive_attack("stomp", 1.0)
	check(piece.durability_lost() > 0 and piece.alive, "worn: %d" % piece.durability_lost())
	f.target_player = player
	hand().clock = def().segment_start(HandDefScript.Kind.TONGS) - 0.02
	hand()._seg_key = -1
	hand().set_enabled(true)
	check(await until(func() -> bool: return hand().aim_kind == "fried", 60), "the tongs aim at the 튀김 (he is out of reach)")
	check(await until(func() -> bool: return hand().held == piece, 120), "and catch it")
	check(await until(func() -> bool: return hand().drops >= 1, 120), "and drop it")
	await frames(30)
	check(await until(func() -> bool: return f.refries >= 1, 180), "into the oil: it was re-fried")
	check_eq(piece.durability_lost(), 0, "back to full durability")
	check(piece.alive, "alive")
	far.free()


# --- Paused ---------------------------------------------------------------------------------------------

func _hand_state() -> Array:
	var out: Array = [hand().clock, hand().skimmer.body.global_position, hand().tongs.tip, hand().tongs_state, hand().grabs, hand().flicks]
	out.append(fryer().cook.hand_at(1))
	return out


func test_the_skimmer_and_the_tongs_stand_still_while_a_menu_pauses_the_game() -> void:
	await open_k4()
	# In the middle of the sweep.
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4)
	sync(1.3)
	await frames(10)
	check(hand().skimmer.in_lane(), "the skimmer is in the lane, mid-sweep")
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	var frozen: Array = _hand_state()
	await frames(300)
	check_eq(str(_hand_state()), str(frozen), "300 frames of the menu: the skimmer, the cook's hand and the right hand's clock did not move")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	var resumed: Array = _hand_state()
	await frames(30)
	check(str(_hand_state()) != str(resumed), "unpaused, they carry on")
	# Holding him in the tongs.
	await land_at(basket(1).center_x - 0.4, basket(1).floor_top() + 0.4)
	hold_basket(1, 2.0)
	hold_basket(0, 2.0)
	hand().clock = def().segment_start(HandDefScript.Kind.TONGS) - 0.02
	hand()._seg_key = -1
	check(await until(func() -> bool: return hand().held == player, 150), "held in the tongs")
	await tap("pause")
	await frames(2)
	var held_state: Array = _hand_state()
	var at: Vector3 = player.global_position
	await frames(300)
	check_eq(str(_hand_state()), str(held_state), "300 frames of the menu with him in the tongs: nothing moved")
	check_eq(player.global_position, at, "and neither did he")
	check(player.get("held_by") == hand(), "still held")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	await frames(10)
	check(hand().held == player or hand().escapes + hand().drops > 0, "unpaused, the turn goes on")
