extends Resource
## The kitchen's boss arena in gray box (tasks 3c-iii-b1, b2a and b2b-1), as data: a floor of its own section ("kitchen_boss_arena"), shut in by real objects (a tall
## cabinet on each side) and the kitchen's back wall, reached only by the manager's throw (ManagerThrowDef): there is no walking route in or out. On the floor stand the
## fight set: a stainless counter and a gas range side by side at a real height of 85 cm 🔍 (about 14.8 m) that SPAN THE ARENA FROM WALL TO WALL (b2b-3: no floor steps and nothing
## reachable below their top: their top is the arena's floor), a pan on the range's first burner, a spare burner under a spice shelf, a lid (the pan's cover until the boss emerges) and a tin. The real size of every part is 🔍 real centimetres times the world scale (game m = real m x 17.45);
## every other number is 🟡 until a playtest.
## Data: data/arena/kitchen_arena.tres. The platforms themselves are in map01_layout.tres. The fight itself (the boss, its attacks) is 3d: the slots it will use are
## empty markers named `env_attack_slot_*` in the layout.

const PartDefScript := preload("res://hazards/arena_part_def.gd")
const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const WaterCupDefScript := preload("res://hazards/boss_water_cup_def.gd")
const LidStunDefScript := preload("res://hazards/boss_lid_def.gd")
const SoyDripDefScript := preload("res://hazards/soy_drip_def.gd")
const BackdropDefScript := preload("res://hazards/kitchen_backdrop_def.gd")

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

@export_group("The fight level")
## The counter (where he lands) and the gas range (the stove) beside it, the two burners (raised grates), the pan on the
## first one (its two walls and its base), the spice shelf over the spare burner (the room under it is shut: the steps are solid and the slit above the last one is lower than a body)
## and the temporary steps up to the shelf's top.
@export var counter_platform_id: String = "arena_counter"
@export var stove_platform_id: String = "arena_stove"
@export var burner_pan_id: String = "arena_burner_pan"
@export var burner_spare_id: String = "arena_burner_spare"
@export var pan_wall_left_id: String = "arena_pan_wall_l"
@export var pan_base_id: String = "arena_pan_base"
@export var pan_wall_right_id: String = "arena_pan_wall_r"
@export var shelf_platform_id: String = "arena_shelf"
@export var shelf_step_ids: Array[String] = []
## The real height of the counter and the range's top over the floor (cm 🔍), and the pan's real width and wall height (cm 🔍).
@export var counter_height_cm: float = 85.0
@export var pan_width_cm: float = 60.0
@export var pan_wall_cm: float = 8.0
## Together the counter and the range are about this long (cm 🟡): the whole floor, wall to wall (the cabinet to the refrigerator); they may differ by `run_tolerance_cm`.
@export var run_length_cm: float = 269.0
@export var run_tolerance_cm: float = 6.0
## The shelf's top is about this far over the range top (cm 🔍) and may differ by `shelf_tolerance_cm`.
@export var shelf_height_cm: float = 35.0
@export var shelf_tolerance_cm: float = 3.0
## Open, flat running room beside the pan (m 🟡): at least this much of the level (left: the counter and the range up to the pan; right: the range's top from the pan to
## the first step of the shelf's route) with nothing standing on it, on each side of the pan.
@export var pan_room_m: float = 3.0

@export_group("Empty slots for the fight's attacks (3d)")
## Markers of the layout named `<slot_prefix>...`: between `slot_min` and `slot_max` of them, holding nothing.
@export var slot_prefix: String = "env_attack_slot_"
@export var slot_min: int = 4
@export var slot_max: int = 6

@export_group("The tin, the lid and the flag")
## The fixture ids of a tin and a lid, and the flag the tin sets (the tin pushed off the shelf falls on the spare burner).
@export var tin_fixture_id: String = "arena_tin"
@export var lid_fixture_id: String = "arena_lid"
@export var blocked_flag: String = "burner_blocked"

@export_group("The lid on the boss (task 3c-iii-b2b-3)")
## Until the emerge the lid is the pan's cover: it rests on the tops of these two platforms (the pan's walls), centred between them, solid and not yet a pushable object. The mass
## pushes it up in the emerge and it slides off to its AFTER-EMERGE spot, which is the lid fixture's own place in the layout (this platform, this far from its left end, metres 🟡);
## it starts there whenever the emerge has already played or is skipped (a debug start), and a death puts it there. The layout check keeps the two in step.
@export var lid_on_pan_ids: Array[String] = ["arena_pan_wall_l", "arena_pan_wall_r"]
@export var lid_after_platform_id: String = "arena_counter"
@export var lid_after_along_m: float = 10.4

@export_group("The boss's stand-in (task 3c-iii-b2b-2)")
## The gray-box boss that rises out of the pan after the throw, the defeated placeholder and the two placeholder cutscenes (data/arena/boss_stand_in.tres). null = none.
@export var boss: BossDefScript

@export_group("The kitchen behind the arena (task 3d-4b)")
## The snack-shop kitchen seen behind the lane (data/arena/kitchen_backdrop.tres): picture only. null = none.
@export var backdrop: BackdropDefScript

@export_group("The water cup (task 3d-3a)")
## The steel water cup on the counter between the lid and the pan (data/arena/water_cup.tres). null = none.
@export var water_cup: WaterCupDefScript

@export_group("The lid's steam stun (task 3d-3b)")
## The special beside the lid stuns the boss (data/arena/lid_stun.tres). null = none: the lid is the plain heavy object.
@export var lid_stun: LidStunDefScript

@export_group("The hidden 간장 shelf (task 3d-3b)")
## A small shelf (a "table" platform) about `soy_shelf_height_cm` 🟡 above the spice shelf's top (± `soy_shelf_tolerance_cm`), out of the camera's view until he climbs onto the spice shelf, reached by a few hops
## up spice jars and boxes standing on the spice shelf (`spice_route_ids`, in order, the platform ids of the layout: each a hop above the one before, the first a hop above the spice shelf, the last a hop
## below the shelf) and never under it. The route leaves the way to the tin clear: nothing of it stands between the spice shelf's left end and the tin's right edge. The 간장 bottle of the dining room's
## scene (res://items/ganjang_bottle.tscn, its own data: a roll knocks it over, 5 squirts of +3 나트륨) stands on it `soy_bottle_along_m` from its left end, with room to lie down (its length) and for him
## beside it (`soy_room_m` free beside the fallen bottle and `soy_edge_m` to each end), so it can never roll off. A slow drip falls from the shelf onto the spice shelf (data/arena/soy_drip.tres).
@export var soy_shelf_id: String = "arena_soy_shelf"
@export var spice_route_ids: Array[String] = []
@export var soy_shelf_height_cm: float = 25.0
@export var soy_shelf_tolerance_cm: float = 3.0
@export var soy_bottle_scene: PackedScene
@export var soy_bottle_along_m: float = 0.95
@export var soy_room_m: float = 1.0
@export var soy_edge_m: float = 0.1
@export var soy_drip: SoyDripDefScript

@export_group("Respawn")
## The session-only respawn point where he lands (a checkpoint with session_only), and the debug-only start (which skips the catch and throw). Both stand on the counter.
@export var respawn_id: String = "arena_respawn"
@export var debug_start_id: String = "kitchen_arena_start"

@export_group("Something cooking (a picture only, nothing here hurts)")
## Colours of what the piece draws (the platforms' own colours are in the layout): the range's top plate, the flames (also the glow's light) and the sauce. Steam is white.
@export var range_top_color: Color = Color(0.30, 0.62, 0.66, 1)
@export var flame_color: Color = Color(1.0, 0.55, 0.10, 1)
@export var sauce_color: Color = Color(0.80, 0.10, 0.08, 1)
@export var steam_color: Color = Color(1.0, 1.0, 1.0, 0.35)
## The range's top plate is this thick (cm 🟡), a layer let into the range's top.
@export var range_top_plate_cm: float = 0.8
## The flames: one tongue about every `flame_spacing_m` along a burner's front, this tall (m), flickering this often (Hz) by this fraction of their height; the glow is a light.
@export var flame_spacing_m: float = 1.1
@export var flame_height_m: float = 0.5
@export var flame_width_m: float = 0.34
@export var flame_flicker_hz: float = 5.0
@export var flame_flicker_amount: float = 0.3
@export var glow_energy: float = 1.8
@export var glow_range_m: float = 10.0
## The sauce in the pan is this deep (cm 🟡); a bubble swells to `bubble_radius_m` in `bubble_grow_s`, pops in `bubble_pop_s`, and each of `bubble_count` bubbles repeats
## every `bubble_period_s` (staggered, so one pop in about every period / count seconds: slow).
@export var sauce_depth_cm: float = 2.0
@export var bubble_count: int = 4
@export var bubble_radius_m: float = 0.22
@export var bubble_grow_s: float = 0.9
@export var bubble_pop_s: float = 0.15
@export var bubble_period_s: float = 5.0
## Steam over the pan: `steam_count` puffs, each rising `steam_rise_m` in `steam_period_s` and fading as it goes.
@export var steam_count: int = 5
@export var steam_rise_m: float = 4.5
@export var steam_period_s: float = 3.5
@export var steam_puff_m: float = 0.5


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


## The platforms of the fight level a player stands on and must be able to climb back from (every part but the walls).
func standable_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in arena_part_ids():
		if not wall_platform_ids.has(id) and id != floor_platform_id:
			out.append(id)
	return out
