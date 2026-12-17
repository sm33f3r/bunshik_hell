extends Node3D
## 찜기 (steamer). EVERY 찜기 is a solid, standable prop: a stack of boxes (JjigiDef.parts, bottom up; the last
## is the lid) he can hop onto, and walk on. He works it by standing ON THE LID and pressing look_up (W / stick
## up); pressing it anywhere else does nothing. ONE full heal and ONE auto-save, once per save: it becomes the
## respawn point (he comes back standing on the lid), its steam stops for good and it looks used. After that
## it does nothing. The steam is harmless: it rises through the lid while the 찜기 is unused, billows when he
## uses it, and never comes back (also not after a load, when the id is in the save's used list).
## The kind is data (JjigiDef); the unique id and the place come from the map layout (JjigiPlacement).
## The test room's 찜기 use def.debug_unlimited: usable again and again.
##
## It saves through SaveSystem (the autoload, or `save_system` when a test injects one). A debug-only start
## (--start-at to a debug_only checkpoint) still moves the respawn point but never writes the save.
##
## Node names: Base (StaticBody3D, world layer) with Part_<id> meshes and Shape_<id> boxes, Lid (the lid mesh
## inside Base), UseZone (Area3D over the lid), Prompt, Puff, Steam.

const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")
const JjigiDefScript := preload("res://items/jjigi_def.gd")
const JjigiPartDefScript := preload("res://items/jjigi_part_def.gd")
const Layers := preload("res://systems/layers.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")

## Unique and stable: the save remembers "used" by this id.
@export var steamer_id: String = ""
@export var def: JjigiDefScript
## Game metres per real centimetre of the parts' sizes (the section builder sets it; 0.01 = 1 cm is 1 cm, the test room).
@export var m_per_cm: float = 0.01
## The lane's depth (m): the body is never deeper than this.
@export var lane_depth_m: float = 0.8

var game_state: GameStateScript
var save_system: SaveSystemScript

var _zone: Area3D
var _base: StaticBody3D
var _lid_mesh: MeshInstance3D
var _parts: Array[Dictionary] = [] # {"def", "mesh", "material", "bottom", "top"} in metres above the node's origin
var _lid_material: StandardMaterial3D
var _puff: MeshInstance3D
var _puff_material: StandardMaterial3D
var _prompt: Label3D
var _steam: CPUParticles3D
var _tween: Tween
var _depth_m: float = 0.0
var _enabled: bool = true
var _flame: Node3D
var _flame_t: float = 0.0


func _ready() -> void:
	# Not while the game is paused: W is also "up" in the menus. (The map builds it under MapFlow,
	# which always runs.)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("jjigi")
	if def == null:
		def = JjigiDefScript.new()
	_build_body()
	_build_zone()
	_build_extras()
	_build_flame()
	_build_steam()
	if game_state == null:
		game_state = get_node_or_null("/root/GameState") as GameStateScript
	if game_state != null:
		game_state.checkpoint_changed.connect(_on_state_changed)
		game_state.jjigi_used.connect(_on_state_changed)
	_refresh_look()


func _physics_process(delta: float) -> void:
	if _enabled:
		_flicker(delta)
	if _zone == null or game_state == null or not _enabled:
		return
	var near: bool = standing_on_lid()
	if _prompt != null:
		_prompt.visible = near and not is_spent()
	if near and GameplayInputScript.just_pressed(&"look_up"):
		activate(game_state)


## Everything it does is on or off (the section's pieces, like every hazard: off, nothing counts and nothing moves).
## Off: the zone does not work, the steam and the puff stand still.
func set_enabled(on: bool) -> void:
	_enabled = on
	if _steam != null:
		_steam.speed_scale = 1.0 if on else 0.0
	if _tween != null and _tween.is_valid():
		if on:
			_tween.play()
		else:
			_tween.pause()
	if not on and _prompt != null:
		_prompt.visible = false


func is_enabled() -> bool:
	return _enabled


func _def() -> JjigiDefScript:
	if def == null:
		def = JjigiDefScript.new()
	return def


## True while the player stands on the lid: in its zone, on the ground, feet level with the lid's top.
func standing_on_lid() -> bool:
	if _zone == null:
		return false
	var lid_y: float = lid_top_y()
	for body: Node3D in _zone.get_overlapping_bodies():
		if not body.is_in_group("player") or not bool(body.get("grounded")):
			continue
		var feet: float = body.global_position.y - float(body.get("body_half_height"))
		if feet >= lid_y - _def().feet_tolerance_m:
			return true
	return false


## The top of the lid above this node's origin (metres), and in the world.
func lid_top_m() -> float:
	return _def().lid_top_cm() * m_per_cm


func lid_top_y() -> float:
	return (global_position.y if is_inside_tree() else position.y) + lid_top_m()


## Where he appears on respawn: standing on the lid, in the middle.
func spawn_point() -> Vector3:
	var at: Vector3 = global_position if is_inside_tree() else position
	return at + Vector3(0.0, lid_top_m() + _def().respawn_lift_m, 0.0)


## The x range of the body at its widest, and of the lid (world, metres).
func body_span() -> Vector2:
	var x: float = global_position.x if is_inside_tree() else position.x
	var half: float = _def().widest_cm() * m_per_cm * 0.5
	return Vector2(x - half, x + half)


func lid_span() -> Vector2:
	var x: float = global_position.x if is_inside_tree() else position.x
	var half: float = _def().lid_width_cm() * m_per_cm * 0.5
	return Vector2(x - half, x + half)


## The climb, metres: each rise he has to make, from the floor to the first top, then top to top, up to the lid.
func rises_m() -> Array[float]:
	var out: Array[float] = []
	for cm: float in _def().rises_cm():
		out.append(cm * m_per_cm)
	return out


## The tops he can stand on, as surfaces for a hopping enemy's route: each bare ledge and the lid, solid down to what the
## 찜기 stands on.
func route_surfaces() -> Array[HopRouteScript.Surface]:
	var out: Array[HopRouteScript.Surface] = []
	var at: Vector3 = global_position if is_inside_tree() else position
	for surface: Vector3 in _def().surfaces_cm():
		out.append(HopRouteScript.Surface.new(at.x + surface.x * m_per_cm, at.x + surface.y * m_per_cm,
			at.y + surface.z * m_per_cm, surface.z * m_per_cm))
	return out


## True once it has given its heal and save and will not give them again (never for a debug_unlimited one).
func is_spent() -> bool:
	return game_state != null and game_state.is_jjigi_used(steamer_id) and not _def().provides(true)


## True while the steam is rising.
func steam_on() -> bool:
	return _steam != null and _steam.emitting


## Full heal + auto-save + respawn point, the first time only. False (nothing happened) if refused:
## the 떡 is dead, or it was used already. (Where he stands is the caller's business: _physics_process only
## calls it with him on the lid.)
func activate(state: GameStateScript) -> bool:
	if state == null or state.is_dead():
		return false
	var again: bool = _def().provides(true) # what a second use would be allowed to do
	if state.is_jjigi_used(steamer_id) and not again:
		return false
	if not state.use_jjigi(steamer_id, spawn_point(), again):
		return false
	if _def().saves and not state.debug_only_start:
		_save(state)
	_play_feedback()
	_refresh_look()
	return true


func _save(state: GameStateScript) -> void:
	var system: SaveSystemScript = save_system
	if system == null and is_inside_tree():
		system = get_node_or_null("/root/SaveSystem") as SaveSystemScript
	if system == null:
		return
	if not system.save_game(state):
		push_warning("찜기 %s: the save failed (%s)" % [steamer_id, system.last_error])


func _on_state_changed(_id: String) -> void:
	_refresh_look()


# --- Body ---------------------------------------------------------------------------------------------

func _build_body() -> void:
	_depth_m = _def().depth_cm * m_per_cm if _def().depth_cm > 0.0 else _def().widest_cm() * m_per_cm
	if lane_depth_m > 0.0:
		_depth_m = minf(_depth_m, lane_depth_m)
	_base = StaticBody3D.new()
	_base.name = "Base"
	_base.collision_layer = Layers.WORLD
	_base.collision_mask = 0
	add_child(_base)
	var bottom: float = 0.0
	for part: JjigiPartDefScript in _def().built_parts():
		var width: float = part.width_cm * m_per_cm
		var height: float = part.height_cm * m_per_cm
		var size: Vector3 = Vector3(width, height, _depth_m)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.name = "Shape_%s" % part.id
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = Vector3(0.0, bottom + height * 0.5, 0.0)
		_base.add_child(shape)
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = "Lid" if part.is_lid else "Part_%s" % part.id
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = size
		mesh.mesh = box_mesh
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.roughness = 0.2 if part.is_lid else 0.7
		material.albedo_color = _def().lid_color if part.is_lid else part.color
		mesh.material_override = material
		mesh.position = shape.position
		_base.add_child(mesh)
		if part.is_lid:
			_lid_mesh = mesh
			_lid_material = material
		_parts.append({"def": part, "mesh": mesh, "material": material, "bottom": bottom, "top": bottom + height})
		bottom += height


func _build_zone() -> void:
	_zone = Area3D.new()
	_zone.name = "UseZone"
	_zone.collision_layer = 0
	_zone.collision_mask = Layers.PLAYER
	_zone.monitorable = false
	add_child(_zone)
	var below: float = _def().zone_below_m
	var height: float = below + _def().zone_height_m
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(_def().lid_width_cm() * m_per_cm, height, _depth_m)
	shape.shape = box
	shape.position = Vector3(0.0, lid_top_m() - below + height * 0.5, 0.0)
	_zone.add_child(shape)


func _build_extras() -> void:
	var lid_width: float = _def().lid_width_cm() * m_per_cm
	_prompt = Label3D.new()
	_prompt.name = "Prompt"
	_prompt.text = _def().prompt_text
	_prompt.visible = false
	_prompt.pixel_size = _def().prompt_pixel_size
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 96
	_prompt.position = Vector3(0.0, lid_top_m() + _def().zone_height_m + 0.4, 0.0)
	add_child(_prompt)
	_puff = MeshInstance3D.new()
	_puff.name = "Puff"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.radius = maxf(lid_width, 0.5) * 0.5
	sphere.height = maxf(lid_width, 0.5)
	_puff.mesh = sphere
	_puff_material = StandardMaterial3D.new()
	_puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_material.albedo_color = Color(1, 1, 1, 0.8)
	_puff.material_override = _puff_material
	_puff.position = Vector3(0.0, lid_top_m() + sphere.height * 0.3, 0.0)
	_puff.visible = false
	add_child(_puff)


## The flame of the 부르스타: a row of blue tongues along the burner part's front face (a picture on the burner's collider, flush with the lane's front edge).
## It never goes out: not when the 찜기 is used (that only dulls the body and the lid).
func _build_flame() -> void:
	if not _def().has_flame():
		return
	_flame = Node3D.new()
	_flame.name = "Flame"
	_base.add_child(_flame)
	var bottom: float = 0.0
	for entry: Dictionary in _parts:
		var part: JjigiPartDefScript = entry["def"]
		if part.id == _def().flame_part_id:
			bottom = float(entry["bottom"])
			break
	var width: float = 0.0
	for part: JjigiPartDefScript in _def().built_parts():
		if part.id == _def().flame_part_id:
			width = part.width_cm * m_per_cm
	var count: int = maxi(_def().flame_tongues, 1)
	var tongue: float = _def().flame_height_cm * m_per_cm
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _def().flame_color
	for i: int in count:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = "Tongue%d" % i
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(width / float(count) * 0.5, tongue, tongue * 0.3)
		mesh.mesh = box
		mesh.material_override = material
		mesh.position = Vector3((float(i) + 0.5) / float(count) * width - width * 0.5, bottom + tongue * 0.6, _depth_m * 0.5 + tongue * 0.1)
		_flame.add_child(mesh)


## True while the flame burns: always, once the 찜기 has a flame (also after it is used).
func flame_lit() -> bool:
	return _flame != null


## The fear zone of the flame in metres (x from..to, y from..to), or an empty rectangle when there is none. Where it stands is read from the node.
func fear_zone() -> Rect2:
	if _flame == null:
		return Rect2()
	var at: Vector3 = global_position if is_inside_tree() else position
	return _def().fear_rect(at.x, at.y, m_per_cm)


## The tongues waver (scale only; it stands still while switched off or paused).
func _flicker(delta: float) -> void:
	if _flame == null:
		return
	_flame_t += delta
	var i: int = 0
	for child: Node in _flame.get_children():
		(child as Node3D).scale.y = 1.0 + 0.25 * sin(_flame_t * 14.0 + float(i) * 1.7)
		i += 1


func _build_steam() -> void:
	_steam = CPUParticles3D.new()
	_steam.name = "Steam"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = _def().steam_puff_size_m * 0.5
	sphere.height = _def().steam_puff_size_m
	sphere.radial_segments = 8
	sphere.rings = 4
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _def().steam_color
	sphere.material = material
	_steam.mesh = sphere
	_steam.amount = maxi(_def().steam_amount, 1)
	_steam.lifetime = maxf(_def().steam_lifetime_s, 0.1)
	_steam.direction = Vector3.UP
	_steam.spread = 12.0
	_steam.gravity = Vector3.ZERO
	_steam.initial_velocity_min = _def().steam_rise_mps * 0.7
	_steam.initial_velocity_max = _def().steam_rise_mps
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var spread: float = _def().lid_width_cm() * m_per_cm * 0.5 * _def().steam_spread_fraction
	_steam.emission_box_extents = Vector3(spread, 0.02, minf(spread, _depth_m * 0.5))
	# Out of the lid: it starts inside the lid's slab and rises through it.
	var lid_part: JjigiPartDefScript = _def().built_parts()[-1]
	_steam.position = Vector3(0.0, lid_top_m() - lid_part.height_cm * m_per_cm * 0.5, 0.0)
	_steam.emitting = true
	add_child(_steam)


## Unused: steam, a lit lid and the prompt. Used: no steam, a dull lid and a dark body.
func _refresh_look() -> void:
	var spent: bool = is_spent()
	if _steam != null:
		_steam.emitting = not spent
		_steam.visible = not spent
	if _prompt != null and spent:
		_prompt.visible = false
	var d: JjigiDefScript = _def()
	for entry: Dictionary in _parts:
		var part: JjigiPartDefScript = entry["def"]
		if part.is_lid:
			continue
		(entry["material"] as StandardMaterial3D).albedo_color = part.color.lerp(d.used_body_color, d.used_blend) if spent else part.color
	if _lid_material != null:
		var lid: Color = d.used_lid_color if spent else d.lid_color
		_lid_material.albedo_color = lid
		_lid_material.emission = lid
		_lid_material.emission_enabled = true
		var is_point: bool = game_state != null and game_state.checkpoint_id == steamer_id
		_lid_material.emission_energy_multiplier = d.used_glow if spent else (d.active_glow if is_point else d.idle_glow)


func _play_feedback() -> void:
	if not is_inside_tree() or _puff == null or _puff_material == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_puff.visible = true
	_puff.scale = Vector3.ONE * 0.3
	_puff_material.albedo_color.a = 0.8
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_puff, "scale", Vector3.ONE * 1.8, _def().feedback_time)
	_tween.tween_property(_puff_material, "albedo_color:a", 0.0, _def().feedback_time)
	_tween.chain().tween_callback(func() -> void: _puff.visible = false)
	if not _enabled:
		_tween.pause()
