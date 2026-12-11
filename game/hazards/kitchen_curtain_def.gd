extends Resource
## The K4 curtain doorway (hazards/kitchen_curtain.gd), as data: a human-size kitchen doorway in the wall between the stove
## line and the fryer room, with cloth strips hanging from its top. He walks through with no button: the strips never
## block him or an enemy (they are no collider); they sway where a body pushes through and settle behind it. An occluder
## in front of the fryer room hides it until he is partway through the curtain, then fades out.
## Sizes are real centimetres 🔍; every gameplay number 🟡. Data: data/fryer/kitchen_curtain.tres.

@export_group("Doorway")
## The opening (across the depth of the room, z) and its height; the wall's thickness (x) 🔍.
@export var width_cm: float = 90.0
@export var height_cm: float = 200.0
@export var wall_cm: float = 12.0
## The wall above the doorway runs up this high over the floor (the room's ceiling) 🔍.
@export var ceiling_cm: float = 270.0
@export var wall_color: Color = Color(0.25, 0.26, 0.28)
@export var frame_color: Color = Color(0.42, 0.32, 0.22)

@export_group("Strips")
## Strips side by side across the opening, each this long from the lintel down, with this much space between them 🔍.
@export var strip_count: int = 6
@export var strip_length_cm: float = 197.0
@export var strip_gap_cm: float = 1.0
@export var strip_thickness_cm: float = 1.0
@export var strip_colors: Array[Color] = [Color(0.18, 0.3, 0.55), Color(0.85, 0.85, 0.8)]
## The sway: a body pushing through swings the strips by its speed (rad/s² per m/s); they swing back like a long pendulum
## (stiffness ~ gravity / length) and settle 🟡. A small angle is a big swing at the bottom of a 2 m strip.
@export var push: float = 0.35
@export var stiffness: float = 1.5
@export var damping: float = 1.2
@export var max_angle_deg: float = 25.0

@export_group("Reveal")
## The fryer room is revealed when he gets this far past the middle of the doorway (real cm; 0 = halfway through) 🟡.
@export var reveal_at_cm: float = 0.0
## ... fading out over this long 🟡.
@export var fade_s: float = 0.6
## The room the occluder hides: from the doorway's far side to this platform's right end, plus this much.
@export var room_platform_id: String = "k4_floor"
@export var occluder_extra_m: float = 3.0
@export var occluder_color: Color = Color(0.07, 0.065, 0.06)
