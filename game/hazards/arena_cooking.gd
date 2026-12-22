extends Node3D
## Something visibly cooking in the boss arena (task 3c-iii-b2b-1): a picture only, nothing here hurts or collides (no collision object, no area, no damage).
## Flames and a warm glow under the pan, always on; the spare burner glows the same until the tin lands on it (then it goes out, `set_spare_lit(false)`); red sauce in the pan
## with slow bubble pops, and steam over it. Every number and colour is in the ArenaDef (data/arena/kitchen_arena.tres) 🟡. A piece of the arena (KitchenArena makes it): it is built
## anew with every life, so the spare burner glows again after a death. `set_enabled(false)` holds the picture still (a paused world is still too: it runs in `_process`).

const DefScript := preload("res://hazards/arena_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## The burners' glow: the pan's is always on; the spare burner's goes out for good (this life) when the tin lands.
var pan_lit: bool = true
var spare_lit: bool = true
## How many bubbles have popped (a bubble's cycle ended), and the picture's clock (seconds the world has run).
var pops: int = 0
var clock_s: float = 0.0
## The sauce is stirred up (task 3c-iii-b2b-2, the boss's emerge): 0 = as usual, 1 = bubbling `speedup` times as fast with its surface heaving. The bubbles run on their own clock.
var agitation: float = 0.0
var bubble_clock_s: float = 0.0

var _flames: Dictionary = {} # burner id -> Array[MeshInstance3D]
var _flame_base_h: float = 0.0
var _glows: Dictionary = {} # burner id -> OmniLight3D
var _sauce: MeshInstance3D = null
var _bubbles: Array[MeshInstance3D] = []
var _bubble_cycle: Array[int] = []
var _bubble_x: Array[float] = []
var _puffs: Array[MeshInstance3D] = []
var _puff_x: Array[float] = []
var _sauce_top: float = 0.0
var _sauce_base_y: float = 0.0
var _sauce_depth: float = 0.0
var _speedup: float = 1.0
var _heave_m: float = 0.0
var _heave_hz: float = 0.0
var _plate: MeshInstance3D = null


## Called by KitchenArena once the section is out: reads the placed platforms from the builder and builds the picture in world coordinates.
func build(builder: Node) -> void:
	if def == null:
		return
	top_level = true # its children are placed in world coordinates, whatever the arena piece's own place is
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	var depth: float = float(builder.get("depth_m"))
	var m_per_cm: float = float(builder.get("m_per_cm"))
	var stove: Object = builder.call("platform", def.stove_platform_id)
	var burner_pan: Object = builder.call("platform", def.burner_pan_id)
	var burner_spare: Object = builder.call("platform", def.burner_spare_id)
	var base: Object = builder.call("platform", def.pan_base_id)
	if stove == null or burner_pan == null or burner_spare == null or base == null:
		return
	# The range's top plate: a layer let into the top of the range (inside its collider, so it is the range's own picture).
	var plate_h: float = def.range_top_plate_cm * m_per_cm
	var stove_left: float = float(stove.get("left"))
	var stove_right: float = float(stove.get("right"))
	var stove_top: float = float(stove.get("top"))
	_plate = _box("RangeTop", Vector3(stove_right - stove_left + 0.02, plate_h, depth + 0.02), def.range_top_color, false,
		Vector3((stove_left + stove_right) * 0.5, stove_top - plate_h * 0.5 + 0.005, 0.0))
	# Flames at the front of each grate, and a glow under it.
	_flame_base_h = def.flame_height_m
	for burner: Object in [burner_pan, burner_spare]:
		var id: String = String(burner.get("def").id)
		var left: float = float(burner.get("left"))
		var right: float = float(burner.get("right"))
		var count: int = maxi(roundi((right - left) / def.flame_spacing_m), 1)
		var list: Array[MeshInstance3D] = []
		for i: int in count:
			var x: float = left + (float(i) + 0.5) * (right - left) / float(count)
			var flame: MeshInstance3D = _box("Flame_%s_%d" % [id, i], Vector3(def.flame_width_m, _flame_base_h, 0.04), def.flame_color, true,
				Vector3(x, stove_top + _flame_base_h * 0.5, depth * 0.5 + 0.03))
			list.append(flame)
		_flames[id] = list
		var glow: OmniLight3D = OmniLight3D.new()
		glow.name = "Glow_%s" % id
		glow.light_color = def.flame_color
		glow.light_energy = def.glow_energy
		glow.omni_range = def.glow_range_m
		add_child(glow)
		glow.position = Vector3((left + right) * 0.5, stove_top + _flame_base_h, depth * 0.5 + 0.6)
		_glows[id] = glow
	# The sauce in the pan: a slab over the pan's base, as wide as the base, a surface he stands in.
	var base_left: float = float(base.get("left"))
	var base_right: float = float(base.get("right"))
	var base_top: float = float(base.get("top"))
	var depth_m: float = def.sauce_depth_cm * m_per_cm
	_sauce_top = base_top + depth_m
	_sauce_base_y = base_top
	_sauce_depth = depth_m
	_sauce = _box("Sauce", Vector3(base_right - base_left, depth_m, depth * 0.96), def.sauce_color, false, Vector3((base_left + base_right) * 0.5, base_top + depth_m * 0.5, 0.0))
	# Bubbles on its surface, staggered; steam rising from it.
	var span: float = base_right - base_left
	var order: Array[float] = [0.18, 0.62, 0.40, 0.84, 0.30, 0.72]
	for i: int in def.bubble_count:
		var bubble: MeshInstance3D = MeshInstance3D.new()
		bubble.name = "Bubble_%d" % i
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = def.bubble_radius_m
		sphere.height = def.bubble_radius_m * 2.0
		bubble.mesh = sphere
		bubble.material_override = _material(def.sauce_color.lightened(0.25), false, 0.9)
		add_child(bubble)
		bubble.visible = false
		_bubbles.append(bubble)
		_bubble_x.append(base_left + span * order[i % order.size()])
		_bubble_cycle.append(0)
	for i: int in def.steam_count:
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Steam_%d" % i
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = def.steam_puff_m
		sphere.height = def.steam_puff_m * 2.0
		puff.mesh = sphere
		puff.material_override = _material(def.steam_color, false, def.steam_color.a)
		add_child(puff)
		puff.visible = false
		_puffs.append(puff)
		_puff_x.append(base_left + span * (0.2 + 0.6 * float(i) / maxf(float(def.steam_count - 1), 1.0)))
	advance(0.0)


func set_enabled(on: bool) -> void:
	enabled = on


## Stirs the sauce up (a = 0..1): bubbles pop `speedup` times as fast at a = 1 and the surface swells and sinks by `heave_m` `heave_hz` times a second.
func set_agitation(a: float, speedup: float = 1.0, heave_m: float = 0.0, heave_hz: float = 0.0) -> void:
	agitation = clampf(a, 0.0, 1.0)
	_speedup = speedup
	_heave_m = heave_m
	_heave_hz = heave_hz
	if agitation <= 0.0 and _sauce != null:
		_sauce.scale.y = 1.0
		_sauce.position.y = _sauce_base_y + _sauce_depth * 0.5


## The spare burner's glow (flames and light) is on or off; the pan's stays as it is.
func set_spare_lit(on: bool) -> void:
	spare_lit = on
	_apply_lit()


func _process(delta: float) -> void:
	if enabled:
		advance(delta)


## The picture moves on by `delta` seconds: flames flicker, bubbles swell and pop, steam rises.
func advance(delta: float) -> void:
	if def == null:
		return
	clock_s += delta
	bubble_clock_s += delta * (1.0 + agitation * (_speedup - 1.0))
	if agitation > 0.0 and _sauce != null and _sauce_depth > 0.0:
		var swell: float = _heave_m * agitation * (0.5 + 0.5 * sin(clock_s * _heave_hz * TAU))
		_sauce.scale.y = 1.0 + swell / _sauce_depth
		_sauce.position.y = _sauce_base_y + _sauce_depth * _sauce.scale.y * 0.5
	_apply_lit()
	for id: String in _flames:
		var list: Array = _flames[id]
		for i: int in list.size():
			var flame: MeshInstance3D = list[i]
			if not flame.visible:
				continue
			var wobble: float = 0.5 + 0.5 * sin(clock_s * def.flame_flicker_hz * TAU + float(i) * 1.7)
			var h: float = _flame_base_h * (1.0 - def.flame_flicker_amount * wobble)
			flame.scale = Vector3(1.0, h / _flame_base_h, 1.0)
			flame.position.y = float(flame.get_meta("base_y")) - _flame_base_h * 0.5 + h * 0.5
	for i: int in _bubbles.size():
		_step_bubble(i)
	for i: int in _puffs.size():
		_step_puff(i)


func _apply_lit() -> void:
	var lit: Dictionary = {String(def.burner_pan_id): pan_lit, String(def.burner_spare_id): spare_lit}
	for id: String in lit:
		var on: bool = bool(lit[id])
		for flame: MeshInstance3D in _flames.get(id, []):
			flame.visible = on
		var glow: OmniLight3D = _glows.get(id) as OmniLight3D
		if glow != null:
			glow.visible = on


## One bubble: it swells for bubble_grow_s, pops in bubble_pop_s (bigger and gone), and waits out the rest of bubble_period_s; the bubbles are spread over the period.
func _step_bubble(i: int) -> void:
	var bubble: MeshInstance3D = _bubbles[i]
	var offset: float = def.bubble_period_s * float(i) / float(_bubbles.size())
	var t: float = bubble_clock_s + offset
	var cycle: int = floori(t / def.bubble_period_s)
	if cycle > _bubble_cycle[i]:
		pops += cycle - _bubble_cycle[i]
		_bubble_cycle[i] = cycle
	var local: float = t - float(cycle) * def.bubble_period_s
	var material: StandardMaterial3D = bubble.material_override as StandardMaterial3D
	if local < def.bubble_grow_s:
		var grow: float = local / def.bubble_grow_s
		bubble.visible = true
		bubble.scale = Vector3.ONE * maxf(grow, 0.05)
		material.albedo_color.a = 0.9
	elif local < def.bubble_grow_s + def.bubble_pop_s:
		var pop: float = (local - def.bubble_grow_s) / def.bubble_pop_s
		bubble.visible = true
		bubble.scale = Vector3.ONE * (1.0 + 0.5 * pop)
		material.albedo_color.a = 0.9 * (1.0 - pop)
	else:
		bubble.visible = false
	bubble.position = Vector3(_bubble_x[i], _sauce_top + def.bubble_radius_m * bubble.scale.y * 0.6, 0.0)


## One puff of steam: it rises steam_rise_m in steam_period_s, growing and fading.
func _step_puff(i: int) -> void:
	var puff: MeshInstance3D = _puffs[i]
	var offset: float = def.steam_period_s * float(i) / float(_puffs.size())
	var u: float = fposmod((clock_s + offset) / def.steam_period_s, 1.0)
	puff.visible = true
	puff.scale = Vector3.ONE * lerpf(0.6, 1.4, u)
	puff.position = Vector3(_puff_x[i] + sin(u * TAU + float(i)) * 0.3, _sauce_top + 0.3 + def.steam_rise_m * u, 0.0)
	(puff.material_override as StandardMaterial3D).albedo_color.a = def.steam_color.a * (1.0 - u)


func _box(part: String, size: Vector3, color: Color, emissive: bool, at: Vector3) -> MeshInstance3D:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = part
	mesh.mesh = PrologueSetScript.box_mesh(size)
	mesh.material_override = _material(color, emissive, color.a)
	add_child(mesh)
	mesh.position = at
	mesh.set_meta("base_y", at.y)
	return mesh


func _material(color: Color, emissive: bool, alpha: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.5
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emissive or alpha < 0.999 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return material
