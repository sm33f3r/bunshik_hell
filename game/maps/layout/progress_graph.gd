extends RefCounted
## The soft-lock check. Can he always get from the start of the map to every platform of the way
## through, whatever happened to the things the way depends on? It uses the same hop rules as the
## layout validation (LayoutGeometry.can_hop, from JumpReach), and adds the help a 단무지 gives:
##   - a wheel standing upright on a table lets him bounce up a "bounce" step on that table (the wall
##     of the ledge next to it), and lets him knock it flat and climb a "platform" step;
##   - a wheel lying flat on a table, inside the stretch of the table the data calls useful, lets him
##     climb a "platform" step on that table.
## A side worker (LayoutGeometry.side_workers) is a timed way across: onto his resting hand by a hop, up with it
## (only if his cycle really comes round: a lift, a window, a finite cooldown), to his shoulder and on. His chair
## and legs close the floor lane under him.
## Every spawn entry of a 단무지 is then wasted in turn (killed, knocked flat toward either end, fallen off
## its table). If that leaves no way on, the entry must say `required_for_progress`, and then the way
## must be back after its respawn_delay_s. Nothing here is a typed-in number: it all comes from the layout
## data, the movement tuning and the 단무지's EnemyDef.

const LayoutGeometryScript := preload("res://maps/layout/layout_geometry.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const MapSectionScript := preload("res://maps/layout/map_section.gd")
const SpawnEntryScript := preload("res://maps/layout/spawn_entry.gd")
const JumpReachScript := preload("res://maps/layout/jump_reach.gd")
const EnemyDefScript := preload("res://enemies/enemy_def.gd")
const DoorPlacementScript := preload("res://maps/layout/door_placement.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SideWorkerPlacementScript := preload("res://maps/layout/side_worker_placement.gd")
const PlatformDefScript := preload("res://maps/layout/platform_def.gd")
const FixturePlacementScript := preload("res://maps/layout/fixture_placement.gd")
const HopRouteScript := preload("res://enemies/hop_route.gd")
const FryerVatScript := preload("res://hazards/fryer_vat.gd")
const HandDefScript := preload("res://hazards/fryer_hand_def.gd")
const ArenaDefScript := preload("res://hazards/arena_def.gd")

## A spawn entry of this scene file is a 단무지 wheel.
const WHEEL_SCENE_FILE: String = "danmuji.tscn"

## The ways a wheel is wasted.
const KILLED: String = "killed"
const FLAT_LEFT: String = "knocked flat toward the left end of its table"
const FLAT_RIGHT: String = "knocked flat toward the right end of its table"
const FELL_OFF: String = "fallen off its table"
const MODES: Array[String] = [KILLED, FLAT_LEFT, FLAT_RIGHT, FELL_OFF]

## What a wheel is, as far as the way on is concerned.
const UPRIGHT: String = "upright"
const FLAT_USEFUL: String = "flat (in its useful stretch)"
const GONE: String = "gone"


static func is_wheel(entry: SpawnEntryScript) -> bool:
	return entry.scene != null and entry.scene.resource_path.get_file() == WHEEL_SCENE_FILE


## Every 단무지 spawn entry of the map, section by section.
static func wheel_entries(layout: MapLayoutScript) -> Array[SpawnEntryScript]:
	var out: Array[SpawnEntryScript] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if is_wheel(entry):
				out.append(entry)
	return out


## Every spawn entry the data marks required_for_progress.
static func required_entries(layout: MapLayoutScript) -> Array[SpawnEntryScript]:
	var out: Array[SpawnEntryScript] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.required_for_progress:
				out.append(entry)
	return out


# --- Where a flat wheel ends up ---------------------------------------------------------------------

## The x of the centre of a wheel knocked flat toward `direction` (+1 right, -1 left): it slides at most
## the EnemyDef's knock_slide_m and stops at the end of its table or at something standing on the table
## (a napkin box), keeping its own half width off it.
static func flat_end_x(placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		wheel: EnemyDefScript, entry: SpawnEntryScript, direction: float) -> float:
	var p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, entry.platform_id)
	var start: float = LayoutGeometryScript.x_on(p, entry.along_m)
	var half: float = reach.wheel_diameter * 0.5
	var left_limit: float = p.left
	var right_limit: float = p.right
	for q: LayoutGeometryScript.Placed in placed:
		if q.def.kind == "prop" and q.def.host == p.def.id:
			if q.left >= start:
				right_limit = minf(right_limit, q.left)
			elif q.right <= start:
				left_limit = maxf(left_limit, q.right)
	if direction > 0.0:
		return minf(start + wheel.knock_slide_m, right_limit - half)
	return maxf(start - wheel.knock_slide_m, left_limit + half)


## True when a wheel lying flat at x on its table is where the data says it is any use.
static func flat_is_useful_at(placed: Array[LayoutGeometryScript.Placed], entry: SpawnEntryScript, x: float) -> bool:
	if entry.useful_from_m == entry.useful_to_m:
		return true
	var p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, entry.platform_id)
	var a: float = LayoutGeometryScript.x_on(p, entry.useful_from_m)
	var b: float = LayoutGeometryScript.x_on(p, entry.useful_to_m)
	return x >= minf(a, b) and x <= maxf(a, b)


## What is left of a wasted wheel the instant it is wasted (before any respawn).
static func state_after(placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, wheel: EnemyDefScript,
		entry: SpawnEntryScript, mode: String) -> String:
	if mode == FLAT_LEFT or mode == FLAT_RIGHT:
		var x: float = flat_end_x(placed, reach, wheel, entry, 1.0 if mode == FLAT_RIGHT else -1.0)
		return FLAT_USEFUL if flat_is_useful_at(placed, entry, x) else GONE
	return GONE


## What a wasted wheel is once its respawn delay is over. A required entry is put back upright, unless it
## lies flat where it is useful and the entry says a flat wheel there is fine (usable_when_flat).
static func state_after_respawn(entry: SpawnEntryScript, wasted: String) -> String:
	if not entry.required_for_progress:
		return wasted
	if wasted == FLAT_USEFUL and entry.usable_when_flat:
		return FLAT_USEFUL
	return UPRIGHT


# --- The graph --------------------------------------------------------------------------------------

## `states`: entry -> UPRIGHT / FLAT_USEFUL / GONE. Entries not in it are upright.
static func _helps(layout: MapLayoutScript, states: Dictionary) -> Dictionary:
	var upright: Array[String] = []
	var flat: Array[String] = []
	for entry: SpawnEntryScript in wheel_entries(layout):
		var state: String = String(states.get(entry, UPRIGHT))
		if state == UPRIGHT:
			upright.append(entry.platform_id)
		elif state == FLAT_USEFUL:
			flat.append(entry.platform_id)
	return {"upright": upright, "flat": flat}


## Can he get from `a` to `b` in one step: a plain hop, or a step up a wall that a wheel on `a` helps with.
static func can_step(a: LayoutGeometryScript.Placed, b: LayoutGeometryScript.Placed, reach: JumpReachScript, helps: Dictionary) -> bool:
	if LayoutGeometryScript.can_hop(a, b, reach):
		return true
	var rise: float = b.top - a.top
	var gap: float = maxf(0.0, maxf(b.left - a.right, a.left - b.right))
	if rise <= 0.0 or gap > LayoutGeometryScript.EPS:
		return false # only a wall can be helped
	var upright: Array = helps["upright"]
	var flat: Array = helps["flat"]
	match b.def.rise_basis:
		"bounce":
			return upright.has(a.def.id) and rise <= reach.max_rise("bounce") + LayoutGeometryScript.EPS
		"platform":
			# A flat wheel is a step; an upright one can be knocked flat (the roll is his by then).
			return (flat.has(a.def.id) or upright.has(a.def.id)) and rise <= reach.max_rise("platform") + LayoutGeometryScript.EPS
	return false


## The platforms of the way through that cannot be reached from `start_id` (default: the map's first
## platform). Empty = all reachable. `only_sections` limits which sections' platforms have to be
## reachable (default: all). The floor lane and the chair steps do not count: falling to them is no
## progress. A wall door he can get to leads to another room's floor lane, and from its chair steps to its tables
## (unless the door's flag is in `flags_off` and the layout enforces the lock).
static func unreachable(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		states: Dictionary, start_id: String = "", only_sections: Array[String] = [], flags_off: Array[String] = []) -> Array[String]:
	var helps: Dictionary = _helps(layout, states)
	var nodes: Array[LayoutGeometryScript.Placed] = []
	for p: LayoutGeometryScript.Placed in placed:
		if not p.is_lane():
			nodes.append(p)
	# The side workers' hands and shoulders; a raised hand is only got to by riding it up.
	var lifts: Dictionary = {} # resting hand Placed -> raised hand Placed
	var raised: Array[LayoutGeometryScript.Placed] = []
	for worker: SideWorkerPlacementScript in LayoutGeometryScript.side_workers(layout):
		var places: Array[LayoutGeometryScript.Placed] = LayoutGeometryScript.worker_places(placed, worker, reach.m_per_cm)
		if places.is_empty():
			continue
		nodes.append_array(places)
		raised.append(places[1])
		if lift_works(worker):
			lifts[places[0]] = places[1]
	var out: Array[String] = []
	if nodes.is_empty():
		return out
	var first: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, start_id) if start_id != "" else nodes[0]
	if first == null:
		return ["(no platform '%s')" % start_id]
	var seen: Array[LayoutGeometryScript.Placed] = [first]
	var queue: Array[LayoutGeometryScript.Placed] = [first]
	var entered: Array[String] = []
	while true:
		while not queue.is_empty():
			var a: LayoutGeometryScript.Placed = queue.pop_front()
			for b: LayoutGeometryScript.Placed in nodes:
				var ridden: bool = lifts.get(a) == b
				if not seen.has(b) and (ridden or (not raised.has(b) and can_step(a, b, reach, helps))):
					seen.append(b)
					queue.append(b)
		# A wall door on a floor lane under a table he can reach leads to the floor lane of another room: from
		# its chair steps he can hop up onto that room's tables (the way on through the door).
		var grew: bool = false
		for door: DoorPlacementScript in doors(layout):
			var target: Resource = layout.find_fixture(door.target_door_id)
			if target == null or entered.has(target.platform_id) or not _door_side_reached(door.platform_id, placed, seen):
				continue
			if layout.door_lock_enforced and door.locked_until_flag != "" and flags_off.has(door.locked_until_flag):
				continue # shut
			entered.append(target.platform_id)
			var arrive_x: float = LayoutGeometryScript.item_x(placed, target, layout)
			for t: LayoutGeometryScript.Placed in _hop_from_floor(target.platform_id, placed, reach, layout, arrive_x):
				if nodes.has(t) and not seen.has(t):
					seen.append(t)
					queue.append(t)
					grew = true
		if not grew:
			break
	for p: LayoutGeometryScript.Placed in nodes:
		if not (p.chain and p.def.main_path) or seen.has(p):
			continue
		if only_sections.is_empty() or only_sections.has(p.section_id):
			out.append(p.def.id)
	return out


## The door's own platform is one he has reached: a table he is on, or a floor lane under one.
static func _door_side_reached(platform_id: String, placed: Array[LayoutGeometryScript.Placed], seen: Array[LayoutGeometryScript.Placed]) -> bool:
	var host: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, platform_id)
	if host == null:
		return false
	if host.def.kind != "floor":
		return seen.has(host)
	for p: LayoutGeometryScript.Placed in seen:
		if p.def.kind == "table" and p.right > host.left and p.left < host.right:
			return true
	return false


## Everything he can get onto from a floor lane by hops, through its chair steps (the steps are in `placed`, not in
## the graph's nodes), without using another floor lane: the tables among them are the way up. Where a side worker
## closes the floor, only the stretch he arrives on (`arrive_x`) counts.
static func _hop_from_floor(lane_id: String, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		layout: MapLayoutScript = null, arrive_x: float = NAN) -> Array[LayoutGeometryScript.Placed]:
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, lane_id)
	var out: Array[LayoutGeometryScript.Placed] = []
	if lane == null:
		return out
	if layout != null and not is_nan(arrive_x):
		for stretch: LayoutGeometryScript.Placed in LayoutGeometryScript.lane_stretches(lane, placed, layout, reach.m_per_cm):
			if arrive_x >= stretch.left and arrive_x <= stretch.right:
				lane = stretch
				break
	var seen: Array[LayoutGeometryScript.Placed] = [lane]
	var queue: Array[LayoutGeometryScript.Placed] = [lane]
	while not queue.is_empty():
		var a: LayoutGeometryScript.Placed = queue.pop_front()
		for b: LayoutGeometryScript.Placed in placed:
			if seen.has(b) or b.def.kind == "floor" or b.def.kind == "existing":
				continue
			if not (b.def.kind == "block" or b.def.kind == "table" or b.def.kind == "ledge" or b.def.kind == "prop" or b.def.kind == "sill"):
				continue
			if b.section_id != lane.section_id:
				continue
			if LayoutGeometryScript.can_hop(a, b, reach):
				seen.append(b)
				queue.append(b)
				out.append(b)
	return out


# --- Side workers: a timed way across -----------------------------------------------------------------

## Does his cycle really come round again and again, with a time to get off? (Else his hand is no way across.)
static func lift_works(worker: SideWorkerPlacementScript) -> bool:
	return worker.active() and worker.def.raise_s > 0.0 and worker.def.window_s > 0.0 and worker.def.telegraph_s >= 0.0 \
		and worker.def.return_s >= 0.0 and worker.def.cooldown_s >= 0.0 and is_finite(worker.def.cooldown_s)


## One readable line per soft-lock a side worker could make (empty = none): his cycle must repeat for ever, and from
## every table of his section before him the table behind his back must be reachable.
static func side_worker_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for worker: SideWorkerPlacementScript in LayoutGeometryScript.side_workers(layout):
		if not lift_works(worker):
			out.append("side worker '%s': his hand never takes anyone across (it needs a lift, a window and a finite cooldown)" % worker.id)
		var right: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, worker.right_platform_id)
		if right == null:
			continue
		for from: LayoutGeometryScript.Placed in placed:
			if from.section_id != right.section_id or from.index >= right.index or not (from.chain and from.def.main_path):
				continue
			var cut: Array[String] = unreachable(layout, placed, reach, {}, from.def.id, [right.section_id] as Array[String])
			if cut.has(right.def.id):
				out.append("side worker '%s': from '%s' there is no way on to '%s'" % [worker.id, from.def.id, right.def.id])
	return out


# --- The prep line: stations on a timer ---------------------------------------------------------------

## Can he get from the floor lane `lane_id` up onto the platform `to_id` by hops through its steps?
static func floor_way_up(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		lane_id: String, to_id: String) -> bool:
	for p: LayoutGeometryScript.Placed in _hop_from_floor(lane_id, placed, reach, layout):
		if p.def.id == to_id:
			return true
	return false


## One readable line per soft-lock a kimbab line could make (empty = none): both ways in must work (the hop from its
## entry table over the landing, and the way up from the floor), every solid thing on the counter must be one he can
## jump onto, the sticky patch one he can jump over and that lets go, and the cycle must repeat with a time to cross
## each station that is busy.
static func prep_line_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def == null or not def.has_method("station_spans_cm"):
				continue
			var label: String = "prep line on '%s'" % entry.platform_id
			var counter: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, entry.platform_id)
			var table: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, def.entry_table_id)
			var landing: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, def.landing_platform_id)
			if counter == null or table == null or landing == null:
				out.append("%s: its counter, entry table or landing is not there" % label)
				continue
			if not LayoutGeometryScript.can_hop(table, landing, reach) or not LayoutGeometryScript.can_hop(landing, counter, reach):
				out.append("%s: no way in by hops from '%s'" % [label, table.def.id])
			for to: LayoutGeometryScript.Placed in [landing, counter]:
				if not floor_way_up(layout, placed, reach, def.floor_platform_id, to.def.id):
					out.append("%s: no way up from the floor '%s' to '%s'" % [label, def.floor_platform_id, to.def.id])
			var start: float = LayoutGeometryScript.item_x(placed, entry, layout)
			var end: float = start + def.length_cm() * reach.m_per_cm
			if start < counter.left or end > counter.right:
				out.append("%s: the stations (%.1f..%.1f m) do not fit on it (%.1f..%.1f m)" % [label, start, end, counter.left, counter.right])
			var solids: Dictionary = {"the rice tub": def.tub_height_cm, "the roll": def.roll_diameter_cm,
				"a hand on the counter": def.hand_height_cm,
				"the slice stack": def.slice_thickness_cm * float(def.chops - maxi(def.chops / 3, 1))}
			for strip: Resource in def.strips:
				solids["the %s strips" % strip.name] = strip.height_cm
			for what: String in solids:
				if float(solids[what]) * reach.m_per_cm > reach.max_rise("jump") + LayoutGeometryScript.EPS:
					out.append("%s: %s (%.1f cm) is more than he can jump onto" % [label, what, solids[what]])
			if def.patch_width_cm * reach.m_per_cm > reach.max_gap():
				out.append("%s: the sticky rice is too wide to jump over" % label)
			if def.stick == null or def.stick.timeout_s <= 0.0 or not is_finite(def.stick.timeout_s):
				out.append("%s: the sticky rice must let go by itself" % label)
			for kind: String in ["rice", "fillings", "mat", "knife", "uncut"]:
				if def.station_index(kind) < 0:
					continue
				var width: float = def.stations[def.station_index(kind)].width_cm * reach.m_per_cm
				var busy: float = def.knife_busy_max_s() if kind == "knife" else (def.mat_busy_max_s() if kind == "mat" else 0.0)
				var free: float = def.cycle_min_s() - busy
				var cross: float = width / reach.tuning.max_speed
				if not is_finite(def.cycle_min_s()) or free < cross * 2.0 + 1.0:
					out.append("%s: no window to cross the %s (%.1f s free in a cycle)" % [label, kind, free])
			if def.station_index("knife") >= 0 and def.chops <= 0:
				out.append("%s: the knife needs at least one chop" % label)
	return out


# --- The stove range: knob -> burner -> boil -> steam ------------------------------------------------------

## How far (metres) he can steer sideways out of a steam column and still land on a ledge just beside it.
const STEAM_STEER_M: float = 1.6
## A column must reach this far (metres) over a ledge's top to carry him onto it.
const STEAM_CLEARANCE_M: float = 0.9


## A place that is not a layout platform (a step, a handle, a lid, a stretch of the stove top) as a Placed.
static func _stove_place(id: String, left: float, right: float, top: float, section_id: String) -> LayoutGeometryScript.Placed:
	var def: PlatformDefScript = PlatformDefScript.new()
	def.id = id
	def.kind = "block"
	def.chain = false
	def.main_path = false
	var p: LayoutGeometryScript.Placed = LayoutGeometryScript.Placed.new()
	p.def = def
	p.section_id = section_id
	p.index = -1
	p.chain = false
	p.left = left
	p.right = right
	p.top = top
	return p


## The places of a stove range on its platform: the stretches of the stove top between the pot bodies (a pot is a wall),
## and the steps, handles and lids.
static func stove_places(def: Resource, stove: LayoutGeometryScript.Placed, left_x: float, m_per_cm: float, tipped_pot_id: String = "") -> Array[LayoutGeometryScript.Placed]:
	var out: Array[LayoutGeometryScript.Placed] = []
	var walls: Array[Vector2] = []
	for pot: Resource in def.pots:
		var burner: Resource = def.burner(pot.burner_id)
		if burner != null:
			# A pot that has gone over lies on the same spot as a low box: still a wall, with one place on top and no handles or lid.
			var wide: float = pot.tipped_width_cm if pot.id == tipped_pot_id else pot.width_cm
			walls.append(Vector2(burner.x_cm - wide * 0.5, burner.x_cm + wide * 0.5))
	walls.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var from: float = 0.0
	var i: int = 0
	for wall: Vector2 in walls:
		out.append(_stove_place("%s_top_%d" % [stove.def.id, i], left_x + from * m_per_cm, left_x + wall.x * m_per_cm, stove.top, stove.section_id))
		from = wall.y
		i += 1
	out.append(_stove_place("%s_top_%d" % [stove.def.id, i], left_x + from * m_per_cm, stove.right, stove.top, stove.section_id))
	for place: Dictionary in def.places():
		if tipped_pot_id != "" and String(place["id"]).begins_with(tipped_pot_id + "_"):
			continue
		out.append(_stove_place(String(place["id"]), left_x + float(place["left"]) * m_per_cm, left_x + float(place["right"]) * m_per_cm,
			stove.top + float(place["top"]) * m_per_cm, stove.section_id))
	for pot: Resource in def.pots:
		var burner: Resource = def.burner(pot.burner_id)
		if pot.id == tipped_pot_id and burner != null:
			out.append(_stove_place("%s_tipped" % pot.id, left_x + (burner.x_cm - pot.tipped_width_cm * 0.5) * m_per_cm,
				left_x + (burner.x_cm + pot.tipped_width_cm * 0.5) * m_per_cm, stove.top + pot.tipped_height_cm * m_per_cm, stove.section_id))
	return out


## Everything he can stand on by hops from `start`, over `universe` (steam lifts of the pots in `lifting` count too).
static func stove_reached(start: Array[LayoutGeometryScript.Placed], universe: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		lifts: Array[Dictionary]) -> Array[LayoutGeometryScript.Placed]:
	var seen: Array[LayoutGeometryScript.Placed] = start.duplicate()
	var queue: Array[LayoutGeometryScript.Placed] = start.duplicate()
	while true:
		while not queue.is_empty():
			var a: LayoutGeometryScript.Placed = queue.pop_front()
			for b: LayoutGeometryScript.Placed in universe:
				if not seen.has(b) and LayoutGeometryScript.can_hop(a, b, reach):
					seen.append(b)
					queue.append(b)
		# A pot whose lid he can stand on carries him up to any ledge beside its column that its steam clears.
		var grew: bool = false
		for lift: Dictionary in lifts:
			if not seen.has(lift["lid"]):
				continue
			for b: LayoutGeometryScript.Placed in universe:
				if seen.has(b) or b.top <= lift["lid"].top:
					continue
				var gap: float = maxf(0.0, maxf(b.left - float(lift["right"]), float(lift["left"]) - b.right))
				if b.top <= float(lift["top"]) - STEAM_CLEARANCE_M and gap <= STEAM_STEER_M:
					seen.append(b)
					queue.append(b)
					grew = true
		if not grew:
			break
	return seen


## One readable line per soft-lock of a stove range (empty = none). The way from the entry counter to the stove, then
## to the exit platform (the hood ledge), must be: not possible without a steam lift; possible with exactly one required lift;
## that lift's burner lit by a knob (or lit from the start), its pot able to boil; and from every place he can be after it
## (the ledges included) he can always get back to that knob, which is never used up. The steps up to a lid, the knob's
## height and the steam's reach are measured with the same hop rules as the rest of the map.
static func stove_def_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		def: Resource, platform_id: String, left_x: float, tipped_pot_id: String = "") -> Array[String]:
	var out: Array[String] = []
	var label: String = "stove range on '%s'" % platform_id
	if tipped_pot_id != "":
		label += " with pot '%s' tipped over" % tipped_pot_id
	var stove: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, platform_id)
	var entry: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, def.entry_platform_id)
	var exit_p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, def.exit_platform_id)
	if stove == null or entry == null or exit_p == null:
		out.append("%s: its stove, entry counter or exit platform is not there" % label)
		return out
	if absf((stove.right - stove.left) - def.length_cm * reach.m_per_cm) > 0.01:
		out.append("%s: the range is %.2f m but its data says %.2f m" % [label, stove.right - stove.left, def.length_cm * reach.m_per_cm])
	var places: Array[LayoutGeometryScript.Placed] = stove_places(def, stove, left_x, reach.m_per_cm, tipped_pot_id)
	var universe: Array[LayoutGeometryScript.Placed] = places.duplicate()
	for p: LayoutGeometryScript.Placed in placed:
		if p.section_id == stove.section_id and p.def.kind != "floor" and p.def.kind != "block" and p != stove:
			universe.append(p) # the rack and the hood ledge
	universe.append(stove)
	var starts: Array[LayoutGeometryScript.Placed] = [entry]
	if not LayoutGeometryScript.can_hop(entry, places[0], reach):
		out.append("%s: no hop from '%s' onto the range" % [label, entry.def.id])
	# The steam of every pot that can boil (its burner lit from the start, or one a knob lights).
	var lifts: Array[Dictionary] = []
	for pot: Resource in def.pots:
		if pot.id == tipped_pot_id:
			continue # it has gone over: no lid, no steam
		var burner: Resource = def.burner(pot.burner_id)
		var lid: LayoutGeometryScript.Placed = null
		for p: LayoutGeometryScript.Placed in places:
			if p.def.id == "%s_lid" % pot.id:
				lid = p
		if burner == null or lid == null:
			out.append("%s: pot '%s' has no burner or lid" % [label, pot.id])
			continue
		if pot.heat_up_s <= 0.0 or not is_finite(pot.heat_up_s) or pot.cool_down_s < 0.0 or not is_finite(pot.cool_down_s):
			out.append("%s: pot '%s' has no finite times to boil and to stop" % [label, pot.id])
		if pot.lift_speed_mps <= 0.0 or pot.steam_top_cm <= 0.0:
			out.append("%s: pot '%s' has steam that lifts nothing" % [label, pot.id])
		if not burner.start_on and def.knobs_of(burner.id).is_empty():
			out.append("%s: no knob lights burner '%s' of pot '%s', so it can never boil" % [label, burner.id, pot.id])
			continue # it can never boil: no lift
		var centre: float = left_x + burner.x_cm * reach.m_per_cm
		var half: float = pot.width_cm * pot.steam_width_fraction * 0.5 * reach.m_per_cm
		lifts.append({"pot": pot, "lid": lid, "left": centre - half, "right": centre + half,
			"top": lid.top + pot.steam_top_cm * reach.m_per_cm})
	var without: Array[LayoutGeometryScript.Placed] = stove_reached(starts, universe, reach, [] as Array[Dictionary])
	var with_all: Array[LayoutGeometryScript.Placed] = stove_reached(starts, universe, reach, lifts)
	if tipped_pot_id != "":
		# The pot lies as a solid box in the lane: he must be able to hop up onto it (from a step beside it) to get past.
		var lying: LayoutGeometryScript.Placed = LayoutGeometryScript.find(universe, "%s_tipped" % tipped_pot_id)
		if lying == null or not stove_reached(starts, universe, reach, [] as Array[Dictionary]).has(lying):
			out.append("%s: the pot lies as a wall he cannot hop up onto" % label)
	if without.has(exit_p):
		out.append("%s: '%s' can be reached without any steam: no lift is needed" % [label, exit_p.def.id])
	if not with_all.has(exit_p):
		out.append("%s: '%s' cannot be reached, even with the steam of every pot that can boil" % [label, exit_p.def.id])
	else:
		var required: Array[String] = []
		for lift: Dictionary in lifts:
			var others: Array[Dictionary] = lifts.filter(func(l: Dictionary) -> bool: return l != lift)
			if not stove_reached(starts, universe, reach, others).has(exit_p):
				required.append(lift["pot"].id)
				if lift["pot"].get("tippable"):
					out.append("%s: pot '%s' is the required steam lift and can be tipped over, which would take the way on away" % [label, lift["pot"].id])
				var burner: Resource = def.burner(lift["pot"].burner_id)
				if def.knobs_of(burner.id).is_empty():
					out.append("%s: no knob lights burner '%s' of pot '%s', and the way on needs its steam" % [label, burner.id, lift["pot"].id])
		if required.size() != 1:
			out.append("%s: expected exactly one required steam lift, found %d (%s)" % [label, required.size(), ", ".join(required)])
	# Every knob: on the stove top, low enough to stomp, standing in a stretch he can get to; and the knobs of the required
	# lifts are within reach again from every place he can be.
	for knob: Resource in def.knobs:
		if def.burner(knob.burner_id) == null:
			out.append("%s: knob '%s' is linked to a burner that is not there" % [label, knob.id])
			continue
		var x: float = left_x + knob.x_cm * reach.m_per_cm
		var home: LayoutGeometryScript.Placed = null
		for p: LayoutGeometryScript.Placed in places:
			if p.def.id.begins_with("%s_top_" % stove.def.id) and x >= p.left and x <= p.right:
				home = p
		if home == null:
			out.append("%s: knob '%s' is not on a stretch of the stove top (inside a pot?)" % [label, knob.id])
			continue
		if not with_all.has(home):
			out.append("%s: knob '%s' cannot be reached" % [label, knob.id])
		if knob.height_cm * reach.m_per_cm > reach.max_rise("jump"):
			out.append("%s: knob '%s' is too tall to jump onto" % [label, knob.id])
		for place: LayoutGeometryScript.Placed in with_all:
			if place.top > stove.top and not stove_reached([place] as Array[LayoutGeometryScript.Placed], universe, reach, [] as Array[Dictionary]).has(home):
				out.append("%s: from '%s' he cannot get back to knob '%s'" % [label, place.def.id, knob.id])
	# The way up from the floor reaches the stove too.
	if not floor_way_up(layout, placed, reach, def.floor_platform_id, stove.def.id):
		out.append("%s: no way up from the floor '%s' onto the range" % [label, def.floor_platform_id])
	# A pot that can go over lies as a low step (no handles, no lid, no steam): the same proofs must hold without it.
	if tipped_pot_id == "":
		for pot: Resource in def.pots:
			var burner_def: Resource = def.burner(pot.burner_id)
			if not pot.get("tippable") or burner_def == null:
				continue
			out.append_array(stove_def_problems(layout, placed, reach, def, platform_id, left_x, pot.id))
	return out


## The stove ranges of the map (a spawn whose def has burners), each checked with its def from the data.
static func stove_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def == null or not def.has_method("knobs_of"):
				continue
			out.append_array(stove_def_problems(layout, placed, reach, def, entry.platform_id, LayoutGeometryScript.item_x(placed, entry, layout)))
	return out


# --- The fryer: the oil always has a quick way out (task 3c-ii-d) --------------------------------------------

## How far apart (metres) the oil surface is sampled, and (seconds) the baskets' cycle.
const OIL_SAMPLE_M: float = 0.1
const OIL_SAMPLE_S: float = 0.25
## The tallest 튀김's height over its feet (real cm, a bit over the large 김말이's 3.6) and the room the shelf leaves over it.
const PIECE_TOP_CM: float = 4.0


## The vats of a fryer def as Placed-like x ranges with the surface he floats at: [{"left", "right", "float_y", "rim_y"}].
## Empty when a rim is missing.
static func fryer_vats(def: Resource, placed: Array[LayoutGeometryScript.Placed], m_per_cm: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rims: Array[LayoutGeometryScript.Placed] = []
	for id: String in def.rim_platform_ids:
		var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if rim == null:
			return [] as Array[Dictionary]
		rims.append(rim)
	for i: int in rims.size() - 1:
		out.append({"left": rims[i].right, "right": rims[i + 1].left, "rim_y": rims[i].top,
			"float_y": rims[i].top - float(def.call("float_drop_cm")) * m_per_cm})
	return out


## The fry baskets of a fryer def at their up height, one per vat, as Placed (left, right, the floor's top): the platforms the
## route crosses. Empty without a basket def.
static func basket_places(def: Resource, placed: Array[LayoutGeometryScript.Placed], m_per_cm: float) -> Array[LayoutGeometryScript.Placed]:
	var out: Array[LayoutGeometryScript.Placed] = []
	var basket: Resource = def.get("basket")
	if basket == null:
		return out
	var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.rim_platform_ids[0])) if not def.rim_platform_ids.is_empty() else null
	var half: float = float(basket.width_cm) * m_per_cm * 0.5
	var vats: Array[Dictionary] = fryer_vats(def, placed, m_per_cm)
	for i: int in vats.size():
		var vat: Dictionary = vats[i]
		var p: LayoutGeometryScript.Placed = LayoutGeometryScript.Placed.new()
		p.def = PlatformDefScript.new()
		p.def.id = "fryer_basket_%d" % i
		p.def.kind = "table"
		p.section_id = rim.section_id if rim != null else ""
		p.index = rim.index if rim != null else 0
		var middle: float = (float(vat["left"]) + float(vat["right"])) * 0.5
		p.left = middle - half
		p.right = middle + half
		p.top = float(vat["rim_y"]) - float(basket.up_drop_cm) * m_per_cm
		p.thickness = float(basket.floor_cm) * m_per_cm
		p.chain = false
		out.append(p)
	return out


## The seconds one hop takes at the safety margin: up and down a full jump.
static func hop_time_s(reach: JumpReachScript) -> float:
	return reach.tuning.jump_velocity / reach.tuning.gravity + reach.fall_time(reach.jump_height)


## One readable line per problem of the way over a fryer (empty = none): the floor under it is closed (a cabinet higher than a
## jump), the way is rim -> basket -> rim -> basket -> rim by plain hops (a basket at its up height), no vat can be jumped without
## a basket (so the baskets are required), the way ends on open floor on the right, and the baskets' timing works: at least one
## standable at any moment, no two lifted at once, and every standable stretch long enough for two hops and the margin. The
## timed-platform model of the baskets is the cycle in their def (the same functions the game runs).
static func fryer_route_problems(def: Resource, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		rims: Array[LayoutGeometryScript.Placed], label: String) -> Array[String]:
	var out: Array[String] = []
	var basket: Resource = def.get("basket")
	if basket == null:
		return out
	var m: float = reach.m_per_cm
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.floor_platform_id))
	if not bool(def.get("cabinet")):
		out.append("%s: the floor under the fryer is open (no cabinet): the way over the baskets is not required" % label)
	elif lane != null:
		var height: float = rims[0].top - float(def.body_height_cm) * m - lane.top
		if height <= reach.jump_height + LayoutGeometryScript.EPS:
			out.append("%s: the cabinet is only %.2f m high: he could jump onto it and walk the floor route" % [label, height])
	var places: Array[LayoutGeometryScript.Placed] = basket_places(def, placed, m)
	if places.size() != rims.size() - 1:
		out.append("%s: needs one basket in each of its %d vats" % [label, rims.size() - 1])
		return out
	for i: int in places.size():
		if LayoutGeometryScript.can_hop(rims[i], rims[i + 1], reach):
			out.append("%s: vat %d can be jumped across without its basket: the baskets are not needed" % [label, i])
		if not LayoutGeometryScript.can_hop(rims[i], places[i], reach):
			out.append("%s: from rim '%s' to the basket of vat %d is out of one hop (gap %.2f m)" % [
				label, rims[i].def.id, i, maxf(0.0, places[i].left - rims[i].right)])
		if not LayoutGeometryScript.can_hop(places[i], rims[i + 1], reach):
			out.append("%s: from the basket of vat %d to rim '%s' is out of one hop (gap %.2f m)" % [
				label, i, rims[i + 1].def.id, maxf(0.0, rims[i + 1].left - places[i].right)])
	# The way ends on open floor to the right of the fryer (a drop from the last rim).
	if lane != null and lane.right < rims[-1].right + 2.0:
		out.append("%s: no open floor on the right of the fryer to drop down to" % label)
	if lane != null and lane.top >= rims[-1].top:
		out.append("%s: the floor is not below the last rim" % label)
	for line: String in basket.call("cycle_problems", places.size()):
		out.append("%s: %s" % [label, line])
	var stand: float = (float(basket.up_s) + float(basket.rattle_s))
	var needed: float = 2.0 * hop_time_s(reach) + float(basket.crossing_margin_s)
	if stand < needed:
		out.append("%s: a basket stays up %.1f s, the crossing needs %.1f s (two hops and a margin)" % [label, stand, needed])
	return out


## One readable line per problem of the cook's right hand and the high shelf (empty = none; task 3c-ii-e2, changed in 3c-iii-a2-1): its numbers, the
## skimmer's head never meets its basket, standing on it is not being in the oil, the shelf is out of every jump (and a toss's) and off the hop
## chain (the flick is the ONLY way onto it, and since 3c-iii-a2-1 the shelf is the REQUIRED way on: the loft is up from it, see loft_problems),
## it ends ahead of where the basket route lands, the flick (the fixed launch of the data, from wherever he can stand on the head) lands on it
## clear of its side, and its DDEOK slot is named in the layout.
static func fryer_hand_problems(def: Resource, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		rims: Array[LayoutGeometryScript.Placed], label: String, layout: MapLayoutScript = null) -> Array[String]:
	var out: Array[String] = []
	var hand: HandDefScript = def.get("right_hand") as HandDefScript
	if hand == null:
		return out
	var m: float = reach.m_per_cm
	for line: String in hand.problems(def.get("basket")):
		out.append("%s: right hand: %s" % [label, line])
	var vats: Array[Dictionary] = fryer_vats(def, placed, m)
	if hand.vat_index < 0 or hand.vat_index >= vats.size():
		out.append("%s: the skimmer sweeps vat %d, which does not exist" % [label, hand.vat_index])
		return out
	var vat: Dictionary = vats[hand.vat_index]
	var left: float = rims[0].left
	var oil_y: float = float(vat["rim_y"]) - float(def.oil_below_rim_cm) * m
	if hand.head_over_oil_cm * m <= FryerVatScript.IN_BAND_M + 0.01:
		out.append("%s: the skimmer's top is only %.2f m over the oil: standing on it would be standing in the oil" % [label, hand.head_over_oil_cm * m])
	var vl: float = (float(vat["left"]) - left) / m
	var vr: float = (float(vat["right"]) - left) / m
	var rest_top: float = float(def.oil_below_rim_cm) + hand.rest_over_rim_cm
	var basket: Resource = def.get("basket")
	if basket != null and hand.vat_index < int(basket.get("offsets_s").size()):
		for line: String in hand.basket_conflicts(basket, hand.vat_index, (vl + vr) * 0.5, vl, vr, float(def.oil_below_rim_cm), float(def.float_sink_cm), rest_top):
			out.append("%s: %s" % [label, line])
	# The shelf.
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, hand.shelf_platform_id)
	if shelf == null:
		out.append("%s: no shelf platform '%s'" % [label, hand.shelf_platform_id])
		return out
	if shelf.chain or shelf.def.main_path:
		out.append("%s: the shelf '%s' is on the hop chain (it is reached by the flick only: the graph must not count a hop onto it)" % [label, shelf.def.id])
	var toss_up: float = 0.0
	if basket != null:
		toss_up = float(basket.toss_up_mps) * float(basket.toss_up_mps) / (2.0 * reach.tuning.gravity)
	for p: LayoutGeometryScript.Placed in placed:
		if p == shelf or p.def.kind == "existing" or p.right < shelf.left - reach.jump_distance - 1.0 or p.left > shelf.right + reach.jump_distance + 1.0:
			continue
		if p.def.kind != "floor" and p.top <= shelf.top and LayoutGeometryScript.can_hop(p, shelf, reach):
			out.append("%s: the shelf can be reached by a plain hop from '%s'" % [label, p.def.id])
		if shelf.top - p.top <= reach.jump_height + toss_up and p.def.kind != "floor" and p.top <= shelf.top:
			out.append("%s: the shelf is only %.2f m over '%s': a jump (%.2f m) and a basket's toss (%.2f m) get there" % [
				label, shelf.top - p.top, p.def.id, reach.jump_height, toss_up])
	# Over the floor lane and above it (the way down from the shelf is gone: the loft is up from its right end, see loft_problems).
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.floor_platform_id))
	if lane == null:
		out.append("%s: no floor lane under the shelf" % label)
	else:
		if shelf.right > lane.right + LayoutGeometryScript.EPS or shelf.left < lane.left - LayoutGeometryScript.EPS:
			out.append("%s: the shelf is not over the floor lane" % label)
		if lane.top >= shelf.top - shelf.thickness:
			out.append("%s: the floor is not below the shelf" % label)
	if shelf.right < rims[-1].right + 1.0:
		out.append("%s: the shelf must end ahead of where the basket route lands (right of the last rim by 1 m), it ends %.2f m after it" % [label, shelf.right - rims[-1].right])
	# The flick: thrown from the head at its launch time, from the left, the middle and the right of it.
	var pose: Dictionary = hand.skimmer_at(hand.launch_time(), vl, vr, rest_top)
	var feet_y: float = oil_y + float(pose["y"]) * m
	var half_room: float = hand.head_width_cm * m * 0.5 - 0.32
	for offset: float in [-half_room, 0.0, half_room]:
		var x: float = left + float(pose["x"]) * m + offset
		var result: Dictionary = HandDefScript.flick_landing(reach.tuning, hand.launch_mps, x, feet_y, shelf.left, shelf.right, shelf.top)
		var where: String = "the flick from %.2f m (%+.2f on the head)" % [x, offset]
		if not bool(result["lands"]):
			out.append("%s: %s does not land on the shelf (comes down at x=%.2f m, the shelf is %.2f..%.2f m)" % [label, where, float(result["x"]), shelf.left, shelf.right])
		elif float(result["x"]) < shelf.left + hand.landing_margin_m or float(result["x"]) > shelf.right - hand.landing_margin_m:
			out.append("%s: %s lands at the shelf's very end (x=%.2f m)" % [label, where, float(result["x"])])
		if float(result["clear"]) < hand.side_clearance_m:
			out.append("%s: %s runs into the shelf's side (feet %.2f m over its top when he reaches it)" % [label, where, float(result["clear"])])
	# The slot kept for the DDEOK collectible: named in the layout, on the shelf, nothing built.
	if layout != null:
		var slot: Resource = null
		for section: MapSectionScript in layout.sections:
			for marker: Resource in section.markers:
				if String(marker.id) == hand.shelf_marker_id:
					slot = marker
		if slot == null:
			out.append("%s: no hidden-spot slot '%s' on the shelf in the layout" % [label, hand.shelf_marker_id])
		elif String(slot.platform_id) != hand.shelf_platform_id:
			out.append("%s: the slot '%s' is not on the shelf" % [label, hand.shelf_marker_id])
	return out


## The exit within one plain jump from a point of the oil surface (x, float_y): a platform of `exits` he can jump up onto
## from there (not lower than the oil, a rise at most his jump at the margin, and its nearest edge within the distance that
## rise allows at the margin). "" = none.
static func oil_exit(x: float, float_y: float, exits: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> String:
	for p: LayoutGeometryScript.Placed in exits:
		var rise: float = p.top - float_y
		if rise < 0.0 or rise > reach.max_rise("jump") + LayoutGeometryScript.EPS:
			continue # out of a vat is up: over its wall onto something no higher than his jump
		var gap: float = maxf(0.0, maxf(p.left - x, x - p.right))
		var allowed: float = JumpReachScript.SAFETY * reach.distance_for_rise(rise)
		if gap <= allowed + LayoutGeometryScript.EPS:
			return p.def.id
	return ""


## One readable line per problem of a fryer (empty = none). The exit rule: from EVERY point of every vat's oil surface a rim or
## another standable platform (not a floor lane) is within one plain jump, so the oil (1 heart a second) always has a quick
## way out. Also: the rims are there, level, left to right with room for a vat between; the oil is under the rims; every
## landing range of its 튀김 is open floor of the fryer's floor lane (no platform over it, clear of the fryer); the arc goes
## over the rims; the rims are as thick as the fryer's body.
static func fryer_def_problems(def: Resource, entry_platform_id: String, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		layout: MapLayoutScript = null) -> Array[String]:
	var out: Array[String] = []
	var label: String = "fryer on '%s'" % entry_platform_id
	var m: float = reach.m_per_cm
	var rims: Array[LayoutGeometryScript.Placed] = []
	for id: String in def.rim_platform_ids:
		var rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if rim == null:
			out.append("%s: no rim platform '%s'" % [label, id])
			return out
		rims.append(rim)
	if rims.size() < 2:
		out.append("%s: needs at least two rims (one vat)" % label)
		return out
	if rims[0].def.id != entry_platform_id:
		out.append("%s: it must stand on its first rim '%s'" % [label, rims[0].def.id])
	for i: int in rims.size():
		if absf(rims[i].top - rims[0].top) > LayoutGeometryScript.EPS:
			out.append("%s: rim '%s' is not level with the others" % [label, rims[i].def.id])
		if absf(rims[i].thickness - float(def.body_height_cm) * m) > 0.01:
			out.append("%s: rim '%s' is %.2f m thick, the fryer's body %.2f m" % [label, rims[i].def.id, rims[i].thickness, float(def.body_height_cm) * m])
		if i > 0 and rims[i].left <= rims[i - 1].right + LayoutGeometryScript.EPS:
			out.append("%s: no vat between '%s' and '%s'" % [label, rims[i - 1].def.id, rims[i].def.id])
	if float(def.oil_below_rim_cm) <= 0.0 or float(def.call("float_drop_cm")) >= float(def.body_height_cm):
		out.append("%s: the oil must be under the rims and over the stand" % label)
	# The exit rule. What he can get out onto: every platform that is not a floor lane.
	var exits: Array[LayoutGeometryScript.Placed] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor" and p.def.kind != "existing":
			exits.append(p)
	# A basket is an exit only in its up phase: the rule is checked at every moment of its cycle (a time of -1: no basket at all).
	var baskets: Array[LayoutGeometryScript.Placed] = basket_places(def, placed, m)
	var basket_def: Resource = def.get("basket")
	var moments: Array[float] = [-1.0]
	if basket_def != null:
		moments.clear()
		var at: float = 0.0
		while at < float(basket_def.call("cycle_s")):
			moments.append(at)
			at += OIL_SAMPLE_S
	var vat_index: int = 0
	for vat: Dictionary in fryer_vats(def, placed, m):
		var x: float = float(vat["left"])
		var failed: bool = false
		while x <= float(vat["right"]) + LayoutGeometryScript.EPS and not failed:
			for moment: float in moments:
				var open: Array[LayoutGeometryScript.Placed] = exits.duplicate()
				for i: int in baskets.size():
					if moment >= 0.0 and basket_def.call("standable", basket_def.call("phase_at", basket_def.call("local_time", moment, i))):
						open.append(baskets[i])
				if oil_exit(minf(x, float(vat["right"])), float(vat["float_y"]), open, reach) == "":
					out.append("%s: from x=%.2f m in vat %d (%.2f..%.2f m) no rim or ledge is within one jump%s: the oil has no quick way out" % [
						label, x, vat_index, float(vat["left"]), float(vat["right"]), (" at t=%.2f s of the baskets' cycle" % moment) if moment >= 0.0 else ""])
					failed = true
					break
			x += OIL_SAMPLE_M
		vat_index += 1
	out.append_array(fryer_route_problems(def, placed, reach, rims, label))
	out.append_array(fryer_hand_problems(def, placed, reach, rims, label, layout))
	# The spawner's landing ranges: open floor of its floor lane, clear of the fryer.
	var spawn_def: Resource = def.spawner
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, def.floor_platform_id)
	if spawn_def != null:
		if lane == null:
			out.append("%s: no floor lane '%s' for its 튀김 to land on" % [label, def.floor_platform_id])
		elif float(spawn_def.apex_over_rim_cm) <= 0.0:
			out.append("%s: the 튀김's arc must go over the rims" % label)
		for r: Vector2 in spawn_def.landing_ranges_cm:
			var a: float = rims[0].left + minf(r.x, r.y) * m
			var b: float = rims[0].left + maxf(r.x, r.y) * m
			var where: String = "%s: landing range %.0f..%.0f cm" % [label, r.x, r.y]
			if lane != null and (a < lane.left - LayoutGeometryScript.EPS or b > lane.right + LayoutGeometryScript.EPS):
				out.append("%s is not on the floor lane '%s'" % [where, lane.def.id])
			if b > rims[0].left and a < rims[-1].right:
				out.append("%s is under the fryer" % where)
			for p: LayoutGeometryScript.Placed in placed:
				if p.def.kind != "floor" and p.right > a and p.left < b:
					# A shelf whose underside is over the 튀김's arc (and the tallest piece on top of it) is no roof for them.
					if p.top - p.thickness >= rims[0].top + (float(spawn_def.apex_over_rim_cm) + PIECE_TOP_CM) * m:
						continue
					out.append("%s: '%s' stands over it (not open floor)" % [where, p.def.id])
		for id: String in spawn_def.weights:
			if spawn_def.piece_def(String(id)) == null:
				out.append("%s: no piece def '%s' for its weight" % [label, id])
	return out


## The fryers of the map (a spawn whose def has an oil surface), each checked with its def from the data.
static func fryer_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def == null or not def.has_method("float_drop_cm"):
				continue
			out.append_array(fryer_def_problems(def, entry.platform_id, placed, reach, layout))
	return out


# --- The manager's loft (task 3c-iii-a2-1) ---------------------------------------------------------------

## The open floor beyond the loft the arena needs at least (metres, 🟡: ~15 m is built).
const LOFT_ARENA_MIN_M: float = 10.0
## The desk top's height over the loft floor must be a real desk's (real cm 🔍).
const DESK_HEIGHT_RANGE_CM: Vector2 = Vector2(72.0, 75.0)


## Everything he can hop to from `start` (not through a floor lane, not through `skip` ids), the start not counted. `extra` adds places that
## are not on the map's list (a basket at its up height).
static func hop_reach(start: LayoutGeometryScript.Placed, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		skip: Array[String] = [], extra: Array[LayoutGeometryScript.Placed] = []) -> Array[LayoutGeometryScript.Placed]:
	return _hop_tree(start, placed, reach, skip, extra)["reached"]


## ... and how: {"reached": Array[Placed], "from": {Placed: the Placed it was reached from}}.
static func _hop_tree(start: LayoutGeometryScript.Placed, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		skip: Array[String], extra: Array[LayoutGeometryScript.Placed]) -> Dictionary:
	var nodes: Array[LayoutGeometryScript.Placed] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor" and p.def.kind != "existing" and not skip.has(p.def.id):
			nodes.append(p)
	nodes.append_array(extra)
	var reached: Array[LayoutGeometryScript.Placed] = []
	var from: Dictionary = {}
	var queue: Array[LayoutGeometryScript.Placed] = [start]
	while not queue.is_empty():
		var a: LayoutGeometryScript.Placed = queue.pop_front()
		for b: LayoutGeometryScript.Placed in nodes:
			if b == start or reached.has(b):
				continue
			if LayoutGeometryScript.can_hop(a, b, reach):
				reached.append(b)
				from[b] = a
				queue.append(b)
	return {"reached": reached, "from": from}


## A stretch of a floor lane as a place he can stand on (left..right).
static func lane_part(lane: LayoutGeometryScript.Placed, left: float, right: float) -> LayoutGeometryScript.Placed:
	var p: LayoutGeometryScript.Placed = LayoutGeometryScript.Placed.new()
	p.def = lane.def
	p.section_id = lane.section_id
	p.index = lane.index
	p.chain = false
	p.left = left
	p.right = right
	p.top = lane.top
	p.thickness = lane.thickness
	return p


## The way from the shelf up to the desk, as the places he hops through (the shelf first, the desk last; empty = none): the shelf's right
## end, the filing cabinet's drawers, the loft floor, the binder steps, the desk.
static func loft_route(def: Resource, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, shelf_id: String) -> Array[LayoutGeometryScript.Placed]:
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, shelf_id)
	var desk: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.desk_platform_id))
	var out: Array[LayoutGeometryScript.Placed] = []
	if shelf == null or desk == null:
		return out
	var tree: Dictionary = _hop_tree(shelf, placed, reach, [] as Array[String], [] as Array[LayoutGeometryScript.Placed])
	var from: Dictionary = tree["from"]
	if not from.has(desk):
		return out
	var at: LayoutGeometryScript.Placed = desk
	while at != shelf:
		out.push_front(at)
		at = from[at]
	out.push_front(shelf)
	return out


## The skimmer's fryer of the map (the one with a right hand), null = none.
static func right_hand_fryer(layout: MapLayoutScript) -> Resource:
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def != null and def.has_method("float_drop_cm") and def.get("right_hand") != null:
				return def
	return null


## One readable line per problem of the manager's loft (empty = none): the way on is basket route -> skimmer flick -> shelf -> filing
## cabinet -> loft -> binder steps (temporary) -> desk -> 찜기 -> the one-way drop. The flick is the ONLY way onto the shelf (nothing is a hop
## onto the shelf, the loft or the desk from the floor, the rims or the baskets), every rise up from the shelf is within a safe jump, the
## loft shuts the floor past the fryer (taller than a jump, the floor on beyond it is the arena), a fall onto the floor past the fryer can
## always climb back up to rim 3 (so a missed flick can be tried again), the binder steps are flagged `temporary_step` and are the only way
## up to the desk, the 찜기 is on the desk (the same id) on a 부르스타, the desk is a real desk's height, the rat's nest and the cable have
## their empty named spots, and the drop off the loft's right end cannot be climbed back (nothing in the arena, nothing over it).
## Since a2-3 the drop is the hole at the end of the passage (see passage_problems): the end wall stands past the hole, over the arena.
static func loft_def_problems(def: Resource, entry_platform_id: String, layout: MapLayoutScript,
		placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	var label: String = "loft on '%s'" % entry_platform_id
	var m: float = reach.m_per_cm
	for line: String in def.call("staging_problems"):
		out.append("%s: %s" % [label, line])
	var loft: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.loft_platform_id))
	var desk: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.desk_platform_id))
	if loft == null or desk == null:
		out.append("%s: no platform '%s' or '%s'" % [label, def.loft_platform_id, def.desk_platform_id])
		return out
	if entry_platform_id != loft.def.id:
		out.append("%s: it must stand on the loft floor '%s'" % [label, loft.def.id])
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.floor_at(placed, loft.center_x())
	if lane == null:
		out.append("%s: no floor lane under the loft" % label)
		return out
	# The only way on: the flick onto the shelf.
	var fryer: Resource = right_hand_fryer(layout)
	var shelf_id: String = ""
	if fryer == null:
		out.append("%s: no fryer with a right hand: the skimmer's flick onto the shelf is the only way to the loft" % label)
	else:
		shelf_id = String(fryer.right_hand.shelf_platform_id)
	var route: Array[LayoutGeometryScript.Placed] = loft_route(def, placed, reach, shelf_id)
	if route.is_empty():
		out.append("%s: no way of hops from the shelf '%s' up to the desk" % [label, shelf_id])
	var ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in route:
		ids.append(p.def.id)
	if not route.is_empty():
		if not ids.has(loft.def.id):
			out.append("%s: the way from the shelf to the desk does not go through the loft floor" % label)
		for i: int in route.size() - 1:
			var rise: float = route[i + 1].top - route[i].top
			if rise > reach.max_rise("jump") + LayoutGeometryScript.EPS:
				out.append("%s: the rise from '%s' to '%s' is %.2f m, over a safe jump (%.2f m)" % [label, ids[i], ids[i + 1], rise, reach.max_rise("jump")])
	# Required: no hop of any kind from the floor past the fryer, the boxes, the rims or the baskets leads onto the shelf, the loft or the desk.
	var open_floor: LayoutGeometryScript.Placed = lane_part(lane, lane.left, loft.left)
	var baskets: Array[LayoutGeometryScript.Placed] = []
	if fryer != null:
		baskets = basket_places(fryer, placed, m)
	var without: Array[LayoutGeometryScript.Placed] = hop_reach(open_floor, placed, reach, [] as Array[String], baskets)
	var beyond: Array[String] = []
	for p: LayoutGeometryScript.Placed in without:
		if p == loft or p == desk or ids.has(p.def.id):
			beyond.append(p.def.id)
	if not beyond.is_empty():
		out.append("%s: the loft route can be reached without the skimmer's flick (by hops from the floor, the rims or the baskets): %s" % [label, ", ".join(beyond)])
	# A missed flick or a fall: from the floor past the fryer he can hop back up to rim 3.
	if fryer != null:
		var last_rim: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(fryer.rim_platform_ids[fryer.rim_platform_ids.size() - 1]))
		if last_rim != null:
			var past: LayoutGeometryScript.Placed = lane_part(lane, last_rim.right, loft.left)
			if not hop_reach(past, placed, reach).has(last_rim):
				out.append("%s: from the floor past the fryer he cannot hop back up to rim '%s': a missed flick would be a dead end" % [label, last_rim.def.id])
	# The loft shuts the floor, and beyond it is the empty arena.
	if not loft.def.closes_floor:
		out.append("%s: the loft must be flagged closes_floor (it shuts the floor past the fryer)" % label)
	if loft.top - lane.top <= reach.jump_height + LayoutGeometryScript.EPS:
		out.append("%s: the loft is only %.2f m over the floor: he could jump onto it from the floor (jump %.2f m)" % [label, loft.top - lane.top, reach.jump_height])
	if loft.right > lane.right + LayoutGeometryScript.EPS or loft.left < lane.left - LayoutGeometryScript.EPS:
		out.append("%s: the loft is not over the floor lane" % label)
	elif lane.right < loft.right + LOFT_ARENA_MIN_M:
		out.append("%s: only %.1f m of open floor beyond the loft's right end (the catching area needs %.1f m)" % [label, lane.right - loft.right, LOFT_ARENA_MIN_M])
	# The drop is one way: nothing stands in or over the catching area beyond the loft (the end wall past the hole apart), and from its floor no hop leads anywhere
	# (the manager's hand catches him in the fall: the boss arena is a room of its own, see arena_def_problems).
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind != "floor" and p.def.kind != "existing" and p.right > loft.right + LayoutGeometryScript.EPS and p.left > loft.left \
				and p.left < lane.right and p.def.id != String(def.end_platform_id):
			out.append("%s: '%s' stands in or over the catching area beyond the loft" % [label, p.def.id])
	var catching: LayoutGeometryScript.Placed = lane_part(lane, loft.right, lane.right)
	var back: Array[LayoutGeometryScript.Placed] = hop_reach(catching, placed, reach)
	if not back.is_empty():
		out.append("%s: from the catching floor he can hop up onto '%s': the drop is not one way" % [label, back[0].def.id])
	# The temporary step: flagged, and the only way up from the loft floor to the desk.
	var flagged: Array[String] = []
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.temporary_step and p.section_id == loft.section_id: # the arena has temporary steps of its own (arena_problems)
			flagged.append(p.def.id)
	if flagged.is_empty():
		out.append("%s: no platform carries temporary_step: the way up to the desk must be flagged as a stand-in" % label)
	else:
		if not hop_reach(loft, placed, reach).has(desk):
			out.append("%s: from the loft floor he cannot hop up to the desk" % label)
		if hop_reach(loft, placed, reach, flagged).has(desk):
			out.append("%s: the desk can be reached from the loft floor without the temporary step" % label)
		for id: String in flagged:
			if not ids.has(id):
				out.append("%s: the flagged step '%s' is not on the way up to the desk" % [label, id])
	var desk_cm: float = (desk.top - loft.top) / m
	if desk_cm < DESK_HEIGHT_RANGE_CM.x or desk_cm > DESK_HEIGHT_RANGE_CM.y:
		out.append("%s: the desk top is %.1f cm over the loft floor, not %.0f to %.0f cm like a real desk" % [label, desk_cm, DESK_HEIGHT_RANGE_CM.x, DESK_HEIGHT_RANGE_CM.y])
	if desk.def.temporary_step:
		out.append("%s: the desk is not a stand-in" % label)
	# The 찜기 on the desk (same id, def and rules as in 3c-iii-a), on a 부르스타.
	var steamer: Resource = null
	for section: MapSectionScript in layout.sections:
		for placement: Resource in section.jjigi:
			if String(placement.id) == String(def.steamer_id):
				steamer = placement
	if steamer == null:
		out.append("%s: no 찜기 '%s' in the layout" % [label, def.steamer_id])
	else:
		if String(steamer.platform_id) != desk.def.id:
			out.append("%s: the 찜기 '%s' stands on '%s', not on the desk" % [label, steamer.id, steamer.platform_id])
		var parts: Array = steamer.def.built_parts()
		if parts.is_empty() or String(parts[0].id) != "burner" or float(parts[0].height_cm) < 9.0 or float(parts[0].height_cm) > 12.0:
			out.append("%s: the 찜기 must stand on a 부르스타 (its first part 'burner', about 11 cm tall)" % label)
	# The empty named spots (no behaviour): the rat's nest under the desk, the cable down the desk leg.
	var wanted: Dictionary = {"k4_slot_rat_nest": String(loft.def.id), "k4_slot_desk_cable": String(desk.def.id)}
	for slot_id: String in wanted:
		var slot: Resource = null
		for section: MapSectionScript in layout.sections:
			for marker: Resource in section.markers:
				if String(marker.id) == slot_id:
					slot = marker
		if slot == null:
			out.append("%s: no named spot '%s' in the layout" % [label, slot_id])
		elif String(slot.platform_id) != String(wanted[slot_id]):
			out.append("%s: the spot '%s' must be on '%s'" % [label, slot_id, wanted[slot_id]])
		elif slot_id == "k4_slot_rat_nest":
			var x: float = LayoutGeometryScript.item_x(placed, slot, layout)
			var wall_end: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.end_platform_id))
			if wall_end == null or absf(x - loft.right) > 0.5:
				out.append("%s: the rat's nest spot (x=%.2f m) is not at the loft's last board (%.2f m): the nest is built over the hole just behind it" % [label, x, loft.right])
	out.append_array(passage_problems(def, loft, desk, layout, placed, reach))
	return out


## His capsule's whole height and width (ddeok.tscn), metres (the crawl passage and its lip).
const PLAYER_HEIGHT_M: float = 0.96
const PLAYER_WIDTH_M: float = 0.64
## The height of him standing (his capsule, ddeok.tscn), metres.
const STANDING_HEIGHT_M: float = 0.64
## The rat's ears stand this far (real cm 🔍) over its back (rat_def.body_height_cm).
const RAT_EARS_CM: float = 1.5
## At least this much sauce is needed to blind it, a flick costing `flick_cost` each: the dish keeps him stocked (the dish needs only to exist and be reachable).
const BLIND_MIN_S: float = 3.0
## He needs this much of a lead over the blinded rat that runs home (seconds, 🟡).
const BLIND_RUN_MARGIN_S: float = 0.5


## One readable line per problem of the passage and the hole (task 3c-iii-a2-3; empty = none): the low shelf over the passage leaves room for the
## rat and for him standing but not for a jump over it (his feet get no higher than the rat's back less the contact tolerance); the shelf and the
## end wall cannot be climbed or hopped onto from the loft floor, its boxes or the desk; nothing else stands in the passage; the hole lies between
## the last board and the end wall and is wide enough to fall through; the nest and the rat stand in the passage, the rat lives at its home before it, so
## the hole is reachable only past the rat; the rat can be blinded for long enough to slip through, and a 간장 dish on the desk refills his sauce.
static func passage_problems(def: Resource, loft: LayoutGeometryScript.Placed, desk: LayoutGeometryScript.Placed, layout: MapLayoutScript,
		placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var label: String = "passage on '%s'" % loft.def.id
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.shelf_platform_id))
	var wall: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.end_platform_id))
	if shelf == null or wall == null:
		out.append("%s: no shelf '%s' or end wall '%s'" % [label, def.shelf_platform_id, def.end_platform_id])
		return out
	var rat_def: Resource = null
	var rat_entry: SpawnEntryScript = null
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var d: Resource = def_of(entry)
			if d != null and "blind_s" in d and entry.scene.resource_path.ends_with("loft_rat.tscn"): # (the nest has the rat's def too)
				rat_def = d
				rat_entry = entry
	if rat_def == null:
		out.append("%s: no loft rat in the layout" % label)
		return out
	# The room under the shelf.
	var clearance: float = shelf.top - shelf.thickness - loft.top
	var clearance_cm: float = clearance / m
	if clearance_cm < float(def.clearance_min_cm) or clearance_cm > float(def.clearance_max_cm):
		out.append("%s: the shelf's underside is %.1f cm over the floor, not %.0f to %.0f cm" % [label, clearance_cm, def.clearance_min_cm, def.clearance_max_cm])
	var rat_top: float = (float(rat_def.body_height_cm) + RAT_EARS_CM) * m
	if clearance <= rat_top:
		out.append("%s: only %.2f m under the shelf: the rat (%.2f m with its ears) does not fit" % [label, clearance, rat_top])
	if clearance <= STANDING_HEIGHT_M:
		out.append("%s: only %.2f m under the shelf: he (%.2f m) cannot walk under it" % [label, clearance, STANDING_HEIGHT_M])
	var feet_most: float = clearance - STANDING_HEIGHT_M
	var back: float = float(rat_def.body_height_cm) * m
	if feet_most >= back - reach.tuning.above_tolerance:
		out.append("%s: under the shelf his feet reach %.2f m, the rat's back is %.2f m: he could jump over it or land on it" % [label, feet_most, back])
	# The shelf covers the passage to the last board, and stands clear of the desk and the boxes.
	if shelf.right < loft.right - LayoutGeometryScript.EPS or shelf.left < desk.right + def.shelf_gap_min_cm * m:
		out.append("%s: the shelf (%.2f..%.2f m) must run to the loft's last board (%.2f m) and start %.0f cm after the desk (%.2f m)" % [label, shelf.left, shelf.right, loft.right, def.shelf_gap_min_cm, desk.right])
	for p: LayoutGeometryScript.Placed in placed:
		if p == shelf or p == wall or p == loft or p.def.kind == "floor" or p.def.kind == "existing":
			continue
		if p.right > shelf.left and p.left < wall.right:
			out.append("%s: '%s' stands in or over the passage" % [label, p.def.id])
		elif p.right <= shelf.left + LayoutGeometryScript.EPS and p.top > loft.top and shelf.left - p.right < def.shelf_gap_min_cm * m:
			out.append("%s: '%s' is only %.0f cm from the shelf (it needs %.0f): he could hop from it onto the shelf" % [label, p.def.id, (shelf.left - p.right) / m, def.shelf_gap_min_cm])
	# Neither the shelf nor the end wall can be climbed or hopped onto, from anywhere on the loft.
	if shelf.top - loft.top <= reach.jump_height or wall.top - loft.top <= reach.jump_height:
		out.append("%s: the shelf (%.2f m) and the end wall (%.2f m) must stand taller than a jump (%.2f m) over the loft floor" % [label, shelf.top - loft.top, wall.top - loft.top, reach.jump_height])
	for from: LayoutGeometryScript.Placed in [loft, desk]:
		var got: Array[LayoutGeometryScript.Placed] = hop_reach(from, placed, reach)
		if got.has(shelf) or got.has(wall):
			out.append("%s: from '%s' he can hop onto the shelf or the end wall: the rat could be walked round" % [label, from.def.id])
	# The hole: from the last board to the end wall, wide enough to fall through.
	var hole_cm: float = (wall.left - loft.right) / m
	if wall.left < loft.right or hole_cm < float(def.hole_min_cm) or hole_cm > float(def.hole_max_cm):
		out.append("%s: the hole is %.1f cm wide, not %.0f to %.0f cm" % [label, hole_cm, def.hole_min_cm, def.hole_max_cm])
	if wall.top - wall.thickness > loft.top + LayoutGeometryScript.EPS:
		out.append("%s: the end wall must reach down to the loft floor's level (nobody walks under it into the hole)" % label)
	# The nest sits ON THE HOLE and the rat lives just before it: its home is within the guard radius of the hole's middle (a2-5).
	var nest_x: float = INF
	for section: MapSectionScript in layout.sections:
		for marker: Resource in section.markers:
			if String(marker.id) == "k4_slot_rat_nest":
				nest_x = LayoutGeometryScript.item_x(placed, marker, layout)
	out.append_array(_rat_home_problems(def, loft, desk, shelf, wall, layout, placed, reach, rat_def, rat_entry, nest_x, label))
	out.append_array(_cup_problems(loft, desk, shelf, wall, layout, placed, reach, label))
	# The body that stays is a low prop: he can always hop it (even under the shelf) and it never covers the hole.
	var corpse_cm: float = maxf(float(rat_def.corpse_trap_height_cm), float(rat_def.corpse_crush_height_cm))
	if corpse_cm * m > feet_most - 0.2:
		out.append("%s: the rat's body (%.1f cm = %.2f m) is too high a prop for under the shelf (his feet reach %.2f m)" % [label, corpse_cm, corpse_cm * m, feet_most])
	var corpse_long: float = maxf(float(rat_def.corpse_trap_length_cm), float(rat_def.corpse_crush_length_cm)) * m
	var leash_right: float = loft.right - float(rat_def.edge_margin_m) - float(rat_def.body_length_cm) * m * 0.5
	if leash_right + corpse_long * 0.5 > loft.right - 0.2:
		out.append("%s: a body lying where the rat's leash ends would reach the hole (%.2f m of it, the hole at %.2f m)" % [label, leash_right + corpse_long * 0.5, loft.right])
	# The ways past the rat: blind it and slip by (the 간장 dish keeps him in sauce), the snap trap (a crumb pushed onto it), the crush (a heavy object
	# dropped on it). Any ONE of them is enough; one that is built must be built right.
	var ways: Dictionary = {}
	ways["blind"] = _blind_way_problems(def, desk, layout, placed, rat_def, label)
	ways["trap"] = _trap_way_problems(loft, desk, layout, placed, reach, rat_def, label)
	ways["crush"] = _crush_way_problems(loft, desk, shelf, layout, placed, reach, rat_def, label)
	ways["crawl"] = _crawl_way_problems(loft, wall, layout, placed, reach, rat_def, label)
	var working: int = 0
	var absent: Array[String] = []
	for way: String in ways:
		var issues: Variant = ways[way]
		if issues == null:
			absent.append(way)
		elif (issues as Array).is_empty():
			working += 1
		else:
			out.append_array(issues as Array[String])
	if working == 0:
		out.append("%s: no way past the rat works (blind it with sauce and slip by, the snap trap, the heavy object, the crawl passage); not built: %s" % [label, ", ".join(absent) if not absent.is_empty() else "none"])
		if absent.has("blind"):
			out.append("%s: no 간장 dish (a sauce pool, spawn group '%s')" % [label, def.dish_spawn_group])
	return out


## He can jump from the paper cup's top toward the shelf and the end wall with this much of a miss to spare (metres, 🟡): even a perfect jump falls short.
const CUP_REACH_MARGIN_M: float = 0.3


## The paper cup (task 3c-iii-a2-8: a solid thing on the loft floor between the boxes and the passage; empty = fine or none built): it stands on the loft floor,
## after the desk and before the shelf, he can jump onto it and over it (a rise within a safe jump), and standing on it he cannot reach the shelf's top or the end
## wall: that would be a way over the rat and into the hole.
static func _cup_problems(loft: LayoutGeometryScript.Placed, desk: LayoutGeometryScript.Placed, shelf: LayoutGeometryScript.Placed, wall: LayoutGeometryScript.Placed,
		layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, label: String) -> Array[String]:
	var out: Array[String] = []
	label = "%s (cup)" % label
	var m: float = reach.m_per_cm
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.scene == null or not entry.scene.resource_path.ends_with("hiding_cup.tscn"):
				continue
			var cdef: Resource = def_of(entry)
			if cdef == null or not cdef.has_method("problems"):
				out.append("%s: the cup has no def" % label)
				continue
			for line: String in cdef.problems():
				out.append("%s: %s" % [label, line])
			if entry.platform_id != loft.def.id:
				out.append("%s: the cup must stand on the loft floor '%s'" % [label, loft.def.id])
				continue
			var x: float = LayoutGeometryScript.item_x(placed, entry, layout)
			var half: float = float(cdef.get("rim_width_cm")) * m * 0.5
			var height: float = float(cdef.get("height_cm")) * m
			if x - half < desk.right + 0.5 or x + half > shelf.left - 0.5:
				out.append("%s: the cup (%.2f..%.2f m) must stand between the desk's end (%.2f m) and the shelf (%.2f m), with room round it" % [label, x - half, x + half, desk.right, shelf.left])
			if height > reach.max_rise("jump"):
				out.append("%s: the cup is %.2f m tall, over a safe jump (%.2f m): it would be a wall on the way to the passage" % [label, height, reach.max_rise("jump")])
			var top: float = loft.top + height
			for target: LayoutGeometryScript.Placed in [shelf, wall]:
				var rise: float = target.top - top
				var gap: float = maxf(0.0, target.left - (x + half))
				if rise < reach.jump_height and reach.distance_for_rise(maxf(rise, 0.0)) + CUP_REACH_MARGIN_M >= gap:
					out.append("%s: from the cup's top he could jump onto '%s' (a gap of %.2f m, a jump of %.2f m at a rise of %.2f m): a way over the rat" % [
						label, target.def.id, gap, reach.distance_for_rise(maxf(rise, 0.0)), rise])
	return out


## The rat's home, the hole's guard, its jumps and the fire it fears (task 3c-iii-a2-5; empty = none): the nest stands over the hole and the rat starts at its
## home (within the guard radius of the hole's middle) just before it; the guard's reach covers the whole guarded zone and its grab beats a walk to the hole;
## with the real jump the rat reaches the loft boxes and the low shelf's top, without the fire it would reach the desk, with the fire it does not (the
## 부르스타's fear zone covers the desk top); and blinded at the passage's mouth he beats it to the hole (it runs home only once it can see again).
static func _rat_home_problems(def: Resource, loft: LayoutGeometryScript.Placed, desk: LayoutGeometryScript.Placed, shelf: LayoutGeometryScript.Placed,
		wall: LayoutGeometryScript.Placed, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, rat_def: Resource,
		rat_entry: SpawnEntryScript, nest_x: float, label: String) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var hole_c: float = 0.5 * (loft.right + wall.left)
	var half: float = float(rat_def.body_length_cm) * m * 0.5
	var home_x: float = loft.right - float(rat_def.edge_margin_m) - half
	var radius: float = float(rat_def.guard_radius_cm) * m
	if absf(nest_x - loft.right) > 0.5 or wall.left - loft.right < 0.0:
		out.append("%s: the nest slot (x=%.2f m) is not at the loft's last board (%.2f m): the nest is built over the hole (%.2f..%.2f m) just behind it" % [label, nest_x, loft.right, loft.right, wall.left])
	if absf(LayoutGeometryScript.item_x(placed, rat_entry, layout) - home_x) > 1.0:
		out.append("%s: the rat does not start at its home (%.2f m, its nose %.1f m short of the hole)" % [label, home_x, rat_def.edge_margin_m])
	if absf(home_x - hole_c) > radius:
		out.append("%s: the rat's home (%.2f m) is outside the guard radius (%.2f m) of the hole's middle (%.2f m): the hole would never be guarded" % [label, home_x, radius, hole_c])
	if hole_c - radius < shelf.left:
		out.append("%s: the guarded zone (from %.2f m) reaches out from under the shelf (it starts at %.2f m)" % [label, hole_c - radius, shelf.left])
	# The guard's grab reaches all of the zone and is quicker than he is.
	var nose: float = home_x - half
	var lunge_reach: float = float(rat_def.lunge_dash_mps) * float(rat_def.lunge_dash_s) + float(rat_def.lunge_slack_m) + 0.3
	if nose - lunge_reach > hole_c - radius + 0.3:
		out.append("%s: the guard's lunge (%.1f m past its nose at %.2f m) does not reach the edge of its zone (%.2f m)" % [label, lunge_reach, nose, hole_c - radius])
	var walk: float = reach.tuning.max_speed
	var to_edge: float = (loft.right - (hole_c - radius)) / walk
	if to_edge <= float(rat_def.guard_telegraph_s) + float(rat_def.lunge_dash_s):
		out.append("%s: from the edge of the guarded zone he walks to the hole in %.2f s, before the guard's grab (%.2f s)" % [label, to_edge, float(rat_def.guard_telegraph_s) + float(rat_def.lunge_dash_s)])
	# The way home, and a blind rat far from home: he must win the run to the hole from the passage's mouth.
	var hole_run: float = (loft.right - shelf.left) / walk
	var rat_run: float = float(rat_def.blind_s) + maxf(home_x - radius - shelf.left, 0.0) / float(rat_def.home_speed_mps)
	if hole_run + BLIND_RUN_MARGIN_S > rat_run:
		out.append("%s: blinded at the passage's mouth (%.2f m) he needs %.1f s to the hole, the rat is back in its zone after %.1f s (he needs a lead of %.1f s)" % [label, shelf.left, hole_run, rat_run, BLIND_RUN_MARGIN_S])
	# Its jumps: the real jump's reach over the loft's props, and the fire.
	var zone: Rect2 = Rect2()
	for section: MapSectionScript in layout.sections:
		for placement: Resource in section.jjigi:
			var jdef: Resource = placement.get("def")
			if jdef != null and jdef.has_method("has_flame") and bool(jdef.call("has_flame")) and String(placement.platform_id) == String(desk.def.id):
				zone = jdef.call("fear_rect", LayoutGeometryScript.x_on(desk, float(placement.along_m)), desk.top + float(placement.lift_m), m)
	if zone.size.x <= 0.0:
		out.append("%s: no lit flame on the desk with a fear zone: the rat could climb the desk" % label)
	var surfaces: Array[HopRouteScript.Surface] = []
	var allowed: Array[HopRouteScript.Surface] = []
	var by_id: Dictionary = {}
	for p: LayoutGeometryScript.Placed in placed:
		if p.def.kind == "floor" or p.def.kind == "existing" or p.right < loft.left or p.left > loft.right or p.top < loft.top - LayoutGeometryScript.EPS:
			continue
		var s: HopRouteScript.Surface = HopRouteScript.Surface.new(p.left, p.right, p.top, p.thickness, p.def.id == loft.def.id)
		surfaces.append(s)
		by_id[String(p.def.id)] = s
		var feared: bool = p.top > loft.top + LayoutGeometryScript.EPS and zone.size.x > 0.0 and p.right > zone.position.x and p.left < zone.end.x \
			and p.top >= zone.position.y - LayoutGeometryScript.EPS and p.top <= zone.end.y + LayoutGeometryScript.EPS
		if not feared:
			allowed.append(s)
	var size: Vector2 = Vector2(float(rat_def.body_length_cm), float(rat_def.body_height_cm)) * m
	var jump_h: float = float(rat_def.jump_height_cm) * m
	var jump_g: float = maxf(float(rat_def.jump_gap_cm) * m - size.x, 0.0)
	var wanted: Array[String] = [String(def.loft_platform_id), "k4_loft_box_1", "k4_loft_box_2", String(def.shelf_platform_id)]
	var cut_all: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(surfaces, size.y)
	var cut_ok: Array[HopRouteScript.Surface] = HopRouteScript.cut_floors(allowed, size.y)
	var from_all: int = HopRouteScript.index_under(cut_all, home_x, loft.top + LayoutGeometryScript.EPS, size.x * 0.5)
	var from_ok: int = HopRouteScript.index_under(cut_ok, home_x, loft.top + LayoutGeometryScript.EPS, size.x * 0.5)
	for id: String in wanted:
		if not by_id.has(id):
			continue
		var s: HopRouteScript.Surface = by_id[id]
		var to_ok: int = _surface_index(cut_ok, s)
		if id != String(def.loft_platform_id) and (to_ok < 0 or HopRouteScript.next_step(cut_ok, from_ok, home_x, to_ok, size, jump_h, jump_g) == null):
			out.append("%s: the rat cannot get from its home onto '%s' with a real rat's jump (%.0f cm up, %.0f cm across)" % [label, id, rat_def.jump_height_cm, rat_def.jump_gap_cm])
	var desk_surface: HopRouteScript.Surface = by_id.get(String(desk.def.id))
	if desk_surface != null:
		var open_to: int = _surface_index(cut_all, desk_surface)
		if open_to < 0 or HopRouteScript.next_step(cut_all, from_all, home_x, open_to, size, jump_h, jump_g) == null:
			out.append("%s: even without the fire the rat could not reach the desk: the jump is too short to test the flame against" % label)
		if _surface_index(cut_ok, desk_surface) >= 0:
			out.append("%s: the desk is not inside the flame's fear zone: the rat would climb it" % label)
	return out


static func _surface_index(surfaces: Array[HopRouteScript.Surface], target: HopRouteScript.Surface) -> int:
	for i: int in surfaces.size():
		if surfaces[i] == target:
			return i
	return -1


## The ways past the rat that are built in the layout: "blind" (a 간장 dish), "trap" (a snap trap or a crumb), "crush" (a heavy object over the loft floor),
## "crawl" (the passage under the floorboards).
static func ways_past(layout: MapLayoutScript, def: Resource) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.group == String(def.dish_spawn_group) and not out.has("blind"):
				out.append("blind")
			if entry.scene != null and (entry.scene.resource_path.ends_with("snap_trap.tscn") or entry.scene.resource_path.ends_with("loft_crumb.tscn")) and not out.has("trap"):
				out.append("trap")
			if entry.scene != null and entry.scene.resource_path.ends_with("crawl_passage.tscn") and not out.has("crawl"):
				out.append("crawl")
		for fixture: FixturePlacementScript in section.fixtures:
			if fixture.kind == "heavy_object" and String(fixture.get("drop_platform_id")) == String(def.loft_platform_id) and not out.has("crush"):
				out.append("crush")
	return out


## The crawl passage (task 3c-iii-a2-6). null = none is built. Its floor is the top of a step that stands against the loft's left face; it is high enough for
## him and too low for the rat, under the floorboards; it ends before the last board; the lip at the hole's far edge holds him and leaves a gap he can fall
## through; and the rat looks ahead long enough between two checks behind for him to drop.
static func _crawl_way_problems(loft: LayoutGeometryScript.Placed, wall: LayoutGeometryScript.Placed, layout: MapLayoutScript,
		placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, rat_def: Resource, label: String) -> Variant:
	var entry: SpawnEntryScript = null
	for section: MapSectionScript in layout.sections:
		for spawn: SpawnEntryScript in section.spawns:
			if spawn.scene != null and spawn.scene.resource_path.ends_with("crawl_passage.tscn"):
				entry = spawn
	if entry == null:
		return null
	var out: Array[String] = []
	label = "%s (crawl passage)" % label
	var d: Resource = def_of(entry)
	if d == null or not "lip_width_cm" in d:
		out.append("%s: the passage has no def" % label)
		return out
	var m: float = reach.m_per_cm
	var step: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(d.step_platform_id))
	if step == null or absf(step.right - loft.left) > 0.1:
		out.append("%s: no step '%s' against the loft's left face" % [label, d.step_platform_id])
		return out
	var height: float = float(d.height_cm) * m
	if height <= PLAYER_HEIGHT_M + 0.05:
		out.append("%s: %.2f m high: he (%.2f m) does not fit" % [label, height, PLAYER_HEIGHT_M])
	if float(d.height_cm) >= float(rat_def.body_height_cm):
		out.append("%s: %.1f cm high: the rat (%.1f cm) could get in" % [label, d.height_cm, rat_def.body_height_cm])
	if step.top + height >= loft.top - 0.2:
		out.append("%s: no floorboards left over it (its floor is %.1f cm under the loft floor)" % [label, (loft.top - step.top) / m])
	if float(d.end_margin_cm) <= 0.0 or float(d.mouth_wall_cm) < 0.0:
		out.append("%s: it must end before the last board" % label)
	var lip: float = float(d.lip_width_cm) * m
	if lip < PLAYER_WIDTH_M:
		out.append("%s: the lip (%.2f m) is narrower than he is (%.2f m)" % [label, lip, PLAYER_WIDTH_M])
	if wall.left - lip - loft.right < PLAYER_WIDTH_M + 0.2:
		out.append("%s: the lip leaves %.2f m of hole: he could not drop through" % [label, wall.left - lip - loft.right])
	if float(rat_def.look_behind_min_s) < 1.0 or float(rat_def.look_turn_s) <= 0.0:
		out.append("%s: the rat must look ahead for at least 1 s between two checks behind, and turn its head before it sees" % label)
	return out


## Blind it and slip by: long enough, and the 간장 dish on the desk keeps him in sauce. null = no dish at all (the way is not built).
static func _blind_way_problems(def: Resource, desk: LayoutGeometryScript.Placed, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed],
		rat_def: Resource, label: String) -> Variant:
	var dish: SpawnEntryScript = null
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.group == String(def.dish_spawn_group):
				dish = entry
	if dish == null:
		return null
	var out: Array[String] = []
	if float(rat_def.blind_s) < BLIND_MIN_S:
		out.append("%s: the rat is blind for only %.1f s (at least %.1f s are needed to slip past)" % [label, rat_def.blind_s, BLIND_MIN_S])
	if dish.scene == null or not dish.scene.resource_path.ends_with("sauce_pool.tscn"):
		out.append("%s: no 간장 dish (a sauce pool, spawn group '%s')" % [label, def.dish_spawn_group])
	elif dish.platform_id != desk.def.id:
		out.append("%s: the 간장 dish stands on '%s', not on the desk" % [label, dish.platform_id])
	else:
		var dish_x: float = LayoutGeometryScript.item_x(placed, dish, layout)
		if dish_x < desk.left or dish_x > desk.right:
			out.append("%s: the 간장 dish (x=%.2f m) is off the desk" % [label, dish_x])
	return out


## The snap trap and its crumb (task 3c-iii-a2-4). null = neither is built. The trap lies on the open loft floor between the desk and the first prop
## to its right, out of the rat's patrol (a patrolling rat must not set it off), within the rat's smell range of the patrol's near end and on the way a chasing rat
## takes (right of its leash); the crumb stands on the desk, and pushed off the desk's right end at his walking speed it lands on the plate.
static func _trap_way_problems(loft: LayoutGeometryScript.Placed, desk: LayoutGeometryScript.Placed, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed],
		reach: JumpReachScript, rat_def: Resource, label: String) -> Variant:
	var trap: SpawnEntryScript = null
	var crumb: SpawnEntryScript = null
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.scene == null:
				continue
			if entry.scene.resource_path.ends_with("snap_trap.tscn"):
				trap = entry
			elif entry.scene.resource_path.ends_with("loft_crumb.tscn"):
				crumb = entry
	if trap == null and crumb == null:
		return null
	var out: Array[String] = []
	label = "%s (snap trap)" % label
	if trap == null or crumb == null:
		out.append("%s: it needs both a trap and a crumb" % label)
		return out
	var tdef: Resource = def_of(trap)
	if tdef == null or not tdef.has_method("landing_past_edge_m"):
		out.append("%s: the trap has no def" % label)
		return out
	for line: String in tdef.problems():
		out.append("%s: %s" % [label, line])
	var m: float = reach.m_per_cm
	if trap.platform_id != loft.def.id:
		out.append("%s: the trap must lie on the loft floor '%s'" % [label, loft.def.id])
		return out
	var x: float = LayoutGeometryScript.item_x(placed, trap, layout)
	var half: float = float(tdef.trap_length_cm) * m * 0.5
	# open floor around the plate: after the desk and before the first prop on the floor to its right
	var ahead: float = loft.right
	for p: LayoutGeometryScript.Placed in placed:
		if p != loft and p != desk and p.def.kind != "floor" and p.def.kind != "existing" and p.top > loft.top and p.left > desk.right and p.left < ahead:
			ahead = p.left
	if x - half < desk.right + 0.5 or x + half > ahead - 0.5:
		out.append("%s: the trap (%.2f..%.2f m) is not on the open floor between the desk's end (%.2f m) and the first prop (%.2f m)" % [label, x - half, x + half, desk.right, ahead])
	var rat_half: float = float(rat_def.body_length_cm) * m * 0.5
	var home_x: float = loft.right - float(rat_def.edge_margin_m) - rat_half
	if x + half + 0.3 > home_x - rat_half:
		out.append("%s: the trap (to %.2f m) lies at the rat's home (it reaches %.2f m): it would go off on its own" % [label, x + half, home_x - rat_half])
	if absf(home_x - x) > float(rat_def.smell_range_m):
		out.append("%s: the trap is %.1f m from the rat's home, beyond its smell range (%.1f m): it would never go for the bait" % [label, absf(home_x - x), rat_def.smell_range_m])
	if x < loft.left + float(rat_def.leash_left_cm) * m:
		out.append("%s: the trap lies left of the rat's leash: a chase could never cross it" % label)
	# the crumb: on the desk, pushed off its right end it lands on the plate
	if crumb.platform_id != desk.def.id:
		out.append("%s: the crumb must lie on the desk '%s'" % [label, desk.def.id])
		return out
	var crumb_x: float = LayoutGeometryScript.item_x(placed, crumb, layout)
	if crumb_x < desk.left + 1.0 or crumb_x > desk.right - 1.0:
		out.append("%s: the crumb (x=%.2f m) is not on the desk (%.2f..%.2f m, 1 m clear of each end)" % [label, crumb_x, desk.left, desk.right])
	var land: float = desk.right + float(tdef.landing_past_edge_m(reach.tuning.max_speed, desk.top - loft.top))
	if land < x - half or land > x + half:
		out.append("%s: a crumb pushed off the desk at his walk lands at %.2f m, not on the plate (%.2f..%.2f m)" % [label, land, x - half, x + half])
	return out


## The heavy object on the low shelf's level (task 3c-iii-a2-4). null = none is built. It stands at the passage's mouth, wholly left of the shelf (it would
## fall through the slab otherwise), over the stretch the rat walks, drops onto the loft floor, and lies there as a prop he can hop.
static func _crush_way_problems(loft: LayoutGeometryScript.Placed, desk: LayoutGeometryScript.Placed, shelf: LayoutGeometryScript.Placed, layout: MapLayoutScript,
		placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, rat_def: Resource, label: String) -> Variant:
	var item: FixturePlacementScript = null
	for section: MapSectionScript in layout.sections:
		for fixture: FixturePlacementScript in section.fixtures:
			if fixture.kind == "heavy_object" and String(fixture.get("drop_platform_id")) == loft.def.id:
				item = fixture
	if item == null:
		return null
	var out: Array[String] = []
	label = "%s (crush)" % label
	var m: float = reach.m_per_cm
	var def: Resource = item.get("def")
	if def == null or not def.has_method("is_heavy_object") or not def.is_heavy_object():
		out.append("%s: it is not a heavy object" % label)
		return out
	if item.platform_id != loft.def.id:
		out.append("%s: it must stand over the loft floor '%s'" % [label, loft.def.id])
		return out
	var x: float = LayoutGeometryScript.item_x(placed, item, layout)
	var half: float = float(item.width_cm) * m * 0.5
	if absf(float(item.width_cm) - float(def.width_cm)) > 0.001 or absf(float(item.height_cm) - float(def.height_cm)) > 0.001:
		out.append("%s: the placement's size (%.1f x %.1f cm) differs from the def's (%.1f x %.1f cm)" % [label, item.width_cm, item.height_cm, def.width_cm, def.height_cm])
	if x + half > shelf.left - 0.2 or x - half < desk.right + 0.5:
		out.append("%s: the drop (%.2f..%.2f m) must lie between the desk's end (%.2f m) and the shelf's left end (%.2f m): over the slab it would fall through it" % [label, x - half, x + half, desk.right, shelf.left])
	var rat_half: float = float(rat_def.body_length_cm) * m * 0.5
	var run_left: float = loft.left + float(rat_def.leash_left_cm) * m - 0.5 - rat_half
	var run_right: float = loft.right - float(rat_def.edge_margin_m)
	if x + half < run_left or x - half > run_right:
		out.append("%s: the drop (%.2f..%.2f m) is not over a place the rat runs to (%.2f..%.2f m): lure it there" % [label, x - half, x + half, run_left, run_right])
	if float(def.height_cm) * m >= reach.jump_height:
		out.append("%s: the object lying on the floor (%.2f m) is higher than a jump" % [label, float(def.height_cm) * m])
	if item.mount_cm <= 0.0:
		out.append("%s: it must stand on a ledge over the lane (mount_cm above 0): it is dropped from there" % label)
	return out


## The manager's lofts of the map (a spawn whose def has a rocking), each checked with its def from the data.
static func loft_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def == null or not def.has_method("staging_problems"):
				continue
			out.append_array(loft_def_problems(def, entry.platform_id, layout, placed, reach))
	return out


## Every 찜기 is a solid prop he climbs: the whole body stands on its platform, with room to land before it, and every rise
## from the platform up to the lid (the first part's height, then each next part's) is within a safe plain jump.
## `jjigi_room_m` 🟡: the stretch of platform he needs before it (and after it) to land and take off.
const JJIGI_ROOM_M: float = 1.0


static func jjigi_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for placement: Resource in section.jjigi:
			var host: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, placement.platform_id)
			if host == null:
				out.append("찜기 %s: no platform '%s'" % [placement.id, placement.platform_id])
				continue
			var def: Resource = placement.def
			var centre: float = LayoutGeometryScript.x_on(host, placement.along_m)
			var half: float = def.widest_cm() * reach.m_per_cm * 0.5
			if centre - half < host.left + JJIGI_ROOM_M or centre + half > host.right - JJIGI_ROOM_M:
				out.append("찜기 %s: its body (%.1f..%.1f m) leaves less than %.1f m of '%s' (%.1f..%.1f m) at an end" % [
					placement.id, centre - half, centre + half, JJIGI_ROOM_M, host.def.id, host.left, host.right])
			var worst: float = 0.0
			for cm: float in def.rises_cm():
				worst = maxf(worst, cm * reach.m_per_cm)
			if worst > reach.max_rise("jump"):
				out.append("찜기 %s: a rise of %.2f m is over a safe jump (%.2f m)" % [placement.id, worst, reach.max_rise("jump")])
	return out




# --- The boss arena (task 3c-iii-b1) ---------------------------------------------------------------------------

## The arena defs of the layout (what a spawn entry builds that has `arena_part_ids`): [{"def", "entry"}].
static func arena_defs(layout: MapLayoutScript) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def != null and def.has_method("arena_part_ids"):
				out.append({"def": def, "entry": entry})
	return out


## The platform ids of every arena part (empty without an arena).
static func arena_ids(layout: MapLayoutScript) -> Array[String]:
	var out: Array[String] = []
	for item: Dictionary in arena_defs(layout):
		out.append_array(item["def"].arena_part_ids())
	return out


## One readable line per problem of the boss arena (empty = none, or no arena in the layout): an empty floor of about 45 m in a room of its own ("sealed_room"), every part
## the real size x 17.45 it stands for, shut in by a tall cabinet on each side and the kitchen's back wall (taller than a jump, and from the arena floor no chain of hops
## reaches anything), and NO WAY IN OR OUT ON FOOT: no hop from anything outside leads to a part of the arena, nothing is within a jump of it, and the loft and the catching
## area (the floor under the hole) reach none of it. The only way in is the manager's throw (throw_problems). The respawn point where he lands is a session-only checkpoint;
## the debug start is debug-only.
static func arena_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	for item: Dictionary in arena_defs(layout):
		out.append_array(arena_def_problems(item["def"], layout, placed, reach))
	for def: Resource in throw_defs(layout):
		out.append_array(throw_def_problems(def, layout, placed, reach))
	return out


static func arena_def_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.floor_platform_id))
	if lane == null:
		out.append("arena: no floor '%s'" % def.floor_platform_id)
		return out
	var scale: float = m * 100.0
	if absf(scale - ArenaDefScript.GAME_M_PER_REAL_M) > ArenaDefScript.GAME_M_PER_REAL_M * ArenaDefScript.SIZE_TOLERANCE:
		out.append("arena: the world scale is %.2f game m per real m, not %.2f" % [scale, ArenaDefScript.GAME_M_PER_REAL_M])
	# The floor: a floor lane of a sealed room, about 45 m.
	if lane.def.kind != "floor" or not lane.def.sealed_room:
		out.append("arena: '%s' must be a floor lane flagged sealed_room (a room with no way in or out on foot)" % lane.def.id)
	if lane.length() < float(def.min_length_m) or lane.length() > float(def.max_length_m):
		out.append("arena: %.2f m of floor, not %.0f to %.0f m" % [lane.length(), def.min_length_m, def.max_length_m])
	# The parts: placed, the real size x the scale.
	var ids: Array[String] = def.arena_part_ids()
	for part: Resource in def.parts:
		var p: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(part.id))
		if p == null:
			out.append("arena: no platform '%s'" % part.id)
			continue
		var want_w: float = float(part.width_cm) * m
		if absf(p.length() - want_w) > want_w * ArenaDefScript.SIZE_TOLERANCE + LayoutGeometryScript.EPS:
			out.append("arena: '%s' is %.3f m long, %.1f cm x %.2f is %.3f m" % [part.id, p.length(), part.width_cm, scale, want_w])
		var base: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(part.above_id)) if String(part.above_id) != "" else lane
		if base == null:
			out.append("arena: '%s' stands over '%s', which is not there" % [part.id, part.above_id])
			continue
		var want_h: float = float(part.height_cm) * m
		if absf((p.top - base.top) - want_h) > want_h * ArenaDefScript.SIZE_TOLERANCE + LayoutGeometryScript.EPS:
			out.append("arena: '%s' is %.3f m over '%s', %.1f cm x %.2f is %.3f m" % [part.id, p.top - base.top, base.def.id, part.height_cm, scale, want_h])
	# Nothing in the arena can be climbed or jumped: the floor reaches nothing by hops, and the walls shut both ends.
	var floor_part: LayoutGeometryScript.Placed = lane_part(lane, lane.left, lane.right)
	var reached: Array[LayoutGeometryScript.Placed] = hop_reach(floor_part, placed, reach)
	for p: LayoutGeometryScript.Placed in reached:
		if not ids.has(p.def.id):
			out.append("arena: from the arena floor he can hop out to '%s'" % p.def.id)
	var left_closed: bool = false
	var right_closed: bool = false
	for id: String in def.wall_platform_ids:
		var wall: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if wall == null:
			out.append("arena: no wall '%s'" % id)
			continue
		if wall.top - lane.top <= reach.jump_height + LayoutGeometryScript.EPS:
			out.append("arena: the wall '%s' is only %.2f m tall (a jump is %.2f m)" % [id, wall.top - lane.top, reach.jump_height])
		if absf(wall.right - lane.left) <= 0.05:
			left_closed = true
		if absf(wall.left - lane.right) <= 0.05:
			right_closed = true
	if not left_closed or not right_closed:
		out.append("arena: both ends of the floor need a wall (left %s, right %s)" % [left_closed, right_closed])
	# ... and the kitchen's back wall closes the far end: a plain end wall behind the right wall.
	var back_wall: bool = false
	for section: MapSectionScript in layout.sections:
		if section.end_wall_text == "" and def.wall_platform_ids.has(section.end_wall_after):
			back_wall = true
	if not back_wall:
		out.append("arena: no plain end wall (the kitchen's back wall) behind the arena's last wall")
	# No way in on foot: nothing outside the arena is a hop (or a jump) from any part of it, and the loft and the catching area reach none of it.
	var members: Array[LayoutGeometryScript.Placed] = [floor_part]
	for id: String in ids:
		var member: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if member != null and member.def.id != lane.def.id:
			members.append(member)
	for q: LayoutGeometryScript.Placed in placed:
		if ids.has(q.def.id) or q.def.kind == "existing":
			continue
		for member: LayoutGeometryScript.Placed in members:
			if LayoutGeometryScript.can_hop(q, member, reach) or LayoutGeometryScript.can_hop(member, q, reach):
				out.append("arena: '%s' is within a hop of the arena's '%s': there is a way on foot" % [q.def.id, member.def.id])
	var catch_floor: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.catch_floor_platform_id))
	var loft: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.loft_platform_id))
	if catch_floor == null or loft == null:
		out.append("arena: no catching floor '%s' or loft '%s'" % [def.catch_floor_platform_id, def.loft_platform_id])
	else:
		if lane.left - catch_floor.right <= reach.jump_distance:
			out.append("arena: only %.1f m from the catching floor to the arena (a jump is %.1f m)" % [lane.left - catch_floor.right, reach.jump_distance])
		var starts: Array[LayoutGeometryScript.Placed] = [lane_part(catch_floor, loft.right, catch_floor.right), loft]
		for start: LayoutGeometryScript.Placed in starts:
			for p: LayoutGeometryScript.Placed in hop_reach(start, placed, reach):
				if ids.has(p.def.id):
					out.append("arena: from '%s' he can hop to the arena's '%s': the throw is not the only way in" % [start.def.id, p.def.id])
	if not GameStateScript.FLAGS_SET_BY_GAME.has(String(def.blocked_flag)):
		out.append("arena: the flag '%s' is not one the game sets" % def.blocked_flag)
	# The respawn (session only, no 찜기) and the debug start (debug only) stand on the counter.
	var respawn: Resource = layout.find_checkpoint(String(def.respawn_id))
	var debug: Resource = layout.find_checkpoint(String(def.debug_start_id))
	for pair: Array in [[respawn, "respawn", true], [debug, "debug start", false]]:
		var cp: Resource = pair[0]
		if cp == null:
			out.append("arena: no %s checkpoint" % pair[1])
			continue
		if String(cp.platform_id) != String(def.counter_platform_id):
			out.append("arena: the %s is not on the counter" % pair[1])
		if bool(pair[2]) != bool(cp.session_only) or bool(pair[2]) == bool(cp.debug_only):
			out.append("arena: the %s must be %s" % [pair[1], "session_only (never saved)" if pair[2] else "debug_only"])
	out.append_array(arena_fight_problems(def, layout, placed, reach, lane, floor_part))
	return out


## The fight set of the boss arena (task 3c-iii-b2b-1, b2b-3): the counter and the gas range at a real 85 cm 🔍 spanning the floor from wall to wall (no floor steps, nothing reachable below the
## counter's top), the two burners, the pan (60 cm 🔍, wall 8 cm 🔍) on the first, the spice shelf 35 cm 🔍 over the range with its steps beside it (the last one a normal hop below the top and never
## under it), the tin on the shelf over the spare burner, the lid (the pan's cover, then on the counter), the empty slots for 3d, the ROLL THROUGH the boss (arena_roll_through_problems),
## and NO TRAP: from the counter everything is a hop (the shelf, the pan's rims), from everything a hop or a drop leads back to the counter, nothing hangs over anything with less than a
## body's headroom, no surface lies below the counter's top and no hop leads out of the arena.
static func arena_fight_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		lane: LayoutGeometryScript.Placed, _floor_part: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var headroom: float = layout.headroom_m
	var counter: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.counter_platform_id))
	var stove: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.stove_platform_id))
	var burner_pan: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.burner_pan_id))
	var burner_spare: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.burner_spare_id))
	var wall_l: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.pan_wall_left_id))
	var base: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.pan_base_id))
	var wall_r: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.pan_wall_right_id))
	var shelf: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.shelf_platform_id))
	for pair: Array in [[counter, def.counter_platform_id], [stove, def.stove_platform_id], [burner_pan, def.burner_pan_id], [burner_spare, def.burner_spare_id],
			[wall_l, def.pan_wall_left_id], [base, def.pan_base_id], [wall_r, def.pan_wall_right_id], [shelf, def.shelf_platform_id]]:
		if pair[0] == null:
			out.append("arena: no platform '%s' (the fight set)" % pair[1])
	if not out.is_empty():
		return out
	# The counter and the range: a real 85 cm tall, side by side, together the whole floor from wall to wall (b2b-3).
	var want_h: float = float(def.counter_height_cm) * m
	for p: LayoutGeometryScript.Placed in [counter, stove]:
		if absf((p.top - lane.top) - want_h) > want_h * ArenaDefScript.SIZE_TOLERANCE + LayoutGeometryScript.EPS:
			out.append("arena: '%s' is %.3f m over the floor, %.1f cm x %.2f is %.3f m" % [p.def.id, p.top - lane.top, def.counter_height_cm, m * 100.0, want_h])
	if absf(counter.right - stove.left) > 0.05:
		out.append("arena: the counter and the range are not side by side (%.2f m and %.2f m)" % [counter.right, stove.left])
	var run: float = (stove.right - counter.left) / m
	if absf(run - float(def.run_length_cm)) > float(def.run_tolerance_cm):
		out.append("arena: the counter and the range are %.1f cm long together, not about %.0f cm" % [run, def.run_length_cm])
	if counter.left > lane.left + 0.05 or stove.right < lane.right - 0.05:
		out.append("arena: the counter and the range do not span the floor from wall to wall (%.2f to %.2f m of %.2f to %.2f m): there is a gap at a wall" % [counter.left, stove.right, lane.left, lane.right])
	# No floor and no surface below the counter's top that he can reach: the counter's and the range's top are the arena's floor.
	for p: LayoutGeometryScript.Placed in placed:
		if p.section_id != stove.section_id or p.def.kind == "floor":
			continue
		if p.top < counter.top - LayoutGeometryScript.EPS:
			out.append("arena: '%s' is a surface %.2f m below the counter's top" % [p.def.id, counter.top - p.top])
		if p.def.id.begins_with("arena_floor_step"):
			out.append("arena: '%s' is a floor step: the counter and the range are the floor" % p.def.id)
	# The burners and the pan on the first: standable, the pan's width and wall real, resting on the grate.
	for burner: LayoutGeometryScript.Placed in [burner_pan, burner_spare]:
		if burner.left < stove.left - LayoutGeometryScript.EPS or burner.right > stove.right + LayoutGeometryScript.EPS or burner.top <= stove.top:
			out.append("arena: the burner '%s' is not a raised grate on the range" % burner.def.id)
	var pan_w: float = wall_r.right - wall_l.left
	var want_pan: float = float(def.pan_width_cm) * m
	if absf(pan_w - want_pan) > want_pan * ArenaDefScript.SIZE_TOLERANCE + LayoutGeometryScript.EPS:
		out.append("arena: the pan is %.3f m wide, %.1f cm x %.2f is %.3f m" % [pan_w, def.pan_width_cm, m * 100.0, want_pan])
	var wall_h: float = wall_l.top - base.top
	var want_wall: float = float(def.pan_wall_cm) * m
	for wall: LayoutGeometryScript.Placed in [wall_l, wall_r]:
		if absf((wall.top - base.top) - want_wall) > want_wall * ArenaDefScript.SIZE_TOLERANCE + LayoutGeometryScript.EPS:
			out.append("arena: the pan's wall '%s' is %.3f m over its base, %.1f cm x %.2f is %.3f m" % [wall.def.id, wall.top - base.top, def.pan_wall_cm, m * 100.0, want_wall])
	if wall_l.left < burner_pan.left - LayoutGeometryScript.EPS or wall_r.right > burner_pan.right + LayoutGeometryScript.EPS or base.top <= burner_pan.top:
		out.append("arena: the pan does not stand on '%s'" % burner_pan.def.id)
	if wall_h <= 0.0 or base.left < wall_l.right - LayoutGeometryScript.EPS or base.right > wall_r.left + LayoutGeometryScript.EPS:
		out.append("arena: the pan's base is not between its walls")
	# Open flat room on both sides of the pan: nothing stands on it (no platform over the range's top there).
	var left_room: float = wall_l.left - counter.left
	var step_one: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.shelf_step_ids[0])) if not def.shelf_step_ids.is_empty() else null
	var right_room: float = (step_one.left if step_one != null else shelf.left) - wall_r.right
	if left_room < float(def.pan_room_m) or right_room < float(def.pan_room_m):
		out.append("arena: only %.1f m (left) and %.1f m (right) of room beside the pan, %.1f m wanted" % [left_room, right_room, def.pan_room_m])
	var pan_ids: Array[String] = [burner_pan.def.id, wall_l.def.id, base.def.id, wall_r.def.id]
	for p: LayoutGeometryScript.Placed in placed:
		if p.section_id != stove.section_id or p == stove or p == counter or p.def.kind == "floor" or pan_ids.has(p.def.id):
			continue
		var in_left: bool = p.right > counter.left and p.left < wall_l.left and p.top > counter.top - LayoutGeometryScript.EPS
		var in_right: bool = p.right > wall_r.right and p.left < (step_one.left if step_one != null else shelf.left) and p.top > stove.top - LayoutGeometryScript.EPS
		if (in_left or in_right) and not def.wall_platform_ids.has(p.def.id):
			out.append("arena: '%s' stands in the open room beside the pan" % p.def.id)
	# The spice shelf: 35 cm 🔍 over the range top, over the spare burner, with its steps beside it, the last a normal hop below the top and never under it.
	var shelf_h: float = (shelf.top - stove.top) / m
	if absf(shelf_h - float(def.shelf_height_cm)) > float(def.shelf_tolerance_cm):
		out.append("arena: the shelf's top is %.1f cm over the range top, not about %.0f cm" % [shelf_h, def.shelf_height_cm])
	if burner_spare.left < shelf.left - LayoutGeometryScript.EPS or burner_spare.right > shelf.right + LayoutGeometryScript.EPS:
		out.append("arena: the spare burner is not under the shelf")
	var shelf_prev: LayoutGeometryScript.Placed = stove
	for id: String in def.shelf_step_ids:
		var step: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if step == null:
			out.append("arena: no shelf step '%s'" % id)
			continue
		if not step.def.temporary_step:
			out.append("arena: the shelf step '%s' is not flagged temporary_step" % id)
		if not LayoutGeometryScript.can_hop(shelf_prev, step, reach):
			out.append("arena: no hop from '%s' up to the shelf step '%s'" % [shelf_prev.def.id, id])
		if step.right > shelf.left + LayoutGeometryScript.EPS and step.left < shelf.right - LayoutGeometryScript.EPS:
			out.append("arena: the shelf step '%s' is under the shelf" % id)
		shelf_prev = step
	if def.shelf_step_ids.is_empty() or shelf_prev == stove:
		out.append("arena: the shelf has no steps")
	else:
		if shelf_prev.right > shelf.left + LayoutGeometryScript.EPS:
			out.append("arena: the last step ends under the shelf (%.2f m, the shelf starts %.2f m)" % [shelf_prev.right, shelf.left])
		if shelf.top - shelf_prev.top <= 0.0 or not LayoutGeometryScript.can_hop(shelf_prev, shelf, reach):
			out.append("arena: the hop from the last step '%s' up to the shelf's top is not a normal hop" % shelf_prev.def.id)
	# The room under the shelf is shut: from the last step the slit under the shelf is lower than a body needs (the layout's headroom), so no one can walk in and be caught there.
	if not def.shelf_step_ids.is_empty() and shelf_prev != stove:
		var slit: float = (shelf.top - shelf.thickness) - shelf_prev.top
		if slit >= headroom:
			out.append("arena: %.2f m between the last step and the shelf's underside is room to walk under it (shut under it below %.2f m): a trap" % [slit, headroom])
	# The tin on the shelf over the spare burner, the lid on the counter.
	var tin: Resource = layout.find_fixture(String(def.tin_fixture_id))
	var lid: Resource = layout.find_fixture(String(def.lid_fixture_id))
	if tin == null or String(tin.platform_id) != shelf.def.id:
		out.append("arena: the tin is not on the shelf")
	else:
		var tx: float = LayoutGeometryScript.item_x(placed, tin, layout)
		if tx < burner_spare.left or tx > burner_spare.right or String(tin.drop_platform_id) != burner_spare.def.id:
			out.append("arena: the tin is not over the spare burner it drops on")
	out.append_array(arena_lid_problems(def, layout, placed, reach, lid, counter, stove, wall_l, wall_r))
	out.append_array(arena_cup_problems(def, layout, placed, reach, lid, counter, stove, wall_l))
	# Empty slots for 3d: between slot_min and slot_max markers, each on a part of the arena, nothing placed at them.
	var slots: Array[Resource] = []
	var section: MapSectionScript = null
	for candidate: MapSectionScript in layout.sections:
		for platform_def: Resource in candidate.platforms:
			if platform_def.id == String(def.floor_platform_id):
				section = candidate
	if section == null:
		out.append("arena: no section holds the floor '%s'" % def.floor_platform_id)
		return out
	for marker: Resource in section.markers:
		if String(marker.id).begins_with(String(def.slot_prefix)):
			slots.append(marker)
	if slots.size() < int(def.slot_min) or slots.size() > int(def.slot_max):
		out.append("arena: %d empty slots '%s...', %d to %d wanted" % [slots.size(), def.slot_prefix, def.slot_min, def.slot_max])
	var arena_ids: Array[String] = def.arena_part_ids()
	for marker: Resource in slots:
		if not arena_ids.has(String(marker.platform_id)):
			out.append("arena: the slot '%s' is not on a part of the arena" % marker.id)
		var at: float = LayoutGeometryScript.item_x(placed, marker, layout)
		for fixture: Resource in section.fixtures:
			if absf(LayoutGeometryScript.item_x(placed, fixture, layout) - at) < 0.5 and String(fixture.platform_id) == String(marker.platform_id):
				out.append("arena: something stands at the empty slot '%s'" % marker.id)
		for entry: Resource in section.spawns:
			if String(entry.platform_id) == String(marker.platform_id) and absf(LayoutGeometryScript.item_x(placed, entry, layout) - at) < 0.5:
				out.append("arena: something stands at the empty slot '%s'" % marker.id)
	# No trap: from the counter the shelf and the pan's rims are all reachable by hops (the pan walkable: a debug start has no boss in it); from every standable part a hop leads on to the counter; nothing leads out.
	var from_counter: Array[String] = []
	for p: LayoutGeometryScript.Placed in hop_reach(counter, placed, reach):
		from_counter.append(p.def.id)
	for id: String in [shelf.def.id, wall_l.def.id, wall_r.def.id]:
		if not from_counter.has(id):
			out.append("arena: from the counter he cannot climb to '%s'" % id)
	for id: String in def.standable_ids():
		var member: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if member == null:
			continue
		var hops: Array[LayoutGeometryScript.Placed] = hop_reach(member, placed, reach)
		var back: bool = member == counter
		for q: LayoutGeometryScript.Placed in hops:
			if q == counter:
				back = true
			if not arena_ids.has(q.def.id):
				out.append("arena: from '%s' he can hop out to '%s'" % [id, q.def.id])
		if not back:
			out.append("arena: '%s' has no way back to the counter (a trap)" % id)
	# Nothing hangs over a place he stands with less than headroom (a shelf, the steps' slabs): under the shelf, the steps and any overhang.
	for hanging: LayoutGeometryScript.Placed in placed:
		if hanging.section_id != stove.section_id or hanging.def.kind != "table":
			continue
		var underside: float = hanging.top - hanging.thickness
		for q: LayoutGeometryScript.Placed in placed:
			if q == hanging or q.section_id != stove.section_id or q.def.kind == "floor" or q.def.kind == "table":
				continue
			if q.right <= hanging.left + LayoutGeometryScript.EPS or q.left >= hanging.right - LayoutGeometryScript.EPS:
				continue
			if q.top >= underside - LayoutGeometryScript.EPS:
				continue # a block that runs up into it: not a place under it
			if underside - q.top < headroom:
				out.append("arena: only %.2f m between '%s' and '%s' under it (%.2f m needed): a trap" % [underside - q.top, q.def.id, hanging.def.id, headroom])
	out.append_array(arena_roll_through_problems(def, placed, reach, counter, stove, burner_pan, wall_l, base, wall_r, shelf, burner_spare, step_one))
	out.append_array(arena_soy_problems(def, layout, placed, reach, counter, shelf))
	return out


## The hidden 간장 shelf (task 3d-3b; ArenaDef "The hidden 간장 shelf"): about 25 cm 🔍 over the spice shelf's top and over it, reached by a few hops up the spice jars and boxes standing on the spice shelf (each a hop above
## the one before, the last a hop below the shelf, none of them under it), leaving the way to the tin clear (nothing between the spice shelf's left end and the tin's right edge); room on it for the bottle to lie down
## without reaching an end (its length, `soy_edge_m` to each end) and for him beside it; reachable from the counter, with a way back, and no hop from any of it leads out of the arena (the loops of arena_fight_problems
## cover the last two for every part of the def; here the shelf and the route are named).
static func arena_soy_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		counter: LayoutGeometryScript.Placed, shelf: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	if String(def.soy_shelf_id) == "":
		return out
	var m: float = reach.m_per_cm
	var soy: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.soy_shelf_id))
	if soy == null:
		out.append("arena: no hidden shelf '%s'" % def.soy_shelf_id)
		return out
	var height_cm: float = (soy.top - shelf.top) / m
	if absf(height_cm - float(def.soy_shelf_height_cm)) > float(def.soy_shelf_tolerance_cm):
		out.append("arena: the hidden shelf is %.1f cm over the spice shelf's top, not about %.0f cm" % [height_cm, def.soy_shelf_height_cm])
	if soy.left < shelf.left - LayoutGeometryScript.EPS or soy.right > shelf.right + LayoutGeometryScript.EPS:
		out.append("arena: the hidden shelf is not over the spice shelf")
	# The route: each piece stands on the spice shelf and is a hop above the one before; none is under the hidden shelf; the last is a hop below it.
	var route: Array[LayoutGeometryScript.Placed] = []
	var prev: LayoutGeometryScript.Placed = shelf
	for id: String in def.spice_route_ids:
		var piece: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, id)
		if piece == null:
			out.append("arena: no route piece '%s' to the hidden shelf" % id)
			continue
		if piece.left < shelf.left - LayoutGeometryScript.EPS or piece.right > shelf.right + LayoutGeometryScript.EPS:
			out.append("arena: the route piece '%s' does not stand on the spice shelf" % id)
		if piece.top <= prev.top or not LayoutGeometryScript.can_hop(prev, piece, reach):
			out.append("arena: no hop up from '%s' to the route piece '%s'" % [prev.def.id, id])
		if piece.right > soy.left + LayoutGeometryScript.EPS and piece.left < soy.right - LayoutGeometryScript.EPS:
			out.append("arena: the route piece '%s' stands under the hidden shelf: the route must end on top of it, never under it" % id)
		route.append(piece)
		prev = piece
	if route.is_empty():
		out.append("arena: the hidden shelf has no route of spice jars and boxes")
	elif soy.top <= prev.top or not LayoutGeometryScript.can_hop(prev, soy, reach):
		out.append("arena: no hop up from '%s' onto the hidden shelf (%.2f m up, %.2f m across)" % [prev.def.id, soy.top - prev.top, maxf(prev.left - soy.right, soy.left - prev.right)])
	# The way to the tin stays clear.
	var tin: Resource = layout.find_fixture(String(def.tin_fixture_id))
	if tin != null:
		var edge: float = LayoutGeometryScript.item_x(placed, tin, layout) + float(tin.width_cm) * m * 0.5
		for piece: LayoutGeometryScript.Placed in route:
			if piece.left < edge + LayoutGeometryScript.EPS:
				out.append("arena: the route piece '%s' stands between the spice shelf's left end and the tin: the way to the tin is not clear" % piece.def.id)
	# Room for the bottle (it lies down where it stands and cannot roll anywhere) and for him beside it.
	if def.soy_bottle_scene != null:
		var sample: Node = def.soy_bottle_scene.instantiate()
		var bottle_def: Resource = sample.get("def") as Resource
		sample.free()
		if bottle_def != null:
			var length: float = float(bottle_def.height_cm) * m
			var width: float = float(bottle_def.width_cm) * m
			var at: float = soy.left + float(def.soy_bottle_along_m)
			if at - length * 0.5 < soy.left + float(def.soy_edge_m) or at + length * 0.5 > soy.right - float(def.soy_edge_m):
				out.append("arena: the bottle lying down (%.2f m long at %.2f m) would reach an end of the hidden shelf (%.2f m long): it could roll off" % [length, float(def.soy_bottle_along_m), soy.length()])
			if soy.right - (at + length * 0.5) < float(def.soy_room_m):
				out.append("arena: only %.2f m beside the fallen bottle on the hidden shelf, %.2f m wanted for him" % [soy.right - (at + length * 0.5), def.soy_room_m])
			if width > soy.length():
				out.append("arena: the bottle does not fit the hidden shelf")
	# From the counter every piece is reachable, and from the hidden shelf the way leads back (never out of the arena).
	var from_counter: Array[String] = []
	for p: LayoutGeometryScript.Placed in hop_reach(counter, placed, reach):
		from_counter.append(p.def.id)
	var wanted: Array[String] = [soy.def.id]
	wanted.append_array(def.spice_route_ids)
	for id: String in wanted:
		if not from_counter.has(id):
			out.append("arena: from the counter he cannot climb to '%s'" % id)
	var back: Array[String] = []
	for p: LayoutGeometryScript.Placed in hop_reach(soy, placed, reach):
		back.append(p.def.id)
	if not back.has(counter.def.id):
		out.append("arena: the hidden shelf has no way back to the counter (a trap)")
	return out


## The lid (task 3c-iii-b2b-3): wide enough to cover the pan it rests on (the tops of `lid_on_pan_ids`), and its place after the emerge (the fixture on the layout; `lid_after_*` say the same) on
## the counter, left of the pan, clear of the spill zone, of his landing and of the debug start, a pushable heavy object that lands where it lies.
static func arena_lid_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, lid: Resource,
		counter: LayoutGeometryScript.Placed, stove: LayoutGeometryScript.Placed, wall_l: LayoutGeometryScript.Placed, wall_r: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	if lid == null or String(lid.platform_id) != counter.def.id or String(def.lid_after_platform_id) != counter.def.id:
		out.append("arena: the lid is not on the counter after the emerge")
		return out
	var width: float = float(lid.width_cm) * m
	var lx: float = LayoutGeometryScript.item_x(placed, lid, layout)
	if String(lid.drop_platform_id) != counter.def.id:
		out.append("arena: the lid does not land on the counter")
	if absf(lx - (counter.left + float(def.lid_after_along_m))) > 0.05:
		out.append("arena: the lid's place on the counter (%.2f m along) is not the data's lid_after_along_m (%.2f m)" % [lx - counter.left, def.lid_after_along_m])
	if lx - width * 0.5 < counter.left or lx + width * 0.5 > wall_l.left - LayoutGeometryScript.EPS or lx + width * 0.5 > counter.right + LayoutGeometryScript.EPS:
		out.append("arena: the lid (%.2f to %.2f m) is not on the counter left of the pan (the counter %.2f to %.2f m)" % [lx - width * 0.5, lx + width * 0.5, counter.left, counter.right])
	if def.lid_on_pan_ids.size() != 2 or String(def.lid_on_pan_ids[0]) != wall_l.def.id or String(def.lid_on_pan_ids[1]) != wall_r.def.id:
		out.append("arena: the lid rests on the pan's two walls (lid_on_pan_ids)")
	elif width < wall_r.right - wall_l.left - LayoutGeometryScript.EPS:
		out.append("arena: the lid is %.2f m across, the pan %.2f m: it does not cover it" % [width, wall_r.right - wall_l.left])
	var boss: Resource = def.boss
	if boss != null:
		var zone_left: float = stove.left - float(boss.spill_left_of_seam_cm) * m
		if lx + width * 0.5 > zone_left:
			out.append("arena: the lid reaches into the spill zone (it ends at %.2f m, the zone starts at %.2f m)" % [lx + width * 0.5, zone_left])
	for cp_id: String in [def.respawn_id, def.debug_start_id]:
		var cp: Resource = layout.find_checkpoint(String(cp_id))
		if cp == null:
			continue
		var cx: float = LayoutGeometryScript.checkpoint_position(placed, cp).x
		var half_body: float = float(boss.body_half_width_m) if boss != null else 0.48
		if cx + half_body > lx - width * 0.5 and cx - half_body < lx + width * 0.5:
			out.append("arena: the lid lies on the checkpoint '%s' (x %.2f m)" % [cp_id, cx])
	out.append_array(arena_lid_solid_problems(layout, placed, reach, lid, counter, wall_l))
	return out


## The lid is a SOLID prop he stands on from the moment it lies on the counter (task 3d-2b): its top is within a normal hop of the counter from both sides, from its top a hop leads on to the pan's near rim
## (over it, from the counter's near side to the rim), and from the rim and from its top he can hop or drop back down to the counter on either side. Nothing else of the lid may stand in his way (it
## stays left of the pan, which arena_lid_problems checks).
static func arena_lid_solid_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, lid: Resource,
		counter: LayoutGeometryScript.Placed, wall_l: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var rise: float = float(lid.height_cm) * m
	var lx: float = LayoutGeometryScript.item_x(placed, lid, layout)
	var half: float = float(lid.width_cm) * m * 0.5
	if rise > reach.max_rise("jump") + LayoutGeometryScript.EPS:
		out.append("arena: the lid is %.2f m high, more than the %.2f m he can safely hop onto" % [rise, reach.max_rise("jump")])
		return out
	var top: LayoutGeometryScript.Placed = _stove_place("arena_lid_top", lx - half, lx + half, counter.top + rise, counter.section_id)
	var near_side: LayoutGeometryScript.Placed = lane_part(counter, counter.left, lx - half)
	var far_side: LayoutGeometryScript.Placed = lane_part(counter, lx + half, counter.right)
	for pair: Array in [[near_side, "left"], [far_side, "right"]]:
		var side: LayoutGeometryScript.Placed = pair[0]
		if side.right - side.left <= LayoutGeometryScript.EPS:
			continue
		if not LayoutGeometryScript.can_hop(side, top, reach):
			out.append("arena: no hop from the counter on the lid's %s side up onto the lid (%.2f m)" % [pair[1], rise])
		if not LayoutGeometryScript.can_hop(top, side, reach):
			out.append("arena: no way from the lid down to the counter on its %s side" % pair[1])
	# Over it to the pan's near rim and back: with the counter itself left out (it is one flat place under the lid) the lid's top is the only way from its near side to its far side, and from there the
	# range and the rim are hops (a drop, then the normal climb); the rim leads back over the lid to the near side.
	var skip: Array[String] = [counter.def.id]
	if far_side.right - far_side.left > LayoutGeometryScript.EPS and near_side.right - near_side.left > LayoutGeometryScript.EPS:
		var there: Array[LayoutGeometryScript.Placed] = hop_reach(near_side, placed, reach, skip, [top, far_side])
		if not there.has(top) or not there.has(far_side):
			out.append("arena: from the counter left of the lid he cannot get over it to its far side")
		var rim_ids: Array[String] = []
		for p: LayoutGeometryScript.Placed in there:
			rim_ids.append(p.def.id)
		if not rim_ids.has(wall_l.def.id):
			out.append("arena: from the counter left of the lid, over it, no hop leads on to the pan's near rim '%s'" % wall_l.def.id)
		var back: Array[LayoutGeometryScript.Placed] = hop_reach(wall_l, placed, reach, skip, [top, far_side, near_side])
		if not back.has(top) or not back.has(near_side):
			out.append("arena: from the pan's near rim '%s' he cannot get back over the lid to the counter left of it" % wall_l.def.id)
	return out


## The water cup (task 3d-3a; BossWaterCupDef) never blocks the way: its size is its real one, low enough to hop onto from the counter either side and to hop over, the slot between the lid and it is wide
## enough to stand in, it lies clear of the pan's wall when tipped (it is as long as it is high), it is not on a checkpoint, and with its top as a place in the lane he still gets from the counter left of
## the lid over the lid and the cup to the pan's near rim and back.
static func arena_cup_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, lid: Resource,
		counter: LayoutGeometryScript.Placed, stove: LayoutGeometryScript.Placed, wall_l: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	var cup: Resource = def.water_cup
	if cup == null or lid == null:
		return out
	var m: float = reach.m_per_cm
	var width: float = float(cup.cup_width_cm) * m
	var height: float = float(cup.cup_height_cm) * m
	var gap: float = float(cup.gap_to_pan_m)
	var right_edge: float = wall_l.left - gap
	var left_edge: float = right_edge - width
	var boss: Resource = def.boss
	var body: float = float(boss.body_half_width_m) * 2.0 if boss != null else 0.96
	if height > reach.max_rise("jump") + LayoutGeometryScript.EPS:
		out.append("arena: the water cup is %.2f m high, more than the %.2f m he can safely hop onto" % [height, reach.max_rise("jump")])
		return out
	if gap < height:
		out.append("arena: the water cup is %.2f m from the pan's wall, less than the %.2f m it is long: tipped over it would lie on the wall" % [gap, height])
	var lx: float = LayoutGeometryScript.item_x(placed, lid, layout)
	var lid_left: float = lx - float(lid.width_cm) * m * 0.5
	var lid_right: float = lx + float(lid.width_cm) * m * 0.5
	if left_edge - lid_right < body + LayoutGeometryScript.EPS:
		out.append("arena: the slot between the lid (to %.2f m) and the water cup (from %.2f m) is %.2f m, less than the %.2f m he is wide" % [lid_right, left_edge, left_edge - lid_right, body])
		return out
	if right_edge > wall_l.left - LayoutGeometryScript.EPS:
		out.append("arena: the water cup stands on the pan's wall")
	for cp_id: String in [def.respawn_id, def.debug_start_id]:
		var cp: Resource = layout.find_checkpoint(String(cp_id))
		if cp == null:
			continue
		var cx: float = LayoutGeometryScript.checkpoint_position(placed, cp).x
		if cx + body * 0.5 > left_edge and cx - body * 0.5 < right_edge:
			out.append("arena: the water cup stands on the checkpoint '%s' (x %.2f m)" % [cp_id, cx])
	var lid_top: LayoutGeometryScript.Placed = _stove_place("arena_lid_top", lid_left, lid_right, counter.top + float(lid.height_cm) * m, counter.section_id)
	var cup_top: LayoutGeometryScript.Placed = _stove_place("arena_cup_top", left_edge, right_edge, counter.top + height, counter.section_id)
	var near_side: LayoutGeometryScript.Placed = lane_part(counter, counter.left, lid_left)
	var slot: LayoutGeometryScript.Placed = lane_part(counter, lid_right, left_edge)
	var beyond: LayoutGeometryScript.Placed = lane_part(counter, right_edge, wall_l.left)
	var extra: Array[LayoutGeometryScript.Placed] = [lid_top, cup_top, slot]
	if beyond.right - beyond.left > body:
		extra.append(beyond)
	var skip: Array[String] = [counter.def.id, stove.def.id]
	for pair: Array in [[slot, "slot"], [beyond, "strip between it and the pan"]]:
		var side: LayoutGeometryScript.Placed = pair[0]
		if side.right - side.left <= body:
			continue
		if not LayoutGeometryScript.can_hop(side, cup_top, reach):
			out.append("arena: no hop from the %s up onto the water cup (%.2f m)" % [pair[1], height])
		if not LayoutGeometryScript.can_hop(cup_top, side, reach):
			out.append("arena: no way from the water cup down to the %s" % pair[1])
	var there: Array[LayoutGeometryScript.Placed] = hop_reach(near_side, placed, reach, skip, extra)
	for want: LayoutGeometryScript.Placed in [lid_top, slot, cup_top]:
		if not there.has(want):
			out.append("arena: from the counter left of the lid he cannot reach '%s' past the water cup" % want.def.id)
	var rim_found: bool = false
	for p: LayoutGeometryScript.Placed in there:
		if p.def.id == wall_l.def.id:
			rim_found = true
	if not rim_found:
		out.append("arena: from the counter left of the lid, with the water cup in the lane, no hop leads on to the pan's near rim '%s'" % wall_l.def.id)
	var back: Array[LayoutGeometryScript.Placed] = hop_reach(wall_l, placed, reach, skip, extra)
	if not back.has(near_side) and not back.has(lid_top):
		out.append("arena: from the pan's near rim '%s' he cannot get back past the water cup to the counter left of the lid" % wall_l.def.id)
	return out


## Rolling through the boss (task 3c-iii-b2b-3): with the stand-in in the pan nobody can walk past it (the pan's base and burner are no places to walk, and the mass is taller than a jump
## over the rim), so from the counter the far side of the range (the shelf, the spare burner, the tin) is reachable ONLY by the "roll through" edge: a roll into the mass from one rim
## takes him inside, and a roll out puts him on the range's top beside the pan on either side (in front of the shelf's steps, short of the lid). The edge is checked: both rims are
## a hop from their side, wide enough to stand on, the exits land on the range's top, and everything past the boss is reached from the far side and leads back through the same edge.
static func arena_roll_through_problems(def: Resource, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, counter: LayoutGeometryScript.Placed,
		stove: LayoutGeometryScript.Placed, burner_pan: LayoutGeometryScript.Placed, wall_l: LayoutGeometryScript.Placed, base: LayoutGeometryScript.Placed,
		wall_r: LayoutGeometryScript.Placed, shelf: LayoutGeometryScript.Placed, burner_spare: LayoutGeometryScript.Placed, step_one: LayoutGeometryScript.Placed) -> Array[String]:
	var out: Array[String] = []
	var boss: Resource = def.boss
	if boss == null:
		out.append("arena: no boss data: the roll through has none")
		return out
	var m: float = reach.m_per_cm
	if float(boss.rise_above_rim_cm) * m <= reach.jump_height:
		out.append("arena: the boss rises %.2f m over the rim, a jump is %.2f m: it could be hopped over" % [float(boss.rise_above_rim_cm) * m, reach.jump_height])
	var half: float = float(boss.body_half_width_m)
	for wall: LayoutGeometryScript.Placed in [wall_l, wall_r]:
		if wall.length() < half * 2.0 + LayoutGeometryScript.EPS:
			out.append("arena: the rim '%s' is %.2f m wide, he is %.2f m: no room to roll in from it" % [wall.def.id, wall.length(), half * 2.0])
	# The range's top is two places with the mass in the pan: left of the grate and right of it (the grate, the base and the mass between are no ground).
	var stove_left: LayoutGeometryScript.Placed = lane_part(stove, stove.left, burner_pan.left)
	var stove_right: LayoutGeometryScript.Placed = lane_part(stove, burner_pan.right, stove.right)
	var skip: Array[String] = [stove.def.id, base.def.id, burner_pan.def.id]
	var extra: Array[LayoutGeometryScript.Placed] = [stove_left, stove_right]
	var left_ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in hop_reach(counter, placed, reach, skip, extra):
		left_ids.append(p.def.id if p != stove_left and p != stove_right else ("stove_left" if p == stove_left else "stove_right"))
	var right_ids: Array[String] = []
	for p: LayoutGeometryScript.Placed in hop_reach(wall_r, placed, reach, skip, extra):
		right_ids.append(p.def.id if p != stove_left and p != stove_right else ("stove_left" if p == stove_left else "stove_right"))
	if not left_ids.has(wall_l.def.id) or not left_ids.has("stove_left"):
		out.append("arena: from the counter no hop leads to the near rim '%s' (the roll through starts there)" % wall_l.def.id)
	for id: String in [wall_r.def.id, "stove_right", shelf.def.id, burner_spare.def.id]:
		if left_ids.has(id):
			out.append("arena: with the boss in the pan '%s' is a walk or a hop from the counter: the roll through is not the only way past it" % id)
	for id: String in ["stove_right", shelf.def.id, burner_spare.def.id]:
		if not right_ids.has(id):
			out.append("arena: from the far rim '%s' no hop leads to '%s'" % [wall_r.def.id, id])
	if right_ids.has(wall_l.def.id) or right_ids.has(counter.def.id):
		out.append("arena: from the far rim the near side is a hop away: the roll through is not the only way back")
	# The exits: on the range's top beside the pan, clear of its outer wall, in front of the shelf's steps.
	var exit_left: float = wall_l.left - float(boss.exit_gap_m) - half
	var exit_right: float = wall_r.right + float(boss.exit_gap_m) + half
	if exit_left - half < stove_left.left or exit_left + half > stove_left.right:
		out.append("arena: the exit left of the pan (x %.2f m) is not on the range's top (%.2f to %.2f m)" % [exit_left, stove_left.left, stove_left.right])
	var right_limit: float = step_one.left if step_one != null else shelf.left
	if exit_right + half > right_limit or exit_right - half < stove_right.left:
		out.append("arena: the exit right of the pan (x %.2f m) is not on the range's top before '%s' (%.2f m)" % [exit_right, step_one.def.id if step_one != null else shelf.def.id, right_limit])
	return out


## The manager's throw defs of the layout (what a spawn entry builds that has an `arc`): the hand.
static func throw_defs(layout: MapLayoutScript) -> Array[Resource]:
	var out: Array[Resource] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def != null and def.has_method("arc") and def.has_method("total_s"):
				out.append(def)
	return out


## Problems of the manager's catch and throw (empty = none): the catch is inside the 30 m fall with room on both sides, the fist is a real fist (about 10 cm wide 🔍), the
## hold is about 1.5 s, he lands on the arena floor at a point well clear of its walls (the respawn point is that point), the clutter strip lies between the hole and the arena
## and is sized in real centimetres.
static func throw_def_problems(def: Resource, layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	var m: float = reach.m_per_cm
	var lane: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.floor_platform_id))
	var loft: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.loft_platform_id))
	var arena: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.arena_floor_id))
	if lane == null or loft == null or arena == null:
		out.append("throw: no catching floor '%s', loft '%s' or arena floor '%s'" % [def.floor_platform_id, def.loft_platform_id, def.arena_floor_id])
		return out
	var fall: float = loft.top - lane.top
	if float(def.catch_height_m) < 3.0 or float(def.catch_height_m) > fall - 3.0:
		out.append("throw: the catch is %.1f m over the floor, not inside the %.1f m fall with 3 m to spare on both sides" % [def.catch_height_m, fall])
	if absf(float(def.fist_width_cm) - 10.0) > 1.0:
		out.append("throw: the fist is %.1f cm wide, a real one is about 10 cm 🔍" % def.fist_width_cm)
	if float(def.hold_s) < 0.5 or float(def.hold_s) > 3.0:
		out.append("throw: the hold is %.2f s, about 1.5 s" % def.hold_s)
	if float(def.flight_s) < 1.0 or float(def.flight_s) > 4.0:
		out.append("throw: the flight is %.2f s, about 2 s" % def.flight_s)
	if float(def.throw_distance_m) <= 0.0 or float(def.enter_s) <= 0.0 or float(def.lift_m) <= 0.0:
		out.append("throw: the distance, the hand's way in and the lift must be above 0")
	var wide: float = lane.right - loft.right
	var at: float = float(def.landing_along_m)
	var landing: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.landing_platform_id))
	if landing == null:
		out.append("throw: no landing platform '%s'" % def.landing_platform_id)
		return out
	if at < 2.0 or at > landing.length() - 2.0:
		out.append("throw: he lands %.1f m along '%s', not 2 m or more from either end (it is %.1f m long)" % [at, landing.def.id, landing.length()])
	var pan: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, String(def.landing_pan_id))
	if pan == null:
		out.append("throw: no pan wall '%s'" % def.landing_pan_id)
	elif pan.left - (landing.left + at) < float(def.landing_pan_clearance_m):
		out.append("throw: he lands %.1f m from the pan, %.1f m is a safe distance" % [pan.left - (landing.left + at), def.landing_pan_clearance_m])
	if wide <= 0.0:
		out.append("throw: no catching floor past the loft")
	var origin: float = loft.right
	var end_x: float = origin + float(def.throw_distance_m)
	for item: Resource in def.clutter:
		var x: float = origin + float(item.x_m)
		if x < origin or x + float(item.width_cm) * m > arena.left - 5.0:
			out.append("throw: a %s at %.1f m is not between the hole and the arena" % [item.kind, item.x_m])
		if float(item.width_cm) <= 0.0 or float(item.height_cm) <= 0.0:
			out.append("throw: a %s at %.1f m has no size" % [item.kind, item.x_m])
	if def.clutter.is_empty() or end_x > arena.left:
		out.append("throw: the clutter strip is empty or the flight ends past the arena's left end")
	var respawn: Resource = layout.find_checkpoint("arena_respawn")
	if respawn != null:
		var rx: float = LayoutGeometryScript.x_on(landing, float(respawn.along_m))
		if String(respawn.platform_id) != landing.def.id or absf(rx - (landing.left + at)) > 0.05:
			out.append("throw: the arena respawn (x %.2f) is not the landing point (x %.2f)" % [rx, landing.left + at])
	return out


# --- The check ---------------------------------------------------------------------------------------

## One readable line per soft-lock (empty = none): for every 단무지 entry and every way of wasting it, the
## way on must still exist, or the entry must be required_for_progress and the way must be back after its
## respawn_delay_s. A required entry must also have a delay.
static func problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		wheel: EnemyDefScript) -> Array[String]:
	var out: Array[String] = []
	var blocked: Array[String] = unreachable(layout, placed, reach, {})
	if not blocked.is_empty():
		out.append("even with every wheel in place the way on is cut: %s" % ", ".join(blocked))
	for entry: SpawnEntryScript in required_entries(layout):
		if entry.respawn_delay_s <= 0.0:
			out.append("%s on '%s': required_for_progress needs a respawn_delay_s above 0" % [_name(entry), entry.platform_id])
	out.append_array(side_worker_problems(layout, placed, reach))
	out.append_array(prep_line_problems(layout, placed, reach))
	out.append_array(stove_problems(layout, placed, reach))
	out.append_array(fryer_problems(layout, placed, reach))
	out.append_array(jjigi_problems(layout, placed, reach))
	out.append_array(loft_problems(layout, placed, reach))
	out.append_array(arena_problems(layout, placed, reach))
	out.append_array(scenery_problems(layout, placed, reach))
	out.append_array(door_problems(layout, placed, reach))
	out.append_array(ramen_problems(layout, GameStateScript.FLAGS_SET_BY_GAME))
	for entry: SpawnEntryScript in wheel_entries(layout):
		for mode: String in MODES:
			var wasted: String = state_after(placed, reach, wheel, entry, mode)
			var now: Array[String] = unreachable(layout, placed, reach, {entry: wasted})
			if now.is_empty():
				continue
			var label: String = "%s on '%s' %s" % [_name(entry), entry.platform_id, mode]
			if not entry.required_for_progress:
				out.append("%s: no way on to %s, and it is not required_for_progress (it would never come back)" % [label, ", ".join(now)])
				continue
			var later: Array[String] = unreachable(layout, placed, reach, {entry: state_after_respawn(entry, wasted)})
			if not later.is_empty():
				out.append("%s: still no way on to %s after its respawn of %.1f s" % [label, ", ".join(later), entry.respawn_delay_s])
	return out


# --- Wall doors: the transition edges ---------------------------------------------------------------

static func doors(layout: MapLayoutScript) -> Array[DoorPlacementScript]:
	var out: Array[DoorPlacementScript] = []
	for section: MapSectionScript in layout.sections:
		for fixture: Resource in section.fixtures:
			if fixture is DoorPlacementScript:
				out.append(fixture as DoorPlacementScript)
	return out


## The ids of the platforms he can get to: the tables and ledges the hops reach (not in `blocked`),
## the floor lanes under one of those, and whatever a door on one of these leads to. A door whose flag
## is in `flags_off` is shut.
static func reachable_platforms(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed],
		blocked: Array[String], flags_off: Array[String] = []) -> Array[String]:
	var out: Array[String] = []
	for p: LayoutGeometryScript.Placed in placed:
		if not p.is_lane() and not blocked.has(p.def.id):
			out.append(p.def.id)
	for lane: LayoutGeometryScript.Placed in placed:
		if lane.def.kind != "floor":
			continue
		for p: LayoutGeometryScript.Placed in placed:
			if p.def.kind == "table" and not blocked.has(p.def.id) and p.right > lane.left and p.left < lane.right:
				out.append(lane.def.id)
				break
	var grew: bool = true
	while grew:
		grew = false
		for door: DoorPlacementScript in doors(layout):
			var target: Resource = layout.find_fixture(door.target_door_id)
			if target == null or not out.has(door.platform_id) or out.has(target.platform_id):
				continue
			if layout.door_lock_enforced and door.locked_until_flag != "" and flags_off.has(door.locked_until_flag):
				continue
			out.append(target.platform_id)
			grew = true
	return out


## One readable line per problem with the wall doors (empty = none): each leads to a door, has the
## size its data asks for (times the 정수기 unit), waits only for a flag something can set (the game's code, or listed in the
## layout's flags_provided_later), and with the flags not in `flags_off` every door can be got to.
static func door_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript,
		set_by_game: Array[String] = GameStateScript.FLAGS_SET_BY_GAME, flags_off: Array[String] = []) -> Array[String]:
	var out: Array[String] = []
	var reachable: Array[String] = reachable_platforms(layout, placed, unreachable(layout, placed, reach, {}, "", [] as Array[String], flags_off), flags_off)
	for door: DoorPlacementScript in doors(layout):
		var label: String = "door '%s'" % door.id
		if door.kind != "wall_door":
			out.append("%s: its kind must be 'wall_door'" % label)
		if not layout.find_fixture(door.target_door_id) is DoorPlacementScript:
			out.append("%s: its target '%s' is not a door" % [label, door.target_door_id])
		var flag: String = door.locked_until_flag
		if flag != "" and not set_by_game.has(flag) and not layout.flags_provided_later.has(flag):
			out.append("%s: locked until the flag '%s', but no code path can ever set it (add the code to GameState.FLAGS_SET_BY_GAME, or list it in the layout's flags_provided_later)" % [label, flag])
		if door.size_ref_id != "":
			var ref: Resource = layout.find_fixture(door.size_ref_id)
			if ref == null:
				out.append("%s: no fixture '%s' to size it by" % [label, door.size_ref_id])
			else:
				var wide: float = door.width_cm / maxf(ref.width_cm, 0.01)
				var high: float = door.height_cm / maxf(ref.height_cm, 0.01)
				if absf(wide - door.size_multiple) > door.size_tolerance or absf(high - door.size_multiple) > door.size_tolerance:
					out.append("%s: %.2f x wide and %.2f x high, not %.1f x the size of '%s'" % [label, wide, high, door.size_multiple, door.size_ref_id])
		if door.zone_width_m <= 0.0 or door.zone_width_m > door.MAX_ZONE_M:
			out.append("%s: the zone in front of it must be up to %.1f m wide" % [label, door.MAX_ZONE_M])
		if not reachable.has(door.platform_id):
			var why: String = " (shut: %s off)" % ", ".join(flags_off) if not flags_off.is_empty() else ""
			out.append("%s: '%s' cannot be reached%s" % [label, door.platform_id, why])
	return out


# --- The 라면 that is beaten with water ----------------------------------------------------------------

## The def of what a spawn entry builds (null when it has none).
static func def_of(entry: SpawnEntryScript) -> Resource:
	if entry.scene == null:
		return null
	var node: Node = entry.scene.instantiate()
	var def: Resource = node.get("def") as Resource
	node.free()
	return def


## One readable line per way the first 라면 (any spawn whose def swells in stages) could not be beaten,
## or a flag-gated checkpoint could never open: it needs a 정수기 on its floor that never runs out, and a
## 나트륨 source that comes back (required_for_progress) holding enough for every pour; and every flag a
## death sets or a checkpoint waits for must be one the game's code can set.
static func ramen_problems(layout: MapLayoutScript, set_by_game: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for checkpoint: Resource in section.checkpoints:
			var waits: String = checkpoint.get("requires_flag")
			if waits != "" and not set_by_game.has(waits):
				out.append("checkpoint '%s': waits for the flag '%s', which no code path sets" % [checkpoint.get("id"), waits])
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def == null or not "swell_stages" in def:
				continue
			var label: String = "'%s' on '%s'" % [def.get("id"), entry.platform_id]
			var flag: String = def.get("sets_flag_on_death")
			if flag != "" and not set_by_game.has(flag):
				out.append("%s: sets the flag '%s', which is not listed in FLAGS_SET_BY_GAME" % [label, flag])
			var cost: int = 0
			for other: MapSectionScript in layout.sections:
				for fixture: Resource in other.fixtures:
					if fixture.get("kind") == "water_dispenser" and fixture.get("platform_id") == entry.platform_id \
							and fixture.get("required_for_progress"):
						cost = int((fixture.get("params") as Dictionary).get("sodium_cost", 1))
			if cost <= 0:
				out.append("%s: no 정수기 marked required_for_progress on its floor" % label)
				continue
			var needed: int = int(def.get("swell_stages")) * cost
			if needed > GameStateScript.MAX_SODIUM:
				out.append("%s: needs %d 나트륨, more than he can carry (%d)" % [label, needed, GameStateScript.MAX_SODIUM])
			var supplied: int = 0
			for other: MapSectionScript in layout.sections:
				for source: SpawnEntryScript in other.spawns:
					var source_def: Resource = def_of(source) if source.required_for_progress else null
					if source_def != null and "squirts_max" in source_def:
						supplied += int(source_def.get("squirts_max")) * int(source_def.get("sodium_per_squirt"))
			if supplied < needed:
				out.append("%s: the 나트륨 sources that come back hold %d, it needs %d" % [label, supplied, needed])
	return out


# --- Spawn choices and fixtures ---------------------------------------------------------------------

## Every spawn entry that has a spawn choice (several candidate spots).
static func choice_entries(layout: MapLayoutScript) -> Array[SpawnEntryScript]:
	var out: Array[SpawnEntryScript] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			if entry.choice_id != "" or not entry.candidates.is_empty():
				out.append(entry)
	return out


## One readable line per problem (empty = none) with what the map puts on its platforms besides enemies:
##   - a spawn choice has at least two candidates with unique ids, and EVERY candidate is a spot he can get
##     to (a table of the way through he can reach, or a floor lane he can get to), the thing fits there
##     (inside the platform, not inside a fixture, nothing solid lower than its top plus headroom), and it
##     is one he can hop over (no taller than a plain jump at the margin);
##     No spot of a choice is nearer than the layout's spout_clearance_m to a 정수기's spout;
##   - a fixture or a marker stands on a floor lane or a table he can get to, inside it.
static func scenery_problems(layout: MapLayoutScript, placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript) -> Array[String]:
	var out: Array[String] = []
	var blocked: Array[String] = unreachable(layout, placed, reach, {})
	var headroom: float = layout.headroom_m
	var reachable: Array[String] = reachable_platforms(layout, placed, blocked)
	for section: MapSectionScript in layout.sections:
		if section.external:
			continue
		for entry: SpawnEntryScript in section.spawns:
			if entry.choice_id == "" and entry.candidates.is_empty():
				continue
			var label: String = "spawn choice '%s'" % entry.choice_id
			if entry.choice_id == "" or entry.candidates.size() < 2:
				out.append("%s: needs an id and at least two candidate spots" % label)
			var seen: Array[String] = []
			var width: float = entry.choice_width_cm * reach.m_per_cm
			var height: float = entry.choice_height_cm * reach.m_per_cm
			if height > reach.max_rise("jump") + LayoutGeometryScript.EPS:
				out.append("%s: %.2f m tall is more than he can hop over (%.2f m)" % [label, height, reach.max_rise("jump")])
			for c: Resource in entry.candidates:
				var spot: String = "%s, spot '%s'" % [label, c.id]
				if c.id == "" or seen.has(c.id):
					out.append("%s: the spot id is empty or used twice" % spot)
				seen.append(c.id)
				out.append_array(_spot_problems(layout, spot, c, width, height, placed, reach, blocked, reachable, true))
				out.append_array(_spout_problems(layout, spot, c, placed))
		for fixture: Resource in section.fixtures:
			out.append_array(_spot_problems(layout, "fixture '%s'" % fixture.id, fixture,
				fixture.width_cm * reach.m_per_cm, 0.0, placed, reach, blocked, reachable, false))
		for marker: Resource in section.markers:
			out.append_array(_spot_problems(layout, "marker '%s'" % marker.id, marker, 0.0, 0.0, placed, reach, blocked, reachable, false))
	return out


## A spot of a spawn choice too near a 정수기's spout (the pour zone is kept clear of things).
static func _spout_problems(layout: MapLayoutScript, label: String, item: Resource,
		placed: Array[LayoutGeometryScript.Placed]) -> Array[String]:
	var out: Array[String] = []
	var x: float = LayoutGeometryScript.item_x(placed, item, layout)
	for section: MapSectionScript in layout.sections:
		for fixture: Resource in section.fixtures:
			if fixture.kind != "water_dispenser":
				continue
			var away: float = absf(LayoutGeometryScript.item_x(placed, fixture, layout) - x)
			if away < layout.spout_clearance_m - LayoutGeometryScript.EPS:
				out.append("%s: only %.1f m from the spout of '%s' (at least %.1f m)" % [label, away, fixture.id, layout.spout_clearance_m])
	return out


## Problems with one spot (a placed item: its platform and x; a footprint). `is_thing`: a thing he can bump into
## (a spawn choice's), as opposed to scenery; only a thing must keep clear of the fixtures.
static func _spot_problems(layout: MapLayoutScript, label: String, item: Resource, width: float, height: float,
		placed: Array[LayoutGeometryScript.Placed], reach: JumpReachScript, blocked: Array[String], reachable: Array[String], is_thing: bool) -> Array[String]:
	var out: Array[String] = []
	var platform_id: String = item.platform_id
	var host: LayoutGeometryScript.Placed = LayoutGeometryScript.find(placed, platform_id)
	if host == null:
		out.append("%s: no platform '%s'" % [label, platform_id])
		return out
	var x: float = LayoutGeometryScript.item_x(placed, item, layout)
	if is_nan(x):
		out.append("%s: nothing called '%s' to measure from" % [label, item.from_id])
		return out
	var half: float = width * 0.5
	if x - half < host.left - LayoutGeometryScript.EPS or x + half > host.right + LayoutGeometryScript.EPS:
		out.append("%s: does not fit on '%s' (%.2f..%.2f m is outside %.2f..%.2f m)" % [label, platform_id, x - half, x + half, host.left, host.right])
	# He can get there.
	if host.def.kind == "floor":
		if not reachable.has(platform_id):
			out.append("%s: the floor lane '%s' has no reachable table over it and no door leads to it, so he cannot get there" % [label, platform_id])
	elif not (host.chain and host.def.main_path) and not stove_ledge_ids(layout).has(platform_id):
		out.append("%s: '%s' is not on the way through the map" % [label, platform_id])
	elif blocked.has(platform_id):
		out.append("%s: '%s' cannot be reached" % [label, platform_id])
	if not is_thing:
		return out
	# Not inside a fixture on the same platform.
	for section: MapSectionScript in layout.sections:
		for fixture: Resource in section.fixtures:
			if fixture.platform_id == platform_id:
				var fx: float = LayoutGeometryScript.item_x(placed, fixture, layout)
				if absf(fx - x) < fixture.width_cm * reach.m_per_cm * 0.5 + half - LayoutGeometryScript.EPS:
					out.append("%s: stands inside fixture '%s'" % [label, fixture.id])
	# Nothing solid in it or low over it: it must not touch anything above its top, and a floor spot needs
	# standing room (headroom) over the top of the thing too.
	for other: LayoutGeometryScript.Placed in placed:
		if other == host or other.def.kind == "floor" or other.right <= x - half or other.left >= x + half:
			continue
		if other.top <= host.top + LayoutGeometryScript.EPS:
			continue # lower than where it stands: not in its way
		var underside: float = other.top - other.thickness
		var needs: float = height + layout.headroom_m
		if underside < host.top + needs - LayoutGeometryScript.EPS:
			out.append("%s: '%s' is too close over it (its underside is %.2f m above, it needs %.2f m)" % [label, other.def.id, underside - host.top, needs])
	return out


static func _name(entry: SpawnEntryScript) -> String:
	return "wheel '%s'" % entry.group if entry.group != "" else "wheel"


## The ids of the ledges a stove range's steam carries him to (its exit platform and its optional ones), the fryer's shelf (the skimmer's flick) and the
## manager's loft floor and desk (up from the shelf) and the parts of the boss arena's fight set (b2b-1; the arena has its own checks): not on the chain
## of platforms he hops through, but on the way all the same.
static func stove_ledge_ids(layout: MapLayoutScript) -> Array[String]:
	var out: Array[String] = []
	for section: MapSectionScript in layout.sections:
		for entry: SpawnEntryScript in section.spawns:
			var def: Resource = def_of(entry)
			if def != null and def.has_method("float_drop_cm") and def.get("right_hand") != null:
				out.append(String(def.right_hand.shelf_platform_id)) # the fryer's high shelf: the way on since 3c-iii-a2-1, reached by the flick
				continue
			if def != null and def.has_method("standable_ids") and def.has_method("arena_part_ids"):
				out.append_array(def.standable_ids())
				continue
			if def != null and def.has_method("staging_problems"):
				out.append(String(def.loft_platform_id))
				out.append(String(def.desk_platform_id))
				continue
			if def == null or not def.has_method("knobs_of"):
				continue
			out.append(def.exit_platform_id)
			out.append_array(def.optional_platform_ids)
	return out
