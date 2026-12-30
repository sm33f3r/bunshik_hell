extends "res://tests/physics/cheese_order_base.gd"
## The shared helpers of the cheese shell's real-input suites (task 3d-5a; not a test itself): the arena on its debug start in phase 2 with the shell in the state `--boss-shell=` asks for (and the scheduler held), he
## reaches the pan's near rim with real keys and NO teleport, and the shell's clock is read, never set: a test that needs a state WAITS for it (the cycle comes round: MELTED 10 s, HARD 6 s, the re-melt 4.5 s).
## Cleanup (in arena_attack_base.gd and cheese_order_base.gd): the room, the music and every sound, the held keys, the pause, the temporary save, the autoload's state.

const MELTED := "melted"
const HARD := "hard"
const CRACKED := "cracked"
const REMELT := "remelt"


func shell() -> Node:
	var node: Node = arena()
	return node.call("shell") if node != null else null


func shell_state() -> String:
	var node: Node = shell()
	return String(node.call("state_name")) if node != null else ""


func cycle() -> Object:
	return shell().get("cycle")


## The seconds the shell has been in the state it is in.
func state_t() -> float:
	return float(cycle().get("t"))


## Waits for the shell to be in `wanted` with at most `max_t` seconds of it gone (so there is time left to use it).
func wait_state(wanted: String, max_t: float = 99.0, max_frames: int = 3000) -> bool:
	return await until(func() -> bool: return shell_state() == wanted and state_t() <= max_t, max_frames)


## Waits for the shell to have been `wanted` for at least `min_t` seconds.
func wait_state_for(wanted: String, min_t: float, max_frames: int = 3000) -> bool:
	return await until(func() -> bool: return shell_state() == wanted and state_t() >= min_t, max_frames)


func on_the_near_rim() -> bool:
	return on_top_of("arena_pan_wall_l")


## Back on the pan's near rim (after a bounce or a toss off it): a hop from the strip, real input.
func back_on_the_rim() -> bool:
	if on_the_near_rim():
		return true
	var rim: LayoutGeometryScript.Placed = wall_l()
	return await hop_onto(rim.left, rim.right, rim.top, 1.0)


## `n` alternations of the move keys, the first toward `first_dir`, each a press of `hold` frames and a gap of `gap` frames (a steady mash is about 8 a second). Stops when he is out of the boss. Returns the frames it took.
func wiggle(n: int, first_dir: float, hold: int = 3, gap: int = 4) -> int:
	var dir: float = first_dir
	var used: int = 0
	for i: int in n:
		if not is_in():
			break
		var key: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(key)
		await frames(hold)
		Input.action_release(key)
		await frames(gap)
		used += hold + gap
		dir = -dir
	return used


## A slam on the face from the near rim: walk right, jump, roll in the air (the slam outside the boss).
func slam_the_face() -> void:
	Input.action_press("move_right")
	await frames(20)
	await tap("jump")
	await frames(10)
	await tap("roll")
	Input.action_release("move_right")
