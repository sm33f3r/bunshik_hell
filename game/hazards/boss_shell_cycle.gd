extends RefCounted
## The cheese shell's states and their clock (task 3d-5a; data: BossShellDef). No scene: BossShell drives it with the physics step and shows it, and the fast tests run it alone.
## FORMING -> MELTED -> HARD -> (CRACKED) -> REMELT -> MELTED ... See BossShellDef for the rules. Time only runs through `step`, which the caller calls in physics ticks, so it holds with the game.
## `frozen` (the lid's stun) stops every timer, but a tin landing on the spare burner (`blocked`) still cancels a re-melt in progress.

signal changed(from_state: int, to_state: int)
signal remelt_phase_changed(phase: int)
## The re-melt ran to its end (the caller grows the teeth back) or was cancelled (nothing is healed).
signal remelt_finished
signal remelt_cancelled

enum State { OFF, FORMING, MELTED, HARD, CRACKED, REMELT }
enum Remelt { LEAN, REACH, HOLD, RETURN }

const DefScript := preload("res://hazards/boss_shell_def.gd")

var def: DefScript
var state: State = State.OFF
## The seconds this state has run (a state that waits for the tin does not count while it waits).
var t: float = 0.0
var remelt_phase: Remelt = Remelt.LEAN
var remelt_t: float = 0.0
## The state the re-melt started from (it goes back to it when cancelled).
var from_state: State = State.OFF
## The tin has landed on the spare burner: no re-melt ever again.
var blocked: bool = false
## Task 3d-5b (--boss-attack=<cheese attack>, debug): MELTED never times out into HARD.
var hold_melted: bool = false
## What has happened (tests): re-melts that ran to the end, re-melts cancelled, cracks.
var remelts_done: int = 0
var remelts_cancelled: int = 0
var cracks: int = 0
## The states it has been in, in order (tests).
var history: Array[int] = []


func _init(shell_def: DefScript = null) -> void:
	def = shell_def


func state_name() -> String:
	return String(State.keys()[state]).to_lower()


func is_active() -> bool:
	return state != State.OFF


## The shell exists from here (the order is over). "forming" waits for the cheese to finish melting; the others are debug starts.
func start(initial: State) -> void:
	_enter(initial)


## Back to nothing (a defeat).
func clear() -> void:
	if state != State.OFF:
		_enter(State.OFF)


func _enter(next: State) -> void:
	var prev: State = state
	state = next
	t = 0.0
	history.append(int(next))
	changed.emit(int(prev), int(next))


## True while he can be inside with both exits sealed (MELTED, HARD).
func is_sealed() -> bool:
	return state == State.MELTED or state == State.HARD


func is_remelting() -> bool:
	return state == State.REMELT


## Is the clock waiting for the tin's answer (a HARD that lasts until it is cracked, a CRACKED that lasts for good)?
func is_held_by_tin() -> bool:
	return blocked and (state == State.HARD or state == State.CRACKED)


# --- Time ---------------------------------------------------------------------------------------------------------

## One physics tick. `formed`: the cheese has melted all the way. `frozen`: the lid's stun.
func step(delta: float, burner_blocked: bool, frozen: bool, formed: bool) -> void:
	if burner_blocked:
		blocked = true
	if state == State.REMELT and blocked:
		_cancel_remelt()
		return
	if frozen or def == null:
		return
	match state:
		State.FORMING:
			if formed:
				_enter(State.MELTED)
		State.MELTED:
			if hold_melted:
				return
			t += delta
			if t >= def.melted_s:
				_enter(State.HARD)
		State.HARD:
			if blocked:
				return
			t += delta
			if t >= def.hard_s:
				_begin_remelt()
		State.CRACKED:
			if blocked:
				return
			t += delta
			if t >= def.cracked_s:
				_begin_remelt()
		State.REMELT:
			_step_remelt(delta)


func _begin_remelt() -> void:
	from_state = state
	_enter(State.REMELT)
	remelt_phase = Remelt.LEAN
	remelt_t = 0.0
	remelt_phase_changed.emit(int(remelt_phase))


func _remelt_length(phase: Remelt) -> float:
	match phase:
		Remelt.LEAN:
			return def.telegraph_s
		Remelt.REACH:
			return def.reach_s
		Remelt.HOLD:
			return def.hold_s
	return def.return_s


func _step_remelt(delta: float) -> void:
	remelt_t += delta
	while remelt_t >= _remelt_length(remelt_phase):
		remelt_t -= _remelt_length(remelt_phase)
		if remelt_phase == Remelt.RETURN:
			remelts_done += 1
			_enter(State.MELTED)
			remelt_finished.emit()
			return
		remelt_phase = (int(remelt_phase) + 1) as Remelt
		remelt_phase_changed.emit(int(remelt_phase))


## The tin landed: it goes back to what it was (a HARD that lasts until it is cracked, a CRACKED for good), nothing is healed.
func _cancel_remelt() -> void:
	remelts_cancelled += 1
	var back: State = from_state
	_enter(back)
	remelt_cancelled.emit()


# --- What happens to it -------------------------------------------------------------------------------------------

## A hit on the mouth from `source` ("roll_in", "slam", "spit", "air_roll", "lid"): "pass" = it goes on as in phase 1, "stretch" = the cheese stretches (MELTED: nothing is lost), "crack" = it cracked
## (HARD: nothing is lost), "none" = nothing lands (the re-melt).
func hit(source: String) -> String:
	match state:
		State.MELTED:
			return "stretch"
		State.HARD:
			if def != null and def.crack_sources.has(source):
				_crack()
				return "crack"
			return "stretch"
		State.REMELT:
			return "none"
	return "pass"


## A roll into the mouth from a rim (before he is let in): "enter" = he goes in (FORMING, MELTED, CRACKED), "bounce" = he is thrown back to the rim (a HARD shell is cracked by it; the re-melt only bounces him).
func roll_into() -> String:
	if state == State.HARD:
		if def != null and def.crack_sources.has("roll"):
			_crack()
		return "bounce"
	if state == State.REMELT:
		return "bounce"
	return "enter"


func _crack() -> void:
	cracks += 1
	_enter(State.CRACKED)


## Water from the cup: a MELTED shell turns HARD at once.
func water() -> bool:
	if state != State.MELTED:
		return false
	_enter(State.HARD)
	return true


## The lid lands on the mass: a HARD shell cracks.
func lid_landed() -> bool:
	if state == State.HARD and def != null and def.crack_sources.has("lid"):
		_crack()
		return true
	return false
