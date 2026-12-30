extends Node3D
## The boss's gray-box stand-in (task 3c-iii-b2b-2; BossStandInDef): a huge, sagging, slug-like mass that fills the pan and rises 45 cm (real) over its rim. It is made of many
## pieces of real size (ramen strands, rice cakes, melted cheese tongues and two eyes, each half a boiled egg, cut face out, yolk showing) over a rounded core of plain lumps (the
## core is gray-box filler, not a real-size piece). It is a picture with one solid block: it blocks the pan, it does nothing (no damage, no attack, no area).
## KitchenArena drives it: `set_rise(u)` (0 = nothing seen, 1 = all of it) and `focus()` (a point on it the camera can hold). It stands in world coordinates, like the cooking.
## Rounded shapes only (spheres and capsules). A piece's `kind` and real size (cm) are meta values, for tests.

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")
const Layers := preload("res://systems/layers.gd")
const CheeseToppingScript := preload("res://hazards/cheese_topping.gd")

var def: DefScript
var enabled: bool = true
## How much of it has risen, 0..1.
var rise: float = 0.0

var _arena: ArenaDefScript
var _m: float = 0.1745
var _depth: float = 0.0
var _body: Node3D = null
var _solid: StaticBody3D = null
var _shape: BoxShape3D = null
var _focus: Node3D = null
var _centre_x: float = 0.0
var _base_y: float = 0.0
var _height: float = 0.0
var _inner_width: float = 0.0
var _pieces: Array[MeshInstance3D] = []
## The mouth (task 3d-1): the teeth in their order (upper row left to right, then the lower row), the order they are knocked out in, which are still in, the dark mouth, the yolks and where they rest.
var _teeth: Array[MeshInstance3D] = []
var _knock_order: Array[int] = []
var _tooth_in: Array[bool] = []
var _mouth: MeshInstance3D = null
var _yolks: Array[MeshInstance3D] = []
var _yolk_home: Array[Vector3] = []
var _flashing: bool = false
var _glowing: bool = false
## Task 3d-2c: the teeth's resting places, the clench (0 = open, 1 = shut) and whether it is closing, the wobble, the jolt (seconds still to run) and whether the front is see-through (he is inside).
var _tooth_home: Array[Vector3] = []
var _clenching: bool = false
var _clench_u: float = 0.0
var _wobbling: bool = false
var _wobble_t: float = 0.0
var _jolt_left: float = 0.0
var _see_through: bool = false
## Task 3d-3a: the sauce splats on the eyes, whether the noodles hang limp, and how far the mouth hangs slack (0..1).
var _splats: Array[MeshInstance3D] = []
var _limp: bool = false
var _slack_u: float = 0.0
## The mass swells (the boil-over's telegraph): a picture only, the block is as it was. 0 = its size.
var _swell: float = 0.0
## Task 3d-3b: the lid's steam stun: the mouth hangs open and the lid presses the mass down by this fraction of its height (a picture only: the block is as it was).
var _stunned: bool = false
var _press: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _surfaces: Array[Dictionary] = [] # {"c": Vector3, "r": Vector3} in the body's frame
## Task 3d-4b: the manager's cheese (CheeseTopping: shredded mozzarella that melts into a skin; none until the cheese order), how much of it has been poured (0..1), the ONE melt value (0 = shreds, 1 = melted)
## and its automatic run (seconds so far, running), the teeth that grow back (indices) and the thin strings of cheese that hold each regrown tooth (index -> meshes, children of the tooth).
var _topping: CheeseToppingScript = null
var _cheese_u: float = 0.0
var _melt: float = 0.0
var _melt_t: float = 0.0
var _melt_running: bool = false
var _regrow: Array[int] = []
var _hold_strings: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Task 3d-5a: the lean (degrees to the right).
var _lean_deg: float = 0.0


## Built once the section is out. Returns false when the pan is not there.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript) -> bool:
	def = boss_def
	_arena = arena_def
	if def == null or _arena == null or not builder.has_method("platform"):
		return false
	var wall_l: Object = builder.call("platform", _arena.pan_wall_left_id)
	var wall_r: Object = builder.call("platform", _arena.pan_wall_right_id)
	var base: Object = builder.call("platform", _arena.pan_base_id)
	if wall_l == null or wall_r == null or base == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	_m = float(builder.get("m_per_cm"))
	_depth = float(builder.get("depth_m"))
	var inner_left: float = float(wall_l.get("right"))
	var inner_right: float = float(wall_r.get("left"))
	_inner_width = inner_right - inner_left
	_centre_x = (inner_left + inner_right) * 0.5
	_base_y = float(base.get("top")) + _arena.sauce_depth_cm * _m
	var rim_y: float = maxf(float(wall_l.get("top")), float(wall_r.get("top")))
	_height = (rim_y - _base_y) + def.rise_above_rim_cm * _m
	_rng.seed = def.piece_seed
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body.position = Vector3(_centre_x, _base_y, 0.0)
	_build_core(float(wall_l.get("left")), float(wall_r.get("right")), rim_y - _base_y)
	_build_strands()
	_build_mouth()
	_build_cheese()
	_build_eyes()
	_focus = Node3D.new()
	_focus.name = "CameraFocus"
	add_child(_focus)
	_focus.position = Vector3(_centre_x, _base_y + _height * 0.5, 0.0)
	_build_solid()
	set_rise(0.0)
	return true


func set_enabled(on: bool) -> void:
	enabled = on


## The point the camera holds on.
func focus() -> Node3D:
	return _focus


## The mass's top over the sauce, the pan's inner width and the centre x (tests, the arena).
func full_height() -> float:
	return _height


func centre_x() -> float:
	return _centre_x


## The pan's inner width: the width of the solid block (the sides he rolls into are `centre_x() +- inner_width() / 2`).
func inner_width() -> float:
	return _inner_width


func sauce_y() -> float:
	return _base_y


func pieces() -> Array[MeshInstance3D]:
	return _pieces


## The parts of one kind ("strand", "tooth", "cheese", "egg_white", "yolk").
func pieces_of(kind: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for piece: MeshInstance3D in _pieces:
		if String(piece.get_meta("kind")) == kind:
			out.append(piece)
	return out


## The solid block that blocks the pan (null before it is built).
func solid() -> StaticBody3D:
	return _solid


# --- The mouth and the eyes (task 3d-1) ---------------------------------------------------------------------

## The teeth in their order (upper row left to right, then the lower row), shown or not.
func teeth() -> Array[MeshInstance3D]:
	return _teeth


## How many teeth are still in the mouth.
func teeth_left() -> int:
	var n: int = 0
	for in_mouth: bool in _tooth_in:
		if in_mouth:
			n += 1
	return n


## Shows exactly `n` teeth (the rest are out): the fight's start, with --boss-teeth.
func set_teeth_left(n: int) -> void:
	var out: int = clampi(_teeth.size() - n, 0, _teeth.size())
	for i: int in _teeth.size():
		_tooth_in[i] = true
	for k: int in out:
		_tooth_in[_knock_order[k]] = false
	for i: int in _teeth.size():
		_teeth[i].visible = _tooth_in[i]


## Knocks the next tooth out: its world position (the mass's mouth, where it leaves), or INF when no tooth is left.
func knock_tooth() -> Vector3:
	for index: int in _knock_order:
		if _tooth_in[index]:
			_tooth_in[index] = false
			_teeth[index].visible = false
			return _body.to_global(_teeth[index].position)
	return Vector3.INF


# --- The cheese order (tasks 3d-4 and 3d-4b) ---------------------------------------------------------------

## How much of the bag has been poured on the mass: 0 = none, 1 = all of it (it stays).
func cheese_cover() -> float:
	return _cheese_u


## The cheese (null until the cheese order has made it).
func cheese_topping() -> CheeseToppingScript:
	return _topping


## The thin skin of cheese's drips, hung from the melted skin (empty until the cheese is made; they show once it has melted far enough).
func drips() -> Array[Dictionary]:
	return _topping.drips() if _topping != null else ([] as Array[Dictionary])


## The strips of cheese are poured on the mass, `u` (0..1) of the bag: they fall in turn and land. The cheese is made on the first call from `order`'s data (CheeseOrderDef; the boss's own data when null).
func set_cheese_cover(order: Resource, u: float) -> void:
	if _body == null:
		return
	if _topping == null and u > 0.0:
		_make_topping(order)
	_cheese_u = clampf(u, 0.0, 1.0)
	if _topping != null:
		_topping.set_cover(_cheese_u)


## The melt: 0 = the strips as they fell, 1 = melted into one smooth glossy skin. Any code may set it (3d-5 will); a value set stops the automatic run and the run goes on from it if started again.
func set_cheese_melt(u: float) -> void:
	_melt_running = false
	_apply_melt(u)
	_melt_t = _melt * _melt_seconds()


func cheese_melt() -> float:
	return _melt


## The cheese melts by itself from now on, over the order's `melt_s` seconds (from the melt it is at). It runs in physics ticks, so it holds when the game is paused or the piece is switched off.
func start_cheese_melt() -> void:
	_melt_t = _melt * _melt_seconds()
	_melt_running = _melt < 1.0


func is_cheese_melting() -> bool:
	return _melt_running


func _melt_seconds() -> float:
	var order: Object = def.get("cheese_order") if def != null else null
	return maxf(float(order.get("melt_s")), 0.01) if order != null else 1.0


func _apply_melt(u: float) -> void:
	_melt = clampf(u, 0.0, 1.0)
	if _topping == null and _melt > 0.0 and _body != null:
		_make_topping(null)
	if _topping != null:
		_topping.set_melt(_melt)


## Phase 2 from the start (a debug start with 12 teeth or fewer): all of it poured and fully melted.
func set_cheese_done(order: Resource) -> void:
	set_cheese_cover(order, 1.0)
	set_cheese_melt(1.0)


func _make_topping(order: Resource) -> void:
	var data: Resource = order if order != null else def.get("cheese_order")
	if data == null or _body == null:
		return
	_topping = CheeseToppingScript.new()
	_topping.name = "Cheese"
	_body.add_child(_topping)
	var fall_u: float = float(data.get("shred_fall_s")) / maxf(float(data.get("shake_s")), 0.01)
	_topping.build(data, _surfaces, _cheese_blockers(), _m, fall_u)
	_topping.set_alpha(def.inside_front_alpha if _see_through else 1.0)


## What the cheese keeps clear of: the mouth and the eyes, each a rectangle (body frame, x and y) and the z it stands at.
func _cheese_blockers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var parts: Array[MeshInstance3D] = [_mouth]
	parts.append_array(pieces_of("egg_white"))
	for part: MeshInstance3D in parts:
		if part == null:
			continue
		var half: Vector3 = part.scale
		out.append({"rect": Rect2(part.position.x - half.x, part.position.y - half.y, half.x * 2.0, half.y * 2.0), "z": part.position.z})
	return out


## The teeth that will grow back: the `n` most recently knocked out (made ready, still hidden), each with a lump of cheese round its root. Their indices.
func begin_regrow(n: int, order: Resource) -> Array[int]:
	_regrow.clear()
	for k: int in range(_knock_order.size() - 1, -1, -1):
		var index: int = _knock_order[k]
		if _regrow.size() >= n:
			break
		if not _tooth_in[index]:
			_regrow.append(index)
	var length: float = _cm(def.tteok_length_cm)
	var width: float = _cm(def.tteok_diameter_cm)
	var glossy: StandardMaterial3D = PrologueSetScript.material(order.get("cheese_skin_color"))
	glossy.roughness = float(order.get("skin_roughness_melted"))
	var radius: float = _cm(float(order.get("tooth_string_width_cm"))) * 0.5
	var reach: float = _cm(float(order.get("tooth_string_reach_cm")))
	var count: int = int(order.get("tooth_strings"))
	for index: int in _regrow:
		var tooth: MeshInstance3D = _teeth[index]
		tooth.visible = false
		if _hold_strings.has(index):
			continue
		# Thin strings from the tooth's root end (the lip it hangs from or stands on) out to the lip: no lump.
		var upper: bool = String(tooth.get_meta("row")) == "upper"
		var sign_y: float = 1.0 if upper else -1.0
		var strings: Array[MeshInstance3D] = []
		for k: int in count:
			var across: float = (float(k) - float(count - 1) * 0.5) / maxf(float(count - 1), 1.0)
			var start: Vector3 = Vector3(across * width * 0.9, sign_y * length * (0.5 - 0.12 * float(k % 2)), width * 0.35)
			var end: Vector3 = Vector3(across * width * 2.2, sign_y * (length * 0.5 + reach), width * 0.1)
			var thread: MeshInstance3D = CheeseToppingScript.link(tooth, "HeldByString_%d" % k, start, end, radius, glossy)
			thread.set_meta("kind", "tooth_string")
			thread.set_meta("real_cm", Vector2(float(order.get("tooth_string_width_cm")), start.distance_to(end) / _m))
			strings.append(thread)
		_hold_strings[index] = strings
	return _regrow.duplicate()


## The teeth grow back, `u` (0..1) of the way (from nothing to their size, the cheese with them).
func set_regrow(u: float) -> void:
	var e: float = clampf(u, 0.0, 1.0)
	for index: int in _regrow:
		_teeth[index].visible = e > 0.0
		_teeth[index].scale = Vector3.ONE * maxf(e, 0.001)


## They are back: in the mouth and counted.
func finish_regrow() -> void:
	set_regrow(1.0)
	for index: int in _regrow:
		_tooth_in[index] = true
		_teeth[index].visible = true
	_regrow.clear()


## True when tooth `index` is in the mouth held by strings of cheese.
func is_held_in_cheese(index: int) -> bool:
	return _hold_strings.has(index) and index >= 0 and index < _tooth_in.size() and _tooth_in[index]


## The indices of the teeth that have grown back (held in cheese).
func held_teeth() -> Array[int]:
	var out: Array[int] = []
	for index: int in _hold_strings.keys():
		out.append(index)
	return out


## Task 3d-5a (the cheese shell): the mass's body node (the shell's seal and cracks are its children, so they move with the jolt and the lean), the mouth's place and size in that frame, and the rectangles
## the cheese keeps clear of.
func body_node() -> Node3D:
	return _body


func shell_blockers() -> Array[Dictionary]:
	return _cheese_blockers()


## {"at": the dark mouth's middle, "radii": its half sizes, "tooth_width": a tooth's width} in the body's frame ({} before it is built).
func mouth_info() -> Dictionary:
	if _mouth == null:
		return {}
	return {"at": _mouth.position, "radii": _mouth.scale, "tooth_width": _cm(def.tteok_diameter_cm)}


## The upper mass leans to the right by `deg` (the re-melt's telegraph): a picture only, the block is as it was. The body turns about the pan's floor; 0 puts it back.
func set_lean(deg: float) -> void:
	_lean_deg = deg
	if _body != null:
		_body.rotation = Vector3(0.0, 0.0, -deg_to_rad(deg))


func lean() -> float:
	return _lean_deg


## Where the mouth is now (world): the dark patch's middle on the head's face.
func mouth_point() -> Vector3:
	if _body == null or _mouth == null:
		return Vector3(_centre_x, _base_y + _height * 0.5, 0.0)
	return _body.to_global(_mouth.position)


## Both egg eyes glow (the egg slam's stare: `color`, `energy`) or not.
func set_eyes_glow(on: bool, color: Color = Color(1.0, 0.85, 0.2, 1), energy: float = 2.5) -> void:
	_glowing = on
	for kind: String in ["egg_white", "yolk"]:
		for piece: MeshInstance3D in pieces_of(kind):
			var mat: StandardMaterial3D = piece.material_override as StandardMaterial3D
			if mat == null:
				continue
			mat.emission_enabled = on
			mat.emission = color
			mat.emission_energy_multiplier = energy


func is_eyes_glowing() -> bool:
	return _glowing


## The mouth shows it cannot be hurt now (the hit's flash) or not.
func set_flash(on: bool) -> void:
	if on == _flashing:
		return
	_flashing = on
	for tooth: MeshInstance3D in _teeth:
		_flash_one(tooth, on)
	if _mouth != null:
		_flash_one(_mouth, on)


func is_flashing() -> bool:
	return _flashing


func _flash_one(node: MeshInstance3D, on: bool) -> void:
	var mat: StandardMaterial3D = node.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.emission_enabled = on
	mat.emission = def.flash_color
	mat.emission_energy_multiplier = 1.0


# --- Sauce on the eyes, soaked noodles (task 3d-3a) ------------------------------------------------------------

## A splat of sauce sits on eye `index` (0 = the left one on screen), or not.
func set_eye_cover(index: int, on: bool, color: Color = Color(0, 0, 0, 0)) -> void:
	if _body == null or index < 0 or index >= 2:
		return
	while _splats.size() < 2:
		_splats.append(null)
	var splat: MeshInstance3D = _splats[index]
	if splat == null and on:
		splat = _make_splat(index)
		_splats[index] = splat
	if splat != null:
		splat.visible = on
		if on:
			var mat: StandardMaterial3D = splat.material_override as StandardMaterial3D
			mat.albedo_color = color if color.a > 0.0 else def.splat_color


func is_eye_covered(index: int) -> bool:
	return index >= 0 and index < _splats.size() and _splats[index] != null and _splats[index].visible


## The splat is a flat blob a little bigger than the egg's face, in front of it.
func _make_splat(index: int) -> MeshInstance3D:
	var white: MeshInstance3D = pieces_of("egg_white")[index]
	var splat: MeshInstance3D = MeshInstance3D.new()
	splat.name = "Splat_%d" % index
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	splat.mesh = sphere
	var mat: StandardMaterial3D = PrologueSetScript.material(def.splat_color)
	splat.material_override = mat
	splat.set_meta("kind", "splat")
	_body.add_child(splat)
	var depth: float = _cm(def.egg_depth_cm)
	splat.position = white.position + Vector3(0.0, 0.0, depth * 0.75)
	splat.scale = Vector3(_cm(def.egg_face_cm.x) * 0.5 * def.splat_scale, _cm(def.egg_face_cm.y) * 0.5 * def.splat_scale, depth * 0.4)
	return splat


## Where eye `index` is (world, in the lane).
func eye_point(index: int) -> Vector3:
	var white: MeshInstance3D = pieces_of("egg_white")[index]
	var at: Vector3 = _body.to_global(white.position)
	return Vector3(at.x, at.y, 0.0)


## Blind: the yolks swing about wildly (`blind_swing_cm` real cm, `blind_swing_hz`), each eye out of step with the other. `t` is the seconds he has been blind.
func swing_eyes(t: float) -> void:
	if _body == null:
		return
	var r: float = _cm(def.blind_swing_cm)
	for i: int in _yolks.size():
		var phase: float = float(i) * 2.1 + t * def.blind_swing_hz * TAU
		_yolks[i].position = _yolk_home[i] + Vector3(cos(phase * 1.3) * r, sin(phase) * r, 0.0)


## Water on the noodles: they swell and hang limp (thicker, shorter, drooping, pale) and the mouth hangs slack; or they are as they were.
func set_limp(on: bool) -> void:
	if on == _limp or _body == null:
		return
	_limp = on
	for piece: MeshInstance3D in pieces_of("strand"):
		var mat: StandardMaterial3D = piece.material_override as StandardMaterial3D
		if on:
			piece.set_meta("home_scale", piece.scale)
			piece.set_meta("home_pos", piece.position)
			piece.set_meta("home_color", mat.albedo_color)
			piece.scale = piece.scale * def.limp_scale
			piece.position -= Vector3(0.0, _cm(def.limp_droop_cm), 0.0)
			mat.albedo_color = Color(def.limp_color.r, def.limp_color.g, def.limp_color.b, mat.albedo_color.a)
		elif piece.has_meta("home_scale"):
			piece.scale = piece.get_meta("home_scale")
			piece.position = piece.get_meta("home_pos")
			var home: Color = piece.get_meta("home_color")
			mat.albedo_color = Color(home.r, home.g, home.b, mat.albedo_color.a)


func is_limp() -> bool:
	return _limp


## How far the mouth hangs open (0..1).
func slack_amount() -> float:
	return _slack_u


# --- Inside, the jolt and the clench (task 3d-2c) -----------------------------------------------------------

## The mass's front (its core and its strands and cheese toward the camera) is see-through (`inside_front_alpha`) or as it was: he is inside. The teeth, the mouth and the eyes stay solid.
func set_see_through(on: bool) -> void:
	if on == _see_through or _body == null:
		return
	_see_through = on
	if _topping != null:
		_topping.set_alpha(def.inside_front_alpha if on else 1.0)
	for node: Node in _body.get_children():
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or not mesh.has_meta("kind"):
			continue
		var kind: String = String(mesh.get_meta("kind"))
		if kind != "core" and ((kind != "strand" and kind != "cheese") or mesh.position.z <= 0.0):
			continue
		var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
		if mat == null:
			continue
		var colour: Color = mat.albedo_color
		colour.a = def.inside_front_alpha if on else 1.0
		mat.albedo_color = colour
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED


func is_see_through() -> bool:
	return _see_through


## The mass and the teeth jolt (a hit): a picture only.
func jolt() -> void:
	_jolt_left = def.jolt_s


func is_jolting() -> bool:
	return _jolt_left > 0.0


## The mouth clenches (the two rows of teeth shut) or opens; `wobble` shakes the teeth meanwhile (the last moment before it opens).
func set_clench(on: bool, wobble: bool = false) -> void:
	_clenching = on
	_wobbling = on and wobble


func is_clenched() -> bool:
	return _clenching


func is_wobbling() -> bool:
	return _wobbling


## 0 = the rows are apart, 1 = shut.
func clench_amount() -> float:
	return _clench_u


func _physics_process(delta: float) -> void:
	if _body == null or not enabled:
		return
	if _melt_running:
		_melt_t += delta
		_apply_melt(_melt_t / _melt_seconds())
		if _melt >= 1.0:
			_melt_running = false
	var slack_to: float = 1.0 if (_limp or _stunned) else 0.0
	var moving: bool = _jolt_left > 0.0 or _wobbling or absf(_clench_u - (1.0 if _clenching else 0.0)) > 0.0001 or absf(_slack_u - slack_to) > 0.0001
	if not moving:
		return
	_clench_u = move_toward(_clench_u, 1.0 if _clenching else 0.0, delta / maxf(def.clench_close_s, 0.01))
	_slack_u = move_toward(_slack_u, slack_to, delta / maxf(def.slack_s, 0.01))
	_wobble_t += delta
	var mass_y: float = 0.0
	var teeth_z: float = 0.0
	if _jolt_left > 0.0:
		_jolt_left = maxf(_jolt_left - delta, 0.0)
		var fade: float = _jolt_left / maxf(def.jolt_s, 0.01)
		var wave: float = sin((def.jolt_s - _jolt_left) * def.jolt_hz * TAU) * fade
		mass_y = wave * _cm(def.jolt_mass_cm)
		teeth_z = wave * _cm(def.jolt_teeth_cm)
	_body.position = Vector3(_centre_x, _base_y + mass_y, 0.0)
	var close: float = _clench_u * (_cm(def.mouth_gap_cm) * 0.5 + _cm(def.clench_bite_cm))
	var shake: float = sin(_wobble_t * def.clench_wobble_hz * TAU) * _cm(def.clench_wobble_cm) if _wobbling else 0.0
	for i: int in _teeth.size():
		var upper: bool = String(_teeth[i].get_meta("row")) == "upper"
		_teeth[i].position = _tooth_home[i] + Vector3(shake, -close if upper else close - _cm(def.slack_drop_cm) * _slack_u, teeth_z)


## The yolks ease toward `target` (a world point: him, or the spot inside the pan while he is inside), each eye from where it is.
func aim_eyes(target: Vector3, delta: float) -> void:
	if _body == null:
		return
	var k: float = clampf(def.eye_follow_speed * delta, 0.0, 1.0)
	for i: int in _yolks.size():
		var eye: Vector3 = _body.to_global(_yolk_home[i])
		var way: Vector2 = Vector2(target.x - eye.x, target.y - eye.y)
		var want: Vector3 = _yolk_home[i]
		if way.length() > 0.001:
			var shift: Vector2 = way.normalized() * _cm(def.yolk_shift_cm)
			want += Vector3(shift.x, shift.y, 0.0)
		_yolks[i].position = _yolks[i].position.lerp(want, k)


## How far each yolk is from its resting place (x, y in the body's frame), left eye first.
func yolk_offsets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in _yolks.size():
		out.append(Vector2(_yolks[i].position.x - _yolk_home[i].x, _yolks[i].position.y - _yolk_home[i].y))
	return out


## 0 = nothing of it seen, 1 = all of it at full size: it grows up out of the sauce (the block follows).
func set_rise(u: float) -> void:
	rise = clampf(u, 0.0, 1.0)
	if _body == null:
		return
	var s: float = rise * rise * (3.0 - 2.0 * rise)
	var sag: float = 0.02 * sin(rise * TAU * 3.0) * (1.0 - rise)
	_base_scale = Vector2(lerpf(def.rise_start_width, 1.0, s) + sag, lerpf(def.rise_start_height, 1.0, s))
	_apply_scale()
	_body.visible = rise > 0.0
	var h: float = maxf(_height * _base_scale.y, 0.02)
	_shape.size = Vector3(_inner_width, h, _depth)
	_solid.position = Vector3(_centre_x, _base_y + h * 0.5, 0.0)
	_solid.collision_layer = Layers.WORLD if rise > 0.0 else 0
	_focus.position = Vector3(_centre_x, _base_y + _height * 0.5, 0.0)


## The mass swells by this fraction of its height (and half as much of its width) over the pan's rim: the picture only. 0 puts it back.
func set_swell(fraction: float) -> void:
	_swell = maxf(fraction, 0.0)
	_apply_scale()


func swell() -> float:
	return _swell


## Task 3d-3b: the lid sits on the mass (`press` = how far it is pressed down, 0..1 of its height) and the mouth hangs open under it; or neither.
func set_stunned(on: bool, press: float = 0.0) -> void:
	_stunned = on
	_press = clampf(press, 0.0, 0.9) if on else 0.0
	_apply_scale()


func is_stunned() -> bool:
	return _stunned


## The world y of the mass's top now (what the lid rests on when it comes down).
func top_y() -> float:
	return _base_y + _height * (_body.scale.y if _body != null else 1.0)


func _apply_scale() -> void:
	if _body != null:
		_body.scale = Vector3(_base_scale.x * (1.0 + _swell * 0.5 + _press * 0.25), _base_scale.y * (1.0 + _swell) * (1.0 - _press), 1.0)


# --- Building ---------------------------------------------------------------------------------------------

func _cm(cm: float) -> float:
	return cm * _m


func _build_core(outer_left: float, outer_right: float, rim_over_sauce: float) -> void:
	var half: float = _inner_width * 0.5
	var rz: float = _depth * def.depth_frac
	_lump("Body", Vector3.ZERO, Vector3(half, _height * def.body_height_frac, rz))
	var head_c: Vector3 = Vector3(half * def.head_offset_frac, 0.0, 0.0)
	_lump("Head", head_c, Vector3(half * def.head_width_frac, _height, rz))
	# The sag: a lip over each rim, hanging down its outer side.
	var over: float = _cm(def.overhang_cm)
	var sag: float = _cm(def.sag_cm)
	var left_x: float = (outer_left + over * 0.3) - _centre_x
	var right_x: float = (outer_right - over * 0.3) - _centre_x
	var wide: float = (outer_right - outer_left - _inner_width) * 0.5
	_lump("LipLeft", Vector3(left_x, rim_over_sauce - sag * 0.4, 0.0), Vector3(wide * 0.5 + over, sag, rz * 0.92))
	_lump("LipRight", Vector3(right_x, rim_over_sauce - sag * 0.4, 0.0), Vector3(wide * 0.5 + over, sag, rz * 0.92))
	_surfaces.append({"c": head_c, "r": Vector3(half * def.head_width_frac, _height, rz)})
	_surfaces.append({"c": Vector3.ZERO, "r": Vector3(half, _height * def.body_height_frac, rz)})


func _lump(lump_name: String, at: Vector3, radii: Vector3) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = lump_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	mesh.mesh = sphere
	mesh.material_override = PrologueSetScript.material(def.core_color)
	mesh.set_meta("kind", "core")
	_body.add_child(mesh)
	mesh.position = at
	mesh.scale = radii


## A point on the surface of one of the lumps, its outward normal, in the body's frame.
func _surface_point() -> Dictionary:
	var surface: Dictionary = _surfaces[_rng.randi_range(0, _surfaces.size() - 1)]
	var c: Vector3 = surface["c"]
	var r: Vector3 = surface["r"]
	var lon: float = _rng.randf_range(-1.35, 1.35)
	var lat: float = _rng.randf_range(0.12, PI * 0.5 - 0.02)
	var p: Vector3 = Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
	var n: Vector3 = Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()
	return {"p": c + p, "n": n}


## A piece lying on the surface at `p`, its long axis (capsule's Y) along a random direction in the tangent plane (or `along` when given).
func _lay(piece_name: String, kind: String, mesh: Mesh, color: Color, p: Vector3, n: Vector3, real_cm: Vector2, along: Vector3 = Vector3.ZERO, lift: float = 0.0) -> MeshInstance3D:
	var t: Vector3 = along
	if t == Vector3.ZERO:
		t = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	t = (t - n * t.dot(n))
	if t.length() < 0.001:
		t = n.cross(Vector3.RIGHT)
	t = t.normalized()
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = piece_name
	piece.mesh = mesh
	piece.material_override = PrologueSetScript.material(color)
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	_body.add_child(piece)
	piece.basis = Basis(t.cross(n).normalized(), t, n)
	piece.position = p + n * lift
	_pieces.append(piece)
	return piece


func _capsule(length_m: float, diameter_m: float) -> CapsuleMesh:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = diameter_m * 0.5
	mesh.height = maxf(length_m, diameter_m)
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


func _build_strands() -> void:
	var mesh: CapsuleMesh = _capsule(_cm(def.strand_length_cm), _cm(def.strand_diameter_cm))
	for i: int in def.strand_count:
		var at: Dictionary = _surface_point()
		_lay("Strand_%d" % i, "strand", mesh, def.strand_color.darkened(_rng.randf_range(0.0, 0.12)), at["p"], at["n"], Vector2(def.strand_length_cm, def.strand_diameter_cm), Vector3.ZERO, _cm(def.strand_diameter_cm))


## The mouth (task 3d-1): a dark patch on the head's camera-facing side below the eyes, and the captive rice cakes standing on end in two rows around it like teeth: the upper row hangs from the top
## lip, the lower row stands on the bottom lip. One size (the rice cake's real size), sunk a little into the mass.
func _build_mouth() -> void:
	var head: Dictionary = _surfaces[0]
	var c: Vector3 = head["c"]
	var r: Vector3 = head["r"]
	var per_row: int = maxi(def.teeth_total / 2, 1)
	var length: float = _cm(def.tteok_length_cm)
	var width: float = _cm(def.tteok_diameter_cm)
	var pitch: float = _cm(def.tooth_pitch_cm)
	var gap: float = _cm(def.mouth_gap_cm)
	var mouth_y: float = r.y * def.mouth_height_frac
	var half_row: float = pitch * float(per_row) * 0.5
	var mesh: CapsuleMesh = _capsule(length, width)
	var cavity: MeshInstance3D = _egg_part("Mouth", "mouth", def.mouth_color, Vector3(c.x, mouth_y, _head_z(head, 0.0, mouth_y)), Vector3(half_row + _cm(def.mouth_margin_cm),
		gap * 0.5 + length + _cm(def.mouth_margin_cm), width * 0.5), Vector2(def.tooth_pitch_cm * float(per_row), def.mouth_gap_cm + def.tteok_length_cm * 2.0))
	_pieces.erase(cavity) # (the dark patch is not a piece of food)
	_mouth = cavity
	for row: int in 2:
		for i: int in per_row:
			var dx: float = (float(i) - float(per_row - 1) * 0.5) * pitch
			var y: float = mouth_y + (gap * 0.5 + length * 0.5) * (1.0 if row == 0 else -1.0)
			var tooth: MeshInstance3D = MeshInstance3D.new()
			tooth.name = "Tooth_%d" % (row * per_row + i)
			tooth.mesh = mesh
			tooth.material_override = PrologueSetScript.material(def.tteok_color.darkened(_rng.randf_range(0.0, 0.06)))
			tooth.set_meta("kind", "tooth")
			tooth.set_meta("row", "upper" if row == 0 else "lower")
			tooth.set_meta("real_cm", Vector2(def.tteok_length_cm, def.tteok_diameter_cm))
			_body.add_child(tooth)
			tooth.position = Vector3(c.x + dx, y, _head_z(head, dx, y) - width * def.tooth_sink_frac)
			_pieces.append(tooth)
			_teeth.append(tooth)
			_tooth_home.append(tooth.position)
			_tooth_in.append(true)
	# The order they come out in: scattered, the same every time.
	for i: int in _teeth.size():
		_knock_order.append(i)
	for i: int in range(_knock_order.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: int = _knock_order[i]
		_knock_order[i] = _knock_order[j]
		_knock_order[j] = swap


## The head's front (camera-facing) surface at this offset from its middle and this height, in the body's frame.
func _head_z(head: Dictionary, dx: float, y: float) -> float:
	var r: Vector3 = head["r"]
	return r.z * sqrt(maxf(1.0 - (dx * dx) / (r.x * r.x) - (y * y) / (r.y * r.y), 0.05))


## Melted cheese: flat tongues hanging down the front of the mass, from near the top.
func _build_cheese() -> void:
	var mesh: CapsuleMesh = _capsule(_cm(def.cheese_length_cm), _cm(def.cheese_width_cm))
	for i: int in def.cheese_count:
		var surface: Dictionary = _surfaces[i % _surfaces.size()]
		var c: Vector3 = surface["c"]
		var r: Vector3 = surface["r"]
		var lon: float = _rng.randf_range(-0.9, 0.9)
		var lat: float = _rng.randf_range(0.75, 1.15)
		var p: Vector3 = Vector3(r.x * cos(lat) * sin(lon), r.y * sin(lat), r.z * cos(lat) * cos(lon))
		var n: Vector3 = Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()
		var length: float = _cm(def.cheese_length_cm)
		var piece: MeshInstance3D = _lay("Cheese_%d" % i, "cheese", mesh, def.cheese_color, c + p, n, Vector2(def.cheese_width_cm, def.cheese_length_cm), Vector3.DOWN, _cm(def.cheese_width_cm) * 0.25)
		piece.position += piece.basis.y * (length * 0.5) # the tongue hangs from its start point
		piece.scale = Vector3(1.0, 1.0, def.cheese_thickness_frac)


## Two eyes on the head, each half a boiled egg with its cut face out and the yolk showing. They are rounded and flat-faced enough to read as the cut face.
func _build_eyes() -> void:
	var head: Dictionary = _surfaces[0]
	var c: Vector3 = head["c"]
	var r: Vector3 = head["r"]
	var gap: float = _cm(def.eye_gap_cm)
	var y: float = r.y * def.eye_height_frac
	for side: int in 2:
		var dx: float = (-0.5 if side == 0 else 0.5) * gap
		var inside: float = 1.0 - (dx * dx) / (r.x * r.x) - (y * y) / (r.y * r.y)
		var z: float = r.z * sqrt(maxf(inside, 0.05))
		var at: Vector3 = Vector3(c.x + dx, y, z)
		var white: MeshInstance3D = _egg_part("EggWhite_%d" % side, "egg_white", def.egg_white_color, at, Vector3(_cm(def.egg_face_cm.x) * 0.5, _cm(def.egg_face_cm.y) * 0.5, _cm(def.egg_depth_cm) * 0.5), def.egg_face_cm)
		white.set_meta("real_depth_cm", def.egg_depth_cm)
		var yolk: MeshInstance3D = _egg_part("Yolk_%d" % side, "yolk", def.yolk_color, at + Vector3(0.0, 0.0, _cm(def.egg_depth_cm) * 0.35), Vector3(_cm(def.yolk_cm.x) * 0.5, _cm(def.yolk_cm.y) * 0.5, _cm(def.egg_depth_cm) * 0.5), def.yolk_cm)
		_yolks.append(yolk)
		_yolk_home.append(yolk.position)


func _egg_part(part_name: String, kind: String, color: Color, at: Vector3, radii: Vector3, real_cm: Vector2) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = part_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	piece.mesh = sphere
	piece.material_override = PrologueSetScript.material(color)
	piece.set_meta("kind", kind)
	piece.set_meta("real_cm", real_cm)
	_body.add_child(piece)
	piece.position = at
	piece.scale = radii
	_pieces.append(piece)
	return piece


## The solid block over the pan's inside, as high as the mass is now (set_rise follows it). Nothing but a wall: no area, no damage.
func _build_solid() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = Layers.WORLD
	_solid.collision_mask = 0
	_shape = BoxShape3D.new()
	_shape.size = Vector3(_inner_width, 0.02, _depth)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	shape_node.shape = _shape
	_solid.add_child(shape_node)
	add_child(_solid)
