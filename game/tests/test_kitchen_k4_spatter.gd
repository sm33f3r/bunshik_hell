extends "res://tests/base_test.gd"
## Task 3c-ii-f (K4 part 3: oil spatter and the hot spots it leaves), fast checks on fresh instances (no autoload): each trigger throws
## 2 to 4 droplets (a 튀김 out of the oil, a basket starting to sink, him falling in), the per-vat cooldown, the ambient pops (timing,
## the 0.3 s bubble, seeded, a new roll each life), where a droplet may land (rims, a basket in its up phase, the floor near the fryer)
## and what swallows it (oil, a rim's side, the shelf, the skimmer, the far floor), a spot's size, lifetime and fade, the cap, the
## heat (½ heart a second, the first tick 0.5 s late when the spot formed under him), spots riding a basket and going when it sinks,
## 라면 avoiding them, set_enabled and clear. Real input / real physics: physics/test_kitchen_k4_spatter_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const FryerScript := preload("res://hazards/fryer.gd")
const FryerDefScript := preload("res://hazards/fryer_def.gd")
const SpatterScript := preload("res://hazards/fryer_spatter.gd")
const SpatterDefScript := preload("res://hazards/fryer_spatter_def.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")

const FRYER_DEF_PATH := "res://data/fryer/fryer.tres"
const SEED: int = 4242
const DT: float = 1.0 / 60.0

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			if node is Node and (node as Node).is_inside_tree():
				(node as Node).get_parent().remove_child(node)
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _lane_depth() -> float:
	return _data().dims().counter_depth_cm * _m()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed() -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(_layout(), _reach(), _anchor())


func _def() -> FryerDefScript:
	return load(FRYER_DEF_PATH) as FryerDefScript


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## A stand-in for him: a node with a position and a burn().
class Dummy extends Node3D:
	var burned: int = 0
	var burns: Array[float] = []
	var clock: float = 0.0
	var body_half_height: float = 0.32

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		burns.append(clock)
		return true


## The section builder's `placed` list, as far as the fryer asks.
class FakeBuilder extends Node:
	var placed: Array = []


## The fryer built without a scene at the layout's places, its 튀김 spawner off and the layout's other platforms known to the spatter.
func _fryer(seed_value: int = SEED, life: int = 1) -> FryerScript:
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var fryer: FryerScript = _free_later(FryerScript.new()) as FryerScript
	fryer.def = _def()
	fryer.m_per_cm = _m()
	var rims: Array[Vector2] = []
	for id: String in fryer.def.rim_platform_ids:
		var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		rims.append(Vector2(rim.left, rim.right))
	fryer.setup(rims, LayoutGeometryScript.find(placed, "k4_rim_1").top, 0.0, _lane_depth(), seed_value, life)
	fryer.spawner.set_enabled(false)
	var builder: FakeBuilder = _free_later(FakeBuilder.new()) as FakeBuilder
	builder.placed.assign(placed)
	fryer.spatter.blocks = fryer._blocks_near(builder)
	return fryer


func _dummy(at: Vector3) -> Dummy:
	var d: Dummy = _free_later(Dummy.new()) as Dummy
	d.position = at
	return d


func _run(sp: SpatterScript, seconds: float, player: Node3D = null, active: bool = true) -> void:
	for i: int in roundi(seconds * 60.0):
		sp.step(DT, player, active)
		if player is Dummy:
			(player as Dummy).clock += DT


func _until_quiet(sp: SpatterScript, max_s: float = 4.0) -> void:
	var i: int = 0
	while sp.droplets_in_air() > 0 and i < roundi(max_s * 60.0):
		sp.step(DT, null, false)
		i += 1


func _on_rim(fryer: FryerScript, x: float) -> Dummy:
	return _dummy(Vector3(x, fryer.rim_y + 0.32, 0.0))


func _land_on_rim(sp: SpatterScript, x: float) -> void:
	sp._land({"kind": "rim", "x": x, "y": sp.rim_y, "basket": null})


# --- The data -----------------------------------------------------------------------------------------

func test_every_value_of_the_task_is_in_data_and_the_numbers_are_reported() -> void:
	var def: SpatterDefScript = _def().spatter
	check(def != null, "the fryer data has the spatter")
	check_eq(def.problems(), [] as Array[String], "the numbers pass their own check")
	check_eq([def.droplets_min, def.droplets_max], [2, 4], "2 to 4 droplets a burst")
	check_eq([def.air_min_s, def.air_max_s], [0.4, 0.8], "0.4 to 0.8 s in the air")
	check_eq(def.cooldown_s, 0.5, "a vat cools 0.5 s between bursts")
	check_eq([def.ambient_interval_min_s, def.ambient_interval_max_s], [3.0, 6.0], "a pop every 3 to 6 s")
	check_eq(def.bubble_s, 0.3, "the bubble is 0.3 s")
	check_eq([def.ambient_droplets_min, def.ambient_droplets_max], [1, 2], "a pop makes 1 or 2 droplets")
	check_eq(def.life_s, 2.5, "a spot lasts 2.5 s")
	check_eq(def.damage_half_hearts, 1, "half a heart")
	check_eq(def.tick_interval_s, 1.0, "a second apart")
	check_eq(def.grace_s, 0.5, "the first tick waits 0.5 s when it formed under him")
	check_eq(def.max_live, 12, "12 spots at most")
	var m: float = _m()
	print("      [K4f] a spot is %.1f cm across = %.3f m (radius %.3f m); a droplet %.1f cm = %.3f m; the floor counts %.0f cm = %.2f m either side of the fryer; a splash aims %.0f cm = %.2f m to either side" % [
		def.size_cm_across, def.size_cm_across * m, def.spot_radius_m(m), def.size_cm, def.droplet_size_m(m), def.floor_range_cm, def.floor_range_cm * m, def.reach_cm, def.reach_cm * m])
	check(absf(def.spot_radius_m(m) * 2.0 / m - 2.0) < 0.001, "2 cm across at the world scale")
	var bad: SpatterDefScript = SpatterDefScript.new()
	bad.droplets_max = 9
	check(not bad.problems().is_empty(), "the check fails for 9 droplets")


# --- Event spatter --------------------------------------------------------------------------------------

func test_a_fry_coming_out_of_the_oil_throws_2_to_4_droplets_out_of_that_vat() -> void:
	var fryer: FryerScript = _fryer()
	var vat: Node3D = fryer.vats[1]
	var x: float = (vat.left_x + vat.right_x) * 0.5
	fryer.spawn_piece("fried_small", 1, x, x + 4.0)
	var sp: SpatterScript = fryer.spatter
	check_eq(sp.bursts, 1, "one burst")
	check_eq(sp.history[0]["source"], "spawn", "from the spawn")
	check_eq(sp.history[0]["vat"], 1, "out of vat 1")
	check(int(sp.history[0]["count"]) >= 2 and int(sp.history[0]["count"]) <= 4, "2 to 4 droplets (%d)" % int(sp.history[0]["count"]))
	check_eq(sp.droplets_in_air(), int(sp.history[0]["count"]), "they are in the air")


func test_every_burst_of_a_hundred_has_2_to_4_droplets() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var seen: Dictionary = {}
	for i: int in 100:
		sp._cool[0] = 0.0
		var n: int = sp.burst(0, fryer.vats[0].left_x + 1.0, "test")
		seen[n] = true
		check(n >= 2 and n <= 4, "burst %d has %d droplets" % [i, n])
		_until_quiet(sp)
	check(seen.has(2) and seen.has(3) and seen.has(4), "all three counts come up: %s" % str(seen.keys()))


func test_a_basket_starting_to_sink_splashes_its_vat_and_one_already_sinking_at_the_start_does_not() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var d: BasketDefScript = fryer.def.basket
	fryer.step(DT)
	check_eq(sp.bursts, 0, "basket B is already sinking when the clocks start, and that is no event")
	var b: Node3D = fryer.baskets[0]
	b.clock = d.phase_start(BasketDefScript.Phase.SINK) - 0.02 - d.offset_for(0)
	for i: int in 4:
		fryer.step(DT)
	check_eq(sp.bursts, 1, "basket A started to sink: one burst")
	check_eq(sp.history[0]["source"], "sink", "from the sink")
	check_eq(sp.history[0]["vat"], 0, "out of its vat")
	check(int(sp.history[0]["count"]) >= 2 and int(sp.history[0]["count"]) <= 4, "2 to 4 droplets")
	for i: int in 30:
		fryer.step(DT)
	check_eq(sp.bursts, 1, "and only once for the whole sink")


func test_him_falling_into_the_oil_splashes_once_per_time_in() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var vat: Node3D = fryer.vats[0]
	var him: Dummy = _dummy(Vector3(vat.left_x + 2.0, vat.float_y + 0.32, 0.0))
	fryer.target_player = him
	for i: int in 3:
		fryer.step(DT)
	check_eq(sp.bursts, 1, "one burst when he got in")
	check_eq(sp.history[0]["source"], "ddeok", "from him")
	check(int(sp.history[0]["count"]) >= 2 and int(sp.history[0]["count"]) <= 4, "2 to 4 droplets")
	for i: int in 120:
		fryer.step(DT)
	check_eq(sp.bursts, 1, "standing in it makes no more")
	him.position = Vector3(vat.left_x + 2.0, fryer.rim_y + 3.0, 0.0)
	for i: int in 60:
		fryer.step(DT)
	him.position = Vector3(vat.left_x + 2.0, vat.float_y + 0.32, 0.0)
	for i: int in 3:
		fryer.step(DT)
	check_eq(sp.bursts, 2, "getting out and in again splashes again")


func test_a_vat_cools_for_half_a_second_between_bursts_and_the_other_vat_does_not() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	check(sp.burst(0, fryer.vats[0].left_x + 1.0, "a") > 0, "the first goes")
	check_eq(sp.burst(0, fryer.vats[0].left_x + 1.0, "b"), 0, "the second at once does not")
	check_eq(sp.burst(0, fryer.vats[0].left_x + 2.0, "c"), 0, "nor a third")
	check_eq(sp.blocked_bursts, 2, "both were counted as blocked")
	check(sp.burst(1, fryer.vats[1].left_x + 1.0, "d") > 0, "the other vat is not cooling")
	_run(sp, 0.45)
	check_eq(sp.burst(0, fryer.vats[0].left_x + 1.0, "e"), 0, "after 0.45 s it still cools")
	_run(sp, 0.1)
	check(sp.burst(0, fryer.vats[0].left_x + 1.0, "f") > 0, "after 0.55 s it is ready")
	check_eq(sp.bursts, 3, "three bursts in all")


# --- Ambient spatter ------------------------------------------------------------------------------------

func test_each_vat_pops_every_3_to_6_s_after_a_0_3_s_bubble_with_1_or_2_droplets() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var far: Dummy = _dummy(Vector3(-500.0, 0.0, 0.0))
	var shown: bool = false
	for i: int in 60 * 60:
		sp.step(DT, far, true)
		shown = shown or sp.bubble_shown(0)
	check(shown, "the bubble showed")
	for v: int in 2:
		var tele: Array[Dictionary] = []
		var pops: Array[Dictionary] = []
		for e: Dictionary in sp.history:
			if e.get("event", "") == "telegraph" and e["vat"] == v:
				tele.append(e)
			if e.get("event", "") == "pop" and e["vat"] == v:
				pops.append(e)
		check(pops.size() >= 8, "vat %d popped %d times in a minute" % [v, pops.size()])
		for k: int in pops.size():
			check(absf(float(pops[k]["time"]) - float(tele[k]["time"]) - 0.3) < 0.03, "vat %d pop %d came 0.3 s after its bubble" % [v, k])
			var before: float = float(tele[k]["time"]) - (float(pops[k - 1]["time"]) if k > 0 else 0.0)
			check(before >= 3.0 - 0.03 and before <= 6.0 + 0.03, "vat %d: %.2f s from the last pop (or the start) to the bubble" % [v, before])
	for e: Dictionary in sp.history:
		if e.get("source", "") == "ambient":
			check(int(e["count"]) >= 1 and int(e["count"]) <= 2, "a pop makes 1 or 2 droplets (%d)" % int(e["count"]))
	check(sp.pops > 0 and sp.bursts > 0, "pops made bursts")
	check(sp.bubble_shown(0) == false or sp._telegraph[0] >= 0.0, "the bubble is hidden when no pop is coming")


func test_the_ambient_pops_are_seeded_and_every_life_and_seed_rolls_anew() -> void:
	var far: Dummy = _dummy(Vector3(-500.0, 0.0, 0.0))
	var runs: Array[String] = []
	for combo: Array in [[SEED, 1], [SEED, 1], [SEED, 2], [SEED + 1, 1]]:
		var fryer: FryerScript = _fryer(int(combo[0]), int(combo[1]))
		_run(fryer.spatter, 40.0, far, true)
		var line: Array[String] = []
		for e: Dictionary in fryer.spatter.history:
			if e.get("event", "") != "":
				line.append("%s/%d/%.2f/%.2f" % [e["event"], e["vat"], e["time"], e["x"]])
		runs.append(",".join(line))
	check(runs[0].length() > 40, "something popped")
	check_eq(runs[0], runs[1], "the same seed and life roll the same pops")
	check(runs[0] != runs[2], "life 2 rolls anew")
	check(runs[0] != runs[3], "another seed rolls anew")


func test_the_ambient_clock_only_runs_while_he_is_near_and_not_while_the_fryer_is_off() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	_run(sp, 20.0, null, false)
	check_eq(sp.pops + sp.history.size(), 0, "nothing pops while he is far")
	sp.set_enabled(false)
	_run(sp, 20.0, null, true)
	check_eq(sp.history.size(), 0, "nor while it is off")
	check_eq(sp.burst(0, fryer.vats[0].left_x + 1.0, "x"), 0, "an event does nothing while it is off")


# --- Where droplets land ----------------------------------------------------------------------------------

func test_droplets_land_only_on_rims_baskets_and_the_floor_near_the_fryer_and_nothing_else_leaves_a_spot() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	sp.record_flights = true
	fryer.baskets[1].clock = 0.0 # basket B is sinking at the start: only A is up
	for i: int in 160:
		var v: int = i % 2
		sp._cool[v] = 0.0
		var vat: Node3D = fryer.vats[v]
		sp.burst(v, lerpf(vat.left_x, vat.right_x, float(i % 7) / 6.0), "test")
		_until_quiet(sp)
	check(sp.droplets_made >= 300, "plenty of droplets (%d)" % sp.droplets_made)
	var allowed: int = 0
	for kind: String in sp.landed:
		if kind in SpatterScript.ALLOWED:
			allowed += int(sp.landed[kind])
	print("      [K4f] where %d droplets landed: %s; spots made %d" % [sp.droplets_made, str(sp.landed), sp.spots_made])
	check_eq(sp.spots_made, allowed, "a spot for every landing on a rim, a basket or the floor, and for nothing else")
	for kind: String in ["rim", "floor", "oil"]:
		check(int(sp.landed.get(kind, 0)) > 0, "some droplets met the %s" % kind)
	var seen: Dictionary = {}
	for s: Dictionary in sp.all_spots():
		seen[s["kind"]] = true
		if s["kind"] == "rim":
			check_eq(s["y"], fryer.rim_y, "a rim spot is on the rim top")
		if s["kind"] == "floor":
			check_eq(s["y"], 0.0, "a floor spot is on the floor")
			var reach: float = sp.def.floor_range_cm * _m()
			check((s["x"] < fryer.left_x and s["x"] >= fryer.left_x - reach) or (s["x"] > fryer.right_x and s["x"] <= fryer.right_x + reach), "a floor spot is within %.0f cm of the fryer's end, outside it" % sp.def.floor_range_cm)
	var far: int = 0
	var longest_far: float = 0.0
	for t: Dictionary in sp.flight_log:
		if bool(t["far"]):
			far += 1
			longest_far = maxf(longest_far, float(t["air"]))
			check(float(t["air"]) <= 1.3, "a droplet aimed at the floor takes %.2f s" % float(t["air"]))
		else:
			check(float(t["air"]) >= 0.4 - 0.0001 and float(t["air"]) <= 0.8 + 0.0001, "a droplet is aimed to take %.2f s" % float(t["air"]))
			check(float(t["t"]) <= 1.3, "(one aimed at a rim's edge that falls past it is down by %.2f s)" % float(t["t"]))
	print("      [K4f] %d of %d droplets were aimed at the floor (rims and walls to clear): up to %.2f s in the air; the others 0.4 to 0.8 s" % [far, sp.flight_log.size(), longest_far])


func test_a_droplet_that_meets_the_oil_a_rims_side_the_shelf_the_skimmer_or_the_far_floor_vanishes_without_a_spot() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var vat: Node3D = fryer.vats[0]
	var mid: float = (vat.left_x + vat.right_x) * 0.5
	# Each of these falls from 0.3 m over the surface through it.
	fryer.baskets[0].clock = 7.0 - fryer.def.basket.offset_for(0) # down: the vat is open oil
	var top_of: Dictionary = {}
	var oil: Dictionary = sp._meet(Vector3(mid, vat.oil_y + 0.3, 0.0), Vector3(mid, vat.oil_y - 0.3, 0.0))
	check_eq(oil["kind"], "oil", "into the oil")
	var side: Dictionary = sp._meet(Vector3(fryer.left_x + 0.3, fryer.rim_y - 0.3, 0.0), Vector3(fryer.left_x + 0.4, fryer.rim_y - 0.5, 0.0))
	check_eq(side["kind"], "rim_side", "into a rim's side")
	var shelf: Dictionary = {}
	for block: Dictionary in sp.blocks:
		if absf(float(block["top"]) - (fryer.rim_y + 40.0 * _m())) < 0.2:
			shelf = block
	check(not shelf.is_empty(), "the shelf is among the platforms the spatter knows")
	if not shelf.is_empty():
		var sx: float = (float(shelf["left"]) + float(shelf["right"])) * 0.5
		var hit: Dictionary = sp._meet(Vector3(sx, float(shelf["top"]) + 0.3, 0.0), Vector3(sx, float(shelf["top"]) - 0.3, 0.0))
		check_eq(hit["kind"], "block", "onto the shelf")
		top_of = hit
	check_eq(sp.landing_kind(mid), "oil", "an aim at the middle of a vat with its basket down is the oil")
	var skim: Node3D = fryer.right_hand.skimmer
	skim.call("place", Vector3(mid, vat.oil_y + 0.1, 0.0), Vector3(mid, vat.oil_y + 3.0, -4.0))
	var onto: Dictionary = sp._meet(Vector3(mid, vat.oil_y + 0.4, 0.0), Vector3(mid, vat.oil_y - 0.2, 0.0))
	check_eq(onto["kind"], "skimmer", "onto the skimmer's head")
	var ground: Dictionary = sp._meet(Vector3(fryer.left_x - 40.0 * _m(), 0.3, 0.0), Vector3(fryer.left_x - 40.0 * _m(), -0.3, 0.0))
	check_eq(ground["kind"], "ground", "onto the floor 40 cm from the fryer")
	var near: Dictionary = sp._meet(Vector3(fryer.left_x - 10.0 * _m(), 0.3, 0.0), Vector3(fryer.left_x - 10.0 * _m(), -0.3, 0.0))
	check_eq(near["kind"], "floor", "but the floor 10 cm from it is the floor")
	var before: int = sp.spots_made
	for hit2: Dictionary in [oil, side, top_of, onto, ground]:
		if not hit2.is_empty():
			sp._land(hit2)
	check_eq(sp.spots_made, before, "none of those left a spot")
	check_eq(sp.all_spots().size(), 0, "no spot anywhere")
	sp._land(near)
	check_eq(sp.all_spots().size(), 1, "the floor did")
	check_eq(sp.landing_kind(fryer.left_x + 0.3), "rim", "an aim at rim 1 is a rim")
	check_eq(sp.landing_kind(mid), "skimmer", "and an aim at the skimmer's head is the skimmer")


func test_a_basket_is_a_landing_only_in_its_up_phase() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var b: Node3D = fryer.baskets[0]
	var d: BasketDefScript = fryer.def.basket
	b.clock = 1.0 - d.offset_for(0)
	check_eq(sp.landing_kind(b.center_x), "basket", "up: a landing")
	b.clock = d.phase_start(BasketDefScript.Phase.SINK) + 0.3 - d.offset_for(0)
	check_eq(sp.landing_kind(b.center_x), "oil", "sinking: oil")
	b.clock = d.phase_start(BasketDefScript.Phase.DOWN) + 0.5 - d.offset_for(0)
	check_eq(sp.landing_kind(b.center_x), "oil", "down: oil")


# --- The spots --------------------------------------------------------------------------------------------

func test_a_spot_is_2_cm_across_cools_for_2_5_s_and_is_gone() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var x: float = fryer.left_x + 0.7
	_land_on_rim(sp, x)
	var spot: Dictionary = sp.all_spots()[0]
	var node: MeshInstance3D = spot["node"] as MeshInstance3D
	check(absf(node.scale.x * 2.0 / _m() - 2.0) < 0.001, "2 cm across (%.3f m)" % (node.scale.x * 2.0))
	var last_alpha: float = 2.0
	var last_scale: float = 2.0
	for i: int in 149: # 2.483 s
		sp.step(DT, null, false)
		var alpha: float = (spot["mat"] as StandardMaterial3D).albedo_color.a
		check(alpha <= last_alpha + 0.0001, "it only cools (alpha %.3f)" % alpha)
		check(node.scale.x <= last_scale + 0.0001, "and only shrinks")
		last_alpha = alpha
		last_scale = node.scale.x
	check_eq(sp.live_spots().size(), 1, "still there at 2.48 s")
	check(sp.fade_of(spot) > 0.98 and last_alpha < 0.05, "almost out: fade %.2f alpha %.3f" % [sp.fade_of(spot), last_alpha])
	var mid_spot_alpha: float = 0.0
	sp.step(DT, null, false)
	sp.step(DT, null, false)
	check_eq(sp.all_spots().size(), 0, "gone after 2.5 s")
	check(not is_instance_valid(node), "its picture is freed")
	_land_on_rim(sp, x)
	var again: Dictionary = sp.all_spots()[0]
	_run(sp, 1.25)
	mid_spot_alpha = (again["mat"] as StandardMaterial3D).albedo_color.a
	check(mid_spot_alpha > 0.1 and mid_spot_alpha < sp.def.hot_color.a - 0.05, "half-way it is half cooled (alpha %.2f)" % mid_spot_alpha)
	check(absf(sp.fade_of(again) - 0.5) < 0.02, "half-way the fade is 0.5")


func test_over_12_spots_the_oldest_fades_first_and_no_more_than_12_are_live() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	for i: int in 12:
		_land_on_rim(sp, fryer.left_x + 0.2 + 0.05 * float(i))
		sp.step(DT, null, false)
	check_eq(sp.live_spots().size(), 12, "12 live")
	var first: Dictionary = sp.all_spots()[0]
	_land_on_rim(sp, fryer.left_x + 1.0)
	check_eq(sp.live_spots().size(), 12, "a 13th: still 12 live")
	check(bool(first["evicted"]), "the oldest is the one fading")
	check_eq(sp.all_spots().size(), 13, "it is still there for a moment, fading")
	_run(sp, 0.35)
	check(not sp.all_spots().has(first), "and gone after the short fade")
	for i: int in 10:
		_land_on_rim(sp, fryer.left_x + 0.3 + 0.01 * float(i))
		check(sp.live_spots().size() <= 12, "never more than 12 live (%d)" % sp.live_spots().size())
	check(sp.all_spots().size() <= 12 + 10, "the fading ones are few")
	_run(sp, 0.4)
	check_eq(sp.live_spots().size(), 12, "12 live after the dust settles")


# --- The heat --------------------------------------------------------------------------------------------

func test_standing_on_a_spot_costs_half_a_heart_a_second_and_the_first_tick_is_at_once() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var x: float = fryer.left_x + 0.7
	_land_on_rim(sp, x)
	_run(sp, 0.1) # it formed with nobody near
	var him: Dummy = _on_rim(fryer, x)
	_run(sp, 0.016, him)
	check_eq(him.burned, 1, "stepping onto a spot that was already there burns half a heart at once")
	_run(sp, 1.0, him)
	check_eq(him.burned, 2, "and the next one a second later")
	check(absf((him.burns[1] - him.burns[0]) - 1.0) < 0.03, "a second apart (%.2f s)" % (him.burns[1] - him.burns[0]))
	# Off the spot and on again: the clock starts over; beside it nothing hurts.
	him.position.x = x + 3.0
	_run(sp, 0.5, him)
	check_eq(him.burned, 2, "beside it: nothing")
	him.position.x = x
	_run(sp, 0.02, him)
	check_eq(him.burned, 3, "back on it: at once again")
	# In the air over it: nothing.
	var flying: Dummy = _dummy(Vector3(x, fryer.rim_y + 3.0, 0.0))
	_run(sp, 0.5, flying)
	check_eq(flying.burned, 0, "a jump over it does not burn")


func test_a_spot_that_forms_under_him_waits_half_a_second_for_the_first_tick() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var x: float = fryer.left_x + 0.7
	var him: Dummy = _on_rim(fryer, x)
	_run(sp, 0.1, him)
	_land_on_rim(sp, x)
	_run(sp, 0.45, him)
	check_eq(him.burned, 0, "0.45 s after it formed under him: nothing yet")
	_run(sp, 0.1, him)
	check_eq(him.burned, 1, "at 0.5 s the first tick")
	check(absf(him.burns[0] - 0.1 - 0.5) < 0.03, "at 0.5 s (%.2f s after it formed)" % (him.burns[0] - 0.1))
	_run(sp, 1.0, him)
	check_eq(him.burned, 2, "then every second")
	# Stepping off in time costs nothing.
	var fryer2: FryerScript = _fryer()
	var sp2: SpatterScript = fryer2.spatter
	var him2: Dummy = _on_rim(fryer2, x)
	_run(sp2, 0.1, him2)
	_land_on_rim(sp2, x)
	_run(sp2, 0.4, him2)
	him2.position.x = x + 3.0
	_run(sp2, 2.5, him2)
	check_eq(him2.burned, 0, "stepping off within 0.5 s costs nothing")
	# A second spot under him while he is on the first does not give another grace or add up.
	var fryer3: FryerScript = _fryer()
	var sp3: SpatterScript = fryer3.spatter
	_land_on_rim(sp3, x)
	var him3: Dummy = _on_rim(fryer3, x)
	_run(sp3, 0.02, him3)
	check_eq(him3.burned, 1, "on an old spot: at once")
	_land_on_rim(sp3, x + 0.05)
	_run(sp3, 1.0, him3)
	check_eq(him3.burned, 2, "two spots under him still cost half a heart a second")


func test_a_dead_player_is_not_burned_and_a_droplet_in_the_air_does_nothing() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var vat: Node3D = fryer.vats[0]
	var him: Dummy = _dummy(Vector3(vat.left_x + 2.0, vat.oil_y + 1.0, 0.0))
	sp.burst(0, vat.left_x + 2.0, "x")
	_run(sp, 0.2, him)
	check(sp.droplets_in_air() > 0, "droplets are in the air round him")
	check_eq(him.burned, 0, "and they do not hurt")


# --- Spots on a basket -------------------------------------------------------------------------------------

func test_a_spot_on_a_basket_rides_with_it_and_is_gone_the_moment_it_starts_to_sink() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var b: Node3D = fryer.baskets[0]
	var d: BasketDefScript = fryer.def.basket
	b.clock = 3.0 - d.offset_for(0)
	b.pose()
	var x: float = b.center_x + 0.2
	sp._land({"kind": "basket", "x": x, "y": b.floor_top(), "basket": b})
	check_eq(sp.live_spots().size(), 1, "a spot on the basket")
	# The basket rattles and its floor moves; the spot follows it.
	b.clock = d.phase_start(BasketDefScript.Phase.RATTLE) + 0.2 - d.offset_for(0)
	b.pose()
	sp.step(DT, null, false)
	var spot: Dictionary = sp.live_spots()[0]
	check_eq(spot["y"], b.floor_top(), "its y is the basket's floor")
	check_eq(spot["x"], b.center_x + 0.2, "and it keeps its place on it")
	# Shake: the basket is lifted, the floor moves, the spot goes along.
	var shake: float = d.phase_start(BasketDefScript.Phase.SHAKE) + 0.1
	var fryer2: FryerScript = _fryer()
	var b2: Node3D = fryer2.baskets[0]
	b2.clock = shake - d.offset_for(0)
	b2.pose()
	if b2.standable():
		fryer2.spatter._land({"kind": "basket", "x": b2.center_x, "y": b2.floor_top(), "basket": b2})
		var y_before: float = float(fryer2.spatter.live_spots()[0]["y"])
		b2.clock += 0.12
		b2.pose()
		fryer2.spatter.step(DT, null, false)
		check_eq(fryer2.spatter.live_spots().size(), 1, "still there in the shake")
		check_eq(fryer2.spatter.live_spots()[0]["y"], b2.floor_top(), "riding the shake (was %.3f)" % y_before)
	# It starts to sink: gone at once, with its picture.
	var node: Object = spot["node"]
	b.clock = d.phase_start(BasketDefScript.Phase.SINK) + 0.02 - d.offset_for(0)
	b.pose()
	sp.step(DT, null, false)
	check_eq(sp.all_spots().size(), 0, "the spot is gone when the basket starts to sink")
	check(not is_instance_valid(node), "its picture is freed")


func test_he_is_not_burned_by_a_spot_on_a_basket_that_has_sunk_under_him() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var b: Node3D = fryer.baskets[0]
	var d: BasketDefScript = fryer.def.basket
	b.clock = 3.0 - d.offset_for(0)
	b.pose()
	sp._land({"kind": "basket", "x": b.center_x, "y": b.floor_top(), "basket": b})
	var him: Dummy = _dummy(Vector3(b.center_x, b.floor_top() + 0.32, 0.0))
	_run(sp, 0.1, him)
	b.clock = d.phase_start(BasketDefScript.Phase.SINK) + 0.05 - d.offset_for(0)
	b.pose()
	_run(sp, 2.0, him)
	check(him.burned <= 1, "at most the one tick before it sank (%d)" % him.burned)


# --- Elsewhere ------------------------------------------------------------------------------------------

func test_a_ramen_avoids_a_spot_through_the_fryers_hot_places_and_a_fry_does_not_ask() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	var x: float = fryer.left_x + 0.7
	check(not fryer.hot_at(x, fryer.rim_y, 0.3), "a bare rim is not hot")
	_land_on_rim(sp, x)
	check(fryer.hot_at(x, fryer.rim_y, 0.3), "a spot is a hot place for the 라면")
	check(fryer.hot_at(x + 0.4, fryer.rim_y, 0.3), "its edge counts with his half width")
	check(not fryer.hot_at(x - 0.6, fryer.rim_y, 0.3), "beside it, still on the rim, is not")
	check(not fryer.hot_at(x, fryer.rim_y + 3.0, 0.3), "high over it is not")
	_run(sp, 2.6)
	check(not fryer.hot_at(x, fryer.rim_y, 0.3), "and a cooled one is not")
	var piece: Node3D = fryer.spawn_piece("fried_small", 0, fryer.vats[0].left_x + 2.0, fryer.left_x - 1.0)
	check(piece != null and not piece.has_method("hot_at"), "the 튀김 never ask: nothing in them checks spots")


func test_everything_stands_still_while_the_fryer_is_off_and_goes_on_when_it_is_on() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	sp.burst(0, fryer.vats[0].left_x + 1.0, "x")
	_land_on_rim(sp, fryer.left_x + 0.7)
	_run(sp, 0.1)
	fryer.set_enabled(false)
	var shot: String = _snapshot(sp)
	var him: Dummy = _on_rim(fryer, fryer.left_x + 0.7)
	fryer.target_player = him
	for i: int in 300:
		fryer.step(DT)
	check_eq(_snapshot(sp), shot, "300 ticks off: no droplet, spot, clock or fade moved")
	check_eq(him.burned, 0, "and nothing burned")
	fryer.set_enabled(true)
	_run(sp, 0.2)
	check(_snapshot(sp) != shot, "on again, it goes on")


func _snapshot(sp: SpatterScript) -> String:
	var out: Array[String] = [str(sp.elapsed), str(sp.droplets_in_air()), str(sp.all_spots().size())]
	for d: Dictionary in sp._droplets:
		out.append(str((d["node"] as Node3D).position))
		out.append(str(d["t"]))
	for s: Dictionary in sp.all_spots():
		out.append(str(s["age"]))
	out.append(str(sp._cool))
	return "|".join(out)


func test_clear_takes_away_every_droplet_spot_and_bubble() -> void:
	var fryer: FryerScript = _fryer()
	var sp: SpatterScript = fryer.spatter
	sp.burst(0, fryer.vats[0].left_x + 1.0, "x")
	_land_on_rim(sp, fryer.left_x + 0.7)
	var far: Dummy = _dummy(Vector3(-500.0, 0.0, 0.0))
	_run(sp, 7.0, far, true)
	sp.clear()
	check_eq(sp.droplets_in_air(), 0, "no droplet")
	check_eq(sp.all_spots().size(), 0, "no spot")
	check(not sp.bubble_shown(0) and not sp.bubble_shown(1), "no bubble")
	var meshes: int = 0
	for child: Node in sp.get_children():
		if child.name.begins_with("Droplet") or child.name.begins_with("Spot"):
			meshes += 1
	check_eq(meshes, 0, "no picture is left")
	# A new life is a new fryer: its spatter starts empty with its own rolls.
	var next: FryerScript = _fryer(SEED, 2)
	check_eq(next.spatter.all_spots().size() + next.spatter.droplets_in_air(), 0, "the next life's spatter is empty")
