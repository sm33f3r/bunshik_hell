extends Node3D
## What the loft rat leaves when it dies (task 3c-iii-a2-4): a red spray of blood (particles), its teeth flying out as short-lived pieces, and blood splats
## on the floor that stay until his next death (a new life builds the rat's room anew and frees this with the rat: it is the rat's child). Visual only: no
## collider, nothing that hurts or blocks. Built by `burst()`, aged by `step()` (every frame in play; tests call it by hand), switched off by
## `set_enabled(false)` (it then stands still: the spray hangs, the teeth hang, nothing ages). Group "rat_gore". Data: hazards/rat_gore_def.gd,
## data/hazards/rat_gore.tres.

const DefScript := preload("res://hazards/rat_gore_def.gd")
const SetScript := preload("res://prologue/prologue_set.gd")

var def: DefScript
var enabled: bool = true
## "trap" or "crush": what killed it (the picture of the body is the rat's; this is for the HUD and tests).
var cause: String = ""
## Seconds since the burst.
var age: float = 0.0
var droplet_count: int = 0
## The floor marks. They never fade or go.
var splats: Array[MeshInstance3D] = []
## The flying teeth: {"node": MeshInstance3D, "vel": Vector3, "age": float, "rest": bool}. A tooth leaves the list (and the tree) at the end of its life.
var teeth: Array[Dictionary] = []
## How many teeth came out in all (a test reads it after the pieces are gone).
var teeth_total: int = 0

var _particles: CPUParticles3D
var _floor_y: float = 0.0


## The gore of a death at `at` (the rat's parent's space, the spot the blood leaves from: the mouth), onto a floor `floor_drop_m` under it, thrown to `dir`
## (+1 right, -1 left). `tooth_size` and `tooth_color` are the rat's own teeth. `parent` is the rat: it goes when the rat does.
static func burst(parent: Node, p_def: DefScript, at: Vector3, floor_drop_m: float, dir: float, cause_id: String, seed_value: int, m_per_cm: float,
		tooth_size: Vector3, tooth_color: Color) -> Node3D:
	if parent == null or p_def == null:
		return null
	var node: Node3D = (load("res://hazards/rat_gore.gd") as GDScript).new() as Node3D
	node.name = "RatGore"
	parent.add_child(node)
	node.position = at
	node.call("setup", p_def, floor_drop_m, dir, cause_id, seed_value, m_per_cm, tooth_size, tooth_color)
	return node


func _ready() -> void:
	add_to_group("rat_gore")


func setup(p_def: DefScript, floor_drop_m: float, dir: float, cause_id: String, seed_value: int, m_per_cm: float, tooth_size: Vector3, tooth_color: Color) -> void:
	def = p_def
	cause = cause_id
	_floor_y = -floor_drop_m
	add_to_group("rat_gore")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	droplet_count = rng.randi_range(def.spray_droplets_min, def.spray_droplets_max)
	_particles = CPUParticles3D.new()
	_particles.name = "Spray"
	_particles.amount = droplet_count
	_particles.lifetime = def.spray_life_s
	_particles.one_shot = true
	_particles.explosiveness = 1.0
	_particles.randomness = 0.7
	_particles.direction = Vector3(dir * (1.0 - def.spray_up_bias), def.spray_up_bias, 0.0).normalized()
	_particles.spread = def.spray_spread_deg
	_particles.initial_velocity_min = def.spray_speed_min_mps
	_particles.initial_velocity_max = def.spray_speed_max_mps
	_particles.gravity = Vector3(0.0, -def.spray_gravity_mps2, 0.0)
	_particles.mesh = SetScript.box_mesh(Vector3.ONE * def.spray_droplet_cm * m_per_cm)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = def.blood_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_particles.material_override = mat
	add_child(_particles)
	_particles.emitting = true
	for i: int in def.teeth_count:
		var tooth: MeshInstance3D = SetScript.add_mesh(self, "Tooth%d" % i, SetScript.box_mesh(tooth_size), tooth_color, Vector3.ZERO)
		var aim: float = deg_to_rad(rng.randf_range(-def.spray_spread_deg, def.spray_spread_deg))
		var out: Vector3 = Vector3(dir * (1.0 - def.spray_up_bias), def.spray_up_bias, 0.0).normalized().rotated(Vector3(0.0, 0.0, 1.0), aim)
		var speed: float = rng.randf_range(def.teeth_speed_min_mps, def.teeth_speed_max_mps)
		teeth.append({"node": tooth, "vel": out * speed, "age": 0.0, "spin": rng.randf_range(-1.0, 1.0)})
	teeth_total = def.teeth_count
	var count: int = rng.randi_range(def.splats_min, def.splats_max)
	for i: int in count:
		var side: float = rng.randf_range(-def.splat_spread_m, def.splat_spread_m)
		var width: float = rng.randf_range(def.splat_cm_min, def.splat_cm_max) * m_per_cm
		var depth: float = width * rng.randf_range(0.5, 0.9)
		var splat: MeshInstance3D = SetScript.add_mesh(self, "Splat%d" % i, SetScript.box_mesh(Vector3(width, def.splat_thickness_cm * m_per_cm, depth)),
			def.splat_color, Vector3(side, _floor_y + def.splat_thickness_cm * m_per_cm * 0.5 + 0.01, 0.0))
		splats.append(splat)


func _process(delta: float) -> void:
	step(delta)


## The burst ages: the teeth fly and fall and, at the end of their life, are gone. The splats stay.
func step(delta: float) -> void:
	if def == null or not enabled:
		return
	age += delta
	for i: int in range(teeth.size() - 1, -1, -1):
		var piece: Dictionary = teeth[i]
		var node: MeshInstance3D = piece["node"] as MeshInstance3D
		piece["age"] = float(piece["age"]) + delta
		if float(piece["age"]) >= def.teeth_life_s:
			teeth.remove_at(i)
			if is_instance_valid(node):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.free()
			continue
		var vel: Vector3 = piece["vel"]
		if vel != Vector3.ZERO:
			vel.y -= def.teeth_gravity_mps2 * delta
			node.position += vel * delta
			node.rotation.z += deg_to_rad(def.teeth_spin_deg_s) * float(piece["spin"]) * delta
			if node.position.y <= _floor_y:
				node.position.y = _floor_y
				vel = Vector3.ZERO # it lies where it fell until its time is up
			piece["vel"] = vel


## Off: it stands still (the paused room, a test).
func set_enabled(on: bool) -> void:
	enabled = on
	if _particles != null:
		_particles.speed_scale = 1.0 if on else 0.0
