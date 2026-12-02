extends "res://tests/base_test.gd"
## Task 3c-i-e: the hop route over platforms (HopRoute) and the 라면's hop numbers. No scene.

const HopRouteScript := preload("res://enemies/hop_route.gd")
const RamenDefScript := preload("res://enemies/ramen_def.gd")

const SIZE: Vector2 = Vector2(1.4, 1.2)
const HEIGHT: float = 1.6
const GAP: float = 2.5


func surface(left: float, right: float, top: float, floor_lane: bool = false) -> HopRouteScript.Surface:
	return HopRouteScript.Surface.new(left, right, top, 5.0 if floor_lane else 0.35, floor_lane)


## A floor, a table high over it and stairs down from the table's right end, the bottom one too low to walk
## under; a second table across a gap on the left. [0] second table, [1] table, [2..4] steps, [5] floor.
func room() -> Array[HopRouteScript.Surface]:
	var out: Array[HopRouteScript.Surface] = [surface(-14.0, -2.0, 5.6), surface(0.0, 10.0, 5.6)]
	for i: int in 3:
		out.append(surface(10.0 + 2.4 * i, 12.4 + 2.4 * i, 4.2 - 1.4 * i))
	out.append(surface(-30.0, 40.0, 0.0, true))
	return out


func step_from(cut: Array[HopRouteScript.Surface], x: float, feet: float, to_x: float, to_feet: float) -> HopRouteScript.Step:
	var from: int = HopRouteScript.index_under(cut, x, feet, SIZE.x * 0.5)
	var to: int = HopRouteScript.index_under(cut, to_x, to_feet, 0.5)
	return HopRouteScript.next_step(cut, from, x, to, SIZE, HEIGHT, GAP)


func test_the_floor_is_cut_only_where_something_hangs_too_low() -> void:
	var cut: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(room(), SIZE.y)
	var floors: Array = cut.filter(func(s: HopRouteScript.Surface) -> bool: return s.is_floor)
	check_eq(floors.size(), 2, "two pieces")
	check(is_equal_approx(floors[0].right, 14.8) and is_equal_approx(floors[1].left, 17.2), "cut at the bottom step")
	var small: Array = HopRouteScript.cut_floors(room(), 0.5).filter(func(s: HopRouteScript.Surface) -> bool: return s.is_floor)
	check_eq(small.size(), 1, "a small body walks under it")


func test_from_the_floor_the_way_up_starts_at_the_bottom_step() -> void:
	var cut: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(room(), SIZE.y)
	var step: HopRouteScript.Step = step_from(cut, 25.0, 0.0, 5.0, 5.6)
	check(step != null and step.hop, "a hop")
	if step != null:
		check(is_equal_approx(step.land_y, 1.4) and step.takeoff_x > 17.2 and step.land_x < 17.2, "onto it from its right")
	# From the far side of the stairs, under the table, the same stairs.
	step = step_from(cut, 5.0, 0.0, 5.0, 5.6)
	check(step != null and step.takeoff_x < 14.8 and is_equal_approx(step.land_y, 1.4), "from the left too")


func test_it_goes_up_to_the_table_and_across_the_gap() -> void:
	var cut: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(room(), SIZE.y)
	var step: HopRouteScript.Step = step_from(cut, 11.0, 4.2, -8.0, 5.6)
	check(step != null and step.hop and is_equal_approx(step.land_y, 5.6) and step.land_x < 10.0, "step to table")
	step = step_from(cut, 2.0, 5.6, -8.0, 5.6)
	check(step != null and step.hop and step.land_x < -2.0 and step.takeoff_x > 0.0, "table to table")


func test_down_it_walks_off_an_end_and_never_hops_up_more_than_it_can() -> void:
	var cut: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(room(), SIZE.y)
	var step: HopRouteScript.Step = step_from(cut, 5.0, 5.6, -20.0, 0.0)
	check(step != null and not step.hop and step.takeoff_x < 0.0, "off the table's left end")
	var high: Array[HopRouteScript.Surface] = [surface(0.0, 4.0, 1.7), surface(-20.0, 20.0, 0.0, true)]
	high[0].thickness = 1.7
	check(step_from(HopRouteScript.cut_floors(high, SIZE.y), -8.0, 0.0, 2.0, 1.7) == null, "1.7 m: no way up")


func test_the_hop_numbers_are_in_the_def() -> void:
	var d: RamenDefScript = load("res://data/enemies/ramen_first.tres") as RamenDefScript
	check_eq([d.chase_hop_height_m, d.chase_hop_gap_m, d.chase_hop_crouch_s, d.chase_hop_speed_mps, d.chase_hop_cooldown_s],
		[1.6, 2.5, 0.25, 6.0, 0.6], "height, gap, crouch, speed, cooldown")
	check_eq(d.creep_speed_mps, 2.2, "chase speed unchanged")
