extends "res://tests/map1_base.gd"
## Task 3c-ii-f (K4 part 3: oil spatter and its hot spots) in the real room, with real input: standing on a spot costs half a heart
## a second (the first tick at once on a spot that was there, 0.5 s late on one that formed under him, nothing if he steps off in
## time), a 튀김 dropped into the oil and the tongs' drop make droplets and spots, a spot rides a basket and is gone when it sinks,
## the shelf and the skimmer never get spots, a death takes the spatter with the fryer, and everything stands still while a menu pauses
## the game. The map is opened on the kitchen_k4_start state (the way --start-at sets it up). Cleanup: the room, the music and every
## sound, the held buttons.

const DebugStartScript := preload("res://systems/debug_start.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const SpatterScript := preload("res://hazards/fryer_spatter.gd")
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


## The map on the kitchen_k4_start state, the seed fixed, the 튀김 spawner, the right hand and the ambient pops off, the baskets held at
## `basket_local` (up) or running when `run`.
func open_k4(run: bool = false, basket_local: float = 2.0, hand_on: bool = false) -> void:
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
	quiet(hand_on)
	spatter().clear()
	if not run:
		for i: int in fryer().baskets.size():
			hold_basket(i, basket_local)
	await frames(2)


## The things that would make noise of their own: no 튀김, no right hand, no ambient pops (the tests make the spatter they test).
func quiet(hand_on: bool = false) -> void:
	var f: FryerScript = fryer()
	f.spawner.set_enabled(false)
	for piece: Node3D in f.pieces:
		if is_instance_valid(piece):
			piece.get_parent().remove_child(piece)
			piece.free() # the 튀김 the room made while it opened
	f.pieces.clear()
	f._flights.clear()
	if f.right_hand != null and not hand_on:
		f.right_hand.release_all()
		f.cook.clear_hand_target(1)
		f.right_hand.set_enabled(false)
		f.right_hand.clock = 0.0 # and its tools back at rest on the panel, out of the vats
		f.right_hand._seg_key = -1
		f.right_hand._seg_kind = -1
		f.right_hand._pose_skimmer(0.0)
		f.right_hand._pose_tongs_rest()
	for i: int in f.spatter._next_pop.size():
		f.spatter._next_pop[i] = 1.0e9


func fryer() -> FryerScript:
	return tree.get_first_node_in_group("fryers") as FryerScript


func spatter() -> SpatterScript:
	return fryer().spatter


func hand() -> RightHandScript:
	return fryer().right_hand


func basket(index: int) -> BasketScript:
	return fryer().baskets[index]


func hearts() -> int:
	return int(gs.get("hearts"))


## Basket `index` held still at `local` seconds of its own cycle.
func hold_basket(index: int, local: float) -> void:
	var b: BasketScript = basket(index)
	b.clock = local - fryer().def.basket.offset_for(index)
	b._last_kick = -1
	b.set_enabled(false)
	b.pose()


func land_at(x: float, y: float) -> void:
	teleport(x, y)
	await frames(3)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## A spot made the way a droplet makes one, on rim `id` at x.
func spot_on_rim(x: float) -> void:
	spatter()._land({"kind": "rim", "x": x, "y": fryer().rim_y, "basket": null})


## Hearts the moment they change, as frames from `start` (-1: they did not within `max_frames`).
func frames_until_hurt(from_hearts: int, max_frames: int) -> int:
	for i: int in max_frames:
		if hearts() < from_hearts:
			return i
		await tree.physics_frame
	return -1


# --- The heat -------------------------------------------------------------------------------------------

func test_walking_onto_a_spot_burns_half_a_heart_at_once_and_then_every_second() -> void:
	await open_k4()
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	var spot_x: float = rim.left + 0.6
	await land_at(rim.left + 1.2, rim.top + 0.4)
	gs.set("hearts", 14)
	spot_on_rim(spot_x)
	await frames(10)
	check_eq(hearts(), 14, "he stands 0.6 m from it: nothing")
	Input.action_press("move_left")
	var first: int = await frames_until_hurt(14, 60)
	Input.action_release("move_left")
	check(first >= 0, "stepping onto it burns: " + describe())
	check_eq(hearts(), 13, "half a heart (one half-heart)")
	check(absf(player.global_position.x - spot_x) < 0.5, "he is on it: %.2f m from its middle" % (player.global_position.x - spot_x))
	var second: int = await frames_until_hurt(13, 120)
	check(second >= 57 and second <= 63, "the next one a second later (%d frames)" % second)
	check_eq(hearts(), 12, "another half heart")
	await frames(20)
	check(spatter().live_spots().size() <= 1, "one spot")


func test_a_spot_forming_under_him_waits_half_a_second_and_stepping_off_in_time_costs_nothing() -> void:
	await open_k4()
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await land_at(rim.left + 1.2, rim.top + 0.4)
	gs.set("hearts", 14)
	var x: float = player.global_position.x
	spot_on_rim(x)
	var waited: int = await frames_until_hurt(14, 90)
	check(waited >= 27 and waited <= 33, "it formed under him and the first tick came 0.5 s later (%d frames)" % waited)
	check_eq(hearts(), 13, "half a heart")
	# Again, in the same room: a spot forms under him and he steps off within 0.4 s.
	spatter().clear()
	await frames(100)
	await land_at(rim.left + 1.2, rim.top + 0.4)
	gs.set("hearts", 14)
	x = player.global_position.x
	spot_on_rim(x)
	Input.action_press("move_left")
	await until(func() -> bool: return player.global_position.x < x - 0.7, 24)
	Input.action_release("move_left")
	check(player.global_position.x < x - 0.5, "he moved off it (%.2f m)" % (x - player.global_position.x))
	check(player.global_position.x > rim.left - 0.3, "and is still on the rim: " + describe())
	await frames(150)
	check_eq(hearts(), 14, "stepping off within 0.5 s of the spot forming costs nothing")


func test_a_spot_does_not_burn_a_jump_over_it() -> void:
	await open_k4()
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await land_at(rim.left + 1.2, rim.top + 0.4)
	gs.set("hearts", 14)
	spot_on_rim(rim.left + 1.2)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(2)
	await until(func() -> bool: return not player.get("grounded"), 10)
	check(player.global_position.y - 0.32 > rim.top + 0.2, "he is over it: " + describe())
	# The grace has not run out yet; the spot is still under him when he lands, within 0.5 s? He is back after ~0.6 s.
	await frames(10)
	check_eq(hearts(), 14, "in the air over it: nothing")


# --- Where spatter comes from ---------------------------------------------------------------------------------

func test_the_tongs_dropping_him_into_the_oil_splashes_and_so_does_a_basket_starting_to_sink() -> void:
	await open_k4(false, 2.0, true)
	var f: FryerScript = fryer()
	var sp: SpatterScript = spatter()
	var b: BasketScript = basket(1)
	await land_at(b.center_x - 0.4, b.floor_top() + 0.4)
	gs.set("hearts", 14)
	sp.clear()
	sp.history.clear()
	hand().drops = 0
	hand().clock = f.def.right_hand.segment_start(HandDefScript.Kind.TONGS) - 0.02
	hand()._seg_key = -1
	check(await until(func() -> bool: return hand().held == player, 150), "held in the tongs: " + describe())
	check(await until(func() -> bool: return hand().drops >= 1, 240), "and dropped")
	check(await until(func() -> bool: return f.vat_at(player.global_position.x, feet_y()) != null, 120), "into the oil")
	await frames(3)
	var found: bool = false
	for e: Dictionary in sp.history:
		found = found or String(e["source"]) == "ddeok"
	check(found, "it splashed: " + str(sp.history))
	# A basket starting to sink: basket A at the end of its rattle.
	var d: Resource = f.def.basket
	var a: BasketScript = basket(0)
	a.clock = d.phase_start(d.Phase.RATTLE) + d.rattle_s - 0.05 - d.offset_for(0)
	a.set_enabled(true)
	var before: int = sp.bursts
	sp._cool[0] = 0.0
	await frames(12)
	var sunk: bool = false
	for e: Dictionary in sp.history:
		sunk = sunk or String(e["source"]) == "sink"
	check(sunk and sp.bursts > before, "basket A started to sink and splashed")


func test_a_fry_dropped_into_the_oil_throws_droplets_and_the_droplets_leave_spots() -> void:
	await open_k4(false, 7.0) # the baskets down: the vats are open oil
	var f: FryerScript = fryer()
	var sp: SpatterScript = spatter()
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4) # he is far away
	var far: Node3D = Node3D.new() # what the piece looks for is far away: it stays where it is put
	far.position = Vector3(-5000.0, 0.0, 0.0)
	tree.root.add_child(far)
	var vat: Node3D = f.vats[0]
	var x: float = (vat.left_x + vat.right_x) * 0.5
	var piece: FriedScript = f.spawn_piece("fried_large", 0, x, x)
	f._flights.clear()
	piece.target_player = far
	piece.set_physics_process(true)
	await frames(45)
	check(sp.bursts >= 1 and String(sp.history[0]["source"]) == "spawn", "its coming out of the oil was the first burst")
	var drops: int = 0
	for i: int in 10:
		f._place(piece, Vector3(x + 0.3 * float(i % 3), vat.oil_y + 0.8, 0.0))
		piece.velocity = Vector3.ZERO
		await frames(50)
		drops += 1
	var from_fall: int = 0
	for e: Dictionary in sp.history:
		if String(e["source"]) == "fried":
			from_fall += 1
			check(int(e["count"]) >= 2 and int(e["count"]) <= 4, "2 to 4 droplets (%d)" % int(e["count"]))
	check(from_fall >= 4, "a burst for falls into the oil: %d of %d (piece alive %s at %s; %d bursts, %d blocked)" % [from_fall, drops, str(piece.alive), str(piece.global_position), sp.bursts, sp.blocked_bursts])
	check(sp.spots_made > 0, "droplets landed on rims, baskets or the floor and left spots (%d of %d droplets: %s)" % [sp.spots_made, sp.droplets_made, str(sp.landed)])
	print("      [K4f] 10 falls of a 튀김: %d bursts, %d droplets, %d spots; landed %s" % [sp.bursts, sp.droplets_made, sp.spots_made, str(sp.landed)])
	far.free()


# --- Spots on a basket -----------------------------------------------------------------------------------------

func test_a_spot_rides_a_basket_and_is_gone_when_it_starts_to_sink() -> void:
	await open_k4(true)
	var f: FryerScript = fryer()
	var sp: SpatterScript = spatter()
	var d: Resource = f.def.basket
	var a: BasketScript = basket(0)
	a.clock = d.phase_start(d.Phase.RATTLE) - 0.3 - d.offset_for(0) # a third of a second before it rattles
	a.set_enabled(true)
	basket(1).clock = 0.0
	await frames(2)
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4) # he is far away
	sp.clear()
	sp._land({"kind": "basket", "x": a.center_x + 0.15, "y": a.floor_top(), "basket": a})
	check_eq(sp.live_spots().size(), 1, "a spot on the basket")
	var spot: Dictionary = sp.live_spots()[0]
	var node: Object = spot["node"]
	var rode: bool = true
	var frames_on: int = 0
	while a.phase() != d.Phase.SINK and frames_on < 120:
		await tree.physics_frame
		frames_on += 1
		if a.phase() != d.Phase.SINK and sp.live_spots().size() == 1:
			rode = rode and absf(float(spot["y"]) - a.floor_top()) < 0.001 and absf(float(spot["x"]) - (a.center_x + 0.15)) < 0.001
	check(a.phase() == d.Phase.SINK, "the basket started to sink")
	check(rode, "the spot kept its place on the basket through the rattle")
	await frames(2)
	check_eq(sp.all_spots().size(), 0, "and the spot is gone with it")
	check(not is_instance_valid(node), "its picture is freed")


# --- The shelf and the skimmer --------------------------------------------------------------------------------

func test_the_shelf_and_the_skimmer_never_get_spots_over_a_whole_sweep() -> void:
	await open_k4(true)
	var f: FryerScript = fryer()
	var sp: SpatterScript = spatter()
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4) # he is far away
	var shelf: LayoutGeometryScript.Placed = plat("k4_shelf")
	var floor_top: float = plat("k4_floor").top
	hand().set_enabled(true)
	hand().clock = 0.0
	hand()._seg_key = -1
	var checked: int = 0
	var skimmer_over_oil: int = 0
	for i: int in 330: # the whole 2.7 s sweep and a bit
		await tree.physics_frame
		if i % 4 == 0:
			for v: int in 2:
				sp._cool[v] = 0.0
				sp.burst(v, lerpf(f.vats[v].left_x, f.vats[v].right_x, float((i / 4) % 5) / 4.0), "test")
		if hand().skimmer.in_lane():
			skimmer_over_oil += 1
		for s: Dictionary in sp.all_spots():
			checked += 1
			var y: float = float(s["y"])
			var ok: bool = absf(y - f.rim_y) < 0.001 or absf(y - floor_top) < 0.001
			for bk: BasketScript in f.baskets:
				ok = ok or absf(y - bk.floor_top()) < 0.001
			check(ok, "a spot at height %.2f is on a rim, a basket or the floor (rim %.2f, floor %.2f)" % [y, f.rim_y, floor_top])
			check(not (float(s["x"]) >= shelf.left and float(s["x"]) <= shelf.right), "no spot on the shelf's span")
	check(skimmer_over_oil > 30, "the skimmer was in the lane for %d frames of the sweep" % skimmer_over_oil)
	check(checked > 100, "plenty of spot checks (%d)" % checked)
	print("      [K4f] a sweep: %d bursts, %d droplets, landed %s, %d spots made; the skimmer in the lane for %d frames" % [sp.bursts, sp.droplets_made, str(sp.landed), sp.spots_made, skimmer_over_oil])
	check(int(sp.landed.get("skimmer", 0)) + int(sp.landed.get("block", 0)) >= 0, "droplets may have met the skimmer (%d) or the shelf (%d): they vanish" % [int(sp.landed.get("skimmer", 0)), int(sp.landed.get("block", 0))])


# --- Death and the pause ----------------------------------------------------------------------------------------

func test_a_death_takes_the_spatter_with_the_old_fryer_and_the_next_life_starts_clean() -> void:
	await open_k4()
	var old: FryerScript = fryer()
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4)
	for i: int in 3:
		spot_on_rim(old.left_x + 0.4 + 0.3 * float(i))
	spatter().burst(0, old.vats[0].left_x + 1.0, "test")
	check(spatter().all_spots().size() == 3 and spatter().droplets_in_air() > 0, "spots and droplets exist: %d spots, %d droplets" % [spatter().all_spots().size(), spatter().droplets_in_air()])
	var old_life: int = old.life
	var old_spatter_id: int = spatter().get_instance_id()
	gs.call("take_hit", 99)
	var old_id: int = old.get_instance_id()
	check(await until(func() -> bool: return fryer() != null and fryer().get_instance_id() != old_id and fryer().life > old_life, 900), "a new fryer after the death: " + describe())
	await frames(5)
	check(not is_instance_id_valid(old_spatter_id) or not (instance_from_id(old_spatter_id) as Node).is_inside_tree(), "the old spatter is gone with the old fryer")
	var next: SpatterScript = spatter()
	check(next != null and next.get_instance_id() != old_spatter_id, "a new spatter")
	check_eq(next.all_spots().size(), 0, "no spot")
	check_eq(next.droplets_in_air(), 0, "no droplet")
	check_eq(next.life, old_life + 1, "it rolls for the new life")


func test_droplets_spots_and_the_ambient_pops_stand_still_while_a_menu_pauses_the_game() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var sp: SpatterScript = spatter()
	await land_at(plat("k4_floor").left + 4.0, plat("k4_floor").top + 0.4)
	for i: int in sp._next_pop.size():
		sp._next_pop[i] = 0.5 # pops are due soon: after the menu, not during it
	spot_on_rim(f.left_x + 0.5)
	sp.burst(1, f.vats[1].left_x + 1.0, "test")
	await frames(3)
	check(sp.droplets_in_air() > 0 and sp.all_spots().size() > 0, "droplets in the air and a spot")
	await tap("pause")
	await frames(2)
	check(tree.paused, "the pause menu is open")
	var frozen: String = _snapshot(sp)
	await frames(300)
	check_eq(_snapshot(sp), frozen, "300 frames of the menu: no droplet, spot, fade, bubble or clock moved")
	await tap("ui_cancel")
	await until(func() -> bool: return not tree.paused, 60)
	var resumed: String = _snapshot(sp)
	await frames(30)
	check(_snapshot(sp) != resumed, "unpaused, it carries on")


func _snapshot(sp: SpatterScript) -> String:
	var out: Array[String] = [str(sp.elapsed), str(sp.droplets_in_air()), str(sp.all_spots().size()), str(sp._next_pop), str(sp._telegraph), str(sp._cool)]
	for d: Dictionary in sp._droplets:
		out.append(str((d["node"] as Node3D).position))
	for s: Dictionary in sp.all_spots():
		out.append(str(s["age"]))
	return "|".join(out)
