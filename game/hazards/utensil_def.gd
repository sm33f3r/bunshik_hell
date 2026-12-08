extends Resource
## One utensil hanging from the K3 rail (hazards/utensil.gd), as data. Real centimetres 🔍 (a 국자 is about 33 cm long with a 10 cm
## bowl, a 뒤집개 about 35 cm with a 9.5 cm blade, a 뜰채 with a 12 cm basket, 집게 about 30 cm); every number 🟡.

## "ladle" (국자), "flipper" (뒤집개), "strainer" (뜰채), "tongs" (집게).
@export var id: String = ""
@export_enum("ladle", "flipper", "strainer", "tongs") var kind: String = "ladle"
## Where its hook is on the rail, real cm from the range's left end.
@export var hook_x_cm: float = 218.0
## From the hook down to the surface he stands on (a bowl's floor, the blade, the basket's rim, the lower jaw).
@export var drop_cm: float = 29.0
## How wide that surface is.
@export var width_cm: float = 10.0
## The thickness of what he stands on.
@export var thickness_cm: float = 1.0
@export var color: Color = Color(0.75, 0.77, 0.8)

@export_group("Swing (ladle, flipper)")
@export var swing: bool = false
## The swing never goes past this angle.
@export var max_angle_deg: float = 32.0
## Pendulum gravity (m/s^2) and damping (1/s): the swing dies down on its own.
@export var swing_gravity: float = 20.0
@export var damping: float = 0.12
## On landing, his sideways speed becomes this much angular speed per m/s (rad/s per m/s, over the length); at least `min_kick`.
@export var land_kick_gain: float = 0.9
@export var min_kick: float = 0.5
## Walking on it pushes the swing by this (m/s^2 at the surface).
@export var push_accel_mps2: float = 5.0
## The bowl's rim (a ladle): the rim walls are this tall and this thick.
@export var rim_height_cm: float = 3.0
@export var rim_thickness_cm: float = 1.2

@export_group("Loose hook")
## A loose hook lets go this long after he starts standing on it; the last `loose_warn_s` it shakes.
@export var loose: bool = false
@export var loose_after_s: float = 1.5
@export var loose_warn_s: float = 0.5
## It falls at this gravity (m/s^2) and lands on whatever is below.
@export var fall_gravity: float = 30.0

@export_group("Strainer net")
## The basket is this deep (cm; its bottom must stay a body's height and more over the hood: he walks under it); inside it he sinks no faster than this (m/s) and has to jump out. No damage.
@export var net_depth_cm: float = 3.0
@export var sink_speed_mps: float = 0.9

@export_group("Tongs")
## Open for this long, the telegraph (the jaw closes slowly, red), shut this long when empty-handed.
@export var open_s: float = 3.0
@export var telegraph_s: float = 0.9
@export var closed_s: float = 1.0
## The jaws catch him when he is this high above the lower jaw or less (cm) and within the jaw's width.
@export var grab_height_cm: float = 8.0
## Held: wiggle left and right this many times to get free, or it lets go after `hold_max_s`.
@export var wiggle_required: int = 4
@export var hold_max_s: float = 4.0
## After letting go it stays open at least this long.
@export var rearm_s: float = 2.0
## The clock only runs while he is within this many metres (sideways): the section is built long before he gets here.
@export var activate_range_m: float = 18.0
