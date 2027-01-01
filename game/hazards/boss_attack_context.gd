extends RefCounted
## What an attack runner may ask of the arena (task 3d-2a): the boss, the cooking, the places in the arena, him, and the one way to hurt him (once per attack: the scheduler's rule).

const ArenaDefScript := preload("res://hazards/arena_def.gd")
const BossScript := preload("res://hazards/boss_stand_in.gd")
const DefScript := preload("res://hazards/boss_stand_in_def.gd")

var arena: ArenaDefScript
var boss_def: DefScript
var boss: BossScript
## The arena_cooking.gd node (its agitation is the sauce's bubbling).
var cooking: Object = null
var wall_l: Object = null
var wall_r: Object = null
var cabinet_l: Object = null
var cabinet_r: Object = null
var stove: Object = null
var counter: Object = null
## Every platform of the fight level (the surfaces he stands on).
var surfaces: Array[Object] = []
var m: float = 0.1745
var depth: float = 0.0
## Callables: the player (Node3D or null), and "hurt him": (half_hearts: int, source_x: float) -> bool.
var player_fn: Callable = Callable()
var hurt_fn: Callable = Callable()
## Task 3d-2b: the shelf's first step (the 떡 spit never lands from there on), the pool of spat 떡 (boss_spat.gd, null when there is none) and a callable that gives the lid (a Node3D, or null).
var step_one: Object = null
var spat: Object = null
var lid_fn: Callable = Callable()
## Task 3d-5b: the way into the boss (boss_inside.gd; the cheese grab pulls him in by it).
var inside: Object = null
## Task 3d-5c: the cheese sheets and the cheese that sticks to him (boss_cheese_sheets.gd, null when there is none): the curtain pours its sheets into it, the blanket sticks him through it.
var sheets: Object = null


func player() -> Node3D:
	return player_fn.call() as Node3D if player_fn.is_valid() else null


## True when the hit landed (false: he is invulnerable, dead, or this attack has hurt him already).
func hurt(half_hearts: int, source_x: float) -> bool:
	return bool(hurt_fn.call(half_hearts, source_x)) if hurt_fn.is_valid() else false


## How far x is from the pan's outer walls (0 anywhere over the pan's span), either side.
func reach_distance(x: float) -> float:
	var left: float = float(wall_l.get("left"))
	var right: float = float(wall_r.get("right"))
	return maxf(maxf(left - x, x - right), 0.0)


## The lid on the counter (null when it is not there).
func lid() -> Node3D:
	return lid_fn.call() as Node3D if lid_fn.is_valid() else null


## The lid's span and top as (left, right, top), or INF in x when it is not a solid surface (still the pan's cover, or not there).
func lid_span() -> Vector3:
	var node: Node3D = lid()
	if node == null or not is_instance_valid(node) or not node.has_method("is_solid") or not bool(node.call("is_solid")):
		return Vector3(INF, INF, INF)
	var size: Vector3 = node.get("size_m")
	return Vector3(node.global_position.x - size.x * 0.5, node.global_position.x + size.x * 0.5, node.global_position.y + size.y)


## The top of the highest surface under x that is not higher than `feet_y` (+ a small step), or the counter's top. The solid lid is a surface too.
func surface_at(x: float, feet_y: float) -> float:
	var best: float = -INF
	var span: Vector3 = lid_span()
	if span.x != INF and x >= span.x and x <= span.y and span.z <= feet_y + 0.4:
		best = span.z
	for surface: Object in surfaces:
		if x < float(surface.get("left")) or x > float(surface.get("right")):
			continue
		var top: float = float(surface.get("top"))
		if top <= feet_y + 0.4 and top > best:
			best = top
	return best if best > -INF else float(counter.get("top"))


## The top a rice cake lands on at x: the lid's where the solid lid is, else the counter's or the range's.
func walk_top(x: float) -> float:
	var span: Vector3 = lid_span()
	if span.x != INF and x >= span.x and x <= span.y:
		return span.z
	return floor_at(x)


## The stretches (left, right) of the counter and the range's top a spat 떡 may land on, `margin` clear of the pan's walls, the shelf's first step and the counter's far end: the counter and the range up to
## the pan, and the range's top from the pan to the shelf's steps. Never the pan, its rims, the steps or the shelf.
func landing_ranges(margin: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var limit: float = float(step_one.get("left")) if step_one != null else float(stove.get("right"))
	out.append(Vector2(float(counter.get("left")) + margin, float(wall_l.get("left")) - margin))
	out.append(Vector2(float(wall_r.get("right")) + margin, limit - margin))
	return out


## The x a 떡 aimed at x lands at: x itself when it is on a landing stretch, else the nearest point of one.
static func landing_x(x: float, ranges: Array[Vector2]) -> float:
	var best: float = x
	var best_d: float = INF
	for r: Vector2 in ranges:
		if r.y < r.x:
			continue
		var c: float = clampf(x, r.x, r.y)
		var d: float = absf(c - x)
		if d < best_d:
			best_d = d
			best = c
	return best


## The top the waves run on at x: the counter's, or the range's.
func floor_at(x: float) -> float:
	return float(stove.get("top")) if x >= float(stove.get("left")) else float(counter.get("top"))


func half_width(body: Node3D) -> float:
	return float(body.get("body_half_height")) # (the capsule's radius: the same number)


func half_height(body: Node3D) -> float:
	return float(body.get("body_half_height"))


# --- Task 3d-3a: sauce on the eyes (blind aim), the puddles and the cup ----------------------------------------

## The boss's sight (boss_sight.gd, null when there is none), the puddle pool (boss_puddles.gd) and a callable that gives the cup's span (x of its left and right edge: Vector2, or Vector2(INF, INF) when it is
## not standing). The seeded draws of the blind aim.
var sight: Object = null
## The fight (boss_fight.gd): the noodles hang limp when it says so (task 3d-3a).
var fight: Object = null
var puddles: Object = null
var cup_span_fn: Callable = Callable()
var aim_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func is_blind() -> bool:
	return sight != null and is_instance_valid(sight) and bool(sight.call("is_blind"))


## The spans of the standing cup and the solid lid (x ranges): nothing aims there.
func blocked_spans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var lid_s: Vector3 = lid_span()
	if lid_s.x != INF:
		out.append(Vector2(lid_s.x, lid_s.y))
	if cup_span_fn.is_valid():
		var cup: Vector2 = cup_span_fn.call()
		if cup.x != INF:
			out.append(cup)
	return out


## Where a blind boss aims when he is at `from_x`: a spot on the fight level (the counter's and the range's top) in the attack's reach (`reach_m` of the pan's outer wall, 0 = no limit), at least
## `blind_min_distance_m` from him, not on the lid or the cup.
func blind_spot(from_x: float, reach_m: float) -> float:
	var ranges: Array[Vector2] = landing_ranges(boss_def.puddle_margin_m)
	if reach_m > 0.0:
		var left: float = float(wall_l.get("left")) - reach_m
		var right: float = float(wall_r.get("right")) + reach_m
		for i: int in ranges.size():
			ranges[i] = Vector2(maxf(ranges[i].x, left), minf(ranges[i].y, right))
	return pick_spot(ranges, blocked_spans(), from_x, boss_def.blind_min_distance_m, aim_rng)


## Of `ranges` (x from, x to) minus `blocked` and minus `min_distance` either side of `from_x`: a spot, drawn evenly over what is left. When nothing is left: the end of a range farthest from `from_x`.
static func pick_spot(ranges: Array[Vector2], blocked: Array[Vector2], from_x: float, min_distance: float, rng: RandomNumberGenerator) -> float:
	var open: Array[Vector2] = []
	for r: Vector2 in ranges:
		if r.y > r.x:
			open.append(r)
	var cuts: Array[Vector2] = blocked.duplicate()
	cuts.append(Vector2(from_x - min_distance - 0.01, from_x + min_distance + 0.01))
	for cut: Vector2 in cuts:
		var next: Array[Vector2] = []
		for r: Vector2 in open:
			if cut.y <= r.x or cut.x >= r.y:
				next.append(r)
				continue
			if cut.x > r.x:
				next.append(Vector2(r.x, cut.x))
			if cut.y < r.y:
				next.append(Vector2(cut.y, r.y))
		open = next
	var total: float = 0.0
	for r: Vector2 in open:
		total += r.y - r.x
	if total <= 0.001:
		var best: float = from_x
		var best_d: float = -1.0
		for r: Vector2 in ranges:
			for edge: float in [r.x, r.y]:
				if absf(edge - from_x) > best_d:
					best_d = absf(edge - from_x)
					best = edge
		return best
	var roll: float = rng.randf() * total
	for r: Vector2 in open:
		roll -= r.y - r.x
		if roll <= 0.0:
			return r.y + roll
	var last: Vector2 = open[open.size() - 1]
	return lerpf(last.x, last.y, rng.randf())
