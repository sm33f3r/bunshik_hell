extends Resource
## The kitchen's boss arena in gray box (tasks 3c-iii-b1 and b2a), as data: an empty floor of its own section ("kitchen_boss_arena"), shut in by real objects (a tall
## cabinet on each side) and the kitchen's back wall, reached only by the manager's throw (ManagerThrowDef): there is no walking route in or out. The real size of every
## part is 🔍 real centimetres times the world scale (game m = real m x 17.45); every other number is 🟡 until a playtest.
## Data: data/arena/kitchen_arena.tres. The platforms themselves are in map01_layout.tres. The tin, the lid and the flag burner_blocked are kept for the fight (3c-iii-b2b):
## nothing of the arena holds a tin or a lid yet.

const PartDefScript := preload("res://hazards/arena_part_def.gd")

## Game metres per real metre (the world scale): his 5.5 cm length is 0.96 m.
const GAME_M_PER_REAL_M: float = 17.45
## How far a placed size may differ from its real size x the scale (a fraction): the scale is measured from his capsule, 17.45 is rounded.
const SIZE_TOLERANCE: float = 0.01

@export_group("Floor")
## The arena's own floor lane (a sealed room: no way in or out on foot). About `length_m` long, at least min_length_m and at most max_length_m.
@export var floor_platform_id: String = "boss_floor"
@export var length_m: float = 45.0
@export var min_length_m: float = 43.0
@export var max_length_m: float = 47.0

@export_group("The catching area")
## The floor under the loft rat's hole and the loft above it: the catching area. Nothing in it leads to the arena except the throw.
@export var catch_floor_platform_id: String = "k4_floor"
@export var loft_platform_id: String = "k4_loft"

@export_group("Walls (nothing in the arena can climb or jump them)")
## The tall solid objects that shut the arena in on both sides (the kitchen's back wall is the section's end wall behind the right one).
@export var wall_platform_ids: Array[String] = ["boss_cabinet_left", "boss_cabinet_right"]

@export_group("Parts")
@export var parts: Array[PartDefScript] = []

@export_group("Kept for the fight (b2b)")
## The fixture ids of a tin and a lid, and the flag the tin sets (the flag and the data files stay; the arena holds neither now).
@export var tin_fixture_id: String = "arena_tin"
@export var lid_fixture_id: String = "arena_lid"
@export var blocked_flag: String = "burner_blocked"

@export_group("Respawn")
## The session-only respawn point where he lands (a checkpoint with session_only), and the debug-only start (which skips the catch and throw).
@export var respawn_id: String = "arena_respawn"
@export var debug_start_id: String = "kitchen_arena_start"


func part(part_id: String) -> PartDefScript:
	for p: PartDefScript in parts:
		if p.id == part_id:
			return p
	return null


## Every platform id of the arena: its floor, parts and walls (the progress check's list of what is "in the arena").
func arena_part_ids() -> Array[String]:
	var out: Array[String] = [floor_platform_id]
	for p: PartDefScript in parts:
		if not out.has(p.id):
			out.append(p.id)
	for id: String in wall_platform_ids:
		if not out.has(id):
			out.append(id)
	return out
