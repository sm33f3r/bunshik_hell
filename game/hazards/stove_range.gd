extends Node3D
## The K3 gas range along the back of the lane, with nobody at it (the staff are on break, eating 라면): it runs unattended.
## On the range top, from data (StoveRangeDef):
##   burners   a grate flush with the top; lit = hot grate and a flame (hazards/stove_burner.gd)
##   pots      big stock pots of 라면 water on some of them: solid hills to climb (a stack of trays, a handle, the lid);
##             they boil on a lit burner and carry him up in their steam (hazards/stove_pot.gd)
##   knobs     on the front rim: a stomp or a slam toggles the burner each is linked to (hazards/stove_knob.gd)
##   steps     the stacks of steel trays beside the pots
## The steel body (doors, feet) and the back riser are decor behind the lane. The node is a spawn of its section: its origin
## is the range's left end on its top; each life builds a new one, so every burner is back in its starting state.
## `step` of the parts is their own clock; this node only wires them (knob -> burner -> pot) and answers questions.

signal burner_toggled(burner_id: String, lit: bool)

const RangeDefScript := preload("res://hazards/stove_range_def.gd")
const BurnerScript := preload("res://hazards/stove_burner.gd")
const BurnerDefScript := preload("res://hazards/stove_burner_def.gd")
const PotScript := preload("res://hazards/stove_pot.gd")
const PotDefScript := preload("res://hazards/stove_pot_def.gd")
const KnobScript := preload("res://hazards/stove_knob.gd")
const KnobDefScript := preload("res://hazards/stove_knob_def.gd")
const StepDefScript := preload("res://hazards/stove_step_def.gd")
const TrayDefScript := preload("res://hazards/fry_tray_def.gd")
const TrayScript := preload("res://hazards/fry_tray.gd")
const SplashScript := preload("res://hazards/pot_splash.gd")
const RailScript := preload("res://hazards/utensil_rail.gd")
const PrinterScript := preload("res://hazards/message_printer.gd")
const RabokkiScript := preload("res://hazards/rabokki_pan.gd")
const MozzarellaScript := preload("res://hazards/mozzarella_bag.gd")
const SpawnPickScript := preload("res://systems/spawn_pick.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const SetScript := preload("res://prologue/prologue_set.gd")
const WorldScaleScript := preload("res://systems/world_scale.gd")
const Layers := preload("res://systems/layers.gd")

const SOLID_DEPTH_M: float = 2.4
const TRAY_M: float = 0.32

@export var def: RangeDefScript
## Game metres per real centimetre; -1 = read the world scale data.
@export var m_per_cm: float = -1.0

var burners: Dictionary = {}
var pots: Dictionary = {}
var knobs: Dictionary = {}
## The tray of frozen 튀김 (null without one) and the splashes of the pots that have gone over.
var tray: TrayScript = null
## The hood's things (task 3c-ii-c3): each null without its def.
var rail: RailScript = null
var printer: PrinterScript = null
var rabokki: RabokkiScript = null
var mozzarella: MozzarellaScript = null
## Which life this range was built for (a new one every life: it seeds the slips and the heads).
var life: int = 0
var splashes: Array[SplashScript] = []
## World places: the left end of the range top, the floor lane under it.
var left_x: float = 0.0
var top_y: float = 0.0
var floor_y: float = 0.0
var counter_left: float = -INF
var counter_right: float = INF
## Tests set this on every part; in a scene the first node of group "player" is used.
var target_player: Node3D = null

var _built: bool = false
var _lane_depth: float = 7.0
var _extra_depth: float = 6.0


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("stove_ranges")


func _scale() -> float:
	if m_per_cm > 0.0:
		return m_per_cm
	var world: Resource = WorldScaleScript.load_default()
	return (world as WorldScaleScript).game_m_per_real_cm() if world != null else 0.1745


func _cm(cm: float) -> float:
	return cm * m_per_cm


## Called by the section builder once the whole section is out.
func bind_section(builder: Node, _section_id: String, _life: int) -> void:
	var platform_id: String = String((get_meta("entry") as Resource).get("platform_id"))
	var counter: Object = builder.call("platform", platform_id)
	var depth: float = float(builder.get("depth_m"))
	var extra: float = maxf(float((counter.get("def") as Resource).get("depth_cm")) * _scale() - depth, 0.0)
	life = _life
	counter_left = float(counter.get("left"))
	counter_right = float(counter.get("right"))
	setup(global_position.x, float(counter.get("top")), float(builder.call("floor_top_at", global_position.x)), depth, extra)


## Builds everything at these world places. Tests call it without a scene.
func setup(p_left_x: float, p_top_y: float, p_floor_y: float, lane_depth: float = 7.0, extra_depth: float = 6.0) -> void:
	if _built or def == null:
		return
	_built = true
	m_per_cm = _scale()
	left_x = p_left_x
	top_y = p_top_y
	floor_y = p_floor_y
	_lane_depth = lane_depth
	_extra_depth = extra_depth
	if is_inside_tree():
		global_position = Vector3(left_x, top_y, 0.0)
	else:
		position = Vector3(left_x, top_y, 0.0)
	if counter_left == -INF:
		counter_left = left_x
		counter_right = left_x + _cm(def.length_cm)
	for burner_def: BurnerDefScript in def.burners:
		var burner: BurnerScript = BurnerScript.new()
		burner.name = "Burner_%s" % burner_def.id
		burner.position = Vector3(_cm(burner_def.x_cm), 0.0, 0.0)
		add_child(burner)
		burner.setup(burner_def, m_per_cm)
		burner.toggled.connect(_on_burner_toggled.bind(burner_def.id))
		burners[burner_def.id] = burner
	for pot_def: PotDefScript in def.pots:
		var burner: BurnerScript = burners.get(pot_def.burner_id)
		if burner == null:
			continue
		var pot: PotScript = PotScript.new()
		pot.name = "Pot_%s" % pot_def.id
		pot.position = Vector3(_cm(def.burner(pot_def.burner_id).x_cm), 0.0, 0.0)
		add_child(pot)
		pot.setup(pot_def, burner, m_per_cm)
		pots[pot_def.id] = pot
		pot.poured.connect(_on_poured.bind(pot_def.id))
		var half: float = pot.width_m() * 0.5
		burner.pot_span = Vector2(left_x + _cm(def.burner(pot_def.burner_id).x_cm) - half, left_x + _cm(def.burner(pot_def.burner_id).x_cm) + half)
	for step: StepDefScript in def.steps:
		_build_step(step)
	for knob_def: KnobDefScript in def.knobs:
		var burner: BurnerScript = burners.get(knob_def.burner_id)
		if burner == null:
			continue
		var knob: KnobScript = KnobScript.new()
		knob.name = "Knob_%s" % knob_def.id
		knob.position = Vector3(_cm(knob_def.x_cm), 0.0, 0.0)
		knob.configure(knob_def, m_per_cm, burner.def.color, def.knob_on_color, def.knob_off_color, def.knob_enemy_def, burner.lit)
		knob.pressed.connect(toggle_burner)
		add_child(knob)
		knobs[knob_def.id] = knob
	if def.tray != null:
		tray = TrayScript.new()
		tray.name = "FryTray"
		tray.position = Vector3(_cm(def.tray.x_cm), 0.0, 0.0)
		add_child(tray)
		tray.setup(def.tray, m_per_cm, burners)
		tray.target_player = target_player
	_build_body()
	_build_hood_things()
	_sync_parts()


## The parts only need their player: a test gives every one the same.
func _sync_parts() -> void:
	for node: Node3D in _all_parts():
		node.set("target_player", target_player)
	if tray != null:
		tray.set_player(target_player)
	if rail != null:
		rail.set_player(target_player)
	if printer != null:
		printer.set_player(target_player)
	for splash: SplashScript in splashes:
		splash.target_player = target_player


## The rail, the printer, the pan and the bag stand on the hood ledge (task 3c-ii-c3): behind the lane, or hanging over it. The
## printer and the bag are seeded from this run's seed and this life, so every life prints and forms something else.
func _build_hood_things() -> void:
	var hood_y: float = _cm(def.hood_rise_cm)
	var lane_half: float = _lane_depth * 0.5
	var run_seed: int = 1
	var state: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if state != null:
		run_seed = int(state.call("run_seed"))
	if def.rail != null:
		rail = RailScript.new()
		rail.name = "UtensilRail"
		rail.position = Vector3(0.0, hood_y, 0.0)
		add_child(rail)
		rail.setup(def.rail, m_per_cm)
	if def.printer != null:
		printer = PrinterScript.new()
		printer.name = "OrderPrinter"
		printer.position = Vector3(0.0, hood_y, 0.0)
		add_child(printer)
		printer.setup(def.printer, m_per_cm, SpawnPickScript.mix(run_seed, def.printer.slot_id, life), -(lane_half + 1.2 + def.printer.width_cm * m_per_cm * 0.5))
	if def.rabokki != null:
		rabokki = RabokkiScript.new()
		rabokki.name = "RabokkiPan"
		rabokki.position = Vector3(0.0, hood_y, 0.0)
		add_child(rabokki)
		rabokki.setup(def.rabokki, m_per_cm, -(lane_half + def.rabokki.behind_m + def.rabokki.pan_diameter_cm * m_per_cm * 0.5))
		rabokki.position.y = hood_y
	if def.mozzarella != null:
		mozzarella = MozzarellaScript.new()
		mozzarella.name = "MozzarellaBag"
		add_child(mozzarella)
		mozzarella.setup(def.mozzarella, m_per_cm, SpawnPickScript.mix(run_seed, def.mozzarella.slot_id, life), -(lane_half + def.mozzarella.behind_m + 0.45))
		mozzarella.position.y = hood_y


func _all_parts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for burner: Node3D in burners.values():
		out.append(burner)
	for pot: Node3D in pots.values():
		out.append(pot)
	return out


func set_player(player: Node3D) -> void:
	target_player = player
	_sync_parts()


## Stomp or slam on a knob: its burner flips.
func toggle_burner(burner_id: String) -> void:
	var burner: BurnerScript = burners.get(burner_id)
	if burner != null:
		burner.toggle()


func _on_burner_toggled(lit: bool, burner_id: String) -> void:
	for knob: KnobScript in knobs.values():
		if knob.burner_id() == burner_id:
			knob.show_lit(lit)
	burner_toggled.emit(burner_id, lit)


func burner_lit(burner_id: String) -> bool:
	var burner: BurnerScript = burners.get(burner_id)
	return burner != null and burner.lit


func pot_boiling(pot_id: String) -> bool:
	var pot: PotScript = pots.get(pot_id)
	return pot != null and pot.boiling


## Tests and tools: the heat of every burner and pot off (or on again); the boil clocks and the knobs go on.
func set_enabled(on: bool) -> void:
	for burner: BurnerScript in burners.values():
		burner.set_physics_process(on)
	for pot: PotScript in pots.values():
		pot.set_physics_process(on)


## A pot has gone over: its wave runs from its mouth along the top (data: the pot's splash group) and leaves its puddle.
func _on_poured(pot_id: String) -> void:
	var pot: PotScript = pots.get(pot_id)
	if pot == null:
		return
	var splash: SplashScript = SplashScript.new()
	splash.name = "Splash_%s" % pot_id
	add_child(splash)
	splash.setup(pot.def, m_per_cm, pot.mouth_x(), left_x + _cm(pot.def.splash_end_cm), top_y)
	splash.target_player = target_player
	splash.finished.connect(_on_splash_finished.bind(pot_id, splash))
	splashes.append(splash)


func _on_splash_finished(pot_id: String, splash: SplashScript) -> void:
	splashes.erase(splash)
	splash.queue_free()
	var pot: PotScript = pots.get(pot_id)
	if pot != null and pot.def.reusable:
		pot.reset() # data switch: the pot stands up full again


## Every life starts over (the section is built again, but a test may call it).
func reset() -> void:
	for splash: SplashScript in splashes:
		if is_instance_valid(splash):
			splash.queue_free()
	splashes.clear()
	if tray != null:
		tray.reset()
	if rail != null:
		rail.reset()
	if printer != null:
		printer.reset()
	if mozzarella != null:
		mozzarella.reset()
	for burner: BurnerScript in burners.values():
		burner.reset()
	for pot: PotScript in pots.values():
		pot.reset()
	for knob: KnobScript in knobs.values():
		knob.show_lit(burner_lit(knob.burner_id()))


# --- Where things are (world) ------------------------------------------------------------------------------

## The steps, handles and lids as {id, left, right, top} in the world.
func world_places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for place: Dictionary in def.places():
		var gone: bool = false
		for pot: PotScript in pots.values():
			if pot.is_tipped() and String(place["id"]).begins_with(pot.pot_id() + "_"):
				gone = true # a pot that has gone over has no handles and no lid: it lies as a low step
		if not gone:
			out.append({"id": place["id"], "left": left_x + _cm(float(place["left"])), "right": left_x + _cm(float(place["right"])),
				"top": top_y + _cm(float(place["top"]))})
	for pot: PotScript in pots.values():
		if pot.is_tipped():
			out.append({"id": "%s_tipped" % pot.pot_id(), "left": pot.center_x() - _cm(pot.def.tipped_width_cm) * 0.5,
				"right": pot.center_x() + _cm(pot.def.tipped_width_cm) * 0.5, "top": pot.tipped_top_y()})
	return out


## What a hopping enemy plans over: the steps, handles and lids as surfaces.
func route_surfaces() -> Array[HopRouteScript.Surface]:
	var out: Array[HopRouteScript.Surface] = []
	for place: Dictionary in world_places():
		out.append(HopRouteScript.Surface.new(float(place["left"]), float(place["right"]), float(place["top"]), 0.2))
	return out


## Would a body of this half width, standing at x with its feet at `feet_y`, be in something hot here (a lit burner's
## grate or flame, a boiling pot's steam)? A hopping enemy does not walk into it.
func hot_at(x: float, feet_y: float, half_width: float) -> bool:
	for burner: BurnerScript in burners.values():
		if burner.lit and absf(feet_y - burner.top_y()) < 0.4 and absf(x - burner.center_x()) <= burner.grate_half_m() + half_width \
				and not (burner.pot_span.y > burner.pot_span.x and x >= burner.pot_span.x and x <= burner.pot_span.y):
			return true
	for pot: PotScript in pots.values():
		if pot.boiling and absf(x - pot.center_x()) <= pot.steam_half_width_m() + half_width and feet_y >= pot.lid_y() - 0.2 and feet_y < pot.steam_top_y():
			return true
	for splash: SplashScript in splashes:
		if is_instance_valid(splash) and splash.hot_at(x, feet_y, half_width):
			return true # a boiling puddle on the top, like a lit grate
	return false


# --- The picture ----------------------------------------------------------------------------------------------

func _solid(solid_name: String, size: Vector3, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = solid_name
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	return body


## A stack of steel trays: solid, one box, drawn as trays one on another.
func _build_step(step: StepDefScript) -> void:
	var w: float = _cm(step.width_cm)
	var h: float = _cm(step.height_cm)
	var body: StaticBody3D = _solid("Step_%s" % step.id, Vector3(w, h, SOLID_DEPTH_M), Vector3(_cm(step.x_cm) + w * 0.5, h * 0.5, 0.0))
	var count: int = maxi(roundi(h / TRAY_M), 1)
	var each: float = h / float(count)
	for i: int in count:
		var shade: Color = step.color.darkened(0.08 * float(i % 2)).lightened(0.05 * float(i) / float(count))
		var inset: float = 0.05 * float(i % 2)
		SetScript.add_mesh(body, "Tray%d" % i, SetScript.box_mesh(Vector3(w - inset, each - 0.05, 1.5)), shade,
			Vector3(0.0, -h * 0.5 + each * (float(i) + 0.5), 0.0))
		SetScript.add_mesh(body, "Lip%d" % i, SetScript.box_mesh(Vector3(w, 0.07, 1.6)), shade.darkened(0.25),
			Vector3(0.0, -h * 0.5 + each * float(i) + 0.035, 0.0))


## The steel body under the top, its doors, and the back riser: decor behind the lane (nothing collides).
func _build_body() -> void:
	var length: float = _cm(def.length_cm)
	var under: float = top_y - 0.7 - floor_y # the range top is 4 cm thick
	if under < 0.5:
		return
	var back: float = -_lane_depth * 0.5 - _extra_depth
	var front: float = -_lane_depth * 0.5 - 0.08
	var depth: float = front - back
	var root: Node3D = Node3D.new()
	root.name = "Body"
	add_child(root)
	root.position = Vector3(0.0, floor_y - top_y, 0.0)
	SetScript.add_mesh(root, "Cabinet", SetScript.box_mesh(Vector3(length, under - 0.5, depth)), def.body_color,
		Vector3(length * 0.5, 0.5 + (under - 0.5) * 0.5, back + depth * 0.5))
	SetScript.add_mesh(root, "Kick", SetScript.box_mesh(Vector3(length - 0.6, 0.5, depth - 0.4)), def.panel_color.darkened(0.4),
		Vector3(length * 0.5, 0.25, back + depth * 0.5))
	# Oven doors on the front, each with a handle bar and a window.
	var doors: int = maxi(roundi(def.length_cm / 42.0), 1)
	var door_w: float = length / float(doors)
	for i: int in doors:
		var x: float = door_w * (float(i) + 0.5)
		SetScript.add_mesh(root, "Door%d" % i, SetScript.box_mesh(Vector3(door_w - 0.6, (under - 0.5) * 0.78, 0.12)), def.panel_color,
			Vector3(x, 0.5 + (under - 0.5) * 0.46, front + 0.05))
		SetScript.add_mesh(root, "Window%d" % i, SetScript.box_mesh(Vector3(door_w * 0.55, (under - 0.5) * 0.3, 0.14)), Color(0.07, 0.07, 0.09),
			Vector3(x, 0.5 + (under - 0.5) * 0.55, front + 0.07))
		SetScript.add_mesh(root, "Bar%d" % i, SetScript.box_mesh(Vector3(door_w * 0.62, 0.16, 0.3)), Color(0.78, 0.8, 0.84),
			Vector3(x, 0.5 + (under - 0.5) * 0.8, front + 0.28))
	# The riser: a steel splash panel behind the burners, from the top up, with a shelf rail along its foot.
	var riser_h: float = _cm(def.riser_height_cm)
	SetScript.add_mesh(root, "Riser", SetScript.box_mesh(Vector3(length, riser_h, 0.3)), def.riser_color,
		Vector3(length * 0.5, under + 0.7 + riser_h * 0.5, back + 0.15))
	SetScript.add_mesh(root, "RiserFoot", SetScript.box_mesh(Vector3(length, 0.5, 0.9)), def.riser_color.darkened(0.2),
		Vector3(length * 0.5, under + 0.7 + 0.25, back + 0.5))
	# The gas pipe along the back.
	SetScript.add_mesh(root, "Pipe", SetScript.cylinder_mesh(0.14, 0.14, length), Color(0.75, 0.6, 0.15),
		Vector3(length * 0.5, under + 0.7 + riser_h * 0.35, back + 0.6)).rotation.z = PI * 0.5
