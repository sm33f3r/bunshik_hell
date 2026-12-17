extends RefCounted
## Where a hopping enemy (the 라면) can get to, worked out from the layout's platforms: the surfaces it can
## stand on, and how it gets from one to another (a hop, or walking off an end and falling). Only the layout's
## platforms are here; the things that turn up in play (used heavy objects, the 간장 bottle) it hops onto when
## they are in its way. A floor lane is cut where something hangs too low for the body to walk under (the
## bottom chair step), so the route goes over it. Sizes are the body's (width, height) as it is now.

const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")

## Heights and edges closer than this are the same.
const EPS: float = 0.05
## Room left between the body and an edge it walks off.
const EXIT_CLEAR_M: float = 0.05


class Surface:
	var left: float = 0.0
	var right: float = 0.0
	var top: float = 0.0
	var thickness: float = 0.0
	var is_floor: bool = false

	func _init(p_left: float = 0.0, p_right: float = 0.0, p_top: float = 0.0, p_thickness: float = 0.0,
			p_floor: bool = false) -> void:
		left = p_left
		right = p_right
		top = p_top
		thickness = p_thickness
		is_floor = p_floor


## The next move of a route: walk to `takeoff_x`, then hop to (`land_x`, the surface's top); or, with `hop`
## false, keep walking to `takeoff_x` (past an end) and fall.
class Step:
	var hop: bool = false
	var takeoff_x: float = 0.0
	var land_x: float = 0.0
	var land_y: float = 0.0


## The platforms as surfaces; floor lanes that overlap at the same height are one.
static func surfaces_from(placed: Array[LayoutGeometryScript.Placed]) -> Array[Surface]:
	var floors: Array[Surface] = []
	var out: Array[Surface] = []
	for p: LayoutGeometryScript.Placed in placed:
		var s: Surface = Surface.new(p.left, p.right, p.top, p.thickness, p.def.kind == "floor")
		if s.is_floor:
			floors.append(s)
		else:
			out.append(s)
	floors.sort_custom(func(a: Surface, b: Surface) -> bool: return a.left < b.left)
	var joined: Array[Surface] = []
	for s: Surface in floors:
		if not joined.is_empty() and s.left <= joined[-1].right and absf(s.top - joined[-1].top) < EPS:
			joined[-1].right = maxf(joined[-1].right, s.right)
		else:
			joined.append(s)
	out.append_array(joined)
	return out


## The surfaces as a body of this height meets them: the floors cut where it cannot pass.
static func cut_floors(surfaces: Array[Surface], height: float) -> Array[Surface]:
	var out: Array[Surface] = []
	for s: Surface in surfaces:
		if not s.is_floor:
			out.append(s)
			continue
		var blockers: Array[Surface] = []
		for other: Surface in surfaces:
			if not other.is_floor and _in_band(other, s.top, height) and other.right > s.left and other.left < s.right:
				blockers.append(other)
		blockers.sort_custom(func(a: Surface, b: Surface) -> bool: return a.left < b.left)
		var from: float = s.left
		for blocker: Surface in blockers:
			if blocker.left - from > EPS:
				out.append(Surface.new(from, blocker.left, s.top, s.thickness, true))
			from = maxf(from, blocker.right)
		if s.right - from > EPS:
			out.append(Surface.new(from, s.right, s.top, s.thickness, true))
	return out


## The surface something stands on (or is above): the highest one under `feet` that reaches within `half` of x;
## a floor cut under x counts by its nearer piece. -1 = none.
static func index_under(surfaces: Array[Surface], x: float, feet: float, half: float) -> int:
	var best: int = -1
	var best_top: float = -INF
	var best_away: float = INF
	for i: int in surfaces.size():
		var s: Surface = surfaces[i]
		if s.top > feet + EPS * 4.0:
			continue
		var away: float = maxf(0.0, maxf(s.left - x, x - s.right))
		if away >= half and not s.is_floor:
			continue
		var reach: bool = away < half
		var best_reach: bool = best_away < half
		var better: bool = best == -1 or (reach and not best_reach) \
			or (reach and best_reach and (s.top > best_top + EPS or (absf(s.top - best_top) <= EPS and away < best_away))) \
			or (not reach and not best_reach and away < best_away)
		if better:
			best = i
			best_top = s.top
			best_away = away
	return best


## The first move of the shortest way from surface `from` (standing at x) to surface `to`; null = already
## there, or no way.
static func next_step(surfaces: Array[Surface], from: int, x: float, to: int, size: Vector2,
		hop_height: float, hop_gap: float) -> Step:
	if from < 0 or to < 0 or from == to:
		return null
	var cost: Dictionary = {from: 0.0}
	var entry: Dictionary = {from: x}
	var first: Dictionary = {}
	var done: Dictionary = {}
	while true:
		var a: int = -1
		var low: float = INF
		for key: int in cost:
			if not done.has(key) and float(cost[key]) < low:
				low = float(cost[key])
				a = key
		if a == -1:
			return null
		if a == to:
			return first[a] as Step
		done[a] = true
		var falls: Dictionary = _falls(surfaces, a, size) # once per surface: it looks at all of them
		for b: int in surfaces.size():
			if b == a or done.has(b):
				continue
			var step: Step = falls[b] if falls.has(b) else _hop_edge(surfaces, a, b, float(entry[a]), size, hop_height, hop_gap)
			if step == null:
				continue
			var total: float = low + absf(step.takeoff_x - float(entry[a])) + absf(step.land_x - step.takeoff_x) + 1.0
			if total < float(cost.get(b, INF)):
				cost[b] = total
				entry[b] = step.land_x
				first[b] = first[a] if first.has(a) else step
	return null


## A hop from surface a straight to surface b, or null.
static func _hop_edge(surfaces: Array[Surface], a: int, b: int, from_x: float, size: Vector2,
		hop_height: float, hop_gap: float) -> Step:
	var s: Surface = surfaces[a]
	var t: Surface = surfaces[b]
	var rise: float = t.top - s.top
	var gap: float = maxf(0.0, maxf(t.left - s.right, s.left - t.right))
	if rise > hop_height or rise < -hop_height or gap > hop_gap:
		return null
	if t.right > s.left + EPS and t.left < s.right - EPS: # one over the other: from whichever side works, the nearer first (a floor under a shelf can only leave it from the side)
		var best: Step = null
		for dir: float in [-1.0, 1.0]:
			var one: Step = _hop_edge_side(surfaces, s, t, dir, size, hop_gap, gap)
			if one != null and one.takeoff_x >= s.left and one.takeoff_x <= s.right and (best == null or absf(one.takeoff_x - from_x) < absf(best.takeoff_x - from_x)):
				best = one
		return best
	return _hop_edge_side(surfaces, s, t, 1.0 if t.left + t.right >= s.left + s.right else -1.0, size, hop_gap, gap)


## The hop from s to t leaving toward `dir` (+1 right, -1 left), or null.
static func _hop_edge_side(surfaces: Array[Surface], s: Surface, t: Surface, dir: float, size: Vector2, _hop_gap: float, gap: float) -> Step:
	var half: float = size.x * 0.5
	var step: Step = Step.new()
	step.hop = true
	step.land_y = t.top
	var land_in: float = minf(half, (t.right - t.left) * 0.5)
	step.land_x = t.left + land_in if dir > 0.0 else t.right - land_in
	step.takeoff_x = minf(s.right - half, t.left - half) if dir > 0.0 else maxf(s.left + half, t.right + half)
	if step.takeoff_x < s.left - half or step.takeoff_x > s.right + half:
		return null
	if _covered(surfaces, step.land_x, half, t.top, size.y) or _covered(surfaces, step.takeoff_x, half, s.top, size.y):
		return null
	if gap > EPS: # nothing standing in the gap
		var left: float = minf(s.right, t.right)
		var right: float = maxf(s.left, t.left)
		if _covered(surfaces, (left + right) * 0.5, (right - left) * 0.5, maxf(s.top, t.top), size.y):
			return null
	return step


## Walking off either end of a: surface index it lands on -> the Step.
static func _falls(surfaces: Array[Surface], a: int, size: Vector2) -> Dictionary:
	var out: Dictionary = {}
	var s: Surface = surfaces[a]
	if s.is_floor:
		return out
	var half: float = size.x * 0.5
	for dir: float in [-1.0, 1.0]:
		var exit_x: float = (s.right if dir > 0.0 else s.left) + dir * (half + EXIT_CLEAR_M)
		if _covered(surfaces, exit_x, half, s.top, size.y):
			continue
		var below: int = _highest_below(surfaces, exit_x, half, s.top)
		if below == -1 or out.has(below):
			continue
		var step: Step = Step.new()
		step.takeoff_x = exit_x + dir * EXIT_CLEAR_M
		step.land_x = exit_x
		step.land_y = surfaces[below].top
		out[below] = step
	return out


static func _highest_below(surfaces: Array[Surface], x: float, half: float, top: float) -> int:
	var best: int = -1
	for i: int in surfaces.size():
		var s: Surface = surfaces[i]
		if s.top < top - EPS and s.right > x - half + EPS and s.left < x + half - EPS \
				and (best == -1 or s.top > surfaces[best].top):
			best = i
	return best


## Is something where a body standing at `feet` there would be?
static func _covered(surfaces: Array[Surface], x: float, half: float, feet: float, height: float) -> bool:
	for s: Surface in surfaces:
		if s.right > x - half + EPS and s.left < x + half - EPS and _in_band(s, feet, height):
			return true
	return false


static func _in_band(s: Surface, feet: float, height: float) -> bool:
	return s.top > feet + EPS and s.top - s.thickness < feet + height - EPS * 0.5
