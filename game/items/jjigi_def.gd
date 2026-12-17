extends Resource
## One kind of 찜기 (steamer), as data. A 찜기 gives ONE full heal and ONE auto-save, once; after that
## it provides nothing (no heal, no save). Where one stands, and its unique id, are the map layout's
## business (see JjigiPlacement). All visual numbers are 🟡 (gray box).

const JjigiPartDefScript := preload("res://items/jjigi_part_def.gd")

@export var id: String = ""
## The heal and the save happen only the first time it is used.
@export var heals_once: bool = true
## Using it writes the save file.
@export var saves: bool = true
## DEBUG ONLY (the test room): may be used again and again. Map 1 never sets this.
@export var debug_unlimited: bool = false

@export_group("Body")
## The body, bottom up (see JjigiPartDef); the last one is the lid. Empty = the plain box below. Every 찜기 is
## solid and standable: he works it by pressing up while standing ON the lid.
@export var parts: Array[JjigiPartDefScript] = []
## How deep the body is (real cm); 0 = as wide as its widest part. Never deeper than the lane.
@export var depth_cm: float = 0.0
## Where he appears on respawn: this far above the lid (metres).
@export var respawn_lift_m: float = 0.4
## The use zone reaches this far above the lid (metres) and this far below its top: he must be on the lid.
@export var zone_height_m: float = 1.2
@export var zone_below_m: float = 0.12
## How far below the lid's top his feet may be and still count as standing on it (metres).
@export var feet_tolerance_m: float = 0.25
## A ledge narrower than this (real cm, each side) is not a step he can stand on.
@export var min_ledge_cm: float = 3.0
## A used 찜기's body colours are this much (0..1) of the way to `used_body_color`.
@export var used_blend: float = 0.75

@export_group("Flame (the 부르스타's)")
## The part that is a burner with a lit flame ("" = none). The flame is lit as long as the 찜기 stands, also after it is used: it is not the
## steam. Its look: blue tongues along the burner's front, `flame_height_cm` tall (real cm, 🟡).
@export var flame_part_id: String = ""
@export var flame_tongues: int = 7
@export var flame_height_cm: float = 3.0
@export var flame_color: Color = Color(0.3, 0.6, 1.0, 1)
## The fear zone: a creature that fears fire keeps off every place to stand within this half-width (real cm) either side of the 찜기's middle, from this
## far under to this far over the burner's base (real cm). 0 = no zone. 🟡
@export var fear_half_width_cm: float = 0.0
@export var fear_down_cm: float = 0.0
@export var fear_up_cm: float = 0.0

@export_group("Look")
@export var body_color: Color = Color(0.55, 0.38, 0.22, 1)
@export var used_body_color: Color = Color(0.26, 0.24, 0.23, 1)
@export var lid_color: Color = Color(0.88, 0.95, 1, 1)
@export var used_lid_color: Color = Color(0.3, 0.3, 0.32, 1)
@export var idle_glow: float = 0.3
## Glow while it is the respawn point.
@export var active_glow: float = 1.6
@export var used_glow: float = 0.0
@export var feedback_time: float = 0.7
@export_group("Steam")
@export var steam_color: Color = Color(1, 1, 1, 0.55)
@export var steam_amount: int = 14
@export var steam_lifetime_s: float = 1.6
@export var steam_rise_mps: float = 0.9
@export var steam_puff_size_m: float = 0.28
## How wide the steam rises, as a fraction of the lid's width.
@export var steam_spread_fraction: float = 0.8
## The size of the key hint's glyph (the Label3D's pixel size).
@export var prompt_pixel_size: float = 0.006
## The prompt that shows when he is in the zone. Not text: a key hint glyph (kept as it was).
@export var prompt_text: String = "[W]"


## True when using it now would give its heal and save: never used, or not a once-only kind, or the
## debug flag.
func provides(already_used: bool) -> bool:
	return debug_unlimited or not heals_once or not already_used


## The parts as built: the data's, or the plain box (1 m x 0.9 m with a 6 cm lid at the test room's 1 cm = 1 cm).
func built_parts() -> Array[JjigiPartDefScript]:
	if not parts.is_empty():
		return parts
	var body: JjigiPartDefScript = JjigiPartDefScript.new()
	body.id = "body"
	body.width_cm = 100.0
	body.height_cm = 90.0
	body.color = body_color
	var lid: JjigiPartDefScript = JjigiPartDefScript.new()
	lid.id = "lid"
	lid.width_cm = 90.0
	lid.height_cm = 6.0
	lid.is_lid = true
	return [body, lid] as Array[JjigiPartDefScript]


## The height of the top of the lid above the floor it stands on, real centimetres.
func lid_top_cm() -> float:
	var total: float = 0.0
	for part: JjigiPartDefScript in built_parts():
		total += part.height_cm
	return total


## The width of the widest part, real centimetres.
func widest_cm() -> float:
	var widest: float = 0.0
	for part: JjigiPartDefScript in built_parts():
		widest = maxf(widest, part.width_cm)
	return widest


## The lid's width, real centimetres (the last part).
func lid_width_cm() -> float:
	var all: Array[JjigiPartDefScript] = built_parts()
	return all[-1].width_cm


## The surfaces he can stand on, as (left, right, top) in real cm from the middle of the 찜기 and the floor it stands on: each
## ledge a part leaves bare under the narrower part above it (if at least `min_ledge_cm` wide), and the lid's top.
func surfaces_cm() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var all: Array[JjigiPartDefScript] = built_parts()
	var top: float = 0.0
	for i: int in all.size():
		top += all[i].height_cm
		var half: float = all[i].width_cm * 0.5
		if i == all.size() - 1:
			out.append(Vector3(-half, half, top))
			continue
		var inner: float = all[i + 1].width_cm * 0.5
		if half - inner >= min_ledge_cm:
			out.append(Vector3(-half, -inner, top))
			out.append(Vector3(inner, half, top))
	return out


## The climb, real cm: each rise from the floor to the lowest top he can stand on, then from top to top up to the lid.
func rises_cm() -> Array[float]:
	var out: Array[float] = []
	var last: float = 0.0
	for surface: Vector3 in surfaces_cm():
		if surface.z > last + 0.001:
			out.append(surface.z - last)
			last = surface.z
	return out


## Does it have a lit flame (a flame part that exists)?
func has_flame() -> bool:
	if flame_part_id == "":
		return false
	for part: JjigiPartDefScript in built_parts():
		if part.id == flame_part_id:
			return true
	return false


## The fear zone as a rectangle (x from..to, y from..to) in metres, for a 찜기 whose middle is at `center_x` on a surface at `base_y`. Empty (size 0)
## when there is no flame or no zone.
func fear_rect(center_x: float, base_y: float, m_per_cm: float) -> Rect2:
	if not has_flame() or fear_half_width_cm <= 0.0:
		return Rect2()
	return Rect2(center_x - fear_half_width_cm * m_per_cm, base_y - fear_down_cm * m_per_cm,
		2.0 * fear_half_width_cm * m_per_cm, (fear_down_cm + fear_up_cm) * m_per_cm)
