extends Resource
## One fry basket of the K4 fryer (hazards/fryer_basket.gd), as data, and its cycle as pure functions of time (the progress graph
## and the tests use the same functions the game does). A basket hangs in each vat on a cycle:
##   UP (stands at the rim's height, standable) -> RATTLE (a small telegraph, still standable) -> SINK (under the oil: heat,
##   not standable) -> DOWN (fully under) -> LIFT (the cook's left hand raises it) -> SHAKE (the drain shake: it hops up and
##   down `shake_count` times and tosses whatever is inside) -> UP
## The two baskets run out of phase (`offsets_s`) so at least one is standable at any moment and their lifts never overlap (the
## cook has one left hand).
## Sizes are real centimetres (times the world scale) 🔍; every gameplay number 🟡. Data: data/fryer/fryer.tres (sub resource).

const SpawnPickScript := preload("res://systems/spawn_pick.gd")

enum Phase { UP, RATTLE, SINK, DOWN, LIFT, SHAKE }

@export_group("Size")
## A fry basket: 13 cm wide (across the vat) and 25 cm front to back 🔍; wire mesh floor and low sides.
@export var width_cm: float = 13.0
@export var depth_cm: float = 25.0
@export var floor_cm: float = 1.0
@export var side_height_cm: float = 3.5
@export var wall_cm: float = 0.8
## The handle points back to the cook: this long along the floor, ending this far above the basket's rim 🔍.
@export var handle_length_cm: float = 22.0
@export var handle_rise_cm: float = 12.0
@export var handle_thickness_cm: float = 1.2
## Up, its floor's top is this far under the rim top 🔍 (a normal hop reaches it from either rim).
@export var up_drop_cm: float = 1.5
## Down, its sides' tops are this far under the surface he floats at (it is fully under the oil) 🔍.
@export var down_margin_cm: float = 1.0

@export_group("Cycle")
## Seconds 🟡: up 4.0, small rattle 0.5, sink 1.0, down 3.0, lift 0.7 (then the shake).
@export var up_s: float = 4.0
@export var rattle_s: float = 0.5
@export var sink_s: float = 1.0
@export var down_s: float = 3.0
@export var lift_s: float = 0.7
## Where in its cycle each basket (one per vat, left to right) is when the section is built 🟡: half a cycle apart, so
## one is always standable and the lifts never overlap.
@export var offsets_s: PackedFloat32Array = PackedFloat32Array([0.0, 5.1])
## The rattle telegraph: a small sideways shiver of the picture, not of the solid 🟡.
@export var rattle_amp_cm: float = 0.5
@export var rattle_rad_s: float = 140.0
## The route's time to cross over a basket needs this much more than two hops 🟡.
@export var crossing_margin_s: float = 1.0

@export_group("Drain shake")
## The cook's left hand lifts the basket, then shakes it `shake_count` times, each `shake_period_s` long 🟡.
@export var shake_count: int = 2
@export var shake_period_s: float = 0.5
## Each shake hops the basket up this far and back 🔍.
@export var shake_amp_cm: float = 3.0
## The toss comes this far into each shake (0..1: 0.25 is its fastest way up) 🟡.
@export var kick_at: float = 0.25
## The hand moves to the handle this long before the lift and lets go this long after the shake 🟡.
@export var reach_s: float = 0.4
@export var release_s: float = 0.4
## The toss: an upward kick and a sideways one (its direction seeded per shake) 🟡 (metres per second).
@export var toss_up_mps: float = 10.0
@export var toss_side_min_mps: float = 5.9
@export var toss_side_max_mps: float = 8.0

@export_group("Look")
@export var wire_color: Color = Color(0.74, 0.76, 0.8, 0.75)
@export var frame_color: Color = Color(0.62, 0.64, 0.68)
@export var handle_color: Color = Color(0.12, 0.12, 0.14)
@export var grip_color: Color = Color(0.9, 0.35, 0.15)


# --- The cycle ---------------------------------------------------------------------------------------------

func rise_s() -> float:
	return lift_s + float(shake_count) * shake_period_s


func cycle_s() -> float:
	return up_s + rattle_s + sink_s + down_s + rise_s()


func offset_for(index: int) -> float:
	if offsets_s.is_empty():
		return 0.0
	return offsets_s[mini(index, offsets_s.size() - 1)]


## The basket's own time in its cycle (0 = the start of UP) at the fryer's clock.
func local_time(clock: float, index: int) -> float:
	return fposmod(clock + offset_for(index), cycle_s())


## How many whole cycles it has run (the offset counts) at the clock.
func cycle_number(clock: float, index: int) -> int:
	return int(floorf((clock + offset_for(index)) / cycle_s()))


## Where each phase starts in the cycle.
func phase_start(phase: Phase) -> float:
	match phase:
		Phase.UP:
			return 0.0
		Phase.RATTLE:
			return up_s
		Phase.SINK:
			return up_s + rattle_s
		Phase.DOWN:
			return up_s + rattle_s + sink_s
		Phase.LIFT:
			return up_s + rattle_s + sink_s + down_s
	return up_s + rattle_s + sink_s + down_s + lift_s # SHAKE


func phase_length(phase: Phase) -> float:
	match phase:
		Phase.UP:
			return up_s
		Phase.RATTLE:
			return rattle_s
		Phase.SINK:
			return sink_s
		Phase.DOWN:
			return down_s
		Phase.LIFT:
			return lift_s
	return float(shake_count) * shake_period_s


func phase_at(local: float) -> Phase:
	var t: float = fposmod(local, cycle_s())
	for phase: Phase in [Phase.SHAKE, Phase.LIFT, Phase.DOWN, Phase.SINK, Phase.RATTLE]:
		if t >= phase_start(phase):
			return phase
	return Phase.UP


## 0..1 through the phase at `local`.
func phase_progress(local: float) -> float:
	var phase: Phase = phase_at(local)
	var seconds: float = phase_length(phase)
	if seconds <= 0.0:
		return 1.0
	return clampf((fposmod(local, cycle_s()) - phase_start(phase)) / seconds, 0.0, 1.0)


## At its up height (a body can stand on it): up, rattling, and the shake.
func standable(phase: Phase) -> bool:
	return phase == Phase.UP or phase == Phase.RATTLE or phase == Phase.SHAKE


## Under the oil or on its way: heat (a 라면 keeps off it; whatever is on it is in the oil).
func is_under(phase: Phase) -> bool:
	return phase == Phase.SINK or phase == Phase.DOWN or phase == Phase.LIFT


## The cook's hand is on the handle (the lift and the shake).
func is_rising(phase: Phase) -> bool:
	return phase == Phase.LIFT or phase == Phase.SHAKE


static func smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## 0 = fully down, 1 = at its up height, at `local`.
func height_fraction(local: float) -> float:
	var phase: Phase = phase_at(local)
	var u: float = phase_progress(local)
	match phase:
		Phase.SINK:
			return 1.0 - smooth(u)
		Phase.DOWN:
			return 0.0
		Phase.LIFT:
			return smooth(u)
	return 1.0


## How far the shake has hopped it above its up height (metres) at `local`.
func shake_bump_m(local: float, m_per_cm: float) -> float:
	if phase_at(local) != Phase.SHAKE or shake_period_s <= 0.0:
		return 0.0
	var into: float = fposmod(local, cycle_s()) - phase_start(Phase.SHAKE)
	var su: float = fposmod(into, shake_period_s) / shake_period_s
	var s: float = sin(PI * su)
	return shake_amp_cm * m_per_cm * s * s


## Which shake of the cycle `local` is in (-1 when it is not shaking) and how far (0..1) into it.
func shake_index(local: float) -> int:
	if phase_at(local) != Phase.SHAKE or shake_period_s <= 0.0:
		return -1
	var into: float = fposmod(local, cycle_s()) - phase_start(Phase.SHAKE)
	return mini(int(floorf(into / shake_period_s)), shake_count - 1)


func shake_fraction(local: float) -> float:
	var into: float = fposmod(local, cycle_s()) - phase_start(Phase.SHAKE)
	return fposmod(into, shake_period_s) / shake_period_s


## How much the cook's hand is on the handle (0 = resting, 1 = holding it): it moves to it `reach_s` before the lift, holds it
## through the lift and the shake, and lets go over `release_s` once the basket hangs.
func hand_weight(local: float) -> float:
	var t: float = fposmod(local, cycle_s())
	var phase: Phase = phase_at(t)
	if is_rising(phase):
		return 1.0
	if phase == Phase.DOWN:
		var left: float = phase_start(Phase.LIFT) - t
		if left < reach_s:
			return smooth(1.0 - left / maxf(reach_s, 0.001))
	if phase == Phase.UP and t < release_s:
		return smooth(1.0 - t / maxf(release_s, 0.001))
	return 0.0


## The toss of shake `shake_no` of basket `index` in this run and life: (sideways velocity with its sign, upward velocity). The
## same seed, life, basket and shake always give the same toss.
func toss_for(run_seed: int, life: int, index: int, shake_no: int) -> Vector2:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SpawnPickScript.mix(run_seed, "fryer_toss", life * 1000003 + index * 10007 + shake_no)
	var dir: float = -1.0 if rng.randf() < 0.5 else 1.0
	var speed: float = rng.randf_range(toss_side_min_mps, maxf(toss_side_max_mps, toss_side_min_mps))
	return Vector2(dir * speed, toss_up_mps)


## Problems with the numbers themselves (empty = fine): every phase has a time, the hand has time to reach and let go, and the
## offsets leave at least one basket standable and never lift two at once. `count`: how many baskets (one per vat).
func cycle_problems(count: int) -> Array[String]:
	var out: Array[String] = []
	for seconds: float in [up_s, rattle_s, sink_s, down_s, lift_s, shake_period_s]:
		if seconds <= 0.0 or not is_finite(seconds):
			out.append("a basket phase has no time (every phase of the cycle needs a finite time above 0)")
			break
	if shake_count < 1:
		out.append("the drain shake needs at least one shake")
	if reach_s > down_s or release_s > up_s:
		out.append("the cook's hand needs more time to reach or let go than the phase gives it")
	if offsets_s.size() < count:
		out.append("%d baskets but only %d offsets" % [count, offsets_s.size()])
		return out
	if not out.is_empty():
		return out
	var step: float = 0.05
	var t: float = 0.0
	var none_up_at: float = -1.0
	var overlap_at: float = -1.0
	var hands_at: float = -1.0
	while t < cycle_s() and (none_up_at < 0.0 or overlap_at < 0.0 or hands_at < 0.0):
		var up: int = 0
		var rising: int = 0
		var holding: int = 0
		for i: int in count:
			var local: float = local_time(t, i)
			var phase: Phase = phase_at(local)
			if standable(phase):
				up += 1
			if is_rising(phase):
				rising += 1
			if hand_weight(local) > 0.0:
				holding += 1
		if up == 0 and none_up_at < 0.0:
			none_up_at = t
		if rising > 1 and overlap_at < 0.0:
			overlap_at = t
		if holding > 1 and hands_at < 0.0:
			hands_at = t
		t += step
	if none_up_at >= 0.0:
		out.append("no basket is standable at t=%.2f s of the cycle" % none_up_at)
	if overlap_at >= 0.0:
		out.append("two baskets are lifted at once at t=%.2f s (the cook has one left hand)" % overlap_at)
	if hands_at >= 0.0:
		out.append("the cook's left hand is wanted on two handles at t=%.2f s" % hands_at)
	return out
