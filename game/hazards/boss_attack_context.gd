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
