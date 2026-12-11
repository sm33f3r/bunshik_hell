extends "res://tests/map1_base.gd"
## Task 3c-ii-d (K4 part 1) in the real room, with real input: through the curtain with no button (the strips never block,
## the room is revealed), a chasing 라면 following him through, floating in the fryer oil and jumping out, the oil's burns,
## a fryer 튀김 landing on the floor, re-fry, the cook's clogs to stand on, and the debug-only kitchen_k4_start.
## The map is opened on the kitchen_k4_start state (the way --start-at sets it up); a teleport only puts him at the start
## of a test. Cleanup: the room, the music and every sound, the temporary save.

const DebugStartScript := preload("res://systems/debug_start.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const CurtainScript := preload("res://hazards/kitchen_curtain.gd")
const FriedScript := preload("res://enemies/fried.gd")

const START_ID := "kitchen_k4_start"
const SEED: int = 4242
const TEMP_SAVE := "user://test_tmp_k4_run_save.json"

var _saves: SaveSystemScript = null


func after_each() -> void:
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")
	if _saves != null:
		DirAccess.remove_absolute(_saves.save_path)
		_saves.free()
		_saves = null


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The map on the kitchen_k4_start state (what --start-at=kitchen_k4_start sets up), the seed fixed. `spawner_on` false
## stops the fryer's 튀김.
func open_k4(spawner_on: bool = false) -> void:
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
	if fryer() != null and not spawner_on:
		fryer().spawner.set_enabled(false)
	await frames(2)


func fryer() -> FryerScript:
	return tree.get_first_node_in_group("fryers") as FryerScript


func curtain() -> CurtainScript:
	return tree.get_first_node_in_group("curtains") as CurtainScript


func hearts() -> int:
	return int(gs.get("hearts"))


func walk_to(x: float, max_frames: int = 600) -> void:
	var dir: String = "move_right" if x > player.global_position.x else "move_left"
	Input.action_press(dir)
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	await until(func() -> bool: return (x - player.global_position.x) * sign_x < 0.2, max_frames)
	Input.action_release(dir)
	await frames(8)


## Jumps, steers toward `target_x` a moment later, lets go of the direction as he comes over it; waits until he lands.
func hop_to(target_x: float, steer_after: int = 4) -> void:
	var dir: String = "move_right" if target_x > player.global_position.x else "move_left"
	var sign_x: float = 1.0 if dir == "move_right" else -1.0
	Input.action_press("jump")
	for i: int in 150:
		await tree.physics_frame
		if i == steer_after:
			Input.action_press(dir)
		if i == 24:
			Input.action_release("jump")
		if i >= steer_after and (target_x - player.global_position.x) * sign_x < 0.3:
			Input.action_release(dir)
		if i > 6 and player.get("grounded"):
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await frames(20)


## Puts him at (x, y) and waits until he has landed (the grounded flag of before the teleport is stale for a frame or two).
func land_at(x: float, y: float) -> void:
	teleport(x, y)
	await frames(3)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Puts him over the middle of vat `index` and lets him drop into the oil.
func drop_into_oil(index: int, along: float = 0.5) -> void:
	var vat: Node3D = fryer().vats[index]
	await land_at(lerpf(vat.left_x, vat.right_x, along), vat.float_y + 0.6)


# --- The curtain -----------------------------------------------------------------------------------------

func test_the_start_is_debug_only_just_before_the_curtain_and_is_never_saved() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	check(c != null and fryer() != null, "the curtain and the fryer are built")
	if c == null:
		return
	check_eq(gs.checkpoint_id, START_ID, "he starts at kitchen_k4_start")
	check(gs.debug_only_start, "a debug-only start")
	check(flow.layout.find_checkpoint(START_ID).debug_only, "marked debug only in the layout")
	var gap: float = c.center_x - player.global_position.x
	check(gap > 0.5 and gap < 6.0, "just before the curtain: %.2f m" % gap)
	check(c.is_hidden(), "from here the fryer room is hidden")
	_saves = SaveSystemScript.new()
	_saves.save_path = TEMP_SAVE
	check(not _saves.save_game(gs), "saving is refused")
	check(not FileAccess.file_exists(TEMP_SAVE), "nothing is written")


func test_he_walks_through_the_curtain_with_no_button_the_strips_sway_and_settle_and_the_room_is_revealed() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	var max_speed: float = 0.0
	var slowest_in_doorway: float = INF
	var swung: float = 0.0
	var revealed_at: float = INF
	Input.action_press("move_right")
	for i: int in 300:
		await tree.physics_frame
		var x: float = player.global_position.x
		swung = maxf(swung, c.max_swing())
		max_speed = maxf(max_speed, absf(player.velocity.x))
		if absf(x - c.center_x) < 1.0 and i > 20:
			slowest_in_doorway = minf(slowest_in_doorway, absf(player.velocity.x))
		if c.revealing and revealed_at == INF:
			revealed_at = x
		if x > c.center_x + 4.0:
			break
	Input.action_release("move_right")
	check(player.global_position.x > c.center_x + 4.0, "through and past it holding only right: " + describe())
	check(slowest_in_doorway > max_speed * 0.9, "the strips never slowed him: %.2f of %.2f m/s" % [slowest_in_doorway, max_speed])
	check(c.contacts > 0 and swung > 0.02, "the strips swayed (%.3f rad)" % swung)
	check(revealed_at >= c.center_x - 0.05 and revealed_at < c.center_x + 0.5, "revealed as he got halfway: x %.2f, middle %.2f" % [revealed_at, c.center_x])
	await frames(roundi(c.def.fade_s * 60.0) + 5)
	check(c.cover == 0.0, "the occluder has faded out")
	await frames(600)
	check(c.max_swing() < 0.01, "the strips settled behind him (%.4f rad)" % c.max_swing())


func test_a_chasing_ramen_follows_him_through_the_curtain() -> void:
	await open_k4()
	var c: CurtainScript = curtain()
	var ramen: Node3D = flow.builder.call("spawn_extra", load("res://enemies/ramen_later.tscn"), "kitchen_k4",
		Vector3(c.center_x - 6.0, plat("k4_floor").top + 0.2, 0.0), "ramen_k4")
	check(ramen != null, "a later 라면 behind him")
	if ramen == null:
		return
	ramen.set("awake", true)
	await walk_to(c.center_x + 7.0)
	var contacts_before: int = c.contacts
	await until(func() -> bool: return ramen.global_position.x > c.center_x + 1.0 or not ramen.get("alive"), 900)
	check(ramen.get("alive"), "it lives")
	check(ramen.global_position.x > c.center_x + 1.0, "it chased him through the doorway: x %.2f, doorway %.2f" % [ramen.global_position.x, c.center_x])
	check(c.contacts > contacts_before, "and pushed through the strips")


# --- The oil ---------------------------------------------------------------------------------------------

func test_he_floats_in_the_oil_keeps_his_full_jump_and_jumps_out_onto_a_rim() -> void:
	await open_k4()
	var vat: Node3D = fryer().vats[0]
	await drop_into_oil(0)
	check(player.get("grounded"), "he floats (stands on the surface): " + describe())
	gs.set("hearts", 14)
	var start: float = feet_y()
	var peak: float = start
	Input.action_press("jump")
	for i: int in 60:
		await tree.physics_frame
		peak = maxf(peak, feet_y())
	Input.action_release("jump")
	await until(func() -> bool: return player.get("grounded"), 120)
	var reach_height: float = 2.204
	check(peak - start > reach_height * 0.95, "a full jump from the oil: %.2f m (on land %.2f)" % [peak - start, reach_height])
	gs.set("hearts", 14)
	await land_at(vat.left_x + (vat.right_x - vat.left_x) * 0.5, vat.float_y + 0.3)
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_1")
	await hop_to((rim.left + rim.right) * 0.5)
	check(on_top_of("k4_rim_1"), "from the middle of the vat one jump gets him onto the rim: " + describe())
	check(state() != "dead", "alive")


func test_the_oil_burns_a_heart_0_25_s_in_then_every_second_and_leaving_resets_it() -> void:
	await open_k4()
	var vat: Node3D = fryer().vats[1]
	var rim: LayoutGeometryScript.Placed = plat("k4_rim_2")
	await land_at((rim.left + rim.right) * 0.5, rim.top + 0.4)
	gs.set("hearts", 14)
	await frames(60)
	check_eq(hearts(), 14, "on the rim: no heat")
	# Into the oil.
	var hits: Array[int] = []
	var entered: int = -1
	var last: int = hearts()
	teleport(lerpf(vat.left_x, vat.right_x, 0.5), vat.oil_y + 0.05 + 0.32)
	for i: int in 160:
		await tree.physics_frame
		if entered < 0 and fryer().vat_at(player.global_position.x, feet_y()) != null:
			entered = i
		if hearts() != last:
			hits.append(i - entered)
			check_eq(last - hearts(), 2, "a heart a burn")
			last = hearts()
	check_eq(hits.size(), 3, "three burns in 2.6 s: at frames %s after getting in" % str(hits))
	if hits.size() == 3:
		check(absi(hits[0] - 15) <= 2, "the first 0.25 s in (frame %d)" % hits[0])
		check(absi(hits[1] - hits[0] - 60) <= 2 and absi(hits[2] - hits[1] - 60) <= 2, "then one a second")
	# Out onto the rim and back in: the clock starts over.
	await hop_to((rim.left + rim.right) * 0.5)
	check(on_top_of("k4_rim_2"), "out onto the rim: " + describe())
	await frames(90)
	last = hearts()
	teleport(lerpf(vat.left_x, vat.right_x, 0.5), vat.oil_y + 0.05 + 0.32)
	await frames(12)
	check_eq(hearts(), last, "back in: nothing for the first 0.25 s")
	await frames(10)
	check_eq(hearts(), last - 2, "then the first burn")


# --- The fryer's 튀김 ------------------------------------------------------------------------------------

func test_a_fryer_piece_bubbles_arcs_out_and_lands_on_open_floor() -> void:
	await open_k4(true)
	var f: FryerScript = fryer()
	await land_at(f.landings[0].x - 2.0, plat("k4_floor").top + 0.4)
	gs.set("hearts", 14)
	var spawned: Array[Node3D] = []
	f.fry_spawned.connect(func(piece: Node3D) -> void: spawned.append(piece))
	var bubbled: Array[bool] = [false]
	f.spawner.telegraph_started.connect(func(_v: int, _x: float) -> void: bubbled[0] = true)
	await until(func() -> bool: return not spawned.is_empty(), 12 * 60)
	check(bubbled[0], "bubbles first")
	check(not spawned.is_empty(), "a piece came out within 11 s")
	if spawned.is_empty():
		return
	var piece: FriedScript = spawned[0] as FriedScript
	var top: float = -INF
	for i: int in 240:
		await tree.physics_frame
		if is_instance_valid(piece):
			top = maxf(top, piece.global_position.y)
		if f.flights_left() == 0:
			break
	await frames(20)
	check(is_instance_valid(piece) and piece.alive, "it lives")
	if not is_instance_valid(piece):
		return
	check(top > f.rim_y, "it arced over the rims (top %.2f)" % top)
	check(piece.is_on_floor(), "it stands on the floor")
	check(absf(piece.global_position.y - plat("k4_floor").top) < 0.15, "on the floor lane: y %.2f" % piece.global_position.y)
	var in_range: bool = false
	for r: Vector2 in f.landings:
		if piece.global_position.x >= r.x - 1.0 and piece.global_position.x <= r.y + 1.0:
			in_range = true
	check(in_range, "near its landing range: x %.2f" % piece.global_position.x)
	check_eq(piece.phase, FriedScript.Phase.ALIVE, "it comes out hot (not frozen)")


func test_a_worn_piece_falling_into_the_oil_is_refried_and_boiling_water_still_kills() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var vat: Node3D = f.vats[0]
	# A medium 김말이 made the way the game makes one (the fried_*.tscn scenes are old stationary dummies), dropped over the oil.
	var piece: FriedScript = FriedScript.new()
	piece.configure(load("res://data/enemies/fried_medium.tres"), f.m_per_cm)
	f.add_child(piece) # freed with the room
	piece.global_position = Vector3(lerpf(vat.left_x, vat.right_x, 0.5), vat.rim_y + 2.0, 0.0)
	piece.wake_now()
	check(piece.is_in_group("enemies"), "an enemy like any other")
	# Worn by two of his stomps (set up here: the test is about the oil).
	piece.receive_attack("stomp", 1.0)
	piece.receive_attack("stomp", 1.0)
	var worn: int = piece.durability_lost()
	check(worn > 0 and piece.alive, "worn: %d" % worn)
	var cue: Array[bool] = [false]
	piece.refried.connect(func() -> void: cue[0] = true)
	await until(func() -> bool: return cue[0], 120)
	check(cue[0], "it fell into the oil and was re-fried")
	check_eq(piece.durability_lost(), 0, "back to full durability")
	check_eq(f.refries, 1, "one re-fry")
	check(piece.alive, "alive")
	var table: Resource = load("res://data/reaction_table.tres")
	check_eq(table.call("lookup_all", "boiling_water", "fried")[0]["reaction"], "kill", "boiling water still kills 튀김")


# --- The cook ----------------------------------------------------------------------------------------------

func test_the_cooks_clogs_are_there_solid_and_never_stomp() -> void:
	await open_k4()
	var f: FryerScript = fryer()
	var feet: Node3D = f.cook_feet
	check(feet != null and (feet.get("feet") as Array).size() == 2, "two clogs")
	if feet == null:
		return
	var stomps: Array[int] = [0]
	feet.stomped.connect(func(_i: int, _c: int) -> void: stomps[0] += 1)
	var clog: Variant = (feet.get("feet") as Array)[0]
	var top: float = float(feet.call("foot_top", clog))
	await land_at(float(feet.call("foot_x", clog)), top + 0.6)
	check(player.get("grounded") and absf(feet_y() - top) < 0.08, "he stands on a clog: feet %.2f, clog top %.2f" % [feet_y(), top])
	gs.set("hearts", 14)
	await frames(600)
	check_eq(stomps[0], 0, "no stomp in 10 s")
	check_eq(hearts(), 14, "nothing hurt him")
	check(absf(feet_y() - top) < 0.08, "the clog never lifted")
