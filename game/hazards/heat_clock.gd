extends RefCounted
## The clock of a hot place that hurts every `interval` seconds he is in it: the first tick comes at once when he steps
## in (so crossing it is never free), then one every interval while he stays. Leaving it resets the clock.

var time: float = 0.0
var inside: bool = false
## How many ticks it has dealt (tests).
var ticks: int = 0


## One physics tick: true when a tick of damage is due now.
func step(now_inside: bool, delta: float, interval: float) -> bool:
	if not now_inside:
		inside = false
		time = 0.0
		return false
	if not inside:
		inside = true
		time = 0.0
		ticks += 1
		return true
	time += delta
	if time >= maxf(interval, 0.01) - 0.0001:
		time -= maxf(interval, 0.01)
		ticks += 1
		return true
	return false


func reset() -> void:
	time = 0.0
	inside = false
	ticks = 0
