extends "res://tests/physics/arena_attack_base.gd"
## The shared helpers of the cheese order's real-input suites (task 3d-4; not a test itself): the arena on its debug start with --boss-teeth=N and the scheduler held, he reaches the pan's near rim (or the
## far one, through the boss) with real keys and NO teleport, and rolls into the boss; what the scene does is read from the arena's pieces. Cleanup (in arena_attack_base.gd): the room, the music and every
## sound (the voice too), the held keys, the pause, the temporary save, the autoload's state.

const BossInsideScript := preload("res://hazards/boss_inside.gd")

## The scene's parts in which he is held.
const HELD_PARTS: Array[String] = ["prep", "tilt", "lines", "return", "dump"]


func after_each() -> void:
	BossInsideScript.reset_session()
	await super()


func order() -> Node:
	var node: Node = arena()
	return node.call("order") if node != null else null


func order_part() -> String:
	var node: Node = order()
	return String(node.call("part_name")) if node != null else ""


func fight() -> Node:
	return fight_node()


func boss() -> Node:
	return arena().call("boss")


func inside_node() -> Node:
	return arena().call("inside")


func is_in() -> bool:
	var node: Node = inside_node()
	return node != null and bool(node.get("inside"))


func voice() -> AudioStreamPlayer:
	return tree.root.get_node("AudioManager").call("voice_player") as AudioStreamPlayer


func pitch() -> float:
	return float(map.get("camera_pitch_deg"))


func order_running() -> bool:
	return HELD_PARTS.has(order_part())


func part_is(name: String) -> Callable:
	return func() -> bool: return order_part() == name


## The scene has begun (the hit asked for it).
func scene_begun(max_frames: int = 90) -> bool:
	return await until(func() -> bool: return order_part() != "idle" and order_part() != "", max_frames)


## It is over as far as the fight goes (his input is back): the hand's tail or nothing is left.
func scene_over(max_frames: int = 2400) -> bool:
	return await until(func() -> bool: return order_part() == "tail" or order_part() == "done", max_frames)


## Real input: onto the pan's near (left) rim from the debug start (over the lid, the slot, the cup).
func to_near_rim() -> bool:
	if not await get_to_the_rim_strip():
		return false
	var rim: LayoutGeometryScript.Placed = wall_l()
	return await hop_onto(rim.left, rim.right, rim.top, 1.0)


## Onto the far (right) rim, through the boss (a roll in and out: it costs a tooth and clenches the mouth, which opens again).
func to_far_rim() -> bool:
	if not await get_on_lid(2.5):
		return false
	if not await get_right_of_pan():
		return false
	await until(func() -> bool: return player.get("grounded") and state() != "roll", 90)
	await frames(8)
	if not await until(func() -> bool: return not bool(fight_node().call("is_clenched")), 400):
		return false
	var rim: LayoutGeometryScript.Placed = wall_r()
	return await hop_onto(rim.left, rim.right, rim.top, -1.0)


## A roll into the mass from the rim: true when the mass has him (inside).
func roll_in(left: bool) -> bool:
	await roll_toward(1.0 if left else -1.0)
	return await until(func() -> bool: return is_in(), 60)


## A roll into the mass that is the hit which starts the scene: the scene has him out again in the same frame, so the thing to wait for is the scene.
func roll_into_the_scene(left: bool) -> bool:
	await roll_toward(1.0 if left else -1.0)
	return await scene_begun(60)


## Jump and then roll (a real mid-air roll, 3 frames apart) inside the boss.
func air_roll() -> void:
	Input.action_press("jump")
	await frames(3)
	Input.action_press("roll")
	await frames(2)
	Input.action_release("jump")
	Input.action_release("roll")


## He is out and has stopped rolling.
func settle() -> void:
	await until(func() -> bool: return player.get("grounded") and state() != "roll", 90)
	await frames(8)


## Presses everything that does anything in the fight (walk, jump, roll, flick, special, heal) for `n` frames and lets go again.
func mash(n: int) -> void:
	for action: String in ["move_right", "jump", "roll", "sauce_attack", "special", "heal", "look_down"]:
		Input.action_press(action)
	await frames(n)
	for action: String in ["move_right", "jump", "roll", "sauce_attack", "special", "heal", "look_down"]:
		Input.action_release(action)


## Where the phases of the scene started, by frame: {part: first frame}.
func watch_parts(frames_log: Dictionary) -> void:
	var name: String = order_part()
	if name != "" and not frames_log.has(name):
		frames_log[name] = Engine.get_physics_frames()
