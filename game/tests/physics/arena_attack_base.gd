extends "res://tests/map1_base.gd"
## Base of the real-input suites of the boss arena's attacks (task 3d-2b: the 떡 spit, the egg slam, the solid lid; not a test itself). Each test opens the arena on the debug start `kitchen_arena_start` with
## the stand-in risen (no emerge) and the scheduler held passive (--boss-passive) and forcing one attack (--boss-attack=<id>); everything he does is a key, with NO teleport: he hops onto the lid, over it,
## onto the pan's near rim and, to reach the range's top right of the pan, rolls through the boss. Only then is the scheduler released (the first attack comes 2 s later). Cleanup: the room, the music and every
## sound, the held keys, the pause, the temporary save, the autoload's state.

const DebugStartScript := preload("res://systems/debug_start.gd")

const START_ID := "kitchen_arena_start"
const SEED: int = 4242
const TEMP_DIR := "user://test_arena_attacks_2b"
const TEMP_SAVE := "user://test_arena_attacks_2b/slot.json"
const ACTIONS: Array[String] = ["move_left", "move_right", "jump", "special", "look_up", "roll", "sauce_attack", "look_down"]
const LASH := "noodle_lash"
const WAVE := "boil_over"
const SPIT := "tteok_spit"
const SLAM := "egg_slam"

var saves: Node
var real_path: String = ""


func after_each() -> void:
	tree.paused = false
	for action: String in ACTIONS:
		Input.action_release(action)
	await super()
	var audio: Node = tree.root.get_node_or_null("AudioManager")
	if audio != null:
		audio.call("stop_music")
		audio.call("stop_all_sfx")
	if saves != null:
		saves.set("save_path", real_path)
		saves = null
	for file: String in ["slot.json", "slot.json.tmp", "slot.json.bak"]:
		DirAccess.remove_absolute(TEMP_DIR + "/" + file)
	DirAccess.remove_absolute(TEMP_DIR)
	if gs != null:
		gs.call("reset")


func open_map() -> void:
	room = (load(MAP_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	map = room
	player = room.get_node("Player") as CharacterBody3D
	await frames(1)
	flow = map.get("flow")


## The arena on its debug start with the stand-in risen. `attack` forces one attack, `passive` holds the scheduler (release it with `release()`), `play_emerge` plays the emerge, `teeth` the fight's start,
## `shell` the cheese shell (task 3d-5a: "off" = phase 2 has no shell, as before it existed; "melted", "hard", "cracked" start phase 2 in that state; "" = it comes with the cheese order).
func open_arena(attack: String = "", passive: bool = true, teeth: int = -1, play_emerge: bool = false, shell: String = "off") -> void:
	saves = tree.root.get_node("SaveSystem")
	real_path = saves.get("save_path")
	saves.set("save_path", TEMP_SAVE)
	DirAccess.remove_absolute(TEMP_SAVE)
	gs = tree.root.get_node("GameState")
	gs.call("reset")
	gs.set("prologue_intro_seen", true)
	await open_map()
	DebugStartScript.apply(gs, flow, START_ID)
	gs.set("game_seed", SEED)
	DebugStartScript.apply_attack_flags(gs, {"boss_passive": passive, "boss_attack": attack, "boss_shell": shell})
	if teeth >= 1:
		DebugStartScript.apply_flags(gs, {"boss_teeth": teeth})
	if play_emerge:
		DebugStartScript.apply_flags(gs, {"play_emerge": true})
	else:
		gs.set("boss_emerge_played", true)
	room.queue_free()
	await tree.process_frame
	await open_map()
	await until(func() -> bool: return flow.phase == MapFlowScript.Phase.IDLE and player.get("grounded"), 600)
	await frames(10)
	clear_enemies()


func hearts() -> int:
	return int(gs.get("hearts"))


func arena() -> Node:
	return tree.get_first_node_in_group("kitchen_arena")


func atk() -> Node:
	var node: Node = arena()
	return node.call("attacks") if node != null else null


func phase() -> String:
	var node: Node = atk()
	return String(node.call("phase_name")) if node != null else ""


func runner() -> Node:
	var node: Node = atk()
	return node.call("runner") if node != null else null


func fight_node() -> Node:
	var node: Node = arena()
	return node.call("fight") if node != null else null


func spat() -> Node:
	var node: Node = arena()
	return node.call("spat") if node != null else null


func teeth_left() -> int:
	return int(fight_node().get("teeth")) if fight_node() != null else -1


func at_phase(name: String, max_frames: int = 600) -> bool:
	return await until(func() -> bool: return phase() == name, max_frames)


func leftovers() -> int:
	var node: Node = atk()
	return node.get_child_count() if node != null else 0


func wall_l() -> LayoutGeometryScript.Placed:
	return plat("arena_pan_wall_l")


func wall_r() -> LayoutGeometryScript.Placed:
	return plat("arena_pan_wall_r")


## Lets the scheduler run (its first attack comes 2 s after this) or holds it again.
func release() -> void:
	atk().set("passive", false)


func hold() -> void:
	atk().set("passive", true)


func lid() -> Node3D:
	return arena().call("lid") as Node3D


## The lid's span and top: (left, right, top).
func lid_span() -> Vector3:
	var node: Node3D = lid()
	var size: Vector3 = node.get("size_m")
	return Vector3(node.global_position.x - size.x * 0.5, node.global_position.x + size.x * 0.5, node.global_position.y + size.y)


func roll_toward(dir: float) -> void:
	var key: String = "move_right" if dir > 0.0 else "move_left"
	Input.action_press(key)
	await tap("roll")
	Input.action_release(key)


## Real input: walks until x is within `dx` of `to`, then lets go.
func walk_to(to: float, dx: float = 0.25, max_frames: int = 1500) -> bool:
	var ok: bool = false
	for i: int in max_frames:
		var d: float = to - player.global_position.x
		if absf(d) <= dx:
			ok = true
			break
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_press("move_right" if d > 0.0 else "move_left")
		await tree.physics_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	await frames(8)
	return ok


## Real input: walks toward `dir` and hops (jump held 26 frames, a full one) when the near edge of the span is within 1.2 m ahead, and lets go of the walk key once over it so he lands on it.
## True when he stands on the span (feet on `top`).
func hop_onto(left: float, right: float, top: float, dir: float, max_frames: int = 900) -> bool:
	var walk: String = "move_right" if dir > 0.0 else "move_left"
	Input.action_press(walk)
	var since: int = -100
	var arrived: bool = false
	for i: int in max_frames:
		await tree.physics_frame
		var x: float = player.global_position.x
		if player.get("grounded") and x >= left and x <= right and absf(feet_y() - top) < 0.15:
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		var ahead: float = (left - x) if dir > 0.0 else (x - right)
		if player.get("grounded"):
			Input.action_press(walk)
			if i - since > 27 and ahead < 1.2 and ahead > -0.3 and top > feet_y() + 0.3:
				Input.action_press("jump")
				since = i
		elif ((x - left) if dir > 0.0 else (right - x)) > 0.5:
			Input.action_release(walk) # over it: stop pushing, so he lands on it
	Input.action_release("jump")
	Input.action_release(walk)
	await frames(6)
	return arrived


## From the debug start: hops onto the lid from its left side and walks to `x_from_right` metres left of its right edge.
func get_on_lid(x_from_right: float) -> bool:
	var s: Vector3 = lid_span()
	if not await hop_onto(s.x, s.y, s.z, 1.0):
		return false
	return await walk_to(s.y - x_from_right)


## ... and on to the counter right of the lid (a walk off its right edge), `gap` metres from the edge. The water cup (task 3d-3a) stands 1.16 m beyond the lid's edge: with it there he stands in the slot
## between them (at most `gap` from the edge, and no farther than the cup lets him).
func get_off_lid_right(gap: float) -> bool:
	var s: Vector3 = lid_span()
	var cup: Vector3 = cup_span()
	if cup.x != INF:
		gap = minf(gap, (cup.x - s.y) * 0.5)
	var ok: bool = await walk_to(s.y + gap)
	await until(func() -> bool: return player.get("grounded"), 60) # (down off the lid's edge)
	await frames(6)
	return ok


## The water cup's span and top as (left, right, top), or INF in x when there is none standing (a tipped cup lies flat and is not in his way).
func cup_span() -> Vector3:
	var node: Node = arena()
	var cup: Node = node.call("water_cup") if node != null else null
	if cup == null or not bool(cup.call("is_solid")):
		return Vector3(INF, INF, INF)
	var span: Vector2 = cup.call("span")
	var size: Vector2 = cup.call("cup_size")
	return Vector3(span.x, span.y, float(cup.call("top")) + size.y)


## From the slot between the lid and the cup (`dir` 1) or from the strip between the cup and the pan (`dir` -1): a hop up and over the cup (a plain jump with the walk key held, as a player does it: the
## cup is only 1.31 m wide, so he lands beside it, or on the lid or the cup) and then to the middle of the slot (the way back) or the strip (the way on).
func over_the_cup(dir: float) -> bool:
	var c: Vector3 = cup_span()
	if c.x == INF:
		return true
	var walk: String = "move_right" if dir > 0.0 else "move_left"
	var s: Vector3 = lid_span()
	var floor_y: float = plat("arena_counter").top
	var since: int = -100
	var arrived: bool = false
	Input.action_press(walk)
	for i: int in 400:
		await tree.physics_frame
		var x: float = player.global_position.x
		var past: bool = (x > c.y + 0.35) if dir > 0.0 else (x < c.x - 0.35)
		if player.get("grounded") and past and (absf(feet_y() - floor_y) < 0.2 or (dir < 0.0 and absf(feet_y() - s.z) < 0.2)):
			arrived = true
			break
		if i - since == 26:
			Input.action_release("jump")
		if player.get("grounded") and i - since > 27 and not past:
			var ahead: float = (c.x - x) if dir > 0.0 else (x - c.y)
			if ahead < 1.2 and ahead > -0.3:
				Input.action_press("jump")
				since = i
	Input.action_release("jump")
	Input.action_release(walk)
	if not arrived:
		return false
	if dir > 0.0:
		return await walk_to(c.y + (wall_l().left - c.y) * 0.5, 0.3)
	return await get_off_lid_right(0.55) # (from the lid he walks off its edge into the slot; already in the slot, nothing to do)

## From the debug start: onto the lid, off its right edge into the slot, over the cup and into the strip between it and the pan's near rim (the way to the rim).
func get_to_the_rim_strip() -> bool:
	if not await get_on_lid(2.5):
		return false
	if not await get_off_lid_right(0.55):
		return false
	return await over_the_cup(1.0)


## From the lid: over the pan's near rim and through the boss (a roll in, a roll out to the right): he ends on the range's top right of the pan. Real input all the way.
func get_right_of_pan() -> bool:
	if not await get_off_lid_right(1.2):
		return false
	if not await over_the_cup(1.0):
		return false
	var rim: LayoutGeometryScript.Placed = wall_l()
	if not await hop_onto(rim.left, rim.right, rim.top, 1.0):
		return false
	await roll_toward(1.0)
	var inside: Node = arena().call("inside")
	if not await until(func() -> bool: return bool(inside.get("inside")), 60):
		return false
	await frames(10)
	Input.action_press("move_right")
	await tap("roll")
	if not await until(func() -> bool: return not bool(inside.get("inside")), 40):
		Input.action_release("move_right")
		return false
	Input.action_release("move_right")
	await until(func() -> bool: return player.get("grounded") and state() != "roll", 90)
	await frames(10)
	return player.global_position.x > wall_r().right


## He is hit to death where he stands: the new life starts (a set-up of the hearts only).
func kill_him() -> void:
	gs.call("take_damage", 14)
	check(await until(func() -> bool: return state() == "dead", 90), "he died")
	check(await until(func() -> bool: return state() != "dead" and hearts() > 0, 400), "and came back")
	await frames(30)
