extends Resource
## How the K4 fryer's oil spatters (hazards/fryer_spatter.gd), as data. Every gameplay number 🟡; sizes are real centimetres
## (times the world scale) 🔍. Data: data/fryer/fryer.tres.
##
##   EVENT    something goes into the oil (a 튀김 comes out of it, a 튀김 or he falls or is dropped into it, a basket starts
##            to sink): droplets fly out of that vat on arcs; a per-vat cooldown keeps overlapping triggers from making a storm
##   AMBIENT  each vat also pops on its own every few seconds: a small bubble, then a droplet or two
##   SPOT     a droplet that lands on a rim, on a basket in its up phase or on the floor near the fryer leaves a glowing hot spot
##            that cools and fades; anywhere else (oil, shelf, skimmer, a wall, the far floor) it just vanishes

@export_group("Event")
## Droplets per event burst.
@export var droplets_min: int = 2
@export var droplets_max: int = 4
## Seconds a droplet is in the air (a droplet that lands on the floor far under the vat takes what the fall takes).
@export var air_min_s: float = 0.4
@export var air_max_s: float = 0.8
## After a burst from a vat, that vat makes no other burst for this long.
@export var cooldown_s: float = 0.5
## A droplet aims at a spot up to this far (real cm) to either side of where the splash was.
@export var reach_cm: float = 30.0

@export_group("Ambient")
## Seconds between one pop and the next, per vat.
@export var ambient_interval_min_s: float = 3.0
@export var ambient_interval_max_s: float = 6.0
## The small bubble before a pop.
@export var bubble_s: float = 0.3
## Droplets of a pop.
@export var ambient_droplets_min: int = 1
@export var ambient_droplets_max: int = 2
## A pop keeps this far (real cm) from a vat's walls.
@export var wall_margin_cm: float = 3.0
## The ambient clock only runs while he is this close (metres) to the fryer's ends.
@export var active_range_m: float = 45.0

@export_group("Droplet")
## Fine droplets fall faster than a 튀김 (30); this keeps the fall to the floor under a vat inside the air time (m/s²).
@export var gravity_mps2: float = 60.0
## A droplet always leaves at least this fast upward (m/s), so the flight is an arc.
@export var min_up_mps: float = 1.0
## Never in the air longer than this (s); then it vanishes.
@export var max_flight_s: float = 3.0
@export var size_cm: float = 1.2
@export var color: Color = Color(1.0, 0.72, 0.18, 0.95)

@export_group("Spot")
## 🔍 across (the spot is a round patch).
@export var size_cm_across: float = 2.0
@export var life_s: float = 2.5
## The floor counts this far (real cm) to either side of the fryer's ends.
@export var floor_range_cm: float = 25.0
## Half-hearts per tick, and seconds between ticks (the K3 grate: ½ heart per second).
@export var damage_half_hearts: int = 1
@export var tick_interval_s: float = 1.0
## When a spot forms under him, the first tick waits this long so he can step off.
@export var grace_s: float = 0.5
## No more than this many live spots; the oldest fades first.
@export var max_live: int = 12
## The oldest spot over the cap fades out in this time.
@export var evict_fade_s: float = 0.3
## His feet count as on a spot within this much (real cm) of its edge sideways, and this far (metres) over or under its surface.
@export var foot_reach_cm: float = 1.5
@export var stand_band_m: float = 0.15
@export var hot_color: Color = Color(1.0, 0.55, 0.1, 0.9)
@export var cool_color: Color = Color(0.45, 0.1, 0.04, 0.0)


func droplet_size_m(m_per_cm: float) -> float:
	return size_cm * m_per_cm


func spot_radius_m(m_per_cm: float) -> float:
	return size_cm_across * 0.5 * m_per_cm


## What is wrong with the numbers (empty: nothing).
func problems() -> Array[String]:
	var out: Array[String] = []
	if droplets_min < 2 or droplets_max > 4 or droplets_min > droplets_max:
		out.append("event droplets must be 2 to 4")
	if air_min_s < 0.4 - 0.0001 or air_max_s > 0.8 + 0.0001 or air_min_s > air_max_s:
		out.append("air time must be 0.4 to 0.8 s")
	if ambient_interval_min_s < 3.0 - 0.0001 or ambient_interval_max_s > 6.0 + 0.0001 or ambient_interval_min_s > ambient_interval_max_s:
		out.append("ambient pops must come every 3 to 6 s")
	if ambient_droplets_min < 1 or ambient_droplets_max > 2 or ambient_droplets_min > ambient_droplets_max:
		out.append("an ambient pop makes 1 or 2 droplets")
	if life_s <= 0.0 or max_live < 1 or cooldown_s < 0.0 or grace_s < 0.0 or tick_interval_s <= 0.0 or gravity_mps2 <= 0.0:
		out.append("spot life, cap, cooldown, grace, tick and gravity must be positive")
	return out
