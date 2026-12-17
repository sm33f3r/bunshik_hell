extends Node3D
## The loft rat's nest (task 3c-iii-a2-2): a dark pile of shredded invoices on the loft floor at the end of the passage, just before the hole (the layout's
## k4_slot_rat_nest). A picture only: it stands entirely behind the character lane (nothing here is a collider, and nothing in the lane
## may be one he could walk through), so the rat's hold on him happens in front of it. Its size and colours are the rat def's (data/enemies/loft_rat.tres).
## The node's origin is the nest's middle on the loft floor's top. It is a spawn of its section, built anew each life. Group "rat_nests".

const DefScript := preload("res://enemies/loft_rat_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")

@export var def: DefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var enabled: bool = true
var lane_depth_m: float = 0.0

var _built: bool = false


func _ready() -> void:
	add_to_group("rat_nests")


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out: it moves to the hole's middle (the loft floor's last board to the end wall's face), then is built.
func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	if def != null:
		var loft: Object = builder.call("platform", def.loft_platform_id)
		var wall: Object = builder.call("platform", def.end_wall_platform_id)
		if loft != null and wall != null:
			var at: Vector3 = global_position if is_inside_tree() else position
			at.x = 0.5 * (float(loft.get("right")) + float(wall.get("left")))
			if is_inside_tree():
				global_position = at
			else:
				position = at
	setup(float(builder.get("depth_m")))


## Builds the pile behind the lane (tests call it without a scene).
func setup(p_lane_depth_m: float) -> void:
	if _built or def == null:
		return
	_built = true
	if m_per_cm <= 0.0:
		var world: Resource = WorldScaleScript.load_default()
		m_per_cm = (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745
	lane_depth_m = p_lane_depth_m
	var width: float = _cm(def.nest_width_cm)
	var height: float = _cm(def.nest_height_cm)
	var depth: float = _cm(def.nest_depth_cm)
	var z: float = -(lane_depth_m * 0.5 + _cm(1.0) + depth * 0.5)
	SetScript.add_mesh(self, "Pile", SetScript.box_mesh(Vector3(width, height * 0.7, depth)), def.nest_color, Vector3(0.0, height * 0.35, z))
	# Scraps of paper heaped on it: paler, tilted, the highest in the middle.
	for i: int in 6:
		var k: float = (float(i) + 0.5) / 6.0 - 0.5
		var scrap: MeshInstance3D = SetScript.add_mesh(self, "Scrap%d" % i, SetScript.box_mesh(Vector3(width * 0.28, height * 0.35, depth * 0.8)),
			def.nest_color.lightened(0.18 + 0.05 * float(i % 3)), Vector3(k * width * 0.8, height * (0.78 + 0.25 * (1.0 - absf(k) * 2.0)), z + depth * 0.05))
		scrap.rotation.z = deg_to_rad(8.0 * float((i % 3) - 1))
	SetScript.add_mesh(self, "Strip", SetScript.box_mesh(Vector3(width * 0.5, _cm(0.4), depth * 0.5)), def.nest_color.lightened(0.45),
		Vector3(width * 0.1, height * 1.05, z - depth * 0.1))


## Switched off: nothing here moves anyway.
func set_enabled(on: bool) -> void:
	enabled = on


## The nest's box in the node's own space (x along the loft floor, y up, z the lane's z: negative is behind).
func box() -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for child: Node in get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh == null:
			continue
		var b: AABB = mesh.transform * mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
