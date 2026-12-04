extends Node3D
## Spawns the later 라면 of a stretch of the kitchen at random (RamenSpawnDef holds every number). One spawner is
## built per life (the section builder makes a new one each time the section starts over), with the run's seed
## and the life's number, so the same seed and life always roll the same, and every life rolls anew.
##
## The cycle, counting only while he is on the lane it is for:
##   INTERVAL (a random wait)  ->  WAITING (a random trigger: timer / zone / grab_end; a trigger that does not come
##   falls back to a timer)  ->  TELEGRAPH (a random source gets its one-second warning)  ->  the 라면 comes out.
## A spawn waits for a free place (at most `max_alive` alive) and stops after the life's total. Sources are
## anything with the source interface (hot containers, a worker's chopsticks): source_kind(), source_id(),
## can_source(), begin_telegraph(s), end_telegraph(), emerge_point(), and for a container emerge_target().
## `step()` is the whole clock; tests drive it without a scene and may replace `spawn_callable`.

signal telegraph_started(source: Node, kind: String, trigger: String)
signal ramen_spawned(ramen: Node3D, source: Node, kind: String, trigger: String)

enum Phase { INTERVAL, WAITING, TELEGRAPH, DONE }

const RamenSpawnDefScript := preload("res://enemies/ramen_spawn_def.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")

@export var def: RamenSpawnDefScript

## What this stream of random numbers is made from.
var run_seed: int = 0
var life: int = 0
var stream_key: String = "ramen_spawn"
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var phase: Phase = Phase.INTERVAL
var timer: float = 0.0
## How many this life will have, and how many have come.
var total_planned: int = 0
var spawned_total: int = 0
var trigger: String = ""
var trigger_wait: float = 0.0
var trigger_fell_back: bool = false
## What the rolls gave, in order (tests check every one against its range).
var rolled_intervals: Array[float] = []
## One entry per telegraph and per spawn: {"event", "time", "kind", "source", "trigger"}.
var history: Array[Dictionary] = []
var elapsed: float = 0.0
## Where a spawn is made: (source, {"kind","trigger"}) -> the new 라면 (or null). The section builder sets this.
var spawn_callable: Callable = Callable()

var _sources: Array[Node] = []
var _zones: Array[Vector2] = []
var _lane: Vector2 = Vector2(-INF, INF)
## Places (x) on the lane that neither he nor a 라면 walks past (a side worker): a spawn uses a source on his side of
## them, and a 라면 left on the other side does not hold one of the places.
var _barriers: Array[float] = []
var _player_x: float = 0.0
var _inside_zone: int = -1
var _zone_entered: bool = false
var _grab_ended: bool = false
var _telegraph_source: Node = null
var _telegraph_kind: String = ""
var _alive: Array[Node3D] = []
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null


## Seeds the stream and rolls the life's total. Call once, before the first step.
func configure(p_def: RamenSpawnDefScript, p_seed: int, p_life: int) -> void:
	def = p_def
	run_seed = p_seed
	life = p_life
	rng.seed = SpawnPickScript.mix(run_seed, stream_key, life)
	total_planned = rng.randi_range(mini(def.total_min, def.total_max), maxi(def.total_min, def.total_max))
	spawned_total = 0
	elapsed = 0.0
	history.clear()
	rolled_intervals.clear()
	_roll_interval()


## The sources it may pick from (nodes with the source interface), the zones (x ranges) and the lane (an x range).
func bind(p_sources: Array[Node], p_zones: Array[Vector2], p_lane: Vector2, p_barriers: Array[float] = []) -> void:
	_barriers = p_barriers
	_sources = p_sources
	_zones = p_zones
	_lane = p_lane


func sources() -> Array[Node]:
	return _sources


func _roll_interval() -> void:
	timer = rng.randf_range(def.interval_min_s, maxf(def.interval_max_s, def.interval_min_s))
	rolled_intervals.append(timer)
	phase = Phase.INTERVAL


# --- Events from the outside ----------------------------------------------------------------------------

## A worker's chopsticks let go of him (any way).
func notify_grab_ended() -> void:
	_grab_ended = true


## He is at this x (on the lane or not): crossing into a zone is the "zone" trigger.
func notify_player_x(x: float) -> void:
	var now: int = -1
	for i: int in _zones.size():
		if x >= _zones[i].x and x <= _zones[i].y:
			now = i
			break
	if now != -1 and now != _inside_zone:
		_zone_entered = true
	_inside_zone = now


func on_lane(x: float) -> bool:
	return x >= _lane.x and x <= _lane.y


# --- The clock --------------------------------------------------------------------------------------------

func _ready() -> void:
	add_to_group("ramen_spawners")


func _physics_process(delta: float) -> void:
	var player: Node3D = target_player if target_player != null and is_instance_valid(target_player) \
		else get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	step(delta, player.global_position.x)


## One tick, with him at world x. Nothing counts while he is off the lane.
func step(delta: float, player_x: float) -> void:
	if def == null or phase == Phase.DONE:
		return
	if not on_lane(player_x):
		_inside_zone = -1 # coming back in is entering again
		return
	_player_x = player_x
	notify_player_x(player_x)
	elapsed += delta
	match phase:
		Phase.INTERVAL:
			timer -= delta
			if timer > 0.0:
				return
			if spawned_total >= total_planned:
				phase = Phase.DONE
				return
			trigger = pick_weighted(def.trigger_weights)
			trigger_wait = 0.0
			trigger_fell_back = false
			_zone_entered = false # only what happens from now on releases it
			_grab_ended = false
			phase = Phase.WAITING
		Phase.WAITING:
			trigger_wait += delta
			if not _released():
				return
			if alive_count() >= def.max_alive:
				return # it waits for a free place
			_begin_telegraph()
		Phase.TELEGRAPH:
			timer -= delta
			if timer <= 0.0:
				_spawn()


func _released() -> bool:
	match trigger:
		"zone":
			if _zone_entered:
				return true
		"grab_end":
			if _grab_ended:
				return true
		_:
			return true # "timer" (and anything unknown) releases at once
	if trigger_wait >= def.trigger_fallback_s:
		trigger_fell_back = true
		return true
	return false


func alive_count() -> int:
	var count: int = 0
	for i: int in range(_alive.size() - 1, -1, -1):
		var ramen: Node3D = _alive[i]
		if not is_instance_valid(ramen) or not bool(ramen.get("alive")):
			_alive.remove_at(i)
		elif _barriers.is_empty() or same_side(ramen.position.x):
			count += 1
	return count


## Is x on the same side of every barrier as he is?
func same_side(x: float) -> bool:
	for barrier: float in _barriers:
		if (x < barrier) != (_player_x < barrier):
			return false
	return true


## A random pick among `weights` (key -> weight), in key order so the same stream picks the same key.
func pick_weighted(weights: Dictionary) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var sum: float = 0.0
	for key: Variant in keys:
		sum += maxf(float(weights[key]), 0.0)
	if sum <= 0.0:
		return String(keys[0]) if not keys.is_empty() else ""
	var roll: float = rng.randf() * sum
	for key: Variant in keys:
		roll -= maxf(float(weights[key]), 0.0)
		if roll < 0.0:
			return String(key)
	return String(keys[-1])


## The sources of a kind that can be used now, in the order they were bound.
func available_of(kind: String) -> Array[Node]:
	var out: Array[Node] = []
	for source: Node in _sources:
		if is_instance_valid(source) and String(source.call("source_kind")) == kind and bool(source.call("can_source")) \
				and (_barriers.is_empty() or not source is Node3D or same_side((source as Node3D).position.x)):
			out.append(source)
	return out


func _begin_telegraph() -> void:
	var kind: String = pick_weighted(def.source_weights)
	var options: Array[Node] = available_of(kind)
	if options.is_empty():
		# None of that kind can be used now: the weighted pick goes on with the others that can, in key order.
		var rest: Dictionary = def.source_weights.duplicate()
		rest.erase(kind)
		while options.is_empty() and not rest.is_empty():
			kind = pick_weighted(rest)
			options = available_of(kind)
			rest.erase(kind)
		if options.is_empty():
			return # nothing can be used yet: try again next tick
	var source: Node = options[rng.randi_range(0, options.size() - 1)]
	_telegraph_source = source
	_telegraph_kind = kind
	phase = Phase.TELEGRAPH
	timer = def.telegraph_s
	source.call("begin_telegraph", def.telegraph_s)
	history.append({"event": "telegraph", "time": elapsed, "kind": kind, "source": String(source.call("source_id")), "trigger": trigger,
		"fell_back": trigger_fell_back})
	telegraph_started.emit(source, kind, trigger)


func _spawn() -> void:
	var source: Node = _telegraph_source
	var kind: String = _telegraph_kind
	_telegraph_source = null
	if is_instance_valid(source):
		source.call("end_telegraph")
	var ramen: Node3D = null
	if spawn_callable.is_valid():
		ramen = spawn_callable.call(source, {"kind": kind, "trigger": trigger}) as Node3D
	spawned_total += 1
	if ramen != null:
		_alive.append(ramen)
	history.append({"event": "spawn", "time": elapsed, "kind": kind, "source": String(source.call("source_id")) if is_instance_valid(source) else "",
		"trigger": trigger, "fell_back": trigger_fell_back})
	ramen_spawned.emit(ramen, source, kind, trigger)
	if spawned_total >= total_planned:
		phase = Phase.DONE
	else:
		_roll_interval()


## Spawns that have happened this life.
func spawn_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in history:
		if entry["event"] == "spawn":
			out.append(entry)
	return out


# --- In a section (called by maps/layout/section_builder.gd after it has put the section out) -----------------

var _builder: Node = null
var _section_id: String = ""


## Seeds the rolls with the run's seed and this life's number, and binds the section's sources, the table zones and the
## lane (all from the def's platform ids).
func bind_section(builder: Node, section_id: String, p_life: int) -> void:
	_builder = builder
	_section_id = section_id
	configure(def, int(builder.call("run_seed")), p_life)
	var zones: Array[Vector2] = []
	for id: String in def.zone_platform_ids:
		var table: Object = builder.call("platform", id)
		if table != null:
			zones.append(Vector2(float(table.get("left")), float(table.get("right"))))
	var lane: Vector2 = Vector2(-INF, INF)
	var floor_plat: Object = builder.call("platform", def.lane_platform_id)
	if floor_plat != null:
		lane = Vector2(float(floor_plat.get("left")), float(floor_plat.get("right")))
	var sources: Array[Node] = builder.call("section_sources", section_id)
	var barriers: Array[float] = []
	barriers.assign(builder.call("crossing_barriers", section_id))
	bind(sources, zones, lane, barriers)
	for source: Node in sources:
		if source.has_signal("released") and not source.is_connected("released", _on_source_released):
			source.connect("released", _on_source_released)
	spawn_callable = _spawn_from


func _on_source_released(_reason: String) -> void:
	notify_grab_ended()


## Makes the 라면 at a source: out of a container it hops (over the rim) onto the table on the side nearer him; off the
## chopsticks it just drops, alive.
func _spawn_from(source: Node, info: Dictionary) -> Node3D:
	if _builder == null or def.ramen_scene == null or not is_instance_valid(source):
		return null
	var at: Vector3 = source.call("emerge_point")
	var ramen: Node3D = _builder.call("spawn_extra", def.ramen_scene, _section_id, at, "ramen_later")
	if ramen == null:
		return null
	ramen.set("awake", true)
	if String(info.get("kind", "")) == "chopsticks":
		return ramen
	var player: Node3D = target_player if target_player != null and is_instance_valid(target_player) \
		else get_tree().get_first_node_in_group("player") as Node3D
	var toward: float = 1.0
	if player != null:
		toward = signf(player.global_position.x - at.x)
		if toward == 0.0:
			toward = 1.0
	var width: float = float(ramen.call("body_size").x)
	var table_left: float = float(source.get_meta("table_left", -INF))
	var table_right: float = float(source.get_meta("table_right", INF))
	var target: Vector3 = source.call("emerge_target", toward, width)
	if target.x - width * 0.5 < table_left or target.x + width * 0.5 > table_right:
		target = source.call("emerge_target", -toward, width) # no room on that side: the other
	ramen.call("emerge_to", target, float(source.call("hop_clearance_m")))
	return ramen
