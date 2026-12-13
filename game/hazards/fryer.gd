extends Node3D
## The K4 two-vat fryer (FryerDef): a countertop fryer on a solid stainless cabinet that closes the floor lane under it. Its
## three steel rims are layout platforms (solid down to the stand); between each two a vat (hazards/fryer_vat.gd) of hot oil he
## floats in, and in each vat a fry basket on a cycle (hazards/fryer_basket.gd): the only way on is over the top, rim, basket,
## rim, basket, rim. This node is a spawn of its section, standing at the first rim's left end on its top; each life builds a new one,
## so the fryer's 튀김 go away with it and the spawner rolls anew. Its clock (`step`) does:
##   the oil     he burns in it: the first tick first_tick_s after he gets in, then one every tick_interval_s (Ddeok.burn,
##               no knockback); getting out resets the clock (HeatClock)
##   re-fry      a fried enemy that comes into the oil takes the table's "fryer_oil" row: re-fry (its durability back to full)
##   the spawner bubbles in a vat (the telegraph), then a 튀김 arcs out (a ballistic arc, moved by this clock) and lands on
##               the floor; at most max_alive at once, seeded per run and life (hazards/fryer_spawner.gd)
##   the baskets rise, shake and sink on their cycle (data); what stands in one rides with it, a basket that is sunk is oil
##   the drain shake  the cook's LEFT hand takes the rising basket's handle, lifts it and shakes it; each shake tosses what is in it
##   the cook    behind the vats (hazards/fryer_cook.gd); his clogs on the floor BEHIND the cabinet (hazards/worker_feet.gd, no stomp)
##   the right hand  the skimmer sweeps a vat's oil and flicks what is on it onto the high shelf; the tongs grab and drop into the
##               oil (task 3c-ii-e2: hazards/fryer_right_hand.gd, a loop of its own on this clock)
##   the spatter  droplets fly out of a vat when something goes into its oil (a 튀김 coming out, falling in, a basket sinking) and
##               on their own; where they land on a rim, a basket or the floor near the fryer they leave a hot spot (task 3c-ii-f:
##               hazards/fryer_spatter.gd; the oil clock here tells it when he falls in)
## A 라면 keeps off the oil as off a lit grate (hot_at, group "hot_places"). Not destroyable, no shutoff.

signal oil_burned(half_hearts: int)
signal refried(enemy: Node3D)
signal fry_spawned(piece: Node3D)
## A drain shake threw something out of a basket: what it was and the toss (sideways velocity, upward velocity).
signal tossed(thing: Node3D, toss: Vector2)

const FryerDefScript := preload("res://hazards/fryer_def.gd")
const VatScript := preload("res://hazards/fryer_vat.gd")
const CookScript := preload("res://hazards/fryer_cook.gd")
const SpawnerScript := preload("res://hazards/fryer_spawner.gd")
const BasketScript := preload("res://hazards/fryer_basket.gd")
const RightHandScript := preload("res://hazards/fryer_right_hand.gd")
const SpatterScript := preload("res://hazards/fryer_spatter.gd")
const FeetScript := preload("res://hazards/worker_feet.gd")
const FriedScript := preload("res://enemies/fried.gd")
const HeatClockScript := preload("res://hazards/heat_clock.gd")
const ReactionTableScript := preload("res://systems/reaction_table.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const Layers := preload("res://systems/layers.gd")

const TABLE_PATH: String = "res://data/reaction_table.tres"

@export var def: FryerDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var vats: Array[VatScript] = []
var cook: CookScript = null
var cook_feet: FeetScript = null
var spawner: SpawnerScript = null
## The fry baskets, one per vat.
var baskets: Array[BasketScript] = []
## The cook's right hand with the skimmer and the tongs (null without data).
var right_hand: RightHandScript = null
## The oil spatter and its hot spots (null without data).
var spatter: SpatterScript = null
## The fryer's 튀김 (alive or not; freed ones drop out).
var pieces: Array[FriedScript] = []
## World places: the fryer's left and right ends, the rim top, the stand's top, the floor under it.
var left_x: float = 0.0
var right_x: float = 0.0
var rim_y: float = 0.0
var stand_y: float = 0.0
var floor_y: float = 0.0
## The landing ranges (world x).
var landings: Array[Vector2] = []
var life: int = 0
var enabled: bool = true
## His time in the oil.
var oil_clock: HeatClockScript = HeatClockScript.new()
## Counters for tests.
var burns: int = 0
var refries: int = 0
var tosses: int = 0
## Tests set this; in a scene the first node of group "player" is used.
var target_player: Node3D = null

var _built: bool = false
var _table: ReactionTableScript
var _lane_depth: float = 7.0
var _back_depth: float = 3.5
## Instance ids of the enemies in the oil now (a re-fry is on getting in).
var _in_oil: Dictionary = {}
## The arcs in flight: {"piece", "from", "vx", "vy", "t", "time", "land"}.
var _flights: Array[Dictionary] = []
var _made: int = 0
var _run_seed: int = 1


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("hot_places")
	add_to_group("fryers")


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out: the rims and the floor from the layout, the seed and life.
func bind_section(builder: Node, _section_id: String, p_life: int) -> void:
	var rims: Array[Vector2] = []
	var top: float = global_position.y
	for id: String in def.rim_platform_ids:
		var rim: Object = builder.call("platform", id)
		if rim == null:
			push_warning("fryer: no rim platform '%s'" % id)
			return
		rims.append(Vector2(float(rim.get("left")), float(rim.get("right"))))
		top = float(rim.get("top"))
	var lane_depth: float = float(builder.get("depth_m"))
	var floor_top: float = float(builder.call("floor_top_at", global_position.x))
	setup(rims, top, floor_top, lane_depth, int(builder.call("run_seed")), p_life)
	if spatter != null:
		spatter.blocks = _blocks_near(builder)


## Builds everything at these world places (`rims`: each rim's x range, left to right). Tests call it without a scene.
func setup(rims: Array[Vector2], p_rim_y: float, p_floor_y: float, lane_depth: float = 7.0, run_seed: int = 1, p_life: int = 1) -> void:
	if _built or def == null or rims.size() < 2:
		return
	_built = true
	m_per_cm = _scale()
	_table = load(TABLE_PATH) as ReactionTableScript
	left_x = rims[0].x
	right_x = rims[-1].y
	rim_y = p_rim_y
	floor_y = p_floor_y
	stand_y = rim_y - _cm(def.body_height_cm)
	life = p_life
	_run_seed = run_seed
	_lane_depth = lane_depth
	_back_depth = maxf(_cm(def.depth_cm) - lane_depth, 0.5)
	if is_inside_tree():
		global_position = Vector3(left_x, rim_y, 0.0)
	else:
		position = Vector3(left_x, rim_y, 0.0)
	var holder: Node3D = Node3D.new()
	holder.name = "Parts"
	holder.top_level = true # the vats, the stand and the cook work in world places
	add_child(holder)
	holder.transform = Transform3D.IDENTITY
	for i: int in rims.size() - 1:
		var vat: VatScript = VatScript.new()
		holder.add_child(vat)
		vat.setup(i, rims[i].y, rims[i + 1].x, rim_y, def, m_per_cm, lane_depth, _back_depth)
		vats.append(vat)
	_build_stand(holder)
	_build_back(holder, rims)
	_build_cook(holder)
	_build_baskets(holder)
	_build_right_hand(holder, rims)
	_build_spatter(holder, rims)
	landings.clear()
	if def.spawner != null:
		for r: Vector2 in def.spawner.landing_ranges_cm:
			landings.append(Vector2(left_x + _cm(minf(r.x, r.y)), left_x + _cm(maxf(r.x, r.y))))
		spawner = SpawnerScript.new()
		spawner.name = "Spawner"
		add_child(spawner)
		var spans: Array[Vector2] = []
		for vat: VatScript in vats:
			spans.append(Vector2(vat.left_x, vat.right_x))
		spawner.configure(def.spawner, run_seed, life, spans, landings, m_per_cm)
		spawner.telegraph_started.connect(_on_telegraph)
		spawner.spawn_due.connect(_on_spawn_due)


func set_player(player: Node3D) -> void:
	target_player = player
	if cook_feet != null:
		cook_feet.target_player = player
	for piece: FriedScript in live_pieces():
		piece.target_player = player


## Every piece of the fryer on or off: the oil, the re-fry, the vats' bubbles, the cook (his idle), his clogs (they never
## stomp anyway) and the spawner. Off, nothing counts, moves or hurts.
func set_enabled(on: bool) -> void:
	enabled = on
	for vat: VatScript in vats:
		vat.set_enabled(on)
	for basket: BasketScript in baskets:
		basket.set_enabled(on)
	if right_hand != null:
		right_hand.set_enabled(on)
	if spatter != null:
		spatter.set_enabled(on)
	if cook != null:
		cook.set_enabled(on)
	if cook_feet != null:
		cook_feet.set_enabled(on)
	if spawner != null:
		spawner.set_enabled(on)
	if not on:
		oil_clock.reset()


func _physics_process(delta: float) -> void:
	step(delta)


## One tick of the whole fryer.
func step(delta: float) -> void:
	if not _built or not enabled:
		return
	var player: Node3D = _find_player()
	_step_oil(delta, player)
	_step_refry()
	_step_flights(delta)
	for vat: VatScript in vats:
		vat.step(delta)
	for basket: BasketScript in baskets:
		basket.step(delta)
	if cook != null:
		cook.step(delta)
		_step_hand()
		if right_hand != null:
			right_hand.step(delta, player)
	if spawner != null:
		spawner.step(delta, player != null and _near(_pos(player).x), alive_count())
	if spatter != null:
		spatter.step(delta, player, player != null and _near(_pos(player).x, spatter.def.active_range_m))


func _find_player() -> Node3D:
	if target_player != null and is_instance_valid(target_player):
		return target_player
	if is_inside_tree():
		return get_tree().get_first_node_in_group("player") as Node3D
	return null


func _pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _near(x: float, range_m: float = -1.0) -> bool:
	if range_m < 0.0:
		range_m = def.spawner.active_range_m if def.spawner != null else 0.0
	return x >= left_x - range_m and x <= right_x + range_m


# --- The oil -------------------------------------------------------------------------------------------

## The vat whose oil a body with its middle at x and its feet at `feet_y` is in (null: none).
func vat_at(x: float, feet_y: float) -> VatScript:
	for vat: VatScript in vats:
		if vat.contains(x, feet_y):
			return vat
	return null


func _step_oil(delta: float, player: Node3D) -> void:
	if player == null:
		return
	var at: Vector3 = _pos(player)
	var half: Variant = player.get("body_half_height")
	var feet: float = at.y - (float(half) if half != null else 0.32)
	var vat: VatScript = vat_at(at.x, feet)
	var inside: bool = vat != null
	if inside and player.has_method("state_name") and String(player.call("state_name")) == "dead":
		inside = false
	if inside and not oil_clock.inside and spatter != null:
		spatter.burst(vat.index, at.x, "ddeok") # he went into the oil: it splashes
	if oil_clock.step(inside, delta, def.tick_interval_s, def.first_tick_s):
		if player.has_method("burn") and bool(player.call("burn", def.damage_half_hearts)):
			burns += 1
			oil_burned.emit(def.damage_half_hearts)


## A fried enemy that comes into the oil: the table's "fryer_oil" row (fried: re-fry). Once per time in.
func _step_refry() -> void:
	if not is_inside_tree():
		return
	var now: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = node as Node3D
		if enemy == null or not bool(enemy.get("alive")) or _flying(enemy) or not enemy.has_method("receive_attack"):
			continue
		var at: Vector3 = enemy.global_position
		if vat_at(at.x, at.y) == null:
			continue
		var id: int = enemy.get_instance_id()
		now[id] = true
		if _in_oil.has(id):
			continue
		if spatter != null and enemy is FriedScript:
			spatter.burst(vat_at(at.x, at.y).index, at.x, "fried") # a 튀김 fell or was dropped into the oil: it splashes
		refry(enemy)
	_in_oil = now


## The oil on one enemy, through the reaction table. True when it was re-fried (its durability came back).
func refry(enemy: Node3D) -> bool:
	if not enemy.has_method("material_key"):
		return false
	var cell: Array[Dictionary] = _table.lookup_all(ReactionTableScript.ATTACK_FRYER_OIL, String(enemy.call("material_key")))
	if cell[0]["reaction"] == ReactionTableScript.REACTION_ABSORB:
		return false
	var lost: int = int(enemy.call("durability_lost")) if enemy.has_method("durability_lost") else 0
	enemy.call("receive_attack", ReactionTableScript.ATTACK_FRYER_OIL, 1.0, {"by_ddeok": false, "cue_s": def.refry_cue_s})
	if lost > 0 and enemy.has_method("durability_lost") and int(enemy.call("durability_lost")) == 0:
		refries += 1
		refried.emit(enemy)
		return true
	return false


## Would a body of this half width, standing at x with its feet at `feet_y`, walk into the oil? (A 라면 keeps off it, as off a
## lit grate; see ramen.gd.)
func hot_at(x: float, feet_y: float, half_width: float) -> bool:
	for vat: VatScript in vats:
		if vat.hot_at(x, feet_y, half_width, def.hot_band_m):
			return true
	for basket: BasketScript in baskets:
		if basket.is_under() and x + half_width > basket.left_x() and x - half_width < basket.right_x():
			return true # a basket that is sinking or sunk is oil, whatever height he is at
	return spatter != null and spatter.hot_at(x, feet_y, half_width) # and a hot spot


# --- The spawner -----------------------------------------------------------------------------------------

func _on_telegraph(vat_index: int, x: float) -> void:
	if vat_index >= 0 and vat_index < vats.size():
		vats[vat_index].show_bubbles(x, def.spawner.telegraph_s)


func _on_spawn_due(def_id: String, vat_index: int, x: float, land_x: float) -> void:
	if vat_index >= 0 and vat_index < vats.size():
		vats[vat_index].hide_bubbles()
	spawn_piece(def_id, vat_index, x, land_x)


## The fryer's 튀김 alive now.
func live_pieces() -> Array[FriedScript]:
	var out: Array[FriedScript] = []
	for piece: FriedScript in pieces:
		if is_instance_valid(piece) and piece.alive:
			out.append(piece)
	return out


func alive_count() -> int:
	return live_pieces().size()


## A 튀김 of this def comes out of the oil of `vat_index` at x, alive, and arcs to land_x on the floor.
func spawn_piece(def_id: String, vat_index: int, x: float, land_x: float) -> FriedScript:
	var piece_def: Resource = def.spawner.piece_def(def_id) if def.spawner != null else null
	if piece_def == null or vat_index < 0 or vat_index >= vats.size():
		return null
	var piece: FriedScript = FriedScript.new()
	_made += 1
	piece.name = "FryerFry%d" % _made
	piece.configure(piece_def, m_per_cm)
	piece.target_player = target_player
	add_child(piece)
	piece.wake_now()
	var from: Vector3 = Vector3(x, vats[vat_index].float_y, 0.0)
	var land: Vector3 = Vector3(land_x, floor_y, 0.0)
	_place(piece, from)
	pieces.append(piece)
	_launch(piece, from, land)
	if spatter != null:
		spatter.burst(vat_index, x, "spawn") # it comes out of the oil: it splashes
	fry_spawned.emit(piece)
	return piece


func _place(node: Node3D, at: Vector3) -> void:
	if node.is_inside_tree():
		node.global_position = at
	else:
		node.position = at - position


## A ballistic arc from `from` to `land`, its top apex_over_rim_cm over the rims; the piece's own gravity.
func _launch(piece: FriedScript, from: Vector3, land: Vector3) -> void:
	var g: float = maxf(piece.gravity, 0.1)
	var apex: float = rim_y + _cm(def.spawner.apex_over_rim_cm)
	var up: float = maxf(apex - from.y, 0.01)
	var down: float = maxf(apex - land.y, 0.01)
	var vy: float = sqrt(2.0 * g * up)
	var time: float = vy / g + sqrt(2.0 * down / g)
	piece.set_physics_process(false)
	piece.velocity = Vector3.ZERO
	_flights.append({"piece": piece, "from": from, "vx": (land.x - from.x) / time, "vy": vy, "g": g, "t": 0.0, "time": time, "land": land})


## Where a flight is at time t (world).
static func arc_at(flight: Dictionary, t: float) -> Vector3:
	var from: Vector3 = flight["from"]
	return Vector3(from.x + float(flight["vx"]) * t, from.y + float(flight["vy"]) * t - 0.5 * float(flight["g"]) * t * t, 0.0)


func _flying(node: Node3D) -> bool:
	for flight: Dictionary in _flights:
		if flight["piece"] == node:
			return true
	return false


func flights_left() -> int:
	return _flights.size()


func _step_flights(delta: float) -> void:
	for i: int in range(_flights.size() - 1, -1, -1):
		var flight: Dictionary = _flights[i]
		var piece: FriedScript = flight["piece"] as FriedScript
		if not is_instance_valid(piece) or not piece.alive:
			_flights.remove_at(i)
			continue
		flight["t"] = float(flight["t"]) + delta
		if float(flight["t"]) >= float(flight["time"]):
			_place(piece, flight["land"])
			piece.velocity = Vector3.ZERO
			piece.set_physics_process(true)
			_flights.remove_at(i)
			continue
		_place(piece, arc_at(flight, float(flight["t"])))


# --- The picture and the cook ----------------------------------------------------------------------------

## The cabinet under the fryer: a solid block in the lane from the floor up to the stand's top slab (the floor route under the
## fryer is closed), its front a picture of doors; behind the lane it goes on back as a picture. With `cabinet` off in the data
## it is the open stand of task 3c-ii-d again: the slab on two legs.
func _build_stand(holder: Node3D) -> void:
	var length: float = right_x - left_x
	var slab: float = _cm(def.stand_slab_cm)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Stand"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = Vector3(left_x + length * 0.5, stand_y - slab * 0.5, 0.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length + 0.4, slab, _lane_depth)
	shape.shape = box
	body.add_child(shape)
	SetScript.add_mesh(body, "Mesh", SetScript.box_mesh(box.size), def.stand_color, Vector3.ZERO)
	SetScript.add_mesh(body, "Back", SetScript.box_mesh(Vector3(length + 0.4, slab, _back_depth)), def.stand_color.darkened(0.08),
		Vector3(0.0, 0.0, -_lane_depth * 0.5 - _back_depth * 0.5))
	holder.add_child(body)
	var leg_h: float = maxf(stand_y - slab - floor_y, 0.1)
	if def.cabinet:
		_build_cabinet(holder, leg_h)
		return
	var leg_z: float = -_lane_depth * 0.5 - _back_depth + 0.3
	for i: int in 2:
		var x: float = left_x + 0.3 + (length - 0.6) * float(i)
		SetScript.add_mesh(holder, "StandLeg%d" % i, SetScript.box_mesh(Vector3(0.5, leg_h, 0.5)), def.stand_color.darkened(0.3),
			Vector3(x, floor_y + leg_h * 0.5, leg_z))
	SetScript.add_mesh(holder, "UnderShelf", SetScript.box_mesh(Vector3(length, 0.15, _back_depth - 0.6)), def.stand_color.darkened(0.2),
		Vector3(left_x + length * 0.5, floor_y + leg_h * 0.25, -_lane_depth * 0.5 - _back_depth * 0.5 - 0.1))


## The cabinet: `height` from the floor to the stand's slab, as wide as the rims and the lane deep.
func _build_cabinet(holder: Node3D, height: float) -> void:
	var length: float = right_x - left_x
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Cabinet"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = Vector3(left_x + length * 0.5, floor_y + height * 0.5, 0.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length, height, _lane_depth)
	shape.shape = box
	body.add_child(shape)
	SetScript.add_mesh(body, "Mesh", SetScript.box_mesh(box.size), def.cabinet_color, Vector3.ZERO)
	SetScript.add_mesh(body, "Back", SetScript.box_mesh(Vector3(length, height, _back_depth)), def.cabinet_color.darkened(0.1),
		Vector3(0.0, 0.0, -_lane_depth * 0.5 - _back_depth * 0.5))
	# Two doors on its front, with handles and a kick plate (pictures on the cabinet: flush with its face).
	var front: float = _lane_depth * 0.5 + 0.02
	for i: int in 2:
		var x: float = (float(i) - 0.5) * length * 0.5
		SetScript.add_mesh(body, "Door%d" % i, SetScript.box_mesh(Vector3(length * 0.46, height * 0.78, 0.04)), def.cabinet_color.darkened(0.06),
			Vector3(x, height * 0.04, front))
		SetScript.add_mesh(body, "DoorHandle%d" % i, SetScript.box_mesh(Vector3(0.12, 0.9, 0.12)), def.cabinet_color.darkened(0.45),
			Vector3(x + (0.17 if i == 0 else -0.17) * length * 0.5, height * 0.16, front + 0.08))
	SetScript.add_mesh(body, "KickPlate", SetScript.box_mesh(Vector3(length, height * 0.06, 0.05)), def.cabinet_color.darkened(0.35),
		Vector3(0.0, -height * 0.47, front))
	holder.add_child(body)


## The fryer's back half behind the lane (around the vats' oil) and the control panel over the back rim: pictures only.
func _build_back(holder: Node3D, rims: Array[Vector2]) -> void:
	var length: float = right_x - left_x
	var panel_h: float = _cm(def.panel_height_cm)
	var z: float = -_lane_depth * 0.5 - _back_depth - 0.3
	SetScript.add_mesh(holder, "Panel", SetScript.box_mesh(Vector3(length, panel_h, 0.6)), def.panel_color,
		Vector3(left_x + length * 0.5, rim_y + panel_h * 0.5, z))
	for i: int in vats.size():
		var x: float = (vats[i].left_x + vats[i].right_x) * 0.5
		SetScript.add_mesh(holder, "Dial%d" % i, SetScript.cylinder_mesh(0.35, 0.35, 0.2), Color(0.1, 0.1, 0.1),
			Vector3(x, rim_y + panel_h * 0.55, z + 0.4)).rotation.x = PI * 0.5
		SetScript.add_mesh(holder, "Lamp%d" % i, SetScript.box_mesh(Vector3(0.3, 0.3, 0.12)), Color(1.0, 0.35, 0.1),
			Vector3(x + 1.0, rim_y + panel_h * 0.55, z + 0.36))
	# Under the oil, behind the lane: the tank's back wall below the rims (each vat's oil covers its own part).
	for i: int in rims.size() - 1:
		var a: float = rims[i].y
		var b: float = rims[i + 1].x
		SetScript.add_mesh(holder, "TankBack%d" % i, SetScript.box_mesh(Vector3(b - a, rim_y - stand_y, 0.2)), def.body_color.darkened(0.25),
			Vector3((a + b) * 0.5, stand_y + (rim_y - stand_y) * 0.5, -_lane_depth * 0.5 - _back_depth + 0.1))


## Where the cook stands (z): behind the fryer's back, so his clogs are never in the lane (the cabinet fills it).
func _cook_z() -> float:
	return -_lane_depth * 0.5 - _back_depth - _cm(def.cook.behind_cm) - _cm(def.cook.chest_depth_cm) * 0.5


func _build_cook(holder: Node3D) -> void:
	if def.cook == null:
		return
	var center: float = left_x + _cm(def.cook.center_cm)
	if def.cook.foot != null:
		cook_feet = FeetScript.new()
		cook_feet.name = "CookFeet"
		cook_feet.def = def.cook.foot
		cook_feet.m_per_cm = m_per_cm
		cook_feet.worker_id = "fryer_cook"
		holder.add_child(cook_feet)
		cook_feet.position = Vector3(center, floor_y, _cook_z()) # the holder is top level at the origin: local is world
		cook_feet.build()
		cook_feet.target_player = target_player
	cook = CookScript.new()
	holder.add_child(cook)
	cook.setup(def.cook, m_per_cm, floor_y, rim_y, center, -_lane_depth * 0.5 - _back_depth, cook_feet)


# --- The baskets and the cook's left hand ---------------------------------------------------------------------

func _build_baskets(holder: Node3D) -> void:
	if def.basket == null:
		return
	for vat: VatScript in vats:
		var basket: BasketScript = BasketScript.new()
		holder.add_child(basket)
		basket.setup(vat.index, def.basket, vat.left_x, vat.right_x, rim_y, vat.float_y, m_per_cm, _run_seed, life)
		basket.clock = 0.0
		basket.kicked.connect(_on_basket_kick.bind(basket))
		baskets.append(basket)
		basket.pose()


## The basket whose solid is under a body with its middle at x and its feet at `feet_y` (null: none).
func basket_at(x: float, feet_y: float) -> BasketScript:
	for basket: BasketScript in baskets:
		if basket.holds(x, feet_y):
			return basket
	return null


## The spatter (task 3c-ii-f): its droplets, spots and the ambient pops, from the vats and baskets.
func _build_spatter(holder: Node3D, rims: Array[Vector2]) -> void:
	if def.spatter == null:
		return
	spatter = SpatterScript.new()
	holder.add_child(spatter)
	spatter.setup(def.spatter, m_per_cm, vats, baskets, rims, rim_y, floor_y, _run_seed, life)
	spatter.skimmer_fn = _skimmer


func _skimmer() -> Node3D:
	return right_hand.skimmer if right_hand != null else null


## The solid platforms of the layout near the fryer that are not its rims or the floor (the shelf, the cardboard steps): a droplet
## that lands on them vanishes.
func _blocks_near(builder: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var reach: float = (def.spatter.reach_cm + def.spatter.floor_range_cm) * m_per_cm + 1.0
	var placed: Variant = builder.get("placed")
	if placed == null:
		return out
	for item: Variant in placed:
		var plat: Object = item as Object
		if plat == null or def.rim_platform_ids.has(String(plat.get("def").get("id"))) or bool(plat.call("is_lane")):
			continue
		var left: float = float(plat.get("left"))
		var right: float = float(plat.get("right"))
		if right < left_x - reach or left > right_x + reach:
			continue
		var top: float = float(plat.get("top"))
		var solid_down: bool = String(plat.get("def").get("kind")) == "stairs"
		out.append({"left": left, "right": right, "top": top, "bottom": floor_y if solid_down else top - float(plat.get("thickness"))})
	return out


## The cook's right hand with its two tools (task 3c-ii-e2): the skimmer sweeps a vat, the tongs grab. Both rest on the control
## panel's top behind the lane.
func _build_right_hand(holder: Node3D, rims: Array[Vector2]) -> void:
	if def.right_hand == null or cook == null:
		return
	right_hand = RightHandScript.new()
	holder.add_child(right_hand)
	var panel_top: float = rim_y + _cm(def.panel_height_cm)
	var panel_z: float = -_lane_depth * 0.5 - _back_depth - 0.3
	right_hand.fried_source = live_pieces_nodes
	right_hand.enemy_source = enemies_alive
	right_hand.pos_fn = _world_pos
	right_hand.place_fn = _put
	right_hand.setup(def.right_hand, m_per_cm, cook, vats, baskets, rims, rim_y, floor_y, left_x, panel_top, panel_z, _lane_depth)


## Where a node is in the world, in the tree or not (a child of this fryer out of the tree has its position relative to it).
func _world_pos(node: Node3D) -> Vector3:
	if node.is_inside_tree():
		return node.global_position
	return node.position + (position if node.get_parent() == self else Vector3.ZERO)


## Puts a node at a world place, in the tree or not.
func _put(node: Node3D, at: Vector3) -> void:
	if node.is_inside_tree():
		node.global_position = at
	else:
		node.position = at - (position if node.get_parent() == self else Vector3.ZERO)


## The fryer's 튀김 alive now (what the tongs may catch), as nodes.
func live_pieces_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for piece: FriedScript in live_pieces():
		out.append(piece)
	return out


## Every living enemy that is not in a flight (what the flick throws when it is on the skimmer).
func enemies_alive() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		for piece: FriedScript in live_pieces():
			if not _flying(piece):
				out.append(piece)
		return out
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = node as Node3D
		if enemy != null and bool(enemy.get("alive")) and not _flying(enemy):
			out.append(enemy)
	return out


## The left hand (index 0) is on the handle of the basket that is being lifted or shaken (or reaching for it, or letting go):
## a visible arm from his body, through the cook's hand hooks. The right hand (index 1) is not touched here.
func _step_hand() -> void:
	var best: BasketScript = null
	var weight: float = 0.0
	for basket: BasketScript in baskets:
		var w: float = def.basket.hand_weight(basket.local_time())
		if w > weight:
			weight = w
			best = basket
	if best == null or weight <= 0.0:
		if cook.has_hand_target(0):
			cook.clear_hand_target(0)
		return
	var grip: Vector3 = best.grip_point() - Vector3(0.0, _cm(def.cook.hand_height_cm) * 0.5, 0.0)
	cook.set_hand_target(0, cook.rest_at(0).lerp(grip, weight))


## One shake's kick: whatever stands in the basket (he, a 튀김 or anything else alive that walks) is thrown up and sideways.
func _on_basket_kick(shake_no: int, toss: Vector2, basket: BasketScript) -> void:
	var player: Node3D = _find_player()
	if player != null and is_instance_valid(player):
		var half: Variant = player.get("body_half_height")
		var at: Vector3 = _pos(player)
		if basket.holds(at.x, at.y - (float(half) if half != null else 0.32)) and player.has_method("toss") and bool(player.call("toss", toss)):
			tosses += 1
			tossed.emit(player, toss)
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: CharacterBody3D = node as CharacterBody3D
		if enemy == null or not bool(enemy.get("alive")) or _flying(enemy):
			continue
		var at: Vector3 = enemy.global_position
		if basket.holds(at.x, at.y):
			enemy.velocity = Vector3(toss.x, toss.y, 0.0)
			tosses += 1
			tossed.emit(enemy, toss)
