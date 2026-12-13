extends Resource
## The cook's RIGHT hand at the K4 fryer (hazards/fryer_right_hand.gd), as data, and its timeline as pure functions of time (the
## progress graph and the tests use the same functions the game does). Task 3c-ii-e2. One loop, always in this order:
##   SWEEP   the skimmer: the head comes over the swept vat, lowers to the oil, skims across it, lifts and FLICKS up and to the right
##   PAUSE   the hand is idle (both tools at rest)
##   TONGS   the tongs aim, telegraph, grab, hold (a wiggle window), and drop what they hold into the nearest vat's oil
##   PAUSE   the hand is idle
## One tool is in the hand at a time. At rest both lie on top of the fryer's control panel, behind the lane, at its right end.
## Sizes are real centimetres (times the world scale) 🔍; every gameplay number 🟡. Data: data/fryer/fryer.tres (sub resource).
##
## The loop is as long as one cycle of the baskets (10.2 s): the skimmer sweeps the vat only while that vat's basket is sunk, and
## the two clocks must stay in step, or the head would pass through the basket (a test and the progress graph check it).

const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const MovementTuningScript := preload("res://player/movement_tuning.gd")

enum Kind { SWEEP, PAUSE_A, TONGS, PAUSE_B }

@export_group("Timeline")
## Seconds: sweep 2.7, pause 2.0, tongs 3.5, pause 2.0 = 10.2 per loop 🟡.
@export var sweep_s: float = 2.7
@export var pause_after_sweep_s: float = 2.0
@export var tongs_s: float = 3.5
@export var pause_after_tongs_s: float = 2.0
## Where in the fryer's clock the loop starts (0 = the sweep begins with the clock) 🟡.
@export var loop_offset_s: float = 0.0

@export_group("Skimmer")
## A fryer skimmer: a flat wire-mesh head 13 cm across (and as deep) on a handle 35 cm long 🔍.
@export var head_width_cm: float = 13.0
@export var head_thickness_cm: float = 1.0
@export var handle_length_cm: float = 35.0
@export var handle_thickness_cm: float = 1.4
## The vat it sweeps (0 = the first, 1 = the second) 🟡.
@export var vat_index: int = 1
## Its top is this far above the oil's surface while it skims: standing on it is not being in the oil 🟡 (the oil's own band is
## 5 cm of game height, so this must be more than 0.29 cm).
@export var head_over_oil_cm: float = 0.6
## Over the vat, before it lowers, its top is this far above the oil 🟡 (over a basket that is up).
@export var carry_height_cm: float = 12.0
## The head's edge stays this far from the vat's walls at both ends of the skim 🟡.
@export var edge_margin_cm: float = 0.0
## The flick: the head swings up this far above the oil and this far to the right 🟡.
@export var flick_rise_cm: float = 18.0
@export var flick_right_cm: float = 6.0
## Where the handle points while the cook holds it, above the horizontal (degrees) 🟡.
@export var held_angle_deg: float = 30.0
## At rest on the control panel: the head's middle this far from the fryer's left end, its top this far over the rim top 🔍.
@export var rest_x_cm: float = 74.0
@export var rest_over_rim_cm: float = 15.0
@export_subgroup("Sweep seconds")
## The sweep's parts 🟡: the hand takes the skimmer, carries it over, lowers it, skims, flicks, and puts it back (what is left of
## `sweep_s` after the others).
@export var reach_s: float = 0.15
@export var carry_s: float = 0.45
@export var lower_s: float = 0.3
@export var skim_s: float = 0.95
@export var flick_s: float = 0.3
## The hand lets go of the skimmer this long before the sweep ends.
@export var let_go_s: float = 0.15
@export_subgroup("Flick")
## What is on the head is thrown at this speed (sideways, upward; metres per second) 🟡: the same arc every time.
@export var launch_mps: Vector2 = Vector2(12.0, 26.0)
## ... this far (0..1) into the flick 🟡.
@export var launch_at: float = 0.1
## The shelf it lands on (a layout platform), and the slot kept for the DDEOK collectible (a layout marker).
@export var shelf_platform_id: String = "k4_shelf"
@export var shelf_marker_id: String = "k4_slot_ddeok_shelf"
## He must land this far in from the shelf's left end, and clear its side by this much (metres) 🟡.
@export var landing_margin_m: float = 0.3
@export var side_clearance_m: float = 0.1

@export_group("Tongs")
## Kitchen tongs, 30 cm long 🔍.
@export var tongs_length_cm: float = 30.0
@export var tongs_thickness_cm: float = 1.0
## Where the tongs rest on the panel: the tips' middle, this far from the fryer's left end 🔍.
@export var tongs_rest_x_cm: float = 70.0
## The turn's parts 🟡: reach for them, carry them over the spot, the telegraph (open over the spot with a ground shadow),
## the snap, the wiggle window, the carry to the oil, let go, put them back.
@export var t_reach_s: float = 0.1
@export var t_carry_s: float = 0.3
@export var aim_s: float = 0.6
@export var close_s: float = 0.05
@export var wiggle_s: float = 2.0
@export var oil_carry_s: float = 0.2
@export var open_s: float = 0.05
@export var return_s: float = 0.2
## A miss: the jaws stay shut this long before they go back 🟡.
@export var miss_hold_s: float = 0.15
## Held: wiggle left and right this many times to get free (the 집게's wiggle) 🟡.
@export var wiggle_required: int = 4
## The jaws catch what is within this half width of the spot, from a hair under the surface to this high above it (cm) 🟡.
@export var grab_half_width_cm: float = 4.0
@export var grab_height_cm: float = 8.0
## Held, he hangs this far over the surface he was on (cm) 🟡.
@export var lift_cm: float = 3.0
## The tongs hover this high over the spot while they open (cm) 🟡.
@export var hover_cm: float = 5.0
## How far the arm and the tongs reach together, as a fraction of the tongs' length added to the arm's 🟡.
@export var tool_reach_fraction: float = 1.0
## A body counts as "on" a rim, a basket or in the vat's reach zone when its feet are this far over that surface or less (cm) 🟡.
@export var target_height_cm: float = 14.0

@export_group("Look")
@export var wire_color: Color = Color(0.74, 0.76, 0.8)
@export var frame_color: Color = Color(0.62, 0.64, 0.68)
@export var handle_color: Color = Color(0.12, 0.12, 0.14)
@export var grip_color: Color = Color(0.9, 0.35, 0.15)
@export var tongs_color: Color = Color(0.7, 0.72, 0.76)
@export var warn_color: Color = Color(0.95, 0.35, 0.25)
@export var shadow_color: Color = Color(0.05, 0.03, 0.02, 0.55)


# --- The loop --------------------------------------------------------------------------------------------

func loop_s() -> float:
	return sweep_s + pause_after_sweep_s + tongs_s + pause_after_tongs_s


## The loop's own time (0 = the start of the sweep) at the fryer's clock.
func local_clock(clock: float) -> float:
	return fposmod(clock + loop_offset_s, loop_s())


## How many whole loops the clock has run.
func loop_number(clock: float) -> int:
	return int(floorf((clock + loop_offset_s) / loop_s()))


## The segment at the fryer's clock: {"kind": Kind, "local": seconds into it, "start": where in the loop it starts, "length": its seconds}.
func segment_at(clock: float) -> Dictionary:
	var t: float = local_clock(clock)
	var starts: Array[float] = [0.0, sweep_s, sweep_s + pause_after_sweep_s, sweep_s + pause_after_sweep_s + tongs_s]
	var lengths: Array[float] = [sweep_s, pause_after_sweep_s, tongs_s, pause_after_tongs_s]
	var i: int = 3
	while i > 0 and t < starts[i]:
		i -= 1
	return {"kind": i, "local": t - starts[i], "start": starts[i], "length": lengths[i]}


## Where in the loop a segment starts.
func segment_start(kind: int) -> float:
	match kind:
		Kind.SWEEP:
			return 0.0
		Kind.PAUSE_A:
			return sweep_s
		Kind.TONGS:
			return sweep_s + pause_after_sweep_s
	return sweep_s + pause_after_sweep_s + tongs_s


## Problems with the numbers themselves (empty = fine).
func problems(basket_def: BasketDefScript = null) -> Array[String]:
	var out: Array[String] = []
	var sweep_parts: float = reach_s + carry_s + lower_s + skim_s + flick_s + let_go_s
	if sweep_parts > sweep_s + 0.0001:
		out.append("the sweep's parts (%.2f s) are longer than the sweep (%.2f s)" % [sweep_parts, sweep_s])
	if sweep_s - (reach_s + carry_s + lower_s + skim_s + flick_s) - let_go_s < 0.1:
		out.append("the sweep leaves no time to put the skimmer back")
	if turn_s() > tongs_s + 0.0001:
		out.append("the tongs' parts (%.2f s) are longer than the tongs' turn (%.2f s)" % [turn_s(), tongs_s])
	for seconds: float in [sweep_s, pause_after_sweep_s, tongs_s, pause_after_tongs_s, reach_s, carry_s, lower_s, skim_s, flick_s, wiggle_s, aim_s]:
		if seconds <= 0.0 or not is_finite(seconds):
			out.append("a part of the right hand's timeline has no time")
			break
	if head_over_oil_cm <= 0.29:
		out.append("the skimmer's top must be more than 0.29 cm over the oil (or standing on it is being in the oil)")
	if launch_mps.y <= 0.0:
		out.append("the flick must throw upward")
	if basket_def != null:
		var cycles: float = loop_s() / basket_def.cycle_s()
		if absf(cycles - roundf(cycles)) > 0.0005 or roundf(cycles) < 1.0:
			out.append("the right hand's loop (%.2f s) is not a whole number of basket cycles (%.2f s): the skimmer would meet the basket" % [loop_s(), basket_def.cycle_s()])
	return out


## The tongs' turn up to the end of the return when nothing frees him and he is dropped into the oil.
func turn_s() -> float:
	return t_reach_s + t_carry_s + aim_s + close_s + wiggle_s + oil_carry_s + open_s + return_s


## Seconds into the tongs' turn when each part begins.
func t_arrive() -> float:
	return t_reach_s + t_carry_s


func t_snap() -> float:
	return t_arrive() + aim_s


func t_grip_end() -> float:
	return t_snap() + close_s


func t_wiggle_end() -> float:
	return t_grip_end() + wiggle_s


# --- The skimmer's pose ------------------------------------------------------------------------------------

## The skimmer at `local` seconds into the sweep, in centimetres: the head's middle `x` from the fryer's left end, its top `y`
## over the oil's surface, `z_k` (0 = in the lane, 1 = at rest on the panel), `handle_k` (0 = the handle lies along the panel,
## 1 = held), `hand` (0 = the hand rests, 1 = it holds the handle) and whether the flick has thrown yet. `vat_left_cm` and
## `vat_right_cm`: the swept vat's walls in the same x; `rest_top_cm`: the head's top at rest, over the oil.
func skimmer_at(local: float, vat_left_cm: float, vat_right_cm: float, rest_top_cm: float) -> Dictionary:
	var half: float = head_width_cm * 0.5
	var start_x: float = vat_left_cm + half + edge_margin_cm
	var end_x: float = vat_right_cm - half - edge_margin_cm
	var rest: Vector2 = Vector2(rest_x_cm, rest_top_cm)
	var ready: Vector2 = Vector2(start_x, carry_height_cm)
	var low_a: Vector2 = Vector2(start_x, head_over_oil_cm)
	var low_b: Vector2 = Vector2(end_x, head_over_oil_cm)
	var swing: Vector2 = Vector2(end_x + flick_right_cm * 0.3, head_over_oil_cm + flick_rise_cm * 0.55)
	var top: Vector2 = Vector2(end_x + flick_right_cm, head_over_oil_cm + flick_rise_cm)
	var t_ready: float = reach_s + carry_s
	var t_low: float = t_ready + lower_s
	var t_skim: float = t_low + skim_s
	var t_flick: float = t_skim + flick_s
	var t_back: float = sweep_s - let_go_s
	var p: Vector2
	var z_k: float = 0.0
	var handle_k: float = 1.0
	var u: float
	if local <= reach_s:
		p = rest
		z_k = 1.0
		handle_k = 0.0
	elif local <= t_ready:
		u = BasketDefScript.smooth((local - reach_s) / maxf(carry_s, 0.001))
		p = rest.lerp(ready, u)
		z_k = 1.0 - u
		handle_k = u
	elif local <= t_low:
		p = ready.lerp(low_a, BasketDefScript.smooth((local - t_ready) / maxf(lower_s, 0.001)))
	elif local <= t_skim:
		p = low_a.lerp(low_b, BasketDefScript.smooth((local - t_low) / maxf(skim_s, 0.001)))
	elif local <= t_flick:
		u = (local - t_skim) / maxf(flick_s, 0.001)
		# Up first (out of the vat), then over to the right: a quick swing.
		if u < 0.55:
			p = low_b.lerp(swing, BasketDefScript.smooth(u / 0.55))
		else:
			p = swing.lerp(top, BasketDefScript.smooth((u - 0.55) / 0.45))
	elif local <= t_back:
		u = BasketDefScript.smooth((local - t_flick) / maxf(t_back - t_flick, 0.001))
		p = top.lerp(rest, u)
		z_k = u
		handle_k = 1.0 - u
	else:
		p = rest
		z_k = 1.0
		handle_k = 0.0
	var hand: float = 1.0
	if local < reach_s:
		hand = BasketDefScript.smooth(local / maxf(reach_s, 0.001))
	elif local > t_back:
		hand = 1.0 - BasketDefScript.smooth((local - t_back) / maxf(let_go_s, 0.001))
	return {"x": p.x, "y": p.y, "z_k": z_k, "handle_k": handle_k, "hand": hand, "thrown": local >= t_skim + launch_at * flick_s}


## The seconds into the sweep when the flick throws.
func launch_time() -> float:
	return reach_s + carry_s + lower_s + skim_s + launch_at * flick_s


## The tongs' rest pose and how the skimmer's head is placed in the lane: nothing here moves; the node does it.
func head_half_cm() -> float:
	return head_width_cm * 0.5


# --- Conflicts and the flick -----------------------------------------------------------------------------------

## Problems of the skimmer against one basket (empty = none): while the head is over the basket's width its underside must be over
## the basket's sides, with `clearance_cm` to spare. `basket_x_cm`: the basket's middle (same x as skimmer_at); `oil_below_rim_cm`
## and `float_sink_cm`: the oil's data. The same functions the basket and the sweep run.
func basket_conflicts(basket_def: BasketDefScript, basket_index: int, basket_x_cm: float, vat_left_cm: float, vat_right_cm: float,
		oil_below_rim_cm: float, float_sink_cm: float, rest_top_cm: float, clearance_cm: float = 0.3) -> Array[String]:
	var out: Array[String] = []
	var up_over_oil: float = oil_below_rim_cm - basket_def.up_drop_cm
	var down_over_oil: float = -float_sink_cm - (basket_def.side_height_cm + basket_def.down_margin_cm)
	var half_b: float = basket_def.width_cm * 0.5
	var half_h: float = head_width_cm * 0.5
	var step: float = 0.02
	var t: float = 0.0
	while t <= sweep_s:
		var pose: Dictionary = skimmer_at(t, vat_left_cm, vat_right_cm, rest_top_cm)
		var inside_vat: bool = float(pose["z_k"]) < 0.999 and float(pose["x"]) - half_h < vat_right_cm and float(pose["x"]) + half_h > vat_left_cm
		if inside_vat and absf(float(pose["x"]) - basket_x_cm) < half_b + half_h:
			# The sweep starts at the fryer's clock `-loop_offset_s` (mod the loop): that clock's basket time.
			var local: float = basket_def.local_time(t - loop_offset_s, basket_index)
			var floor_over_oil: float = lerpf(down_over_oil, up_over_oil, basket_def.height_fraction(local)) + basket_def.shake_bump_m(local, 1.0)
			var top_of_sides: float = floor_over_oil + basket_def.side_height_cm
			var bottom: float = float(pose["y"]) - head_thickness_cm
			if bottom < top_of_sides + clearance_cm:
				out.append("at %.2f s of the sweep the skimmer's underside (%.1f cm) is %.1f cm from the basket's sides (%.1f cm over the oil)" % [t, bottom, bottom - top_of_sides, top_of_sides])
				break
		t += step
	return out


## What the flick does to a body thrown from (x, feet_y) at `launch` (metres, metres per second), with the 떡's own air:
## gravity going up, the stronger one coming down, his horizontal speed dying at the air friction (no input). Returns
## {"lands": bool, "x": where his feet come down on the shelf's top, "t": seconds, "clear": his feet's height over the shelf's top
## when his body reaches the shelf's left end (a big number when it never gets there)}.
static func flick_landing(tuning: MovementTuningScript, launch: Vector2, x: float, feet_y: float, shelf_left: float, shelf_right: float,
		shelf_top: float, half_width: float = 0.32, dt: float = 1.0 / 120.0) -> Dictionary:
	var px: float = x
	var py: float = feet_y
	var vx: float = launch.x
	var vy: float = launch.y
	var t: float = 0.0
	var clear: float = 1000.0
	var reached_side: bool = false
	while t < 6.0:
		vx = move_toward(vx, 0.0, tuning.air_friction * dt)
		var g: float = tuning.gravity * (tuning.fall_gravity_scale if vy < 0.0 else 1.0)
		vy = maxf(vy - g * dt, -tuning.max_fall_speed)
		px += vx * dt
		py += vy * dt
		t += dt
		if not reached_side and px + half_width >= shelf_left:
			reached_side = true
			clear = py - shelf_top
		if vy < 0.0 and py <= shelf_top:
			if px >= shelf_left and px <= shelf_right:
				return {"lands": true, "x": px, "t": t, "clear": clear}
			return {"lands": false, "x": px, "t": t, "clear": clear}
	return {"lands": false, "x": px, "t": t, "clear": clear}
