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


## The top of the highest surface under x that is not higher than `feet_y` (+ a small step), or the counter's top.
func surface_at(x: float, feet_y: float) -> float:
	var best: float = -INF
	for surface: Object in surfaces:
		if x < float(surface.get("left")) or x > float(surface.get("right")):
			continue
		var top: float = float(surface.get("top"))
		if top <= feet_y + 0.4 and top > best:
			best = top
	return best if best > -INF else float(counter.get("top"))


## The top the waves run on at x: the counter's, or the range's.
func floor_at(x: float) -> float:
	return float(stove.get("top")) if x >= float(stove.get("left")) else float(counter.get("top"))


func half_width(body: Node3D) -> float:
	return float(body.get("body_half_height")) # (the capsule's radius: the same number)


func half_height(body: Node3D) -> float:
	return float(body.get("body_half_height"))
