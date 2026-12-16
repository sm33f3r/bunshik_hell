extends Node3D
## One squirt of sauce out of him like blood (task 3c-iii-a2-3): a burst of droplets (particles) and a few short-lived splats on the floor
## under it. Visual only (no collider, nothing in a group that hurts or blocks). Built by `burst()`, aged by `step()` (every frame in play;
## tests call it by hand), switched off by `set_enabled(false)` (it then stands still: the droplets hang, the splats do not fade). It removes
## itself once its splats are gone. Group "sauce_squirts". Data: hazards/sauce_squirt_def.gd, data/hazards/sauce_squirt.tres.

const DefScript := preload("res://hazards/sauce_squirt_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## Seconds since the burst.
var age: float = 0.0
## How many droplets this burst has, and its splats (the floor marks).
var droplet_count: int = 0
var splats: Array[MeshInstance3D] = []

var _particles: CPUParticles3D
var _life: float = 0.0


## A squirt at `at` (world metres, his middle), thrown to `dir` (+1 right, -1 left; away from the teeth), onto a floor at `floor_y`.
## `parent` is the room it joins (the rat's own parent, so a new life clears it). `seed_value` makes it repeatable. `m_per_cm` scales the sizes.
static func burst(parent: Node, at: Vector3, floor_y: float, dir: float, p_def: DefScript, seed_value: int, m_per_cm: float) -> Node3D:
	if parent == null or p_def == null:
		return null
	_trim(parent, p_def.max_alive)
	var node: Node3D = (load("res://hazards/sauce_squirt.gd") as GDScript).new() as Node3D
	node.name = "SauceSquirt"
	parent.add_child(node)
	node.call("setup", p_def, at, floor_y, dir, seed_value, m_per_cm)
	return node


## The oldest squirts of this parent go until there is room for one more.
static func _trim(parent: Node, max_alive: int) -> void:
	var alive: Array[Node] = []
	for child: Node in parent.get_children():
		if child.is_in_group("sauce_squirts") and not child.is_queued_for_deletion():
			alive.append(child)
	while alive.size() >= max_alive:
		var oldest: Node = alive.pop_front()
		oldest.queue_free()


func _ready() -> void:
	add_to_group("sauce_squirts")


func setup(p_def: DefScript, at: Vector3, floor_y: float, dir: float, seed_value: int, m_per_cm: float) -> void:
	def = p_def
	add_to_group("sauce_squirts")
	position = at if not is_inside_tree() else position
	if is_inside_tree():
		global_position = at
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	droplet_count = rng.randi_range(def.droplets_min, def.droplets_max)
	_particles = CPUParticles3D.new()
	_particles.name = "Droplets"
	_particles.amount = droplet_count
	_particles.lifetime = def.droplet_life_s
	_particles.one_shot = true
	_particles.explosiveness = 1.0
	_particles.randomness = 0.6
	_particles.direction = Vector3(dir * (1.0 - def.up_bias), def.up_bias, 0.0).normalized()
	_particles.spread = def.spread_deg
	_particles.initial_velocity_min = def.speed_min_mps
	_particles.initial_velocity_max = def.speed_max_mps
	_particles.gravity = Vector3(0.0, -def.gravity_mps2, 0.0)
	_particles.mesh = SetScript.box_mesh(Vector3.ONE * def.droplet_cm * m_per_cm)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = def.color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_particles.material_override = mat
	add_child(_particles)
	_particles.emitting = true
	# The splats on the floor, scattered either side of him, flat, in the lane (decor of the moment: they are not colliders).
	var count: int = rng.randi_range(def.splats_min, def.splats_max)
	for i: int in count:
		var side: float = rng.randf_range(-def.splat_spread_m, def.splat_spread_m)
		var width: float = rng.randf_range(def.splat_cm_min, def.splat_cm_max) * m_per_cm
		var depth: float = width * rng.randf_range(0.5, 0.9)
		var splat: MeshInstance3D = SetScript.add_mesh(self, "Splat%d" % i, SetScript.box_mesh(Vector3(width, def.splat_thickness_cm * m_per_cm, depth)),
			def.splat_color, Vector3(side, floor_y - at.y + def.splat_thickness_cm * m_per_cm * 0.5 + 0.01, 0.0))
		var splat_mat: StandardMaterial3D = splat.material_override as StandardMaterial3D
		if splat_mat != null:
			splat_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		splats.append(splat)
	_life = def.splat_life_s


func _process(delta: float) -> void:
	step(delta)


## The burst ages: the splats fade out over the last fifth of their time, then the node goes.
func step(delta: float) -> void:
	if def == null or not enabled:
		return
	age += delta
	var fade_from: float = _life * 0.8
	for splat: MeshInstance3D in splats:
		var splat_mat: StandardMaterial3D = splat.material_override as StandardMaterial3D
		if splat_mat != null:
			var c: Color = splat_mat.albedo_color
			c.a = 1.0 - clampf((age - fade_from) / maxf(_life - fade_from, 0.001), 0.0, 1.0)
			splat_mat.albedo_color = c
	if age >= _life:
		queue_free()


## Off: it stands still (the paused room, a test).
func set_enabled(on: bool) -> void:
	enabled = on
	if _particles != null:
		_particles.speed_scale = 1.0 if on else 0.0


## The splats' current opacity (1 = fresh, 0 = gone), for tests.
func splat_alpha() -> float:
	if splats.is_empty():
		return 0.0
	var splat_mat: StandardMaterial3D = splats[0].material_override as StandardMaterial3D
	return splat_mat.albedo_color.a if splat_mat != null else 0.0
