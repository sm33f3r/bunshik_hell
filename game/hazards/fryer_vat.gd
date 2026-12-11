extends Node3D
## One vat of the K4 fryer (hazards/fryer.gd): the space between two rims, full of hot oil to `oil_y`. Under the oil a
## solid block (the tank, down to the stand) whose top, a little under the oil's surface, is where a body floats: he stands
## in the oil as on a floor and jumps out with his full jump. The oil is a picture (see-through), the bubble cluster is the
## spawner's telegraph. The fryer's clock does the burning and the re-frying; this node answers where the oil is.
## The node stays at the world origin; every place here is a world coordinate.

const FryerDefScript := preload("res://hazards/fryer_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const Layers := preload("res://systems/layers.gd")

## A body with its feet this little above the oil's surface is still in it (metres).
const IN_BAND_M: float = 0.05

var index: int = 0
var left_x: float = 0.0
var right_x: float = 0.0
## The rim top, the oil's surface, the surface he floats at, the stand's top (the tank's bottom).
var rim_y: float = 0.0
var oil_y: float = 0.0
var float_y: float = 0.0
var bottom_y: float = 0.0
## false: the bubbles hold still (set_enabled).
var enabled: bool = true
## Seconds of telegraph left (0 = no bubbles).
var bubbles_left: float = 0.0
var bubble_x: float = 0.0

var _bubbles: Node3D
var _clock: float = 0.0
var _spread: float = 1.0


## Builds the tank, the oil and the bubbles. `lane_depth`: the character lane's depth; `back_depth`: the fryer behind it.
func setup(p_index: int, p_left: float, p_right: float, p_rim_y: float, def: FryerDefScript, m_per_cm: float, lane_depth: float, back_depth: float) -> void:
	index = p_index
	left_x = p_left
	right_x = p_right
	rim_y = p_rim_y
	oil_y = rim_y - def.oil_below_rim_cm * m_per_cm
	float_y = rim_y - def.float_drop_cm() * m_per_cm
	bottom_y = rim_y - def.body_height_cm * m_per_cm
	name = "Vat%d" % index
	var width: float = right_x - left_x
	var mid: float = (left_x + right_x) * 0.5
	# The tank under the oil: solid in the lane, its top the float surface.
	var tank: StaticBody3D = StaticBody3D.new()
	tank.name = "Tank"
	tank.collision_layer = Layers.WORLD
	tank.collision_mask = 0
	var h: float = maxf(float_y - bottom_y, 0.1)
	tank.position = Vector3(mid, bottom_y + h * 0.5, 0.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, h, lane_depth)
	shape.shape = box
	tank.add_child(shape)
	add_child(tank)
	# The oil: from the surface down, the whole depth of the fryer (in the lane and behind it), see-through over him.
	var depth: float = lane_depth + back_depth
	var deep: float = def.oil_depth_cm * m_per_cm
	var z_mid: float = lane_depth * 0.5 - depth * 0.5
	var oil: MeshInstance3D = SetScript.add_mesh(self, "Oil", SetScript.box_mesh(Vector3(width, deep, depth)), def.oil_color,
		Vector3(mid, oil_y - deep * 0.5, z_mid))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = def.oil_color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = def.oil_color.darkened(0.4)
	mat.emission_energy_multiplier = 0.3
	oil.material_override = mat
	SetScript.add_mesh(self, "OilFloor", SetScript.box_mesh(Vector3(width, 0.05, depth)), def.oil_deep_color,
		Vector3(mid, oil_y - deep, z_mid))
	_build_bubbles(def, m_per_cm)


func _build_bubbles(def: FryerDefScript, m_per_cm: float) -> void:
	_bubbles = Node3D.new()
	_bubbles.name = "Bubbles"
	_bubbles.visible = false
	add_child(_bubbles)
	var sdef: Resource = def.spawner
	var count: int = int(sdef.get("bubble_count")) if sdef != null else 6
	var size: float = (float(sdef.get("bubble_size_cm")) if sdef != null else 1.4) * m_per_cm
	_spread = (float(sdef.get("bubble_spread_cm")) if sdef != null else 6.0) * m_per_cm
	var color: Color = sdef.get("bubble_color") if sdef != null else Color(1.0, 0.86, 0.45, 0.9)
	for i: int in count:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		var mesh: MeshInstance3D = SetScript.add_mesh(_bubbles, "Bubble%d" % i, ball, color, Vector3.ZERO)
		mesh.scale = Vector3.ONE * size


func set_enabled(on: bool) -> void:
	enabled = on


## Is a body with its middle at x and its feet at `feet_y` in the oil?
func contains(x: float, feet_y: float) -> bool:
	return x >= left_x and x <= right_x and feet_y <= oil_y + IN_BAND_M and feet_y >= bottom_y - 0.5


## Would a body of this half width, standing at x with its feet at `feet_y`, walk into the oil? (A 라면 keeps off it.)
func hot_at(x: float, feet_y: float, half_width: float, band: float) -> bool:
	return x + half_width > left_x and x - half_width < right_x and feet_y >= float_y - band and feet_y <= rim_y + band


## The telegraph: a bubble cluster at x for `seconds`.
func show_bubbles(x: float, seconds: float) -> void:
	bubble_x = clampf(x, left_x, right_x)
	bubbles_left = seconds
	_bubbles.visible = seconds > 0.0
	_pose_bubbles()


func hide_bubbles() -> void:
	bubbles_left = 0.0
	if _bubbles != null:
		_bubbles.visible = false


## One tick of the bubbles' picture (the fryer's clock calls it).
func step(delta: float) -> void:
	if not enabled or bubbles_left <= 0.0:
		return
	_clock += delta
	bubbles_left = maxf(bubbles_left - delta, 0.0)
	if bubbles_left <= 0.0:
		_bubbles.visible = false
		return
	_pose_bubbles()


func _pose_bubbles() -> void:
	var count: int = _bubbles.get_child_count()
	for i: int in count:
		var mesh: Node3D = _bubbles.get_child(i) as Node3D
		var a: float = float(i) * 2.399 # spread like seeds on a flower
		var r: float = _spread * 0.5 * sqrt((float(i) + 0.5) / float(count))
		var bob: float = absf(sin(_clock * 9.0 + float(i) * 1.7)) * 0.18
		mesh.position = Vector3(bubble_x + cos(a) * r, oil_y + bob, sin(a) * r * 0.6)
