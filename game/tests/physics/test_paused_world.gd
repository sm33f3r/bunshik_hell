extends "res://tests/map1_base.gd"
## Task 3c-i-a-pause, real Map 1 scene, REAL input: while a menu pauses the game (pause menu,
## inventory), nothing the map built moves, counts down or hurts him; unpaused, it all carries on from
## where it stopped. (Teleports and switching other hazards off only set a scene up.)

## Frames for a menu to open or close and get past its own guard.
const MENU_FRAMES: int = 20
## How long each pause is held: longer than any hazard's whole cycle.
const HELD_FRAMES: int = 600
const MENUS: Array[String] = ["pause", "inventory"]
const SNAPPED_TYPES: Array[int] = [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3]


func after_each() -> void:
	Input.action_release("pause")
	await super()


## Every node the section builder has under it: where it is, its script's numbers and flags (timers,
## phases, directions) and MapFlow's out-of-reach clock.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	var todo: Array[Node] = [flow.builder]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		todo.append_array(node.get_children())
		var values: Dictionary = {}
		if node is Node3D:
			values["transform"] = (node as Node3D).global_transform
		if node.get_script() != null:
			for property: Dictionary in node.get_property_list():
				if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] in SNAPPED_TYPES:
					values[property["name"]] = node.get(property["name"])
		if node.has_meta("out_time"):
			values["out_time"] = node.get_meta("out_time")
		out[node.get_instance_id()] = values
	return out


## What differs between two snapshots, as readable lines.
func changes(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: int in a:
		var node: Node = instance_from_id(id) as Node
		var label: String = str(node.name) if node != null else str(id)
		if not b.has(id):
			out.append(label + " is gone")
			continue
		for key: String in a[id]:
			if a[id][key] != b[id].get(key):
				out.append("%s.%s %s -> %s" % [label, key, a[id][key], b[id].get(key)])
	for id: int in b:
		if not a.has(id):
			out.append("new node " + str((instance_from_id(id) as Node).name))
	return out


func open_menu(action: String) -> void:
	await tap(action)
	await frames(2)
	check(tree.paused, "the '%s' menu is open" % action)


func close_menu(action: String) -> void:
	await frames(MENU_FRAMES)
	await tap("ui_cancel")
	check(await until(func() -> bool: return not tree.paused, MENU_FRAMES), "the '%s' menu is closed" % action)


## Holds the menu open and checks that nothing built by the map changed and that he is untouched.
func check_frozen(action: String, why: String) -> void:
	await open_menu(action)
	var before: Dictionary = snapshot()
	var hearts: int = gs.hearts
	var at: Vector3 = player.global_position
	await frames(HELD_FRAMES)
	var changed: Array[String] = changes(before, snapshot())
	check(changed.is_empty(), "%s (%s): %d changes, first %s" % [why, action, changed.size(), changed.slice(0, 5)])
	check_eq(gs.hearts, hearts, "%s (%s): no damage" % [why, action])
	check_eq(player.global_position, at, "%s (%s): he does not move" % [why, action])


func hazard_nodes(file: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node in tree.get_nodes_in_group("hazards"):
		if (node.get_script() as Script).resource_path.get_file() == file:
			out.append(node as Node3D)
	return out


## Only `zone` strikes, and no enemy is about: what hurts him is that zone.
func only(zone: Node3D) -> void:
	clear_enemies()
	for node: Node in tree.get_nodes_in_group("hazards"):
		if node != zone:
			node.call("set_enabled", false)


## He stands in the zone until its warning shadow is up.
func wait_in_zone(zone: Node3D) -> bool:
	teleport(zone.global_position.x, zone.global_position.y + 0.4)
	return await until(func() -> bool: return zone.get("phase") == 1, 900)


# --- Nothing moves ------------------------------------------------------------------------------------

func test_everything_the_map_built_stands_still_in_both_menus_and_then_carries_on() -> void:
	await open_dining()
	await put_on("r_t8", 8.0) # past the 찜기 (it is solid and stands at 1.3..5.7 m)
	await frames(120)
	for action: String in MENUS:
		var running: Dictionary = snapshot()
		await frames(10)
		check(changes(running, snapshot()).size() > 100, "before the menu things are moving")
		await check_frozen(action, "mid-fight")
		var stopped: Dictionary = snapshot()
		await close_menu(action)
		var enemies: Array[Node3D] = []
		for node: Node in tree.get_nodes_in_group("enemies"):
			if flow.builder.is_ancestor_of(node) and node.get("alive"):
				enemies.append(node as Node3D)
		var far: float = 0.0
		var moved: int = 0
		for enemy: Node3D in enemies:
			var step: float = (stopped[enemy.get_instance_id()]["transform"] as Transform3D).origin.distance_to(enemy.global_position)
			far = maxf(far, step)
			if step > 0.001:
				moved += 1
		check(moved > enemies.size() / 2, "'%s' closed: they move again (%d of %d)" % [action, moved, enemies.size()])
		# A few frames of walking, not the ten seconds the menu was up.
		check(far < 3.0, "'%s' closed: no catch-up jump (furthest %.2f m)" % [action, far])


func test_a_required_thing_out_of_reach_does_not_count_towards_its_respawn_in_a_menu() -> void:
	await open_dining()
	var thing: Node3D = null
	for section_id: String in flow.enabled_sections:
		for node: Node3D in flow.builder.enemies_of(section_id):
			var entry: Resource = node.get_meta("entry", null)
			if thing == null and entry != null and entry.get("required_for_progress"):
				thing = node
	check(thing != null, "something that comes back (the 간장 bottle)")
	if thing == null:
		return
	thing.global_position.y -= 60.0
	await frames(30)
	check(float(thing.get_meta("out_time", 0.0)) > 0.2, "its clock runs")
	for action: String in MENUS:
		await check_frozen(action, "out of reach")
		await close_menu(action)


# --- Hazards: nothing hurts in a menu, and the strike comes when it was due ---------------------------

func test_a_pause_under_a_warning_shadow_only_delays_the_strike() -> void:
	await open_dining()
	await put_on("dining_1", 2.0)
	for file: String in ["giant_foot.gd", "chopsticks.gd"]:
		for action: String in MENUS:
			gs.hearts = 14
			var zone: Node3D = hazard_nodes(file)[0]
			for node: Node in tree.get_nodes_in_group("hazards"):
				node.call("set_enabled", node == zone)
			only(zone)
			check(await wait_in_zone(zone), file + ": warned: " + describe())
			await frames(10)
			var strikes: int = zone.get("strikes")
			await check_frozen(action, file + " warning")
			var left: float = zone.get("timer")
			await close_menu(action)
			# The ticks that ran unpaused since the snapshot came off the clock, and no more.
			check(zone.get("timer") > left - 0.2, "%s (%s): the warning goes on from %.2f s, now %.2f" % [file, action, left, zone.get("timer")])
			check_eq(zone.get("strikes"), strikes, file + ": it has not struck yet")
			var due: int = ceili(float(zone.get("timer")) * 60.0)
			var waited: int = 0
			while zone.get("strikes") == strikes and waited < 200:
				await tree.physics_frame
				waited += 1
			check(absi(waited - due) <= 2, "%s (%s): it strikes when due (%d ticks, expected %d)" % [file, action, waited, due])
			if file == "chopsticks.gd": # they only grab
				check(player.get("held_by") == zone, "%s (%s): unpaused, it grabs him" % [file, action])
				check_eq(gs.hearts, 14, "%s (%s): without hurting" % [file, action])
			else:
				check(gs.hearts < 14, "%s (%s): unpaused, it hurts" % [file, action])
			await until(func() -> bool: return player.get("held_by") == null and state() == "idle", 600)
			await frames(90)


func test_a_pause_with_an_item_in_the_air_holds_it_there() -> void:
	await open_dining()
	await put_on("dining_1", 2.0)
	var zone: Node3D = hazard_nodes("falling_zone.gd")[-1]
	only(zone)
	for action: String in MENUS:
		gs.hearts = 14
		teleport(zone.global_position.x, zone.global_position.y + 0.4)
		var falling := func() -> bool:
			var items: Array = zone.get("falling")
			return not items.is_empty() and items[0].call("bottom_y") > zone.global_position.y + 5.0
		check(await until(falling, 1200), "an item falls: " + describe())
		var item: Node3D = (zone.get("falling") as Array)[0]
		teleport(item.call("x"), zone.global_position.y + 0.33)
		await check_frozen(action, "an item above him")
		var height: float = item.call("bottom_y")
		var speed: float = (item.get("idef") as Resource).get("fall_speed_mps")
		await close_menu(action)
		check(is_instance_valid(item) and height - float(item.call("bottom_y")) < speed * 0.2,
			action + ": it falls on from where it stopped")
		check(await until(func() -> bool: return gs.hearts < 14, 120), action + ": unpaused, it hits him")
		await frames(120)


# --- What must keep running ---------------------------------------------------------------------------

func test_dying_respawning_and_the_rebuild_work_and_the_new_content_pauses_too() -> void:
	await open_dining() # the skip: the fade runs while the tree is paused
	check_eq(flow.phase, MapFlowScript.Phase.IDLE, "the fade finished")
	await put_on("dining_1", 2.0)
	var zone: Node3D = hazard_nodes("giant_foot.gd")[0]
	only(zone)
	var zone_id: int = zone.get_instance_id()
	gs.hearts = 1
	check(await wait_in_zone(zone), "warned: " + describe())
	check(await until(func() -> bool: return state() == "dead", 200), "the foot kills him: " + describe())
	check(await until(func() -> bool: return state() != "dead", 240), "he respawns: " + describe())
	await frames(30)
	check_eq(gs.hearts, 14, "with full hearts")
	check(instance_from_id(zone_id) == null, "the section was rebuilt")
	var fresh: Dictionary = snapshot()
	await frames(10)
	check(changes(fresh, snapshot()).size() > 100, "the rebuilt content runs")
	for action: String in MENUS:
		await check_frozen(action, "after the rebuild")
		await close_menu(action)


func test_restart_from_the_pause_menu_rebuilds_and_runs() -> void:
	await open_dining()
	await put_on("r_t8", 8.0)
	await open_menu("pause")
	await frames(MENU_FRAMES)
	await tap("ui_down")
	await frames(4)
	await tap("ui_accept")
	check(await until(func() -> bool: return not tree.paused, MENU_FRAMES), "Restart closes the menu")
	await frames(60)
	var fresh: Dictionary = snapshot()
	await frames(10)
	check(changes(fresh, snapshot()).size() > 100, "and the rebuilt content runs: " + describe())
