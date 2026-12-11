extends Node
## The clock of the K4 fryer's 튀김 (FryerSpawnDef holds every number). One is built per life (the fryer is a spawn of its
## section, built anew each life) with the run's seed and the life's number: the same seed and life always roll the same,
## and every life rolls anew.
##
##   INTERVAL (a random wait, counted only while `active`)  ->  at the cap it waits for a place  ->  TELEGRAPH (a bubble
##   cluster at a random spot of a random vat, telegraph_s)  ->  SPAWN (a weighted pick, a random landing spot)  ->  INTERVAL
##
## It only decides: the fryer (hazards/fryer.gd) shows the bubbles and makes the 튀김 from the signals. `step()` is the
## whole clock; tests drive it without a scene.

signal telegraph_started(vat_index: int, x: float)
signal spawn_due(def_id: String, vat_index: int, x: float, land_x: float)

enum Phase { INTERVAL, WAITING, TELEGRAPH }

const SpawnDefScript := preload("res://hazards/fryer_spawn_def.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")

const STREAM_KEY: String = "fryer_spawn"

var def: SpawnDefScript
var run_seed: int = 0
var life: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var phase: Phase = Phase.INTERVAL
var timer: float = 0.0
## false: the clock stands still (set_enabled).
var enabled: bool = true
## Seconds the clock has run (only while active).
var elapsed: float = 0.0
## What the rolls gave, in order (tests check them against the ranges).
var rolled_intervals: Array[float] = []
## One entry per telegraph and per spawn: {"event", "time", "vat", "x", "kind", "land_x"}.
var history: Array[Dictionary] = []
var spawned_total: int = 0

## The vats (world x ranges) and the landing ranges (world x ranges).
var _vats: Array[Vector2] = []
var _landings: Array[Vector2] = []
var _m_per_cm: float = 0.1745
var _vat: int = -1
var _x: float = 0.0


## Seeds the stream for this run and life, and rolls the first wait. `vats` and `landings` are world x ranges.
func configure(p_def: SpawnDefScript, p_seed: int, p_life: int, vats: Array[Vector2], landings: Array[Vector2], m_per_cm: float) -> void:
	def = p_def
	run_seed = p_seed
	life = p_life
	_vats = vats
	_landings = landings
	_m_per_cm = m_per_cm
	rng.seed = SpawnPickScript.mix(run_seed, STREAM_KEY, life)
	elapsed = 0.0
	spawned_total = 0
	history.clear()
	rolled_intervals.clear()
	_roll_interval()


func set_enabled(on: bool) -> void:
	enabled = on


func _roll_interval() -> void:
	timer = rng.randf_range(def.interval_min_s, maxf(def.interval_max_s, def.interval_min_s))
	rolled_intervals.append(timer)
	phase = Phase.INTERVAL


## One tick. `active`: he is near enough for the clock to run. `alive`: fryer 튀김 alive now.
func step(delta: float, active: bool, alive: int) -> void:
	if def == null or not enabled or not active or _vats.is_empty():
		return
	elapsed += delta
	match phase:
		Phase.INTERVAL:
			timer -= delta
			if timer <= 0.0:
				phase = Phase.WAITING
				_try_telegraph(alive)
		Phase.WAITING:
			_try_telegraph(alive)
		Phase.TELEGRAPH:
			timer -= delta
			if timer <= 0.0:
				_spawn()


func _try_telegraph(alive: int) -> void:
	if alive >= def.max_alive:
		return # it waits for a place
	_vat = rng.randi_range(0, _vats.size() - 1)
	var span: Vector2 = _vats[_vat]
	var margin: float = def.wall_margin_cm * _m_per_cm
	_x = rng.randf_range(span.x + margin, maxf(span.y - margin, span.x + margin))
	phase = Phase.TELEGRAPH
	timer = def.telegraph_s
	history.append({"event": "telegraph", "time": elapsed, "vat": _vat, "x": _x, "kind": "", "land_x": 0.0})
	telegraph_started.emit(_vat, _x)


func _spawn() -> void:
	var kind: String = pick_weighted(def.weights)
	var land_x: float = pick_landing()
	spawned_total += 1
	history.append({"event": "spawn", "time": elapsed, "vat": _vat, "x": _x, "kind": kind, "land_x": land_x})
	spawn_due.emit(kind, _vat, _x, land_x)
	_roll_interval()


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


## A random landing x: a range picked with a weight equal to its length, then a spot in it.
func pick_landing() -> float:
	if _landings.is_empty():
		return 0.0
	var sum: float = 0.0
	for r: Vector2 in _landings:
		sum += maxf(r.y - r.x, 0.0)
	var roll: float = rng.randf() * sum
	for r: Vector2 in _landings:
		var length: float = maxf(r.y - r.x, 0.0)
		if roll < length:
			return r.x + roll
		roll -= length
	return _landings[-1].y


## Spawns that have happened this life.
func spawn_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in history:
		if entry["event"] == "spawn":
			out.append(entry)
	return out
