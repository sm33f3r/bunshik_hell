extends "res://tests/base_test.gd"
## Task 3c-ii-c2 (K3, the stove line, part 2), fast checks on fresh instances (no scene, no autoload): the frozen tray and
## its pieces, the thaw clock and its heat, the telegraph, the refreeze, the table rows of the 군만두 and 김말이튀김, the pot tip
## (a boiling, tippable pot only, once), the wave and the puddle with its three phases, the layout checks with the pot tipped
## and the later 라면 keeping out of the puddle. Real input / real physics: physics/test_kitchen_k3_c2_run.gd.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const ProgressGraphScript := preload("res://maps/layout/progress_graph.gd")
const PrologueDataScript := preload("res://prologue/prologue_data.gd")
const RangeDefScript := preload("res://hazards/stove_range_def.gd")
const RangeScript := preload("res://hazards/stove_range.gd")
const BurnerScript := preload("res://hazards/stove_burner.gd")
const PotScript := preload("res://hazards/stove_pot.gd")
const FriedScript := preload("res://enemies/fried.gd")
const TrayScript := preload("res://hazards/fry_tray.gd")
const SplashScript := preload("res://hazards/pot_splash.gd")
const EnemyDefScript := preload("res://enemies/enemy_def.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")

const RANGE_DEF_PATH := "res://data/stove/stove_range.tres"
const SMALL := "res://data/enemies/fried_small.tres"
const MEDIUM := "res://data/enemies/fried_medium.tres"
const LARGE := "res://data/enemies/fried_large.tres"

var _nodes: Array[Object] = []


func after_each() -> void:
	for node: Object in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


# --- Helpers ----------------------------------------------------------------------------------------

func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func _data() -> PrologueDataScript:
	return load("res://data/prologue/prologue.tres") as PrologueDataScript


func _m() -> float:
	return _data().m_per_cm()


func _reach() -> JumpReachScript:
	return JumpReachScript.new(load(MapFlowScript.TUNING_PATH), load(MapFlowScript.WHEEL_DEF_PATH), _m())


func _anchor() -> Dictionary:
	var d: PrologueDataScript = _data()
	return {"left": d.next_table_min_x, "right": d.next_table_max_x, "top": d.next_table_top_y,
		"thickness": d.dims().next_table_thickness_cm * d.m_per_cm()}


func _placed(layout: MapLayoutScript = null) -> Array[LayoutGeometryScript.Placed]:
	return LayoutGeometryScript.resolve(layout if layout != null else _layout(), _reach(), _anchor())


func _def() -> RangeDefScript:
	return load(RANGE_DEF_PATH) as RangeDefScript


func _free_later(node: Object) -> Object:
	_nodes.append(node)
	return node


## A stand-in for him: a node with a position, a burn() and a hurt().
class Dummy extends Node3D:
	var burned: int = 0
	var hurt_by: int = 0
	var body_half_height: float = 0.34
	var grounded: bool = true

	func burn(half_hearts: int) -> bool:
		burned += half_hearts
		return true

	func hurt(half_hearts: int, _source_x: float) -> bool:
		hurt_by += half_hearts
		return true


func _dummy(x: float, feet_y: float) -> Dummy:
	var d: Dummy = _free_later(Dummy.new()) as Dummy
	d.position = Vector3(x, feet_y + d.body_half_height, 0.0)
	return d


func _piece(path: String) -> FriedScript:
	var piece: FriedScript = _free_later(FriedScript.new()) as FriedScript
	piece.configure(load(path) as EnemyDefScript, _m())
	return piece


## A piece that has thawed (no tree: its AI is driven by hand).
func _alive(path: String) -> FriedScript:
	var piece: FriedScript = _piece(path)
	piece.begin_shake(0.1)
	piece.run_ai(0.2)
	return piece


func _burner(id: String, lit: bool) -> BurnerScript:
	var def: Resource = _def().burner(id).duplicate()
	def.start_on = lit
	var b: BurnerScript = _free_later(BurnerScript.new()) as BurnerScript
	b.setup(def, _m())
	return b


## The tray with the range's burners at their real places (range left end = x 0, top = y 0).
func _tray(lit_ids: Array[String]) -> TrayScript:
	var holder: Node3D = _free_later(Node3D.new()) as Node3D
	var burners: Dictionary = {}
	for burner_def: Resource in _def().burners:
		var b: BurnerScript = BurnerScript.new()
		b.position = Vector3(burner_def.x_cm * _m(), 0.0, 0.0)
		holder.add_child(b)
		b.setup(burner_def.duplicate(), _m())
		b.lit = lit_ids.has(burner_def.id)
		burners[burner_def.id] = b
	var tray: TrayScript = TrayScript.new()
	tray.position = Vector3(_def().tray.x_cm * _m(), 0.0, 0.0)
	holder.add_child(tray)
	tray.setup(_def().tray, _m(), burners)
	tray.set_player(_dummy(1.0, 0.0))
	return tray


func _pot(pot_id: String, lit: bool = true) -> PotScript:
	var burner: BurnerScript = _burner(_def().pots.filter(func(d: Resource) -> bool: return d.id == pot_id)[0].burner_id, lit)
	var pot: PotScript = _free_later(PotScript.new()) as PotScript
	pot.setup(_def().pots.filter(func(d: Resource) -> bool: return d.id == pot_id)[0], burner, _m())
	return pot


# --- The tray ---------------------------------------------------------------------------------------

func test_the_tray_has_seven_pieces_four_small_two_medium_one_large() -> void:
	var ids: Array[String] = []
	for piece_def: EnemyDefScript in _def().tray.pieces:
		ids.append(piece_def.id)
	check_eq(ids.size(), 7, "seven frozen pieces")
	check_eq(ids.count("fried_small"), 4, "four 군만두 (small)")
	check_eq(ids.count("fried_medium"), 2, "two 김말이튀김 (medium)")
	check_eq(ids.count("fried_large"), 1, "one 김말이튀김 (large)")
	var tray: TrayScript = _tray([] as Array[String])
	check_eq(tray.pieces.size(), 7, "the tray builds seven")
	var small: EnemyDefScript = load(SMALL)
	var medium: EnemyDefScript = load(MEDIUM)
	var large: EnemyDefScript = load(LARGE)
	check(small.fry_length_cm < medium.fry_length_cm and medium.fry_length_cm < large.fry_length_cm, "longer with size")
	check(small.hits_per_stage < medium.hits_per_stage and medium.hits_per_stage < large.hits_per_stage, "and tougher: size sets durability")
	check_eq(small.fry_style, "hop", "the 군만두 hops")
	check_eq(medium.fry_style, "slide", "the 김말이 slides")
	print("      [K3c2] real sizes (cm, length x height): 군만두 %.1f x %.1f, 김말이 M %.1f x %.1f, 김말이 L %.1f x %.1f; tray %.0f cm" % [
		small.fry_length_cm, small.fry_height_cm, medium.fry_length_cm, medium.fry_height_cm, large.fry_length_cm, large.fry_height_cm, _def().tray.length_cm])


func test_the_pieces_fit_on_the_tray_and_the_tray_on_the_range_and_covers_its_slot() -> void:
	var tray: TrayScript = _tray([] as Array[String])
	var last: FriedScript = tray.pieces[tray.pieces.size() - 1]
	var tray_end: float = _def().tray.length_cm * _m()
	check(last.position.x + last.half_width() <= tray_end + 0.001, "the last piece ends on the tray: %.2f of %.2f m" % [last.position.x + last.half_width(), tray_end])
	check(_def().tray.x_cm + _def().tray.length_cm <= _def().length_cm, "the tray ends on the range")
	var placed: Array[LayoutGeometryScript.Placed] = _placed()
	var layout: MapLayoutScript = _layout()
	var range_p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, "k3_range")
	var slot_x: float = NAN
	var splash_x: float = NAN
	for marker: Resource in layout.section("kitchen_k3").markers:
		if marker.id == _def().tray.slot_id:
			slot_x = LayoutGeometryScript.item_x(placed, marker, layout)
		if marker.id == "k3_slot_pot_tip_splash_path":
			splash_x = LayoutGeometryScript.item_x(placed, marker, layout)
	var left: float = range_p.left + _def().tray.x_cm * _m()
	check(slot_x >= left and slot_x <= left + tray_end, "the slot marker k3_slot_frozen_fry_tray is on the tray")
	var pot: Resource = _def().pots.filter(func(d: Resource) -> bool: return d.id == "p1")[0]
	var mouth: float = range_p.left + (_def().burner("b1").x_cm + pot.tipped_width_cm * 0.5) * _m()
	var end: float = range_p.left + pot.splash_end_cm * _m()
	check(splash_x >= mouth and splash_x <= end, "the slot marker k3_slot_pot_tip_splash_path is on the splash path")


func test_only_the_third_burner_is_within_heat_range_and_it_is_beside_the_tray() -> void:
	var tray: TrayScript = _tray([] as Array[String])
	for id: String in ["b1", "b2", "b3"]:
		var lit: Array[String] = [id]
		var t: TrayScript = _tray(lit)
		check_eq(t.heated(), id == "b3", "burner %s heats the tray: %s" % [id, str(id == "b3")])
	check(not tray.heated(), "nothing lit: no heat")
	var gap_cm: float = _def().tray.x_cm - _def().burner("b3").x_cm
	check(gap_cm <= _def().tray.heat_range_cm, "b3's middle is %.0f cm from the tray's near end, range %.0f" % [gap_cm, _def().tray.heat_range_cm])


# --- Frozen pieces ------------------------------------------------------------------------------------

func test_a_frozen_piece_is_inert_solid_and_slippery() -> void:
	var piece: FriedScript = _piece(SMALL)
	check_eq(piece.phase, FriedScript.Phase.FROZEN, "frozen")
	check(piece.is_harmless(), "bumping its side is nothing")
	check_eq(piece.contact_damage(), 0, "and it costs nothing")
	check_eq(piece.collision_layer, 8 | 1, "solid (world) and an enemy: he stands on it")
	check(piece.get_node("Slick") != null and (piece.get_node("Slick") as Area3D).monitoring, "with an ice slick over its top")
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	for attack: String in ["landing", "stomp", "roll", "slam", "sauce", "water", "heavy_object"]:
		check_eq(table.lookup_all(attack, piece.material_key())[0]["reaction"], "absorb", "frozen: %s does nothing" % attack)
		var result: Dictionary = piece.receive_attack(attack, 1.0)
		check(not result["killed"] and piece.alive and piece.stage == 0, "%s leaves it as it is" % attack)
	check_eq(table.lookup_all("boiling_water", piece.material_key())[0]["reaction"], "kill", "but boiling water kills even a frozen one")


# --- The thaw -----------------------------------------------------------------------------------------

func _run(tray: TrayScript, seconds: float, step: float = 0.1) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		tray.step(step)
		for piece: FriedScript in tray.pieces:
			piece.run_ai(step)
		t += step


func test_the_first_piece_starts_to_shake_after_20_s_and_wakes_one_second_later() -> void:
	var tray: TrayScript = _tray([] as Array[String])
	_run(tray, 19.8)
	check_eq(tray.pieces[0].phase, FriedScript.Phase.FROZEN, "frozen just before 20 s")
	_run(tray, 0.4)
	check_eq(tray.pieces[0].phase, FriedScript.Phase.SHAKING, "shaking at 20 s: the telegraph")
	check(tray.pieces[0].is_harmless() and tray.pieces[0].material_key() == "fried_frozen", "still inert while it shakes")
	_run(tray, 0.6)
	check_eq(tray.pieces[0].phase, FriedScript.Phase.SHAKING, "the telegraph lasts a second")
	_run(tray, 0.4)
	check_eq(tray.pieces[0].phase, FriedScript.Phase.ALIVE, "then it is alive")
	check_eq(tray.pieces[0].material_key(), "fried", "and reads the fried row")
	check_eq(tray.pieces[1].phase, FriedScript.Phase.FROZEN, "the next waits (staggered)")


func test_the_pieces_wake_one_by_one_in_tray_order() -> void:
	var tray: TrayScript = _tray([] as Array[String])
	var first_shake: Array[float] = []
	var t: float = 0.0
	while t < 60.0 and first_shake.size() < 7:
		tray.step(0.1)
		t += 0.1
		for i: int in tray.pieces.size():
			if tray.started[i] and first_shake.size() == i:
				first_shake.append(t)
	check_eq(first_shake.size(), 7, "all seven started")
	for i: int in 6:
		check(first_shake[i + 1] > first_shake[i] + 3.0, "piece %d after piece %d: %.1f s then %.1f s" % [i + 1, i, first_shake[i], first_shake[i + 1]])


func test_a_lit_burner_in_range_makes_the_clock_three_times_faster_and_putting_it_out_slows_it_back() -> void:
	var tray: TrayScript = _tray(["b3"] as Array[String])
	check_eq(tray.rate(), 3.0, "x3 with b3 lit")
	_run(tray, 6.0)
	check(tray.pieces[0].phase == FriedScript.Phase.FROZEN and absf(tray.progress[0] - 18.0) < 0.5, "after 6 s it has run 18 s of thaw: %.1f" % tray.progress[0])
	_run(tray, 1.0)
	check(tray.pieces[0].phase != FriedScript.Phase.FROZEN, "shaking by 7 s (20 s / 3)")
	var tray2: TrayScript = _tray(["b3"] as Array[String])
	_run(tray2, 3.0)
	var at_off: float = tray2.progress[0]
	(tray2.burners["b3"] as BurnerScript).set_lit(false)
	check_eq(tray2.rate(), 1.0, "back to x1 when b3 is put out")
	_run(tray2, 3.0)
	check(absf(tray2.progress[0] - at_off - 3.0) < 0.2, "it runs 1 s per second again: %.1f -> %.1f" % [at_off, tray2.progress[0]])
	(tray2.burners["b3"] as BurnerScript).set_lit(true)
	check_eq(tray2.rate(), 3.0, "and x3 when it is lit again")


func test_the_burners_too_far_away_do_nothing_for_the_clock() -> void:
	var tray: TrayScript = _tray(["b1", "b2"] as Array[String])
	check_eq(tray.rate(), 1.0, "b1 and b2 lit: still x1")


func test_the_clock_waits_until_he_is_near() -> void:
	var tray: TrayScript = _tray([] as Array[String])
	tray.set_player(_dummy(-2000.0, 0.0))
	_run(tray, 30.0)
	check(not tray.activated and tray.progress[0] == 0.0, "far away the tray does not thaw")
	tray.target_player.position.x = tray.tray_left() - 10.0
	_run(tray, 1.0)
	check(tray.activated and tray.progress[0] > 0.5, "near, the clock starts")
	tray.target_player.position.x = -2000.0
	_run(tray, 1.0)
	check(tray.activated, "and goes on for the rest of the life")


func test_a_new_life_refreezes_everything_and_resets_the_clocks() -> void:
	var tray: TrayScript = _tray(["b3"] as Array[String])
	_run(tray, 30.0)
	check(tray.alive_count() >= 3, "several have thawed: %d" % tray.alive_count())
	tray.pieces[0].receive_attack("boiling_water", 1.0)
	check(not tray.pieces[0].alive, "one is dead")
	tray.reset()
	check_eq(tray.alive_count(), 0, "none alive")
	for i: int in 7:
		check(tray.pieces[i].alive and tray.pieces[i].phase == FriedScript.Phase.FROZEN, "piece %d frozen again" % i)
		check_eq(tray.progress[i], 0.0, "piece %d clock at zero" % i)
		check(not tray.started[i], "piece %d not started" % i)


# --- The reactions --------------------------------------------------------------------------------------

func test_landing_bounces_and_deteriorates_and_the_other_attacks_deteriorate() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	var landing: Array[Dictionary] = table.lookup_all("landing", "fried")
	check_eq(landing[0]["reaction"], "bounce_off", "landing: bounce_off")
	check_eq(landing[1]["reaction"], "deteriorate", "and deteriorate")
	for path: String in [SMALL, MEDIUM, LARGE]:
		var piece: FriedScript = _alive(path)
		var result: Dictionary = piece.receive_attack("landing", 1.0)
		check((result["reactions"] as Array).has("bounce_off") and (result["reactions"] as Array).has("deteriorate"), "%s: landing" % piece.def.id)
		for attack: String in ["stomp", "roll", "slam", "sauce"]:
			var fresh: FriedScript = _alive(path)
			var r: Dictionary = fresh.receive_attack(attack, 1.0)
			check_eq(r["reaction"], "deteriorate", "%s: %s deteriorates" % [fresh.def.id, attack])


func test_size_sets_durability_and_soggy_dies() -> void:
	var expected: Dictionary = {SMALL: 3, MEDIUM: 6, LARGE: 9}
	for path: String in expected:
		var piece: FriedScript = _alive(path)
		var hits: int = 0
		while piece.alive and hits < 20:
			piece.receive_attack("stomp", 1.0)
			hits += 1
		check_eq(hits, expected[path], "%s dies of the %dth hit" % [piece.def.id, expected[path]])
		check_eq(piece.stage, 3, "soggy")
		check(not piece.alive, "and gone")


func test_a_heavy_object_and_boiling_water_kill_at_once_and_a_sauce_drip_is_the_only_drop() -> void:
	for path: String in [SMALL, MEDIUM, LARGE]:
		for attack: String in ["heavy_object", "boiling_water"]:
			var piece: FriedScript = _alive(path)
			var result: Dictionary = piece.receive_attack(attack, 1.0)
			check(result["killed"] and not piece.alive, "%s: %s kills" % [piece.def.id, attack])
		var def: EnemyDefScript = load(path) as EnemyDefScript
		check_eq(def.drops.size(), 1, "%s: one possible drop" % def.id)
		check_eq(def.drops[0].kind, "sauce_drip", "a sauce drip")
		check(def.drops[0].chance > 0.0 and def.drops[0].chance < 1.0, "sometimes: %.0f%% (data)" % (def.drops[0].chance * 100.0))


func test_contact_is_one_heart_when_alive() -> void:
	for path: String in [SMALL, MEDIUM, LARGE]:
		var piece: FriedScript = _alive(path)
		check_eq(piece.contact_damage(), 2, "%s: two half-hearts" % piece.def.id)
		check(not piece.is_harmless(), "and it can hurt him")


func test_other_materials_ignore_boiling_water() -> void:
	var table: ReactionTableScript = load("res://data/reaction_table.tres") as ReactionTableScript
	for material: String in ["soft", "noodle", "crunchy", "stove_knob", "pot_handle", "pot_side"]:
		check_eq(table.lookup_all("boiling_water", material)[0]["reaction"], "absorb", "%s: absorbs" % material)


func test_a_far_away_piece_stays_where_it_is() -> void:
	var far: FriedScript = _alive(MEDIUM)
	far.target_player = _dummy(far.position.x + 300.0, 0.0)
	far.run_ai(0.1)
	check_eq(far.velocity.x, 0.0, "one that he is far from stays where it is")


# --- The pot tip ----------------------------------------------------------------------------------------

func test_only_p1_can_tip_and_the_required_steam_pot_cannot() -> void:
	var def: RangeDefScript = _def()
	for pot_def: Resource in def.pots:
		check_eq(pot_def.tippable, pot_def.id == "p1", "%s tippable: %s" % [pot_def.id, str(pot_def.id == "p1")])
	check_eq(_def().pots[0].tip_direction, 1.0, "p1 pours to the right, toward the tray")
	var p3: PotScript = _pot("p3")
	p3.boiling = true
	check(not p3.can_tip() and not p3.tip_by("side"), "p3 does not react")


func test_a_boiling_pot_tips_once_pours_and_stays_empty() -> void:
	var pot: PotScript = _pot("p1")
	check(pot.boiling and pot.can_tip(), "p1 boils from the start and can tip")
	var started: Array[bool] = [false]
	var poured: Array[bool] = [false]
	pot.tip_started.connect(func() -> void: started[0] = true)
	pot.poured.connect(func() -> void: poured[0] = true)
	check(pot.tip_by("side"), "a roll into its side tips it")
	check(started[0] and pot.tip_state == PotScript.Tip.TIPPING and not pot.boiling, "it goes over: the water is out")
	pot.step_tip(0.3)
	check(not poured[0], "not yet over after 0.3 s")
	pot.step_tip(0.4)
	check(poured[0] and pot.is_tipped(), "over after %.1f s" % pot.def.tip_time_s)
	check(not pot.tip_by("side") and not pot.tip_by("handle"), "once only")
	pot.burner.lit = true
	for i: int in 100:
		pot.step_boil(0.1)
	check(not pot.boiling, "an empty pot does not boil again on a lit burner")
	check(pot.tipped_top_y() < pot.lid_y() - 0.5, "lying, it is lower than it stood (a step he can climb)")
	pot.reset()
	check(pot.boiling and pot.tip_state == PotScript.Tip.UPRIGHT and not pot.emptied, "a new life: upright, full and boiling")
	check(pot.can_tip(), "and it can tip again")


func test_a_pot_that_is_not_boiling_does_not_tip() -> void:
	var pot: PotScript = _pot("p1", false)
	check(not pot.boiling, "cold")
	check(not pot.tip_by("side") and not pot.tip_by("handle"), "no tip from a roll or a slam")
	check_eq(pot.tip_state, PotScript.Tip.UPRIGHT, "still upright")
	var warm: PotScript = _pot("p1")
	warm.burner.set_lit(false)
	for i: int in 20:
		warm.step_boil(0.1)
	check(warm.boiling, "put out 2 s ago it still boils")
	for i: int in 15:
		warm.step_boil(0.1)
	check(not warm.boiling and not warm.tip_by("side"), "after the cool-down it does not react")


func test_a_slam_only_tips_the_pot_at_a_handle() -> void:
	var pot: PotScript = _pot("p1")
	var handle_x: float = pot.center_x() + pot.width_m() * 0.5 + pot.handle_length_m() * 0.5
	pot.target_player = _dummy(handle_x, pot.handle_top_y())
	check(pot.slam_reaches(), "on the handle: yes")
	pot.target_player = _dummy(pot.center_x(), pot.base_y() + 0.9)
	check(not pot.slam_reaches(), "at the foot of the pot, by its knob: no")
	check(not pot.tip_by("handle"), "so the slam does not tip it")
	pot.target_player = _dummy(handle_x + 4.0, pot.handle_top_y())
	check(not pot.slam_reaches(), "four metres off: no")
	pot.target_player = _dummy(handle_x + 0.5, pot.handle_top_y() + 0.5)
	check(pot.tip_by("handle"), "next to the handle: it tips")


# --- The wave and the puddle -------------------------------------------------------------------------------

func _splash(player_x: float = -50.0) -> SplashScript:
	var pot_def: Resource = _def().pots[0]
	var splash: SplashScript = _free_later(SplashScript.new()) as SplashScript
	var holder: Node3D = _free_later(Node3D.new()) as Node3D
	holder.add_child(splash)
	splash.setup(pot_def, _m(), 11.0, 45.0, 0.0)
	splash.target_player = _dummy(player_x, 0.0)
	return splash


func test_the_wave_kills_the_fried_pieces_in_its_path_and_not_those_up_on_a_lid() -> void:
	var splash: SplashScript = _splash()
	var on_top: FriedScript = _alive(SMALL)
	on_top.position = Vector3(20.0, 0.0, 0.0)
	var frozen: FriedScript = _piece(MEDIUM)
	frozen.position = Vector3(30.0, 0.0, 0.0)
	var on_lid: FriedScript = _alive(SMALL)
	on_lid.position = Vector3(25.0, 4.0, 0.0)
	var behind: FriedScript = _alive(LARGE)
	behind.position = Vector3(5.0, 0.0, 0.0)
	splash.targets = [on_top, frozen, on_lid, behind] as Array[Node]
	for i: int in 100:
		splash.step(0.05)
	check(not on_top.alive, "a 군만두 on the top is killed")
	check(not frozen.alive, "so is a frozen 김말이: every 튀김 the wave reaches")
	check(on_lid.alive, "one up on a lid is over the wave")
	check(behind.alive, "and one the wave never reaches (behind the pot)")
	check(splash.wave_done, "the wave arrived at the end of the path")


func test_the_wave_hits_him_once_for_a_heart_and_he_must_be_on_the_top() -> void:
	var splash: SplashScript = _splash(30.0)
	var player: Dummy = splash.target_player as Dummy
	for i: int in 100:
		splash.step(0.05)
	check_eq(player.hurt_by, 2, "one heart (two half-hearts), once")
	var splash2: SplashScript = _splash(30.0)
	var high: Dummy = _dummy(30.0, 3.0)
	splash2.target_player = high
	for i: int in 100:
		splash2.step(0.05)
	check_eq(high.hurt_by + high.burned, 0, "on a lid, over the wave: nothing")


func _ticks(splash: SplashScript, player: Dummy, seconds: float, step: float = 0.05) -> Array[Array]:
	## [age, half-hearts] of each puddle tick over `seconds`.
	var out: Array[Array] = []
	var last: int = player.burned
	var t: float = 0.0
	while t < seconds - 0.0001:
		splash.step(step)
		t += step
		if player.burned != last:
			out.append([splash.age, player.burned - last])
			last = player.burned
	return out


func test_the_puddle_hurts_half_a_heart_every_1_then_2_then_3_seconds_and_is_gone_at_30() -> void:
	var splash: SplashScript = _splash(-50.0) # he waits outside until the wave is done
	var player: Dummy = splash.target_player as Dummy
	while not splash.wave_done:
		splash.step(0.05)
	check_eq(player.burned + player.hurt_by, 0, "the wave never touched him")
	player.position.x = 20.0
	var ticks: Array[Array] = _ticks(splash, player, 31.0)
	check(ticks.size() > 10, "he took %d ticks" % ticks.size())
	var gaps_1: Array[float] = []
	var gaps_2: Array[float] = []
	var gaps_3: Array[float] = []
	for i: int in range(1, ticks.size()):
		var age: float = ticks[i][0]
		var gap: float = ticks[i][0] - ticks[i - 1][0]
		check_eq(ticks[i][1], 1, "each tick is half a heart")
		if age < 10.0:
			gaps_1.append(gap)
		elif age > 12.0 and age < 20.0:
			gaps_2.append(gap)
		elif age > 23.0:
			gaps_3.append(gap)
	check(gaps_1.size() >= 8, "phase 1 has ticks")
	for gap: float in gaps_1:
		check(absf(gap - 1.0) < 0.06, "0-10 s: every second (%.2f)" % gap)
	check(gaps_2.size() >= 3, "phase 2 has ticks")
	for gap: float in gaps_2:
		check(absf(gap - 2.0) < 0.06, "10-20 s: every 2 s (%.2f)" % gap)
	check(gaps_3.size() >= 1, "phase 3 has ticks")
	for gap: float in gaps_3:
		check(absf(gap - 3.0) < 0.06, "20-30 s: every 3 s (%.2f)" % gap)
	check(splash.gone, "the puddle is gone after 30 s")
	check(ticks[ticks.size() - 1][0] < 30.0, "the last tick was before 30 s: %.1f" % ticks[ticks.size() - 1][0])
	check(not splash.hot_at(20.0, 0.0, 0.5), "and nothing is hot there any more")


func test_the_puddle_kills_fried_pieces_only_in_the_first_10_seconds() -> void:
	var splash: SplashScript = _splash()
	while not splash.wave_done:
		splash.step(0.05)
	for i: int in 100:
		splash.step(0.05) # age 5 s
	var early: FriedScript = _alive(SMALL)
	early.position = Vector3(20.0, 0.0, 0.0)
	splash.targets = [early] as Array[Node]
	splash.step(0.05)
	check(not early.alive, "a 군만두 walking in at 5 s dies")
	for i: int in 120:
		splash.step(0.05) # age ~11 s
	check(not splash.kills_now(), "after 10 s it kills nothing")
	var late: FriedScript = _alive(SMALL)
	late.position = Vector3(20.0, 0.0, 0.0)
	splash.targets = [late] as Array[Node]
	for i: int in 40:
		splash.step(0.05)
	check(late.alive, "one at 12 s lives")
	var up: FriedScript = _alive(MEDIUM)
	up.position = Vector3(20.0, 3.0, 0.0)
	var fresh: SplashScript = _splash()
	while not fresh.wave_done:
		fresh.step(0.05)
	fresh.targets = [up] as Array[Node]
	fresh.step(0.05)
	check(up.alive, "and one on a lid or a step is not in the puddle")


func test_the_later_ramen_keeps_out_of_the_puddle_like_a_lit_grate() -> void:
	var holder: Node3D = _free_later(Node3D.new()) as Node3D
	var range_node: RangeScript = RangeScript.new()
	range_node.def = _def()
	holder.add_child(range_node)
	range_node.target_player = _dummy(-50.0, 0.0)
	range_node.setup(0.0, 0.0, -14.8)
	var pot: PotScript = range_node.pots["p1"]
	pot.tip_by("side")
	for i: int in 20:
		pot.step_tip(0.05)
	check_eq(range_node.splashes.size(), 1, "the range started the splash when the pot poured")
	var splash: SplashScript = range_node.splashes[0]
	for i: int in 200:
		splash.step(0.05)
	check(range_node.hot_at(splash.start_x + 3.0, 0.0, 0.5), "the wet top is 'hot' for a 라면")
	check(not range_node.hot_at(splash.start_x + 3.0, 3.0, 0.5), "but not up on a handle or lid")
	range_node.reset()
	check(range_node.splashes.is_empty() and not range_node.hot_at(splash.start_x + 3.0, 0.0, 0.5), "a new life clears it")
	check(pot.boiling and not pot.is_tipped(), "and the pot is upright and full")
	check_eq(range_node.tray.alive_count(), 0, "and the tray is frozen")


func test_the_places_of_a_tipped_pot_are_one_low_step() -> void:
	var holder: Node3D = _free_later(Node3D.new()) as Node3D
	var range_node: RangeScript = RangeScript.new()
	range_node.def = _def()
	holder.add_child(range_node)
	range_node.setup(0.0, 0.0, -14.8)
	var before: int = range_node.world_places().size()
	var pot: PotScript = range_node.pots["p1"]
	pot.tip_by("side")
	for i: int in 20:
		pot.step_tip(0.05)
	var ids: Array[String] = []
	for place: Dictionary in range_node.world_places():
		ids.append(String(place["id"]))
	check(not ids.has("p1_lid") and not ids.has("p1_handle_l") and ids.has("p1_tipped"), "the lid and handles of p1 are replaced by p1_tipped: " + str(ids))
	check(ids.has("p3_lid"), "p3 is as it was")
	check_eq(range_node.world_places().size(), before - 2, "three places became one")


# --- The layout checks ----------------------------------------------------------------------------------------

func test_the_graph_proves_the_way_on_with_the_tippable_pot_tipped() -> void:
	var layout: MapLayoutScript = _layout()
	var placed: Array[LayoutGeometryScript.Placed] = _placed(layout)
	var entry: Resource = null
	for e: Resource in layout.section("kitchen_k3").spawns:
		if e.scene != null and e.scene.resource_path.ends_with("stove_range.tscn"):
			entry = e
	var x: float = LayoutGeometryScript.item_x(placed, entry, layout)
	var problems: Array[String] = ProgressGraphScript.stove_def_problems(layout, placed, _reach(), _def(), entry.platform_id, x)
	check(problems.is_empty(), "the real range, including its tipped variant: " + str(problems))
	# Make the required pot tippable: the proof refuses.
	var bad: RangeDefScript = _def().duplicate(true) as RangeDefScript
	for pot_def: Resource in bad.pots:
		if pot_def.id == "p3":
			pot_def.tippable = true
	var out: String = str(ProgressGraphScript.stove_def_problems(layout, placed, _reach(), bad, entry.platform_id, x))
	check(out.contains("required steam lift and can be tipped"), "a tippable required pot is refused: " + out)
	# A lying pot that is too tall to climb is refused too.
	var tall: RangeDefScript = _def().duplicate(true) as RangeDefScript
	for pot_def: Resource in tall.pots:
		if pot_def.id == "p1":
			pot_def.tipped_height_cm = 60.0
	out = str(ProgressGraphScript.stove_def_problems(layout, placed, _reach(), tall, entry.platform_id, x))
	check(out.contains("lies as a wall"), "a pot that would lie as a wall is refused: " + out)
