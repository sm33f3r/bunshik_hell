extends Resource
## The kitchen's boss arena in gray box (task 3c-iii-b1), as data: which layout platforms are its parts and how big each is in the real world
## (🔍 real centimetres, times the world scale: game m = real m x 17.45), the walls that shut it in, the route to the range top, the pan rim and the
## spice shelf, the burner the tin falls on, and the respawn point. No boss logic, no owner, no cutscene (b2 and 3d). Every number is 🟡 until a playtest.
## Data: data/arena/kitchen_arena.tres. The platforms themselves are in map01_layout.tres (section "kitchen_arena").

const PartDefScript := preload("res://hazards/arena_part_def.gd")

## Game metres per real metre (the world scale): his 5.5 cm length is 0.96 m.
const GAME_M_PER_REAL_M: float = 17.45
## How far a placed size may differ from its real size x the scale (a fraction): the scale is measured from his capsule, 17.45 is rounded.
const SIZE_TOLERANCE: float = 0.01

@export_group("Floor")
## The floor lane the arena is the end of, and the platform whose right end is where the arena starts (the loft: its block shuts the entry side).
@export var floor_platform_id: String = "k4_floor"
@export var entry_platform_id: String = "k4_loft"
## The arena's floor is about this long (metres 🟡), at least min_length_m and at most max_length_m.
@export var length_m: float = 45.0
@export var min_length_m: float = 43.0
@export var max_length_m: float = 47.0

@export_group("Walls (nothing in the arena can climb or jump them)")
## The tall solid parts that shut the arena in, besides the loft's block on the entry side and the kitchen's back wall (the section's end wall).
@export var wall_platform_ids: Array[String] = ["arena_range_cabinet"]

@export_group("Parts")
@export var parts: Array[PartDefScript] = []
## The low range, the pan (its floor and two rims), the burner, the spice shelf: ids of the layout.
@export var range_id: String = "arena_range"
@export var pan_floor_id: String = "arena_pan_floor"
@export var pan_rim_ids: Array[String] = ["arena_pan_rim_l", "arena_pan_rim_r"]
@export var burner_id: String = "arena_burner"
@export var shelf_id: String = "arena_spice_shelf"
## A real pan's diameter (cm 🔍): from the outside of one rim to the outside of the other.
@export var pan_diameter_cm: float = 60.0
## The temporary steps from the floor to the range top (flagged temporary_step), and the route of steps from the range top to the spice shelf.
@export var floor_step_ids: Array[String] = ["arena_step_1", "arena_step_2", "arena_step_3"]
@export var shelf_step_ids: Array[String] = ["arena_spice_step_1", "arena_spice_step_2", "arena_spice_step_3"]

@export_group("Heavy objects")
## The fixture ids: the tin on the shelf (it falls on the burner), and the lid on the floor (it blocks nothing).
@export var tin_fixture_id: String = "arena_tin"
@export var lid_fixture_id: String = "arena_lid"
## Set once, when the tin first lands on the burner; cleared with every new life.
@export var blocked_flag: String = "burner_blocked"

@export_group("Respawn")
## The session-only respawn point just inside the entry (a checkpoint with session_only), and the debug-only start.
@export var respawn_id: String = "arena_respawn"
@export var debug_start_id: String = "kitchen_arena_start"


func part(part_id: String) -> PartDefScript:
	for p: PartDefScript in parts:
		if p.id == part_id:
			return p
	return null


## Every platform id of the arena: its parts and walls (the progress check's list of what is "in the arena").
func arena_part_ids() -> Array[String]:
	var out: Array[String] = []
	for p: PartDefScript in parts:
		out.append(p.id)
	for id: String in wall_platform_ids:
		if not out.has(id):
			out.append(id)
	return out
