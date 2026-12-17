extends Node3D
## The secret crawl passage (task 3c-iii-a2-6; data: hazards/crawl_passage_def.gd): a low dark space carved out of the loft block, under its floorboards.
##   IN        W on the top cabinet step, at the loft's face (the gap behind the drawers): he is in the crawl space. W at its left end: out again.
##   CRAWL     he walks in it as anywhere; the rat cannot get in, and does not see into it.
##   OUT       W at its right end: it comes out behind the nest, onto a lip at the hole's far edge. W on the lip: back in. From the lip he drops
##             into the hole (look_down, or walking off).
## The loft block's collider and picture are cut round the space once (the block stays for the map's life; this node is built anew each life).
## Node3D origin: the loft floor's left end. Groups "crawl_passages" and "hazards".

signal entered
signal left_out(where: String)

const DefScript := preload("res://hazards/crawl_passage_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const GameplayInputScript := preload("res://systems/gameplay_input.gd")
const LayersScript := preload("res://systems/layers.gd")


class Lip:
	extends StaticBody3D
	var top: float = 0.0

	func top_y() -> float:
		return top


@export var def: DefScript
## Game metres per real centimetre (the section builder sets it).
@export var m_per_cm: float = 0.1745

var enabled: bool = true
## Tests: him, on top of the group "player".
var target: Node3D = null

## The crawl space (metres): its ends, floor and ceiling; the step's top is the floor. The mouth's face, the lip's ends and top.
var void_left: float = 0.0
var void_right: float = 0.0
var floor_y: float = 0.0
var ceiling_y: float = 0.0
var mouth_x: float = 0.0
var lip_left: float = 0.0
var lip_right: float = 0.0
var lip_top: float = 0.0
var lip: Lip = null

var _built: bool = false


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("crawl_passages")


func set_enabled(on: bool) -> void:
	enabled = on


func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	if def == null:
		return
	var loft: Object = builder.call("platform", def.loft_platform_id)
	var step_at: Object = builder.call("platform", def.step_platform_id)
	var wall: Object = builder.call("platform", def.end_wall_platform_id)
	if loft == null or step_at == null or wall == null:
		push_warning("crawl passage: a platform of its data is missing")
		return
	var depth: float = float(builder.get("depth_m"))
	setup(float(loft.get("left")), float(loft.get("right")), float(loft.get("top")), float(step_at.get("top")), float(wall.get("left")), depth)
	var body: StaticBody3D = (builder.get("platform_nodes") as Dictionary).get(def.loft_platform_id) as StaticBody3D
	if body != null:
		carve(body, float(loft.get("left")), float(loft.get("right")), float(loft.get("top")), float(loft.get("thickness")), depth)


## The places, the lip and the dark behind the space. Tests call it without a builder.
func setup(loft_left: float, loft_right: float, loft_top: float, step_top: float, wall_left: float, depth: float) -> void:
	if _built or def == null:
		return
	_built = true
	var m: float = m_per_cm
	mouth_x = loft_left
	void_left = loft_left + def.mouth_wall_cm * m
	void_right = loft_right - def.end_margin_cm * m
	floor_y = step_top
	ceiling_y = step_top + def.height_cm * m
	lip_right = wall_left
	lip_left = wall_left - def.lip_width_cm * m
	lip_top = loft_top
	var origin: Vector3 = Vector3(loft_left, loft_top, 0.0)
	if is_inside_tree():
		global_position = origin
	else:
		position = origin
	var back: float = -depth * 0.5 - 0.06
	SetScript.add_mesh(self, "Dark", SetScript.box_mesh(Vector3(void_right - void_left, ceiling_y - floor_y, 0.1)), def.dark_color,
		Vector3((void_left + void_right) * 0.5, (floor_y + ceiling_y) * 0.5, back) - origin)
	# The gap behind the drawers: a dark slot beside the cabinet, behind the lane.
	SetScript.add_mesh(self, "Gap", SetScript.box_mesh(Vector3(2.0 * m, ceiling_y - floor_y, 0.1)), def.dark_color,
		Vector3(loft_left - 1.0 * m, (floor_y + ceiling_y) * 0.5, back) - origin)
	var thick: float = def.lip_thickness_cm * m
	lip = Lip.new()
	lip.name = "Lip"
	lip.top = lip_top
	lip.collision_layer = LayersScript.ONE_WAY
	lip.collision_mask = 0
	lip.add_to_group("one_way")
	lip.position = Vector3((lip_left + lip_right) * 0.5, lip_top - thick * 0.5, 0.0) - origin
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(lip_right - lip_left, thick, depth)
	shape.shape = box
	lip.add_child(shape)
	SetScript.add_mesh(lip, "Mesh", SetScript.box_mesh(box.size), def.lip_color, Vector3.ZERO)
	add_child(lip)


## Cuts the space out of the loft block: the boards over it, the block under it, the drawer front left of it and the solid right of it.
func carve(body: StaticBody3D, left: float, right: float, top: float, thickness: float, depth: float) -> void:
	if body.has_meta("crawl_carved"):
		return
	body.set_meta("crawl_carved", true)
	var color: Color = Color(0.2, 0.19, 0.18)
	var old_mesh: MeshInstance3D = body.get_node_or_null("Mesh") as MeshInstance3D
	if old_mesh != null:
		var mat: StandardMaterial3D = old_mesh.material_override as StandardMaterial3D
		if mat != null:
			color = mat.albedo_color
		body.remove_child(old_mesh)
		old_mesh.free()
	var bottom: float = top - thickness
	var parts: Array[Rect2] = [
		Rect2(left, ceiling_y, right - left, top - ceiling_y), # the floorboards
		Rect2(left, bottom, right - left, floor_y - bottom),
		Rect2(left, floor_y, void_left - left, ceiling_y - floor_y),
		Rect2(void_right, floor_y, right - void_right, ceiling_y - floor_y),
	]
	for i: int in parts.size():
		var part: Rect2 = parts[i]
		var shape_node: CollisionShape3D = body.get_node("CollisionShape3D") as CollisionShape3D if i == 0 else CollisionShape3D.new()
		if i > 0:
			shape_node.name = "CrawlShape%d" % i
			body.add_child(shape_node)
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(part.size.x, part.size.y, depth)
		shape_node.shape = box
		shape_node.position = Vector3(part.get_center().x, part.get_center().y, 0.0) - body.position
		SetScript.add_mesh(body, "Mesh" if i == 0 else "Mesh%d" % i, SetScript.box_mesh(box.size), color, shape_node.position)


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _half(node: Node3D) -> float:
	var value: Variant = node.get("body_half_height")
	return float(value) if value != null else 0.32


func _him() -> Node3D:
	if target != null and is_instance_valid(target):
		return target
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


func _physics_process(_delta: float) -> void:
	if enabled and _built and GameplayInputScript.just_pressed(&"look_up"):
		press()


## Where he is for the passage: "mouth" (on the step at the loft's face), "left" or "right" (inside, at an end), "inside", "lip" or "".
func where(him: Node3D) -> String:
	if him == null or him.get("held_by") != null or not bool(him.get("grounded")):
		return ""
	var at: Vector3 = _pos(him)
	var feet: float = at.y - _half(him)
	var reach: float = def.use_reach_cm * m_per_cm
	if absf(feet - lip_top) <= 0.15 and at.x >= lip_left - 0.3 and at.x <= lip_right:
		return "lip"
	if absf(feet - floor_y) > 0.15:
		return ""
	if at.x < mouth_x:
		return "mouth" if at.x >= mouth_x - reach else ""
	if at.x > void_right:
		return ""
	if at.x - void_left <= reach:
		return "left"
	if void_right - at.x <= reach:
		return "right"
	return "inside"


## W.
func press() -> void:
	if not enabled or not _built:
		return
	var him: Node3D = _him()
	var half_width: float = 0.34
	match where(him):
		"mouth":
			_move(him, void_left + half_width, floor_y)
			entered.emit()
		"left":
			_move(him, mouth_x - half_width - 0.05, floor_y)
			left_out.emit("cabinet")
		"right":
			_move(him, (lip_left + lip_right) * 0.5, lip_top)
			left_out.emit("lip")
		"lip":
			_move(him, void_right - half_width, floor_y)
			entered.emit()


func _move(him: Node3D, x: float, feet: float) -> void:
	var at: Vector3 = Vector3(x, feet + _half(him) + 0.01, _pos(him).z)
	if him.is_inside_tree():
		him.global_position = at
		him.reset_physics_interpolation()
	else:
		him.position = at
	if him.get("velocity") != null:
		him.set("velocity", Vector3.ZERO)
