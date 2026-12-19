extends Resource
## The manager's office loft (task 3c-iii-a2-1), as data: what the layout's loft platforms stand for, and the picture of the office: a dim,
## cluttered room (stacked invoices, binders, a calendar, a fax machine; no text anywhere), his desk with the pre-boss 찜기 on it, and
## behind a folding screen next to the desk an empty sofa (a2-7 took the two figures away). Every 2, 3 or 4 s while he is in the loft the desk
## shakes a little and a burst of translucent creamy drops spatters around him: slippery splats that fade (a2-7). Nothing here hurts him,
## nothing here is a collider and nothing is standable (the platforms are the layout's: k4_loft, the binder steps, k4_desk). Sizes are real
## centimetres (🔍); every number is 🟡.
## Data: data/loft/manager_loft.tres.

const PieceDefScript := preload("res://hazards/manager_loft_piece_def.gd")

@export_group("Places")
## The layout platforms it is built against (ids of map01_layout.tres).
@export var loft_platform_id: String = "k4_loft"
@export var desk_platform_id: String = "k4_desk"
## The passage and the hole (a2-3), ids of the layout: the low shelf over the passage, and the end wall behind the hole.
@export var shelf_platform_id: String = "k4_loft_shelf"
@export var end_platform_id: String = "k4_loft_end"
## The 간장 dish on the desk (the spawn group of the layout) that refills his sauce, so he is never without it here.
@export var dish_spawn_group: String = "loft_dish"

@export_group("Passage and hole (real cm 🔍)")
## The room under the shelf must be taller than the rat (with its ears) and than him standing, and low enough that he gets no foot over its back:
## between these two (cm over the loft floor) 🟡.
@export var clearance_min_cm: float = 9.0
@export var clearance_max_cm: float = 12.0
## The hole in the floorboards between the last board and the end wall: wide enough to fall through, not wider than this (cm) 🟡.
@export var hole_min_cm: float = 10.0
@export var hole_max_cm: float = 20.0
## The shelf's top over the loft floor must be out of a jump (taken from the rat's box tops), and this far (cm) from the loft boxes and the desk 🟡.
@export var shelf_gap_min_cm: float = 30.0
## The 찜기 on the desk (placement id): the glow is centred on it.
@export var steamer_id: String = "map01_kitchen_preboss"

@export_group("Desk shake (a2-7)")
## The pause between two shake events: one of these, picked at random each time (seeded per life) 🟡.
@export var shake_intervals_s: Array[float] = [2.0, 3.0, 4.0]
## A shake lasts this long, the desk's pieces slide this far (real cm) to each side at first and settle, about this many times a second 🟡.
@export var shake_duration_s: float = 0.45
@export var shake_amp_cm: float = 0.9
@export var shake_hz: float = 13.0

@export_group("Splatter (a2-7; real cm 🔍)")
## Where he counts as "in the loft": standing over one of these platforms (ids of the layout: the loft floor, the boxes, the binder steps, the
## desk), at most this far (m) over its top (a 찜기's lid and a jump from it, 8.5 m), and at most the tolerance (m) under it. Over the hole, in the crawl passage and below the floor: not in the loft.
@export var splat_surface_ids: Array[String] = []
@export var splat_feet_window_m: float = 9.0
@export var splat_surface_tolerance_m: float = 0.35
## A burst is this many drops, each lands within this radius of him on the surface he is on 🟡.
@export var splat_drops_min: int = 5
@export var splat_drops_max: int = 8
@export var splat_radius_cm: float = 12.0
## A splat's width (its depth is a little less) and thickness; it stays this far from the ends of its surface (the hole) and this far from
## the cup, the passage's lip and the 찜기's feet 🟡.
@export var splat_width_cm_min: float = 2.2
@export var splat_width_cm_max: float = 4.0
@export var splat_thickness_cm: float = 0.12
@export var splat_edge_margin_cm: float = 1.0
@export var splat_keepout_margin_cm: float = 1.0
## A drop falls from this height in this time before it lands 🟡.
@export var splat_drop_height_cm: float = 10.0
@export var splat_fall_s: float = 0.3
## A splat fades over this long; at most this many stand at once, the oldest one fades out over `splat_evict_fade_s` when there are more 🟡.
@export var splat_life_s: float = 8.0
@export var splat_cap: int = 24
@export var splat_evict_fade_s: float = 0.6
@export var splat_color: Color = Color(0.97, 0.94, 0.84, 0.7)
## Slippery like the K2 시금치 patch (a Ddeok on it keeps `apply_slip` on for the linger time); false = a picture only. No damage either way 🟡.
@export var splat_slippery: bool = true
@export var splat_slip_linger_s: float = 0.25
## He counts as on a splat when his x is within this much (real cm) of its edge.
@export var splat_slip_reach_cm: float = 1.0

@export_group("Glow")
## The warm glow on the back wall over the 찜기 (the steam's light). The camera sees about 5.6 m above his feet and 8 m to each side, and the
## loft's front is a wall: from the shelf (7 m under the loft floor) the glow is seen only where it reaches out LEFT of the loft's front, over the
## shelf and the filing cabinet, and down below the loft floor (glow_below_cm), long before the desk (13 m over the loft floor) is. Strength at the
## loft floor and at its peak (0..1), the peak's height over the loft floor, the whole height, the width, how far it reaches below the loft
## floor (fading to nothing) and the depth behind the lane (real cm) 🟡.
@export var glow_color: Color = Color(1.0, 0.82, 0.5, 1.0)
@export var glow_alpha_bottom: float = 0.30
@export var glow_alpha_peak: float = 0.55
@export var glow_peak_cm: float = 118.0
@export var glow_height_cm: float = 330.0
@export var glow_width_cm: float = 250.0
## Where it is centred along the loft floor (real cm from its left edge): over the 찜기.
@export var glow_x_cm: float = 60.0
@export var glow_z_cm: float = 106.0
## How far under the loft floor it reaches (real cm), so it shows over the shelf and the filing cabinet 🟡.
@export var glow_below_cm: float = 90.0

@export_group("Pieces")
@export var pieces: Array[PieceDefScript] = []


## What a piece must no longer be (a2-7 took the two people, their legs, shoes and clothes away).
const REMOVED_TAGS: Array[String] = ["head", "torso", "arm", "thigh", "shin", "foot", "shoe", "clothes"]


## The pieces tagged `tag`.
func pieces_tagged(tag: String) -> Array[PieceDefScript]:
	var out: Array[PieceDefScript] = []
	for piece: PieceDefScript in pieces:
		if piece.tag == tag:
			out.append(piece)
	return out


## The screen's extent over the loft floor: x left, x right, top, and the furthest back its folds reach (real cm); (0,0,0,0) = no screen.
func screen_box_cm() -> Rect2:
	var screens: Array[PieceDefScript] = pieces_tagged("screen")
	if screens.is_empty():
		return Rect2()
	var left: float = INF
	var right: float = -INF
	var top: float = 0.0
	var back: float = 0.0
	for panel: PieceDefScript in screens:
		left = minf(left, panel.x_range().x)
		right = maxf(right, panel.x_range().y)
		top = maxf(top, panel.y_range().y)
		back = maxf(back, panel.z_range().y)
	return Rect2(left, top, right - left, back)


## One readable line per problem of the staging and the shaking (empty = none): every piece stands behind the lane, a folding screen with at
## least three panels, a sofa, some desk pieces to shake, and a shake and a splatter that make sense.
func staging_problems() -> Array[String]:
	var out: Array[String] = []
	for piece: PieceDefScript in pieces:
		if piece.z_range().x < -0.01:
			out.append("piece '%s' reaches into the character lane (%.1f cm in front of its back edge)" % [piece.id, -piece.z_range().x])
	if pieces_tagged("screen").size() < 3:
		out.append("the folding screen needs at least three panels")
	if pieces_tagged("sofa").is_empty():
		out.append("no sofa")
	for piece: PieceDefScript in pieces:
		if piece.tag in REMOVED_TAGS:
			out.append("piece '%s' is a %s: nobody sits behind the screen any more" % [piece.id, piece.tag])
	if not pieces.any(func(piece: PieceDefScript) -> bool: return piece.shakes):
		out.append("no desk piece shakes")
	out.append_array(shake_problems())
	return out


## The pieces and the numbers of the shake and the splatter that cannot be right.
func shake_problems() -> Array[String]:
	var out: Array[String] = []
	if shake_intervals_s.is_empty():
		out.append("no shake interval")
	for gap: float in shake_intervals_s:
		if gap <= shake_duration_s:
			out.append("a shake interval of %.2f s is not longer than the shake itself (%.2f s)" % [gap, shake_duration_s])
	if shake_duration_s <= 0.0 or shake_amp_cm <= 0.0 or shake_hz <= 0.0:
		out.append("the shake needs a duration, an amplitude and a frequency")
	if splat_surface_ids.is_empty():
		out.append("no surface the splatter may land on")
	if splat_drops_min < 1 or splat_drops_max < splat_drops_min:
		out.append("the burst's drop count %d..%d is wrong" % [splat_drops_min, splat_drops_max])
	if splat_radius_cm <= 0.0 or splat_width_cm_min <= 0.0 or splat_width_cm_max < splat_width_cm_min:
		out.append("the splat's radius or width is wrong")
	if splat_life_s <= 0.0 or splat_cap < 1 or splat_fall_s <= 0.0:
		out.append("the splat's life, cap or fall time is wrong")
	return out
