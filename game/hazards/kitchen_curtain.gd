extends Node3D
## The K4 curtain doorway (KitchenCurtainDef): a human-size kitchen doorway in the wall between the stove line and the fryer
## room, cloth strips hanging from its top. Nothing here is a collider: he, a 라면 or a 튀김 walks through with no button, and a
## chase carries on. Where a body pushes through, the strips swing with its speed and spring back, settling behind it.
## The OCCLUDER, a dark panel in front of the fryer room, hides the room until he is partway through (reveal_at_cm past the
## doorway's middle), then fades out over fade_s and stays gone for the life.
## Seen from the side the doorway is the wall's cut: the wall behind the opening and above the lintel (pictures behind the
## lane or high over it), the strips hanging in the opening (they reach across the lane). The node's origin is the middle of
## the doorway on the floor; it is a spawn of its section, built anew each life. Its clock is `step`.

signal revealed

const CurtainDefScript := preload("res://hazards/kitchen_curtain_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

@export var def: CurtainDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

## The doorway's middle (world x), the floor, the strips' top and bottom.
var center_x: float = 0.0
var floor_y: float = 0.0
var lintel_y: float = 0.0
var strip_bottom_y: float = 0.0
## Each strip: its swing (radians, + = bottom to the right) and its speed.
var angles: Array[float] = []
var spins: Array[float] = []
## How opaque the occluder is (1 hidden .. 0 revealed), and whether the reveal has started.
var cover: float = 1.0
var revealing: bool = false
var enabled: bool = true
## Ticks a body was pushing through the strips (tests).
var contacts: int = 0
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

var _built: bool = false
var _strips: Array[Node3D] = []
var _strip_z: Array[float] = []
var _lane_depth: float = 7.0
var _occluder: MeshInstance3D
var _occluder_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("curtains")


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out: the room's floor and its back wall from the layout.
func bind_section(builder: Node, section_id: String, _life: int) -> void:
	var room: Object = builder.call("platform", def.room_platform_id)
	var room_right: float = float(room.get("right")) if room != null else global_position.x + 40.0
	var back_gap: float = 111.0
	var layout: Resource = builder.get("layout")
	var section: Resource = layout.call("section", section_id) if layout != null else null
	if section != null and not (section.get("back_walls") as Array).is_empty():
		back_gap = float((section.get("back_walls") as Array)[0].get("gap_cm"))
	setup(global_position.x, float(builder.call("floor_top_at", global_position.x)), float(builder.get("depth_m")), room_right, back_gap)


## Builds it at these world places. `back_gap_cm`: the room's back wall stands this far behind the lane. Tests call it
## without a scene.
func setup(p_center_x: float, p_floor_y: float, lane_depth: float, room_right_x: float, back_gap_cm: float = 111.0) -> void:
	if _built or def == null:
		return
	_built = true
	m_per_cm = _scale()
	center_x = p_center_x
	floor_y = p_floor_y
	_lane_depth = lane_depth
	lintel_y = floor_y + _cm(def.height_cm)
	strip_bottom_y = lintel_y - _cm(def.strip_length_cm)
	if is_inside_tree():
		global_position = Vector3(center_x, floor_y, 0.0)
	else:
		position = Vector3(center_x, floor_y, 0.0)
	_build_wall(back_gap_cm)
	_build_strips()
	_build_occluder(room_right_x)


func set_player(player: Node3D) -> void:
	target_player = player


## The strips and the occluder on or off: off, nothing sways or fades.
func set_enabled(on: bool) -> void:
	enabled = on


func _physics_process(delta: float) -> void:
	step(delta)


# --- The clock --------------------------------------------------------------------------------------------

func step(delta: float) -> void:
	if not _built or not enabled:
		return
	var player: Node3D = _find_player()
	_step_strips(delta, player)
	_step_reveal(delta, player)


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


## The bodies that may push through now: him and every enemy.
func _bodies(player: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if player != null:
		out.append(player)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			var enemy: Node3D = node as Node3D
			if enemy != null and bool(enemy.get("alive")):
				out.append(enemy)
	return out


## Half its width, bottom and top (world): from what it says about itself, else a small default.
func _extent(body: Node3D) -> Vector3:
	var at: Vector3 = _pos(body)
	var half: float = 0.4
	if body.has_method("half_width"):
		half = float(body.call("half_width"))
	elif body.has_method("body_size"):
		half = (body.call("body_size") as Vector2).x * 0.5
	var bottom: float = at.y
	var top: float = at.y + 0.6
	var half_h: Variant = body.get("body_half_height")
	if half_h != null:
		bottom = at.y - float(half_h)
		top = at.y + float(half_h)
		half = maxf(half, float(half_h) * 1.4)
	elif body.has_method("top_y"):
		top = float(body.call("top_y")) if body.is_inside_tree() else at.y + float(body.get("body_height"))
	return Vector3(half, bottom, top)


## Is this body pushing through the strips now?
func pushing(body: Node3D) -> bool:
	var ext: Vector3 = _extent(body)
	var x: float = _pos(body).x
	return absf(x - center_x) <= ext.x + _cm(def.strip_thickness_cm) * 0.5 and ext.z > strip_bottom_y and ext.y < lintel_y


func _step_strips(delta: float, player: Node3D) -> void:
	var push: Array[float] = []
	push.resize(_strips.size())
	push.fill(0.0)
	var pushed: bool = false
	for body: Node3D in _bodies(player):
		if not pushing(body):
			continue
		pushed = true
		var vx: float = 0.0
		if body is CharacterBody3D:
			vx = (body as CharacterBody3D).velocity.x
		for i: int in _strips.size():
			push[i] += vx * _weight(i)
	if pushed:
		contacts += 1
	var limit: float = deg_to_rad(def.max_angle_deg)
	for i: int in _strips.size():
		var a: float = angles[i]
		var w: float = spins[i]
		w += (push[i] * def.push - def.stiffness * a - def.damping * w) * delta
		a = clampf(a + w * delta, -limit, limit)
		if absf(a) >= limit:
			w = 0.0
		angles[i] = a
		spins[i] = w
		_strips[i].rotation.z = a # + swings the bottom toward +x


## How much a push in the lane moves strip i: fully inside the lane, less the further behind it.
func _weight(i: int) -> float:
	var z: float = absf(_strip_z[i])
	var half: float = _lane_depth * 0.5
	if z <= half:
		return 1.0
	return clampf(1.0 - (z - half) / maxf(half * 2.0, 0.01), 0.15, 1.0)


## The furthest any strip has swung (radians).
func max_swing() -> float:
	var out: float = 0.0
	for a: float in angles:
		out = maxf(out, absf(a))
	return out


func _step_reveal(delta: float, player: Node3D) -> void:
	if not revealing and player != null and _pos(player).x >= center_x + _cm(def.reveal_at_cm):
		revealing = true
		revealed.emit()
	if revealing and cover > 0.0:
		cover = maxf(cover - delta / maxf(def.fade_s, 0.01), 0.0)
		_apply_cover()


func _apply_cover() -> void:
	if _occluder_mat != null:
		_occluder_mat.albedo_color.a = cover
	if _occluder != null:
		_occluder.visible = cover > 0.0


func is_hidden() -> bool:
	return cover >= 1.0


# --- The picture ----------------------------------------------------------------------------------------------

## The wall the doorway is cut in: behind the opening (from the opening's back edge to the room's back wall) and above the
## lintel up to the ceiling, with a frame round the opening. All pictures, behind the lane or high over it.
func _build_wall(back_gap_cm: float) -> void:
	var thick: float = _cm(def.wall_cm)
	var lane_front: float = _lane_depth * 0.5
	var open_back: float = lane_front - _cm(def.width_cm)
	var wall_back: float = -_lane_depth * 0.5 - _cm(back_gap_cm)
	var ceiling: float = _cm(def.ceiling_cm)
	var height: float = _cm(def.height_cm)
	if open_back > wall_back:
		var d: float = open_back - wall_back
		SetScript.add_mesh(self, "WallBehind", SetScript.box_mesh(Vector3(thick, ceiling, d)), def.wall_color,
			Vector3(0.0, ceiling * 0.5, wall_back + d * 0.5))
	var front_d: float = lane_front - wall_back
	SetScript.add_mesh(self, "WallAbove", SetScript.box_mesh(Vector3(thick, ceiling - height, front_d)), def.wall_color,
		Vector3(0.0, height + (ceiling - height) * 0.5, wall_back + front_d * 0.5))
	var trim: float = _cm(4.0)
	SetScript.add_mesh(self, "Lintel", SetScript.box_mesh(Vector3(thick + trim, trim, _cm(def.width_cm))), def.frame_color,
		Vector3(0.0, height - trim * 0.5, open_back + _cm(def.width_cm) * 0.5))
	SetScript.add_mesh(self, "Jamb", SetScript.box_mesh(Vector3(thick + trim, height, trim)), def.frame_color,
		Vector3(0.0, height * 0.5, open_back + trim * 0.5))
	# The curtain rod under the lintel.
	SetScript.add_mesh(self, "Rod", SetScript.box_mesh(Vector3(_cm(2.0), _cm(2.0), _cm(def.width_cm))), def.frame_color.darkened(0.3),
		Vector3(0.0, height - trim - _cm(1.0), open_back + _cm(def.width_cm) * 0.5))


## The strips, side by side across the opening, each hanging from a pivot at the lintel.
func _build_strips() -> void:
	var count: int = maxi(def.strip_count, 1)
	var width: float = _cm(def.width_cm)
	var lane_front: float = _lane_depth * 0.5
	var each: float = width / float(count)
	var length: float = _cm(def.strip_length_cm)
	for i: int in count:
		var pivot: Node3D = Node3D.new()
		pivot.name = "Strip%d" % i
		var z: float = lane_front - each * (float(i) + 0.5)
		pivot.position = Vector3(0.0, lintel_y - floor_y - _cm(4.0), z)
		add_child(pivot)
		var color: Color = def.strip_colors[i % def.strip_colors.size()] if not def.strip_colors.is_empty() else Color(0.2, 0.3, 0.5)
		SetScript.add_mesh(pivot, "Cloth", SetScript.box_mesh(Vector3(_cm(def.strip_thickness_cm), length, maxf(each - _cm(def.strip_gap_cm), 0.05))),
			color, Vector3(0.0, -length * 0.5, 0.0))
		_strips.append(pivot)
		_strip_z.append(z)
		angles.append(0.0)
		spins.append(0.0)


## The dark panel in front of the fryer room, from the doorway's far face to the room's end (plus a little), floor to ceiling.
func _build_occluder(room_right_x: float) -> void:
	var from: float = _cm(def.wall_cm) * 0.5
	var to: float = room_right_x - center_x + def.occluder_extra_m
	var height: float = _cm(def.ceiling_cm) + 6.0
	var z: float = _lane_depth * 0.5 + 0.3
	_occluder_mat = StandardMaterial3D.new()
	_occluder_mat.albedo_color = def.occluder_color
	_occluder_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_occluder_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_occluder = MeshInstance3D.new()
	_occluder.name = "Occluder"
	_occluder.mesh = SetScript.box_mesh(Vector3(to - from, height, 0.2))
	_occluder.material_override = _occluder_mat
	_occluder.position = Vector3((from + to) * 0.5, height * 0.5 - 4.0, z)
	add_child(_occluder)
	_apply_cover()
