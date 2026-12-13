extends Node3D
## The oil spatter of the K4 fryer (FryerSpatterDef holds every number). Droplets fly out of a vat's oil on arcs, from two sources:
##   EVENT    `burst()`: the fryer calls it when something goes into the oil (a 튀김 comes out, a 튀김 or he falls or is dropped in),
##            and this node itself when a basket starts to sink. A per-vat cooldown keeps overlapping triggers from making a storm.
##   AMBIENT  each vat pops on its own every few seconds: a small bubble (the telegraph), then a droplet or two. Seeded per run and
##            life like the spawner (hazards/fryer_spawner.gd): the fryer is built anew each life, so everything here goes with it.
## A droplet is a ballistic arc in the lane (it does no harm in flight). Where it lands it leaves a SPOT, only on an allowed
## surface: the rims, a basket in its up phase (the spot rides with the basket and is gone when it starts to sink) and the floor
## near the fryer. On any other surface (the oil, a rim's side, the shelf, the skimmer, other platforms, the far floor) it vanishes.
## A spot hurts like the K3 grate (HeatClock, ½ heart a second, one clock: spots never add up), but the first tick waits `grace_s`
## when the spot formed under him. Spots cool and fade; at the cap the oldest fades first. `hot_at` is for 라면 (they avoid it).
## The node stays at the world origin; every place here is a world coordinate. `step()` is the whole clock; tests drive it without
## a scene.

signal burst_made(vat_index: int, source: String, count: int)
signal droplet_landed(kind: String, at: Vector3)
signal spot_formed(kind: String, at: Vector3)
signal burned(half_hearts: int)

const SpatterDefScript := preload("res://hazards/fryer_spatter_def.gd")
const VatScript := preload("res://hazards/fryer_vat.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")
const BasketDefScript := preload("res://hazards/fryer_basket_def.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const ShapesScript := preload("res://hazards/gray_shapes.gd")

const AMBIENT_KEY: String = "fryer_spatter_ambient"
const EVENT_KEY: String = "fryer_spatter_event"
## Where a droplet or a spot may land (the others vanish).
const ALLOWED: Array[String] = ["rim", "basket", "floor"]
## A spot's picture sits this far over its surface.
const SPOT_LIFT_M: float = 0.02

var def: SpatterDefScript
var m_per_cm: float = 0.1745
var run_seed: int = 1
var life: int = 1
var enabled: bool = true
## The places (world): the vats, the baskets, each rim's x range, the rim top, the floor, the fryer's ends.
var vats: Array[VatScript] = []
var baskets: Array[BasketScript] = []
var rims: Array[Vector2] = []
var rim_y: float = 0.0
var floor_y: float = 0.0
var left_x: float = 0.0
var right_x: float = 0.0
## Solid platforms near the fryer that are not its rims (the shelf, the boxes): {"left", "right", "top", "bottom"}. Set by the fryer.
var blocks: Array[Dictionary] = []
## Returns the skimmer (its head is a surface), or null. Set by the fryer.
var skimmer_fn: Callable = Callable()
## Two streams, seeded per run and life: the ambient timeline does not depend on what he does.
var rng_ambient: RandomNumberGenerator = RandomNumberGenerator.new()
var rng_event: RandomNumberGenerator = RandomNumberGenerator.new()
## He and the heat of the spots.
var spot_clock: HeatClockScript = HeatClockScript.new()
## Counters and records for tests.
var bursts: int = 0
var blocked_bursts: int = 0
var pops: int = 0
var droplets_made: int = 0
var spots_made: int = 0
var burns: int = 0
var landed: Dictionary = {}
## One entry per burst: {"source", "vat", "x", "count", "time"}; per telegraph and pop: {"event", "vat", "x", "time"}.
var history: Array[Dictionary] = []
var elapsed: float = 0.0
## Tests: keep how long each droplet was in the air and what it met.
var record_flights: bool = false
var flight_log: Array[Dictionary] = []

## The droplets in the air: {"x0","y0","vx","vy","t","node","air" (the time it was aimed to take),"far" (aimed at the floor)}.
var _droplets: Array[Dictionary] = []
## The spots: {"x","y","kind","age","life","evicted","basket","dx","node","mat"}.
var _spots: Array[Dictionary] = []
var _cool: Array[float] = []
var _next_pop: Array[float] = []
var _telegraph: Array[float] = []
var _pop_x: Array[float] = []
var _bubbles: Array[Node3D] = []
var _sink_seen: Array[bool] = []
var _grace: bool = false
var _player: Node3D = null
var _drop_mesh: SphereMesh
var _drop_mat: StandardMaterial3D
var _spot_mesh: SphereMesh
var _built: bool = false


func setup(p_def: SpatterDefScript, p_m_per_cm: float, p_vats: Array[VatScript], p_baskets: Array[BasketScript], p_rims: Array[Vector2],
		p_rim_y: float, p_floor_y: float, p_seed: int, p_life: int) -> void:
	def = p_def
	m_per_cm = p_m_per_cm
	vats = p_vats
	baskets = p_baskets
	rims = p_rims
	rim_y = p_rim_y
	floor_y = p_floor_y
	left_x = rims[0].x
	right_x = rims[-1].y
	run_seed = p_seed
	life = p_life
	name = "Spatter"
	add_to_group("fryer_spatter")
	rng_ambient.seed = SpawnPickScript.mix(run_seed, AMBIENT_KEY, life)
	rng_event.seed = SpawnPickScript.mix(run_seed, EVENT_KEY, life)
	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.5
	_drop_mesh.height = 1.0
	_drop_mat = ShapesScript.glow_material(def.color, true)
	_spot_mesh = SphereMesh.new()
	_spot_mesh.radius = 1.0
	_spot_mesh.height = 2.0
	for i: int in vats.size():
		_cool.append(0.0)
		_telegraph.append(-1.0)
		_pop_x.append(0.0)
		_next_pop.append(_roll_pop())
		_sink_seen.append(i < baskets.size() and baskets[i].phase() == BasketDefScript.Phase.SINK)
		_bubbles.append(_build_bubbles(i))
	_built = true


func _roll_pop() -> float:
	return rng_ambient.randf_range(def.ambient_interval_min_s, maxf(def.ambient_interval_max_s, def.ambient_interval_min_s))


func _cm(cm: float) -> float:
	return cm * m_per_cm


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		spot_clock.reset()


## The small bubbles that telegraph a pop: three beads at the oil's surface, hidden until a pop is coming.
func _build_bubbles(index: int) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = "PopBubbles%d" % index
	holder.visible = false
	add_child(holder)
	var mat: StandardMaterial3D = ShapesScript.glow_material(Color(1.0, 0.86, 0.45, 0.9), true)
	for k: int in 3:
		var bead: MeshInstance3D = SetScript.add_mesh(holder, "Bubble%d" % k, _drop_mesh, Color.WHITE, Vector3((float(k) - 1.0) * _cm(0.9), 0.0, 0.0))
		bead.scale = Vector3.ONE * _cm(0.9 - 0.2 * float(k % 2))
		bead.material_override = mat
	return holder


# --- Clearing ------------------------------------------------------------------------------------------

## Every droplet and spot gone, the bubbles off, the clocks at their start (a death rebuilds the fryer, so this is for tests).
func clear() -> void:
	for d: Dictionary in _droplets:
		_free_node(d["node"])
	_droplets.clear()
	for s: Dictionary in _spots:
		_free_node(s["node"])
	_spots.clear()
	spot_clock.reset()
	_grace = false
	for i: int in _telegraph.size():
		_telegraph[i] = -1.0
		_bubbles[i].visible = false
		_cool[i] = 0.0


func _free_node(node: Variant) -> void:
	var n: Node = node as Node
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()


# --- Where things are ------------------------------------------------------------------------------------

func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func droplets_in_air() -> int:
	return _droplets.size()


## The spots that are there and hot (not the one being pushed out by the cap).
func live_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in _spots:
		if not bool(s["evicted"]):
			out.append(s)
	return out


func all_spots() -> Array[Dictionary]:
	return _spots


func vat_cooling(index: int) -> float:
	return _cool[index] if index >= 0 and index < _cool.size() else 0.0


func bubble_shown(index: int) -> bool:
	return index >= 0 and index < _bubbles.size() and _bubbles[index].visible


## How far into its life a spot is, 0 (just formed) to 1 (gone).
func fade_of(spot: Dictionary) -> float:
	return clampf(float(spot["age"]) / maxf(float(spot["life"]), 0.001), 0.0, 1.0)


func _skimmer() -> Object:
	if skimmer_fn.is_valid():
		return skimmer_fn.call() as Object
	return null


## Every surface a droplet can meet, as {"kind", "left", "right", "y", "basket"}: the highest one under a droplet is where it lands.
func surfaces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rim: Vector2 in rims:
		out.append({"kind": "rim", "left": rim.x, "right": rim.y, "y": rim_y, "basket": null})
	for basket: BasketScript in baskets:
		if basket.standable():
			out.append({"kind": "basket", "left": basket.left_x(), "right": basket.right_x(), "y": basket.floor_top(), "basket": basket})
	for vat: VatScript in vats:
		out.append({"kind": "oil", "left": vat.left_x, "right": vat.right_x, "y": vat.oil_y, "basket": null})
	var skim: Object = _skimmer()
	if skim != null and bool(skim.call("in_lane")):
		out.append({"kind": "skimmer", "left": float(skim.call("left_x")), "right": float(skim.call("right_x")), "y": (skim.get("head_top") as Vector3).y, "basket": null})
	for block: Dictionary in blocks:
		out.append({"kind": "block", "left": block["left"], "right": block["right"], "y": block["top"], "basket": null})
	var reach: float = _cm(def.floor_range_cm)
	out.append({"kind": "floor", "left": left_x - reach, "right": left_x, "y": floor_y, "basket": null})
	out.append({"kind": "floor", "left": right_x, "right": right_x + reach, "y": floor_y, "basket": null})
	out.append({"kind": "ground", "left": -1.0e9, "right": 1.0e9, "y": floor_y, "basket": null})
	return out


## The highest surface at x (a droplet aimed there lands on it); {} when there is none.
func surface_at(x: float) -> Dictionary:
	var best: Dictionary = {}
	for s: Dictionary in surfaces():
		if x >= float(s["left"]) and x <= float(s["right"]) and (best.is_empty() or float(s["y"]) > float(best["y"])):
			best = s
	return best


## What a droplet that lands at x would make: "rim", "basket" or "floor" (a spot) or the name of what swallows it.
func landing_kind(x: float) -> String:
	var s: Dictionary = surface_at(x)
	return String(s["kind"]) if not s.is_empty() else "ground"


# --- Bursts -----------------------------------------------------------------------------------------------

## An event burst out of vat `vat_index` at x (clamped into the vat). Returns the droplets made: 0 when that vat is cooling.
func burst(vat_index: int, x: float, source: String) -> int:
	return _burst(vat_index, x, source, rng_event, def.droplets_min, def.droplets_max)


func _burst(vat_index: int, x: float, source: String, rng: RandomNumberGenerator, count_min: int, count_max: int) -> int:
	if not _built or not enabled or vat_index < 0 or vat_index >= vats.size():
		return 0
	if _cool[vat_index] > 0.0:
		blocked_bursts += 1
		return 0
	_cool[vat_index] = def.cooldown_s
	var vat: VatScript = vats[vat_index]
	var at: float = clampf(x, vat.left_x, vat.right_x)
	var count: int = rng.randi_range(count_min, maxi(count_max, count_min))
	for i: int in count:
		_launch(vat, at, rng)
	bursts += 1
	history.append({"source": source, "vat": vat_index, "x": at, "count": count, "time": elapsed})
	burst_made.emit(vat_index, source, count)
	return count


## One droplet from the oil of `vat` at x0 toward a spot up to reach_cm to either side, in 0.4 to 0.8 s. A droplet aimed at the
## floor has the rims and the vat's walls to clear first and 14 m to fall, so it takes what that takes (about a second).
func _launch(vat: VatScript, x0: float, rng: RandomNumberGenerator) -> void:
	var y0: float = vat.oil_y
	var target: float = x0 + rng.randf_range(-_cm(def.reach_cm), _cm(def.reach_cm))
	var air: float = rng.randf_range(def.air_min_s, maxf(def.air_max_s, def.air_min_s))
	var goal: Dictionary = surface_at(target)
	var land_y: float = float(goal["y"])
	var g: float = def.gravity_mps2
	var vy: float = (land_y - y0 + 0.5 * g * air * air) / air
	var plan: Dictionary = {"vx": (target - x0) / air, "vy": vy, "air": air, "far": false}
	if vy < def.min_up_mps or String(goal["kind"]) == "floor":
		plan = _plan_far(x0, y0, target, land_y)
	var node: MeshInstance3D = SetScript.add_mesh(self, "Droplet", _drop_mesh, Color.WHITE, Vector3(x0, y0, 0.0))
	node.material_override = _drop_mat
	node.scale = Vector3.ONE * def.droplet_size_m(m_per_cm)
	_droplets.append({"x0": x0, "y0": y0, "vx": plan["vx"], "vy": plan["vy"], "t": 0.0, "node": node, "air": plan["air"], "far": plan["far"]})
	droplets_made += 1


## An arc to a target far below: the slowest launch (upward speed) whose path gets over the rims and down to the floor, in the fall's time.
func _plan_far(x0: float, y0: float, target: float, land_y: float) -> Dictionary:
	var g: float = def.gravity_mps2
	var plan: Dictionary = {}
	for k: int in 14:
		var vy: float = def.min_up_mps + 2.0 * float(k)
		var air: float = (vy + sqrt(maxf(vy * vy + 2.0 * g * (y0 - land_y), 0.0))) / g
		plan = {"vx": (target - x0) / air, "vy": vy, "air": air, "far": true}
		if _dry_run(x0, y0, plan) in ["floor", "ground"]:
			break
	return plan


## Where a droplet with this plan would end up (the kind of what it meets first), without making it.
func _dry_run(x0: float, y0: float, plan: Dictionary) -> String:
	var d: Dictionary = {"x0": x0, "y0": y0, "vx": plan["vx"], "vy": plan["vy"]}
	var step: float = 1.0 / 60.0
	var t: float = 0.0
	while t < float(plan["air"]) + 0.2:
		var hit: Dictionary = _meet(_at(d, t, def.gravity_mps2), _at(d, t + step, def.gravity_mps2))
		if not hit.is_empty():
			return String(hit["kind"])
		t += step
	return ""


static func _at(d: Dictionary, t: float, g: float) -> Vector3:
	return Vector3(float(d["x0"]) + float(d["vx"]) * t, float(d["y0"]) + float(d["vy"]) * t - 0.5 * g * t * t, 0.0)


# --- One tick ---------------------------------------------------------------------------------------------

## `player`: him (or null); `active`: he is near enough for the ambient clock to run.
func step(delta: float, player: Node3D, active: bool) -> void:
	if not _built or not enabled:
		return
	_player = player if player != null and is_instance_valid(player) else null
	elapsed += delta
	for i: int in _cool.size():
		_cool[i] = maxf(_cool[i] - delta, 0.0)
	_step_sinks()
	if active:
		_step_ambient(delta)
	_step_droplets(delta)
	_step_spots(delta)
	_step_burn(delta)


## A basket that starts to sink splashes its vat.
func _step_sinks() -> void:
	for i: int in mini(baskets.size(), _sink_seen.size()):
		var sinking: bool = baskets[i].phase() == BasketDefScript.Phase.SINK
		if sinking and not _sink_seen[i]:
			burst(i, baskets[i].center_x, "sink")
		_sink_seen[i] = sinking


func _step_ambient(delta: float) -> void:
	for i: int in vats.size():
		if _telegraph[i] >= 0.0:
			_telegraph[i] -= delta
			if _telegraph[i] < 0.0:
				_bubbles[i].visible = false
				pops += 1
				history.append({"event": "pop", "vat": i, "x": _pop_x[i], "time": elapsed})
				_burst(i, _pop_x[i], "ambient", rng_ambient, def.ambient_droplets_min, def.ambient_droplets_max)
				_next_pop[i] = _roll_pop()
			else:
				_pose_bubbles(i)
			continue
		_next_pop[i] -= delta
		if _next_pop[i] <= 0.0:
			var vat: VatScript = vats[i]
			var margin: float = _cm(def.wall_margin_cm)
			_pop_x[i] = rng_ambient.randf_range(vat.left_x + margin, maxf(vat.right_x - margin, vat.left_x + margin))
			_telegraph[i] = def.bubble_s
			history.append({"event": "telegraph", "vat": i, "x": _pop_x[i], "time": elapsed})
			_bubbles[i].visible = true
			_pose_bubbles(i)


func _pose_bubbles(i: int) -> void:
	var left: float = maxf(_telegraph[i], 0.0)
	var rise: float = absf(sin((def.bubble_s - left) * 30.0)) * _cm(0.5)
	_bubbles[i].position = Vector3(_pop_x[i], vats[i].oil_y + rise, 0.0)


## Moves every droplet along its arc; one that meets a surface lands (a spot) or vanishes.
func _step_droplets(delta: float) -> void:
	var g: float = def.gravity_mps2
	for i: int in range(_droplets.size() - 1, -1, -1):
		var d: Dictionary = _droplets[i]
		var from: Vector3 = _at(d, float(d["t"]), g)
		d["t"] = float(d["t"]) + delta
		var to: Vector3 = _at(d, float(d["t"]), g)
		var hit: Dictionary = _meet(from, to)
		if hit.is_empty() and float(d["t"]) < def.max_flight_s:
			(d["node"] as Node3D).position = to
			continue
		_droplets.remove_at(i)
		_free_node(d["node"])
		if record_flights:
			flight_log.append({"kind": String(hit.get("kind", "far")), "t": float(d["t"]), "air": float(d["air"]), "far": bool(d["far"])})
		if hit.is_empty():
			_count_landing("far")
			continue
		_land(hit)


## What a droplet moving from `from` to `to` meets first: {"kind", "x", "y", "basket"} (empty: nothing yet).
func _meet(from: Vector3, to: Vector3) -> Dictionary:
	if to.y < from.y:
		var best: Dictionary = {}
		for s: Dictionary in surfaces():
			var top: float = float(s["y"])
			if from.y < top - 0.0001 or to.y > top:
				continue
			var k: float = (from.y - top) / maxf(from.y - to.y, 0.00001)
			var x: float = lerpf(from.x, to.x, k)
			if x < float(s["left"]) or x > float(s["right"]):
				continue
			if best.is_empty() or top > float(best["y"]):
				best = {"kind": s["kind"], "x": x, "y": top, "basket": s["basket"]}
		if not best.is_empty():
			return best
	# Against a side: into a rim, a block or the oil from beside.
	for rim: Vector2 in rims:
		if to.x >= rim.x and to.x <= rim.y and to.y < rim_y:
			return {"kind": "rim_side", "x": to.x, "y": to.y, "basket": null}
	for block: Dictionary in blocks:
		if to.x >= float(block["left"]) and to.x <= float(block["right"]) and to.y <= float(block["top"]) and to.y >= float(block["bottom"]):
			return {"kind": "block", "x": to.x, "y": to.y, "basket": null}
	for vat: VatScript in vats:
		if to.x >= vat.left_x and to.x <= vat.right_x and to.y < vat.oil_y:
			return {"kind": "oil", "x": to.x, "y": to.y, "basket": null}
	return {}


func _count_landing(kind: String) -> void:
	landed[kind] = int(landed.get(kind, 0)) + 1


func _land(hit: Dictionary) -> void:
	var kind: String = String(hit["kind"])
	_count_landing(kind)
	var x: float = float(hit["x"])
	var y: float = float(hit["y"])
	droplet_landed.emit(kind, Vector3(x, y, 0.0))
	if kind in ALLOWED:
		_add_spot(kind, x, y, hit["basket"] as BasketScript)


# --- The spots --------------------------------------------------------------------------------------------

func _add_spot(kind: String, x: float, y: float, basket: BasketScript) -> void:
	var node: MeshInstance3D = SetScript.add_mesh(self, "Spot", _spot_mesh, Color.WHITE, Vector3(x, y + SPOT_LIFT_M, 0.0))
	var mat: StandardMaterial3D = ShapesScript.glow_material(def.hot_color, true)
	node.material_override = mat
	node.scale = Vector3(def.spot_radius_m(m_per_cm), def.spot_radius_m(m_per_cm) * 0.45, def.spot_radius_m(m_per_cm))
	var spot: Dictionary = {"x": x, "y": y, "kind": kind, "age": 0.0, "life": def.life_s, "evicted": false, "basket": basket,
		"dx": x - (basket.center_x if basket != null else x), "node": node, "mat": mat}
	_spots.append(spot)
	spots_made += 1
	if _player != null and not spot_clock.inside and _stands_on(spot):
		_grace = true # it formed under him: the first tick waits
	# Over the cap, the oldest one fades first.
	var live: Array[Dictionary] = live_spots()
	while live.size() > def.max_live:
		var oldest: Dictionary = live[0]
		for s: Dictionary in live:
			if float(s["age"]) > float(oldest["age"]):
				oldest = s
		oldest["evicted"] = true
		oldest["life"] = float(oldest["age"]) + def.evict_fade_s
		live.erase(oldest)
	spot_formed.emit(kind, Vector3(x, y, 0.0))
	_paint(spot)


func _paint(spot: Dictionary) -> void:
	var u: float = fade_of(spot)
	var mat: StandardMaterial3D = spot["mat"] as StandardMaterial3D
	mat.albedo_color = def.hot_color.lerp(def.cool_color, u)
	var node: Node3D = spot["node"] as Node3D
	var shrink: float = lerpf(1.0, 0.7, u)
	var r: float = def.spot_radius_m(m_per_cm) * shrink
	node.scale = Vector3(r, r * 0.45, r)


func _step_spots(delta: float) -> void:
	for i: int in range(_spots.size() - 1, -1, -1):
		var spot: Dictionary = _spots[i]
		spot["age"] = float(spot["age"]) + delta
		var basket: BasketScript = spot["basket"] as BasketScript
		var gone: bool = float(spot["age"]) >= float(spot["life"])
		if basket != null:
			if not is_instance_valid(basket) or not basket.standable():
				gone = true # it started to sink: the spot goes with it
			else:
				spot["x"] = basket.center_x + float(spot["dx"])
				spot["y"] = basket.floor_top()
				(spot["node"] as Node3D).position = Vector3(float(spot["x"]), float(spot["y"]) + SPOT_LIFT_M, 0.0)
		if gone:
			_spots.remove_at(i)
			_free_node(spot["node"])
			continue
		_paint(spot)


## Is his foot on this spot?
func _stands_on(spot: Dictionary) -> bool:
	if _player == null:
		return false
	var at: Vector3 = _pos(_player)
	var half: Variant = _player.get("body_half_height")
	var feet: float = at.y - (float(half) if half != null else 0.32)
	return absf(at.x - float(spot["x"])) <= def.spot_radius_m(m_per_cm) + _cm(def.foot_reach_cm) and absf(feet - float(spot["y"])) <= def.stand_band_m


func on_spot() -> bool:
	for spot: Dictionary in live_spots():
		if _stands_on(spot):
			return true
	return false


func _step_burn(delta: float) -> void:
	if _player == null:
		spot_clock.reset()
		return
	var on: bool = on_spot()
	if on and _player.has_method("state_name") and String(_player.call("state_name")) == "dead":
		on = false
	var delay: float = def.grace_s if _grace else 0.0
	if spot_clock.step(on, delta, def.tick_interval_s, delay):
		if _player.has_method("burn") and bool(_player.call("burn", def.damage_half_hearts)):
			burns += 1
			burned.emit(def.damage_half_hearts)
	_grace = false


## Would a body of this half width, standing at x with its feet at `feet_y`, walk onto a spot? (A 라면 keeps off it; 튀김 do not ask.)
func hot_at(x: float, feet_y: float, half_width: float) -> bool:
	var r: float = def.spot_radius_m(m_per_cm) if def != null else 0.0
	for spot: Dictionary in live_spots():
		if absf(x - float(spot["x"])) <= half_width + r and absf(feet_y - float(spot["y"])) <= 0.4:
			return true
	return false
