extends Node3D
## What is left when the boss is beaten (task 3c-iii-b2b-2; BossStandInDef): a cracked cheese crust in the pan and loose rice cakes spilled beside it on the counter and the range's
## flat top, and a trigger zone over the spill. The zone is armed only while GameState.boss_defeated is true; walking into it emits `triggered` once (KitchenArena turns that into
## cutscene_requested("delivery")). Unarmed it does nothing. A picture and a rectangle: no collision object, no damage. World coordinates, like the cooking.

const DefScript := preload("res://hazards/boss_stand_in_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")
const PrologueSetScript := preload("res://prologue/prologue_set.gd")

signal triggered

var def: DefScript
var enabled: bool = true
## True once the zone has fired (it fires once).
var fired: bool = false
## Tests: him, instead of the node of the group "player".
var target: Node3D = null

var _game_state: Object = null
var _zone: Rect2 = Rect2()
var _surface_y: float = 0.0
var _pieces: Array[MeshInstance3D] = []
var _crust: Array[MeshInstance3D] = []
var _showing: bool = false
var _m: float = 0.1745


## Built once the section is out. The picture starts hidden; `show_defeat(true)` shows it.
func build(builder: Node, arena_def: ArenaDefScript, boss_def: DefScript, game_state: Object) -> bool:
	def = boss_def
	_game_state = game_state
	var counter: Object = builder.call("platform", arena_def.counter_platform_id)
	var stove: Object = builder.call("platform", arena_def.stove_platform_id)
	var base: Object = builder.call("platform", arena_def.pan_base_id)
	var wall_l: Object = builder.call("platform", arena_def.pan_wall_left_id)
	var wall_r: Object = builder.call("platform", arena_def.pan_wall_right_id)
	if def == null or counter == null or stove == null or base == null or wall_l == null or wall_r == null:
		return false
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("hazards")
	_m = float(builder.get("m_per_cm"))
	var depth: float = float(builder.get("depth_m"))
	_surface_y = float(stove.get("top"))
	var seam: float = float(stove.get("left"))
	var left: float = seam - def.spill_left_of_seam_cm * _m
	var right: float = minf(seam + def.spill_right_of_seam_cm * _m, float(wall_l.get("left")) - 0.1)
	_zone = Rect2(left, _surface_y - 0.4, right - left, def.spill_zone_height_m + 0.4)
	# The crust: plates side by side over the sauce, with a crack between each, each a little tilted.
	var inner_left: float = float(wall_l.get("right"))
	var inner_right: float = float(wall_r.get("left"))
	var sauce_top: float = float(base.get("top")) + arena_def.sauce_depth_cm * _m
	var crack: float = def.crack_gap_cm * _m
	var count: int = maxi(def.crust_piece_count, 1)
	var plate_w: float = ((inner_right - inner_left) - crack * float(count + 1)) / float(count)
	var thick: float = def.crust_thickness_cm * _m
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = def.piece_seed
	for i: int in count:
		var x: float = inner_left + crack + plate_w * 0.5 + float(i) * (plate_w + crack)
		var plate: MeshInstance3D = _blob("Crust_%d" % i, def.crust_color.darkened(rng.randf_range(0.0, 0.15)), Vector3(plate_w * 0.5, thick * 0.5, depth * 0.4),
			Vector3(x, sauce_top + thick * 0.2, 0.0))
		plate.rotation.z = deg_to_rad(rng.randf_range(-def.crust_tilt_deg, def.crust_tilt_deg))
		plate.set_meta("kind", "crust")
		_crust.append(plate)
	# The spill: loose rice cakes lying along the surface, some on top of others.
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = def.tteok_diameter_cm * _m * 0.5
	mesh.height = def.tteok_length_cm * _m
	mesh.radial_segments = 10
	mesh.rings = 4
	var radius: float = mesh.radius
	for i: int in def.spill_count:
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.name = "Spill_%d" % i
		piece.mesh = mesh
		piece.material_override = PrologueSetScript.material(def.tteok_color.darkened(rng.randf_range(0.0, 0.1)))
		piece.set_meta("kind", "spill")
		piece.set_meta("real_cm", Vector2(def.tteok_length_cm, def.tteok_diameter_cm))
		add_child(piece)
		var layer: int = floori(float(i) / 10.0)
		var x: float = rng.randf_range(left + 0.6, right - 0.6)
		var z: float = rng.randf_range(-depth * 0.4, depth * 0.4)
		piece.position = Vector3(x, _surface_y + radius + float(layer) * radius * 1.8, z)
		# lying: its long axis mostly along x, turned about the vertical a little, a few tipped over each other
		piece.basis = Basis(Vector3.UP, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.FORWARD, PI * 0.5 + rng.randf_range(-0.25, 0.25))
		_pieces.append(piece)
	show_defeat(false)
	return true


func _blob(blob_name: String, color: Color, radii: Vector3, at: Vector3) -> MeshInstance3D:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = blob_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	mesh.mesh = sphere
	mesh.material_override = PrologueSetScript.material(color)
	add_child(mesh)
	mesh.position = at
	mesh.scale = radii
	return mesh


func set_enabled(on: bool) -> void:
	enabled = on


## The defeated picture is shown (the crust and the spill) or hidden.
func show_defeat(on: bool) -> void:
	_showing = on
	for node: MeshInstance3D in _pieces:
		node.visible = on
	for node: MeshInstance3D in _crust:
		node.visible = on


func showing() -> bool:
	return _showing


func crust() -> Array[MeshInstance3D]:
	return _crust


func spill() -> Array[MeshInstance3D]:
	return _pieces


## The trigger over the spill: x from the spill's left to its right, y from just under the surface up the zone's height.
func zone() -> Rect2:
	return _zone


## Armed only while the boss is beaten (and not already fired).
func armed() -> bool:
	return enabled and not fired and _game_state != null and bool(_game_state.get("boss_defeated"))


func _player() -> Node3D:
	if target != null:
		return target
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _physics_process(_delta: float) -> void:
	if not armed():
		return
	var body: Node3D = _player()
	if body == null or String(body.call("state_name")) == "dead" or body.get("held_by") != null or bool(body.get("controlled")):
		return
	var feet: Vector2 = Vector2(body.global_position.x, body.global_position.y - float(body.get("body_half_height")))
	if _zone.has_point(feet):
		fired = true
		triggered.emit()
