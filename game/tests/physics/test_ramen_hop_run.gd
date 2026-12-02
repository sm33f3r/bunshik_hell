extends "res://tests/map1_base.gd"
## Task 3c-i-e, real Map 1 scene: the 라면 hops up onto things and drops down while it chases. He moves and
## uses things with REAL input. (Teleports, putting the 라면 somewhere, taking other enemies and hazards away,
## adding a test block and refilling hearts or 나트륨 only set a scene up.) What the 라면 does is its own.

const RamenScript := preload("res://enemies/ramen.gd")
const HeavyObjectScript := preload("res://items/heavy_object.gd")
const UsableScript := preload("res://items/usable_object.gd")
const DispenserScript := preload("res://items/water_dispenser.gd")
const Layers := preload("res://systems/layers.gd")

const CUT: String = "ep01_ramen_first_intro"
const IDS: Array[String] = ["ttukbaegi", "pot", "steel_bowl", "ladle", "spoon", "chopsticks"]
const SHELF: Array[String] = ["ttukbaegi", "pot", "steel_bowl"]

## What the 라면 did since the last watch(): ticks and places.
var tick: int = 0
var crouches: Array[int] = []
var takeoffs: Array[int] = []
var landings: Array[int] = []
var landed_at: Array[Vector3] = []
var crouch_looks: Array[float] = []


# --- Helpers ----------------------------------------------------------------------------------------

func ramen() -> RamenScript:
	var found: Array[Node3D] = flow.builder.enemies_in_group("kitchen_front", "ramen")
	return found[0] as RamenScript if not found.is_empty() else null


func heavy(id: String) -> HeavyObjectScript:
	return flow.builder.fixture_nodes["heavy_" + id] as HeavyObjectScript


func dispenser() -> DispenserScript:
	return flow.builder.fixture_nodes["water_dispenser_1"] as DispenserScript


func floor_y() -> float:
	return plat("kitchen_floor").top


## Only the 라면 and the bottle are left, and no hazards. The bottle (it would come back if taken away) is at
## its left spot when asked for, else moved far off to the left, out of every test's way.
func setup_kitchen(keep_bottle: bool = false) -> void:
	await open_dining()
	(gs.get("seen_cutscenes") as Array).append(CUT)
	(gs.get("debug_spawn_overrides") as Dictionary)["ganjang_bottle"] = "under_last_table_left"
	flow.reset_sections()
	await frames(3)
	for node: Node in tree.get_nodes_in_group("enemies"):
		var file: String = (node.get_script() as Script).resource_path.get_file()
		if file == "ganjang_bottle.gd":
			if not keep_bottle:
				(node as Node3D).global_position.x = plat("kitchen_floor").left + 5.0
		elif file != "ramen.gd" and node.get("alive"):
			node.call("take_away", 0.0, 0.01)
	hazards_off(["chopsticks.gd", "giant_foot.gd", "gum_patch.gd"])
	gs.set("sodium", 7)
	await frames(3)


func shelve_ramen() -> void:
	var r: RamenScript = ramen()
	r.cancel_hop()
	r.process_mode = Node.PROCESS_MODE_DISABLED
	r.global_position = Vector3(plat("kitchen_floor").right - 3.0, floor_y() + 0.02, 0.0)


## Sets the 라면 down (its feet at y), after him, with no lash unless asked.
func put_ramen(x: float, y: float = NAN, lash: bool = false) -> void:
	var r: RamenScript = ramen()
	r.cancel_hop()
	r.process_mode = Node.PROCESS_MODE_INHERIT
	r.global_position = Vector3(x, (floor_y() if is_nan(y) else y) + 0.02, 0.0)
	r.velocity = Vector3.ZERO
	r.awake = true
	r.hop_cooldown = 0.0
	r.lash_cooldown = 0.0 if lash else 1000.0
	r.reset_physics_interpolation()


## Starts recording the 라면's hops.
func watch() -> void:
	tick = 0
	crouches.clear()
	takeoffs.clear()
	landings.clear()
	landed_at.clear()
	crouch_looks.clear()
	var r: RamenScript = ramen()
	if r.hop_crouched.get_connections().is_empty():
		r.hop_crouched.connect(func() -> void:
			crouches.append(tick)
			crouch_looks.append((r.get_node("Visual") as Node3D).scale.y / r.size_factor()))
		r.hopped.connect(func(_from: Vector3, _to: Vector3) -> void: takeoffs.append(tick))
		r.hop_landed.connect(func() -> void:
			landings.append(tick)
			landed_at.append(r.global_position))


## Runs until `cond`, keeping the tick count and his hearts full. True when it came true.
func run(cond: Callable, max_frames: int, refill: bool = true) -> bool:
	for i: int in max_frames:
		if cond.call():
			return true
		if refill and gs.hearts <= 6:
			gs.set("hearts", 14)
		await tree.physics_frame
		tick += 1
	return cond.call()


func stand(x: float, y: float) -> void:
	teleport(x, y + 0.5)
	await until(func() -> bool: return player.get("grounded"), 90)
	await frames(6)


## Real `special`: under a shelf object (offset along x), or on the table beside a table one.
func use(id: String, offset: float = -1.2) -> void:
	var object: HeavyObjectScript = heavy(id)
	var x: float = object.global_position.x
	gs.set("sodium", 7)
	if SHELF.has(id):
		await stand(x + offset, floor_y())
	else:
		await stand(x + 0.8, plat("kf_t2").top)
	await tap("special")
	check(object.used, id + " set off: " + describe())
	check(await until(func() -> bool: return object.phase == UsableScript.Phase.SPENT, 180), id + " landed")
	await frames(3)


## Did a hop come down with its feet at this height, over this x span?
func landed_on(top: float, left: float = -INF, right: float = INF) -> bool:
	for at: Vector3 in landed_at:
		if absf(at.y - top) < 0.08 and at.x >= left and at.x <= right:
			return true
	return false


## Every hop had its crouch before it, 0.25 s long and drawn low; none started under 0.6 s after a landing.
func check_telegraphs(why: String) -> void:
	check_eq(crouches.size(), takeoffs.size() + (1 if ramen().hop == RamenScript.Hop.CROUCH else 0), why + ": a crouch for every hop")
	for i: int in takeoffs.size():
		var held: int = takeoffs[i] - crouches[i]
		check(held >= 14 and held <= 18, "%s: crouch %d lasts about 0.25 s (%d ticks)" % [why, i, held])
		check(crouch_looks[i] < 0.75, "%s: crouch %d shows (drawn %.2f high)" % [why, i, crouch_looks[i]])
	for i: int in range(1, crouches.size()):
		var gap: int = crouches[i] - landings[i - 1]
		check(gap >= 35, "%s: cooldown before crouch %d (%d ticks)" % [why, i, gap])


func add_block(x: float, height: float) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.6, height, 4.0)
	shape.shape = box
	body.add_child(shape)
	room.add_child(body)
	body.global_position = Vector3(x, floor_y() + height * 0.5, 0.0)
	return body


func stairs_right() -> float:
	return plat("chair_kf_t2_9").right


# --- The numbers --------------------------------------------------------------------------------------

func test_the_hop_height_covers_every_stair_step_and_prop_and_no_more_than_needed() -> void:
	await setup_kitchen(true)
	var d: Resource = ramen().def
	var height: float = d.get("chase_hop_height_m")
	var tallest: float = plat("kf_t2").top - plat("chair_kf_t2_1").top
	check(height >= tallest and height - tallest < 0.1, "just enough for the last step onto the table (%.3f)" % tallest)
	for i: int in range(1, 9):
		check(plat("chair_kf_t2_%d" % i).top - plat("chair_kf_t2_%d" % (i + 1)).top <= height, "step %d" % i)
	check(plat("chair_kf_t2_9").top - floor_y() <= height, "floor to the bottom step")
	for id: String in IDS:
		check(heavy(id).size_m.y <= height, id)
	check(float(flow.builder.enemies_in_group("kitchen_front", "bottle")[0].get("body_height")) <= height, "the bottle")
	check(plat("kf_t1").left > 0.0 and plat("kf_t2").left - plat("kf_t1").right <= float(d.get("chase_hop_gap_m")), "the table gap")
	check_eq([d.get("chase_hop_crouch_s"), d.get("chase_hop_cooldown_s")], [0.25, 0.6], "crouch and cooldown")


# --- Things in its way --------------------------------------------------------------------------------

func test_it_hops_onto_each_used_prop_and_on_past_it() -> void:
	await setup_kitchen()
	for id: String in IDS:
		var object: HeavyObjectScript = heavy(id)
		shelve_ramen()
		await use(id)
		var top: float = object.global_position.y + object.size_m.y
		var left: float = object.global_position.x - object.size_m.x * 0.5
		var right: float = object.global_position.x + object.size_m.x * 0.5
		await stand(left - 6.0, floor_y())
		put_ramen(right + ramen().body_size().x * 0.5 + 0.6)
		watch()
		check(await run(func() -> bool: return ramen().global_position.x < left - 1.0 and ramen().is_on_floor(), 360),
			"%s: it got past: %.2f vs %.2f" % [id, ramen().global_position.x, left])
		check(landed_on(top, left - 0.1, right + 0.1), "%s (%.2f high): it hopped onto it: %s" % [id, object.size_m.y, str(landed_at)])
		check_telegraphs(id)
		shelve_ramen()
		object.reset()


func test_it_hops_onto_the_standing_bottle() -> void:
	await setup_kitchen(true)
	var bottle: Node3D = flow.builder.enemies_in_group("kitchen_front", "bottle")[0]
	var x: float = bottle.global_position.x
	var top: float = bottle.global_position.y + float(bottle.get("body_height"))
	shelve_ramen()
	await stand(x - 6.0, floor_y())
	put_ramen(x + 3.0)
	watch()
	check(await run(func() -> bool: return ramen().global_position.x < x - 2.0 and ramen().is_on_floor(), 360), "it got past")
	check(landed_on(top, x - 0.5, x + 0.5), "onto the bottle (%.2f): %s" % [top, str(landed_at)])
	check(not bottle.get("fallen"), "which still stands")
	check_telegraphs("bottle")


## A block between them: up to the hop height it goes over, any higher it stays stopped.
func test_it_does_not_hop_anything_taller_than_its_hop() -> void:
	await setup_kitchen()
	var x: float = stairs_right() + 8.0
	await stand(x - 5.0, floor_y())
	for height: float in [1.75, 3.0, 12.0]:
		var block: StaticBody3D = add_block(x, height)
		await frames(2)
		put_ramen(x + 2.5)
		watch()
		await run(func() -> bool: return false, 180)
		check_eq(crouches.size(), 0, "%.2f m: no crouch" % height)
		check(ramen().global_position.x > x + 0.3 and ramen().global_position.y - floor_y() < 0.05, "%.2f m: stopped by it" % height)
		shelve_ramen()
		block.free()
	var low: StaticBody3D = add_block(x, 1.55)
	await frames(2)
	put_ramen(x + 2.5)
	watch()
	check(await run(func() -> bool: return ramen().global_position.x < x - 1.0, 360), "1.55 m: over it")
	low.free()


# --- The chair stairs and the tables ------------------------------------------------------------------

func test_with_him_on_the_table_it_climbs_the_chair_stairs_step_by_step_and_reaches_him() -> void:
	await setup_kitchen()
	var table: LayoutGeometryScript.Placed = plat("kf_t2")
	shelve_ramen()
	await stand(table.left + 3.0, table.top)
	gs.set("hearts", 14)
	put_ramen(stairs_right() + 8.0)
	watch()
	check(await run(func() -> bool: return gs.hearts < 14, 2400, false),
		"it reaches him: 라면 (%.1f, %.1f) %s" % [ramen().global_position.x, ramen().global_position.y, describe()])
	check_eq(gs.hearts, 12, "one heart")
	for i: int in range(9, 0, -1):
		var step: LayoutGeometryScript.Placed = plat("chair_kf_t2_%d" % i)
		check(landed_on(step.top, step.left - 0.1, step.right + 0.1), "it stood on step %d" % i)
	check(landed_on(table.top, table.left, table.right + 0.1), "and hopped onto the table: " + str(landed_at))
	check_eq(landings.size(), 10, "ten hops: nine steps and the table")
	check_telegraphs("stairs")


## He waits right under nothing but the table: the way up is the stairs, so it goes there.
func test_from_under_the_table_it_goes_to_the_stairs_instead_of_waiting_below() -> void:
	await setup_kitchen()
	var table: LayoutGeometryScript.Placed = plat("kf_t2")
	shelve_ramen()
	await stand(table.left + 6.0, table.top)
	put_ramen(table.left + 6.0) # on the floor, straight under him
	watch()
	var first: float = ramen().global_position.x
	await run(func() -> bool: return false, 120)
	check(ramen().global_position.x > first + 3.0, "it heads right, to the chair stairs (%.1f from %.1f)" % [ramen().global_position.x, first])
	check(await run(func() -> bool: return ramen().global_position.y > table.top - 0.1 and ramen().is_on_floor(), 3000),
		"and gets up there: (%.1f, %.1f)" % [ramen().global_position.x, ramen().global_position.y])


func test_it_hops_the_gap_to_the_first_table() -> void:
	await setup_kitchen()
	var near: LayoutGeometryScript.Placed = plat("kf_t2")
	var far: LayoutGeometryScript.Placed = plat("kf_t1")
	shelve_ramen()
	await stand(far.left + 3.0, far.top)
	gs.set("hearts", 14)
	put_ramen(near.left + 4.0, near.top)
	watch()
	check(await run(func() -> bool: return gs.hearts < 14, 600, false), "it reaches him: " + describe())
	check(landed_on(far.top, far.left, far.right), "by a hop onto kf_t1: " + str(landed_at))


func test_when_he_drops_to_the_floor_it_follows_down() -> void:
	await setup_kitchen()
	var table: LayoutGeometryScript.Placed = plat("kf_t2")
	for x: float in [table.left + 4.0, table.right - 4.0]:
		shelve_ramen()
		await stand(x, floor_y())
		put_ramen(table.left + 7.0, table.top)
		watch()
		gs.set("hearts", 14)
		check(await run(func() -> bool: return gs.hearts < 14, 2400, false),
			"to x %.1f: it came down to him: 라면 (%.1f, %.1f)" % [x, ramen().global_position.x, ramen().global_position.y])
		check(ramen().global_position.y - floor_y() < 1.0, "on the floor")
		await frames(90)


## The bottom chair step hangs too low to walk under: both ways it goes over it.
func test_on_the_floor_it_gets_past_the_bottom_chair_step_both_ways() -> void:
	await setup_kitchen()
	var step: LayoutGeometryScript.Placed = plat("chair_kf_t2_9")
	for dir: float in [-1.0, 1.0]:
		var from: float = (step.left + step.right) * 0.5 - dir * 7.0
		var to: float = (step.left + step.right) * 0.5 + dir * 7.0
		shelve_ramen()
		await stand(to, floor_y())
		put_ramen(from)
		watch()
		gs.set("hearts", 14)
		check(await run(func() -> bool: return gs.hearts < 14, 900, false),
			"%+.0f: it reaches him: 라면 (%.1f, %.1f) %s" % [dir, ramen().global_position.x, ramen().global_position.y, describe()])
		check(landed_on(step.top, step.left - 0.1, step.right + 0.1), "%+.0f: over the step: %s" % [dir, str(landed_at)])
		await frames(90)


## Under the bottom step it cannot get to him: it stays beside it and lashes, instead of hopping about on top.
func test_with_him_under_the_bottom_step_it_waits_beside_it_and_lashes() -> void:
	await setup_kitchen()
	var step: LayoutGeometryScript.Placed = plat("chair_kf_t2_9")
	shelve_ramen()
	await stand((step.left + step.right) * 0.5, floor_y())
	check(feet_y() - floor_y() < 0.05, "he is on the floor under it: " + describe())
	gs.set("hearts", 14)
	put_ramen(step.right + 6.0, NAN, true)
	watch()
	check(await run(func() -> bool: return gs.hearts < 14, 600, false), "it hits him")
	check_eq(crouches.size(), 0, "without hopping onto the step")


# --- Landing on him -----------------------------------------------------------------------------------

func test_landing_on_him_is_one_contact_hit() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("pot")
	shelve_ramen()
	await use("pot")
	var x: float = object.global_position.x
	await stand(x, object.global_position.y + object.size_m.y)
	check(absf(feet_y() - object.size_m.y - floor_y()) < 0.1, "he stands on the pot: " + describe())
	gs.set("hearts", 14)
	put_ramen(x + object.size_m.x * 0.5 + ramen().body_size().x * 0.5 + 0.1, NAN, true)
	watch()
	check(await run(func() -> bool: return not takeoffs.is_empty(), 90, false), "it hops")
	check_eq(gs.hearts, 14, "nothing yet: no lash reaches him up there, nothing touches him")
	check(await run(func() -> bool: return not landings.is_empty(), 90, false), "it lands")
	ramen().lash_cooldown = 1000.0
	await run(func() -> bool: return false, 6, false)
	check_eq(gs.hearts, 12, "one heart, once")


# --- Water: the prop no longer traps it ---------------------------------------------------------------

func test_a_prop_between_it_and_the_dispenser_is_hopped_and_he_pours_on_it() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("steel_bowl")
	var spout: float = dispenser().spout_x
	shelve_ramen()
	await use("steel_bowl")
	var x: float = object.global_position.x
	check(x < spout - 1.0, "the prop is left of the spout")
	await stand(spout + 2.5, floor_y())
	put_ramen(x - 3.0)
	watch()
	check(await run(func() -> bool: return absf(ramen().global_position.x - spout) <= 0.5 and ramen().is_on_floor(), 600),
		"it is under the spout: %.2f vs %.2f" % [ramen().global_position.x, spout])
	check(landed_on(object.global_position.y + object.size_m.y), "over the bowl")
	gs.set("sodium", 3)
	await tap("special")
	await frames(3)
	check_eq(ramen().swell_stage, 1, "the pour wets it")


func test_swollen_it_still_hops_a_prop_and_the_bottom_step() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("ttukbaegi")
	shelve_ramen()
	await use("ttukbaegi")
	for stage: int in [1, 2]:
		await stand(object.global_position.x - 7.0, floor_y())
		put_ramen(object.global_position.x + 4.0)
		var r: RamenScript = ramen()
		r.swell_stage = stage
		r.wear_left = 1000.0
		r.call("_apply_size")
		watch()
		check(await run(func() -> bool: return r.global_position.x < object.global_position.x - 3.0 and r.is_on_floor(), 600),
			"stage %d: past the prop (%.1f)" % [stage, r.global_position.x])
		var step: LayoutGeometryScript.Placed = plat("chair_kf_t2_9")
		await stand(step.left - 6.0, floor_y())
		put_ramen(step.right + 3.0)
		watch()
		check(await run(func() -> bool: return r.global_position.x < step.left - 1.0 and r.is_on_floor() \
			and r.global_position.y - floor_y() < 0.1, 900),
			"stage %d: past the bottom step (%.1f, %.1f)" % [stage, r.global_position.x, r.global_position.y])


func test_killed_in_the_air_its_heap_comes_down() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("pot")
	shelve_ramen()
	await use("pot")
	await stand(object.global_position.x - 7.0, floor_y())
	put_ramen(object.global_position.x + 2.5)
	watch()
	check(await run(func() -> bool: return ramen().hop == RamenScript.Hop.AIR, 120), "in the air")
	await frames(4)
	ramen().debug_defeat()
	await frames(2)
	var y: float = ramen().global_position.y
	check(absf(y - floor_y()) < 0.05 or absf(y - floor_y() - object.size_m.y) < 0.05, "the heap lies on something (%.2f)" % y)


# --- Pinned -------------------------------------------------------------------------------------------

func test_pinned_it_does_not_hop_and_after_it_tears_free_it_hops_again() -> void:
	await setup_kitchen()
	var weight: HeavyObjectScript = heavy("ttukbaegi")
	var pot: HeavyObjectScript = heavy("pot")
	shelve_ramen()
	await use("pot")
	var x: float = weight.global_position.x
	var r: RamenScript = ramen()
	await stand(x - 1.5, floor_y())
	put_ramen(x)
	r.set_physics_process(false) # it holds still while the thing falls
	gs.set("sodium", 7)
	await frames(1)
	await tap("special")
	check(await until(func() -> bool: return weight.phase == UsableScript.Phase.SPENT, 180), "landed")
	r.set_physics_process(true)
	check(r.is_pinned(), "pinned")
	await stand(pot.global_position.x + 5.0, floor_y())
	watch()
	check(await run(func() -> bool: return not r.is_pinned(), 700), "the pin ends")
	check_eq(crouches.size(), 0, "no hop while pinned")
	check(r.alive, "it got away")
	check(await run(func() -> bool: return r.global_position.x > pot.global_position.x + 2.0, 600),
		"it comes after him over the pot (%.1f vs %.1f)" % [r.global_position.x, pot.global_position.x])
	check(landed_on(pot.global_position.y + pot.size_m.y), "by hopping: " + str(landed_at))


func test_a_pin_stops_a_crouch() -> void:
	await setup_kitchen()
	var object: HeavyObjectScript = heavy("pot")
	shelve_ramen()
	await use("pot")
	await stand(object.global_position.x - 7.0, floor_y())
	put_ramen(object.global_position.x + 2.5)
	var r: RamenScript = ramen()
	check(await until(func() -> bool: return r.hop == RamenScript.Hop.CROUCH, 120), "crouching")
	watch()
	r.receive_attack("heavy_object", 1.0, {"pin_s": 1.0, "pin_points": 1})
	await run(func() -> bool: return false, 50)
	check(r.is_pinned() and r.hop == RamenScript.Hop.NONE and takeoffs.is_empty(), "no hop")


# --- A new life ---------------------------------------------------------------------------------------

func test_dying_while_it_is_up_the_stairs_puts_it_back_on_the_floor_at_its_start() -> void:
	await setup_kitchen()
	await put_on("kf_t1", 2.0)
	check(await until(func() -> bool: return gs.checkpoint_id == "kitchen_front_start", 60), "checkpoint")
	var home: float = ramen().global_position.x
	var table: LayoutGeometryScript.Placed = plat("kf_t2")
	await stand(table.left + 3.0, table.top)
	put_ramen(stairs_right() + 3.0)
	watch()
	check(await run(func() -> bool: return landings.size() >= 3, 900), "part way up")
	var old: RamenScript = ramen()
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 60), "he died")
	check(await until(func() -> bool: return state() != "dead" and gs.hearts == 14, 400), "and came back")
	await frames(6)
	var fresh: RamenScript = ramen()
	check(fresh != old and not fresh.awake and fresh.hop == RamenScript.Hop.NONE, "a fresh 라면")
	check(absf(fresh.global_position.x - home) < 0.1 and absf(fresh.global_position.y - floor_y()) < 0.05, "at its start")
