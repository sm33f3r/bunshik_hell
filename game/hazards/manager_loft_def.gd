extends Resource
## The manager's office loft (task 3c-iii-a2-1), as data: what the layout's loft platforms stand for, and the picture of the office: a dim,
## cluttered room (stacked invoices, binders, a calendar, a fax machine; no text anywhere), his desk with the pre-boss 찜기 on it, and
## behind a folding screen next to the desk a sofa with two adults (the manager and an employee), of whom only their legs and feet
## show. The people and the sofa rock slowly. Purely a picture: nothing hurts him, nothing here is a collider and nothing is
## standable (the platforms are the layout's: k4_loft, the binder steps, k4_desk). Sizes are real centimetres (🔍); every number is 🟡.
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

@export_group("Rocking")
## One full back-and-forth takes this long (slow) 🟡.
@export var rock_period_s: float = 3.2
## The sofa and the two on it slide this far to each side (real cm) and rise this much at the ends of the swing 🟡.
@export var rock_amp_cm: float = 2.2
@export var rock_bob_cm: float = 0.5
## Their legs swing this much behind the sofa (seconds) 🟡.
@export var leg_lag_s: float = 0.25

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


## The loft floor's x of the 찜기's middle is the layout's business; the pieces tagged `tag` (and owned by `who`, "" = any).
func pieces_tagged(tag: String, who: String = "") -> Array[PieceDefScript]:
	var out: Array[PieceDefScript] = []
	for piece: PieceDefScript in pieces:
		if piece.tag == tag and (who == "" or piece.owner == who):
			out.append(piece)
	return out


## The rocking's phase (-1..1) at `t` seconds: slow and rhythmic.
func rock_phase(t: float, lag_s: float = 0.0) -> float:
	return sin(TAU * (t - lag_s) / maxf(rock_period_s, 0.05))


## How far the sofa and the two on it have slid at `t` (real cm), and how high they are raised (real cm: most at the ends of the swing).
func rock_x_cm(t: float) -> float:
	return rock_amp_cm * rock_phase(t)


func rock_y_cm(t: float) -> float:
	return rock_bob_cm * absf(rock_phase(t))


## What the people behind the screen are allowed to show.
const LEG_TAGS: Array[String] = ["thigh", "shin", "foot"]
const BODY_TAGS: Array[String] = ["head", "torso", "arm"]
## A hidden body part stays this far (real cm) inside the screen's ends.
const HIDDEN_MARGIN_CM: float = 1.0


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


## One readable line per problem of the staging (empty = none): every piece stands behind the lane, a folding screen with at least
## three panels, a sofa, and two adults (the manager and an employee) of whom whole bodies exist (a head, a torso, arms and two legs of thigh,
## shin and foot each) hidden behind the screen: the body parts inside its ends and under its top and further back than its folds;
## only their legs reach past its right end (and show there: the shin and the foot), shoes and clothes lie on the floor, everything of
## theirs rocks, their legs swing, the rocking is slow and has an amplitude.
func staging_problems() -> Array[String]:
	var out: Array[String] = []
	for piece: PieceDefScript in pieces:
		if piece.z_range().x < -0.01:
			out.append("piece '%s' reaches into the character lane (%.1f cm in front of its back edge)" % [piece.id, -piece.z_range().x])
	var screen: Rect2 = screen_box_cm()
	if pieces_tagged("screen").size() < 3:
		out.append("the folding screen needs at least three panels")
	if pieces_tagged("sofa").is_empty():
		out.append("no sofa")
	if pieces_tagged("shoe").size() < 4:
		out.append("the shoes: two pairs kicked off on the floor are needed")
	if pieces_tagged("clothes").size() < 2:
		out.append("no clothes dropped on the floor")
	if rock_period_s < 1.0 or rock_amp_cm <= 0.0:
		out.append("the rocking is not slow and rhythmic (period %.2f s, amplitude %.2f cm)" % [rock_period_s, rock_amp_cm])
	for sofa: PieceDefScript in pieces_tagged("sofa"):
		if not sofa.rocks:
			out.append("the sofa piece '%s' does not rock" % sofa.id)
	for who: String in ["manager", "employee"]:
		for tag: String in ["head", "torso", "arm"]:
			if pieces_tagged(tag, who).is_empty():
				out.append("%s: no %s (a whole body is hidden behind the screen)" % [who, tag])
		for tag: String in LEG_TAGS:
			if pieces_tagged(tag, who).size() < 2:
				out.append("%s: needs two of '%s' (a pair of legs)" % [who, tag])
		var shown_shin: bool = false
		var shown_foot: bool = false
		for piece: PieceDefScript in pieces:
			if piece.owner != who or piece.tag in ["shoe", "clothes"]:
				continue
			if not piece.rocks:
				out.append("%s: '%s' does not rock" % [who, piece.id])
			if piece.tag in BODY_TAGS:
				if screen.size.x <= 0.0 or piece.x_range().x < screen.position.x + HIDDEN_MARGIN_CM or piece.x_range().y > screen.position.x + screen.size.x - HIDDEN_MARGIN_CM:
					out.append("%s: '%s' is not hidden by the screen (x %.0f..%.0f cm, the screen %.0f..%.0f)" % [who, piece.id, piece.x_range().x, piece.x_range().y, screen.position.x, screen.position.x + screen.size.x])
				if piece.y_range().y > screen.position.y:
					out.append("%s: '%s' is taller than the screen" % [who, piece.id])
				if piece.z_range().x < screen.size.y:
					out.append("%s: '%s' is not behind the screen (%.0f cm back, the screen's folds reach %.0f)" % [who, piece.id, piece.z_range().x, screen.size.y])
			elif piece.tag in LEG_TAGS:
				if absf(piece.swing_deg) < 0.01:
					out.append("%s: the leg piece '%s' does not swing" % [who, piece.id])
				if piece.tag == "shin" and piece.x_range().y > screen.position.x + screen.size.x + 1.0:
					shown_shin = true
				if piece.tag == "foot" and piece.x_range().y > screen.position.x + screen.size.x + 1.0:
					shown_foot = true
			else:
				out.append("%s: '%s' is a %s: only legs and feet of a person may be seen" % [who, piece.id, piece.tag])
		if not shown_shin or not shown_foot:
			out.append("%s: no shin and foot sticks out past the screen's right end" % who)
	# Nothing of a person but legs and feet shows past the screen's ends (the sofa and the room are behind the folds too).
	for piece: PieceDefScript in pieces:
		if piece.owner != "" and piece.tag in BODY_TAGS and screen.size.x > 0.0 and piece.x_range().y > screen.position.x + screen.size.x:
			out.append("'%s' (a body part) sticks out past the screen" % piece.id)
	return out
